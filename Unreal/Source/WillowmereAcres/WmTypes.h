#pragma once

#include "CoreMinimal.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"

namespace Wm
{
	/** A handheld build (Android, for the AYN Thor), or the PC with -handheld to preview it:
	 *  controller only, lighter ground cover, bigger text for the small screen. */
	inline bool Handheld()
	{
		static const bool bHandheld = PLATFORM_ANDROID || FParse::Param(FCommandLine::Get(), TEXT("handheld"));
		return bHandheld;
	}
}

/** One crop type, read from data/crops.json. */
struct FWmCrop
{
	FString Key;
	FString Name;
	float Days = 3.f;      // nights of watered growth until ripe
	int32 SeedPrice = 0;
	int32 Yield = 1;
	TArray<FString> Seasons;
	int32 NX = 2;          // plants per cell, across
	int32 NZ = 2;          // plants per cell, along
	FString Skill;         // skill that unlocks it ("" = available from the start)
};

/** One kind of farm animal, read from data/animals.json. */
struct FWmAnimalDef
{
	FString Key;
	FString Name;
	double Price = 0.0;
	int32 Max = 0;
	int32 Feed = 1;               // scoops eaten each night
	TArray<FString> FeedAlt;      // crops eaten from the store when there's no feed
	FString Product;              // item key
	float PerDay = 1.f;           // products per night; below 1 it's a chance
	bool bGrazes = false;         // eats grass for free outside winter
};

/** One skill in the journal, read from data/skills.json. */
struct FWmSkill
{
	FString Key;
	FString Branch;
	FString Name;
	int32 Lvl = 1;          // level needed
	FString Req;            // skill needed first ("" = none)
	int32 Col = 0;          // place in the branch's tree: column 0-2, row 0-3
	int32 Row = 0;
	FString Desc;
	FString Flavor;
};

/** One fertilizer, read from data/fertilizers.json. */
struct FWmFert
{
	FString Key;
	FString Name;
	double Price = 0.0;
	float Grow = 0.f;       // extra nights of growth each night
	int32 Bonus = 0;        // extra crops per plot
	FString Skill;          // skill that unlocks it
	FString Desc;
};

/** Rosa's current order: bring her Qty of Item by the end of day Due. */
struct FWmOrder
{
	FString Item;           // "" = no order
	int32 Qty = 0;
	int32 Due = 0;
	int32 Reward = 0;
	bool IsSet() const { return !Item.IsEmpty(); }
};

/** One 3x3 m field cell. Mirrors the Godot save format: s, c, g, w, d. */
struct FWmCell
{
	int32 S = 0;     // 0 meadow, 1 hoed, 2 planted, 3 stubble
	FString C;       // crop key
	float G = 0.f;   // growth (nights)
	bool W = false;  // watered today
	bool D = false;  // dead (frost)
	FString F;       // fertilizer key ("" = none)
};

/** One line of a menu, such as the market stand's. */
struct FWmMenuRow
{
	enum EKind : uint8 { SellAll, Sell, Buy, Upgrade, BuyFeed, BuyAnimal, BuyFert, Talk, Deliver, Build, Close };
	EKind Kind = Close;
	FString Key;       // item or crop key
	FString Label;     // left text
	FString Right;     // right-aligned text (price, count)
	bool bEnabled = true;
	bool bHeading = false;   // a section title, not selectable
	/** Things to buy stay selectable while greyed out, so you can still read the price. */
	bool IsShopRow() const { return Kind == Buy || Kind == Upgrade || Kind == BuyFeed || Kind == BuyAnimal || Kind == BuyFert || Kind == Talk || Kind == Deliver || Kind == Build; }
};

enum class EWmTool : uint8
{
	Hoe,
	Seeds,
	Can,
	Hand,
	Fert,
	Axe,
	Count
};

enum class EWmImplement : uint8
{
	Plow,
	Seeder,
	Harvester,
	Sprayer,
	Count
};

namespace Wm
{
	constexpr float DayStart = 360.f;   // 06:00, in minutes
	constexpr float PassOut = 1560.f;   // 02:00 next morning
	constexpr float MinPerSec = 1.2f;   // in-game minutes per real second
	constexpr float CellM = 3.f;        // cell size in metres

	/** Godot world (x right, -z forward, metres) to Unreal (X forward, Y right, Z up, centimetres). */
	inline FVector G2U(float GX, float GZ, float GY = 0.f)
	{
		return FVector(-GZ * 100.f, GX * 100.f, GY * 100.f);
	}

	/** The farmhouse centre and its front door (where you go to sleep), as in the Godot version. */
	inline FVector HousePos() { return G2U(0.f, -32.f); }
	inline FVector DoorPos() { return G2U(0.f, -25.8f); }
	/** Rosa's market stand east of the house, and the spot in front of its counter. */
	inline FVector StandPos() { return G2U(28.f, -27.f); }
	inline FVector StandFront() { return G2U(28.f, -24.6f); }

	/** Farm buildings: the grain silo and the fuel pump beside it, east of the market. */
	inline FVector SiloPos() { return G2U(50.f, -40.f); }
	inline FVector PumpPos() { return G2U(40.f, -33.f); }
	inline FVector TractorStart() { return G2U(10.f, -19.f); }

	inline FString ImplementName(EWmImplement I)
	{
		switch (I)
		{
		case EWmImplement::Plow: return TEXT("Plow");
		case EWmImplement::Seeder: return TEXT("Seeder");
		case EWmImplement::Harvester: return TEXT("Harvester");
		case EWmImplement::Sprayer: return TEXT("Sprayer");
		default: return TEXT("");
		}
	}

	/**
	 * The animal yard behind the house (centimetres): a fenced paddock with a hen coop, a cow barn and a shearing post,
	 * and a pig sty fenced off at the far end. You walk in through the gate on the house side.
	 */
	inline FVector YardMin() { return FVector(4600.f, -2300.f, 0.f); }
	inline FVector YardMax() { return FVector(7900.f, 200.f, 0.f); }
	inline float StyFenceX() { return 6950.f; }
	/** Where hens, cows and sheep wander, and where the pigs do. */
	inline FBox2D RoamBox() { return FBox2D(FVector2D(4850.f, -1150.f), FVector2D(6750.f, 0.f)); }
	inline FBox2D StyBox() { return FBox2D(FVector2D(7150.f, -2050.f), FVector2D(7700.f, -150.f)); }
	inline FVector CoopPos() { return FVector(5100.f, -1800.f, 0.f); }
	inline FVector BarnPos() { return FVector(6100.f, -1750.f, 0.f); }
	/** The gap in the fence, and the path from the front door round to it. */
	inline FVector GatePos() { return FVector(4600.f, -750.f, 0.f); }
	/** Where you stand to look after each kind of animal. */
	inline FVector StationPos(const FString& Kind)
	{
		if (Kind == TEXT("hen")) return FVector(5100.f, -1400.f, 0.f);
		if (Kind == TEXT("cow")) return FVector(6100.f, -1150.f, 0.f);
		if (Kind == TEXT("pig")) return FVector(6800.f, -1300.f, 0.f);
		if (Kind == TEXT("sheep")) return FVector(5000.f, -300.f, 0.f);
		return FVector::ZeroVector;
	}
	inline const TArray<FString>& AnimalKinds()
	{
		static const TArray<FString> Kinds = {TEXT("hen"), TEXT("cow"), TEXT("pig"), TEXT("sheep")};
		return Kinds;
	}
	/** True if a point (metres) is inside the yard, with a margin. */
	inline bool InYardM(const FVector2D& P, float Margin = 0.f)
	{
		return P.X > YardMin().X / 100.f - Margin && P.X < YardMax().X / 100.f + Margin
			&& P.Y > YardMin().Y / 100.f - Margin && P.Y < YardMax().Y / 100.f + Margin;
	}

	// ---- the fishing pond (milestone 5), where it was in the Godot version
	inline FVector PondPos() { return G2U(70.f, 52.f); }
	constexpr float PondR = 1000.f;   // water radius, cm
	/** The jetty runs from the shore toward the middle, on the side facing the farm. */
	inline FVector2D DockDir() { return (FVector2D(HousePos()) - FVector2D(PondPos())).GetSafeNormal(); }
	constexpr float DockLen = 650.f;  // how far the jetty reaches over the water, cm
	constexpr float DockHalfW = 110.f;
	/** True if a point is on the jetty (or the shore end of it). */
	inline bool OnDock(const FVector& P)
	{
		const FVector2D D = DockDir();
		const FVector2D R = FVector2D(P) - FVector2D(PondPos());
		const float Along = FVector2D::DotProduct(R, D);   // distance from the middle toward the shore
		const float Side = FMath::Abs(D.X * R.Y - D.Y * R.X);
		return Side < DockHalfW && Along > PondR - DockLen - 30.f && Along < PondR + 200.f;
	}
	/** Where you can cast from: the shore, or anywhere on the jetty. */
	inline bool CanFishFrom(const FVector& P)
	{
		const float Dist = FVector::Dist2D(P, PondPos());
		return (Dist > PondR - 150.f && Dist < PondR + 260.f) || OnDock(P);
	}

	// ---- woodcutting and building (milestone 8)
	/** The woodlot north-west of the house, beside the animal yard. */
	inline FVector WoodlotPos() { return FVector(4300.f, -5200.f, 0.f); }
	constexpr int32 WoodlotTrees = 22;
	/** Where tree i of the woodlot stands, how big it is, and which way it faces (the same every game). */
	inline FTransform WoodlotTree(int32 i)
	{
		FRandomStream R(8800 + i * 31);
		// rings of trees, loosely spaced, with an open middle where you can stack logs
		const float Ang = (i * 2.399963f) + R.FRandRange(-0.2f, 0.2f);   // golden angle spiral
		const float Dist = 650.f + 1150.f * FMath::Sqrt((i + 0.5f) / WoodlotTrees) + R.FRandRange(-120.f, 120.f);
		const FVector P = WoodlotPos() + FVector(FMath::Cos(Ang) * Dist, FMath::Sin(Ang) * Dist, 0.f);
		return FTransform(FRotator(0.f, R.FRandRange(0.f, 360.f), 0.f), P, FVector(R.FRandRange(0.75f, 1.f)));
	}
	constexpr int32 StumpDays = 2;      // a stump sprouts after this many nights
	constexpr int32 RegrowDays = 9;     // and is a full tree again after this many
	constexpr int32 ChopsPerTree = 3;
	/** The workbench just west of the front door. */
	inline FVector WorkbenchPos() { return G2U(-6.f, -27.f); }

	/** Buy batch sizes in the market menu. */
	inline const TArray<int32>& BuySizes()
	{
		static const TArray<int32> Sizes = {1, 5, 10, 25};
		return Sizes;
	}

	/** "$1,234" or with decimals "$3.85". */
	inline FString MoneyText(double V, int32 Decimals = 0)
	{
		FNumberFormattingOptions O;
		O.MinimumFractionalDigits = Decimals;
		O.MaximumFractionalDigits = Decimals;
		return TEXT("$") + FText::AsNumber(V, &O).ToString();
	}

	inline FString ClockText(float Minutes)
	{
		const int32 M = FMath::FloorToInt(Minutes) % 1440;
		return FString::Printf(TEXT("%02d:%02d"), M / 60, M % 60);
	}

	inline FString ToolName(EWmTool T)
	{
		switch (T)
		{
		case EWmTool::Hoe: return TEXT("Hoe");
		case EWmTool::Seeds: return TEXT("Seeds");
		case EWmTool::Can: return TEXT("Watering can");
		case EWmTool::Hand: return TEXT("Hands");
		case EWmTool::Fert: return TEXT("Fertilizer");
		case EWmTool::Axe: return TEXT("Axe");
		default: return TEXT("");
		}
	}
}
