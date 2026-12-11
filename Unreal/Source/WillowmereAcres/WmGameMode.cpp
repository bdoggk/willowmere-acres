#include "WmGameMode.h"

#include "Components/HierarchicalInstancedStaticMeshComponent.h"
#include "Dom/JsonObject.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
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
	const TArray<FString> Candidates = {
		FPaths::ProjectContentDir() / TEXT("Data"),
		FPaths::ProjectDir() / TEXT("Data"),
		FPaths::ProjectDir() / TEXT("../data"),
	};
	for (const FString& Dir : Candidates)
	{
		if (FPaths::FileExists(Dir / TEXT("crops.json")))
		{
			return FPaths::ConvertRelativePathToFull(Dir);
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
		const TSharedPtr<FJsonObject>* Rain;
		if (O->TryGetObjectField(TEXT("rain_chance"), Rain))
		{
			for (const auto& P : (*Rain)->Values)
			{
				RainChance.Add(FString(P.Key), float(P.Value->AsNumber()));
			}
		}
	}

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
	WmBuild::Part(Land, TEXT("Cube"), FVector(900.f, 900.f, 1.f), FVector(0, 0, -0.5f), Grass);

	// dirt path from the house door to the Home field
	const FLinearColor Dirt = WmBuild::Hex(TEXT("9c8460"));
	const FVector Door = Wm::DoorPos() / 100.f;
	WmBuild::Part(Land, TEXT("Cube"), FVector(Door.X + 1.f, 2.2f, 0.04f), FVector(Door.X * 0.5f, 0.f, 0.01f), Dirt);
	WmBuild::Part(Land, TEXT("Cube"), FVector(2.2f, 24.f, 0.04f), FVector(0.f, -12.f, 0.01f), Dirt);

	// ---- farmhouse (simple shapes, original design)
	const FVector H = Wm::HousePos() / 100.f;
	const FLinearColor Siding = WmBuild::Hex(TEXT("e9dcc0"));
	const FLinearColor Roof = WmBuild::Hex(TEXT("7a3b2e"));
	const FLinearColor Trim = WmBuild::Hex(TEXT("f6f1e6"));
	const FLinearColor Glass = WmBuild::Hex(TEXT("2e3d47"));
	WmBuild::Part(Land, TEXT("Cube"), FVector(8.f, 11.f, 4.f), H + FVector(0, 0, 2.f), Siding);
	WmBuild::Part(Land, TEXT("Cube"), FVector(8.4f, 11.4f, 0.4f), H + FVector(0, 0, 0.2f), WmBuild::Hex(TEXT("8b8478")));
	WmBuild::Part(Land, TEXT("Cube"), FVector(5.0f, 12.f, 0.25f), H + FVector(-2.1f, 0, 5.25f), Roof, FRotator(30.f, 0, 0));
	WmBuild::Part(Land, TEXT("Cube"), FVector(5.0f, 12.f, 0.25f), H + FVector(2.1f, 0, 5.25f), Roof, FRotator(-30.f, 0, 0));
	// gable ends: a stack of shrinking boards
	for (int32 i = 0; i < 6; ++i)
	{
		const float Wd = 8.f * (1.f - (i + 0.5f) / 6.f);
		for (float Side : {-5.45f, 5.45f})
		{
			WmBuild::Part(Land, TEXT("Cube"), FVector(Wd, 0.1f, 0.4f), H + FVector(0, Side, 4.2f + i * 0.4f), Siding);
		}
	}
	const float Front = H.X - 4.f;
	WmBuild::Part(Land, TEXT("Cube"), FVector(0.12f, 1.3f, 2.2f), FVector(Front - 0.03f, H.Y, 1.1f), WmBuild::Hex(TEXT("5b3a26")));
	for (float Y : {-3.2f, 3.2f})
	{
		WmBuild::Part(Land, TEXT("Cube"), FVector(0.1f, 1.6f, 1.3f), FVector(Front - 0.03f, H.Y + Y, 2.2f), Trim);
		WmBuild::Part(Land, TEXT("Cube"), FVector(0.12f, 1.3f, 1.05f), FVector(Front - 0.06f, H.Y + Y, 2.2f), Glass);
	}
	WmBuild::Part(Land, TEXT("Cube"), FVector(1.6f, 2.6f, 0.2f), FVector(Front - 0.8f, H.Y, 0.1f), WmBuild::Hex(TEXT("8a6a45")));
	WmBuild::Part(Land, TEXT("Cube"), FVector(0.6f, 0.6f, 1.6f), H + FVector(1.5f, 3.5f, 6.4f), WmBuild::Hex(TEXT("8a5a44")));

	// ---- trees around the farm
	FRandomStream R(20261211);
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

	// ---- grass tufts, kept off the field, the path and the house
	UHierarchicalInstancedStaticMeshComponent* Tufts[] = {
		WmBuild::Instanced(Land, TEXT("Cone"), WmBuild::Hex(TEXT("6c9a3e")), false, false),
		WmBuild::Instanced(Land, TEXT("Cone"), WmBuild::Hex(TEXT("7fae48")), false, false),
		WmBuild::Instanced(Land, TEXT("Cone"), WmBuild::Hex(TEXT("557f31")), false, false),
	};
	const FVector FA = Wm::G2U(FieldX0, FieldZ0) / 100.f;
	const FVector FB = Wm::G2U(FieldX0 + FieldCW * Wm::CellM, FieldZ0 + FieldCH * Wm::CellM) / 100.f;
	const FBox2D FieldBox(FVector2D(FMath::Min(FA.X, FB.X) - 1, FMath::Min(FA.Y, FB.Y) - 1), FVector2D(FMath::Max(FA.X, FB.X) + 1, FMath::Max(FA.Y, FB.Y) + 1));
	const FBox2D HouseBox(FVector2D(H.X - 6, H.Y - 7), FVector2D(H.X + 5, H.Y + 7));
	for (int32 i = 0; i < 14000; ++i)
	{
		const FVector2D P(R.FRandRange(-80.f, 80.f), R.FRandRange(-80.f, 80.f));
		const bool bPath = (FMath::Abs(P.Y) < 1.6f && P.X > -1.5f && P.X < Door.X + 1) || (FMath::Abs(P.X) < 1.6f && P.Y < 1.f && P.Y > -25.f);
		if (FieldBox.IsInside(P) || HouseBox.IsInside(P) || bPath)
		{
			continue;
		}
		const float Ht = R.FRandRange(0.12f, 0.34f);
		const float Wd = R.FRandRange(0.04f, 0.08f);
		const FRotator Lean(R.FRandRange(-12.f, 12.f), R.FRandRange(0.f, 360.f), R.FRandRange(-12.f, 12.f));
		Tufts[R.RandHelper(3)]->AddInstance(FTransform(Lean, FVector(P.X * 100.f, P.Y * 100.f, Ht * 45.f), FVector(Wd, Wd, Ht)), true);
	}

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
	return C && C->Skill.IsEmpty();   // skills come in a later milestone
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

	case EWmTool::Hand:
		if (IsRipe(C) && Crop)
		{
			Inv.FindOrAdd(C.C) += Crop->Yield;
			Harvested += Crop->Yield;
			Msg = FString::Printf(TEXT("+%d %s"), Crop->Yield, *Crop->Name);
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
		const int32 Left = FMath::CeilToInt((Crop->Days - C.G) / 1.f);
		return FString::Printf(TEXT("i:%s, %s, ripe in about %d night%s if watered"), *Crop->Name, C.W ? TEXT("watered") : TEXT("dry"), Left, Left == 1 ? TEXT("") : TEXT("s"));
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
	default:
		return C.S == 3 ? TEXT("i:Stubble: hoe it to sow again") : TEXT("");
	}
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
			C.G += C.W ? 1.f : 0.5f;   // watered crops grow twice as fast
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

	if (SleepFade > 0.f)
	{
		SleepFade -= DeltaSeconds;
	}
	else if (!bShots)
	{
		Time += DeltaSeconds * Wm::MinPerSec;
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
	Seeds.Add(TEXT("wheat"), 60);
	Seeds.Add(TEXT("potato"), 20);
	SelSeed = TEXT("wheat");
	Harvested = 0;
	Cells.Init(FWmCell(), FieldCW * FieldCH);
	bHasPlayerPos = false;
	if (Field)
	{
		Field->RefreshAll();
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

	TArray<TSharedPtr<FJsonValue>> Arr;
	for (const FWmCell& C : Cells)
	{
		TSharedRef<FJsonObject> O = MakeShared<FJsonObject>();
		O->SetNumberField(TEXT("s"), C.S);
		O->SetStringField(TEXT("c"), C.C);
		O->SetNumberField(TEXT("g"), C.G);
		O->SetBoolField(TEXT("w"), C.W);
		O->SetBoolField(TEXT("d"), C.D);
		Arr.Add(MakeShared<FJsonValueObject>(O));
	}
	TSharedRef<FJsonObject> CellsObj = MakeShared<FJsonObject>();
	CellsObj->SetArrayField(TEXT("A"), Arr);
	Root->SetObjectField(TEXT("cells"), CellsObj);

	if (AWmCharacter* P = Player())
	{
		const FVector L = P->GetActorLocation();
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
	};
	const FVector Edge = Wm::G2U(FieldX0 + FieldCW * Wm::CellM * 0.5f, FieldZ0 - 2.f) + FVector(0, 0, 100.f);
	const FShot Shots[] = {
		{TEXT("field_morning"), 8.f * 60.f, Edge, 180.f, -25.f, EWmTool::Seeds},
		{TEXT("field_noon"), 13.f * 60.f, Edge + FVector(-500, 0, 0), 180.f, -40.f, EWmTool::Can},
		{TEXT("start_view"), 9.5f * 60.f, Wm::G2U(2.f, -20.f) + FVector(0, 0, 100.f), -115.f, -12.f, EWmTool::Hoe},
		{TEXT("house"), 17.f * 60.f, Wm::DoorPos() + FVector(-900, -500, 100.f), 30.f, 0.f, EWmTool::Hand},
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
		P->SetView(S.Pos, S.Yaw, S.Pitch);
		P->SelectTool(S.Tool);
		++ScriptStep;
		ScriptTimer = 0.f;
	}
	else if (ScriptTimer > 4.f)   // let the camera exposure settle
	{
		const FString File = FPaths::ProjectSavedDir() / TEXT("Shots") / FString(S.Name) + TEXT(".png");
		FScreenshotRequest::RequestScreenshot(File, true, false);
		UE_LOG(LogWillowmere, Display, TEXT("WMSHOT %s"), *File);
		++ScriptStep;
		ScriptTimer = 0.f;
	}
}
