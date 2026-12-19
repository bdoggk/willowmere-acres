// Fishing at the pond: cast, wait for a bite, reel in quickly. Rules from the Godot version
// (main.gd _start_fishing / _reel): a bite comes after 2.5-7 s and lasts 1.2 s; catfish are
// rarer, but more common at dusk and at night.

#include "WmGameMode.h"

#include "WmPond.h"
#include "WmTypes.h"

FString AWmGameMode::FishFor(float Roll, bool bDusk, bool bAngler)
{
	const float Catfish = (bDusk ? 0.2f : 0.08f) * (bAngler ? 1.6f : 1.f);
	if (Roll < Catfish)
	{
		return TEXT("catfish");
	}
	return Roll < Catfish + 0.32f ? TEXT("trout") : TEXT("perch");
}

FString AWmGameMode::StartFishing(const FVector& From, float FacingYaw)
{
	if (FishState != EFish::None || !Wm::CanFishFrom(From))
	{
		return TEXT("");
	}
	FishState = EFish::Wait;
	FishT = FMath::FRandRange(2.5f, 7.f) * (HasSkill(TEXT("angler")) ? 0.5f : 1.f);
	FishFrom = From;
	if (Pond)
	{
		// cast about 4.5 m out the way you're facing, but always onto the water
		const FVector Ahead = From + FRotator(0.f, FacingYaw, 0.f).Vector() * 450.f;
		FVector2D Off = FVector2D(Ahead) - FVector2D(Wm::PondPos());
		if (Off.Size() > Wm::PondR - 120.f)
		{
			Off = Off.GetSafeNormal() * (Wm::PondR - 120.f);
		}
		Pond->ShowBobber(Wm::PondPos() + FVector(Off.X, Off.Y, 0.f));
	}
	return TEXT("You cast your line. Wait for a bite...");
}

void AWmGameMode::StopFishing()
{
	FishState = EFish::None;
	FishT = 0.f;
	if (Pond)
	{
		Pond->HideBobber();
	}
}

void AWmGameMode::TickFishing(float Dt)
{
	if (FishState == EFish::None)
	{
		return;
	}
	FishT -= Dt;
	if (FishT > 0.f)
	{
		return;
	}
	if (FishState == EFish::Wait)
	{
		FishState = EFish::Bite;
		FishT = 1.2f;
		if (Pond)
		{
			Pond->SetBite(true);
		}
		Say(TEXT("Something's biting! Reel in now!"), 1.5f);
	}
	else
	{
		StopFishing();
		Say(TEXT("It got away..."), 2.5f);
	}
}

FString AWmGameMode::Reel()
{
	if (FishState == EFish::None)
	{
		return TEXT("");
	}
	const bool bBite = FishState == EFish::Bite;
	StopFishing();
	Time += 10.f;
	if (!bBite)
	{
		return TEXT("You reeled in too early.");
	}
	const FString K = FishFor(FMath::FRand(), IsDusk(), HasSkill(TEXT("angler")));
	Inv.FindOrAdd(K) += 1;
	++FishCaught;
	GainXp(8.0);
	return FString::Printf(TEXT("You caught a %s!"), *ItemNames.FindRef(K).ToLower());
}
