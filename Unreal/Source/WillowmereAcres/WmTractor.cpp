#include "WmTractor.h"

#include "Components/BoxComponent.h"
#include "Components/StaticMeshComponent.h"
#include "WmBuild.h"
#include "WmField.h"
#include "WmGameMode.h"
#include "WmLook.h"
#include "Engine/StaticMesh.h"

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
	const FLinearColor ImpRed = WmBuild::Hex(TEXT("b8402e"));
	const FLinearColor ImpYellow = WmBuild::Hex(TEXT("d9a63a"));

	// A part in plain colour, then covered with a scanned surface when one is installed:
	// painted steel for bodywork, worn rusty steel for the working metal, rubber for tyres and the seat.
	enum class ESurf : uint8 { None, Paint, Rust, Rubber };
	auto P = [this](const TCHAR* Mesh, FVector Size, FVector Pos, FLinearColor C, FRotator R = FRotator::ZeroRotator,
				 USceneComponent* Parent = nullptr, ESurf Surf = ESurf::Paint) {
		UStaticMeshComponent* M = WmBuild::Part(this, Mesh, Size, Pos, C, R, Parent, false);
		switch (Surf)
		{
		case ESurf::Paint: WmLook::Skin(M, TEXT("Scratched_Painted_Metal"), 1.2f, C * 1.25f, 0.6f, true); break;
		case ESurf::Rust: WmLook::Skin(M, TEXT("Rusty_Metal_Sheet"), 0.8f, FLinearColor(0.75f, 0.72f, 0.7f), 1.f, true); break;
		case ESurf::Rubber: WmLook::Skin(M, TEXT("Dirty_Rubber"), 0.6f, FLinearColor(0.12f, 0.12f, 0.12f), 1.f, true); break;
		default: break;
		}
		return M;
	};

	// ---- chassis and engine
	P(TEXT("Cube"), FVector(3.3f, 0.55f, 0.32f), FVector(0.3f, 0, G + 0.68f), Dark, FRotator::ZeroRotator, nullptr, ESurf::Rust);
	P(TEXT("Cube"), FVector(0.5f, 1.55f, 0.16f), FVector(1.2f, 0, G + 0.43f), Dark, FRotator::ZeroRotator, nullptr, ESurf::Rust);   // front axle
	P(TEXT("Cube"), FVector(1.75f, 0.78f, 0.6f), FVector(1.0f, 0, G + 1.12f), Body);                                             // hood sides
	P(TEXT("Cylinder"), FVector(0.78f, 0.62f, 1.75f), FVector(1.0f, 0, G + 1.42f), Body, FRotator(90.f, 0, 0));                  // rounded hood top
	P(TEXT("Cube"), FVector(0.7f, 0.9f, 0.5f), FVector(0.2f, 0, G + 1.05f), Dark, FRotator::ZeroRotator, nullptr, ESurf::Rust);    // engine block under the tank
	P(TEXT("Cylinder"), FVector(0.55f, 0.55f, 0.75f), FVector(0.05f, 0, G + 1.48f), Body * 0.85f, FRotator(90.f, 0, 0));          // fuel tank
	for (float Y : {-0.33f, 0.33f})   // louvres along the hood
	{
		for (int32 k = 0; k < 4; ++k)
		{
			P(TEXT("Cube"), FVector(0.28f, 0.03f, 0.05f), FVector(0.55f + k * 0.18f, Y * 1.2f, G + 1.2f), Dark, FRotator::ZeroRotator, nullptr, ESurf::Rust);
		}
	}
	// grille and lights
	P(TEXT("Cube"), FVector(0.08f, 0.74f, 0.82f), FVector(1.88f, 0, G + 1.22f), Dark, FRotator::ZeroRotator, nullptr, ESurf::Rust);
	for (int32 k = 0; k < 6; ++k)
	{
		P(TEXT("Cube"), FVector(0.04f, 0.68f, 0.035f), FVector(1.93f, 0, G + 0.92f + k * 0.12f), Cream * 0.8f);
	}
	for (float Y : {-0.3f, 0.3f})
	{
		P(TEXT("Cylinder"), FVector(0.2f, 0.2f, 0.1f), FVector(1.88f, Y, G + 1.72f), Cream, FRotator(90.f, 0, 0));
		P(TEXT("Sphere"), FVector(0.15f, 0.15f, 0.15f), FVector(1.94f, Y, G + 1.72f), WmBuild::Hex(TEXT("fff3c4")), FRotator::ZeroRotator, nullptr, ESurf::None);
	}
	P(TEXT("Cylinder"), FVector(0.1f, 0.1f, 1.0f), FVector(1.4f, 0.27f, G + 2.1f), Dark, FRotator::ZeroRotator, nullptr, ESurf::Rust);   // exhaust
	P(TEXT("Cylinder"), FVector(0.14f, 0.14f, 0.08f), FVector(1.4f, 0.27f, G + 2.62f), Dark, FRotator::ZeroRotator, nullptr, ESurf::Rust);
	P(TEXT("Cylinder"), FVector(0.14f, 0.14f, 0.5f), FVector(1.4f, -0.27f, G + 1.9f), Body);                                     // air intake
	P(TEXT("Sphere"), FVector(0.2f, 0.2f, 0.12f), FVector(1.4f, -0.27f, G + 2.15f), Dark, FRotator::ZeroRotator, nullptr, ESurf::Rust);

	// ---- cab: floor, rear body, fenders, posts, roof, seat and steering
	P(TEXT("Cube"), FVector(1.7f, 1.2f, 0.4f), FVector(-0.85f, 0, G + 1.0f), Body * 0.9f);
	for (float Y : {-0.95f, 0.95f})
	{
		P(TEXT("Cube"), FVector(1.4f, 0.62f, 0.07f), FVector(-0.9f, Y, G + 1.62f), Body);
		P(TEXT("Cube"), FVector(0.55f, 0.62f, 0.07f), FVector(-0.05f, Y, G + 1.43f), Body, FRotator(-38.f, 0, 0));
		P(TEXT("Cube"), FVector(0.55f, 0.62f, 0.07f), FVector(-1.75f, Y, G + 1.43f), Body, FRotator(38.f, 0, 0));
		P(TEXT("Cube"), FVector(1.7f, 0.05f, 0.45f), FVector(-0.9f, Y * 0.68f, G + 1.35f), Body * 0.9f);   // fender inner wall
	}
	for (float X : {-1.45f, -0.15f})
	{
		for (float Y : {-0.62f, 0.62f})
		{
			P(TEXT("Cylinder"), FVector(0.07f, 0.07f, 1.45f), FVector(X, Y, G + 2.0f), Dark);
		}
	}
	P(TEXT("Cube"), FVector(1.65f, 1.5f, 0.08f), FVector(-0.8f, 0, G + 2.72f), Cream);
	P(TEXT("Cube"), FVector(1.55f, 1.4f, 0.06f), FVector(-0.8f, 0, G + 2.66f), Cream * 0.7f);
	P(TEXT("Cube"), FVector(0.5f, 0.55f, 0.12f), FVector(-0.85f, 0, G + 1.27f), Dark, FRotator::ZeroRotator, nullptr, ESurf::Rubber);
	P(TEXT("Cube"), FVector(0.1f, 0.52f, 0.5f), FVector(-1.1f, 0, G + 1.55f), Dark, FRotator(-10.f, 0, 0), nullptr, ESurf::Rubber);
	P(TEXT("Cylinder"), FVector(0.06f, 0.06f, 0.55f), FVector(-0.25f, 0, G + 1.5f), Metal, FRotator(-35.f, 0, 0), nullptr, ESurf::Rust);
	P(TEXT("Cylinder"), FVector(0.42f, 0.42f, 0.04f), FVector(-0.36f, 0, G + 1.8f), Dark, FRotator(-55.f, 0, 0), nullptr, ESurf::Rubber);
	// rear three-point hitch arms
	for (float Y : {-0.35f, 0.35f})
	{
		P(TEXT("Cube"), FVector(0.7f, 0.08f, 0.1f), FVector(-1.9f, Y, G + 0.6f), Dark, FRotator(12.f, 0, 0), nullptr, ESurf::Rust);
	}

	// ---- wheels on spinning hubs: the scanned lugged tyre when installed, else shapes
	TArray<UStaticMesh*> TyreMesh = WmLook::Meshes({TEXT("/3D/"), TEXT("yc2kdcsqx_tier")});
	auto Wheel = [&](FVector Pos, float Dia, float Width, bool bRear) {
		USceneComponent* HubRoot = NewObject<USceneComponent>(this);
		HubRoot->SetupAttachment(Box);
		HubRoot->SetRelativeLocation(Pos * 100.f);
		HubRoot->RegisterComponent();
		AddInstanceComponent(HubRoot);
		bool bScanned = false;
		if (TyreMesh.Num())
		{
			// The tyre's axle is its thinnest side; turn that to point sideways (Y), then fit it to size.
			UStaticMesh* M = TyreMesh[0];
			const FBox B = M->GetBoundingBox();
			const FVector Sz = B.GetSize().ComponentMax(FVector(1.f));
			FRotator Turn = FRotator::ZeroRotator;
			FVector Scale;
			if (Sz.Z <= Sz.X && Sz.Z <= Sz.Y)
			{
				Turn = FRotator(0, 0, 90.f);
				Scale = FVector(Dia * 100.f / Sz.X, Dia * 100.f / Sz.Y, Width * 100.f / Sz.Z);
			}
			else if (Sz.X <= Sz.Y)
			{
				Turn = FRotator(0, 90.f, 0);
				Scale = FVector(Width * 100.f / Sz.X, Dia * 100.f / Sz.Y, Dia * 100.f / Sz.Z);
			}
			else
			{
				Scale = FVector(Dia * 100.f / Sz.X, Width * 100.f / Sz.Y, Dia * 100.f / Sz.Z);
			}
			UStaticMeshComponent* T = NewObject<UStaticMeshComponent>(this);
			T->SetStaticMesh(M);
			T->SetupAttachment(HubRoot);
			T->SetRelativeRotation(Turn);
			T->SetRelativeScale3D(Scale);
			T->SetRelativeLocation(-Turn.RotateVector(B.GetCenter() * Scale));
			T->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			T->RegisterComponent();
			AddInstanceComponent(T);
			bScanned = true;
		}
		else
		{
			P(TEXT("Cylinder"), FVector(Dia, Dia, Width), FVector::ZeroVector, Tyre, FRotator(0, 0, 90.f), HubRoot, ESurf::Rubber);
			P(TEXT("Cube"), FVector(Dia * 0.9f, Width + 0.04f, Dia * 0.1f), FVector::ZeroVector, Tyre, FRotator::ZeroRotator, HubRoot, ESurf::Rubber);
		}
		// painted rim and hub
		const float Rim = Dia * (bScanned ? 0.62f : 0.55f);
		P(TEXT("Cylinder"), FVector(Rim, Rim, Width * 0.8f), FVector::ZeroVector, Hub, FRotator(0, 0, 90.f), HubRoot);
		P(TEXT("Cylinder"), FVector(Rim * 0.35f, Rim * 0.35f, Width * 0.95f), FVector::ZeroVector, Hub * 0.7f, FRotator(0, 0, 90.f), HubRoot, ESurf::Rust);
		for (int32 k = 0; k < (bRear ? 6 : 5); ++k)   // wheel nuts
		{
			const float A = k * 2.f * PI / (bRear ? 6 : 5);
			const float R = Rim * 0.25f;
			P(TEXT("Cylinder"), FVector(0.05f, 0.05f, Width), FVector(FMath::Cos(A) * R, 0, FMath::Sin(A) * R), Dark, FRotator(0, 0, 90.f), HubRoot, ESurf::Rust);
		}
		Wheels.Add(HubRoot);
		WheelRadius.Add(Dia * 0.5f);
	};
	for (float Y : {-0.95f, 0.95f})
	{
		Wheel(FVector(-0.9f, Y, G + 0.75f), 1.5f, 0.5f, true);
		Wheel(FVector(1.2f, Y * 0.85f, G + 0.43f), 0.86f, 0.35f, false);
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
	P(TEXT("Cube"), FVector(0.25f, 5.8f, 0.18f), FVector(-0.6f, 0, 0.45f), ImpRed, FRotator::ZeroRotator, Plow);
	for (float Y : {-0.45f, 0.45f})
	{
		P(TEXT("Cube"), FVector(0.8f, 0.1f, 0.1f), FVector(-0.2f, Y, 0.45f), Dark, FRotator::ZeroRotator, Plow, ESurf::Rust);
	}
	for (int32 k = 0; k < 5; ++k)
	{
		P(TEXT("Cube"), FVector(0.1f, 0.1f, 0.45f), FVector(-0.6f, -2.4f + 1.2f * k, 0.25f), ImpRed, FRotator::ZeroRotator, Plow);   // shanks
		P(TEXT("Cube"), FVector(0.85f, 0.06f, 0.4f), FVector(-0.75f, -2.4f + 1.2f * k, 0.12f), Metal, FRotator(0, 25.f, 0), Plow, ESurf::Rust);   // mouldboards
	}

	USceneComponent* Seeder = Root(EWmImplement::Seeder, RearHitch);
	P(TEXT("Cube"), FVector(1.0f, 5.8f, 0.7f), FVector(-0.8f, 0, 0.75f), ImpYellow, FRotator::ZeroRotator, Seeder);
	P(TEXT("Cube"), FVector(1.05f, 5.85f, 0.08f), FVector(-0.8f, 0, 1.12f), Cream, FRotator::ZeroRotator, Seeder);
	P(TEXT("Cube"), FVector(0.15f, 5.9f, 0.15f), FVector(-0.25f, 0, 0.45f), Dark, FRotator::ZeroRotator, Seeder, ESurf::Rust);
	for (int32 k = 0; k < 8; ++k)
	{
		P(TEXT("Cylinder"), FVector(0.38f, 0.38f, 0.05f), FVector(-0.8f, -2.6f + k * 0.74f, 0.2f), Metal, FRotator(0, 0, 90.f), Seeder, ESurf::Rust);
		P(TEXT("Cylinder"), FVector(0.05f, 0.05f, 0.4f), FVector(-0.8f, -2.6f + k * 0.74f, 0.42f), Dark, FRotator::ZeroRotator, Seeder, ESurf::Rubber);   // seed tubes
	}

	USceneComponent* Header = Root(EWmImplement::Harvester, FrontHitch);
	P(TEXT("Cube"), FVector(1.1f, 6.2f, 0.3f), FVector(0.6f, 0, 0.2f), Metal, FRotator::ZeroRotator, Header, ESurf::Rust);
	P(TEXT("Cylinder"), FVector(0.55f, 0.55f, 6.0f), FVector(0.85f, 0, 0.7f), WmBuild::Hex(TEXT("d0542f")), FRotator(0, 0, 90.f), Header);
	for (int32 k = 0; k < 10; ++k)   // reel bats
	{
		P(TEXT("Cube"), FVector(0.05f, 6.0f, 0.05f), FVector(0.85f + FMath::Cos(k * 0.63f) * 0.32f, 0, 0.7f + FMath::Sin(k * 0.63f) * 0.32f), Dark, FRotator::ZeroRotator, Header, ESurf::Rust);
	}
	for (float Y : {-3.1f, 3.1f})
	{
		P(TEXT("Cube"), FVector(1.2f, 0.06f, 0.8f), FVector(0.6f, Y, 0.5f), WmBuild::Hex(TEXT("d0542f")), FRotator::ZeroRotator, Header);
	}
	P(TEXT("Cube"), FVector(0.4f, 0.6f, 0.5f), FVector(0.05f, 0, 0.5f), Metal, FRotator::ZeroRotator, Header, ESurf::Rust);

	USceneComponent* Sprayer = Root(EWmImplement::Sprayer, RearHitch);
	P(TEXT("Cylinder"), FVector(0.95f, 0.95f, 1.0f), FVector(-0.3f, 0, 0.95f), Cream, FRotator(0, 0, 0), Sprayer);
	P(TEXT("Cylinder"), FVector(0.3f, 0.3f, 0.1f), FVector(-0.3f, 0, 1.48f), Dark, FRotator::ZeroRotator, Sprayer, ESurf::Rubber);   // filler cap
	P(TEXT("Cube"), FVector(0.12f, 6.2f, 0.12f), FVector(-0.9f, 0, 0.6f), Hub, FRotator::ZeroRotator, Sprayer);
	for (int32 k = 0; k < 9; ++k)
	{
		P(TEXT("Cube"), FVector(0.05f, 0.05f, 0.18f), FVector(-0.9f, -2.9f + k * 0.725f, 0.48f), Dark, FRotator::ZeroRotator, Sprayer, ESurf::Rubber);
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
		G->Fuel = FMath::Max(0.f, G->Fuel - Moved * (bLowered ? FuelPerMetreWorking : FuelPerMetre) * G->FuelMult());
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
