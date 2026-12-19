#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "WmAnimals.generated.h"

class AWmGameMode;
class USceneComponent;
class UHierarchicalInstancedStaticMeshComponent;
class USkeletalMeshComponent;
class UAnimSequence;

/** One farm animal (hen, cow, pig or sheep), built from simple shapes, that wanders its pen. */
UCLASS()
class AWmAnimal : public AActor
{
	GENERATED_BODY()

public:
	AWmAnimal();
	virtual void Tick(float DeltaSeconds) override;

	void Setup(const FString& InKind, const FBox2D& InArea, int32 Seed);
	/** Sheep only: how thick the fleece looks (1 = ready to shear). */
	void SetFleece(float Amount);

	FString Kind;

private:
	FVector RandPoint();
	USceneComponent* Pivot(const FVector& PosM, USceneComponent* Parent = nullptr);
	/** An animated, realistic model from the Animal Variety pack, if it is installed. */
	bool BuildSkeletal(const TCHAR* Folder, const TCHAR* Name, float LengthM);
	void PlayAnim(UAnimSequence* Anim);

	FBox2D Area;
	FRandomStream R;
	FVector Target = FVector::ZeroVector;
	float Wait = 0.f;
	float WalkT = 0.f;
	float Speed = 100.f;   // cm/s
	float FleeceGoal = 1.f;

	UPROPERTY() TObjectPtr<USceneComponent> Body;
	UPROPERTY() TObjectPtr<USceneComponent> Head;
	UPROPERTY() TObjectPtr<USceneComponent> Tail;
	UPROPERTY() TObjectPtr<USceneComponent> Fleece;
	UPROPERTY() TArray<TObjectPtr<USceneComponent>> Legs;
	UPROPERTY() TObjectPtr<USkeletalMeshComponent> Skel;
	UPROPERTY() TObjectPtr<UAnimSequence> WalkAnim;
	UPROPERTY() TArray<TObjectPtr<UAnimSequence>> IdleAnims;
	UPROPERTY() TObjectPtr<UAnimSequence> Playing;
};

/** The animal yard: fence, coop, barn, pig sty and shearing post, the animals in it and what they've made. */
UCLASS()
class AWmYard : public AActor
{
	GENERATED_BODY()

public:
	AWmYard();

	void Setup(AWmGameMode* InGame);
	/** Match the animals and the waiting eggs, milk, truffles and wool to the game state. */
	void Sync();
	/** How many animals are in the yard. */
	int32 Count() const { return Herd.Num(); }

private:
	void BuildFence();
	void BuildCoop();
	void BuildBarn();
	void BuildSty();
	void BuildShearing();

	UPROPERTY() TObjectPtr<AWmGameMode> Game;
	UPROPERTY() TArray<TObjectPtr<AWmAnimal>> Herd;
	UPROPERTY() TObjectPtr<UHierarchicalInstancedStaticMeshComponent> Eggs;
	UPROPERTY() TObjectPtr<UHierarchicalInstancedStaticMeshComponent> Cans;
	UPROPERTY() TObjectPtr<UHierarchicalInstancedStaticMeshComponent> CanLids;
	UPROPERTY() TObjectPtr<UHierarchicalInstancedStaticMeshComponent> Truffles;
	UPROPERTY() TObjectPtr<UHierarchicalInstancedStaticMeshComponent> Sacks;
};
