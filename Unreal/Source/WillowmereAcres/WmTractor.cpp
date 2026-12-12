#include "WmTractor.h"

#include "Components/BoxComponent.h"
#include "Components/StaticMeshComponent.h"
#include "WmBuild.h"
#include "WmField.h"
#include "WmGameMode.h"

namespace
{
	constexpr float MaxForward = 7.f;      // m/s, implement raised
	constexpr float MaxWorking = 4.f;      // m/s, implement lowered
	constexpr float MaxReverse = 2.5f;
	constexpr float FuelPerMetre = 0.04f;  // percent of the tank
	constexpr float FuelPerMetreWorking = 0.08f;
	constexpr float RefuelPerSecond = 30.f;
	constexpr float Ground = -(AWmTractor::BoxHalfHeight + AWmTractor::BoxLift) / 100.f;   // ground, relative to the root, in metres
	constexpr float RearProbe = -2.6f;     // where the rear implements touch the soil, metres
	constexpr float FrontProbe = 2.9f;     // the harvester header
}

AWmTractor::AWmTractor()
{
	PrimaryActorTick.bCanEverTick = false;
	Box = CreateDefaultSubobject<UBoxComponent>(TEXT("Box"));
	Box->SetBoxExtent(FVector(170.f, 110.f, BoxHalfHeight));
	Box->SetCollisionProfileName(TEXT("BlockAll"));
	RootComponent = Box;

	SeatPoint = CreateDefaultSubobject<USceneComponent>(TEXT("Seat"));
	SeatPoint->SetupAttachment(Box);
	// the farmer's capsule centre; eyes end up about 2.3 m above the ground
	SeatPoint->SetRelativeLocation(FVector(-75.f, 0.f, (Ground + 1.6f) * 100.f));

	RearHitch = CreateDefaultSubobject<USceneComponent>(TEXT("RearHitch"));
	RearHitch->SetupAttachment(Box);
	RearHitch->SetRelativeLocation(FVector(-190.f, 0.f, (Ground + 0.1f) * 100.f));
	FrontHitch = CreateDefaultSubobject<USceneComponent>(TEXT("FrontHitch"));
	FrontHitch->SetupAttachment(Box);
	FrontHitch->SetRelativeLocation(FVector(210.f, 0.f, (Ground + 0.1f) * 100.f));
}

AWmGameMode* AWmTractor::Game() const
{
	return GetWorld() ? GetWorld()->GetAuthGameMode<AWmGameMode>() : nullptr;
}

void AWmTractor::Place(const FVector& GroundPos, float Yaw)
{
	if (Wheels.IsEmpty())
	{
		BuildBody();
	}
	SetActorLocationAndRotation(GroundPos + FVector(0, 0, BoxHalfHeight + BoxLift), FRotator(0.f, Yaw, 0.f), false, nullptr, ETeleportType::TeleportPhysics);
	Speed = 0.f;
}

void AWmTractor::BuildBody()
{
	const float G = Ground;
	const FLinearColor Body = WmBuild::Hex(TEXT("2f6f8f"));     // teal blue
	const FLinearColor Cream = WmBuild::Hex(TEXT("f1ead6"));
	const FLinearColor Dark = WmBuild::Hex(TEXT("2a2a2a"));
	const FLinearColor Tyre = WmBuild::Hex(TEXT("1e1e1e"));
	const FLinearColor Hub = WmBuild::Hex(TEXT("e0b84a"));
	const FLinearColor Metal = WmBuild::Hex(TEXT("8a9096"));
	auto P = [this](const TCHAR* Mesh, FVector Size, FVector Pos, FLinearColor C, FRotator R = FRotator::ZeroRotator, USceneComponent* Parent = nullptr) {
		UStaticMeshComponent* M = WmBuild::Part(this, Mesh, Size, Pos, C, R, Parent, false);
		return M;
	};

	// body
	P(TEXT("Cube"), FVector(3.0f, 1.1f, 0.5f), FVector(0.2f, 0, G + 0.9f), Body);
	P(TEXT("Cube"), FVector(1.7f, 0.9f, 0.75f), FVector(1.0f, 0, G + 1.3f), Body);
	P(TEXT("Cube"), FVector(0.05f, 0.75f, 0.55f), FVector(1.86f, 0, G + 1.3f), Dark);
	for (float Y : {-0.3f, 0.3f})
	{
		P(TEXT("Sphere"), FVector(0.16f, 0.16f, 0.16f), FVector(1.88f, Y, G + 1.52f), WmBuild::Hex(TEXT("fff3c4")));
	}
	P(TEXT("Cylinder"), FVector(0.1f, 0.1f, 0.9f), FVector(1.35f, 0.3f, G + 2.05f), Dark);
	// cab: four posts, a roof, a seat and a steering wheel
	for (float X : {-1.45f, -0.15f})
	{
		for (float Y : {-0.62f, 0.62f})
		{
			P(TEXT("Cylinder"), FVector(0.08f, 0.08f, 1.45f), FVector(X, Y, G + 1.95f), Dark);
		}
	}
	P(TEXT("Cube"), FVector(1.6f, 1.45f, 0.1f), FVector(-0.8f, 0, G + 2.7f), Cream);
	P(TEXT("Cube"), FVector(0.5f, 0.55f, 0.15f), FVector(-0.85f, 0, G + 1.25f), Dark);
	P(TEXT("Cube"), FVector(0.12f, 0.55f, 0.5f), FVector(-1.1f, 0, G + 1.5f), Dark);
	P(TEXT("Cylinder"), FVector(0.06f, 0.06f, 0.5f), FVector(-0.25f, 0, G + 1.5f), Dark, FRotator(-35.f, 0, 0));
	P(TEXT("Cylinder"), FVector(0.42f, 0.42f, 0.04f), FVector(-0.35f, 0, G + 1.78f), Dark, FRotator(-55.f, 0, 0));
	// fenders over the big wheels
	for (float Y : {-0.95f, 0.95f})
	{
		P(TEXT("Cube"), FVector(1.7f, 0.6f, 0.08f), FVector(-0.9f, Y, G + 1.6f), Body);
	}
	// wheels on spinning hubs
	auto Wheel = [&](FVector Pos, float Dia, float Width) {
		USceneComponent* HubRoot = NewObject<USceneComponent>(this);
		HubRoot->SetupAttachment(Box);
		HubRoot->SetRelativeLocation(Pos * 100.f);
		HubRoot->RegisterComponent();
		AddInstanceComponent(HubRoot);
		P(TEXT("Cylinder"), FVector(Dia, Dia, Width), FVector::ZeroVector, Tyre, FRotator(0, 0, 90.f), HubRoot);
		P(TEXT("Cylinder"), FVector(Dia * 0.55f, Dia * 0.55f, Width + 0.02f), FVector::ZeroVector, Hub, FRotator(0, 0, 90.f), HubRoot);
		P(TEXT("Cube"), FVector(Dia * 0.9f, Width + 0.04f, Dia * 0.1f), FVector::ZeroVector, Tyre, FRotator::ZeroRotator, HubRoot);
		Wheels.Add(HubRoot);
		WheelRadius.Add(Dia * 0.5f);
	};
	for (float Y : {-0.95f, 0.95f})
	{
		Wheel(FVector(-0.9f, Y, G + 0.75f), 1.5f, 0.5f);
		Wheel(FVector(1.2f, Y * 0.85f, G + 0.43f), 0.86f, 0.35f);
	}

	// ---- implements (each built once, shown when chosen)
	ImplementRoots.SetNum(int32(EWmImplement::Count));
	auto Root = [&](EWmImplement I, USceneComponent* Hitch) {
		USceneComponent* R = NewObject<USceneComponent>(this);
		R->SetupAttachment(Hitch);
		R->RegisterComponent();
		AddInstanceComponent(R);
		ImplementRoots[int32(I)] = R;
		return R;
	};

	USceneComponent* Plow = Root(EWmImplement::Plow, RearHitch);
	P(TEXT("Cube"), FVector(0.25f, 5.8f, 0.18f), FVector(-0.6f, 0, 0.45f), WmBuild::Hex(TEXT("b8402e")), FRotator::ZeroRotator, Plow);
	for (float Y : {-0.45f, 0.45f})
	{
		P(TEXT("Cube"), FVector(0.8f, 0.1f, 0.1f), FVector(-0.2f, Y, 0.45f), Dark, FRotator::ZeroRotator, Plow);
	}
	for (int32 k = 0; k < 5; ++k)
	{
		P(TEXT("Cube"), FVector(0.85f, 0.08f, 0.45f), FVector(-0.75f, -2.4f + 1.2f * k, 0.15f), Metal, FRotator(0, 25.f, 0), Plow);
	}

	USceneComponent* Seeder = Root(EWmImplement::Seeder, RearHitch);
	P(TEXT("Cube"), FVector(1.0f, 5.8f, 0.7f), FVector(-0.8f, 0, 0.75f), WmBuild::Hex(TEXT("d9a63a")), FRotator::ZeroRotator, Seeder);
	P(TEXT("Cube"), FVector(1.05f, 5.85f, 0.08f), FVector(-0.8f, 0, 1.12f), Cream, FRotator::ZeroRotator, Seeder);
	for (int32 k = 0; k < 8; ++k)
	{
		P(TEXT("Cylinder"), FVector(0.38f, 0.38f, 0.05f), FVector(-0.8f, -2.6f + k * 0.74f, 0.2f), Metal, FRotator(0, 0, 90.f), Seeder);
	}

	USceneComponent* Header = Root(EWmImplement::Harvester, FrontHitch);
	P(TEXT("Cube"), FVector(1.1f, 6.2f, 0.3f), FVector(0.6f, 0, 0.2f), Metal, FRotator::ZeroRotator, Header);
	P(TEXT("Cylinder"), FVector(0.55f, 0.55f, 6.0f), FVector(0.85f, 0, 0.7f), WmBuild::Hex(TEXT("d0542f")), FRotator(0, 0, 90.f), Header);
	for (float Y : {-3.1f, 3.1f})
	{
		P(TEXT("Cube"), FVector(1.2f, 0.06f, 0.8f), FVector(0.6f, Y, 0.5f), WmBuild::Hex(TEXT("d0542f")), FRotator::ZeroRotator, Header);
	}
	P(TEXT("Cube"), FVector(0.4f, 0.6f, 0.5f), FVector(0.05f, 0, 0.5f), Metal, FRotator::ZeroRotator, Header);

	USceneComponent* Sprayer = Root(EWmImplement::Sprayer, RearHitch);
	P(TEXT("Cylinder"), FVector(0.95f, 0.95f, 1.0f), FVector(-0.3f, 0, 0.95f), Cream, FRotator(0, 0, 0), Sprayer);
	P(TEXT("Cube"), FVector(0.12f, 6.2f, 0.12f), FVector(-0.9f, 0, 0.6f), WmBuild::Hex(TEXT("e0b84a")), FRotator::ZeroRotator, Sprayer);
	for (int32 k = 0; k < 9; ++k)
	{
		P(TEXT("Cube"), FVector(0.05f, 0.05f, 0.18f), FVector(-0.9f, -2.9f + k * 0.725f, 0.48f), Dark, FRotator::ZeroRotator, Sprayer);
	}

	UpdateImplementLook();
}

void AWmTractor::SetImplement(EWmImplement NewImplement)
{
	Implement = NewImplement;
	bLowered = false;
	UpdateImplementLook();
}

void AWmTractor::ToggleLowered()
{
	bLowered = !bLowered;
}

void AWmTractor::UpdateImplementLook()
{
	for (int32 i = 0; i < ImplementRoots.Num(); ++i)
	{
		if (ImplementRoots[i])
		{
			ImplementRoots[i]->SetVisibility(i == int32(Implement), true);
			ImplementRoots[i]->SetRelativeLocation(FVector(0, 0, (1.f - LowerAmount) * 40.f));
		}
	}
}

void AWmTractor::Drive(const FVector2D& Input, float Dt)
{
	AWmGameMode* G = Game();
	const bool bFuel = G && G->Fuel > 0.f;

	float Target = Input.Y >= 0.f ? Input.Y * (bLowered ? MaxWorking : MaxForward) : Input.Y * MaxReverse;
	if (!bFuel)
	{
		Target = 0.f;
	}
	const bool bBraking = FMath::Abs(Target) < FMath::Abs(Speed) || Target * Speed < 0.f;
	Speed = FMath::FInterpConstantTo(Speed, Target, Dt, bBraking ? 6.f : 2.5f);

	// steering bites more as the tractor gets moving, and flips when reversing
	const float Steer = Input.X * 45.f * FMath::Clamp(FMath::Abs(Speed) / 2.f, 0.f, 1.f) * FMath::Sign(Speed);
	AddActorWorldRotation(FRotator(0.f, Steer * Dt, 0.f));

	const FVector Before = GetActorLocation();
	FHitResult Hit;
	AddActorWorldOffset(GetActorForwardVector() * Speed * Dt * 100.f, true, &Hit);
	if (Hit.bBlockingHit)
	{
		Speed = 0.f;
	}
	const float Moved = FVector::Dist2D(Before, GetActorLocation()) / 100.f;
	if (G && Moved > 0.f)
	{
		G->Fuel = FMath::Max(0.f, G->Fuel - Moved * (bLowered ? FuelPerMetreWorking : FuelPerMetre));
		if (G->Fuel <= 0.f)
		{
			G->SayOnce(TEXT("nofuel"), TEXT("Out of fuel! The red pump is by the silo, east of Rosa's stand."), 20.f);
		}
	}

	// wheels roll with the ground
	WheelSpin += Moved * FMath::Sign(Speed);
	for (int32 i = 0; i < Wheels.Num(); ++i)
	{
		const float Deg = FMath::RadiansToDegrees(WheelSpin / WheelRadius[i]);
		Wheels[i]->SetRelativeRotation(FRotator(-Deg, 0.f, 0.f));
	}
	LowerAmount = FMath::FInterpConstantTo(LowerAmount, bLowered ? 1.f : 0.f, Dt, 3.f);
	UpdateImplementLook();

	Work();
	Stations(Dt);
}

void AWmTractor::Work()
{
	AWmGameMode* G = Game();
	if (!G || !G->Field || !bLowered || LowerAmount < 0.95f || FMath::Abs(Speed) < 0.2f)
	{
		return;
	}
	const float ProbeX = Implement == EWmImplement::Harvester ? FrontProbe : RearProbe;
	TArray<int32, TInlineAllocator<4>> Hit;
	for (float Y : {-2.25f, -0.75f, 0.75f, 2.25f})
	{
		FVector P = GetActorTransform().TransformPosition(FVector(ProbeX * 100.f, Y * 100.f, 0.f));
		const int32 I = G->Field->IndexAt(P);
		if (I >= 0)
		{
			Hit.AddUnique(I);
		}
	}
	for (int32 I : Hit)
	{
		G->MachineAct(I, Implement);
	}
}

void AWmTractor::Stations(float Dt)
{
	AWmGameMode* G = Game();
	bNearSilo = FVector::Dist2D(GetActorLocation(), Wm::SiloPos()) < 950.f;
	bNearPump = FVector::Dist2D(GetActorLocation(), Wm::PumpPos()) < 500.f;
	if (!G || FMath::Abs(Speed) > 0.5f)
	{
		return;
	}
	if (bNearSilo && G->HopperTotal() > 0)
	{
		G->Say(G->UnloadHopper(), 4.f);
	}
	if (bNearPump && G->Fuel < 99.5f)
	{
		G->SayOnce(TEXT("refuel"), TEXT("Refuelling at $1.50 per percent..."), 30.f);
		if (!G->Refuel(RefuelPerSecond * Dt))
		{
			G->SayOnce(TEXT("refuel_money"), TEXT("Not enough money for fuel."), 20.f);
		}
	}
}
