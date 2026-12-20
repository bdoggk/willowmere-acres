#include "WmField.h"

#include "Components/HierarchicalInstancedStaticMeshComponent.h"
#include "Components/StaticMeshComponent.h"
#include "WmBuild.h"
#include "WmGameMode.h"
#include "WmLook.h"
#include "Engine/StaticMesh.h"

namespace
{
	struct FPlantLook
	{
		const TCHAR* Mesh;
		float W;        // width in metres when grown
		float H;        // height in metres when grown
		const TCHAR* Ripe;
	};

	FPlantLook LookFor(const FString& Crop)
	{
		static const TMap<FString, FPlantLook> Looks = {
			{TEXT("wheat"), {TEXT("Cone"), 0.22f, 0.9f, TEXT("d9b24a")}},
			{TEXT("potato"), {TEXT("Sphere"), 0.7f, 0.45f, TEXT("8fa548")}},
			{TEXT("carrot"), {TEXT("Sphere"), 0.45f, 0.35f, TEXT("e07a1f")}},
			{TEXT("corn"), {TEXT("Cylinder"), 0.18f, 1.9f, TEXT("c9b44a")}},
			{TEXT("tomato"), {TEXT("Sphere"), 0.6f, 0.7f, TEXT("c8382b")}},
			{TEXT("strawberry"), {TEXT("Sphere"), 0.45f, 0.25f, TEXT("d8323f")}},
			{TEXT("pumpkin"), {TEXT("Sphere"), 1.1f, 0.7f, TEXT("e07a1f")}},
			{TEXT("sunflower"), {TEXT("Cylinder"), 0.12f, 1.8f, TEXT("f2c62e")}},
			{TEXT("lavender"), {TEXT("Sphere"), 0.55f, 0.55f, TEXT("8f6ad1")}},
		};
		if (const FPlantLook* L = Looks.Find(Crop))
		{
			return *L;
		}
		return {TEXT("Sphere"), 0.5f, 0.5f, TEXT("7fae3f")};
	}

	/** Same small jitter every time for the same plant. */
	float Jitter(int32 A, int32 B)
	{
		const uint32 H = HashCombine(GetTypeHash(A), GetTypeHash(B * 7919));
		return (H % 1000) / 1000.f - 0.5f;
	}
}

AWmField::AWmField()
{
	PrimaryActorTick.bCanEverTick = false;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
}

void AWmField::Setup(AWmGameMode* InGame, float InX0, float InZ0, int32 InCW, int32 InCH)
{
	Game = InGame;
	X0 = InX0;
	Z0 = InZ0;
	CW = InCW;
	CH = InCH;

	const float S = Wm::CellM - 0.1f;
	for (int32 i = 0; i < CW * CH; ++i)
	{
		const FVector C = CellCenter(i) / 100.f;
		Tiles.Add(WmBuild::Part(this, TEXT("Cube"), FVector(S, S, 0.06f), FVector(C.X, C.Y, 0.02f), FLinearColor::Green));
	}

	// A low wooden border around the whole field
	const FVector A = Wm::G2U(X0, Z0) / 100.f;
	const FVector B = Wm::G2U(X0 + CW * Wm::CellM, Z0 + CH * Wm::CellM) / 100.f;
	const FVector Mid = (A + B) * 0.5f;
	const FVector Ext = (B - A).GetAbs();
	const FLinearColor Wood = WmBuild::Hex(TEXT("7a5a3a"));
	// (no collision: the tractor drives over it)
	const FLinearColor BorderTint(0.7f, 0.6f, 0.5f);
	WmLook::Skin(WmBuild::Part(this, TEXT("Cube"), FVector(Ext.X + 0.4f, 0.2f, 0.12f), FVector(Mid.X, A.Y - 0.2f, 0.06f), Wood, FRotator::ZeroRotator, nullptr, false), TEXT("Painted_Planks"), 1.f, BorderTint);
	WmLook::Skin(WmBuild::Part(this, TEXT("Cube"), FVector(Ext.X + 0.4f, 0.2f, 0.12f), FVector(Mid.X, B.Y + 0.2f, 0.06f), Wood, FRotator::ZeroRotator, nullptr, false), TEXT("Painted_Planks"), 1.f, BorderTint);
	WmLook::Skin(WmBuild::Part(this, TEXT("Cube"), FVector(0.2f, Ext.Y, 0.12f), FVector(A.X + 0.2f, Mid.Y, 0.06f), Wood, FRotator::ZeroRotator, nullptr, false), TEXT("Painted_Planks"), 1.f, BorderTint);
	WmLook::Skin(WmBuild::Part(this, TEXT("Cube"), FVector(0.2f, Ext.Y, 0.12f), FVector(B.X - 0.2f, Mid.Y, 0.06f), Wood, FRotator::ZeroRotator, nullptr, false), TEXT("Painted_Planks"), 1.f, BorderTint);

	// Highlight frame: four thin bars
	const FLinearColor Glow = WmBuild::Hex(TEXT("ffe27a"));
	for (int32 k = 0; k < 4; ++k)
	{
		UStaticMeshComponent* Bar = WmBuild::Part(this, TEXT("Cube"), FVector(1.f, 1.f, 0.04f), FVector::ZeroVector, Glow,
			FRotator::ZeroRotator, nullptr, false);
		Bar->SetCastShadow(false);
		Bar->SetVisibility(false);
		Frame.Add(Bar);
	}

	RefreshAll();
}

int32 AWmField::IndexAt(const FVector& World) const
{
	const float GX = World.Y / 100.f;
	const float GZ = -World.X / 100.f;
	const int32 CX = FMath::FloorToInt((GX - X0) / Wm::CellM);
	const int32 CZ = FMath::FloorToInt((GZ - Z0) / Wm::CellM);
	if (CX < 0 || CZ < 0 || CX >= CW || CZ >= CH)
	{
		return -1;
	}
	return CZ * CW + CX;
}

FVector AWmField::CellCenter(int32 Index) const
{
	const float GX = X0 + (Index % CW + 0.5f) * Wm::CellM;
	const float GZ = Z0 + (Index / CW + 0.5f) * Wm::CellM;
	return Wm::G2U(GX, GZ);
}

void AWmField::RefreshAll()
{
	for (int32 i = 0; i < Tiles.Num(); ++i)
	{
		RefreshTile(i);
	}
	RebuildPlants();
}

void AWmField::RefreshTile(int32 Index)
{
	if (!Game || !Game->Cells.IsValidIndex(Index))
	{
		return;
	}
	const FWmCell& C = Game->Cells[Index];
	const TCHAR* Hex = TEXT("4f7a2c");                         // meadow
	if (C.S == 1) Hex = TEXT("6b4a2e");                         // hoed
	else if (C.S == 2) Hex = C.W ? TEXT("3b2818") : TEXT("7a5636"); // planted: wet or dry
	else if (C.S == 3) Hex = TEXT("a8915a");                    // stubble
	// scanned surfaces when installed: grass, dark tilled soil, wet soil, straw stubble
	bool bSkinned = false;
	if (C.S == 0) bSkinned = WmLook::Skin(Tiles[Index], TEXT("Grass_Cut"), 3.5f, FLinearColor(0.85f, 0.95f, 0.8f));
	else if (C.S == 1) bSkinned = WmLook::Skin(Tiles[Index], TEXT("Stony_Soil"), 1.5f, FLinearColor(0.8f, 0.72f, 0.65f));
	else if (C.S == 2) bSkinned = WmLook::Skin(Tiles[Index], TEXT("Stony_Soil"), 1.5f, C.W ? FLinearColor(0.38f, 0.33f, 0.3f) : FLinearColor(0.72f, 0.64f, 0.56f), C.W ? 0.45f : 1.f);
	else if (C.S == 3) bSkinned = WmLook::Skin(Tiles[Index], TEXT("Trampled_Forest_Path"), 2.f, FLinearColor(1.15f, 1.05f, 0.8f));
	if (!bSkinned)
	{
		Tiles[Index]->SetMaterial(0, WmBuild::Mat(WmBuild::Hex(Hex)));
	}
}

UHierarchicalInstancedStaticMeshComponent* AWmField::PlantSet(const FString& Key, const TCHAR* Mesh, const FLinearColor& Color)
{
	if (TObjectPtr<UHierarchicalInstancedStaticMeshComponent>* Found = Plants.Find(Key))
	{
		return *Found;
	}
	UHierarchicalInstancedStaticMeshComponent* Set = WmBuild::Instanced(this, Mesh, Color, false, true);
	Plants.Add(Key, Set);
	return Set;
}

void AWmField::RebuildPlants()
{
	for (auto& P : Plants)
	{
		P.Value->ClearInstances();
	}
	if (!Game)
	{
		return;
	}
	for (int32 i = 0; i < Game->Cells.Num(); ++i)
	{
		const FWmCell& C = Game->Cells[i];
		if (C.S != 2)
		{
			continue;
		}
		const FWmCrop* Crop = Game->Crops.Find(C.C);
		if (!Crop)
		{
			continue;
		}
		const FPlantLook Look = LookFor(C.C);
		const float F = FMath::Clamp(C.G / FMath::Max(Crop->Days, 0.1f), 0.15f, 1.f);
		const bool bRipe = Game->IsRipe(C);
		int32 Stage = C.D ? 3 : (bRipe ? 2 : (F < 0.5f ? 0 : 1));
		static const TCHAR* StageHex[] = {TEXT("6aa63a"), TEXT("4c8a2a"), nullptr, TEXT("6b5e4a")};
		const FLinearColor Color = WmBuild::Hex(Stage == 2 ? Look.Ripe : StageHex[Stage]);
		// Scanned plants for the crops we have them for: young wheat is wheat grass, ripe wheat is wheat,
		// pumpkins are real pumpkins once ripe.
		TArray<UStaticMesh*> Real;
		if (C.C == TEXT("wheat") && !C.D)
		{
			Real = WmLook::Meshes({TEXT("/Plants/"), Stage == 2 ? TEXT("/SM_slBiJ") : TEXT("/SM_tdcrdbur")});
		}
		else if (C.C == TEXT("pumpkin") && Stage == 2)
		{
			Real = WmLook::Meshes({TEXT("/3D/"), TEXT("tgmkaehpa_tier")});
		}
		UHierarchicalInstancedStaticMeshComponent* Set = nullptr;
		float RealH = 1.f;
		if (Real.Num())
		{
			UStaticMesh* RM = Real[i % Real.Num()];
			const FString Key = FString::Printf(TEXT("%s_%d_real_%s"), *C.C, Stage, *RM->GetName());
			if (TObjectPtr<UHierarchicalInstancedStaticMeshComponent>* Found = Plants.Find(Key))
			{
				Set = *Found;
			}
			else
			{
				Set = WmLook::Scatter(this, RM, false, true);
				Plants.Add(Key, Set);
			}
			RealH = FMath::Max(WmLook::SizeM(RM).Z, 0.05f);
		}
		else
		{
			Set = PlantSet(FString::Printf(TEXT("%s_%d"), *C.C, Stage), Look.Mesh, Color);
		}

		const FVector Center = CellCenter(i);
		const float StepX = Wm::CellM / Crop->NX;
		const float StepZ = Wm::CellM / Crop->NZ;
		for (int32 a = 0; a < Crop->NX; ++a)
		{
			for (int32 b = 0; b < Crop->NZ; ++b)
			{
				const int32 Seed = i * 64 + a * 8 + b;
				const float GX = (a + 0.5f) * StepX - Wm::CellM * 0.5f + Jitter(Seed, 1) * StepX * 0.3f;
				const float GZ = (b + 0.5f) * StepZ - Wm::CellM * 0.5f + Jitter(Seed, 2) * StepZ * 0.3f;
				const float Size = 1.f + Jitter(Seed, 3) * 0.25f;
				const float H = Look.H * F * Size * (C.D ? 0.6f : 1.f);
				const float W = Look.W * (0.45f + 0.55f * F) * Size;
				if (Real.Num())
				{
					// scale the scan to the crop's height at this stage, standing on the soil
					const float Sc = FMath::Max(H, 0.08f) / RealH;
					const FVector Pos = Center + Wm::G2U(GX, GZ) + FVector(0, 0, 4.f);
					Set->AddInstance(FTransform(FRotator(0, Jitter(Seed, 4) * 360.f, 0), Pos, FVector(Sc)), true);
					continue;
				}
				const FVector Pos = Center + Wm::G2U(GX, GZ) + FVector(0, 0, 5.f + H * 50.f);
				Set->AddInstance(FTransform(FRotator(0, Jitter(Seed, 4) * 360.f, 0), Pos, FVector(W, W, H)), true);
			}
		}
	}
}

void AWmField::SetHighlight(int32 Index)
{
	if (Index == Highlighted)
	{
		return;
	}
	Highlighted = Index;
	if (Index < 0)
	{
		for (UStaticMeshComponent* Bar : Frame)
		{
			Bar->SetVisibility(false);
		}
		return;
	}
	const FVector C = CellCenter(Index);
	const float H = Wm::CellM * 50.f;
	const float T = 0.08f;
	const FVector Offsets[] = {FVector(H, 0, 8), FVector(-H, 0, 8), FVector(0, H, 8), FVector(0, -H, 8)};
	for (int32 k = 0; k < 4; ++k)
	{
		const bool bAlongY = k < 2;
		Frame[k]->SetWorldLocation(C + Offsets[k]);
		Frame[k]->SetWorldScale3D(bAlongY ? FVector(T, Wm::CellM + T, 0.04f) : FVector(Wm::CellM + T, T, 0.04f));
		Frame[k]->SetVisibility(true);
	}
}
