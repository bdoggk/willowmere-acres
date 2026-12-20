#include "WmBuild.h"

#include "Components/HierarchicalInstancedStaticMeshComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "GameFramework/Actor.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "UObject/GCObject.h"

namespace
{
	/** Keeps the shared colour materials alive for the whole game. */
	struct FWmMatCache : public FGCObject
	{
		TMap<uint32, TObjectPtr<UMaterialInstanceDynamic>> Mats;
		TObjectPtr<UMaterialInterface> Base = nullptr;

		virtual void AddReferencedObjects(FReferenceCollector& Collector) override
		{
			Collector.AddReferencedObjects(Mats);
			Collector.AddReferencedObject(Base);
		}
		virtual FString GetReferencerName() const override { return TEXT("FWmMatCache"); }
	};

	FWmMatCache& Cache()
	{
		static FWmMatCache C;
		return C;
	}
}

namespace WmBuild
{
	UStaticMesh* Mesh(const TCHAR* Name)
	{
		const FString Path = FString::Printf(TEXT("/Engine/BasicShapes/%s.%s"), Name, Name);
		return LoadObject<UStaticMesh>(nullptr, *Path);
	}

	UMaterialInstanceDynamic* Mat(const FLinearColor& Color)
	{
		FWmMatCache& C = Cache();
		const uint32 Key = Color.ToFColor(false).ToPackedRGBA();
		if (TObjectPtr<UMaterialInstanceDynamic>* Found = C.Mats.Find(Key))
		{
			return *Found;
		}
		if (!C.Base)
		{
			C.Base = LoadObject<UMaterialInterface>(nullptr, TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
		}
		UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(C.Base, GetTransientPackage());
		M->SetVectorParameterValue(TEXT("Color"), Color);
		C.Mats.Add(Key, M);
		return M;
	}

	FLinearColor Hex(const TCHAR* InHex)
	{
		return FLinearColor(FColor::FromHex(InHex));
	}

	UStaticMeshComponent* Part(AActor* Owner, const TCHAR* MeshName, const FVector& SizeM, const FVector& PosM,
		const FLinearColor& Color, const FRotator& Rot, USceneComponent* Parent, bool bCollide)
	{
		UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(Owner);
		C->SetStaticMesh(Mesh(MeshName));
		C->SetMaterial(0, Mat(Color));
		C->SetupAttachment(Parent ? Parent : Owner->GetRootComponent());
		C->SetRelativeLocation(PosM * 100.f);
		C->SetRelativeRotation(Rot);
		C->SetRelativeScale3D(SizeM);
		C->SetCollisionEnabled(bCollide ? ECollisionEnabled::QueryAndPhysics : ECollisionEnabled::NoCollision);
		C->RegisterComponent();
		Owner->AddInstanceComponent(C);
		return C;
	}

	UHierarchicalInstancedStaticMeshComponent* Instanced(AActor* Owner, const TCHAR* MeshName, const FLinearColor& Color, bool bCollide, bool bShadows)
	{
		UHierarchicalInstancedStaticMeshComponent* C = NewObject<UHierarchicalInstancedStaticMeshComponent>(Owner);
		C->SetStaticMesh(Mesh(MeshName));
		C->SetMaterial(0, Mat(Color));
		C->SetupAttachment(Owner->GetRootComponent());
		C->SetCollisionEnabled(bCollide ? ECollisionEnabled::QueryAndPhysics : ECollisionEnabled::NoCollision);
		C->SetCastShadow(bShadows);
		C->RegisterComponent();
		Owner->AddInstanceComponent(C);
		return C;
	}
}
