#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "WmTypes.h"
#include "WmField.generated.h"

class UStaticMeshComponent;
class UHierarchicalInstancedStaticMeshComponent;
class AWmGameMode;

/** The visible field: one soil tile per cell, crop plants and the cell highlight. State lives in the game mode. */
UCLASS()
class AWmField : public AActor
{
	GENERATED_BODY()

public:
	AWmField();

	/** Build tiles for a field of CW x CH cells whose corner is at Godot (X0, Z0). */
	void Setup(AWmGameMode* InGame, float X0, float Z0, int32 CW, int32 CH);

	/** Cell index under a world point, or -1. */
	int32 IndexAt(const FVector& World) const;
	FVector CellCenter(int32 Index) const;

	/** Redraw every cell and plant. */
	void RefreshAll();

	/** Outline one cell (-1 hides it). */
	void SetHighlight(int32 Index);

	int32 Width() const { return CW; }
	int32 Height() const { return CH; }

private:
	void RefreshTile(int32 Index);
	void RebuildPlants();
	UHierarchicalInstancedStaticMeshComponent* PlantSet(const FString& Key, const TCHAR* Mesh, const FLinearColor& Color);

	UPROPERTY() TObjectPtr<AWmGameMode> Game;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Tiles;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Frame;
	UPROPERTY() TMap<FString, TObjectPtr<UHierarchicalInstancedStaticMeshComponent>> Plants;

	float X0 = 0.f;
	float Z0 = 0.f;
	int32 CW = 0;
	int32 CH = 0;
	int32 Highlighted = -1;
};
