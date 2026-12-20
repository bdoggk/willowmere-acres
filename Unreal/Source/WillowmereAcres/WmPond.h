#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "WmPond.generated.h"

class UStaticMeshComponent;

/** The fishing pond: water, shore, reeds, lily pads, a jetty, and the bobber and line while you fish. */
UCLASS()
class AWmPond : public AActor
{
	GENERATED_BODY()

public:
	AWmPond();
	virtual void Tick(float DeltaSeconds) override;

	void Build();

	/** Float the bobber on the water at a world position. */
	void ShowBobber(const FVector& At);
	void HideBobber();
	/** A fish is pulling: the bobber dips and jiggles. */
	void SetBite(bool bOn) { bBite = bOn; }
	/** Draw the line from the rod tip to the bobber. */
	void SetLine(const FVector& RodTip);
	FVector BobberPos() const { return BobberBase; }

private:
	UPROPERTY() TObjectPtr<USceneComponent> Bobber;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Line;
	FVector BobberBase = FVector::ZeroVector;
	bool bBite = false;
	float T = 0.f;
};
