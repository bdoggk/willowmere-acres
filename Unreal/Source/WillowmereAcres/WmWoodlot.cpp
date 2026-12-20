#include "WmWoodlot.h"

#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "WmBuild.h"
#include "WmGameMode.h"
#include "WmLook.h"
#include "WmTypes.h"

AWmWoodlot::AWmWoodlot()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
}

void AWmWoodlot::Build()
{
	// The same scanned trees as the rest of the farm when installed, else trunks and leafy balls.
	TArray<UStaticMesh*> Meshes = WmLook::Meshes({TEXT("/Geometry/SimpleWind/SM_"), TEXT("_Field_")});
	const FLinearColor Bark = WmBuild::Hex(TEXT("5e4632"));
	const FLinearColor Cut = WmBuild::Hex(TEXT("c9a77a"));
	Trees.SetNum(Wm::WoodlotTrees);
	for (int32 i = 0; i < Wm::WoodlotTrees; ++i)
	{
		const FTransform X = Wm::WoodlotTree(i);
		FTree& T = Trees[i];
		T.Base = X.GetLocation();
		T.Scale = X.GetScale3D().X;
		T.Yaw = X.Rotator().Yaw;
		T.FallDir = FMath::Fmod(T.Yaw * 7.f, 360.f);

		T.Root = NewObject<USceneComponent>(this);
		T.Root->SetupAttachment(RootComponent);
		T.Root->SetRelativeLocation(T.Base);
		T.Root->RegisterComponent();
		AddInstanceComponent(T.Root);
		if (Meshes.Num())
		{
			UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(this);
			C->SetStaticMesh(Meshes[i % Meshes.Num()]);
			C->SetupAttachment(T.Root);
			C->SetRelativeRotation(FRotator(0.f, T.Yaw, 0.f));
			C->SetCollisionProfileName(TEXT("BlockAll"));
			WmLook::Lighter(C);
			C->RegisterComponent();
			AddInstanceComponent(C);
		}
		else
		{
			const float H = 5.5f;
			WmBuild::Part(this, TEXT("Cylinder"), FVector(0.45f, 0.45f, H), FVector(0, 0, H * 0.5f), Bark, FRotator::ZeroRotator, T.Root);
			for (int32 k = 0; k < 3; ++k)
			{
				WmBuild::Part(this, TEXT("Sphere"), FVector(3.5f, 3.5f, 3.f), FVector((k - 1) * 0.8f, (k % 2) * 0.7f, H + k * 0.4f), WmBuild::Hex(TEXT("4d7d2f")), FRotator::ZeroRotator, T.Root, false);
			}
		}
		// the stump, hidden until the tree comes down: bark round the side, pale wood on top
		T.Stump = WmBuild::Part(this, TEXT("Cylinder"), FVector(0.5f, 0.5f, 0.45f) * T.Scale, T.Base / 100.f + FVector(0, 0, 0.22f * T.Scale), Bark);
		WmBuild::Part(this, TEXT("Cylinder"), FVector(0.92f, 0.92f, 0.04f), FVector(0, 0, 0.5f), Cut, FRotator::ZeroRotator, T.Stump, false);
		T.Stump->SetVisibility(false, true);
		T.Stump->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	}
	Sync();
}

void AWmWoodlot::Sync()
{
	const AWmGameMode* G = GetWorld() ? GetWorld()->GetAuthGameMode<AWmGameMode>() : nullptr;
	for (int32 i = 0; i < Trees.Num(); ++i)
	{
		FTree& T = Trees[i];
		if (T.FallT >= 0.f)
		{
			continue;   // still falling; Tick finishes it
		}
		const float Grow = G ? G->TreeGrowth(i) : 1.f;
		const bool bStanding = G ? G->TreeStanding(i) : true;
		// a felled tree shows its stump until a sapling sprouts beside it
		T.Stump->SetVisibility(Grow <= 0.f || !bStanding, true);
		T.Stump->SetCollisionEnabled(Grow <= 0.f ? ECollisionEnabled::QueryAndPhysics : ECollisionEnabled::NoCollision);
		T.Root->SetVisibility(Grow > 0.f, true);
		T.Root->SetRelativeRotation(FRotator::ZeroRotator);
		T.Root->SetRelativeLocation(T.Base + (bStanding ? FVector::ZeroVector : FVector(90.f, 60.f, 0.f)));   // saplings come up next to the stump
		T.Root->SetRelativeScale3D(FVector(T.Scale * FMath::Max(Grow, 0.01f)));
		for (USceneComponent* C : T.Root->GetAttachChildren())
		{
			if (UPrimitiveComponent* P = Cast<UPrimitiveComponent>(C))
			{
				P->SetCollisionEnabled(Grow >= 1.f ? ECollisionEnabled::QueryAndPhysics : ECollisionEnabled::NoCollision);
			}
		}
	}
}

void AWmWoodlot::Shake(int32 i)
{
	if (Trees.IsValidIndex(i))
	{
		Trees[i].ShakeT = 0.6f;
	}
}

void AWmWoodlot::Fell(int32 i)
{
	if (Trees.IsValidIndex(i))
	{
		Trees[i].FallT = 0.f;
		Trees[i].ShakeT = 0.f;
		Trees[i].Stump->SetVisibility(true, true);
		Trees[i].Stump->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
		for (USceneComponent* C : Trees[i].Root->GetAttachChildren())
		{
			if (UPrimitiveComponent* P = Cast<UPrimitiveComponent>(C))
			{
				P->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			}
		}
	}
}

void AWmWoodlot::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	for (FTree& T : Trees)
	{
		if (T.ShakeT > 0.f)
		{
			T.ShakeT = FMath::Max(0.f, T.ShakeT - DeltaSeconds);
			const float A = FMath::Sin(T.ShakeT * 40.f) * 2.5f * T.ShakeT;
			T.Root->SetRelativeRotation(FRotator(A, 0.f, A * 0.6f));
		}
		if (T.FallT >= 0.f)
		{
			// tips over slowly, then faster, like a real tree; lies a moment, then it's gone
			T.FallT += DeltaSeconds;
			const float K = FMath::Clamp(T.FallT / 2.2f, 0.f, 1.f);
			const float Tip = 88.f * K * K;
			T.Root->SetRelativeRotation(FRotator(0.f, T.FallDir, 0.f).Quaternion() * FRotator(-Tip, 0.f, 0.f).Quaternion() * FRotator(0.f, -T.FallDir, 0.f).Quaternion());
			if (T.FallT > 4.f)
			{
				T.FallT = -1.f;
				Sync();
			}
		}
	}
}
