#include "WmPond.h"

#include "Components/HierarchicalInstancedStaticMeshComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Materials/MaterialInterface.h"
#include "WmBuild.h"
#include "WmLook.h"
#include "WmTypes.h"

AWmPond::AWmPond()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
}

void AWmPond::Build()
{
	const FVector C = Wm::PondPos() / 100.f;
	const float R = Wm::PondR / 100.f;
	FRandomStream Rand(52);

	// Water: the game's own water material when it has been built, plain dark water otherwise.
	UStaticMeshComponent* Water = WmBuild::Part(this, TEXT("Cylinder"), FVector(R * 2.f, R * 2.f, 0.02f), C + FVector(0, 0, 0.05f), WmBuild::Hex(TEXT("1d3a40")), FRotator::ZeroRotator, nullptr, false);
	if (UMaterialInterface* M = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Wm/M_WmWater.M_WmWater")))
	{
		Water->SetMaterial(0, M);
	}
	// a muddy bed seen through the edge, and a sandy, stony shore
	WmLook::Skin(WmBuild::Part(this, TEXT("Cylinder"), FVector(R * 2.f + 1.6f, R * 2.f + 1.6f, 0.02f), C + FVector(0, 0, 0.02f), WmBuild::Hex(TEXT("a89a7a")), FRotator::ZeroRotator, nullptr, false),
		TEXT("Stony_Soil"), 1.2f, FLinearColor(0.95f, 0.88f, 0.75f));

	// reeds in clumps round the edge, leaving the jetty side open
	UHierarchicalInstancedStaticMeshComponent* Reeds = WmBuild::Instanced(this, TEXT("Cylinder"), WmBuild::Hex(TEXT("6f8a3a")), false, true);
	UHierarchicalInstancedStaticMeshComponent* ReedTops = WmBuild::Instanced(this, TEXT("Cylinder"), WmBuild::Hex(TEXT("5a3d22")), false, true);
	const FVector2D Dock = Wm::DockDir();
	for (int32 Clump = 0; Clump < 16; ++Clump)
	{
		const float A = Rand.FRandRange(0.f, 2.f * PI);
		const FVector2D Dir(FMath::Cos(A), FMath::Sin(A));
		if (FVector2D::DotProduct(Dir, Dock) > 0.85f)
		{
			continue;
		}
		for (int32 k = 0; k < 14; ++k)
		{
			const float Rr = R + Rand.FRandRange(-0.9f, 0.6f);
			const float Aa = A + Rand.FRandRange(-0.08f, 0.08f);
			const float H = Rand.FRandRange(0.9f, 1.8f);
			const FVector P = (C + FVector(FMath::Cos(Aa) * Rr, FMath::Sin(Aa) * Rr, 0.f)) * 100.f;
			const FRotator Lean(Rand.FRandRange(-9.f, 9.f), 0.f, Rand.FRandRange(-9.f, 9.f));
			Reeds->AddInstance(FTransform(Lean, P + FVector(0, 0, H * 50.f), FVector(0.025f, 0.025f, H)), true);
			if (k % 3 == 0)   // bulrush heads
			{
				ReedTops->AddInstance(FTransform(Lean, P + Lean.RotateVector(FVector(0, 0, H * 100.f - 12.f)), FVector(0.06f, 0.06f, 0.22f)), true);
			}
		}
	}

	// lily pads, some with a white flower
	UHierarchicalInstancedStaticMeshComponent* Pads = WmBuild::Instanced(this, TEXT("Cylinder"), WmBuild::Hex(TEXT("2c4a22")), false, false);
	UHierarchicalInstancedStaticMeshComponent* Flowers = WmBuild::Instanced(this, TEXT("Sphere"), WmBuild::Hex(TEXT("f3efe6")), false, false);
	for (int32 i = 0; i < 22; ++i)
	{
		const float A = Rand.FRandRange(0.f, 2.f * PI);
		const float Rr = Rand.FRandRange(R * 0.35f, R * 0.85f);
		const FVector2D Dir(FMath::Cos(A), FMath::Sin(A));
		if (FVector2D::DotProduct(Dir, Dock) > 0.9f)
		{
			continue;
		}
		const float S = Rand.FRandRange(0.35f, 0.6f);
		const FVector P = (C + FVector(Dir.X * Rr, Dir.Y * Rr, 0.f)) * 100.f + FVector(0, 0, 7.f);
		Pads->AddInstance(FTransform(FRotator(0, Rand.FRandRange(0.f, 360.f), 0), P, FVector(S, S, 0.006f)), true);
		if (i % 4 == 0)
		{
			Flowers->AddInstance(FTransform(FRotator::ZeroRotator, P + FVector(6.f, 4.f, 5.f), FVector(0.09f, 0.09f, 0.06f)), true);
		}
	}

	// a few scanned boulders on the bank
	TArray<UStaticMesh*> Rocks = WmLook::Meshes({TEXT("/3D/"), TEXT("tbiv1_tier")});
	for (int32 i = 0; i < 7 && Rocks.Num(); ++i)
	{
		const float A = Rand.FRandRange(0.f, 2.f * PI);
		const FVector2D Dir(FMath::Cos(A), FMath::Sin(A));
		if (FVector2D::DotProduct(Dir, Dock) > 0.8f)
		{
			continue;
		}
		const float Rr = R + Rand.FRandRange(0.6f, 2.2f);
		WmLook::Prop(this, Rocks[Rand.RandHelper(Rocks.Num())], FVector(Rand.FRandRange(0.5f, 1.4f), 0, 0), C + FVector(Dir.X * Rr, Dir.Y * Rr, -0.1f), FRotator(0, Rand.FRandRange(0.f, 360.f), 0));
	}

	// the jetty: a plank deck on posts, from the shore out over the water
	const FLinearColor Wood = WmBuild::Hex(TEXT("7a5a3a"));
	const FLinearColor Tint(0.55f, 0.42f, 0.3f);
	const float Yaw = FMath::RadiansToDegrees(FMath::Atan2(Dock.Y, Dock.X));
	const float Start = R + 1.6f;                        // on the shore
	const float End = R - Wm::DockLen / 100.f;          // over the water
	const float Len = Start - End;
	const float Mid = (Start + End) * 0.5f;
	const float W = Wm::DockHalfW * 2.f / 100.f;
	const int32 Boards = FMath::RoundToInt(Len / 0.32f);
	for (int32 b = 0; b < Boards; ++b)
	{
		const float Along = End + (b + 0.5f) * Len / Boards;
		const FVector P = C + FVector(Dock.X * Along, Dock.Y * Along, 0.3f);
		WmLook::Skin(WmBuild::Part(this, TEXT("Cube"), FVector(0.29f, W, 0.07f), P, Wood * (0.9f + 0.1f * (b % 3)), FRotator(0, Yaw, 0), nullptr, true),
			TEXT("Painted_Planks"), 1.f, Tint * (0.9f + 0.08f * (b % 3)));
	}
	// two runners under the boards and posts into the water
	for (float Side : {-1.f, 1.f})
	{
		const FVector2D Off = FVector2D(-Dock.Y, Dock.X) * (W * 0.5f - 0.12f) * Side;
		WmLook::Skin(WmBuild::Part(this, TEXT("Cube"), FVector(Len, 0.12f, 0.14f), C + FVector(Dock.X * Mid + Off.X, Dock.Y * Mid + Off.Y, 0.2f), Wood, FRotator(0, Yaw, 0), nullptr, false),
			TEXT("Painted_Planks"), 1.f, Tint * 0.8f);
		for (float Along = End + 0.2f; Along < Start; Along += 1.6f)
		{
			WmLook::Skin(WmBuild::Part(this, TEXT("Cylinder"), FVector(0.16f, 0.16f, 0.6f), C + FVector(Dock.X * Along + Off.X, Dock.Y * Along + Off.Y, -0.05f), Wood, FRotator::ZeroRotator, nullptr, false),
				TEXT("Painted_Planks"), 0.8f, Tint * 0.7f);
		}
	}
	// a little ramp at the shore end so you can walk up onto it
	WmLook::Skin(WmBuild::Part(this, TEXT("Cube"), FVector(0.9f, W, 0.07f), C + FVector(Dock.X * (Start + 0.4f), Dock.Y * (Start + 0.4f), 0.15f), Wood, FRotator(-14.f, Yaw, 0) , nullptr, true),
		TEXT("Painted_Planks"), 1.f, Tint);

	// the bobber (red and white) and the fishing line, hidden until you cast
	Bobber = NewObject<USceneComponent>(this);
	Bobber->SetupAttachment(RootComponent);
	Bobber->RegisterComponent();
	AddInstanceComponent(Bobber);
	WmBuild::Part(this, TEXT("Sphere"), FVector(0.1f, 0.1f, 0.1f), FVector::ZeroVector, WmBuild::Hex(TEXT("d23a2a")), FRotator::ZeroRotator, Bobber, false);
	WmBuild::Part(this, TEXT("Sphere"), FVector(0.085f, 0.085f, 0.06f), FVector(0, 0, 0.04f), WmBuild::Hex(TEXT("f2efe8")), FRotator::ZeroRotator, Bobber, false);
	WmBuild::Part(this, TEXT("Cylinder"), FVector(0.012f, 0.012f, 0.12f), FVector(0, 0, 0.1f), WmBuild::Hex(TEXT("222222")), FRotator::ZeroRotator, Bobber, false);
	Line = WmBuild::Part(this, TEXT("Cylinder"), FVector(0.004f, 0.004f, 1.f), FVector::ZeroVector, WmBuild::Hex(TEXT("dcdcd0")), FRotator::ZeroRotator, nullptr, false);
	Line->SetCastShadow(false);
	HideBobber();
}

void AWmPond::ShowBobber(const FVector& At)
{
	BobberBase = FVector(At.X, At.Y, 8.f);
	bBite = false;
	if (Bobber)
	{
		Bobber->SetWorldLocation(BobberBase);
		Bobber->SetVisibility(true, true);
	}
}

void AWmPond::HideBobber()
{
	bBite = false;
	if (Bobber)
	{
		Bobber->SetVisibility(false, true);
	}
	if (Line)
	{
		Line->SetVisibility(false);
	}
}

void AWmPond::SetLine(const FVector& RodTip)
{
	if (!Line || !Bobber || !Bobber->IsVisible())
	{
		return;
	}
	const FVector To = Bobber->GetComponentLocation() + FVector(0, 0, 6.f);
	const FVector D = To - RodTip;
	const float Len = D.Size();
	if (Len < 1.f)
	{
		return;
	}
	// the engine cylinder is 100 cm tall along Z: point Z down the line and stretch it
	Line->SetWorldLocationAndRotation((RodTip + To) * 0.5f, FRotationMatrix::MakeFromZ(D / Len).Rotator());
	Line->SetWorldScale3D(FVector(0.004f, 0.004f, Len / 100.f));
	Line->SetVisibility(true);
}

void AWmPond::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	T += DeltaSeconds;
	if (Bobber && Bobber->IsVisible())
	{
		const FVector Off = bBite
			? FVector(FMath::Sin(T * 31.f) * 2.f, FMath::Cos(T * 27.f) * 2.f, -9.f + FMath::Sin(T * 25.f) * 5.f)
			: FVector(0, 0, FMath::Sin(T * 2.f) * 2.f);
		Bobber->SetWorldLocation(BobberBase + Off);
	}
}
