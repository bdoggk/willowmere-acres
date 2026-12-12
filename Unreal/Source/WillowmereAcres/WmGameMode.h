#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "WmTypes.h"
#include "WmGameMode.generated.h"

class AWmField;
class AWmSky;
class AWmCharacter;

struct FWmToast
{
	FString Text;
	double Until = 0.0;
};

/**
 * Game rules and state for Willowmere Acres: the clock, money, seeds, the field and saving.
 * Content (crops, start money, rain chances) comes from the repo's data/*.json, shared with the Godot version.
 */
UCLASS()
class AWmGameMode : public AGameModeBase
{
	GENERATED_BODY()

public:
	AWmGameMode();

	virtual void InitGame(const FString& MapName, const FString& Options, FString& ErrorMessage) override;
	virtual APawn* SpawnDefaultPawnFor_Implementation(AController* NewPlayer, AActor* StartSpot) override;
	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;

	// ---- content ----
	TMap<FString, FWmCrop> Crops;
	TArray<FString> CropOrder;
	TMap<FString, FString> ItemNames;
	TMap<FString, double> BasePrice;
	TArray<FString> RosaLines;

	// ---- state ----
	int32 Day = 1;
	float Time = Wm::DayStart;
	double Money = 0.0;
	bool bRain = false;
	TMap<FString, int32> Seeds;
	TMap<FString, int32> Inv;
	FString SelSeed = TEXT("wheat");
	TArray<FWmCell> Cells;
	int32 Harvested = 0;
	double Earned = 0.0;
	/** Today's price multiplier per item, and yesterday's (for the trend marker). */
	TMap<FString, double> PriceMult;
	TMap<FString, double> PrevMult;
	TArray<FWmToast> Toasts;
	/** Real seconds left of the fade to black when sleeping. */
	float SleepFade = 0.f;

	UPROPERTY() TObjectPtr<AWmField> Field;
	UPROPERTY() TObjectPtr<AWmSky> Sky;

	// ---- rules ----
	int32 Season(int32 ForDay = -1) const;
	FString SeasonName() const;
	bool IsRipe(const FWmCell& C) const;
	bool CropUnlocked(const FString& Key) const;
	bool InSeason(const FString& Key) const;
	void NextSeed();

	/** Use a tool on a cell. Returns a short message for the player ("" = done quietly). */
	FString Act(int32 Index, EWmTool Tool);

	/** What the tool would do on that cell, for the on-screen hint. */
	FString Hint(int32 Index, EWmTool Tool) const;

	// ---- market ----
	double Price(const FString& Item) const;
	/** +1 rising, -1 falling, 0 steady since yesterday. */
	int32 Trend(const FString& Item) const;
	void RollPrices();
	FString Sell(const FString& Item, int32 N);
	FString SellAll();
	FString BuySeeds(const FString& Crop, int32 N);
	FString RosaGreeting() const;
	TArray<FWmMenuRow> MarketRows(int32 BuyQty) const;
	/** Run a market row. Returns the message to show. */
	FString MarketAct(const FWmMenuRow& Row, int32 BuyQty);

	void Sleep();
	void NewDay(bool bPassedOut);
	void Say(const FString& Msg, float Seconds = 4.f);

	// ---- saving ----
	FString SavePath() const;
	bool SaveGame();
	bool LoadGame();
	void NewGame();

	/** Folder holding crops.json and the other data files. */
	static FString DataDir();

private:
	void LoadData();
	void BuildWorld();
	void RunAutoTest(float DeltaSeconds);
	void RunShots(float DeltaSeconds);
	AWmCharacter* Player() const;

	double StartMoney = 1500.0;
	float FieldX0 = -62.f;
	float FieldZ0 = -12.f;
	int32 FieldCW = 12;
	int32 FieldCH = 10;
	bool bHasPlayerPos = false;
	FVector PlayerPos = FVector::ZeroVector;
	float PlayerYaw = 0.f;
	TMap<FString, float> RainChance;
	float AutosaveTimer = 0.f;

	// command-line test modes: -wmtest (rules check) and -wmshots (screenshots)
	bool bAutoTest = false;
	bool bShots = false;
	int32 ScriptStep = 0;
	float ScriptTimer = 0.f;
	int32 Failures = 0;
};
