#pragma once

#include "CoreMinimal.h"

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

/** One 3x3 m field cell. Mirrors the Godot save format: s, c, g, w, d. */
struct FWmCell
{
	int32 S = 0;     // 0 meadow, 1 hoed, 2 planted, 3 stubble
	FString C;       // crop key
	float G = 0.f;   // growth (nights)
	bool W = false;  // watered today
	bool D = false;  // dead (frost)
};

/** One line of a menu, such as the market stand's. */
struct FWmMenuRow
{
	enum EKind : uint8 { SellAll, Sell, Buy, Upgrade, Close };
	EKind Kind = Close;
	FString Key;       // item or crop key
	FString Label;     // left text
	FString Right;     // right-aligned text (price, count)
	bool bEnabled = true;
	bool bHeading = false;   // a section title, not selectable
};

enum class EWmTool : uint8
{
	Hoe,
	Seeds,
	Can,
	Hand,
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
		default: return TEXT("");
		}
	}
}
