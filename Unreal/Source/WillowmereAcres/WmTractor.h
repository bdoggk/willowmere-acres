#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "WmTypes.h"
#include "WmTractor.generated.h"

class UBoxComponent;
class USceneComponent;
class UStaticMeshComponent;
class AWmGameMode;

/**
 * The farm tractor. Driven by the farmer sitting in it: the character passes its stick or WASD input to Drive().
 * One implement at a time works a 6 m strip (two field cells) while lowered and moving.
 */
UCLASS()
class AWmTractor : public AActor
{
	GENERATED_BODY()

public:
	AWmTractor();

	/** Throttle (Y) and steering (X), each -1..1. Also handles the silo and fuel pump when parked beside them. */
	void Drive(const FVector2D& Input, float DeltaSeconds);

	void SetImplement(EWmImplement NewImplement);
	void ToggleLowered();
	void Place(const FVector& GroundPos, float Yaw);

	/** Where the driver sits (the character is attached here). */
	USceneComponent* Seat() const { return SeatPoint; }

	EWmImplement Implement = EWmImplement::Plow;
	bool bLowered = false;
	/** Metres per second; negative when reversing. */
	float Speed = 0.f;
	bool bNearSilo = false;
	bool bNearPump = false;

	static constexpr float BoxHalfHeight = 70.f;
	static constexpr float BoxLift = 15.f;   // clearance under the body so it rolls over field edges

private:
	void BuildBody();
	void UpdateImplementLook();
	void Work();
	void Stations(float DeltaSeconds);
	AWmGameMode* Game() const;

	UPROPERTY() TObjectPtr<UBoxComponent> Box;
	UPROPERTY() TObjectPtr<USceneComponent> SeatPoint;
	UPROPERTY() TObjectPtr<USceneComponent> RearHitch;
	UPROPERTY() TObjectPtr<USceneComponent> FrontHitch;
	UPROPERTY() TArray<TObjectPtr<USceneComponent>> Wheels;
	TArray<float> WheelRadius;
	UPROPERTY() TArray<TObjectPtr<USceneComponent>> ImplementRoots;

	float WheelSpin = 0.f;
	float LowerAmount = 0.f;   // 0 raised .. 1 lowered, animated
	float RefuelNoteCooldown = 0.f;
};
