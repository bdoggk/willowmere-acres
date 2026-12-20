#pragma once

#include "CoreMinimal.h"

class AActor;
class USceneComponent;
class UStaticMeshComponent;

/**
 * Building details shared by the farmhouse, the barn and the coop: framed windows, panelled doors,
 * trim. Each is built on a pivot placed on the wall's outside face: local +X points out of the wall,
 * +Y along it and +Z up.
 */
namespace WmArch
{
	/** A pivot on a wall at PosM (metres), facing Yaw degrees (0 = +X). */
	USceneComponent* Pivot(AActor* Owner, const FVector& PosM, float Yaw, USceneComponent* Parent = nullptr);

	/** A painted board (trim, rails, posts): the plank surface tinted to Color. */
	UStaticMeshComponent* Board(AActor* Owner, USceneComponent* At, const FVector& SizeM, const FVector& PosM, const FLinearColor& Color,
		const FRotator& Rot = FRotator::ZeroRotator, bool bCollide = false);

	/** A pane of glass that reflects the sky. */
	UStaticMeshComponent* Glass(AActor* Owner, USceneComponent* At, const FVector& SizeM, const FVector& PosM);

	/**
	 * A window centred on the pivot: sash, glazing bars (Cols x Rows panes), casing, drip cap and sill,
	 * and louvred shutters when Shutter has any alpha.
	 */
	void Window(AActor* Owner, USceneComponent* At, float W, float H, const FLinearColor& Trim, const FLinearColor& Shutter, int32 Cols = 2, int32 Rows = 2);

	/** A panelled front door standing on the pivot: glass lite on top, brass knob, casing and a transom. */
	void Door(AActor* Owner, USceneComponent* At, float W, float H, const FLinearColor& Color, const FLinearColor& Trim);

	/** The farmhouse at Wm::HousePos(), with its porch. */
	void Farmhouse(AActor* Owner);
}
