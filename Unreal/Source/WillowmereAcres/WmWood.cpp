// Woodcutting and building (milestone 8): chop trees in the woodlot for wood, then build
// decorations round the house and extensions for the animal yard at the workbench.

#include "WmGameMode.h"

#include "Components/PointLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Dom/JsonObject.h"
#include "Engine/World.h"
#include "Misc/FileHelper.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonSerializer.h"
#include "WmAnimals.h"
#include "WmBuild.h"
#include "WmLook.h"
#include "WmWoodlot.h"

void AWmGameMode::LoadProjects()
{
	Projects.Reset();
	// Wood each decoration takes; the prices come from decor.json.
	static const TMap<FString, int32> DecorWood = {
		{TEXT("flowers"), 6}, {TEXT("lanterns"), 4}, {TEXT("bench"), 12}, {TEXT("birdbath"), 2}, {TEXT("fence"), 30}, {TEXT("swing"), 16}};
	FString Text;
	TSharedPtr<FJsonObject> Root;
	if (FFileHelper::LoadFileToString(Text, *(DataDir() / TEXT("decor.json"))) && FJsonSerializer::Deserialize(TJsonReaderFactory<>::Create(Text), Root) && Root)
	{
		for (const TSharedPtr<FJsonValue>& V : Root->GetArrayField(TEXT("decorations")))
		{
			const TSharedPtr<FJsonObject> O = V->AsObject();
			FProject P;
			P.Key = O->GetStringField(TEXT("id"));
			P.Name = O->GetStringField(TEXT("name"));
			P.Price = O->GetNumberField(TEXT("price"));
			P.Wood = DecorWood.Contains(P.Key) ? DecorWood[P.Key] : 8;
			P.Desc = O->GetStringField(TEXT("desc")).Replace(TEXT(" to restore Fun"), TEXT(""));
			Projects.Add(P);
		}
	}
	Projects.Add({TEXT("coop"), TEXT("Bigger hen coop"), 300.0, 30, TEXT("A nesting wing on the coop: room for 4 more hens.")});
	Projects.Add({TEXT("barn"), TEXT("Barn lean-to"), 500.0, 50, TEXT("A covered stall on the barn: room for 2 more cows.")});
	Projects.Add({TEXT("sty"), TEXT("Pig shelter"), 350.0, 35, TEXT("A snug shelter in the sty: room for 3 more pigs.")});
}

int32 AWmGameMode::MaxOf(const FString& Kind) const
{
	const FWmAnimalDef* A = Animals.Find(Kind);
	int32 M = A ? A->Max : 0;
	if (Kind == TEXT("hen") && IsBuilt(TEXT("coop"))) M += 4;
	if (Kind == TEXT("cow") && IsBuilt(TEXT("barn"))) M += 2;
	if (Kind == TEXT("pig") && IsBuilt(TEXT("sty"))) M += 3;
	return M;
}

// ---------------------------------------------------------------- trees

float AWmGameMode::TreeGrowth(int32 i) const
{
	if (!Felled.IsValidIndex(i) || Felled[i] < 0)
	{
		return 1.f;
	}
	const int32 Age = Day - Felled[i];
	if (Age < Wm::StumpDays)
	{
		return 0.f;
	}
	return FMath::Lerp(0.15f, 0.95f, float(Age - Wm::StumpDays) / float(Wm::RegrowDays - Wm::StumpDays));
}

int32 AWmGameMode::TreeAt(const FVector& Pos, const FVector& Facing) const
{
	int32 Best = -1;
	float BestD = 330.f;
	const FVector2D F = FVector2D(Facing).GetSafeNormal();
	for (int32 i = 0; i < Wm::WoodlotTrees; ++i)
	{
		if (!TreeStanding(i))
		{
			continue;
		}
		const FVector2D To = FVector2D(Wm::WoodlotTree(i).GetLocation() - Pos);
		const float D = To.Size();
		if (D < BestD && (D < 120.f || FVector2D::DotProduct(To / D, F) > 0.5f))
		{
			BestD = D;
			Best = i;
		}
	}
	return Best;
}

FString AWmGameMode::Chop(int32 i)
{
	if (!TreeStanding(i))
	{
		return TEXT("");
	}
	Hits.SetNumZeroed(Wm::WoodlotTrees);
	Time += 7.f;
	if (++Hits[i] < Wm::ChopsPerTree)
	{
		if (Woodlot)
		{
			Woodlot->Shake(i);
		}
		return TEXT("");
	}
	Hits[i] = 0;
	Felled[i] = Day;
	const int32 N = 5 + FMath::RandHelper(3);
	Inv.FindOrAdd(TEXT("wood")) += N;
	GainXp(4.0);
	if (Woodlot)
	{
		Woodlot->Fell(i);
	}
	SyncDecor();   // the log pile by the workbench grows
	return FString::Printf(TEXT("Timber! +%d wood. A sapling will sprout from the stump in a couple of days."), N);
}

// ---------------------------------------------------------------- building

TArray<FWmMenuRow> AWmGameMode::BuildRows() const
{
	TArray<FWmMenuRow> Rows;
	auto Heading = [&Rows](const FString& Text) {
		FWmMenuRow R;
		R.Label = Text;
		R.bHeading = true;
		R.bEnabled = false;
		Rows.Add(R);
	};
	const int32 Wood = Inv.FindRef(TEXT("wood"));
	for (int32 i = 0; i < Projects.Num(); ++i)
	{
		const FProject& P = Projects[i];
		if (i == 0)
		{
			Heading(FString::Printf(TEXT("Around the house  (you have %d wood)"), Wood));
		}
		else if (P.Key == TEXT("coop"))
		{
			Heading(TEXT("The animal yard"));
		}
		FWmMenuRow R;
		R.Kind = FWmMenuRow::Build;
		R.Key = P.Key;
		const bool bDone = IsBuilt(P.Key);
		R.Label = bDone ? P.Name + TEXT("  (built)") : P.Name;
		R.Right = bDone ? TEXT("") : FString::Printf(TEXT("%d wood + %s"), P.Wood, *Wm::MoneyText(P.Price));
		R.bEnabled = !bDone && Wood >= P.Wood && Money + 0.001 >= P.Price;
		Rows.Add(R);
	}
	FWmMenuRow Close;
	Close.Kind = FWmMenuRow::Close;
	Close.Label = TEXT("Put the tools away");
	Rows.Add(Close);
	return Rows;
}

FString AWmGameMode::BuildProject(const FString& Key)
{
	const FProject* P = Projects.FindByPredicate([&Key](const FProject& X) { return X.Key == Key; });
	if (!P)
	{
		return TEXT("");
	}
	if (IsBuilt(Key))
	{
		return P->Name + TEXT(" is already built.");
	}
	const int32 Wood = Inv.FindRef(TEXT("wood"));
	if (Wood < P->Wood)
	{
		return FString::Printf(TEXT("You need %d wood (you have %d). Chop some in the woodlot behind the house."), P->Wood, Wood);
	}
	if (Money + 0.001 < P->Price)
	{
		return FString::Printf(TEXT("You need %s for nails and fittings."), *Wm::MoneyText(P->Price));
	}
	Inv[TEXT("wood")] -= P->Wood;
	Money -= P->Price;
	Built.Add(Key);
	Time += 60.f;
	GainXp(P->Wood * 0.6);
	SyncDecor();
	return FString::Printf(TEXT("You built the %s! %s"), *P->Name.ToLower(), *P->Desc);
}

// ---------------------------------------------------------------- how it looks

void AWmGameMode::SyncDecor()
{
	UWorld* W = GetWorld();
	if (!W || (!Field && !Decor))
	{
		return;   // the world isn't built yet (or this is a rules-only run)
	}
	if (Decor)
	{
		Decor->Destroy();
	}
	FActorSpawnParameters SP;
	SP.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	Decor = W->SpawnActor<AActor>(AActor::StaticClass(), FTransform::Identity, SP);
	USceneComponent* Root = NewObject<USceneComponent>(Decor, TEXT("Root"));
	Decor->SetRootComponent(Root);
	Root->RegisterComponent();

	const FLinearColor Wood = WmBuild::Hex(TEXT("8a6a45"));
	const FLinearColor WoodTint(0.7f, 0.55f, 0.4f);
	const FLinearColor White = WmBuild::Hex(TEXT("f2efe6"));
	const FLinearColor Stone = WmBuild::Hex(TEXT("9b9a94"));
	auto Plank = [&](const FVector& Size, const FVector& Pos, const FRotator& Rot = FRotator::ZeroRotator, bool bCollide = true) {
		return WmLook::Skin(WmBuild::Part(Decor, TEXT("Cube"), Size, Pos, Wood, Rot, nullptr, bCollide), TEXT("Painted_Planks"), 1.f, WoodTint);
	};

	// ---- the workbench by the front door, and a log pile that grows with your wood
	{
		const FVector B = Wm::WorkbenchPos() / 100.f;
		Plank(FVector(0.9f, 2.0f, 0.1f), B + FVector(0, 0, 0.9f));
		for (const FVector& L : {FVector(-0.35f, -0.85f, 0), FVector(0.35f, -0.85f, 0), FVector(-0.35f, 0.85f, 0), FVector(0.35f, 0.85f, 0)})
		{
			Plank(FVector(0.1f, 0.1f, 0.85f), B + L + FVector(0, 0, 0.43f));
		}
		Plank(FVector(0.75f, 1.8f, 0.05f), B + FVector(0, 0, 0.25f));   // shelf
		// a saw and a mallet on top
		WmLook::Skin(WmBuild::Part(Decor, TEXT("Cube"), FVector(0.5f, 0.12f, 0.01f), B + FVector(-0.1f, -0.4f, 0.96f), WmBuild::Hex(TEXT("a9adb0")), FRotator(0, 25.f, 0), nullptr, false),
			TEXT("Scratched_Painted_Metal"), 0.3f, FLinearColor(0.75f, 0.75f, 0.75f));
		Plank(FVector(0.1f, 0.25f, 0.1f), B + FVector(0.1f, 0.4f, 1.0f), FRotator(0, 10.f, 0), false);
		const int32 Logs = FMath::Min(Inv.FindRef(TEXT("wood")) / 4, 15);
		for (int32 k = 0; k < Logs; ++k)
		{
			const int32 Row = k < 6 ? 0 : (k < 11 ? 1 : (k < 14 ? 2 : 3));
			const int32 InRow = k < 6 ? k : (k < 11 ? k - 6 : (k < 14 ? k - 11 : 0));
			const int32 RowLen = Row == 0 ? 6 : (Row == 1 ? 5 : (Row == 2 ? 3 : 1));
			const FVector P = B + FVector(0.1f, 1.6f + (InRow - (RowLen - 1) * 0.5f) * 0.28f, 0.14f + Row * 0.24f);
			UStaticMeshComponent* Log = WmBuild::Part(Decor, TEXT("Cylinder"), FVector(0.26f, 0.26f, 1.1f), P, WmBuild::Hex(TEXT("6b4f36")), FRotator(90.f, 0, 0), nullptr, false);
			WmBuild::Part(Decor, TEXT("Cylinder"), FVector(0.9f, 0.9f, 0.02f), FVector(0, 0, 0.5f), WmBuild::Hex(TEXT("c9a77a")), FRotator::ZeroRotator, Log, false);
		}
	}

	const FVector H = Wm::HousePos() / 100.f;
	const float Front = H.X - 4.f;
	if (IsBuilt(TEXT("flowers")))
	{
		const TCHAR* Bloom[] = {TEXT("d8433a"), TEXT("f2c94c"), TEXT("e98fb4"), TEXT("ffffff"), TEXT("9b6bd8")};
		for (float Y : {-3.2f, 3.2f})
		{
			Plank(FVector(0.32f, 1.5f, 0.26f), FVector(Front - 0.2f, H.Y + Y, 1.42f));
			WmBuild::Part(Decor, TEXT("Cube"), FVector(0.26f, 1.4f, 0.05f), FVector(Front - 0.2f, H.Y + Y, 1.56f), WmBuild::Hex(TEXT("3b2a1e")), FRotator::ZeroRotator, nullptr, false);
			for (int32 k = 0; k < 9; ++k)
			{
				const FVector P(Front - 0.2f + ((k % 2) - 0.5f) * 0.12f, H.Y + Y - 0.6f + k * 0.15f, 1.66f + (k % 3) * 0.03f);
				WmBuild::Part(Decor, TEXT("Sphere"), FVector(0.13f), P, WmBuild::Hex(TEXT("3f7a2e")), FRotator::ZeroRotator, nullptr, false);
				WmBuild::Part(Decor, TEXT("Sphere"), FVector(0.09f), P + FVector(-0.03f, 0, 0.07f), WmBuild::Hex(Bloom[k % 5]), FRotator::ZeroRotator, nullptr, false);
			}
		}
	}
	if (IsBuilt(TEXT("lanterns")))
	{
		// wall lanterns either side of the front door, up on the porch
		for (float Y : {-0.95f, 0.95f})
		{
			const FVector B(Front - 0.05f, H.Y + Y, 0.45f + 1.95f);
			const FLinearColor Iron = WmBuild::Hex(TEXT("2b2b2b"));
			WmBuild::Part(Decor, TEXT("Cube"), FVector(0.03f, 0.12f, 0.24f), B, Iron, FRotator::ZeroRotator, nullptr, false);
			WmBuild::Part(Decor, TEXT("Cube"), FVector(0.16f, 0.03f, 0.03f), B + FVector(-0.08f, 0, 0.06f), Iron, FRotator::ZeroRotator, nullptr, false);
			const FVector Lp = B + FVector(-0.18f, 0, -0.02f);
			WmBuild::Part(Decor, TEXT("Cube"), FVector(0.17f, 0.17f, 0.05f), Lp + FVector(0, 0, -0.14f), Iron, FRotator::ZeroRotator, nullptr, false);
			UStaticMeshComponent* Glass = WmBuild::Part(Decor, TEXT("Cube"), FVector(0.13f, 0.13f, 0.22f), Lp, WmBuild::Hex(TEXT("ffd27a")), FRotator::ZeroRotator, nullptr, false);
			Glass->SetCastShadow(false);
			for (float Cx : {-0.065f, 0.065f})
			{
				for (float Cy : {-0.065f, 0.065f})
				{
					WmBuild::Part(Decor, TEXT("Cube"), FVector(0.02f, 0.02f, 0.24f), Lp + FVector(Cx, Cy, 0), Iron, FRotator::ZeroRotator, nullptr, false);
				}
			}
			WmBuild::Part(Decor, TEXT("Cone"), FVector(0.24f, 0.24f, 0.12f), Lp + FVector(0, 0, 0.17f), Iron, FRotator::ZeroRotator, nullptr, false);
			UPointLightComponent* L = NewObject<UPointLightComponent>(Decor);
			L->SetupAttachment(Root);
			L->SetRelativeLocation((Lp + FVector(-0.1f, 0, 0)) * 100.f);
			L->SetIntensity(1800.f);
			L->SetAttenuationRadius(900.f);
			L->SetLightColor(FLinearColor(1.f, 0.72f, 0.4f));
			L->SetCastShadows(false);
			L->RegisterComponent();
			Decor->AddInstanceComponent(L);
		}
	}
	if (IsBuilt(TEXT("bench")))
	{
		const FVector B(Front - 4.6f, H.Y - 4.4f, 0.f);
		const FRotator Face(0, 0, 0);
		Plank(FVector(0.45f, 1.6f, 0.06f), B + FVector(0, 0, 0.45f));
		Plank(FVector(0.06f, 1.6f, 0.4f), B + FVector(0.22f, 0, 0.72f), FRotator(0, 0, 0));
		for (float Y : {-0.7f, 0.7f})
		{
			Plank(FVector(0.4f, 0.07f, 0.45f), B + FVector(0, Y, 0.22f));
		}
	}
	if (IsBuilt(TEXT("birdbath")))
	{
		const FVector B(Front - 4.6f, H.Y + 4.6f, 0.f);
		WmLook::Skin(WmBuild::Part(Decor, TEXT("Cylinder"), FVector(0.5f, 0.5f, 0.1f), B + FVector(0, 0, 0.05f), Stone), TEXT("Stony_Soil"), 0.5f, FLinearColor(0.85f, 0.85f, 0.82f));
		WmLook::Skin(WmBuild::Part(Decor, TEXT("Cylinder"), FVector(0.2f, 0.2f, 0.75f), B + FVector(0, 0, 0.45f), Stone), TEXT("Stony_Soil"), 0.5f, FLinearColor(0.85f, 0.85f, 0.82f));
		WmLook::Skin(WmBuild::Part(Decor, TEXT("Cylinder"), FVector(0.8f, 0.8f, 0.12f), B + FVector(0, 0, 0.86f), Stone), TEXT("Stony_Soil"), 0.5f, FLinearColor(0.85f, 0.85f, 0.82f));
		WmBuild::Part(Decor, TEXT("Cylinder"), FVector(0.68f, 0.68f, 0.02f), B + FVector(0, 0, 0.92f), WmBuild::Hex(TEXT("5f8fa8")), FRotator::ZeroRotator, nullptr, false);
		WmBuild::Part(Decor, TEXT("Sphere"), FVector(0.1f, 0.07f, 0.08f), B + FVector(0.25f, 0.1f, 0.98f), WmBuild::Hex(TEXT("8a5a3a")), FRotator::ZeroRotator, nullptr, false);   // a sparrow
	}
	if (IsBuilt(TEXT("fence")))
	{
		// a white picket fence across the front yard, open where the path runs through
		const float X = Front - 7.f;
		for (float Side : {-1.f, 1.f})
		{
			const float Y0 = H.Y + Side * 1.4f, Y1 = H.Y + Side * 9.f;
			const float Mid = (Y0 + Y1) * 0.5f, Len = FMath::Abs(Y1 - Y0);
			for (float Z : {0.35f, 0.75f})
			{
				WmBuild::Part(Decor, TEXT("Cube"), FVector(0.04f, Len, 0.08f), FVector(X + 0.04f, Mid, Z), White);
			}
			for (float Y = 0.f; Y <= Len; Y += 0.24f)
			{
				const float PY = Y0 + Side * Y;
				WmBuild::Part(Decor, TEXT("Cube"), FVector(0.03f, 0.09f, 0.95f), FVector(X, PY, 0.47f), White, FRotator::ZeroRotator, nullptr, false);
				WmBuild::Part(Decor, TEXT("Cone"), FVector(0.06f, 0.09f, 0.1f), FVector(X, PY, 0.99f), White, FRotator::ZeroRotator, nullptr, false);
			}
		}
	}
	if (IsBuilt(TEXT("swing")))
	{
		const FVector B(Front - 2.4f, H.Y + 6.8f, 0.f);
		for (float Y : {-1.f, 1.f})
		{
			Plank(FVector(0.1f, 0.1f, 2.3f), B + FVector(-0.4f, Y, 1.1f), FRotator(-10.f, 0, 0));
			Plank(FVector(0.1f, 0.1f, 2.3f), B + FVector(0.4f, Y, 1.1f), FRotator(10.f, 0, 0));
			WmBuild::Part(Decor, TEXT("Cylinder"), FVector(0.02f, 0.02f, 1.2f), B + FVector(0, Y * 0.65f, 1.55f), WmBuild::Hex(TEXT("c9b48a")), FRotator::ZeroRotator, nullptr, false);
		}
		Plank(FVector(0.12f, 2.2f, 0.12f), B + FVector(0, 0, 2.2f));
		Plank(FVector(0.5f, 1.4f, 0.06f), B + FVector(0, 0, 0.95f));
		Plank(FVector(0.06f, 1.4f, 0.45f), B + FVector(0.24f, 0, 1.2f));
	}

	// ---- extensions in the animal yard: small lean-to sheds in the barn's red
	auto LeanTo = [&](const FVector& Base, const FVector& Size) {
		const FLinearColor Red(0.7f, 0.16f, 0.11f);
		WmLook::Skin(WmBuild::Part(Decor, TEXT("Cube"), Size, Base + FVector(0, 0, Size.Z * 0.5f), Red), TEXT("Painted_Wooden_Planks"), 1.2f, Red * 1.6f);
		WmLook::Skin(WmBuild::Part(Decor, TEXT("Cube"), FVector(Size.X + 0.3f, Size.Y + 0.3f, 0.08f), Base + FVector(0, 0, Size.Z + 0.12f), WmBuild::Hex(TEXT("4a3a2e")), FRotator(0, 0, 8.f)),
			TEXT("Wood_Roof_Shingles"), 1.f, FLinearColor(0.6f, 0.5f, 0.45f));
		WmBuild::Part(Decor, TEXT("Cube"), FVector(0.04f, 0.7f, 1.0f), Base + FVector(-Size.X * 0.5f - 0.02f, 0, 0.5f), WmBuild::Hex(TEXT("3a2418")));   // doorway
	};
	if (IsBuilt(TEXT("coop")))
	{
		LeanTo(Wm::CoopPos() / 100.f + FVector(-2.45f, 0.f, 0.f), FVector(1.6f, 1.8f, 1.3f));
	}
	if (IsBuilt(TEXT("barn")))
	{
		LeanTo(Wm::BarnPos() / 100.f + FVector(5.45f, 0.f, 0.f), FVector(1.8f, 3.2f, 2.2f));
	}
	if (IsBuilt(TEXT("sty")))
	{
		LeanTo(FVector(7600.f, -1100.f, 0.f) / 100.f, FVector(1.4f, 1.8f, 1.2f));
	}
}
