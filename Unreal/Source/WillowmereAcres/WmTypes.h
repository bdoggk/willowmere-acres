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

enum class EWmTool : uint8
{
	Hoe,
	Seeds,
	Can,
	Hand,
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
