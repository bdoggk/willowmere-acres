#pragma once

#include "CoreMinimal.h"

class UStaticMesh;
class UMaterialInterface;

/**
 * Finds downloaded Fab / Megascans content in the project by name, so the game can use real
 * scanned assets when they are there and fall back to plain shapes when they are not.
 * Keywords match the asset's package path, case ignored; every keyword must match.
 */
namespace WmAssets
{
	/** Look through /Game once. Cheap to call again. */
	void Scan();

	/** True if any downloaded meshes or materials were found. */
	bool Any();

	/** Every static mesh whose path holds all the keywords, best quality LOD-0 meshes first. */
	TArray<UStaticMesh*> Meshes(const TArray<FString>& Keys);
	UStaticMesh* Mesh(const TArray<FString>& Keys, int32 Variant = 0);

	/** A material (instance) whose path holds all the keywords. */
	UMaterialInterface* Material(const TArray<FString>& Keys);

	/** Every package path found, for the log. */
	void LogAll();
}
