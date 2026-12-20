#include "WmAssets.h"
#include "WillowmereAcres.h"

#include "AssetRegistry/AssetRegistryModule.h"
#include "AssetRegistry/IAssetRegistry.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInterface.h"

namespace
{
	bool bScanned = false;
	TArray<FAssetData> MeshAssets;
	TArray<FAssetData> MaterialAssets;

	bool Matches(const FAssetData& A, const TArray<FString>& Keys)
	{
		const FString Path = A.GetObjectPathString();
		for (const FString& K : Keys)
		{
			if (!Path.Contains(K, ESearchCase::IgnoreCase))
			{
				return false;
			}
		}
		return true;
	}
}

void WmAssets::Scan()
{
	if (bScanned)
	{
		return;
	}
	bScanned = true;
	IAssetRegistry& AR = FModuleManager::LoadModuleChecked<FAssetRegistryModule>(TEXT("AssetRegistry")).Get();
	AR.SearchAllAssets(true);

	FARFilter F;
	F.PackagePaths.Add(TEXT("/Game"));
	F.bRecursivePaths = true;
	F.ClassPaths.Add(UStaticMesh::StaticClass()->GetClassPathName());
	AR.GetAssets(F, MeshAssets);

	FARFilter M;
	M.PackagePaths.Add(TEXT("/Game"));
	M.bRecursivePaths = true;
	M.ClassPaths.Add(UMaterialInterface::StaticClass()->GetClassPathName());
	M.bRecursiveClasses = true;
	AR.GetAssets(M, MaterialAssets);

	// Stable order so variants don't shuffle between runs.
	auto ByPath = [](const FAssetData& A, const FAssetData& B) { return A.GetObjectPathString() < B.GetObjectPathString(); };
	MeshAssets.Sort(ByPath);
	MaterialAssets.Sort(ByPath);
	UE_LOG(LogWillowmere, Display, TEXT("Assets: %d meshes, %d materials found in /Game"), MeshAssets.Num(), MaterialAssets.Num());
}

bool WmAssets::Any()
{
	Scan();
	return MeshAssets.Num() + MaterialAssets.Num() > 0;
}

TArray<UStaticMesh*> WmAssets::Meshes(const TArray<FString>& Keys)
{
	Scan();
	TArray<UStaticMesh*> Out;
	for (const FAssetData& A : MeshAssets)
	{
		if (Matches(A, Keys))
		{
			if (UStaticMesh* SM = Cast<UStaticMesh>(A.GetAsset()))
			{
				Out.Add(SM);
			}
		}
	}
	return Out;
}

UStaticMesh* WmAssets::Mesh(const TArray<FString>& Keys, int32 Variant)
{
	TArray<UStaticMesh*> All = Meshes(Keys);
	return All.Num() ? All[Variant % All.Num()] : nullptr;
}

UMaterialInterface* WmAssets::Material(const TArray<FString>& Keys)
{
	Scan();
	for (const FAssetData& A : MaterialAssets)
	{
		if (Matches(A, Keys))
		{
			return Cast<UMaterialInterface>(A.GetAsset());
		}
	}
	return nullptr;
}

void WmAssets::LogAll()
{
	Scan();
	for (const FAssetData& A : MeshAssets)
	{
		UE_LOG(LogWillowmere, Display, TEXT("Asset mesh: %s"), *A.GetObjectPathString());
	}
	for (const FAssetData& A : MaterialAssets)
	{
		UE_LOG(LogWillowmere, Display, TEXT("Asset material: %s"), *A.GetObjectPathString());
	}
}
