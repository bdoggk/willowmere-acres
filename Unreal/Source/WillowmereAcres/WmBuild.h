#pragma once

#include "CoreMinimal.h"

class AActor;
class UStaticMesh;
class UMaterialInstanceDynamic;
class UStaticMeshComponent;
class UHierarchicalInstancedStaticMeshComponent;
class USceneComponent;

/** Small helpers to build simple shapes from the engine's basic meshes with plain colours. */
namespace WmBuild
{
	/** "Cube", "Sphere", "Cylinder", "Cone" or "Plane" from /Engine/BasicShapes. All are 1 m across, centred. */
	UStaticMesh* Mesh(const TCHAR* Name);

	/** A plain coloured material. Cached per colour, so equal colours share one material. */
	UMaterialInstanceDynamic* Mat(const FLinearColor& Color);

	/** sRGB hex like "8a6a45" to linear colour. */
	FLinearColor Hex(const TCHAR* Hex);

	/** Add a mesh part to an actor. Size and position in metres, relative to Parent (or the actor's root). */
	UStaticMeshComponent* Part(AActor* Owner, const TCHAR* MeshName, const FVector& SizeM, const FVector& PosM,
		const FLinearColor& Color, const FRotator& Rot = FRotator::ZeroRotator, USceneComponent* Parent = nullptr, bool bCollide = true);

	/** An instanced mesh component for many copies of one shape and colour. */
	UHierarchicalInstancedStaticMeshComponent* Instanced(AActor* Owner, const TCHAR* MeshName, const FLinearColor& Color, bool bCollide, bool bShadows);
}
