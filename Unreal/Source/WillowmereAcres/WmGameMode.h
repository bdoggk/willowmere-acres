#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "WmTypes.h"
#include "WmGameMode.generated.h"

class AWmField;
class AWmSky;
class AWmCharacter;
class AWmTractor;
class AWmYard;
class AWmPond;

struct FWmToast
{
	FString Text;
	double Until = 0.0;
};

/**
 * Game rules and state for Willowmere Acres: the clock, money, seeds, the field and saving.
 * Content (crops, start money, rain chances) comes from the repo's data/ JSON files, shared with the Godot version.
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
	TMap<FString, double> ImplementPrice;   // from implements.json
	double HopperUpgradePrice = 1500.0;
	int32 HopperUpgradeAdds = 300;
	int32 HopperMax = 1000;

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

	// ---- tractor ----
	float Fuel = 100.f;              // percent
	TMap<FString, int32> Hopper;     // grain on the tractor, by crop
	int32 HopperCap = 400;
	bool bSprayerOwned = false;
	TArray<FWmToast> Toasts;
	/** Real seconds left of the fade to black when sleeping. */
	float SleepFade = 0.f;

	// ---- animals ----
	TMap<FString, FWmAnimalDef> Animals;   // from animals.json, by kind
	double FeedPrice = 3.0;
	TMap<FString, int32> Herd;             // how many of each kind you own
	int32 Feed = 0;                        // scoops of animal feed
	TMap<FString, int32> Waiting;          // eggs, milk and truffles ready to collect
	float WoolGrow = 0.f;                  // bags of wool grown on the flock
	TMap<FString, int32> ChoreDay;         // the day each kind was last petted
	UPROPERTY() TObjectPtr<AWmYard> Yard;

	FString BuyAnimal(const FString& Kind);
	FString BuyFeed(int32 N);
	/** Collect what a kind of animal made, or give them some attention. Returns the message. */
	FString Chore(const FString& Kind);
	/** What Chore would do, for the on-screen prompt. */
	FString ChoreHint(const FString& Kind) const;
	/** The yard station you're standing at ("hen", "cow", "pig", "sheep"), or "". */
	FString StationAt(const FVector& Pos) const;
	int32 WoolReady() const { return FMath::FloorToInt(WoolGrow + 1e-4f); }
	/** Every item Rosa buys, crops first. */
	TArray<FString> SellOrder() const;

	// ---- fishing ----
	enum class EFish : uint8 { None, Wait, Bite };
	EFish FishState = EFish::None;
	float FishT = 0.f;                     // seconds until a bite, or until the fish gets away
	FVector FishFrom = FVector::ZeroVector;
	int32 FishCaught = 0;
	TArray<FString> FishKeys;              // items.json entries marked "fish"
	UPROPERTY() TObjectPtr<AWmPond> Pond;

	/** Cast from where you stand. Returns the message (empty if you can't fish here). */
	FString StartFishing(const FVector& From, float FacingYaw);
	/** Reel in: a catch if a fish is biting, else nothing. */
	FString Reel();
	void StopFishing();
	/** Count down to a bite, and let the fish get away if you're too slow. */
	void TickFishing(float Dt);
	/** Which fish a roll (0..1) catches; catfish bite more at dusk and night. */
	static FString FishFor(float Roll, bool bDusk, bool bAngler = false);
	bool IsDusk() const { return Time > 18.f * 60.f || Time < 7.f * 60.f; }

	// ---- skills journal (milestone 6) ----
	TMap<FString, FWmSkill> SkillDefs;              // from skills.json
	TArray<FString> SkillOrder;                     // as listed in the file
	TArray<TPair<FString, FString>> Branches;       // key, title
	TMap<FString, FWmFert> FertDefs;                // from fertilizers.json
	TArray<FString> FertOrder;
	double Xp = 0.0;
	TArray<FString> Skills;                         // learned
	TMap<FString, int32> Ferts;                     // bags of each fertilizer
	FString SelFert = TEXT("basic");
	/** The journal is open: the clock stops. */
	bool bJournalOpen = false;

	bool HasSkill(const FString& Id) const { return Skills.Contains(Id); }
	static double XpFor(int32 Lv) { return 50.0 * (Lv - 1) * Lv / 2.0; }
	int32 Level() const;
	/** One point at level 1, then two more every level. */
	int32 SkillPoints() const { return 1 + 2 * (Level() - 1) - Skills.Num(); }
	/** "" if the skill can be learned now, otherwise why not. */
	FString SkillBlock(const FString& Id) const;
	/** Learn a skill. Returns the message ("" = couldn't). */
	FString LearnSkill(const FString& Id);
	void GainXp(double V);
	/** Skills whose part of the farm isn't in this version yet: what they'll do and when. */
	FString SkillNote(const FString& Id) const;
	/** The skills of a branch, in file order. */
	TArray<FString> BranchSkills(const FString& Branch) const;
	bool FertUnlocked(const FString& Key) const;
	void NextFert();
	FString BuyFert(const FString& Key, int32 N);
	/** Nights of growth a crop gains overnight. */
	float GrowthPerNight(bool bWatered, const FString& Fert) const;
	/** Crops a ripe cell gives when harvested. */
	int32 HarvestYield(const FWmCell& C) const;
	float FuelMult() const { return HasSkill(TEXT("frugal_engine")) ? 0.65f : 1.f; }

	// ---- Rosa: friendship and orders (milestone 7) ----
	int32 Friend = 0;                    // 0-100
	int32 TalkedDay = 0;
	TArray<int32> GiftsGiven;            // friendship levels she has given a gift at
	FWmOrder Order;
	FString FriendLabel() const;
	/** Chat with Rosa, once a day. Returns what she says. */
	FString TalkRosa();
	FWmOrder MakeOrder() const;
	FString DeliverOrder();
	/** What a seed costs today: friends get a discount. */
	double SeedCost(const FString& Crop) const;
	/** Show the order on the board beside the stand. */
	void UpdateBoard();
	UPROPERTY() TObjectPtr<class UTextRenderComponent> BoardText;
	UPROPERTY() TObjectPtr<USceneComponent> BoardNote;

	// ---- woodcutting and building (milestone 8) ----
	struct FProject
	{
		FString Key;
		FString Name;
		double Price = 0.0;
		int32 Wood = 0;
		FString Desc;
	};
	TArray<FProject> Projects;              // decorations from decor.json, then farm upgrades
	TArray<int32> Felled;                   // per woodlot tree: the day it was felled, or -1 standing
	TArray<int32> Hits;                     // swings so far on each standing tree (not saved)
	TArray<FString> Built;                  // projects finished
	UPROPERTY() TObjectPtr<class AWmWoodlot> Woodlot;
	UPROPERTY() TObjectPtr<AActor> Decor;

	/** The standing tree within reach in front of you, or -1. */
	int32 TreeAt(const FVector& Pos, const FVector& Facing) const;
	bool TreeStanding(int32 i) const { return Felled.IsValidIndex(i) && Felled[i] < 0; }
	/** 0 = gone (stump), up to 1 = full grown. */
	float TreeGrowth(int32 i) const;
	/** Swing the axe at a tree. Returns the message ("" = a quiet swing). */
	FString Chop(int32 i);
	TArray<FWmMenuRow> BuildRows() const;
	FString BuildProject(const FString& Key);
	bool IsBuilt(const FString& Key) const { return Built.Contains(Key); }
	/** How many of a kind of animal the yard holds, with any extensions built. */
	int32 MaxOf(const FString& Kind) const;
	/** Rebuild the decorations, extensions and log pile to match what's built. */
	void SyncDecor();

	UPROPERTY() TObjectPtr<AWmField> Field;
	UPROPERTY() TObjectPtr<AWmSky> Sky;
	UPROPERTY() TObjectPtr<AWmTractor> Tractor;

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

	// ---- machines ----
	/** An implement working one cell. Returns true if the cell changed. */
	bool MachineAct(int32 Index, EWmImplement Implement);
	bool ImplementOwned(EWmImplement Implement) const;
	int32 HopperTotal() const;
	/** Move the hopper's grain into the farm store. Returns the message. */
	FString UnloadHopper();
	/** Buy up to Percent of fuel at $1.50 a percent. Returns false if there was no money for it. */
	bool Refuel(float Percent);
	/** Say a message, but not again under the same key for Cooldown seconds. */
	void SayOnce(const FString& Key, const FString& Msg, float Cooldown);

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
	void LoadAnimals();
	void LoadSkills();
	void LoadProjects();
	/** Feed the animals and collect overnight produce. Adds lines to the morning report. */
	void AnimalNight(int32 OldSeason, TArray<FString>& Report);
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
	bool bHasTractorPos = false;
	FVector TractorPos = FVector::ZeroVector;
	float TractorYaw = 0.f;
	int32 TractorImplement = 0;
	TMap<FString, double> SaidAt;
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
