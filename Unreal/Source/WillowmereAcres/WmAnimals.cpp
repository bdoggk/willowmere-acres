#include "WmAnimals.h"
#include "WmArch.h"

#include "Components/HierarchicalInstancedStaticMeshComponent.h"
#include "Animation/AnimSequence.h"
#include "Components/SkeletalMeshComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/SkeletalMesh.h"
#include "Engine/World.h"
#include "WmBuild.h"
#include "WmGameMode.h"
#include "WmLook.h"

namespace
{
	/** A shape for an animal: no collision, and covered in a scanned surface when one is installed. */
	UStaticMeshComponent* Bit(AActor* Owner, const TCHAR* Shape, const FVector& SizeM, const FVector& PosM, const FLinearColor& Color,
		USceneComponent* Parent, const TCHAR* Surface = nullptr, float TileM = 0.4f, const FRotator& Rot = FRotator::ZeroRotator)
	{
		UStaticMeshComponent* C = WmBuild::Part(Owner, Shape, SizeM, PosM, Color, Rot, Parent, false);
		if (Surface)
		{
			WmLook::Skin(C, Surface, TileM, Color, 1.f, true);
		}
		return C;
	}

	/** A yard part with collision, skinned with a scanned surface when installed. */
	UStaticMeshComponent* Wall(AActor* Owner, const FVector& SizeM, const FVector& PosM, const FLinearColor& Color, const TCHAR* Surface,
		float TileM, const FLinearColor& Tint, const FRotator& Rot = FRotator::ZeroRotator, bool bCollide = true, const TCHAR* Shape = TEXT("Cube"))
	{
		UStaticMeshComponent* C = WmBuild::Part(Owner, Shape, SizeM, PosM, Color, Rot, nullptr, bCollide);
		WmLook::Skin(C, Surface, TileM, Tint);
		return C;
	}
}

// ================================================================ one animal

AWmAnimal::AWmAnimal()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
}

USceneComponent* AWmAnimal::Pivot(const FVector& PosM, USceneComponent* Parent)
{
	USceneComponent* S = NewObject<USceneComponent>(this);
	S->SetupAttachment(Parent ? Parent : RootComponent.Get());
	S->SetRelativeLocation(PosM * 100.f);
	S->RegisterComponent();
	AddInstanceComponent(S);
	return S;
}

bool AWmAnimal::BuildSkeletal(const TCHAR* Folder, const TCHAR* Name, float LengthM)
{
	const FString Base = FString::Printf(TEXT("/Game/AnimalVarietyPack/%s"), Folder);
	USkeletalMesh* Mesh = LoadObject<USkeletalMesh>(nullptr, *FString::Printf(TEXT("%s/Meshes/SK_%s.SK_%s"), *Base, Name, Name));
	if (!Mesh)
	{
		return false;
	}
	auto Anim = [&](const TCHAR* A) {
		return LoadObject<UAnimSequence>(nullptr, *FString::Printf(TEXT("%s/Animations/ANIM_%s_%s.ANIM_%s_%s"), *Base, Name, A, Name, A));
	};
	WalkAnim = Anim(TEXT("Walk"));
	for (const TCHAR* A : {TEXT("IdleBreathe"), TEXT("SniffleforFood"), TEXT("IdleLookAround"), TEXT("Chew")})
	{
		if (UAnimSequence* S = Anim(A))
		{
			IdleAnims.Add(S);
		}
	}
	Skel = NewObject<USkeletalMeshComponent>(this);
	Skel->SetSkeletalMesh(Mesh);
	Skel->SetupAttachment(Body);
	Skel->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Skel->SetAnimationMode(EAnimationMode::AnimationSingleNode);
	// Fit it to size and stand it on the ground. The model's long side is its nose-to-tail;
	// the pack faces its animals along +Y, so turn that to the game's forward (+X).
	const FBox B = Mesh->GetBounds().GetBox();
	const FVector Sz = B.GetSize();
	const bool bAlongY = Sz.Y >= Sz.X;
	const float S = LengthM * 100.f / FMath::Max(1.f, FMath::Max(Sz.X, Sz.Y));
	Skel->SetRelativeScale3D(FVector(S));
	Skel->SetRelativeRotation(FRotator(0.f, bAlongY ? -90.f : 0.f, 0.f));
	Skel->SetRelativeLocation(FVector(0.f, 0.f, -B.Min.Z * S));
	Skel->RegisterComponent();
	AddInstanceComponent(Skel);
	PlayAnim(IdleAnims.Num() ? IdleAnims[0].Get() : WalkAnim.Get());
	return true;
}

void AWmAnimal::PlayAnim(UAnimSequence* Anim)
{
	if (Skel && Anim && Anim != Playing)
	{
		Playing = Anim;
		Skel->PlayAnimation(Anim, true);
		Skel->SetPosition(R.FRandRange(0.f, Anim->GetPlayLength()), false);   // out of step with the others
	}
}

void AWmAnimal::Setup(const FString& InKind, const FBox2D& InArea, int32 Seed)
{
	Kind = InKind;
	Area = InArea;
	R.Initialize(Seed);
	Body = Pivot(FVector::ZeroVector);

	// Shapes face +X. Each kind gets a few colour variations so a flock doesn't look cloned.
	auto Leg = [this](const FVector& Hip, float Len, float Thick, const FLinearColor& Col, const TCHAR* Surf) {
		USceneComponent* H = Pivot(Hip, Body);
		Bit(this, TEXT("Cylinder"), FVector(Thick, Thick, Len), FVector(0, 0, -Len * 0.5f), Col, H, Surf, 0.3f);
		Legs.Add(H);
	};

	if (Kind == TEXT("hen"))
	{
		static const TCHAR* Feathers[] = {TEXT("b5652f"), TEXT("f2ede2"), TEXT("6b3d22"), TEXT("d9a25a")};
		const FLinearColor F = WmBuild::Hex(Feathers[R.RandHelper(4)]);
		const FLinearColor Beak = WmBuild::Hex(TEXT("e0a030"));
		Speed = 110.f;
		Bit(this, TEXT("Sphere"), FVector(0.36f, 0.27f, 0.3f), FVector(0, 0, 0.3f), F, Body);
		Bit(this, TEXT("Sphere"), FVector(0.22f, 0.24f, 0.2f), FVector(-0.05f, 0, 0.22f), F * 0.9f, Body);        // belly
		Bit(this, TEXT("Cube"), FVector(0.16f, 0.06f, 0.18f), FVector(-0.19f, 0, 0.42f), F * 0.75f, Body, nullptr, 0.4f, FRotator(-30.f, 0, 0));   // tail
		for (float Y : {-0.13f, 0.13f})
		{
			Bit(this, TEXT("Sphere"), FVector(0.22f, 0.05f, 0.14f), FVector(-0.02f, Y, 0.32f), F * 0.85f, Body);   // wings
		}
		Head = Pivot(FVector(0.15f, 0, 0.42f), Body);
		Bit(this, TEXT("Sphere"), FVector(0.14f, 0.12f, 0.15f), FVector(0.02f, 0, 0.05f), F, Head);
		Bit(this, TEXT("Cone"), FVector(0.05f, 0.05f, 0.07f), FVector(0.11f, 0, 0.04f), Beak, Head, nullptr, 0.4f, FRotator(-90.f, 0, 0));
		Bit(this, TEXT("Cube"), FVector(0.08f, 0.02f, 0.06f), FVector(0.03f, 0, 0.13f), WmBuild::Hex(TEXT("c8231f")), Head);   // comb
		Bit(this, TEXT("Sphere"), FVector(0.03f, 0.02f, 0.05f), FVector(0.09f, 0, -0.01f), WmBuild::Hex(TEXT("c8231f")), Head);  // wattle
		for (float Y : {-0.055f, 0.055f})
		{
			Bit(this, TEXT("Sphere"), FVector(0.02f, 0.02f, 0.02f), FVector(0.07f, Y, 0.07f), FLinearColor::Black, Head);   // eyes
		}
		Leg(FVector(0.0f, -0.06f, 0.17f), 0.17f, 0.025f, Beak, nullptr);
		Leg(FVector(0.0f, 0.06f, 0.17f), 0.17f, 0.025f, Beak, nullptr);
	}
	else if (Kind == TEXT("cow"))
	{
		const FLinearColor White = WmBuild::Hex(TEXT("eeeae2"));
		const FLinearColor Patch = R.FRand() < 0.5f ? WmBuild::Hex(TEXT("1c1a18")) : WmBuild::Hex(TEXT("6b3a1e"));
		const FLinearColor Pink = WmBuild::Hex(TEXT("d99a8c"));
		Speed = 70.f;
		Bit(this, TEXT("Sphere"), FVector(1.9f, 0.85f, 0.9f), FVector(0, 0, 1.12f), White, Body);
		Bit(this, TEXT("Sphere"), FVector(1.5f, 0.8f, 0.75f), FVector(0.1f, 0, 1.25f), White, Body);
		for (int32 k = 0; k < 6; ++k)   // patches on the sides and back
		{
			const float X = R.FRandRange(-0.7f, 0.6f);
			const float Side = R.FRand() < 0.5f ? -1.f : 1.f;
			const float S = R.FRandRange(0.35f, 0.6f);
			Bit(this, TEXT("Sphere"), FVector(S, 0.08f, S * 0.8f), FVector(X, Side * 0.4f, R.FRandRange(1.0f, 1.35f)), Patch, Body);
		}
		Bit(this, TEXT("Sphere"), FVector(0.35f, 0.3f, 0.22f), FVector(-0.35f, 0, 0.66f), Pink, Body);   // udder
		Head = Pivot(FVector(0.95f, 0, 1.35f), Body);
		Bit(this, TEXT("Cube"), FVector(0.55f, 0.4f, 0.42f), FVector(0.22f, 0, 0.0f), White, Head, nullptr, 0.4f, FRotator(-25.f, 0, 0));
		Bit(this, TEXT("Cube"), FVector(0.25f, 0.42f, 0.3f), FVector(0.48f, 0, -0.14f), Pink, Head, nullptr, 0.4f, FRotator(-25.f, 0, 0));   // muzzle
		Bit(this, TEXT("Sphere"), FVector(0.3f, 0.3f, 0.12f), FVector(0.12f, 0, 0.2f), Patch, Head);
		for (float Y : {-1.f, 1.f})
		{
			Bit(this, TEXT("Cone"), FVector(0.07f, 0.07f, 0.2f), FVector(0.08f, Y * 0.2f, 0.27f), WmBuild::Hex(TEXT("e8dcc0")), Head, nullptr, 0.4f, FRotator(0, 0, Y * 40.f));   // horns
			Bit(this, TEXT("Sphere"), FVector(0.1f, 0.2f, 0.08f), FVector(0.02f, Y * 0.28f, 0.12f), White, Head);   // ears
			Bit(this, TEXT("Sphere"), FVector(0.05f, 0.03f, 0.05f), FVector(0.32f, Y * 0.2f, 0.07f), FLinearColor::Black, Head);   // eyes
		}
		Tail = Pivot(FVector(-0.93f, 0, 1.4f), Body);
		Bit(this, TEXT("Cylinder"), FVector(0.05f, 0.05f, 0.7f), FVector(0, 0, -0.35f), White, Tail);
		Bit(this, TEXT("Sphere"), FVector(0.1f, 0.1f, 0.16f), FVector(0, 0, -0.72f), Patch, Tail);
		for (const FVector& Hip : {FVector(0.6f, -0.28f, 0.8f), FVector(0.6f, 0.28f, 0.8f), FVector(-0.6f, -0.28f, 0.8f), FVector(-0.6f, 0.28f, 0.8f)})
		{
			Leg(Hip, 0.8f, 0.2f, White, nullptr);
			Bit(this, TEXT("Cylinder"), FVector(0.22f, 0.22f, 0.1f), FVector(0, 0, -0.76f), FLinearColor(0.08f, 0.07f, 0.06f), Legs.Last());   // hooves
		}
	}
	else if (Kind == TEXT("pig") && BuildSkeletal(TEXT("Pig"), TEXT("Pig"), 1.35f))
	{
		Speed = 70.f;   // the real pig ambles
	}
	else if (Kind == TEXT("pig"))
	{
		const FLinearColor Skin = R.FRand() < 0.7f ? WmBuild::Hex(TEXT("eaa99a")) : WmBuild::Hex(TEXT("c98a7a"));
		const FLinearColor Snout = WmBuild::Hex(TEXT("d98777"));
		Speed = 90.f;
		Bit(this, TEXT("Sphere"), FVector(1.15f, 0.7f, 0.62f), FVector(0, 0, 0.52f), Skin, Body);
		Head = Pivot(FVector(0.55f, 0, 0.58f), Body);
		Bit(this, TEXT("Sphere"), FVector(0.45f, 0.45f, 0.42f), FVector(0.05f, 0, 0), Skin, Head);
		Bit(this, TEXT("Cylinder"), FVector(0.2f, 0.2f, 0.12f), FVector(0.28f, 0, -0.04f), Snout, Head, nullptr, 0.4f, FRotator(-90.f, 0, 0));
		for (float Y : {-1.f, 1.f})
		{
			Bit(this, TEXT("Cube"), FVector(0.12f, 0.12f, 0.03f), FVector(0.02f, Y * 0.15f, 0.2f), Skin * 0.95f, Head, nullptr, 0.4f, FRotator(35.f, 0, Y * 30.f));   // ears
			Bit(this, TEXT("Sphere"), FVector(0.04f, 0.03f, 0.04f), FVector(0.2f, Y * 0.11f, 0.07f), FLinearColor::Black, Head);
			Bit(this, TEXT("Sphere"), FVector(0.03f, 0.03f, 0.03f), FVector(0.35f, Y * 0.04f, -0.04f), Snout * 0.5f, Head);   // nostrils
		}
		Tail = Pivot(FVector(-0.57f, 0, 0.62f), Body);
		Bit(this, TEXT("Cylinder"), FVector(0.03f, 0.03f, 0.16f), FVector(-0.04f, 0, 0.06f), Skin, Tail, nullptr, 0.4f, FRotator(40.f, 0, 0));
		for (const FVector& Hip : {FVector(0.32f, -0.2f, 0.3f), FVector(0.32f, 0.2f, 0.3f), FVector(-0.32f, -0.2f, 0.3f), FVector(-0.32f, 0.2f, 0.3f)})
		{
			Leg(Hip, 0.3f, 0.13f, Skin, nullptr);
		}
	}
	else   // sheep
	{
		static const TCHAR* Wools[] = {TEXT("efe9da"), TEXT("e6ddc8"), TEXT("f4f0e6")};
		const FLinearColor Wool = WmBuild::Hex(Wools[R.RandHelper(3)]);
		const FLinearColor Face = R.FRand() < 0.6f ? WmBuild::Hex(TEXT("2a2420")) : WmBuild::Hex(TEXT("e9dfcf"));
		Speed = 75.f;
		Fleece = Pivot(FVector(0, 0, 0.78f), Body);
		Bit(this, TEXT("Sphere"), FVector(1.1f, 0.78f, 0.72f), FVector::ZeroVector, Wool * 1.6f, Fleece, TEXT("Tileable_Sheep_Fur"), 0.3f);
		for (int32 k = 0; k < 7; ++k)   // lumpy wool
		{
			Bit(this, TEXT("Sphere"), FVector(0.42f), FVector(R.FRandRange(-0.4f, 0.4f), R.FRandRange(-0.25f, 0.25f), R.FRandRange(0.05f, 0.28f)), Wool * 1.6f, Fleece, TEXT("Tileable_Sheep_Fur"), 0.3f);
		}
		Head = Pivot(FVector(0.55f, 0, 0.95f), Body);
		Bit(this, TEXT("Cube"), FVector(0.34f, 0.24f, 0.26f), FVector(0.12f, 0, -0.04f), Face, Head, nullptr, 0.4f, FRotator(-30.f, 0, 0));
		Bit(this, TEXT("Sphere"), FVector(0.28f, 0.3f, 0.18f), FVector(0.0f, 0, 0.1f), Wool * 1.6f, Head, TEXT("Tileable_Sheep_Fur"), 0.3f);   // wool cap
		for (float Y : {-1.f, 1.f})
		{
			Bit(this, TEXT("Cube"), FVector(0.06f, 0.16f, 0.05f), FVector(0.04f, Y * 0.17f, 0.04f), Face, Head, nullptr, 0.4f, FRotator(0, 0, Y * -20.f));   // ears
			Bit(this, TEXT("Sphere"), FVector(0.04f, 0.03f, 0.04f), FVector(0.22f, Y * 0.09f, 0.04f), FLinearColor::Black, Head);
		}
		for (const FVector& Hip : {FVector(0.32f, -0.22f, 0.5f), FVector(0.32f, 0.22f, 0.5f), FVector(-0.32f, -0.22f, 0.5f), FVector(-0.32f, 0.22f, 0.5f)})
		{
			Leg(Hip, 0.5f, 0.09f, Face, nullptr);
		}
	}

	SetActorLocation(RandPoint());
	SetActorRotation(FRotator(0, R.FRandRange(0.f, 360.f), 0));
	Target = RandPoint();
	Wait = R.FRandRange(0.f, 3.f);
}

FVector AWmAnimal::RandPoint()
{
	return FVector(R.FRandRange(Area.Min.X, Area.Max.X), R.FRandRange(Area.Min.Y, Area.Max.Y), 0.f);
}

void AWmAnimal::SetFleece(float Amount)
{
	FleeceGoal = FMath::Clamp(Amount, 0.f, 1.f);
}

void AWmAnimal::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	const float T = GetWorld() ? GetWorld()->GetTimeSeconds() : 0.f;
	const float Phase = float(GetUniqueID() % 97);

	FVector To = Target - GetActorLocation();
	To.Z = 0.f;
	bool bMoving = false;
	if (Wait > 0.f)
	{
		Wait -= DeltaSeconds;
	}
	else if (To.Size() > 30.f)
	{
		const FVector Step = To.GetSafeNormal() * Speed * DeltaSeconds;
		SetActorLocation(GetActorLocation() + Step);
		const float Want = To.Rotation().Yaw;
		SetActorRotation(FRotator(0, FMath::FixedTurn(GetActorRotation().Yaw, Want, 180.f * DeltaSeconds), 0));
		bMoving = true;
	}
	else
	{
		Wait = R.FRandRange(1.5f, 6.f);
		Target = RandPoint();
	}
	WalkT += bMoving ? DeltaSeconds * Speed * 0.06f : 0.f;

	// Legs swing in diagonal pairs; a hen bobs instead.
	const float A = bMoving ? FMath::Sin(WalkT) * 30.f : 0.f;
	for (int32 i = 0; i < Legs.Num(); ++i)
	{
		const bool bPair = Legs.Num() == 2 ? i == 0 : (i == 0 || i == 3);
		Legs[i]->SetRelativeRotation(FRotator(bPair ? A : -A, 0, 0));
	}
	if (Kind == TEXT("hen"))
	{
		Body->SetRelativeLocation(FVector(0, 0, bMoving ? FMath::Abs(FMath::Sin(WalkT * 2.f)) * 4.f : 0.f));
		const bool bPeck = !bMoving && FMath::Fmod(T + Phase, 5.f) < 0.7f;
		Head->SetRelativeRotation(FRotator(bPeck ? -70.f : FMath::Sin(T * 7.f + Phase) * 6.f, 0, 0));
	}
	else if (Kind == TEXT("cow") || Kind == TEXT("sheep"))
	{
		const bool bGraze = !bMoving && FMath::Fmod(T * 0.3f + Phase, 3.f) < 1.6f;
		const FRotator Now = Head->GetRelativeRotation();
		Head->SetRelativeRotation(FMath::RInterpTo(Now, FRotator(bGraze ? -45.f : 0.f, 0, 0), DeltaSeconds, 2.f));
		if (Tail)
		{
			Tail->SetRelativeRotation(FRotator(0, 0, FMath::Sin(T * 2.3f + Phase) * 18.f));
		}
	}
	if (Skel)
	{
		if (bMoving)
		{
			PlayAnim(WalkAnim);
		}
		else if (IdleAnims.Num() && (!Playing || Playing == WalkAnim))
		{
			PlayAnim(IdleAnims[R.RandHelper(IdleAnims.Num())]);
		}
	}
	else if (Kind == TEXT("pig"))
	{
		const bool bSniff = !bMoving && FMath::Fmod(T * 0.4f + Phase, 4.f) < 2.f;
		Head->SetRelativeRotation(FRotator(bSniff ? -20.f + FMath::Sin(T * 9.f) * 5.f : 0.f, 0, 0));
		Tail->SetRelativeRotation(FRotator(0, FMath::Sin(T * 9.f + Phase) * 30.f, 0));
	}
	if (Fleece)
	{
		const float S = FMath::Lerp(0.82f, 1.05f, FleeceGoal);
		const FVector Now = Fleece->GetRelativeScale3D();
		Fleece->SetRelativeScale3D(FMath::VInterpTo(Now, FVector(1.f, S, S), DeltaSeconds, 1.f));
	}
}

// ================================================================ the yard

AWmYard::AWmYard()
{
	PrimaryActorTick.bCanEverTick = false;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
}

void AWmYard::Setup(AWmGameMode* InGame)
{
	Game = InGame;
	BuildFence();
	BuildCoop();
	BuildBarn();
	BuildSty();
	BuildShearing();

	Eggs = WmBuild::Instanced(this, TEXT("Sphere"), WmBuild::Hex(TEXT("efe2c8")), false, true);
	Cans = WmBuild::Instanced(this, TEXT("Cylinder"), WmBuild::Hex(TEXT("c9ccce")), false, true);
	CanLids = WmBuild::Instanced(this, TEXT("Cylinder"), WmBuild::Hex(TEXT("8d9194")), false, true);
	Truffles = WmBuild::Instanced(this, TEXT("Sphere"), WmBuild::Hex(TEXT("3a2a20")), false, true);
	Sacks = WmBuild::Instanced(this, TEXT("Cylinder"), WmBuild::Hex(TEXT("b59a6a")), false, true);   // burlap wool sacks
	WmLook::Skin(Sacks, TEXT("Plain_Wool_Fabric"), 0.2f, FLinearColor(1.3f, 1.05f, 0.7f));
	Sync();
}

void AWmYard::BuildFence()
{
	const FLinearColor Wood = WmBuild::Hex(TEXT("8a6a45"));
	const FLinearColor Tint(0.65f, 0.55f, 0.45f);
	const FVector Lo = Wm::YardMin() / 100.f;
	const FVector Hi = Wm::YardMax() / 100.f;
	const float GateLo = (Wm::GatePos().Y - 150.f) / 100.f;
	const float GateHi = (Wm::GatePos().Y + 150.f) / 100.f;

	// One straight run of fence from A to B (metres), posts every 2.5 m with two rails.
	auto Run = [&](const FVector2D& A, const FVector2D& B) {
		const FVector2D D = B - A;
		const float Len = D.Size();
		if (Len < 0.1f)
		{
			return;
		}
		const float Yaw = FMath::RadiansToDegrees(FMath::Atan2(D.Y, D.X));
		const FVector2D Mid = (A + B) * 0.5f;
		for (float Z : {0.45f, 0.95f})
		{
			Wall(this, FVector(Len, 0.06f, 0.12f), FVector(Mid.X, Mid.Y, Z), Wood, TEXT("Painted_Planks"), 1.2f, Tint, FRotator(0, Yaw, 0));
		}
		const int32 N = FMath::Max(1, FMath::RoundToInt(Len / 2.5f));
		for (int32 i = 0; i <= N; ++i)
		{
			const FVector2D P = A + D * (float(i) / N);
			Wall(this, FVector(0.14f, 0.14f, 1.2f), FVector(P.X, P.Y, 0.6f), Wood, TEXT("Painted_Planks"), 1.f, Tint * 0.85f);
		}
	};
	Run(FVector2D(Lo.X, Lo.Y), FVector2D(Hi.X, Lo.Y));
	Run(FVector2D(Hi.X, Lo.Y), FVector2D(Hi.X, Hi.Y));
	Run(FVector2D(Hi.X, Hi.Y), FVector2D(Lo.X, Hi.Y));
	Run(FVector2D(Lo.X, Hi.Y), FVector2D(Lo.X, GateHi));   // the house-side fence, with the gate gap
	Run(FVector2D(Lo.X, GateLo), FVector2D(Lo.X, Lo.Y));
	Run(FVector2D(Wm::StyFenceX() / 100.f, Lo.Y), FVector2D(Wm::StyFenceX() / 100.f, Hi.Y));   // pigs live behind this one

	// Gate: an open board gate swung back against the fence
	// rails and a diagonal brace, not a solid board, so you can see through it
	for (float Z : {0.35f, 0.7f, 1.05f})
	{
		Wall(this, FVector(2.6f, 0.06f, 0.1f), FVector(Lo.X - 1.3f, GateHi + 0.1f, Z), Wood, TEXT("Painted_Planks"), 1.f, Tint, FRotator::ZeroRotator, false);
	}
	for (float X : {0.05f, 2.55f})
	{
		Wall(this, FVector(0.1f, 0.07f, 0.95f), FVector(Lo.X - X, GateHi + 0.1f, 0.7f), Wood, TEXT("Painted_Planks"), 1.f, Tint * 0.9f, FRotator::ZeroRotator, false);
	}
	Wall(this, FVector(2.75f, 0.05f, 0.1f), FVector(Lo.X - 1.3f, GateHi + 0.1f, 0.7f), Wood, TEXT("Painted_Planks"), 1.f, Tint, FRotator(15.f, 0, 0), false);

	// Water trough and a hay rack in the paddock
	const FLinearColor Metal = WmBuild::Hex(TEXT("8d9194"));
	Wall(this, FVector(2.2f, 0.7f, 0.5f), FVector(57.f, -1.f, 0.25f), Metal, TEXT("Painted_Planks"), 1.f, FLinearColor(0.55f, 0.5f, 0.45f));
	WmBuild::Part(this, TEXT("Cube"), FVector(2.0f, 0.5f, 0.05f), FVector(57.f, -1.f, 0.46f), WmBuild::Hex(TEXT("4a6a78")), FRotator::ZeroRotator, nullptr, false);   // water
}

void AWmYard::BuildCoop()
{
	const FVector C = Wm::CoopPos() / 100.f;
	const FLinearColor Red = WmBuild::Hex(TEXT("a8402c"));
	const FLinearColor RedTint(0.72f, 0.17f, 0.12f);
	const FLinearColor White = WmBuild::Hex(TEXT("eeeae2"));
	// raised on legs, door facing the paddock (+Y)
	for (const FVector2D& L : {FVector2D(-1.3f, -1.0f), FVector2D(1.3f, -1.0f), FVector2D(-1.3f, 1.0f), FVector2D(1.3f, 1.0f)})
	{
		Wall(this, FVector(0.15f, 0.15f, 0.6f), C + FVector(L.X, L.Y, 0.3f), White, TEXT("Painted_Planks"), 1.f, FLinearColor(0.6f, 0.5f, 0.4f));
	}
	Wall(this, FVector(3.f, 2.4f, 1.6f), C + FVector(0, 0, 1.4f), Red, TEXT("Painted_Wooden_Planks"), 1.5f, RedTint);
	Wall(this, FVector(3.3f, 1.6f, 0.12f), C + FVector(0, -0.62f, 2.55f), Red, TEXT("Wood_Roof_Shingles"), 1.5f, FLinearColor(0.55f, 0.45f, 0.4f), FRotator(0, 0, -28.f));
	Wall(this, FVector(3.3f, 1.6f, 0.12f), C + FVector(0, 0.62f, 2.55f), Red, TEXT("Wood_Roof_Shingles"), 1.5f, FLinearColor(0.55f, 0.45f, 0.4f), FRotator(0, 0, 28.f));
	WmBuild::Part(this, TEXT("Cube"), FVector(0.5f, 0.06f, 0.6f), C + FVector(0.6f, 1.22f, 1.1f), WmBuild::Hex(TEXT("2a1f18")), FRotator::ZeroRotator, nullptr, false);   // hen door
	Wall(this, FVector(0.5f, 1.4f, 0.05f), C + FVector(0.6f, 1.85f, 0.42f), White, TEXT("Painted_Planks"), 0.8f, FLinearColor(0.7f, 0.6f, 0.5f), FRotator(0, 0, -25.f), false);   // ramp
	Wall(this, FVector(0.8f, 0.5f, 0.35f), C + FVector(-0.7f, 1.45f, 1.0f), White, TEXT("Painted_Planks"), 0.8f, FLinearColor(0.75f, 0.65f, 0.5f));   // nest box
	WmArch::Window(this, WmArch::Pivot(this, C + FVector(-0.7f, 1.2f, 1.78f), 90.f), 0.5f, 0.4f, White, FLinearColor(0, 0, 0, 0), 2, 2);
	// white corner boards and fascia, a ridge cap, and a little gable vent
	for (float X : {-1.52f, 1.52f})
	{
		for (float Y : {-1.22f, 1.22f})
		{
			WmArch::Board(this, nullptr, FVector(0.1f, 0.1f, 1.6f), C + FVector(X, Y, 1.4f), White);
		}
		WmArch::Board(this, nullptr, FVector(0.06f, 0.5f, 0.3f), C + FVector(X * 1.01f, 0, 2.5f), White);
	}
	WmBuild::Part(this, TEXT("Cube"), FVector(3.4f, 0.16f, 0.08f), C + FVector(0, 0, 2.93f), WmBuild::Hex(TEXT("3a3330")));
	for (float Y : {-1.33f, 1.33f})
	{
		WmArch::Board(this, nullptr, FVector(3.3f, 0.04f, 0.12f), C + FVector(0, Y, 2.17f), White);
	}
}

void AWmYard::BuildBarn()
{
	const FVector B = Wm::BarnPos() / 100.f;
	const FLinearColor Red = WmBuild::Hex(TEXT("9c3a28"));
	const FLinearColor RedTint(0.7f, 0.16f, 0.11f);
	const FLinearColor White = WmBuild::Hex(TEXT("eeeae2"));
	const FLinearColor RoofTint(0.5f, 0.45f, 0.42f);
	// 9 m long (X), 6 m deep (Y), doors facing the paddock (+Y)
	Wall(this, FVector(9.f, 6.f, 4.f), B + FVector(0, 0, 2.f), Red, TEXT("Painted_Wooden_Planks"), 2.f, RedTint);
	Wall(this, FVector(9.4f, 3.6f, 0.15f), B + FVector(0, -1.55f, 5.0f), Red, TEXT("Wood_Roof_Shingles"), 2.f, RoofTint, FRotator(0, 0, -35.f));
	Wall(this, FVector(9.4f, 3.6f, 0.15f), B + FVector(0, 1.55f, 5.0f), Red, TEXT("Wood_Roof_Shingles"), 2.f, RoofTint, FRotator(0, 0, 35.f));
	for (float X : {-4.45f, 4.45f})   // gable ends: narrow boards tucked under the roof
	{
		for (int32 i = 0; i < 12; ++i)
		{
			const float Zt = 4.f + (i + 1) * 0.18f;
			const float HalfW = 3.02f - (Zt - 3.92f) / 0.7f;
			if (HalfW <= 0.05f)
			{
				break;
			}
			Wall(this, FVector(0.1f, HalfW * 2.f, 0.18f), B + FVector(X, 0, Zt - 0.09f), Red, TEXT("Painted_Wooden_Planks"), 2.f, RedTint);
		}
	}
	// white trim: corner boards, rake boards up the gables, fascia along the eaves
	for (float X : {-4.52f, 4.52f})
	{
		for (float Y : {-3.02f, 3.02f})
		{
			WmArch::Board(this, nullptr, FVector(0.18f, 0.18f, 4.f), B + FVector(X, Y, 2.f), White);
		}
		for (float S : {-1.f, 1.f})
		{
			WmArch::Board(this, nullptr, FVector(0.06f, 3.75f, 0.2f), B + FVector(X + FMath::Sign(X) * 0.03f, S * 1.5f, 4.93f), White, FRotator(0, 0, S * 35.f));
		}
	}
	for (float Y : {-3.05f, 3.05f})
	{
		WmArch::Board(this, nullptr, FVector(9.4f, 0.05f, 0.18f), B + FVector(0, Y + FMath::Sign(Y) * 0.0f, 3.93f), White);
	}
	WmBuild::Part(this, TEXT("Cube"), FVector(9.5f, 0.3f, 0.12f), B + FVector(0, 0, 6.08f), WmBuild::Hex(TEXT("3a3330")));   // ridge cap
	WmLook::Skin(WmBuild::Part(this, TEXT("Cube"), FVector(9.2f, 6.2f, 0.3f), B + FVector(0, 0, 0.15f), WmBuild::Hex(TEXT("9a958c"))),
		TEXT("Stony_Soil"), 0.9f, FLinearColor(0.75f, 0.74f, 0.7f));   // stone footing
	// a louvred cupola on the ridge with a weather vane
	{
		const FVector Cu = B + FVector(0, 0, 6.0f);
		Wall(this, FVector(1.1f, 1.1f, 0.9f), Cu + FVector(0, 0, 0.45f), Red, TEXT("Painted_Wooden_Planks"), 1.f, RedTint);
		for (float S : {-1.f, 1.f})
		{
			for (int32 k = 0; k < 5; ++k)
			{
				const float Z = Cu.Z + 0.22f + k * 0.11f;
				WmArch::Board(this, nullptr, FVector(0.7f, 0.04f, 0.015f), FVector(Cu.X, Cu.Y + S * 0.56f, Z), White, FRotator(0, 0, S * 35.f));
				WmArch::Board(this, nullptr, FVector(0.04f, 0.7f, 0.015f), FVector(Cu.X + S * 0.56f, Cu.Y, Z), White, FRotator(-S * 35.f, 0, 0));
			}
		}
		WmBuild::Part(this, TEXT("Cone"), FVector(1.5f, 1.5f, 0.6f), Cu + FVector(0, 0, 1.2f), WmBuild::Hex(TEXT("3e4246")), FRotator(0, 45.f, 0));
		const FLinearColor Iron = WmBuild::Hex(TEXT("1f1f1f"));
		WmBuild::Part(this, TEXT("Cylinder"), FVector(0.03f, 0.03f, 1.0f), Cu + FVector(0, 0, 1.9f), Iron, FRotator::ZeroRotator, nullptr, false);
		WmBuild::Part(this, TEXT("Cube"), FVector(0.7f, 0.02f, 0.03f), Cu + FVector(0, 0, 2.15f), Iron, FRotator::ZeroRotator, nullptr, false);
		WmBuild::Part(this, TEXT("Cone"), FVector(0.1f, 0.02f, 0.14f), Cu + FVector(0.38f, 0, 2.15f), Iron, FRotator(-90.f, 0, 0), nullptr, false);
		WmBuild::Part(this, TEXT("Cube"), FVector(0.2f, 0.015f, 0.16f), Cu + FVector(-0.36f, 0, 2.18f), Iron, FRotator::ZeroRotator, nullptr, false);
		for (float A : {0.f, 90.f})
		{
			WmBuild::Part(this, TEXT("Cube"), FVector(0.5f, 0.015f, 0.015f), Cu + FVector(0, 0, 2.0f), Iron, FRotator(0, A, 0), nullptr, false);
		}
	}
	// windows along the front and on the gable ends
	for (float X : {-3.2f, 3.2f})
	{
		WmArch::Window(this, WmArch::Pivot(this, B + FVector(X, 3.0f, 2.3f), 90.f), 0.9f, 0.9f, White, FLinearColor(0, 0, 0, 0), 2, 2);
	}
	for (float X : {-4.5f, 4.5f})
	{
		WmArch::Window(this, WmArch::Pivot(this, B + FVector(X, 0.f, 2.3f), X > 0 ? 0.f : 180.f), 0.9f, 0.9f, White, FLinearColor(0, 0, 0, 0), 2, 2);
	}
	// big sliding doors with white trim and cross braces
	const FVector Door = B + FVector(0, 3.03f, 0);
	WmBuild::Part(this, TEXT("Cube"), FVector(3.4f, 0.08f, 3.2f), Door + FVector(0, 0, 1.6f), WmBuild::Hex(TEXT("5a2418")), FRotator::ZeroRotator, nullptr, false);
	for (float X : {-1.7f, 1.7f, 0.f})
	{
		WmBuild::Part(this, TEXT("Cube"), FVector(0.15f, 0.12f, 3.3f), Door + FVector(X, 0.02f, 1.65f), White, FRotator::ZeroRotator, nullptr, false);
	}
	WmBuild::Part(this, TEXT("Cube"), FVector(3.6f, 0.12f, 0.15f), Door + FVector(0, 0.02f, 3.25f), White, FRotator::ZeroRotator, nullptr, false);
	for (float X : {-0.85f, 0.85f})
	{
		for (float A : {-28.f, 28.f})   // X braces on each door leaf
		{
			WmBuild::Part(this, TEXT("Cube"), FVector(0.12f, 0.1f, 3.5f), Door + FVector(X, 0.03f, 1.6f), White, FRotator(A, 0, 0), nullptr, false);
		}
	}
	// hay loft door with its own X brace, and the hoist beam above it
	{
		const FVector L = B + FVector(0, 3.03f, 4.55f);
		WmBuild::Part(this, TEXT("Cube"), FVector(1.1f, 0.08f, 1.0f), L, WmBuild::Hex(TEXT("5a2418")), FRotator::ZeroRotator, nullptr, false);
		for (float X : {-0.6f, 0.6f})
		{
			WmArch::Board(this, nullptr, FVector(0.12f, 0.1f, 1.1f), L + FVector(X, 0.02f, 0), White);
		}
		for (float Z : {-0.55f, 0.55f})
		{
			WmArch::Board(this, nullptr, FVector(1.32f, 0.1f, 0.12f), L + FVector(0, 0.02f, Z), White);
		}
		for (float A : {-42.f, 42.f})
		{
			WmArch::Board(this, nullptr, FVector(0.1f, 0.09f, 1.35f), L + FVector(0, 0.03f, 0), White, FRotator(A, 0, 0));
		}
		WmArch::Board(this, nullptr, FVector(0.18f, 1.4f, 0.18f), B + FVector(0, 3.0f + 0.4f, 5.45f), WmBuild::Hex(TEXT("6a4a32")));
		WmBuild::Part(this, TEXT("Cylinder"), FVector(0.02f, 0.02f, 0.9f), B + FVector(0, 3.95f, 4.95f), WmBuild::Hex(TEXT("c9b48a")), FRotator::ZeroRotator, nullptr, false);
	}

	// hay bales stacked by the barn
	TArray<UStaticMesh*> Hay = WmLook::Meshes({TEXT("/3D/"), TEXT("rlCay_tier")});
	for (int32 h = 0; h < 3; ++h)
	{
		const FVector P = B + FVector(-5.6f, 1.5f - h * 1.6f, 0.f);
		if (!Hay.Num() || !WmLook::Prop(this, Hay[0], FVector(0, 0, 1.4f), P, FRotator(0, 90.f + h * 23.f, 0)))
		{
			WmBuild::Part(this, TEXT("Cylinder"), FVector(1.4f, 1.4f, 1.2f), P + FVector(0, 0, 0.7f), WmBuild::Hex(TEXT("c9a75a")), FRotator(90.f, 0, 0));
		}
	}
}

void AWmYard::BuildSty()
{
	const FBox2D S = Wm::StyBox();
	const FVector2D C = S.GetCenter() / 100.f;
	const FVector2D E = S.GetExtent() / 100.f;
	// muddy ground
	UStaticMeshComponent* Mud = WmBuild::Part(this, TEXT("Cube"), FVector(E.X * 2.f + 1.2f, E.Y * 2.f + 1.f, 0.04f), FVector(C.X, C.Y, 0.015f),
		WmBuild::Hex(TEXT("5a4632")), FRotator::ZeroRotator, nullptr, false);
	WmLook::Skin(Mud, TEXT("Stony_Soil"), 1.5f, FLinearColor(0.45f, 0.38f, 0.32f), 0.5f);
	// a lean-to shelter at the back
	const FLinearColor Wood = WmBuild::Hex(TEXT("8a6a45"));
	const FVector Sh(C.X, S.Min.Y / 100.f - 0.2f, 0.f);
	Wall(this, FVector(3.f, 0.12f, 1.6f), Sh + FVector(0, -0.4f, 0.8f), Wood, TEXT("Painted_Planks"), 1.2f, FLinearColor(0.6f, 0.5f, 0.4f));
	for (float X : {-1.4f, 1.4f})
	{
		Wall(this, FVector(0.12f, 1.8f, 1.4f), Sh + FVector(X, 0.5f, 0.7f), Wood, TEXT("Painted_Planks"), 1.2f, FLinearColor(0.6f, 0.5f, 0.4f));
	}
	Wall(this, FVector(3.3f, 2.2f, 0.1f), Sh + FVector(0, 0.55f, 1.55f), Wood, TEXT("Wood_Roof_Shingles"), 1.5f, FLinearColor(0.5f, 0.45f, 0.4f), FRotator(0, 0, 12.f));
	// feed trough by the fence where you stand
	Wall(this, FVector(0.6f, 1.8f, 0.4f), FVector(Wm::StyFenceX() / 100.f + 0.5f, Wm::StationPos(TEXT("pig")).Y / 100.f, 0.2f), Wood, TEXT("Painted_Planks"), 1.f, FLinearColor(0.5f, 0.42f, 0.35f));
}

void AWmYard::BuildShearing()
{
	const FVector P = Wm::StationPos(TEXT("sheep")) / 100.f + FVector(0.9f, 0.6f, 0.f);
	const FLinearColor Wood = WmBuild::Hex(TEXT("8a6a45"));
	Wall(this, FVector(1.4f, 0.8f, 0.08f), P + FVector(0, 0, 0.8f), Wood, TEXT("Painted_Planks"), 1.f, FLinearColor(0.7f, 0.6f, 0.5f));
	for (const FVector2D& L : {FVector2D(-0.6f, -0.3f), FVector2D(0.6f, -0.3f), FVector2D(-0.6f, 0.3f), FVector2D(0.6f, 0.3f)})
	{
		Wall(this, FVector(0.08f, 0.08f, 0.8f), P + FVector(L.X, L.Y, 0.4f), Wood, TEXT("Painted_Planks"), 1.f, FLinearColor(0.6f, 0.5f, 0.4f));
	}
}

void AWmYard::Sync()
{
	if (!Game)
	{
		return;
	}
	// animals: add or remove to match the herd
	for (const FString& K : Wm::AnimalKinds())
	{
		const int32 Want = Game->Herd.FindRef(K);
		TArray<AWmAnimal*> Have;
		for (AWmAnimal* A : Herd)
		{
			if (A && A->Kind == K)
			{
				Have.Add(A);
			}
		}
		for (int32 i = Have.Num(); i < Want; ++i)
		{
			AWmAnimal* A = GetWorld()->SpawnActor<AWmAnimal>();
			const FBox2D Area = K == TEXT("pig") ? Wm::StyBox() : Wm::RoamBox();
			A->Setup(K, Area, GetTypeHash(K) * 31 + i * 7919 + 17);
			Herd.Add(A);
		}
		for (int32 i = Want; i < Have.Num(); ++i)
		{
			Herd.Remove(Have[i]);
			Have[i]->Destroy();
		}
	}
	const float Fleece = Game->Herd.FindRef(TEXT("sheep")) > 0 ? FMath::Clamp(Game->WoolGrow / FMath::Max(1, Game->Herd.FindRef(TEXT("sheep"))), 0.f, 1.f) : 0.f;
	for (AWmAnimal* A : Herd)
	{
		if (A && A->Kind == TEXT("sheep"))
		{
			A->SetFleece(Game->WoolReady() > 0 ? 1.f : Fleece);
		}
	}

	// what's waiting to be collected, shown where you collect it
	Eggs->ClearInstances();
	Cans->ClearInstances();
	CanLids->ClearInstances();
	Truffles->ClearInstances();
	Sacks->ClearInstances();
	const FVector Nest = Wm::CoopPos() + FVector(-70.f, 145.f, 120.f);
	for (int32 i = 0; i < FMath::Min(Game->Waiting.FindRef(TEXT("egg")), 12); ++i)
	{
		Eggs->AddInstance(FTransform(FRotator(0, i * 40.f, 0), Nest + FVector(-30.f + (i % 4) * 18.f, -12.f + (i / 4) * 12.f, 0.f), FVector(0.07f, 0.07f, 0.09f)), true);
	}
	const FVector Dairy = Wm::BarnPos() + FVector(250.f, 380.f, 0.f);
	for (int32 i = 0; i < FMath::Min(Game->Waiting.FindRef(TEXT("milk")), 8); ++i)
	{
		const FVector P = Dairy + FVector((i % 4) * 40.f, (i / 4) * 40.f, 0.f);
		Cans->AddInstance(FTransform(FRotator::ZeroRotator, P + FVector(0, 0, 25.f), FVector(0.3f, 0.3f, 0.5f)), true);
		CanLids->AddInstance(FTransform(FRotator::ZeroRotator, P + FVector(0, 0, 55.f), FVector(0.2f, 0.2f, 0.12f)), true);
	}
	const FVector Board = FVector(Wm::StyFenceX() - 60.f, Wm::StationPos(TEXT("pig")).Y + 120.f, 0.f);
	for (int32 i = 0; i < FMath::Min(Game->Waiting.FindRef(TEXT("truffle")), 10); ++i)
	{
		Truffles->AddInstance(FTransform(FRotator(i * 30.f, i * 50.f, 0), Board + FVector((i % 5) * 12.f, (i / 5) * 12.f, 5.f), FVector(0.08f)), true);
	}
	const FVector Table = Wm::StationPos(TEXT("sheep")) + FVector(90.f, 60.f, 92.f);
	for (int32 i = 0; i < FMath::Min(Game->WoolReady(), 6); ++i)
	{
		Sacks->AddInstance(FTransform(FRotator::ZeroRotator, Table + FVector(-40.f + (i % 3) * 40.f, -15.f + (i / 3) * 30.f, 27.f), FVector(0.32f, 0.32f, 0.5f)), true);
	}
}
