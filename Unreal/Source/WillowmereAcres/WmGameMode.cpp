#include "WmGameMode.h"

#include "Components/HierarchicalInstancedStaticMeshComponent.h"
#include "Components/TextRenderComponent.h"
#include "Dom/JsonObject.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "InputKeyEventArgs.h"
#include "HAL/FileManager.h"
#include "Misc/CommandLine.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonSerializer.h"
#include "Serialization/JsonWriter.h"
#include "UnrealClient.h"
#include "WillowmereAcres.h"
#include "WmBuild.h"
#include "WmCharacter.h"
#include "WmField.h"
#include "WmHUD.h"
#include "WmSky.h"
#include "WmTractor.h"
#include "WmAnimals.h"
#include "WmPond.h"
#include "WmWoodlot.h"
#include "WmArch.h"
#include "WmLook.h"
#include "WmAssets.h"
#include "AssetCompilingManager.h"
#include "ShaderCompiler.h"
#include "ContentStreaming.h"
#include "Engine/Engine.h"
#include "Animation/AnimSequence.h"
#include "Components/SkeletalMeshComponent.h"
#include "Engine/SkeletalMesh.h"

namespace
{
	const TCHAR* SeasonNames[] = {TEXT("Spring"), TEXT("Summer"), TEXT("Autumn"), TEXT("Winter")};
	const TCHAR* SeasonKeys[] = {TEXT("spring"), TEXT("summer"), TEXT("autumn"), TEXT("winter")};

	TSharedPtr<FJsonValue> ReadJson(const FString& Path)
	{
		FString Text;
		if (!FFileHelper::LoadFileToString(Text, *Path))
		{
			return nullptr;
		}
		TSharedPtr<FJsonValue> Value;
		TSharedRef<TJsonReader<>> Reader = TJsonReaderFactory<>::Create(Text);
		if (!FJsonSerializer::Deserialize(Reader, Value))
		{
			return nullptr;
		}
		return Value;
	}
}

AWmGameMode::AWmGameMode()
{
	PrimaryActorTick.bCanEverTick = true;
	DefaultPawnClass = AWmCharacter::StaticClass();
	HUDClass = AWmHUD::StaticClass();
}

// ---------------------------------------------------------------- content

FString AWmGameMode::DataDir()
{
	// Packaged games carry Data/ next to the content; in the editor we read the repo's shared data/ folder.
	// It comes first there: packaging leaves a copy in Content/Data that goes out of date.
	const TArray<FString> Candidates = {
#if WITH_EDITOR
		FPaths::ProjectDir() / TEXT("../data"),
#endif
		FPaths::ProjectContentDir() / TEXT("Data"),
		FPaths::ProjectDir() / TEXT("Data"),
		FPaths::ProjectDir() / TEXT("../data"),
	};
	for (const FString& Dir : Candidates)
	{
		if (FPaths::FileExists(Dir / TEXT("crops.json")))
		{
#if PLATFORM_ANDROID
			return Dir;   // files staged in the package are found by their relative path, not a full one
#else
			return FPaths::ConvertRelativePathToFull(Dir);
#endif
		}
	}
	return FPaths::ConvertRelativePathToFull(Candidates.Last());
}

void AWmGameMode::LoadData()
{
	const FString Dir = DataDir();
	UE_LOG(LogWillowmere, Log, TEXT("Reading game data from %s"), *Dir);

	Crops.Reset();
	CropOrder.Reset();
	if (TSharedPtr<FJsonValue> V = ReadJson(Dir / TEXT("crops.json")))
	{
		for (const auto& Pair : V->AsObject()->Values)
		{
			const TSharedPtr<FJsonObject> O = Pair.Value->AsObject();
			FWmCrop C;
			C.Key = FString(Pair.Key);
			C.Name = O->GetStringField(TEXT("name"));
			C.Days = O->GetNumberField(TEXT("days"));
			C.SeedPrice = O->GetIntegerField(TEXT("seed"));
			C.Yield = O->GetIntegerField(TEXT("yield"));
			O->TryGetNumberField(TEXT("nx"), C.NX);
			O->TryGetNumberField(TEXT("nz"), C.NZ);
			O->TryGetStringField(TEXT("skill"), C.Skill);
			for (const TSharedPtr<FJsonValue>& S : O->GetArrayField(TEXT("seasons")))
			{
				C.Seasons.Add(S->AsString());
			}
			Crops.Add(C.Key, C);
			CropOrder.Add(C.Key);
		}
	}
	else
	{
		UE_LOG(LogWillowmere, Error, TEXT("crops.json is missing or broken in %s"), *Dir);
	}

	if (TSharedPtr<FJsonValue> V = ReadJson(Dir / TEXT("economy.json")))
	{
		const TSharedPtr<FJsonObject> O = V->AsObject();
		O->TryGetNumberField(TEXT("start_money"), StartMoney);
		O->TryGetNumberField(TEXT("feed_price"), FeedPrice);
		const TSharedPtr<FJsonObject>* Hop;
		if (O->TryGetObjectField(TEXT("hopper_upgrade"), Hop))
		{
			(*Hop)->TryGetNumberField(TEXT("price"), HopperUpgradePrice);
			(*Hop)->TryGetNumberField(TEXT("adds"), HopperUpgradeAdds);
			(*Hop)->TryGetNumberField(TEXT("max"), HopperMax);
		}
		const TSharedPtr<FJsonObject>* Rain;
		if (O->TryGetObjectField(TEXT("rain_chance"), Rain))
		{
			for (const auto& P : (*Rain)->Values)
			{
				RainChance.Add(FString(P.Key), float(P.Value->AsNumber()));
			}
		}
	}

	if (TSharedPtr<FJsonValue> V = ReadJson(Dir / TEXT("items.json")))
	{
		for (const auto& Pair : V->AsObject()->Values)
		{
			const TSharedPtr<FJsonObject> O = Pair.Value->AsObject();
			ItemNames.Add(FString(Pair.Key), O->GetStringField(TEXT("name")));
			BasePrice.Add(FString(Pair.Key), O->GetNumberField(TEXT("price")));
			bool bFish = false;
			// only fish this pond has (FishFor): the shared file also lists the Godot version's seasonal fish
			const bool bInPond = Pair.Key == TEXT("perch") || Pair.Key == TEXT("trout") || Pair.Key == TEXT("catfish");
			if (bInPond && O->TryGetBoolField(TEXT("fish"), bFish) && bFish)
			{
				FishKeys.AddUnique(FString(Pair.Key));
			}
		}
	}

	if (TSharedPtr<FJsonValue> V = ReadJson(Dir / TEXT("implements.json")))
	{
		for (const auto& Pair : V->AsObject()->Values)
		{
			ImplementPrice.Add(FString(Pair.Key), Pair.Value->AsObject()->GetNumberField(TEXT("price")));
		}
	}

	if (TSharedPtr<FJsonValue> V = ReadJson(Dir / TEXT("dialogue.json")))
	{
		const TArray<TSharedPtr<FJsonValue>>* Lines;
		if (V->AsObject()->TryGetArrayField(TEXT("rosa_lines"), Lines))
		{
			for (const TSharedPtr<FJsonValue>& L : *Lines)
			{
				RosaLines.Add(L->AsString());
			}
		}
	}

	LoadAnimals();
	LoadSkills();
	LoadProjects();

	if (TSharedPtr<FJsonValue> V = ReadJson(Dir / TEXT("fields.json")))
	{
		for (const TSharedPtr<FJsonValue>& F : V->AsArray())
		{
			const TSharedPtr<FJsonObject> O = F->AsObject();
			if (O->GetStringField(TEXT("id")) == TEXT("A"))
			{
				FieldX0 = O->GetNumberField(TEXT("x0"));
				FieldZ0 = O->GetNumberField(TEXT("z0"));
				FieldCW = O->GetIntegerField(TEXT("cw"));
				FieldCH = O->GetIntegerField(TEXT("ch"));
			}
		}
	}
}

// ---------------------------------------------------------------- start up

void AWmGameMode::InitGame(const FString& MapName, const FString& Options, FString& ErrorMessage)
{
	Super::InitGame(MapName, Options, ErrorMessage);
	bAutoTest = FParse::Param(FCommandLine::Get(), TEXT("wmtest"));
	bShots = FParse::Param(FCommandLine::Get(), TEXT("wmshots"));
	LoadData();
	if (bAutoTest || bShots || !LoadGame())
	{
		NewGame();
	}
	BuildWorld();
	UpdateBoard();
}

APawn* AWmGameMode::SpawnDefaultPawnFor_Implementation(AController* NewPlayer, AActor* StartSpot)
{
	const FVector Pos = bHasPlayerPos ? PlayerPos : Wm::G2U(2.f, -20.f) + FVector(0, 0, 100.f);
	const float Yaw = bHasPlayerPos ? PlayerYaw : -115.f;   // looking at the Home field
	if (NewPlayer)
	{
		NewPlayer->SetControlRotation(FRotator(-12.f, Yaw, 0.f));
	}
	return SpawnDefaultPawnAtTransform(NewPlayer, FTransform(FRotator(0.f, Yaw, 0.f), Pos));
}

void AWmGameMode::BeginPlay()
{
	Super::BeginPlay();
	if (Sky)
	{
		Sky->SetTime(Time, bRain);
	}
	if (!bAutoTest && !bShots)
	{
		Say(FString::Printf(TEXT("Day %d, %s. Hoe the meadow, sow, water, then sleep at the house door."), Day, *SeasonName()), 7.f);
	}
}

AWmCharacter* AWmGameMode::Player() const
{
	APlayerController* PC = GetWorld()->GetFirstPlayerController();
	return PC ? Cast<AWmCharacter>(PC->GetPawn()) : nullptr;
}

// Rosa as a MetaHuman: the assembled character blueprint, standing on PosCm and playing the female
// idle loop that ships with the MetaHuman plugin. False when she hasn't been built on this PC.
static bool SpawnRosaMetaHuman(UWorld* W, const FVector& PosCm, float Yaw)
{
	if (Wm::Handheld() || FParse::Param(FCommandLine::Get(), TEXT("wmshapes")))
	{
		return false;   // MetaHumans are PC-only for now
	}
	UClass* Bp = LoadClass<AActor>(nullptr, TEXT("/Game/Fab/MetaHuman/Unpacked/MHC_Hannah/BP_MHC_Hannah.BP_MHC_Hannah_C"));
	if (!W || !Bp)
	{
		return false;
	}
	FActorSpawnParameters SP;
	SP.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	AActor* Rosa = W->SpawnActor<AActor>(Bp, FTransform(FRotator(0.f, Yaw, 0.f), PosCm), SP);
	if (!Rosa)
	{
		return false;
	}
	UAnimSequence* Idle = LoadObject<UAnimSequence>(nullptr,
		TEXT("/MetaHumanCharacter/Optional/Animation/TemplateAnimations/Technical_Loops/Idle/mhc_mh001_fmn_b_idle.mhc_mh001_fmn_b_idle"));
	TArray<USkeletalMeshComponent*> Meshes;
	Rosa->GetComponents(Meshes);
	for (USkeletalMeshComponent* M : Meshes)
	{
		UE_LOG(LogWillowmere, Display, TEXT("Rosa part %s (%s)"), *M->GetName(), M->GetSkeletalMeshAsset() ? *M->GetSkeletalMeshAsset()->GetName() : TEXT("none"));
		if (Idle && M->GetName() == TEXT("Body"))
		{
			M->PlayAnimation(Idle, true);
		}
	}
	return true;
}

void AWmGameMode::BuildWorld()
{
	UWorld* W = GetWorld();
	FActorSpawnParameters SP;
	SP.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;

	Sky = W->SpawnActor<AWmSky>(AWmSky::StaticClass(), FTransform::Identity, SP);

	// ---- the land
	AActor* Land = W->SpawnActor<AActor>(AActor::StaticClass(), FTransform::Identity, SP);
	Land->SetRootComponent(NewObject<USceneComponent>(Land, TEXT("Root")));
	Land->GetRootComponent()->RegisterComponent();
	const FLinearColor Grass = WmBuild::Hex(TEXT("5f8a3a"));
	WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(900.f, 900.f, 1.f), FVector(0, 0, -0.5f), Grass), TEXT("Grass_Cut"), 3.5f, FLinearColor(0.85f, 0.95f, 0.8f));

	// dirt path from the house door to the Home field
	const FLinearColor Dirt = WmBuild::Hex(TEXT("9c8460"));
	const FVector Door = Wm::DoorPos() / 100.f;
	WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(Door.X + 1.f, 2.2f, 0.04f), FVector(Door.X * 0.5f, 0.f, 0.01f), Dirt), TEXT("Trampled_Forest_Path"), 2.5f);
	WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(2.2f, 24.f, 0.04f), FVector(0.f, -12.f, 0.01f), Dirt), TEXT("Trampled_Forest_Path"), 2.5f);
	// a path from the front door round the side of the house to the yard gate
	const FVector GateM = Wm::GatePos() / 100.f;
	const float YardPathX0 = Door.X - 1.f;
	WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(2.2f, -GateM.Y + 1.1f, 0.04f), FVector(YardPathX0, GateM.Y * 0.5f, 0.011f), Dirt), TEXT("Trampled_Forest_Path"), 2.5f);
	WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(GateM.X - YardPathX0 + 2.f, 2.2f, 0.04f), FVector((YardPathX0 + GateM.X + 2.f) * 0.5f, GateM.Y, 0.012f), Dirt), TEXT("Trampled_Forest_Path"), 2.5f);
	const FVector StandFrontM = Wm::StandFront() / 100.f;
	WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(2.2f, StandFrontM.Y + 1.f, 0.04f), FVector(StandFrontM.X - 1.f, StandFrontM.Y * 0.5f, 0.012f), Dirt), TEXT("Trampled_Forest_Path"), 2.5f);

	// ---- farmhouse, with its front porch (WmArch.cpp)
	const FVector H = Wm::HousePos() / 100.f;
	WmArch::Farmhouse(Land);

	// ---- trees around the farm: scanned hornbeams and alders when installed, else simple shapes
	FRandomStream R(20261211);
	TArray<UStaticMesh*> TreeMeshes = WmLook::Meshes({TEXT("/Geometry/SimpleWind/SM_"), TEXT("_Field_")});
	TArray<UStaticMesh*> ForestMeshes = WmLook::Meshes({TEXT("/Geometry/SimpleWind/SM_"), TEXT("_Forest_")});
	if (TreeMeshes.Num() > 0)
	{
		TArray<UHierarchicalInstancedStaticMeshComponent*> Sets;
		for (UStaticMesh* M : TreeMeshes)
		{
			Sets.Add(WmLook::Scatter(Land, M, true, true));
			WmLook::Lighter(Sets.Last());
		}
		TArray<UHierarchicalInstancedStaticMeshComponent*> FSets;
		for (UStaticMesh* M : ForestMeshes)
		{
			FSets.Add(WmLook::Scatter(Land, M, true, true));
			WmLook::Lighter(FSets.Last());
		}
		// lone field trees dotted around the farm, then a forest edge further out
		for (int32 i = 0; i < 60; ++i)
		{
			const float Ang = R.FRandRange(0.f, 2.f * PI);
			const float Dist = R.FRandRange(70.f, 120.f);
			const FVector Base(FMath::Cos(Ang) * Dist * 100.f, FMath::Sin(Ang) * Dist * 100.f, 0.f);
			const float Sc = R.FRandRange(0.8f, 1.15f);
			if (Wm::InYardM(FVector2D(Base.X, Base.Y) / 100.f, 6.f) || FVector::Dist2D(Base, Wm::PondPos()) < Wm::PondR + 900.f
				|| FVector::Dist2D(Base, Wm::WoodlotPos()) < 2600.f)
			{
				continue;   // keep the animal yard, the pond and the woodlot open
			}
			Sets[R.RandHelper(Sets.Num())]->AddInstance(FTransform(FRotator(0, R.FRandRange(0.f, 360.f), 0), Base, FVector(Sc)), true);
		}
		TArray<UHierarchicalInstancedStaticMeshComponent*>& Edge = FSets.Num() ? FSets : Sets;
		for (int32 i = 0; i < 420; ++i)
		{
			const float Ang = R.FRandRange(0.f, 2.f * PI);
			const float Dist = R.FRandRange(125.f, 260.f);
			const FVector Base(FMath::Cos(Ang) * Dist * 100.f, FMath::Sin(Ang) * Dist * 100.f, 0.f);
			const float Sc = R.FRandRange(0.85f, 1.2f);
			Edge[R.RandHelper(Edge.Num())]->AddInstance(FTransform(FRotator(0, R.FRandRange(0.f, 360.f), 0), Base, FVector(Sc)), true);
		}
	}
	else
	{
	UHierarchicalInstancedStaticMeshComponent* Trunks = WmBuild::Instanced(Land, TEXT("Cylinder"), WmBuild::Hex(TEXT("5e4632")), true, true);
	UHierarchicalInstancedStaticMeshComponent* Leaves[] = {
		WmBuild::Instanced(Land, TEXT("Sphere"), WmBuild::Hex(TEXT("3f6e2a")), false, true),
		WmBuild::Instanced(Land, TEXT("Sphere"), WmBuild::Hex(TEXT("4d7d2f")), false, true),
		WmBuild::Instanced(Land, TEXT("Sphere"), WmBuild::Hex(TEXT("5a8636")), false, true),
	};
	for (int32 i = 0; i < 90; ++i)
	{
		const float Ang = R.FRandRange(0.f, 2.f * PI);
		const float Dist = R.FRandRange(85.f, 150.f);
		const FVector Base(FMath::Cos(Ang) * Dist * 100.f, FMath::Sin(Ang) * Dist * 100.f, 0.f);
		const float Hgt = R.FRandRange(4.f, 7.f);
		Trunks->AddInstance(FTransform(FRotator::ZeroRotator, Base + FVector(0, 0, Hgt * 50.f), FVector(0.45f, 0.45f, Hgt)), true);
		for (int32 k = 0; k < 3; ++k)
		{
			const float S = R.FRandRange(3.f, 5.f);
			const FVector Off(R.FRandRange(-1.2f, 1.2f), R.FRandRange(-1.2f, 1.2f), Hgt + R.FRandRange(-0.5f, 1.5f));
			Leaves[R.RandHelper(3)]->AddInstance(FTransform(FRotator::ZeroRotator, Base + Off * 100.f, FVector(S, S, S * 0.85f)), true);
		}
	}
	}

	// ---- grass, kept off the field, the path and the house
	struct FPlantMix
	{
		const TCHAR* Key;
		float Weight;
		float MinS;
		float MaxS;
	};
	const FPlantMix Mix[] = {
		{TEXT("vlkhcbxia"), 40.f, 0.8f, 1.2f},   // wild grass
		{TEXT("rbdoo"), 25.f, 0.8f, 1.3f},       // grass clumps
		{TEXT("rbpof"), 12.f, 0.9f, 1.3f},       // clover
		{TEXT("rbEkI"), 6.f, 0.8f, 1.1f},        // tall grass
		{TEXT("vmcobd0ja"), 3.f, 0.8f, 1.1f},    // poppies
		{TEXT("xchjef3ia"), 3.f, 0.8f, 1.1f},    // yellow flowers
		{TEXT("ucvobbbia"), 3.f, 0.8f, 1.1f},    // white everlasting
	};
	struct FPlantSets
	{
		TArray<UHierarchicalInstancedStaticMeshComponent*> Sets;
		float Weight;
		float MinS;
		float MaxS;
	};
	TArray<FPlantSets> RealPlants;
	float WeightSum = 0.f;
	for (const FPlantMix& M : Mix)
	{
		FPlantSets P{{}, M.Weight, M.MinS, M.MaxS};
		for (UStaticMesh* SM : WmLook::Meshes({FString(TEXT("/Plants/")), FString(TEXT("/SM_")) + M.Key}))
		{
			P.Sets.Add(WmLook::Scatter(Land, SM, false, false, Wm::Handheld() ? 45.f : 70.f));
		}
		if (P.Sets.Num())
		{
			WeightSum += M.Weight;
			RealPlants.Add(P);
		}
	}
	const bool bRealGrass = RealPlants.Num() > 0;
	UHierarchicalInstancedStaticMeshComponent* Tufts[] = {
		WmBuild::Instanced(Land, TEXT("Cone"), WmBuild::Hex(TEXT("6c9a3e")), false, false),
		WmBuild::Instanced(Land, TEXT("Cone"), WmBuild::Hex(TEXT("7fae48")), false, false),
		WmBuild::Instanced(Land, TEXT("Cone"), WmBuild::Hex(TEXT("557f31")), false, false),
	};
	const FVector FA = Wm::G2U(FieldX0, FieldZ0) / 100.f;
	const FVector FB = Wm::G2U(FieldX0 + FieldCW * Wm::CellM, FieldZ0 + FieldCH * Wm::CellM) / 100.f;
	const FBox2D FieldBox(FVector2D(FMath::Min(FA.X, FB.X) - 1, FMath::Min(FA.Y, FB.Y) - 1), FVector2D(FMath::Max(FA.X, FB.X) + 1, FMath::Max(FA.Y, FB.Y) + 1));
	const FBox2D HouseBox(FVector2D(H.X - 7.2f, H.Y - 7), FVector2D(H.X + 5, H.Y + 7));
	const int32 TuftCount = bRealGrass ? (Wm::Handheld() ? 26000 : 60000) : 14000;
	for (int32 i = 0; i < TuftCount; ++i)
	{
		const FVector2D P(R.FRandRange(-80.f, 80.f), R.FRandRange(-80.f, 80.f));
		const bool bPath = (FMath::Abs(P.Y) < 1.6f && P.X > -1.5f && P.X < Door.X + 1) || (FMath::Abs(P.X) < 1.6f && P.Y < 1.f && P.Y > -25.f);
		const FVector2D St(Wm::StandPos().X / 100.f, Wm::StandPos().Y / 100.f);
		const bool bStand = FMath::Abs(P.X - St.X) < 4.f && FMath::Abs(P.Y - St.Y) < 5.f;
		const bool bSilo = FVector2D::Distance(P, FVector2D(Wm::SiloPos().X, Wm::SiloPos().Y) / 100.f) < 9.f
			|| FVector2D::Distance(P, FVector2D(Wm::PumpPos().X, Wm::PumpPos().Y) / 100.f) < 4.f;
		const bool bStandPath = FMath::Abs(P.X - (StandFrontM.X - 1.f)) < 1.6f && P.Y > 0.f && P.Y < StandFrontM.Y;
		const FVector2D GateP(Wm::GatePos().X / 100.f, Wm::GatePos().Y / 100.f);
		const bool bYardPath = (FMath::Abs(P.Y - GateP.Y) < 1.4f && P.X > Door.X - 2.2f && P.X < GateP.X + 2.2f)
			|| (FMath::Abs(P.X - (Door.X - 1.f)) < 1.4f && P.Y > GateP.Y - 1.f && P.Y < 0.5f);
		const bool bYardBuilding = Wm::InYardM(P) && (P.Y < -13.5f || P.X > Wm::StyFenceX() / 100.f);   // coop, barn and the muddy sty
		const bool bPond = FVector2D::Distance(P, FVector2D(Wm::PondPos()) / 100.f) < Wm::PondR / 100.f + 1.8f
			|| Wm::OnDock(FVector(P.X * 100.f, P.Y * 100.f, 0.f));
		if (FieldBox.IsInside(P) || HouseBox.IsInside(P) || bPath || bStand || bStandPath || bSilo || bYardPath || bYardBuilding || bPond)
		{
			continue;
		}
		if (bRealGrass)
		{
			float Pick = R.FRandRange(0.f, WeightSum);
			const FPlantSets* Chosen = &RealPlants[0];
			for (const FPlantSets& PS : RealPlants)
			{
				Pick -= PS.Weight;
				if (Pick <= 0.f)
				{
					Chosen = &PS;
					break;
				}
			}
			const float Sc = R.FRandRange(Chosen->MinS, Chosen->MaxS);
			Chosen->Sets[R.RandHelper(Chosen->Sets.Num())]->AddInstance(
				FTransform(FRotator(0, R.FRandRange(0.f, 360.f), 0), FVector(P.X * 100.f, P.Y * 100.f, 0.f), FVector(Sc)), true);
			continue;
		}
		const float Ht = R.FRandRange(0.12f, 0.34f);
		const float Wd = R.FRandRange(0.04f, 0.08f);
		const FRotator Lean(R.FRandRange(-12.f, 12.f), R.FRandRange(0.f, 360.f), R.FRandRange(-12.f, 12.f));
		Tufts[R.RandHelper(3)]->AddInstance(FTransform(Lean, FVector(P.X * 100.f, P.Y * 100.f, Ht * 45.f), FVector(Wd, Wd, Ht)), true);
	}

	// ---- rocks on the outskirts
	{
		TArray<UStaticMesh*> Rocks = WmLook::Meshes({TEXT("/3D/"), TEXT("tjtsfbpfa_tier")});
		Rocks.Append(WmLook::Meshes({TEXT("/3D/"), TEXT("tbiv1_tier")}));
		for (int32 i = 0; i < 26 && Rocks.Num(); ++i)
		{
			const float Ang = R.FRandRange(0.f, 2.f * PI);
			const float Dist = R.FRandRange(60.f, 130.f);
			const float Sz = R.FRandRange(0.6f, 2.6f);
			UStaticMesh* Rock = Rocks[R.RandHelper(Rocks.Num())];
			const float RockYaw = R.FRandRange(0.f, 360.f);
			// rocks stay out of the yard and the farmland, so nothing blocks the tractor or the animals
			const FVector2D At = FVector2D(FMath::Cos(Ang), FMath::Sin(Ang)) * Dist;
			const FVector2D F0 = FVector2D(Wm::G2U(FieldX0, FieldZ0)) / 100.f;
			const FVector2D F1 = FVector2D(Wm::G2U(FieldX0 + FieldCW * Wm::CellM, FieldZ0 + FieldCH * Wm::CellM)) / 100.f;
			const FBox2D Farm(F0.ComponentMin(F1) - FVector2D(8.f), F0.ComponentMax(F1) + FVector2D(8.f));
			if (Wm::InYardM(At, 3.f) || Farm.IsInside(At) || FVector2D::Distance(At, FVector2D(Wm::PondPos()) / 100.f) < Wm::PondR / 100.f + 4.f)
			{
				continue;
			}
			WmLook::Prop(Land, Rock, FVector(Sz, 0, 0), FVector(At.X, At.Y, -0.15f), FRotator(0, RockYaw, 0));
		}
	}

	// ---- Rosa's market stand (east of the house, facing the path)
	{
		const FVector S = Wm::StandPos() / 100.f;
		const FLinearColor Boards = WmBuild::Hex(TEXT("b88a5a"));
		const FLinearColor Post = WmBuild::Hex(TEXT("7a5a3a"));
		WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(1.4f, 6.f, 1.1f), S + FVector(0, 0, 0.55f), Boards), TEXT("Painted_Planks"), 1.4f);
		WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(1.7f, 6.3f, 0.1f), S + FVector(0, 0, 1.15f), WmBuild::Hex(TEXT("9a6e44"))), TEXT("Painted_Planks"), 1.4f, FLinearColor(0.8f, 0.7f, 0.6f));
		for (float Y : {-2.95f, 2.95f})
		{
			WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(0.15f, 0.15f, 3.1f), S + FVector(-0.75f, Y, 1.55f), Post), TEXT("Painted_Planks"), 1.f, FLinearColor(0.6f, 0.5f, 0.4f));
			WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(0.15f, 0.15f, 3.7f), S + FVector(1.8f, Y, 1.85f), Post), TEXT("Painted_Planks"), 1.f, FLinearColor(0.6f, 0.5f, 0.4f));
		}
		// barrels and a hay bale beside the stand
		TArray<UStaticMesh*> Barrel = WmLook::Meshes({TEXT("/3D/"), TEXT("tmgpcg2fa_tier")});
		if (Barrel.Num())
		{
			WmLook::Prop(Land, Barrel[0], FVector(0, 0, 0.95f), S + FVector(0.3f, 4.0f, 0.f), FRotator(0, 20.f, 0));
			WmLook::Prop(Land, Barrel[0], FVector(0, 0, 0.95f), S + FVector(1.1f, 4.4f, 0.f), FRotator(0, 75.f, 0));
		}
		// striped awning, sloping down towards the customer
		for (int32 k = 0; k < 8; ++k)
		{
			const FLinearColor C = WmBuild::Hex(k % 2 == 0 ? TEXT("3f7d5a") : TEXT("f4efe2"));
			WmBuild::Part(Land, TEXT("Cube"), FVector(3.3f, 0.8f, 0.07f), S + FVector(0.55f, -2.8f + k * 0.8f, 3.45f), C, FRotator(12.f, 0, 0));
		}
		// crates of produce on the counter
		const TCHAR* Produce[] = {TEXT("e0b84a"), TEXT("b98a52"), TEXT("e07a1f"), TEXT("c8342b"), TEXT("8f6ad1")};
		for (int32 k = 0; k < 5; ++k)
		{
			if (k == 2)
			{
				continue;   // the middle of the counter stays clear so you can see Rosa
			}
			const float Y = -2.4f + k * 1.2f;
			TArray<UStaticMesh*> Crate = WmLook::Meshes({TEXT("/3D/"), TEXT("udribbjqx_tier")});
			TArray<UStaticMesh*> Pumpkin = WmLook::Meshes({TEXT("/3D/"), TEXT("tgmkaehpa_tier")});
			if (!Crate.Num() || !WmLook::Prop(Land, Crate[0], FVector(0.8f, 1.0f, 0.32f), S + FVector(0.05f, Y, 1.2f), FRotator::ZeroRotator, false))
			{
				WmBuild::Part(Land, TEXT("Cube"), FVector(0.8f, 1.0f, 0.32f), S + FVector(0.05f, Y, 1.36f), WmBuild::Hex(TEXT("c09a6a")));
			}
			for (int32 q = 0; q < 6; ++q)
			{
				if (k == 3 && Pumpkin.Num())   // one crate holds real pumpkins
				{
					const FVector Off(-0.22f + (q / 3) * 0.4f, -0.3f + (q % 3) * 0.3f, 1.45f);
					WmLook::Prop(Land, Pumpkin[0], FVector(0.26f, 0, 0), S + FVector(0.05f, Y, 0) + Off, FRotator(0, q * 61.f, 0), false);
					continue;
				}
				const FVector Off(-0.22f + (q / 3) * 0.4f, -0.3f + (q % 3) * 0.3f, 1.58f);
				WmBuild::Part(Land, TEXT("Sphere"), FVector(0.2f), S + FVector(0.05f, Y, 0) + Off, WmBuild::Hex(Produce[k]), FRotator::ZeroRotator, nullptr, false);
			}
		}
		// chalkboard sign hung between the front posts
		WmBuild::Part(Land, TEXT("Cube"), FVector(0.06f, 3.4f, 0.7f), S + FVector(-0.8f, 0, 2.62f), WmBuild::Hex(TEXT("e8dcc0")));
		WmBuild::Part(Land, TEXT("Cube"), FVector(0.06f, 3.2f, 0.55f), S + FVector(-0.83f, 0, 2.62f), WmBuild::Hex(TEXT("2f3b36")));
		UTextRenderComponent* Sign = NewObject<UTextRenderComponent>(Land);
		Sign->SetupAttachment(Land->GetRootComponent());
		Sign->SetText(FText::FromString(TEXT("Rosa's Market")));
		Sign->SetHorizontalAlignment(EHTA_Center);
		Sign->SetVerticalAlignment(EVRTA_TextCenter);
		Sign->SetWorldSize(34.f);
		Sign->SetTextRenderColor(FColor(244, 239, 226));
		Sign->SetRelativeLocation((S + FVector(-0.87f, 0, 2.62f)) * 100.f);
		Sign->SetRelativeRotation(FRotator(0, 180.f, 0));
		Sign->RegisterComponent();
		Land->AddInstanceComponent(Sign);

		// Rosa's order board: a cork board on legs beside the stand, with her note pinned on it
		{
			const FVector B = S + FVector(-1.1f, -3.9f, 0.f);
			const FRotator Face(0, 180.f, 0);   // facing the path, like the sign
			for (float Y : {-0.55f, 0.55f})
			{
				WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(0.1f, 0.1f, 1.9f), B + FVector(0.04f, Y, 0.95f), Post), TEXT("Painted_Planks"), 1.f, FLinearColor(0.6f, 0.5f, 0.4f));
			}
			WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(0.08f, 1.3f, 0.95f), B + FVector(0.f, 0.f, 1.35f), WmBuild::Hex(TEXT("6b4a2e"))), TEXT("Painted_Planks"), 1.f, FLinearColor(0.5f, 0.38f, 0.26f));
			WmBuild::Part(Land, TEXT("Cube"), FVector(0.03f, 1.16f, 0.8f), B + FVector(-0.045f, 0.f, 1.35f), WmBuild::Hex(TEXT("b98d5c")));   // cork
			WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(0.16f, 1.45f, 0.08f), B + FVector(0.f, 0.f, 1.86f), Post), TEXT("Painted_Planks"), 1.f, FLinearColor(0.6f, 0.5f, 0.4f));
			// a couple of old notes, and Rosa's order on top
			WmBuild::Part(Land, TEXT("Cube"), FVector(0.01f, 0.26f, 0.2f), B + FVector(-0.065f, 0.4f, 1.55f), WmBuild::Hex(TEXT("e9e1c8")), FRotator(0, 0, 6.f), nullptr, false);
			WmBuild::Part(Land, TEXT("Cube"), FVector(0.01f, 0.22f, 0.16f), B + FVector(-0.065f, -0.42f, 1.12f), WmBuild::Hex(TEXT("d9e4c8")), FRotator(0, 0, -5.f), nullptr, false);
			BoardNote = NewObject<USceneComponent>(Land);
			BoardNote->SetupAttachment(Land->GetRootComponent());
			BoardNote->SetRelativeLocation((B + FVector(-0.07f, -0.02f, 1.34f)) * 100.f);
			BoardNote->RegisterComponent();
			Land->AddInstanceComponent(BoardNote);
			WmBuild::Part(Land, TEXT("Cube"), FVector(0.01f, 0.5f, 0.62f), FVector::ZeroVector, WmBuild::Hex(TEXT("f6f0e0")), FRotator::ZeroRotator, BoardNote, false);
			WmBuild::Part(Land, TEXT("Sphere"), FVector(0.035f), FVector(-0.02f, 0.f, 0.27f), WmBuild::Hex(TEXT("c8342b")), FRotator::ZeroRotator, BoardNote, false);   // pin
			BoardText = NewObject<UTextRenderComponent>(Land);
			BoardText->SetupAttachment(BoardNote);
			BoardText->SetHorizontalAlignment(EHTA_Center);
			BoardText->SetVerticalAlignment(EVRTA_TextCenter);
			BoardText->SetWorldSize(7.f);
			BoardText->SetTextRenderColor(FColor(14, 10, 6));
			BoardText->SetRelativeLocation(FVector(-1.2f, 0.f, -1.f));
			BoardText->SetRelativeRotation(Face);
			BoardText->RegisterComponent();
			Land->AddInstanceComponent(BoardText);
		}

		// Rosa, behind the counter
		const FVector RosaM = S + FVector(0.95f, 0.f, 0.3f);   // on a step behind the counter
		WmBuild::Part(Land, TEXT("Cube"), FVector(0.8f, 1.2f, 0.3f), S + FVector(0.95f, 0.f, 0.15f), WmBuild::Hex(TEXT("8a6a45")));
		// the photoreal MetaHuman when she's been built (Content/Fab/MetaHuman, not in git), else a figure of shapes
		if (!SpawnRosaMetaHuman(GetWorld(), RosaM * 100.f, 90.f))
		{
			const FLinearColor Skin = WmBuild::Hex(TEXT("c99872"));
			const FLinearColor Hair = WmBuild::Hex(TEXT("4a2c20"));
			WmBuild::Part(Land, TEXT("Cone"), FVector(0.62f, 0.62f, 1.0f), RosaM + FVector(0, 0, 0.5f), WmBuild::Hex(TEXT("2f5d50")));
			WmBuild::Part(Land, TEXT("Cylinder"), FVector(0.4f, 0.46f, 0.6f), RosaM + FVector(0, 0, 1.2f), WmBuild::Hex(TEXT("e0956f")));
			WmBuild::Part(Land, TEXT("Cube"), FVector(0.04f, 0.36f, 0.62f), RosaM + FVector(-0.22f, 0, 1.05f), WmBuild::Hex(TEXT("f4efe2")));
			for (float Y : {-0.26f, 0.26f})
			{
				WmBuild::Part(Land, TEXT("Cylinder"), FVector(0.11f, 0.11f, 0.5f), RosaM + FVector(-0.12f, Y, 1.22f), WmBuild::Hex(TEXT("e0956f")), FRotator(-25.f, 0, 0));
				WmBuild::Part(Land, TEXT("Sphere"), FVector(0.11f), RosaM + FVector(-0.24f, Y, 0.99f), Skin);
			}
			WmBuild::Part(Land, TEXT("Cylinder"), FVector(0.12f, 0.12f, 0.12f), RosaM + FVector(0, 0, 1.55f), Skin);
			WmBuild::Part(Land, TEXT("Sphere"), FVector(0.28f, 0.26f, 0.3f), RosaM + FVector(0, 0, 1.73f), Skin);
			WmBuild::Part(Land, TEXT("Sphere"), FVector(0.3f, 0.29f, 0.26f), RosaM + FVector(0.04f, 0, 1.8f), Hair);
			WmBuild::Part(Land, TEXT("Sphere"), FVector(0.15f), RosaM + FVector(0.14f, 0, 1.9f), Hair);
			for (float Y : {-0.055f, 0.055f})
			{
				WmBuild::Part(Land, TEXT("Sphere"), FVector(0.03f), RosaM + FVector(-0.13f, Y, 1.75f), WmBuild::Hex(TEXT("2a1c16")), FRotator::ZeroRotator, nullptr, false);
			}
		}
	}

	// ---- grain silo and fuel pump, east of the market
	{
		const FVector S = Wm::SiloPos() / 100.f;
		const FLinearColor Steel = WmBuild::Hex(TEXT("c9ced3"));
		const FLinearColor Ring = WmBuild::Hex(TEXT("9aa0a6"));
		const FLinearColor SteelTint(1.1f, 1.12f, 1.15f);
		WmLook::Skin(WmBuild::Part(Land, TEXT("Cylinder"), FVector(7.6f, 7.6f, 12.f), S + FVector(0, 0, 6.f), Steel), TEXT("Scratched_Painted_Metal"), 2.5f, SteelTint, 0.7f);
		WmLook::Skin(WmBuild::Part(Land, TEXT("Cone"), FVector(8.0f, 8.0f, 2.6f), S + FVector(0, 0, 13.3f), Steel), TEXT("Scratched_Painted_Metal"), 2.5f, SteelTint, 0.7f);
		for (float Z : {2.f, 4.5f, 7.f, 9.5f})
		{
			WmLook::Skin(WmBuild::Part(Land, TEXT("Cylinder"), FVector(7.72f, 7.72f, 0.12f), S + FVector(0, 0, Z), Ring, FRotator::ZeroRotator, nullptr, false), TEXT("Rusty_Metal_Sheet"), 1.f, FLinearColor(0.8f, 0.8f, 0.8f));
		}
		WmLook::Skin(WmBuild::Part(Land, TEXT("Cylinder"), FVector(7.9f, 7.9f, 0.4f), S + FVector(0, 0, 0.2f), Ring), TEXT("Gravel_on_Soil"), 1.f, FLinearColor(0.6f, 0.6f, 0.6f));   // concrete footing
		// unloading pit with a yellow auger leaning to the top
		WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(3.f, 3.f, 0.1f), S + FVector(-5.5f, 0, 0.03f), WmBuild::Hex(TEXT("4a4a46")), FRotator::ZeroRotator, nullptr, false), TEXT("Gravel_on_Soil"), 1.5f);
		WmLook::Skin(WmBuild::Part(Land, TEXT("Cylinder"), FVector(18.f, 18.f, 0.04f), S + FVector(0, 0, 0.0f), WmBuild::Hex(TEXT("8b8478")), FRotator::ZeroRotator, nullptr, false), TEXT("Gravel_on_Soil"), 1.5f);
		{
			TArray<UStaticMesh*> Hay = WmLook::Meshes({TEXT("/3D/"), TEXT("rlCay_tier")});
			if (Hay.Num())
			{
				for (int32 h = 0; h < 4; ++h)
				{
					WmLook::Prop(Land, Hay[0], FVector(0, 0, 1.45f), S + FVector(2.f + h * 1.7f, 7.f + (h % 2) * 0.4f, 0.f), FRotator(0, h * 37.f, 0));
				}
			}
		}
		WmLook::Skin(WmBuild::Part(Land, TEXT("Cylinder"), FVector(0.5f, 0.5f, 10.f), S + FVector(-4.f, 0, 5.5f), WmBuild::Hex(TEXT("d9b23a")), FRotator(-22.f, 0, 0), nullptr, false),
			TEXT("Scratched_Painted_Metal"), 1.f, WmBuild::Hex(TEXT("d9b23a")) * 1.3f, 0.6f);
		UTextRenderComponent* Label = NewObject<UTextRenderComponent>(Land);
		Label->SetupAttachment(Land->GetRootComponent());
		Label->SetText(FText::FromString(TEXT("GRAIN")));
		Label->SetHorizontalAlignment(EHTA_Center);
		Label->SetWorldSize(110.f);
		Label->SetTextRenderColor(FColor(60, 90, 110));
		Label->SetRelativeLocation((S + FVector(-3.85f, 0, 8.3f)) * 100.f);
		Label->SetRelativeRotation(FRotator(0, 180.f, 0));
		Label->RegisterComponent();
		Land->AddInstanceComponent(Label);

		const FVector P = Wm::PumpPos() / 100.f;
		const FLinearColor Red = WmBuild::Hex(TEXT("c23b2e"));
		WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(1.6f, 1.6f, 0.15f), P + FVector(0, 0, 0.07f), WmBuild::Hex(TEXT("8b8478"))), TEXT("Gravel_on_Soil"), 1.f, FLinearColor(0.7f, 0.7f, 0.7f));
		WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(0.5f, 0.7f, 1.7f), P + FVector(0, 0, 1.0f), Red), TEXT("Scratched_Painted_Metal"), 0.8f, Red * 1.3f, 0.6f);
		WmBuild::Part(Land, TEXT("Cube"), FVector(0.06f, 0.5f, 0.35f), P + FVector(-0.27f, 0, 1.45f), WmBuild::Hex(TEXT("f1ead6")));
		WmBuild::Part(Land, TEXT("Cube"), FVector(0.25f, 0.12f, 0.35f), P + FVector(-0.3f, 0.42f, 1.1f), WmBuild::Hex(TEXT("2a2a2a")));
		WmLook::Skin(WmBuild::Part(Land, TEXT("Cylinder"), FVector(0.05f, 0.05f, 1.0f), P + FVector(-0.35f, 0.4f, 0.6f), WmBuild::Hex(TEXT("2a2a2a")), FRotator(0, 0, 15.f), nullptr, false), TEXT("Dirty_Rubber"), 0.5f, FLinearColor(0.12f, 0.12f, 0.12f));
		// diesel tank on legs
		WmLook::Skin(WmBuild::Part(Land, TEXT("Cylinder"), FVector(1.4f, 1.4f, 3.2f), P + FVector(1.8f, 2.2f, 1.6f), Red, FRotator(0, 0, 90.f)), TEXT("Scratched_Painted_Metal"), 1.2f, Red * 1.3f, 0.6f);
		for (float Y : {1.f, 3.4f})
		{
			WmLook::Skin(WmBuild::Part(Land, TEXT("Cube"), FVector(0.15f, 0.15f, 0.9f), P + FVector(1.8f, Y, 0.45f), WmBuild::Hex(TEXT("2a2a2a"))), TEXT("Rusty_Metal_Sheet"), 0.6f, FLinearColor(0.7f, 0.7f, 0.7f));
		}
	}

	// ---- the tractor, parked by the house
	Tractor = W->SpawnActor<AWmTractor>(AWmTractor::StaticClass(), FTransform::Identity, SP);
	Tractor->Place(bHasTractorPos ? TractorPos : Wm::TractorStart(), bHasTractorPos ? TractorYaw : -90.f);
	Tractor->SetImplement(EWmImplement(TractorImplement));

	// ---- the fishing pond, out in the meadow west of the farm
	Pond = W->SpawnActor<AWmPond>(AWmPond::StaticClass(), FTransform::Identity, SP);
	Pond->Build();

	// ---- the woodlot north-west of the house, and the workbench by the door
	Woodlot = W->SpawnActor<AWmWoodlot>(AWmWoodlot::StaticClass(), FTransform::Identity, SP);
	Woodlot->Build();
	SyncDecor();

	// ---- the animal yard behind the house
	Yard = W->SpawnActor<AWmYard>(AWmYard::StaticClass(), FTransform::Identity, SP);
	Yard->Setup(this);

	// ---- the Home field
	Field = W->SpawnActor<AWmField>(AWmField::StaticClass(), FTransform::Identity, SP);
	Field->Setup(this, FieldX0, FieldZ0, FieldCW, FieldCH);
}

// ---------------------------------------------------------------- rules

int32 AWmGameMode::Season(int32 ForDay) const
{
	const int32 D = ForDay < 0 ? Day : ForDay;
	return ((D - 1) / 7) % 4;
}

FString AWmGameMode::SeasonName() const
{
	return SeasonNames[Season()];
}

bool AWmGameMode::IsRipe(const FWmCell& C) const
{
	const FWmCrop* Crop = Crops.Find(C.C);
	return C.S == 2 && !C.D && Crop && C.G >= Crop->Days;
}

bool AWmGameMode::CropUnlocked(const FString& Key) const
{
	const FWmCrop* C = Crops.Find(Key);
	return C && (C->Skill.IsEmpty() || HasSkill(C->Skill));
}

bool AWmGameMode::InSeason(const FString& Key) const
{
	const FWmCrop* C = Crops.Find(Key);
	return C && C->Seasons.Contains(SeasonKeys[Season()]);
}

void AWmGameMode::NextSeed()
{
	if (CropOrder.IsEmpty())
	{
		return;
	}
	int32 i = CropOrder.IndexOfByKey(SelSeed);
	for (int32 n = 0; n < CropOrder.Num(); ++n)
	{
		i = (i + 1) % CropOrder.Num();
		if (CropUnlocked(CropOrder[i]))
		{
			SelSeed = CropOrder[i];
			return;
		}
	}
}

FString AWmGameMode::Act(int32 Index, EWmTool Tool)
{
	if (!Cells.IsValidIndex(Index))
	{
		return TEXT("");
	}
	FWmCell& C = Cells[Index];
	const FWmCrop* Crop = Crops.Find(C.C);
	FString Msg;
	bool bChanged = false;

	switch (Tool)
	{
	case EWmTool::Hoe:
		if (C.S == 0 || C.S == 3 || (C.S == 2 && C.D))
		{
			C = FWmCell();
			C.S = 1;
			bChanged = true;
		}
		else if (C.S == 2)
		{
			Msg = TEXT("Something is growing here.");
		}
		break;

	case EWmTool::Seeds:
	{
		const FWmCrop* Seed = Crops.Find(SelSeed);
		if (C.S != 1)
		{
			Msg = C.S == 2 ? TEXT("Already sown.") : TEXT("Hoe the ground first.");
		}
		else if (!Seed || !CropUnlocked(SelSeed))
		{
			Msg = TEXT("You can't sow that yet.");
		}
		else if (!InSeason(SelSeed))
		{
			Msg = FString::Printf(TEXT("%s won't grow in %s."), *Seed->Name, *SeasonName());
		}
		else if (Seeds.FindRef(SelSeed) <= 0)
		{
			Msg = FString::Printf(TEXT("You're out of %s seeds."), *Seed->Name);
		}
		else
		{
			Seeds.FindOrAdd(SelSeed) -= 1;
			C.S = 2;
			C.C = SelSeed;
			C.G = 0.f;
			C.D = false;
			C.W = bRain;
			bChanged = true;
		}
		break;
	}

	case EWmTool::Can:
		if (C.S == 2 && !C.W && !C.D)
		{
			C.W = true;
			bChanged = true;
		}
		else if (C.S == 2 && C.W)
		{
			Msg = TEXT("Already watered today.");
		}
		else
		{
			Msg = TEXT("Water what you've sown.");
		}
		break;

	case EWmTool::Fert:
	{
		const FWmFert* F = FertDefs.Find(SelFert);
		if (C.S != 2 || C.D)
		{
			Msg = TEXT("Fertilize what you've sown.");
		}
		else if (!C.F.IsEmpty())
		{
			Msg = TEXT("Already fertilized.");
		}
		else if (!F || !FertUnlocked(SelFert))
		{
			Msg = TEXT("You haven't learned to make that yet.");
		}
		else if (Ferts.FindRef(SelFert) <= 0)
		{
			Msg = FString::Printf(TEXT("You're out of %s. Rosa sells it."), *F->Name);
		}
		else
		{
			Ferts.FindOrAdd(SelFert) -= 1;
			C.F = SelFert;
			bChanged = true;
		}
		break;
	}

	case EWmTool::Hand:
		if (IsRipe(C) && Crop)
		{
			const int32 N = HarvestYield(C);
			Inv.FindOrAdd(C.C) += N;
			Harvested += N;
			GainXp(N * 0.15);
			Msg = FString::Printf(TEXT("+%d %s"), N, *Crop->Name);
			C = FWmCell();
			C.S = 3;
			bChanged = true;
		}
		else if (C.S == 2 && C.D)
		{
			C = FWmCell();
			C.S = 3;
			Msg = TEXT("You clear the withered plants.");
			bChanged = true;
		}
		else if (C.S == 2)
		{
			Msg = TEXT("Not ripe yet.");
		}
		break;

	default:
		break;
	}

	if (bChanged && Field)
	{
		Field->RefreshAll();
	}
	return Msg;
}

FString AWmGameMode::Hint(int32 Index, EWmTool Tool) const
{
	if (!Cells.IsValidIndex(Index))
	{
		return TEXT("");
	}
	const FWmCell& C = Cells[Index];
	const FWmCrop* Crop = Crops.Find(C.C);
	if (C.S == 2 && Crop)
	{
		if (C.D)
		{
			return Tool == EWmTool::Hoe || Tool == EWmTool::Hand ? TEXT("Clear the withered plants") : TEXT("i:Withered by frost");
		}
		if (IsRipe(C))
		{
			return Tool == EWmTool::Hand ? FString::Printf(TEXT("Harvest %s"), *Crop->Name) : FString::Printf(TEXT("i:%s are ripe: use your hands (4)"), *Crop->Name);
		}
		if (Tool == EWmTool::Can && !C.W)
		{
			return FString::Printf(TEXT("Water the %s"), *Crop->Name);
		}
		if (Tool == EWmTool::Fert && C.F.IsEmpty())
		{
			const FWmFert* F = FertDefs.Find(SelFert);
			return F ? FString::Printf(TEXT("Spread %s (%d bags)"), *F->Name, Ferts.FindRef(SelFert)) : TEXT("");
		}
		const int32 Left = FMath::Max(1, FMath::CeilToInt((Crop->Days - C.G) / GrowthPerNight(true, C.F) - 1e-3f));
		const FWmFert* F = FertDefs.Find(C.F);
		return FString::Printf(TEXT("i:%s, %s%s, ripe in about %d night%s if watered"), *Crop->Name, C.W ? TEXT("watered") : TEXT("dry"),
			F ? *(TEXT(", ") + F->Name.ToLower()) : TEXT(""), Left, Left == 1 ? TEXT("") : TEXT("s"));
	}
	switch (Tool)
	{
	case EWmTool::Hoe:
		return C.S == 1 ? TEXT("i:Hoed soil: ready to sow (2)") : TEXT("Hoe the ground");
	case EWmTool::Seeds:
		if (C.S == 1)
		{
			const FWmCrop* Seed = Crops.Find(SelSeed);
			return Seed ? FString::Printf(TEXT("Sow %s (%d left)"), *Seed->Name, Seeds.FindRef(SelSeed)) : TEXT("");
		}
		return TEXT("i:Hoe the ground first (1)");
	case EWmTool::Can:
		return TEXT("i:Nothing to water here");
	case EWmTool::Fert:
		return TEXT("i:Fertilizer goes on sown crops");
	default:
		return C.S == 3 ? TEXT("i:Stubble: hoe it to sow again") : TEXT("");
	}
}

// ---------------------------------------------------------------- market

double AWmGameMode::Price(const FString& Item) const
{
	double P = BasePrice.FindRef(Item) * PriceMult.FindRef(Item) * (1.0 + Friend / 1000.0);   // friends get a little more
	if (HasSkill(TEXT("silver_tongue")))
	{
		P *= 1.08;
	}
	if (HasSkill(TEXT("master_grower")) && Crops.Contains(Item))
	{
		P *= 1.15;
	}
	if (HasSkill(TEXT("best_in_show")) && (Item == TEXT("egg") || Item == TEXT("milk") || Item == TEXT("wool") || Item == TEXT("truffle")))
	{
		P *= 1.25;
	}
	return P;
}

int32 AWmGameMode::Trend(const FString& Item) const
{
	const double A = PriceMult.FindRef(Item);
	const double B = PrevMult.Contains(Item) ? PrevMult.FindRef(Item) : A;
	return A > B + 0.02 ? 1 : (A < B - 0.02 ? -1 : 0);
}

void AWmGameMode::RollPrices()
{
	// Prices drift a little every morning and stay between 80% and 125% of the base price.
	for (const auto& P : BasePrice)
	{
		const double Prev = PriceMult.Contains(P.Key) ? PriceMult[P.Key] : 1.0;
		PrevMult.Add(P.Key, Prev);
		PriceMult.Add(P.Key, FMath::Clamp(Prev + FMath::FRandRange(-0.14, 0.14), 0.8, 1.25));
	}
}

FString AWmGameMode::Sell(const FString& Item, int32 N)
{
	N = FMath::Min(N, Inv.FindRef(Item));
	if (N <= 0)
	{
		return TEXT("Nothing to sell.");
	}
	const double V = Price(Item) * N;
	Inv.FindOrAdd(Item) -= N;
	Money += V;
	Earned += V;
	GainXp(V / 25.0);
	return FString::Printf(TEXT("Sold %d %s for %s."), N, *ItemNames.FindRef(Item).ToLower(), *Wm::MoneyText(V));
}

FString AWmGameMode::SellAll()
{
	double Total = 0.0;
	for (auto& P : Inv)
	{
		if (P.Value > 0 && BasePrice.Contains(P.Key))
		{
			Total += Price(P.Key) * P.Value;
			P.Value = 0;
		}
	}
	if (Total <= 0.0)
	{
		return TEXT("Nothing to sell.");
	}
	Money += Total;
	Earned += Total;
	GainXp(Total / 25.0);
	return FString::Printf(TEXT("Sold everything for %s."), *Wm::MoneyText(Total));
}

FString AWmGameMode::BuySeeds(const FString& Crop, int32 N)
{
	const FWmCrop* C = Crops.Find(Crop);
	if (!C || !CropUnlocked(Crop) || N <= 0)
	{
		return TEXT("Rosa doesn't have those seeds yet.");
	}
	const double Cost = SeedCost(Crop) * N;
	if (Money + 0.001 < Cost)
	{
		return FString::Printf(TEXT("Not enough money. You need %s."), *Wm::MoneyText(Cost));
	}
	Money -= Cost;
	Seeds.FindOrAdd(Crop) += N;
	return FString::Printf(TEXT("Bought %d %s seeds for %s."), N, *C->Name.ToLower(), *Wm::MoneyText(Cost));
}

FString AWmGameMode::RosaGreeting() const
{
	if (RosaLines.IsEmpty())
	{
		return TEXT("Rosa: Hello, neighbour!");
	}
	return TEXT("Rosa: ") + RosaLines[Day % RosaLines.Num()];
}

TArray<FWmMenuRow> AWmGameMode::MarketRows(int32 BuyQty) const
{
	TArray<FWmMenuRow> Rows;
	auto Heading = [&Rows](const FString& Text) {
		FWmMenuRow R;
		R.Label = Text;
		R.bHeading = true;
		R.bEnabled = false;
		Rows.Add(R);
	};

	Heading(FString::Printf(TEXT("Rosa  -  %s  (%d / 100)"), *FriendLabel(), Friend));
	{
		FWmMenuRow R;
		R.Kind = FWmMenuRow::Deliver;
		if (Order.IsSet())
		{
			const int32 Have = Inv.FindRef(Order.Item);
			const int32 Left = FMath::Max(0, Order.Due - Day);
			R.Label = FString::Printf(TEXT("Deliver her order: %d %s"), Order.Qty, *ItemNames.FindRef(Order.Item).ToLower());
			R.Right = FString::Printf(TEXT("%s   %s   have %d"), *Wm::MoneyText(Order.Reward), Left == 0 ? TEXT("due today") : *FString::Printf(TEXT("%d day%s left"), Left, Left == 1 ? TEXT("") : TEXT("s")), Have);
			R.bEnabled = Have >= Order.Qty;
		}
		else
		{
			R.Label = TEXT("No order today. She posts a new one every couple of days.");
			R.bEnabled = false;
			R.Kind = FWmMenuRow::Close;
		}
		Rows.Add(R);
		FWmMenuRow T;
		T.Kind = FWmMenuRow::Talk;
		T.Label = TalkedDay == Day ? TEXT("Chat with Rosa  (done for today)") : TEXT("Chat with Rosa");
		T.Right = TEXT("15 min");
		T.bEnabled = TalkedDay != Day;
		Rows.Add(T);
	}

	Heading(TEXT("Sell your harvest"));
	double Total = 0.0;
	TArray<FWmMenuRow> Items;
	for (const FString& K : SellOrder())
	{
		const int32 N = Inv.FindRef(K);
		if (N <= 0)
		{
			continue;
		}
		Total += Price(K) * N;
		FWmMenuRow R;
		R.Kind = FWmMenuRow::Sell;
		R.Key = K;
		const int32 T = Trend(K);
		R.Label = FString::Printf(TEXT("%s  x%d"), *ItemNames.FindRef(K), N);
		R.Right = FString::Printf(TEXT("%s each %s"), *Wm::MoneyText(Price(K), 2), T > 0 ? TEXT("(up)") : (T < 0 ? TEXT("(down)") : TEXT("")));
		Items.Add(R);
	}
	FWmMenuRow All;
	All.Kind = FWmMenuRow::SellAll;
	All.Label = TEXT("Sell everything");
	All.Right = Total > 0 ? Wm::MoneyText(Total) : TEXT("");
	All.bEnabled = Total > 0;
	Rows.Add(All);
	if (Items.IsEmpty())
	{
		FWmMenuRow None;
		None.Label = TEXT("Nothing to sell yet. Harvest ripe crops, or collect eggs, milk, truffles and wool.");
		None.bEnabled = false;
		Rows.Add(None);
	}
	Rows.Append(Items);

	Heading(FString::Printf(TEXT("Buy seeds  (left / right: %d at a time)"), BuyQty));
	for (const FString& K : CropOrder)
	{
		if (!CropUnlocked(K))
		{
			continue;
		}
		const FWmCrop& C = Crops[K];
		const double Cost = SeedCost(K) * BuyQty;
		FWmMenuRow R;
		R.Kind = FWmMenuRow::Buy;
		R.Key = K;
		R.Label = FString::Printf(TEXT("Seeds: %s  x%d%s"), *C.Name, BuyQty, InSeason(K) ? TEXT("") : TEXT("  (out of season)"));
		R.Right = FString::Printf(TEXT("%s   have %d"), *Wm::MoneyText(Cost), Seeds.FindRef(K));
		R.bEnabled = Money + 0.001 >= Cost;
		Rows.Add(R);
	}

	Heading(FString::Printf(TEXT("Fertilizer  (tool 5, %d bags at a time)"), BuyQty));
	for (const FString& K : FertOrder)
	{
		if (!FertUnlocked(K))
		{
			continue;
		}
		const FWmFert& F = FertDefs[K];
		const double Cost = F.Price * BuyQty;
		FWmMenuRow R;
		R.Kind = FWmMenuRow::BuyFert;
		R.Key = K;
		R.Label = FString::Printf(TEXT("%s  x%d"), *F.Name, BuyQty);
		R.Right = FString::Printf(TEXT("%s   have %d"), *Wm::MoneyText(Cost), Ferts.FindRef(K));
		R.bEnabled = Money + 0.001 >= Cost;
		Rows.Add(R);
	}

	Heading(TEXT("Animals  (they live in the yard behind the house)"));
	{
		const double Cost = FeedPrice * BuyQty;
		FWmMenuRow R;
		R.Kind = FWmMenuRow::BuyFeed;
		R.Label = FString::Printf(TEXT("Animal feed  x%d scoops"), BuyQty);
		R.Right = FString::Printf(TEXT("%s   have %d"), *Wm::MoneyText(Cost), Feed);
		R.bEnabled = Money + 0.001 >= Cost;
		Rows.Add(R);
	}
	for (const FString& K : Wm::AnimalKinds())
	{
		const FWmAnimalDef* A = Animals.Find(K);
		if (!A)
		{
			continue;
		}
		const int32 Have = Herd.FindRef(K);
		FWmMenuRow R;
		R.Kind = FWmMenuRow::BuyAnimal;
		R.Key = K;
		const int32 Max = MaxOf(K);
		R.Label = Have >= Max ? FString::Printf(TEXT("%s  (full)"), *A->Name) : A->Name;
		R.Right = FString::Printf(TEXT("%s   have %d/%d"), *Wm::MoneyText(A->Price), Have, Max);
		R.bEnabled = Have < Max && Money + 0.001 >= A->Price;
		Rows.Add(R);
	}

	const double SprayerPrice = ImplementPrice.FindRef(TEXT("sprayer"));
	if (!bSprayerOwned || HopperCap < HopperMax)
	{
		Heading(TEXT("Farm equipment"));
	}
	if (!bSprayerOwned)
	{
		FWmMenuRow R;
		R.Kind = FWmMenuRow::Upgrade;
		R.Key = TEXT("sprayer");
		R.Label = TEXT("Water sprayer for the tractor");
		R.Right = Wm::MoneyText(SprayerPrice);
		R.bEnabled = Money + 0.001 >= SprayerPrice;
		Rows.Add(R);
	}
	if (HopperCap < HopperMax)
	{
		FWmMenuRow R;
		R.Kind = FWmMenuRow::Upgrade;
		R.Key = TEXT("hopper");
		R.Label = FString::Printf(TEXT("Bigger grain hopper  (%d -> %d)"), HopperCap, FMath::Min(HopperCap + HopperUpgradeAdds, HopperMax));
		R.Right = Wm::MoneyText(HopperUpgradePrice);
		R.bEnabled = Money + 0.001 >= HopperUpgradePrice;
		Rows.Add(R);
	}

	FWmMenuRow Close;
	Close.Kind = FWmMenuRow::Close;
	Close.Label = TEXT("Goodbye, Rosa");
	Rows.Add(Close);
	return Rows;
}

FString AWmGameMode::MarketAct(const FWmMenuRow& Row, int32 BuyQty)
{
	switch (Row.Kind)
	{
	case FWmMenuRow::SellAll: return SellAll();
	case FWmMenuRow::Sell: return Sell(Row.Key, Inv.FindRef(Row.Key));
	case FWmMenuRow::Buy: return BuySeeds(Row.Key, BuyQty);
	case FWmMenuRow::BuyFeed: return BuyFeed(BuyQty);
	case FWmMenuRow::BuyAnimal: return BuyAnimal(Row.Key);
	case FWmMenuRow::BuyFert: return BuyFert(Row.Key, BuyQty);
	case FWmMenuRow::Talk: return TalkRosa();
	case FWmMenuRow::Deliver: return DeliverOrder();
	case FWmMenuRow::Upgrade:
	{
		const bool bSprayer = Row.Key == TEXT("sprayer");
		if ((bSprayer && bSprayerOwned) || (!bSprayer && HopperCap >= HopperMax))
		{
			return TEXT("");
		}
		const double Cost = bSprayer ? ImplementPrice.FindRef(TEXT("sprayer")) : HopperUpgradePrice;
		if (Money + 0.001 < Cost)
		{
			return FString::Printf(TEXT("Not enough money. You need %s."), *Wm::MoneyText(Cost));
		}
		Money -= Cost;
		if (bSprayer)
		{
			bSprayerOwned = true;
			return TEXT("The water sprayer is yours! Pick it in the tractor with 4 (RB).");
		}
		HopperCap = FMath::Min(HopperCap + HopperUpgradeAdds, HopperMax);
		return FString::Printf(TEXT("Your hopper now holds %d."), HopperCap);
	}
	default: return TEXT("");
	}
}

// ---------------------------------------------------------------- machines

bool AWmGameMode::ImplementOwned(EWmImplement I) const
{
	return I != EWmImplement::Sprayer || bSprayerOwned;
}

int32 AWmGameMode::HopperTotal() const
{
	int32 N = 0;
	for (const auto& P : Hopper)
	{
		N += P.Value;
	}
	return N;
}

bool AWmGameMode::MachineAct(int32 Index, EWmImplement I)
{
	if (!Cells.IsValidIndex(Index))
	{
		return false;
	}
	FWmCell& C = Cells[Index];
	switch (I)
	{
	case EWmImplement::Plow:
		if (!(C.S == 0 || C.S == 3 || (C.S == 2 && C.D)))
		{
			return false;
		}
		C = FWmCell();
		C.S = 1;
		break;

	case EWmImplement::Seeder:
	{
		if (C.S != 1)
		{
			return false;
		}
		const FWmCrop* Seed = Crops.Find(SelSeed);
		if (!Seed || !CropUnlocked(SelSeed))
		{
			return false;
		}
		if (!InSeason(SelSeed))
		{
			SayOnce(TEXT("seeder_season"), FString::Printf(TEXT("%s won't grow in %s. Press Q (Y) to pick another seed."), *Seed->Name, *SeasonName()), 10.f);
			return false;
		}
		if (Seeds.FindRef(SelSeed) <= 0)
		{
			SayOnce(TEXT("seeder_empty"), FString::Printf(TEXT("The seeder is out of %s seeds. Buy more at Rosa's stand."), *Seed->Name.ToLower()), 10.f);
			return false;
		}
		Seeds.FindOrAdd(SelSeed) -= 1;
		C.S = 2;
		C.C = SelSeed;
		C.G = 0.f;
		C.D = false;
		C.W = bRain;
		break;
	}

	case EWmImplement::Harvester:
	{
		if (C.S == 2 && C.D)
		{
			C = FWmCell();
			C.S = 3;
			break;
		}
		const FWmCrop* Crop = Crops.Find(C.C);
		if (!Crop || !IsRipe(C))
		{
			return false;
		}
		const int32 N = HarvestYield(C);
		if (HopperTotal() + N > HopperCap)
		{
			SayOnce(TEXT("hopper_full"), TEXT("The hopper is full. Unload it at the silo."), 10.f);
			return false;
		}
		Hopper.FindOrAdd(C.C) += N;
		Harvested += N;
		GainXp(N * 0.15);
		C = FWmCell();
		C.S = 3;
		break;
	}

	case EWmImplement::Sprayer:
		if (!bSprayerOwned || C.S != 2 || C.W || C.D)
		{
			return false;
		}
		C.W = true;
		break;

	default:
		return false;
	}
	if (Field)
	{
		Field->RefreshAll();
	}
	return true;
}

FString AWmGameMode::UnloadHopper()
{
	const int32 Total = HopperTotal();
	if (Total <= 0)
	{
		return TEXT("");
	}
	for (const auto& P : Hopper)
	{
		Inv.FindOrAdd(P.Key) += P.Value;
	}
	Hopper.Reset();
	return FString::Printf(TEXT("Unloaded %d into the silo. Sell it at Rosa's stand."), Total);
}

bool AWmGameMode::Refuel(float Percent)
{
	constexpr double PricePerPercent = 1.5;
	float Need = FMath::Min(Percent, 100.f - Fuel);
	Need = FMath::Min(Need, float(Money / PricePerPercent));
	if (Need <= 0.0001f)
	{
		return Fuel >= 99.99f;
	}
	Fuel += Need;
	Money -= Need * PricePerPercent;
	return true;
}

void AWmGameMode::SayOnce(const FString& Key, const FString& Msg, float Cooldown)
{
	const double Now = FPlatformTime::Seconds();
	if (const double* At = SaidAt.Find(Key))
	{
		if (Now - *At < Cooldown)
		{
			return;
		}
	}
	SaidAt.Add(Key, Now);
	Say(Msg, 4.f);
}

void AWmGameMode::Say(const FString& Msg, float Seconds)
{
	UE_LOG(LogWillowmere, Log, TEXT("Message: %s"), *Msg);
	FWmToast T;
	T.Text = Msg;
	T.Until = FPlatformTime::Seconds() + Seconds;
	Toasts.Add(T);
	while (Toasts.Num() > 4)
	{
		Toasts.RemoveAt(0);
	}
}

void AWmGameMode::Sleep()
{
	NewDay(false);
	SleepFade = 2.f;
}

void AWmGameMode::NewDay(bool bPassedOut)
{
	const int32 OldSeason = Season();
	const bool bWinterComing = Season(Day + 1) == 3 && OldSeason != 3;
	int32 Grown = 0;
	for (FWmCell& C : Cells)
	{
		if (C.S == 2 && !C.D)
		{
			const bool bWasRipe = IsRipe(C);
			C.G += GrowthPerNight(C.W, C.F);   // watered crops grow twice as fast; skills and fertilizer add more
			if (!bWasRipe)
			{
				++Grown;
			}
			if (bWinterComing)
			{
				C.D = true;
			}
		}
		C.W = false;
	}
	++Day;
	Time = bPassedOut ? 480.f : Wm::DayStart;

	TArray<FString> Report;
	if (bPassedOut)
	{
		Report.Add(TEXT("You dozed off outside and woke up stiff at 8am."));
	}
	if (Season() != OldSeason)
	{
		Report.Add(FString::Printf(TEXT("%s has arrived!"), *SeasonName()));
		if (Season() == 3)
		{
			Report.Add(TEXT("Frost has withered the remaining crops. Hoe the field again in spring."));
		}
	}
	const float RainP = Season() == 3 ? 0.f : RainChance.FindRef(SeasonKeys[Season()]);
	RollPrices();
	bRain = !bAutoTest && FMath::FRand() < RainP;
	if (bRain)
	{
		for (FWmCell& C : Cells)
		{
			if (C.S == 2)
			{
				C.W = true;
			}
		}
		Report.Add(TEXT("Rain is falling. Your crops are watered for today."));
	}
	if (Grown > 0)
	{
		Report.Add(TEXT("Your crops grew overnight."));
	}
	AnimalNight(OldSeason, Report);
	for (int32 i = 0; i < Felled.Num(); ++i)
	{
		if (Felled[i] >= 0 && Day - Felled[i] >= Wm::RegrowDays)
		{
			Felled[i] = -1;   // grown back
		}
	}
	Hits.Init(0, Wm::WoodlotTrees);
	if (Woodlot)
	{
		Woodlot->Sync();
	}
	if (Order.IsSet() && Day > Order.Due)
	{
		Report.Add(TEXT("Rosa found someone else to fill her order. No hard feelings."));
		Order = FWmOrder();
	}
	if (!Order.IsSet() && Day % 2 == 0)
	{
		Order = MakeOrder();
		if (Order.IsSet())
		{
			Report.Add(TEXT("Rosa has a new order for you at the market stand."));
		}
	}
	UpdateBoard();
	if (Report.IsEmpty())
	{
		Report.Add(FString::Printf(TEXT("Good morning! Day %d."), Day));
	}
	for (const FString& S : Report)
	{
		Say(S, 6.f);
	}
	if (Field)
	{
		Field->RefreshAll();
	}
	if (AWmCharacter* P = Player())
	{
		if (!bPassedOut)
		{
			P->SetView(Wm::DoorPos() + FVector(-350.f, 0, 100.f), 180.f, -5.f);   // step out of the front door
		}
	}
	SaveGame();   // the game saves every morning
}

// ---------------------------------------------------------------- tick

void AWmGameMode::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);

	const double Now = FPlatformTime::Seconds();
	Toasts.RemoveAll([Now](const FWmToast& T) { return T.Until < Now; });

	if (bAutoTest)
	{
		RunAutoTest(DeltaSeconds);
		return;
	}
	if (bShots)
	{
		RunShots(DeltaSeconds);
	}

	TickFishing(DeltaSeconds);
	if (SleepFade > 0.f)
	{
		SleepFade -= DeltaSeconds;
	}
	else if (!bShots)
	{
		Time += bJournalOpen ? 0.f : DeltaSeconds * Wm::MinPerSec;
		if (Time >= Wm::PassOut)
		{
			NewDay(true);
		}
		AutosaveTimer += DeltaSeconds;
		if (AutosaveTimer > 300.f)
		{
			AutosaveTimer = 0.f;
			SaveGame();
		}
	}
	if (Sky)
	{
		Sky->SetTime(Time, bRain);
	}
}

// ---------------------------------------------------------------- saving

FString AWmGameMode::SavePath() const
{
	const TCHAR* Name = (bAutoTest || bShots) ? TEXT("willowmere_test.json") : TEXT("willowmere_save.json");
	return FPaths::ProjectSavedDir() / TEXT("SaveGames") / Name;
}

void AWmGameMode::NewGame()
{
	Money = StartMoney;
	Day = 1;
	Time = Wm::DayStart;
	bRain = false;
	Seeds.Reset();
	Inv.Reset();
	for (const FString& K : CropOrder)
	{
		Seeds.Add(K, 0);
		Inv.Add(K, 0);
	}
	for (const FString& K : SellOrder())
	{
		Inv.Add(K, 0);
	}
	Herd.Reset();
	Waiting.Reset();
	ChoreDay.Reset();
	for (const FString& K : Wm::AnimalKinds())
	{
		Herd.Add(K, 0);
	}
	Feed = 20;
	WoolGrow = 0.f;
	FishCaught = 0;
	StopFishing();
	Xp = 0.0;
	Skills.Reset();
	Ferts.Reset();
	for (const FString& K : FertOrder)
	{
		Ferts.Add(K, 0);
	}
	Ferts.Add(TEXT("basic"), 10);
	SelFert = TEXT("basic");
	Friend = 0;
	TalkedDay = 0;
	GiftsGiven.Reset();
	Felled.Init(-1, Wm::WoodlotTrees);
	Hits.Init(0, Wm::WoodlotTrees);
	Built.Reset();
	Seeds.Add(TEXT("wheat"), 60);
	Seeds.Add(TEXT("potato"), 20);
	SelSeed = TEXT("wheat");
	Harvested = 0;
	Earned = 0.0;
	Fuel = 100.f;
	Hopper.Reset();
	HopperCap = 400;
	bSprayerOwned = false;
	bHasTractorPos = false;
	TractorImplement = 0;
	PriceMult.Reset();
	PrevMult.Reset();
	RollPrices();
	Cells.Init(FWmCell(), FieldCW * FieldCH);
	bHasPlayerPos = false;
	if (Field)
	{
		Field->RefreshAll();
	}
	Order = MakeOrder();   // Rosa starts you off with an order
	UpdateBoard();
	if (Woodlot)
	{
		Woodlot->Sync();
	}
	SyncDecor();
	if (Yard)
	{
		Yard->Sync();
	}
}

bool AWmGameMode::SaveGame()
{
	TSharedRef<FJsonObject> Root = MakeShared<FJsonObject>();
	Root->SetNumberField(TEXT("version"), 1);
	Root->SetNumberField(TEXT("day"), Day);
	Root->SetNumberField(TEXT("time"), Time);
	Root->SetNumberField(TEXT("money"), Money);
	Root->SetBoolField(TEXT("rain"), bRain);
	Root->SetStringField(TEXT("sel_seed"), SelSeed);
	Root->SetNumberField(TEXT("harvested"), Harvested);
	Root->SetNumberField(TEXT("earned"), Earned);
	Root->SetNumberField(TEXT("fuel"), Fuel);
	Root->SetNumberField(TEXT("hopper_cap"), HopperCap);
	Root->SetBoolField(TEXT("sprayer"), bSprayerOwned);
	if (Tractor)
	{
		const FVector L = Tractor->GetActorLocation();
		TArray<TSharedPtr<FJsonValue>> T = {
			MakeShared<FJsonValueNumber>(L.X), MakeShared<FJsonValueNumber>(L.Y),
			MakeShared<FJsonValueNumber>(Tractor->GetActorRotation().Yaw), MakeShared<FJsonValueNumber>(int32(Tractor->Implement))};
		Root->SetArrayField(TEXT("tractor"), T);
	}
	{
		TSharedRef<FJsonObject> M = MakeShared<FJsonObject>();
		for (const auto& P : PriceMult)
		{
			M->SetNumberField(P.Key, P.Value);
			M->SetNumberField(P.Key + TEXT("_prev"), PrevMult.FindRef(P.Key));
		}
		Root->SetObjectField(TEXT("mult"), M);
	}

	auto CountMap = [](const TMap<FString, int32>& M) {
		TSharedRef<FJsonObject> O = MakeShared<FJsonObject>();
		for (const auto& P : M)
		{
			O->SetNumberField(P.Key, P.Value);
		}
		return O;
	};
	Root->SetObjectField(TEXT("seeds"), CountMap(Seeds));
	Root->SetObjectField(TEXT("inv"), CountMap(Inv));
	Root->SetObjectField(TEXT("hopper"), CountMap(Hopper));
	Root->SetObjectField(TEXT("herd"), CountMap(Herd));
	Root->SetObjectField(TEXT("waiting"), CountMap(Waiting));
	Root->SetObjectField(TEXT("chore_day"), CountMap(ChoreDay));
	Root->SetNumberField(TEXT("feed"), Feed);
	Root->SetNumberField(TEXT("wool_grow"), WoolGrow);
	Root->SetNumberField(TEXT("fish_caught"), FishCaught);
	Root->SetNumberField(TEXT("xp"), Xp);
	{
		TArray<TSharedPtr<FJsonValue>> Learned;
		for (const FString& K : Skills)
		{
			Learned.Add(MakeShared<FJsonValueString>(K));
		}
		Root->SetArrayField(TEXT("skills"), Learned);
	}
	Root->SetObjectField(TEXT("ferts"), CountMap(Ferts));
	Root->SetStringField(TEXT("sel_fert"), SelFert);
	Root->SetNumberField(TEXT("friend"), Friend);
	{
		TArray<TSharedPtr<FJsonValue>> F, B;
		for (int32 D : Felled)
		{
			F.Add(MakeShared<FJsonValueNumber>(D));
		}
		for (const FString& K : Built)
		{
			B.Add(MakeShared<FJsonValueString>(K));
		}
		Root->SetArrayField(TEXT("felled"), F);
		Root->SetArrayField(TEXT("built"), B);
	}
	Root->SetNumberField(TEXT("talked_day"), TalkedDay);
	{
		TArray<TSharedPtr<FJsonValue>> Gifts;
		for (int32 G : GiftsGiven)
		{
			Gifts.Add(MakeShared<FJsonValueNumber>(G));
		}
		Root->SetArrayField(TEXT("gifts_given"), Gifts);
		TSharedRef<FJsonObject> O = MakeShared<FJsonObject>();
		if (Order.IsSet())
		{
			O->SetStringField(TEXT("item"), Order.Item);
			O->SetNumberField(TEXT("qty"), Order.Qty);
			O->SetNumberField(TEXT("due"), Order.Due);
			O->SetNumberField(TEXT("reward"), Order.Reward);
		}
		Root->SetObjectField(TEXT("order"), O);
	}

	TArray<TSharedPtr<FJsonValue>> Arr;
	for (const FWmCell& C : Cells)
	{
		TSharedRef<FJsonObject> O = MakeShared<FJsonObject>();
		O->SetNumberField(TEXT("s"), C.S);
		O->SetStringField(TEXT("c"), C.C);
		O->SetNumberField(TEXT("g"), C.G);
		O->SetBoolField(TEXT("w"), C.W);
		O->SetBoolField(TEXT("d"), C.D);
		O->SetStringField(TEXT("f"), C.F);
		Arr.Add(MakeShared<FJsonValueObject>(O));
	}
	TSharedRef<FJsonObject> CellsObj = MakeShared<FJsonObject>();
	CellsObj->SetArrayField(TEXT("A"), Arr);
	Root->SetObjectField(TEXT("cells"), CellsObj);

	if (AWmCharacter* P = Player())
	{
		const FVector L = P->Driving ? P->BesideTractor() : P->GetActorLocation();
		TArray<TSharedPtr<FJsonValue>> Pos = {
			MakeShared<FJsonValueNumber>(L.X), MakeShared<FJsonValueNumber>(L.Y), MakeShared<FJsonValueNumber>(L.Z),
			MakeShared<FJsonValueNumber>(P->GetControlRotation().Yaw)};
		Root->SetArrayField(TEXT("player"), Pos);
	}

	FString Out;
	TSharedRef<TJsonWriter<>> Writer = TJsonWriterFactory<>::Create(&Out);
	if (!FJsonSerializer::Serialize(Root, Writer))
	{
		return false;
	}
	const FString Path = SavePath();
	IFileManager& FM = IFileManager::Get();
	if (FM.FileExists(*Path))
	{
		FM.Copy(*(Path + TEXT(".bak")), *Path);   // keep the previous save
	}
	const FString Tmp = Path + TEXT(".tmp");
	if (!FFileHelper::SaveStringToFile(Out, *Tmp, FFileHelper::EEncodingOptions::ForceUTF8WithoutBOM) || !FM.Move(*Path, *Tmp, true))
	{
		UE_LOG(LogWillowmere, Error, TEXT("Could not write %s"), *Path);
		return false;
	}
	UE_LOG(LogWillowmere, Log, TEXT("Saved %s"), *Path);
	return true;
}

bool AWmGameMode::LoadGame()
{
	const FString Path = SavePath();
	TSharedPtr<FJsonValue> V = ReadJson(Path);
	if (!V.IsValid() || V->Type != EJson::Object)
	{
		V = ReadJson(Path + TEXT(".bak"));   // main save damaged: fall back to the previous one
		if (!V.IsValid() || V->Type != EJson::Object)
		{
			return false;
		}
		UE_LOG(LogWillowmere, Warning, TEXT("Main save unreadable, loaded the backup"));
	}
	const TSharedPtr<FJsonObject> Root = V->AsObject();

	NewGame();   // start from defaults so missing fields stay sensible
	Root->TryGetNumberField(TEXT("day"), Day);
	Root->TryGetNumberField(TEXT("time"), Time);
	Root->TryGetNumberField(TEXT("money"), Money);
	Root->TryGetBoolField(TEXT("rain"), bRain);
	Root->TryGetStringField(TEXT("sel_seed"), SelSeed);
	Root->TryGetNumberField(TEXT("harvested"), Harvested);
	Root->TryGetNumberField(TEXT("earned"), Earned);
	{
		const TSharedPtr<FJsonObject>* M;
		if (Root->TryGetObjectField(TEXT("mult"), M))
		{
			for (const auto& P : (*M)->Values)
			{
				const FString K(P.Key);
				if (K.EndsWith(TEXT("_prev")))
				{
					PrevMult.Add(K.LeftChop(5), P.Value->AsNumber());
				}
				else
				{
					PriceMult.Add(K, P.Value->AsNumber());
				}
			}
		}
	}

	auto ReadCounts = [&Root](const TCHAR* Key, TMap<FString, int32>& M) {
		const TSharedPtr<FJsonObject>* O;
		if (Root->TryGetObjectField(Key, O))
		{
			for (const auto& P : (*O)->Values)
			{
				M.Add(FString(P.Key), int32(P.Value->AsNumber()));
			}
		}
	};
	ReadCounts(TEXT("seeds"), Seeds);
	ReadCounts(TEXT("inv"), Inv);
	ReadCounts(TEXT("hopper"), Hopper);
	ReadCounts(TEXT("herd"), Herd);
	ReadCounts(TEXT("waiting"), Waiting);
	ReadCounts(TEXT("chore_day"), ChoreDay);
	Root->TryGetNumberField(TEXT("feed"), Feed);
	Root->TryGetNumberField(TEXT("wool_grow"), WoolGrow);
	Root->TryGetNumberField(TEXT("fish_caught"), FishCaught);
	StopFishing();
	Root->TryGetNumberField(TEXT("xp"), Xp);
	{
		Skills.Reset();
		const TArray<TSharedPtr<FJsonValue>>* Learned;
		if (Root->TryGetArrayField(TEXT("skills"), Learned))
		{
			for (const TSharedPtr<FJsonValue>& L : *Learned)
			{
				if (SkillDefs.Contains(L->AsString()))
				{
					Skills.AddUnique(L->AsString());
				}
			}
		}
	}
	ReadCounts(TEXT("ferts"), Ferts);
	Root->TryGetStringField(TEXT("sel_fert"), SelFert);
	Root->TryGetNumberField(TEXT("friend"), Friend);
	{
		Felled.Init(-1, Wm::WoodlotTrees);
		Hits.Init(0, Wm::WoodlotTrees);
		Built.Reset();
		const TArray<TSharedPtr<FJsonValue>>* Arr;
		if (Root->TryGetArrayField(TEXT("felled"), Arr))
		{
			for (int32 i = 0; i < Arr->Num() && i < Felled.Num(); ++i)
			{
				Felled[i] = int32((*Arr)[i]->AsNumber());
			}
		}
		if (Root->TryGetArrayField(TEXT("built"), Arr))
		{
			for (const TSharedPtr<FJsonValue>& Bv : *Arr)
			{
				if (Projects.ContainsByPredicate([&Bv](const FProject& P) { return P.Key == Bv->AsString(); }))
				{
					Built.AddUnique(Bv->AsString());
				}
			}
		}
		if (Woodlot)
		{
			Woodlot->Sync();
		}
		SyncDecor();
	}
	Root->TryGetNumberField(TEXT("talked_day"), TalkedDay);
	{
		GiftsGiven.Reset();
		const TArray<TSharedPtr<FJsonValue>>* Gifts;
		if (Root->TryGetArrayField(TEXT("gifts_given"), Gifts))
		{
			for (const TSharedPtr<FJsonValue>& Gv : *Gifts)
			{
				GiftsGiven.Add(int32(Gv->AsNumber()));
			}
		}
		Order = FWmOrder();
		const TSharedPtr<FJsonObject>* O;
		if (Root->TryGetObjectField(TEXT("order"), O))
		{
			(*O)->TryGetStringField(TEXT("item"), Order.Item);
			(*O)->TryGetNumberField(TEXT("qty"), Order.Qty);
			(*O)->TryGetNumberField(TEXT("due"), Order.Due);
			(*O)->TryGetNumberField(TEXT("reward"), Order.Reward);
		}
		UpdateBoard();
	}
	if (!FertUnlocked(SelFert))
	{
		SelFert = TEXT("basic");
	}
	Root->TryGetNumberField(TEXT("fuel"), Fuel);
	Root->TryGetNumberField(TEXT("hopper_cap"), HopperCap);
	Root->TryGetBoolField(TEXT("sprayer"), bSprayerOwned);
	{
		const TArray<TSharedPtr<FJsonValue>>* T;
		if (Root->TryGetArrayField(TEXT("tractor"), T) && T->Num() == 4)
		{
			bHasTractorPos = true;
			TractorPos = FVector((*T)[0]->AsNumber(), (*T)[1]->AsNumber(), 0.f);
			TractorYaw = (*T)[2]->AsNumber();
			TractorImplement = FMath::Clamp(int32((*T)[3]->AsNumber()), 0, int32(EWmImplement::Count) - 1);
			if (Tractor)
			{
				Tractor->Place(TractorPos, TractorYaw);
				Tractor->SetImplement(EWmImplement(TractorImplement));
			}
		}
	}

	const TSharedPtr<FJsonObject>* CellsObj;
	if (Root->TryGetObjectField(TEXT("cells"), CellsObj))
	{
		const TArray<TSharedPtr<FJsonValue>>* Arr;
		if ((*CellsObj)->TryGetArrayField(TEXT("A"), Arr))
		{
			for (int32 i = 0; i < Arr->Num() && i < Cells.Num(); ++i)
			{
				const TSharedPtr<FJsonObject> O = (*Arr)[i]->AsObject();
				FWmCell& C = Cells[i];
				O->TryGetNumberField(TEXT("s"), C.S);
				O->TryGetStringField(TEXT("c"), C.C);
				O->TryGetNumberField(TEXT("g"), C.G);
				O->TryGetBoolField(TEXT("w"), C.W);
				O->TryGetBoolField(TEXT("d"), C.D);
				// Godot saves stored true/false before there were several fertilizers
				bool bOldFert = false;
				C.F.Reset();
				if (!O->TryGetStringField(TEXT("f"), C.F) && O->TryGetBoolField(TEXT("f"), bOldFert))
				{
					C.F = bOldFert ? TEXT("basic") : TEXT("");
				}
			}
		}
	}

	const TArray<TSharedPtr<FJsonValue>>* Pos;
	if (Root->TryGetArrayField(TEXT("player"), Pos) && Pos->Num() == 4)
	{
		bHasPlayerPos = true;
		PlayerPos = FVector((*Pos)[0]->AsNumber(), (*Pos)[1]->AsNumber(), (*Pos)[2]->AsNumber() + 5.f);
		PlayerYaw = (*Pos)[3]->AsNumber();
		if (AWmCharacter* P = Player())
		{
			P->SetView(PlayerPos, PlayerYaw, -10.f);
		}
	}
	if (Field)
	{
		Field->RefreshAll();
	}
	if (Yard)
	{
		Yard->Sync();
	}
	return true;
}

// ---------------------------------------------------------------- test modes

void AWmGameMode::RunAutoTest(float DeltaSeconds)
{
	// Runs once, on the first frame with a player. Start with: UnrealEditor-Cmd <project> -game -nullrhi -wmtest
	if (ScriptStep != 0)
	{
		return;
	}
	ScriptStep = 1;
	auto Check = [this](bool bOk, const TCHAR* What) {
		UE_LOG(LogWillowmere, Display, TEXT("WMTEST %s: %s"), bOk ? TEXT("ok  ") : TEXT("FAIL"), What);
		if (!bOk)
		{
			++Failures;
		}
	};

	Check(Crops.Num() == 9 && Crops.Contains(TEXT("wheat")), TEXT("crops.json loaded (9 crops)"));
	Check(FMath::IsNearlyEqual(Crops.FindRef(TEXT("wheat")).Days, 3.f), TEXT("wheat takes 3 nights"));
	Check(Money == 1500.0 && Day == 1 && Time == 360.f, TEXT("new game: $1,500, day 1, 06:00"));
	Check(Seeds.FindRef(TEXT("wheat")) == 60 && Seeds.FindRef(TEXT("potato")) == 20, TEXT("starting seeds"));
	Check(Cells.Num() == 120, TEXT("home field has 12 x 10 cells"));
	Check(Field && Field->IndexAt(Field->CellCenter(37)) == 37, TEXT("cell lookup round trip"));
	Check(Player() != nullptr, TEXT("player spawned"));

	// ---- right stick: pushed up (+1, as on every platform) looks up
	if (APlayerController* PC = Player() ? Player()->GetController<APlayerController>() : nullptr)
	{
		const FRotator Was = PC->GetControlRotation();
		auto Push = [&](const FKey& Axis, float V) {
			PC->SetControlRotation(FRotator::ZeroRotator);
			for (int32 n = 0; n < 3; ++n)
			{
				PC->InputKey(FInputKeyEventArgs(nullptr, FInputDeviceId::CreateFromInternalId(0), Axis, V, 0.1f, 1, 0));
				PC->PlayerTick(0.1f);
				Player()->Tick(0.1f);
			}
			const FRotator R = PC->GetControlRotation().GetNormalized();
			PC->InputKey(FInputKeyEventArgs(nullptr, FInputDeviceId::CreateFromInternalId(0), Axis, 0.f, 0.1f, 1, 0));
			PC->PlayerTick(0.1f);
			UE_LOG(LogWillowmere, Display, TEXT("WMTEST look: %s %+.0f gives pitch %.1f, yaw %.1f"), *Axis.ToString(), V, R.Pitch, R.Yaw);
			return R;
		};
		Check(Push(EKeys::Gamepad_RightY, 1.f).Pitch > 5.f && Push(EKeys::Gamepad_RightY, -1.f).Pitch < -5.f, TEXT("right stick up looks up, down looks down"));
		Check(Push(EKeys::Gamepad_RightX, 1.f).Yaw > 5.f, TEXT("right stick right looks right"));
		PC->SetControlRotation(Was);
	}

	Check(!Act(0, EWmTool::Seeds).IsEmpty() && Cells[0].S == 0, TEXT("can't sow on meadow"));
	Act(0, EWmTool::Hoe);
	Check(Cells[0].S == 1, TEXT("hoe makes soil"));
	Act(0, EWmTool::Seeds);
	Check(Cells[0].S == 2 && Cells[0].C == TEXT("wheat") && Seeds[TEXT("wheat")] == 59, TEXT("sow wheat uses a seed"));
	Act(0, EWmTool::Can);
	Check(Cells[0].W, TEXT("watering"));
	Act(1, EWmTool::Hoe);
	Act(1, EWmTool::Seeds);
	Check(!Act(0, EWmTool::Hand).IsEmpty() && Cells[0].S == 2, TEXT("can't harvest unripe crop"));

	NewDay(false);
	Check(Day == 2 && Time == 360.f, TEXT("sleeping starts day 2 at 06:00"));
	Check(FMath::IsNearlyEqual(Cells[0].G, 1.f) && FMath::IsNearlyEqual(Cells[1].G, 0.5f), TEXT("watered grows 1, dry grows 0.5"));
	Check(!Cells[0].W, TEXT("water dries overnight"));
	for (int32 n = 0; n < 2; ++n)
	{
		Act(0, EWmTool::Can);
		NewDay(false);
	}
	Check(IsRipe(Cells[0]) && !IsRipe(Cells[1]), TEXT("watered wheat ripe after 3 nights"));
	Act(0, EWmTool::Hand);
	Check(Inv.FindRef(TEXT("wheat")) == 4 && Cells[0].S == 3, TEXT("harvest gives 4 wheat and leaves stubble"));

	Check(FMath::IsNearlyEqual(10.f * Wm::MinPerSec, 12.f), TEXT("10 real seconds = 12 game minutes"));

	NewDay(true);
	Check(Day == 5 && Time == 480.f, TEXT("passing out wakes you at 08:00"));

	Check(SaveGame(), TEXT("save"));
	const double SavedMoney = Money;
	Money = 1;
	Cells[0] = FWmCell();
	Inv.Add(TEXT("wheat"), 0);
	Check(LoadGame(), TEXT("load"));
	Check(Money == SavedMoney && Cells[0].S == 3 && Inv.FindRef(TEXT("wheat")) == 4 && Day == 5, TEXT("load restores money, field and harvest"));

	// ---- market
	Check(BasePrice.Num() >= 9 && FMath::IsNearlyEqual(BasePrice.FindRef(TEXT("wheat")), 3.5), TEXT("items.json loaded (wheat $3.50)"));
	Check(RosaLines.Num() > 0 && RosaGreeting().StartsWith(TEXT("Rosa: ")), TEXT("Rosa's lines loaded"));
	{
		bool bInRange = true;
		for (int32 n = 0; n < 60; ++n)
		{
			RollPrices();
			for (const auto& P : PriceMult)
			{
				bInRange &= P.Value >= 0.8 - 1e-9 && P.Value <= 1.25 + 1e-9;
			}
		}
		Check(bInRange, TEXT("daily prices stay between 80% and 125%"));
	}
	{
		const double Before = Money;
		const double Expect = Price(TEXT("wheat")) * 4;
		Sell(TEXT("wheat"), 99);
		Check(FMath::IsNearlyEqual(Money, Before + Expect, 0.001) && Inv.FindRef(TEXT("wheat")) == 0, TEXT("selling 4 wheat pays 4 x today's price"));
		Check(SellAll() == TEXT("Nothing to sell.") && FMath::IsNearlyEqual(Money, Before + Expect, 0.001), TEXT("sell everything with nothing to sell"));
	}
	{
		const double Before = Money;
		const int32 Had = Seeds.FindRef(TEXT("wheat"));
		BuySeeds(TEXT("wheat"), 10);
		Check(FMath::IsNearlyEqual(Money, Before - 30.0) && Seeds.FindRef(TEXT("wheat")) == Had + 10, TEXT("10 wheat seeds cost $30"));
		Money = 5;
		const int32 HadP = Seeds.FindRef(TEXT("potato"));
		BuySeeds(TEXT("potato"), 10);
		Check(Money == 5 && Seeds.FindRef(TEXT("potato")) == HadP, TEXT("can't buy seeds you can't afford"));
		BuySeeds(TEXT("pumpkin"), 1);
		Check(Money == 5 && Seeds.FindRef(TEXT("pumpkin")) == 0, TEXT("locked seeds aren't for sale"));
		Money = Before;
	}
	{
		Inv.Add(TEXT("potato"), 3);
		Inv.Add(TEXT("wheat"), 2);
		const double Before = Money;
		const double Expect = Price(TEXT("potato")) * 3 + Price(TEXT("wheat")) * 2;
		SellAll();
		Check(FMath::IsNearlyEqual(Money, Before + Expect, 0.001) && Inv.FindRef(TEXT("potato")) == 0, TEXT("sell everything"));
		const TArray<FWmMenuRow> Rows = MarketRows(10);
		const int32 Buys = Rows.FilterByPredicate([](const FWmMenuRow& R) { return R.Kind == FWmMenuRow::Buy; }).Num();
		Check(Buys == 2 && Rows.Last().Kind == FWmMenuRow::Close, TEXT("stand sells wheat and potato seeds, then Goodbye"));
	}
	{
		PriceMult.Add(TEXT("wheat"), 1.2);
		SaveGame();
		PriceMult.Add(TEXT("wheat"), 0.9);
		LoadGame();
		Check(FMath::IsNearlyEqual(PriceMult.FindRef(TEXT("wheat")), 1.2), TEXT("prices are saved"));
	}

	// ---- tractor
	Check(Tractor != nullptr, TEXT("tractor parked by the house"));
	if (Tractor)
	{
		Cells.Init(FWmCell(), FieldCW * FieldCH);
		Field->RefreshAll();
		Day = 1;
		bRain = false;
		Fuel = 100.f;
		Hopper.Reset();
		SelSeed = TEXT("wheat");
		Seeds.Add(TEXT("wheat"), 60);
		// one pass along the first two rows of the Home field, heading east-west across it
		auto Pass = [this](EWmImplement I) {
			Tractor->Place(FVector(900.f, -7000.f, 0.f), 90.f);
			Tractor->SetImplement(I);
			Tractor->ToggleLowered();
			for (int32 n = 0; n < 300; ++n)
			{
				Tractor->Drive(FVector2D(0.f, 1.f), 0.05f);
			}
			Tractor->bLowered = false;
		};
		auto CountRows = [this](TFunctionRef<bool(const FWmCell&)> Pred) {
			int32 N = 0;
			for (int32 i = 0; i < 2 * FieldCW; ++i)
			{
				N += Pred(Cells[i]) ? 1 : 0;
			}
			return N;
		};

		Pass(EWmImplement::Plow);
		Check(CountRows([](const FWmCell& C) { return C.S == 1; }) == 24 && Cells[2 * FieldCW].S == 0, TEXT("plow works a two-cell strip (24 cells)"));
		Check(Fuel < 100.f && Fuel > 90.f, TEXT("driving uses fuel"));
		Pass(EWmImplement::Seeder);
		Check(CountRows([](const FWmCell& C) { return C.S == 2 && C.C == TEXT("wheat"); }) == 24 && Seeds[TEXT("wheat")] == 36, TEXT("seeder sows 24 cells and uses 24 seeds"));
		Check(!MachineAct(0, EWmImplement::Sprayer), TEXT("no sprayer until you buy one"));
		for (int32 i = 0; i < 2 * FieldCW; ++i)
		{
			Cells[i].G = 3.f;
		}
		Pass(EWmImplement::Harvester);
		Check(Hopper.FindRef(TEXT("wheat")) == 96 && CountRows([](const FWmCell& C) { return C.S == 3; }) == 24, TEXT("harvester puts 96 wheat in the hopper"));

		const int32 InvBefore = Inv.FindRef(TEXT("wheat"));
		Tractor->Place(Wm::SiloPos() + FVector(-700.f, 0.f, -Wm::SiloPos().Z), 0.f);
		Tractor->Drive(FVector2D::ZeroVector, 0.1f);
		Check(HopperTotal() == 0 && Inv.FindRef(TEXT("wheat")) == InvBefore + 96, TEXT("unloading at the silo fills the store"));

		Fuel = 50.f;
		Money = 1000.0;
		Tractor->Place(Wm::PumpPos() + FVector(-400.f, 0.f, -Wm::PumpPos().Z), 0.f);
		for (int32 n = 0; n < 30; ++n)
		{
			Tractor->Drive(FVector2D::ZeroVector, 0.1f);
		}
		Check(FMath::IsNearlyEqual(Fuel, 100.f, 0.01f) && FMath::IsNearlyEqual(Money, 925.0, 0.05), TEXT("refuelling 50% costs $75"));

		Fuel = 0.f;
		Tractor->Place(FVector(900.f, -7000.f, 0.f), 90.f);
		const FVector Still = Tractor->GetActorLocation();
		for (int32 n = 0; n < 20; ++n)
		{
			Tractor->Drive(FVector2D(0.f, 1.f), 0.05f);
		}
		Check(FVector::Dist(Still, Tractor->GetActorLocation()) < 1.f, TEXT("no fuel, no driving"));
		Fuel = 100.f;

		Money = 3000.0;
		FWmMenuRow Spray;
		Spray.Kind = FWmMenuRow::Upgrade;
		Spray.Key = TEXT("sprayer");
		MarketAct(Spray, 1);
		FWmMenuRow Hop = Spray;
		Hop.Key = TEXT("hopper");
		MarketAct(Hop, 1);
		Check(bSprayerOwned && HopperCap == 700 && FMath::IsNearlyEqual(Money, 300.0), TEXT("buy the sprayer ($1,200) and a bigger hopper ($1,500)"));
		Cells[0] = FWmCell();
		Cells[0].S = 2;
		Cells[0].C = TEXT("wheat");
		Check(MachineAct(0, EWmImplement::Sprayer) && Cells[0].W, TEXT("sprayer waters crops"));

		Tractor->Place(FVector(1500.f, 2000.f, 0.f), 33.f);
		Tractor->SetImplement(EWmImplement::Seeder);
		Hopper.Add(TEXT("potato"), 12);
		SaveGame();
		Tractor->Place(FVector::ZeroVector, 0.f);
		Fuel = 3.f;
		Hopper.Reset();
		LoadGame();
		Check(FVector::Dist2D(Tractor->GetActorLocation(), FVector(1500.f, 2000.f, 0.f)) < 1.f && FMath::IsNearlyEqual(Tractor->GetActorRotation().Yaw, 33.f, 0.1f)
			&& Tractor->Implement == EWmImplement::Seeder && Fuel == 100.f && Hopper.FindRef(TEXT("potato")) == 12 && bSprayerOwned && HopperCap == 700,
			TEXT("tractor, fuel, hopper and equipment are saved"));
	}

	// ---- animals
	{
		NewGame();
		Check(Animals.Num() == 4 && FMath::IsNearlyEqual(FeedPrice, 3.0) && Feed == 20, TEXT("animals.json loaded, 20 feed to start"));
		Check(Yard != nullptr, TEXT("the animal yard is built"));
		Money = 10000.0;
		Check(!BuyAnimal(TEXT("hen")).IsEmpty() && Herd[TEXT("hen")] == 1 && FMath::IsNearlyEqual(Money, 9800.0), TEXT("buy a hen for $200"));
		for (int32 i = 0; i < 9; ++i)
		{
			BuyAnimal(TEXT("hen"));
		}
		Check(Herd[TEXT("hen")] == 8 && FMath::IsNearlyEqual(Money, 8400.0), TEXT("the coop holds 8 hens"));
		BuyAnimal(TEXT("cow"));
		BuyAnimal(TEXT("pig"));
		BuyAnimal(TEXT("sheep"));
		Check(Yard && Yard->Count() == 11, TEXT("the yard shows every animal you own"));
		const double M = Money;
		BuyFeed(10);
		Check(Feed == 30 && FMath::IsNearlyEqual(Money, M - 30.0), TEXT("feed costs $3 a scoop"));

		Day = 1;   // spring: sheep graze
		Feed = 30;
		NewDay(false);
		Check(Waiting.FindRef(TEXT("egg")) == 8 && Waiting.FindRef(TEXT("milk")) == 1 && Feed == 30 - 8 - 2 - 2, TEXT("fed animals make eggs and milk; sheep graze free"));
		Check(FMath::IsNearlyEqual(WoolGrow, 0.34f, 0.01f), TEXT("wool grows on the sheep"));

		Feed = 0;
		Inv.Add(TEXT("wheat"), 3);
		Inv.Add(TEXT("corn"), 0);
		Waiting.Reset();
		NewDay(false);
		Check(Inv[TEXT("wheat")] == 0 && Waiting.FindRef(TEXT("egg")) == 3 && Waiting.FindRef(TEXT("milk")) == 0, TEXT("hens eat wheat when the feed runs out; hungry ones don't lay"));

		Day = 22;   // winter: the sheep need feeding too
		Feed = 0;
		Inv.Add(TEXT("wheat"), 0);
		const float Wool = WoolGrow;
		NewDay(false);
		Check(FMath::IsNearlyEqual(WoolGrow, Wool), TEXT("no grazing in winter"));

		Waiting.Add(TEXT("egg"), 5);
		Check(ChoreHint(TEXT("hen")).StartsWith(TEXT("Collect 5")), TEXT("the coop offers to collect eggs"));
		const int32 Eggs = Inv.FindRef(TEXT("egg"));
		Chore(TEXT("hen"));
		Check(Inv[TEXT("egg")] == Eggs + 5 && Waiting[TEXT("egg")] == 0, TEXT("collect eggs"));
		const float T0 = Time;
		Chore(TEXT("hen"));
		Check(ChoreDay.FindRef(TEXT("hen")) == Day && Time > T0 && ChoreHint(TEXT("hen")).StartsWith(TEXT("i:")), TEXT("pet the hens once a day"));
		Check(Chore(TEXT("hen")).IsEmpty(), TEXT("nothing more to do at the coop today"));
		WoolGrow = 2.5f;
		Chore(TEXT("sheep"));
		Check(Inv.FindRef(TEXT("wool")) == 2 && FMath::IsNearlyEqual(WoolGrow, 0.5f, 0.01f), TEXT("shear 2 bags of wool"));
		Check(StationAt(Wm::StationPos(TEXT("cow")) + FVector(100, 0, 0)) == TEXT("cow") && StationAt(FVector::ZeroVector).IsEmpty(), TEXT("yard stations"));

		const double Before = Money;
		const double Expect = Price(TEXT("egg")) * Inv[TEXT("egg")] + Price(TEXT("wool")) * 2;
		SellAll();
		Check(FMath::IsNearlyEqual(Money, Before + Expect, 0.001) && Inv[TEXT("egg")] == 0, TEXT("Rosa buys eggs and wool"));
		const TArray<FWmMenuRow> Rows = MarketRows(10);
		Check(Rows.FilterByPredicate([](const FWmMenuRow& R) { return R.Kind == FWmMenuRow::BuyAnimal; }).Num() == 4
			&& Rows.ContainsByPredicate([](const FWmMenuRow& R) { return R.Kind == FWmMenuRow::BuyFeed; }), TEXT("the stand sells feed and four animals"));

		Waiting.Add(TEXT("milk"), 2);
		Feed = 7;
		SaveGame();
		Herd.Reset();
		Waiting.Reset();
		Feed = 0;
		WoolGrow = 0.f;
		LoadGame();
		Check(Herd.FindRef(TEXT("hen")) == 8 && Herd.FindRef(TEXT("sheep")) == 1 && Waiting.FindRef(TEXT("milk")) == 2 && Feed == 7
			&& FMath::IsNearlyEqual(WoolGrow, 0.5f, 0.01f) && ChoreDay.FindRef(TEXT("hen")) == Day, TEXT("animals are saved"));
		NewGame();
		Check(Herd.FindRef(TEXT("hen")) == 0 && Yard && Yard->Count() == 0, TEXT("a new game starts with no animals"));
	}

	// ---- skills journal
	{
		NewGame();
		Check(SkillDefs.Num() == 28 && Branches.Num() == 4 && FertDefs.Num() == 4, TEXT("skills.json and fertilizers.json load"));
		Check(Level() == 1 && SkillPoints() == 1 && XpFor(2) == 50.0 && XpFor(3) == 150.0, TEXT("level 1 with one point; levels need 50, 150 XP"));
		Xp = XpFor(3);
		Check(Level() == 3 && SkillPoints() == 5, TEXT("two more points every level"));
		Check(!CropUnlocked(TEXT("carrot")) && SkillBlock(TEXT("seed_corn")).StartsWith(TEXT("Needs")), TEXT("carrots locked; corn needs carrots first"));
		Check(SkillBlock(TEXT("bountiful")) == TEXT("Needs Deep Roots first"), TEXT("skills need the one before"));
		Check(!LearnSkill(TEXT("seed_carrot")).IsEmpty() && CropUnlocked(TEXT("carrot")) && Seeds.FindRef(TEXT("carrot")) == 10, TEXT("learn carrots: unlocked with 10 free seeds"));
		Check(LearnSkill(TEXT("seed_carrot")).IsEmpty(), TEXT("can't learn a skill twice"));
		Check(SkillBlock(TEXT("seed_pumpkin")).StartsWith(TEXT("Needs")) && SkillBlock(TEXT("golden_tonic")).StartsWith(TEXT("Needs")), TEXT("deeper skills wait"));
		Check(!FertUnlocked(TEXT("compost")) && !LearnSkill(TEXT("compost")).IsEmpty() && FertUnlocked(TEXT("compost"))
			&& Ferts.FindRef(TEXT("compost")) == 10 && SelFert == TEXT("compost"), TEXT("learn compost: 10 bags, selected"));
		const float Dry = GrowthPerNight(false, TEXT(""));
		LearnSkill(TEXT("green_thumb"));
		LearnSkill(TEXT("deep_roots"));
		Check(FMath::IsNearlyEqual(Dry, 0.5f) && FMath::IsNearlyEqual(GrowthPerNight(false, TEXT("")), 0.75f * 1.15f)
			&& FMath::IsNearlyEqual(GrowthPerNight(true, TEXT("compost")), 1.35f * 1.15f), TEXT("green thumb, deep roots and compost speed growth"));
		LearnSkill(TEXT("rich_soil"));
		Check(SkillPoints() == 0 && SkillBlock(TEXT("gentle_hands")).StartsWith(TEXT("No skill points")), TEXT("out of points"));
		Check(FMath::IsNearlyEqual(GrowthPerNight(true, TEXT("basic")), 1.5f * 1.15f), TEXT("rich soil doubles fertilizer"));
		// fertilizer tool on a sown cell, and the extra crop it gives
		Cells[0] = FWmCell();
		Act(0, EWmTool::Hoe);
		Act(0, EWmTool::Seeds);
		SelFert = TEXT("basic");
		Check(Act(0, EWmTool::Fert).IsEmpty() && Cells[0].F == TEXT("basic") && Ferts.FindRef(TEXT("basic")) == 9, TEXT("spread fertilizer on a sown crop"));
		Check(!Act(0, EWmTool::Fert).IsEmpty() && Ferts.FindRef(TEXT("basic")) == 9, TEXT("only once per crop"));
		Cells[0].G = 100.f;
		const int32 Wheat = Inv.FindRef(TEXT("wheat"));
		Act(0, EWmTool::Hand);
		Check(Inv.FindRef(TEXT("wheat")) == Wheat + Crops[TEXT("wheat")].Yield + 1, TEXT("fertilized crops give one more"));
		Xp = XpFor(6);
		LearnSkill(TEXT("bountiful"));
		Cells[0] = FWmCell();
		Cells[0].S = 2;
		Cells[0].C = TEXT("wheat");
		Cells[0].G = 100.f;
		Check(HarvestYield(Cells[0]) == FMath::RoundToInt(Crops[TEXT("wheat")].Yield * 1.25f), TEXT("bountiful: 25% more"));
		const double P0 = Price(TEXT("wheat"));
		LearnSkill(TEXT("master_grower"));
		Check(FMath::IsNearlyEqual(Price(TEXT("wheat")), P0 * 1.15, 1e-6), TEXT("master grower: crops sell for 15% more"));
		const double X0 = Xp;
		Sell(TEXT("wheat"), 1);
		Check(Xp > X0, TEXT("selling earns XP"));
		Check(FuelMult() == 1.f && !LearnSkill(TEXT("frugal_engine")).IsEmpty() && FuelMult() < 0.7f, TEXT("frugal engine saves fuel"));
		Check(FishFor(0.1f, false, true) == TEXT("catfish") && FishFor(0.1f, false, false) == TEXT("trout"), TEXT("angler: more catfish"));
		SaveGame();
		const int32 Learned = Skills.Num();
		const double SavedXp = Xp;
		Skills.Reset();
		Xp = 0.0;
		LoadGame();
		Check(Skills.Num() == Learned && FMath::IsNearlyEqual(Xp, SavedXp) && Ferts.FindRef(TEXT("compost")) == 10, TEXT("skills, XP and fertilizer are saved"));
		NewGame();
		Check(Skills.IsEmpty() && Xp == 0.0 && Ferts.FindRef(TEXT("basic")) == 10, TEXT("a new game starts with no skills and 10 bags"));
	}

	// ---- woodcutting and building
	{
		NewGame();
		Check(Felled.Num() == Wm::WoodlotTrees && TreeStanding(0) && Projects.Num() == 9, TEXT("22 trees standing, 9 things to build"));
		const FVector T0 = Wm::WoodlotTree(0).GetLocation();
		const FVector Me = T0 + FVector(-200.f, 0.f, 0.f);
		Check(TreeAt(Me, FVector(1, 0, 0)) == 0 && TreeAt(Me, FVector(-1, 0, 0)) != 0, TEXT("the tree in front of you"));
		Check(Chop(0).IsEmpty() && Chop(0).IsEmpty() && TreeStanding(0), TEXT("two swings and it's still up"));
		const FString Timber = Chop(0);
		const int32 Wood = Inv.FindRef(TEXT("wood"));
		Check(Timber.StartsWith(TEXT("Timber")) && !TreeStanding(0) && Wood >= 5 && Wood <= 7 && TreeGrowth(0) == 0.f, TEXT("third swing fells it: 5-7 wood, a stump"));
		Check(TreeAt(Me, FVector(1, 0, 0)) != 0, TEXT("can't chop a stump"));
		NewDay(false);
		NewDay(false);
		Check(!TreeStanding(0) && TreeGrowth(0) > 0.1f && TreeGrowth(0) < 0.5f, TEXT("a sapling after two nights"));
		for (int32 d = 2; d < Wm::RegrowDays; ++d)
		{
			NewDay(false);
		}
		Check(TreeStanding(0) && TreeGrowth(0) == 1.f, TEXT("a full tree again after nine nights"));
		Check(SellOrder().Contains(TEXT("wood")) && Price(TEXT("wood")) > 0.0, TEXT("Rosa buys wood"));
		Inv.Add(TEXT("wood"), 10);
		Money = 1000.0;
		Check(BuildProject(TEXT("fence")).StartsWith(TEXT("You need 30 wood")) && !IsBuilt(TEXT("fence")), TEXT("not enough wood"));
		Check(MaxOf(TEXT("hen")) == Animals[TEXT("hen")].Max, TEXT("the coop holds its usual number"));
		Inv.Add(TEXT("wood"), 40);
		Check(BuildProject(TEXT("coop")).StartsWith(TEXT("You built")) && IsBuilt(TEXT("coop")) && Inv.FindRef(TEXT("wood")) == 10
			&& FMath::IsNearlyEqual(Money, 700.0) && MaxOf(TEXT("hen")) == Animals[TEXT("hen")].Max + 4, TEXT("build the bigger coop: 4 more hens"));
		Check(BuildProject(TEXT("coop")).Contains(TEXT("already")), TEXT("build it once"));
		BuildProject(TEXT("birdbath"));
		Felled[3] = Day;
		SaveGame();
		Built.Reset();
		Felled.Init(-1, Wm::WoodlotTrees);
		LoadGame();
		Check(IsBuilt(TEXT("coop")) && IsBuilt(TEXT("birdbath")) && Felled[3] == Day, TEXT("built things and felled trees are saved"));
		NewGame();
		Check(Built.IsEmpty() && TreeStanding(3), TEXT("a new game starts with nothing built"));
	}

	// ---- Rosa: friendship and orders
	{
		NewGame();
		Check(Order.IsSet() && Order.Qty > 0 && Order.Due >= Day + 3 && Order.Due <= Day + 5, TEXT("a new game starts with an order, due in 3-5 days"));
		Check(Order.Reward == FMath::RoundToInt(BasePrice.FindRef(Order.Item) * Order.Qty * 1.7), TEXT("orders pay 1.7 times the base price"));
		Check(FriendLabel() == TEXT("Acquaintance") && Friend == 0, TEXT("Rosa starts as an acquaintance"));
		const double Seed0 = SeedCost(TEXT("wheat"));
		const double Price0 = Price(TEXT("wheat"));
		const float T0 = Time;
		Check(TalkRosa().StartsWith(TEXT("Rosa:")) && Friend == 6 && Time > T0, TEXT("a chat: friendship +6, 15 minutes"));
		TalkRosa();
		Check(Friend == 6, TEXT("one chat a day"));
		Friend = 29;
		TalkedDay = 0;
		const int32 Sun0 = Seeds.FindRef(TEXT("wheat"));
		TalkRosa();
		Check(Friend == 35 && Seeds.FindRef(TEXT("wheat")) == Sun0 + 20 && GiftsGiven.Contains(30) && FriendLabel() == TEXT("Friends"), TEXT("friends at 30: a gift of 20 seeds"));
		Check(SeedCost(TEXT("wheat")) < Seed0 && Price(TEXT("wheat")) > Price0, TEXT("friends get cheaper seeds and better prices"));
		Order.Item = TEXT("wheat");
		Order.Qty = 10;
		Order.Due = Day + 2;
		Order.Reward = 60;
		Inv.Add(TEXT("wheat"), 4);
		Check(DeliverOrder().StartsWith(TEXT("You need")) && Order.IsSet(), TEXT("can't deliver short"));
		Inv.Add(TEXT("wheat"), 12);
		const double M0 = Money, X0 = Xp;
		Check(DeliverOrder().StartsWith(TEXT("Order delivered")) && !Order.IsSet() && Inv.FindRef(TEXT("wheat")) == 2
			&& FMath::IsNearlyEqual(Money, M0 + 60.0) && Friend == 45 && Xp >= X0 + 30.0, TEXT("deliver: paid, +10 friendship, +30 XP"));
		Order.Item = TEXT("wheat");
		Order.Qty = 10;
		Order.Due = Day;
		Order.Reward = 60;
		NewDay(false);
		Check(!Order.IsSet() || Order.Due > Day, TEXT("a missed order goes to someone else"));
		Order = FWmOrder();
		if (Day % 2 == 1)
		{
			NewDay(false);
		}
		else
		{
			NewDay(false);
			NewDay(false);
		}
		Check(Order.IsSet(), TEXT("a new order every couple of days"));
		Order.Item = TEXT("potato");
		Order.Qty = 30;
		Order.Due = Day + 3;
		Order.Reward = 331;
		Friend = 59;
		TalkedDay = 0;
		TalkRosa();
		SaveGame();
		Order = FWmOrder();
		Friend = 0;
		GiftsGiven.Reset();
		LoadGame();
		Check(Order.Item == TEXT("potato") && Order.Qty == 30 && Order.Reward == 331 && Friend == 65 && GiftsGiven.Contains(60), TEXT("friendship, gifts and the order are saved"));
		NewGame();
	}

	// ---- fishing
	{
		NewGame();
		Check(FishKeys.Num() == 3 && SellOrder().Contains(TEXT("catfish")) && !SellOrder().Contains(TEXT("pike")), TEXT("the pond's three fish are loaded, and Rosa buys them"));
		Check(Pond != nullptr, TEXT("the pond is built"));
		Check(FishFor(0.05f, false) == TEXT("catfish") && FishFor(0.1f, false) == TEXT("trout") && FishFor(0.5f, false) == TEXT("perch")
			&& FishFor(0.15f, true) == TEXT("catfish") && FishFor(0.15f, false) == TEXT("trout"), TEXT("catfish are rare, and commoner at dusk"));
		const FVector2D D = Wm::DockDir();
		const FVector Shore = Wm::PondPos() + FVector(-D.Y, D.X, 0.f) * (Wm::PondR + 100.f);
		const FVector DockEnd = Wm::PondPos() + FVector(D.X, D.Y, 0.f) * (Wm::PondR - Wm::DockLen + 60.f);
		Check(Wm::CanFishFrom(Shore) && Wm::CanFishFrom(DockEnd) && Wm::OnDock(DockEnd) && !Wm::CanFishFrom(Wm::DoorPos()), TEXT("fish from the bank or the jetty"));
		Check(StartFishing(Wm::DoorPos(), 0.f).IsEmpty() && FishState == EFish::None, TEXT("no fishing from the front door"));
		Check(!StartFishing(Shore, 0.f).IsEmpty() && FishState == EFish::Wait && FishT >= 2.5f && FishT <= 7.f, TEXT("cast: a bite comes in 2.5-7 s"));
		const float T0 = Time;
		Check(Reel() == TEXT("You reeled in too early.") && FishCaught == 0 && FishState == EFish::None && Time > T0, TEXT("reeling in too early catches nothing"));
		StartFishing(DockEnd, 0.f);
		FishT = 0.f;
		TickFishing(0.1f);
		Check(FishState == EFish::Bite, TEXT("a fish bites"));
		int32 Before = 0;
		for (const FString& K : FishKeys)
		{
			Before += Inv.FindRef(K);
		}
		Reel();
		int32 After = 0;
		for (const FString& K : FishKeys)
		{
			After += Inv.FindRef(K);
		}
		Check(After == Before + 1 && FishCaught == 1, TEXT("reel in on a bite: a fish"));
		StartFishing(Shore, 0.f);
		FishT = 0.f;
		TickFishing(0.1f);
		TickFishing(1.3f);
		Check(FishState == EFish::None && FishCaught == 1, TEXT("too slow and it gets away"));
		SaveGame();
		FishCaught = 0;
		LoadGame();
		Check(FishCaught == 1, TEXT("fish caught is saved"));
		NewGame();
	}

	Check(Season(8) == 1 && Season(22) == 3, TEXT("seasons are 7 days"));
	Day = 8;
	Check(!InSeason(TEXT("potato")) && InSeason(TEXT("wheat")), TEXT("potatoes can't be sown in summer"));
	SelSeed = TEXT("wheat");
	NextSeed();
	Check(SelSeed == TEXT("potato"), TEXT("next seed skips locked crops"));
	NextSeed();
	Check(SelSeed == TEXT("wheat"), TEXT("seed choice wraps around"));

	Day = 21;   // last day of autumn: frost comes tonight
	Act(5, EWmTool::Hoe);
	SelSeed = TEXT("wheat");
	Act(5, EWmTool::Seeds);
	NewDay(false);
	Check(Season() == 3 && Cells[5].D, TEXT("winter frost withers crops"));

	IFileManager::Get().Delete(*SavePath());
	IFileManager::Get().Delete(*(SavePath() + TEXT(".bak")));
	UE_LOG(LogWillowmere, Display, TEXT("WMTEST %s (%d failed)"), Failures == 0 ? TEXT("PASSED") : TEXT("FAILED"), Failures);
	FPlatformMisc::RequestExit(false);
}

void AWmGameMode::RunShots(float DeltaSeconds)
{
	// Start with: UnrealEditor <project> -game -windowed -resx=1600 -resy=900 -wmshots
	AWmCharacter* P = Player();
	if (!P)
	{
		return;
	}
	if (ScriptStep == 0)
	{
		// Wait for shaders, meshes and distance fields to finish building so the shots show real materials.
		if (GEngine)
		{
			GEngine->bEnableOnScreenDebugMessages = false;
		}
		ScriptTimer += DeltaSeconds;
		const int32 Shaders = GShaderCompilingManager ? GShaderCompilingManager->GetNumRemainingJobs() : 0;
		const int32 Assets = FAssetCompilingManager::Get().GetNumRemainingAssets();
		static float LastLog = 0.f;
		if (ScriptTimer - LastLog > 10.f)
		{
			LastLog = ScriptTimer;
			UE_LOG(LogWillowmere, Display, TEXT("WMSHOT waiting: %d shaders, %d assets"), Shaders, Assets);
		}
		if ((Shaders > 0 || Assets > 0) && ScriptTimer < 1800.f)
		{
			return;
		}
		// A field in several stages of growth
		for (int32 i = 0; i < Cells.Num(); ++i)
		{
			const int32 Col = i % FieldCW;
			const int32 Row = i / FieldCW;
			FWmCell& C = Cells[i];
			if (Row < 2) continue;
			C.S = Col < 4 ? 1 : 2;
			if (C.S == 2)
			{
				C.C = Col < 8 ? TEXT("wheat") : TEXT("potato");
				C.G = (Row - 2) * 0.5f;
				C.W = Row % 2 == 0;
			}
		}
		Cells[3].S = 3;
		Field->RefreshAll();
		// a yard full of animals, with eggs, milk and wool waiting
		Herd.Add(TEXT("hen"), 6);
		Herd.Add(TEXT("cow"), 2);
		Herd.Add(TEXT("pig"), 2);
		Herd.Add(TEXT("sheep"), 3);
		Waiting.Add(TEXT("egg"), 6);
		Waiting.Add(TEXT("milk"), 2);
		Waiting.Add(TEXT("truffle"), 1);
		WoolGrow = 2.f;
		if (Yard)
		{
			Yard->Sync();
		}
		ScriptStep = 1;
		ScriptTimer = 0.f;
	}
	ScriptTimer += DeltaSeconds;

	struct FShot
	{
		const TCHAR* Name;
		float Time;
		FVector Pos;
		float Yaw;
		float Pitch;
		EWmTool Tool;
		bool bMenu = false;
		bool bDrive = false;
		bool bFish = false;
		bool bJournal = false;
		bool bBuild = false;
	};
	const FVector Edge = Wm::G2U(FieldX0 + FieldCW * Wm::CellM * 0.5f, FieldZ0 - 2.f) + FVector(0, 0, 100.f);
	const FShot Shots[] = {
		{TEXT("field_morning"), 8.f * 60.f, Edge, 180.f, -25.f, EWmTool::Seeds},
		{TEXT("field_noon"), 13.f * 60.f, Edge + FVector(-500, 0, 0), 180.f, -40.f, EWmTool::Can},
		{TEXT("start_view"), 9.5f * 60.f, Wm::G2U(2.f, -20.f) + FVector(0, 0, 100.f), -115.f, -12.f, EWmTool::Hoe},
		{TEXT("house"), 17.f * 60.f, Wm::DoorPos() + FVector(-900, -500, 100.f), 30.f, 0.f, EWmTool::Hand},
		{TEXT("tractor"), 10.f * 60.f, Wm::TractorStart() + FVector(-750, 450, 100.f), -35.f, -6.f, EWmTool::Hoe},
		{TEXT("driving"), 9.f * 60.f, FVector::ZeroVector, 0.f, 0.f, EWmTool::Hoe, false, true},
		{TEXT("silo"), 15.f * 60.f, FVector(1700.f, 2900.f, 100.f), 40.f, 4.f, EWmTool::Hand},
		{TEXT("market_stand"), 11.f * 60.f, Wm::StandFront() + FVector(-700, -500, 100.f), 35.f, -2.f, EWmTool::Hand},
		{TEXT("market_menu"), 11.5f * 60.f, Wm::StandFront() + FVector(0, 0, 100.f), 0.f, -8.f, EWmTool::Hand, true},
		{TEXT("pond"), 17.5f * 60.f, Wm::PondPos() + FVector(Wm::DockDir().X, Wm::DockDir().Y, 0.f) * (Wm::PondR + 900.f) + FVector(0, 0, 220.f),
			FMath::RadiansToDegrees(FMath::Atan2(-Wm::DockDir().Y, -Wm::DockDir().X)) + 12.f, -8.f, EWmTool::Hand},
		{TEXT("fishing"), 18.3f * 60.f, Wm::PondPos() + FVector(Wm::DockDir().X, Wm::DockDir().Y, 0.f) * (Wm::PondR - Wm::DockLen + 120.f) + FVector(0, 0, 130.f),
			FMath::RadiansToDegrees(FMath::Atan2(-Wm::DockDir().Y, -Wm::DockDir().X)) - 20.f, -14.f, EWmTool::Hand, false, false, true},
		{TEXT("journal"), 12.f * 60.f, Wm::DoorPos() + FVector(-600, 0, 100.f), 0.f, 0.f, EWmTool::Fert, false, false, false, true},
		{TEXT("woodlot"), 9.5f * 60.f, Wm::WoodlotPos() + FVector(-2600.f, 900.f, 170.f), -18.f, -4.f, EWmTool::Axe},
		{TEXT("workbench"), 16.f * 60.f, Wm::WorkbenchPos() + FVector(-200.f, 0.f, 100.f), 0.f, -10.f, EWmTool::Axe, false, false, false, false, true},
		{TEXT("house_decor"), 18.4f * 60.f, Wm::HousePos() + FVector(-1500.f, 600.f, 170.f), -5.f, -4.f, EWmTool::Hand},
		{TEXT("rosa"), 10.5f * 60.f, Wm::StandFront() + FVector(-60.f, 60.f, 160.f), -8.f, -6.f, EWmTool::Hand},
		{TEXT("order_board"), 11.f * 60.f, Wm::StandPos() + FVector(-330.f, -340.f, 120.f), -13.f, -6.f, EWmTool::Hand},
		{TEXT("animal_yard"), 10.5f * 60.f, FVector(4250.f, -250.f, 190.f), -32.f, -9.f, EWmTool::Hand},
		{TEXT("barn"), 16.f * 60.f, FVector(5300.f, -500.f, 170.f), -60.f, 2.f, EWmTool::Hand},
		{TEXT("sunset"), 19.6f * 60.f, Edge + FVector(-300, 0, 0), 160.f, -10.f, EWmTool::Hoe},
		{TEXT("night"), 23.f * 60.f, Edge, 180.f, -20.f, EWmTool::Seeds},
	};
	const int32 Count = UE_ARRAY_COUNT(Shots);
	const int32 Index = (ScriptStep - 1) / 2;
	if (Index >= Count)
	{
		if (ScriptTimer > 2.f)
		{
			FPlatformMisc::RequestExit(false);
		}
		return;
	}
	const FShot& S = Shots[Index];
	if ((ScriptStep - 1) % 2 == 0)
	{
		Time = S.Time;
		if (P->Driving)
		{
			P->ExitTractor();
		}
		if (S.bDrive)
		{
			Tractor->Place(FVector(900.f, -6800.f, 0.f), 90.f);
			Tractor->SetImplement(EWmImplement::Plow);
			Tractor->ToggleLowered();
			P->EnterTractor(Tractor);
			P->AutoDrive = FVector2D(0.f, 1.f);   // drive into the field so the plowed strip shows
			if (P->Controller)
			{
				P->Controller->SetControlRotation(FRotator(-22.f, 90.f + 160.f, 0.f));   // look back over the plow
			}
		}
		else
		{
			P->SetView(S.Pos, S.Yaw, S.Pitch);
		}
		P->SelectTool(S.Tool);
		StopFishing();
		if (S.bFish)
		{
			StartFishing(S.Pos, S.Yaw);
			FishT = 1000.f;   // keep the bobber out for the picture
		}
		if (FCString::Strcmp(S.Name, TEXT("woodlot")) == 0)
		{
			for (int32 i : {1, 4, 6})
			{
				Felled[i] = Day - 1;   // a few stumps
			}
			Felled[9] = Day - 5;   // and a sapling
			if (Woodlot)
			{
				Woodlot->Sync();
			}
		}
		if (S.bBuild)
		{
			Inv.Add(TEXT("wood"), 48);
			Money = 2600.0;
			Built = {TEXT("birdbath"), TEXT("lanterns")};
			SyncDecor();
			P->OpenBuild();
		}
		else if (P->bMenu && P->bBuildMenu)
		{
			P->CloseMenu();
		}
		if (FCString::Strcmp(S.Name, TEXT("house_decor")) == 0)
		{
			Built.Reset();
			for (const FProject& Pr : Projects)
			{
				Built.Add(Pr.Key);
			}
			SyncDecor();
		}
		if (S.bJournal)
		{
			Xp = XpFor(4) + 60.0;
			for (const TCHAR* K : {TEXT("seed_carrot"), TEXT("seed_corn"), TEXT("compost"), TEXT("green_thumb")})
			{
				LearnSkill(K);
			}
			Toasts.Reset();
			P->OpenJournal();
			P->JournalSel = TEXT("seed_tomato");
		}
		else if (P->bJournal)
		{
			P->CloseJournal();
			Skills.Reset();
			Xp = 0.0;
		}
		if (S.bMenu)
		{
			Inv.Add(TEXT("wheat"), 24);
			Inv.Add(TEXT("potato"), 9);
			P->OpenMarket();
		}
		else if (P->bMenu && !S.bBuild)
		{
			P->CloseMenu();
		}
		++ScriptStep;
		ScriptTimer = 0.f;
	}
	else if (ScriptTimer > 1.f && ScriptTimer < 1.5f)
	{
		IStreamingManager::Get().StreamAllResources(10.f);   // full-resolution textures for this view
		ScriptTimer = 1.5f;
	}
	else if (ScriptTimer > 6.f)   // let the camera exposure and Lumen settle
	{
		const FString File = FPaths::ProjectSavedDir() / TEXT("Shots") / FString(S.Name) + TEXT(".png");
		FScreenshotRequest::RequestScreenshot(File, true, false);
		P->AutoDrive = FVector2D::ZeroVector;
		UE_LOG(LogWillowmere, Display, TEXT("WMSHOT %s"), *File);
		++ScriptStep;
		ScriptTimer = 0.f;
	}
}
