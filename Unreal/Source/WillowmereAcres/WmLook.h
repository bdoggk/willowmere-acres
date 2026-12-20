#pragma once

#include "CoreMinimal.h"

class AActor;
class UMaterialInterface;
class UPrimitiveComponent;
class UStaticMesh;
class UStaticMeshComponent;
class UHierarchicalInstancedStaticMeshComponent;

/**
 * The game's real look: scanned Megascans surfaces, plants, trees and props from Content/Fab,
 * when they are installed. Every function returns null / false when an asset is missing, so the
 * caller keeps its plain shape and colour.
 */
namespace WmLook
{
	/** A world-aligned surface from a Megascans surface folder name (e.g. "Stony_Soil"), tiled every TileM metres. */
	UMaterialInterface* Surface(const FString& Key, float TileM, const FLinearColor& Tint = FLinearColor::White, float Roughness = 1.f, bool bMoving = false);

	/**
	 * Put a surface on a component. False if the surface isn't installed. bMoving projects the texture
	 * from the actor's position instead of the world, so it travels with a tractor or an animal.
	 */
	bool Skin(UPrimitiveComponent* C, const FString& Key, float TileM, const FLinearColor& Tint = FLinearColor::White, float Roughness = 1.f, bool bMoving = false);

	/** Every installed mesh whose path holds all the keywords. */
	TArray<UStaticMesh*> Meshes(const TArray<FString>& Keys);

	/** Size of a mesh's bounding box in metres. */
	FVector SizeM(const UStaticMesh* Mesh);

	/**
	 * Place a mesh so its bounding box fills SizeM (metres; zero components keep the mesh's proportions
	 * from the largest given one), standing on PosM. Returns null if Mesh is null.
	 */
	UStaticMeshComponent* Prop(AActor* Owner, UStaticMesh* Mesh, const FVector& SizeM, const FVector& PosM,
		const FRotator& Rot = FRotator::ZeroRotator, bool bCollide = true);

	/** An instanced set of a mesh with its own materials. */
	UHierarchicalInstancedStaticMeshComponent* Scatter(AActor* Owner, UStaticMesh* Mesh, bool bCollide, bool bShadows, float CullM = 0.f);

	/** On the handheld, skip a scanned tree's detailed models: up close they run to 1.6 million triangles each.
	 *  Level 5 is 5,000 to 21,000. Does nothing on the PC. */
	void Lighter(UStaticMeshComponent* C, int32 Lod = 5);
}
