#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "WmWoodlot.generated.h"

class UStaticMeshComponent;

/** The woodlot: trees you can chop for wood. They fall, leave a stump, sprout and grow back. */
UCLASS()
class AWmWoodlot : public AActor
{
	GENERATED_BODY()

public:
	AWmWoodlot();
	virtual void Tick(float DeltaSeconds) override;

	void Build();
	/** Show each tree as the rules say: standing, a stump, or a sapling growing. */
	void Sync();
	/** A swing landed: the tree shudders. */
	void Shake(int32 i);
	/** The last swing: the tree topples, then lies as a stump. */
	void Fell(int32 i);

private:
	struct FTree
	{
		USceneComponent* Root = nullptr;     // the whole tree, tipped over when it falls
		UStaticMeshComponent* Stump = nullptr;
		FVector Base = FVector::ZeroVector;
		float Scale = 1.f;
		float Yaw = 0.f;
		float FallDir = 0.f;
		float ShakeT = 0.f;
		float FallT = -1.f;
	};
	TArray<FTree> Trees;
};
