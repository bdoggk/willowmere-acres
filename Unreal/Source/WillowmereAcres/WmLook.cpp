#include "WmLook.h"
#include "WillowmereAcres.h"
#include "WmAssets.h"
#include "WmTypes.h"

#include "Components/HierarchicalInstancedStaticMeshComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/Texture.h"
#include "GameFramework/Actor.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "UObject/GCObject.h"

namespace
{
	struct FLookCache : public FGCObject
	{
		TMap<FString, TObjectPtr<UMaterialInstanceDynamic>> Surfaces;
		TObjectPtr<UMaterialInterface> World = nullptr;
		TObjectPtr<UMaterialInterface> Moving = nullptr;
		bool bTriedWorld = false;

		virtual void AddReferencedObjects(FReferenceCollector& Collector) override
		{
			Collector.AddReferencedObjects(Surfaces);
			Collector.AddReferencedObject(World);
			Collector.AddReferencedObject(Moving);
		}
		virtual FString GetReferencerName() const override { return TEXT("FLookCache"); }
	};

	FLookCache& Cache()
	{
		static FLookCache C;
		return C;
	}

	UTexture* Tex(UMaterialInterface* M, const TCHAR* Name)
	{
		UTexture* T = nullptr;
		M->GetTextureParameterValue(FHashedMaterialParameterInfo(FName(Name)), T);
		return T;
	}
}

namespace WmLook
{
	UMaterialInterface* Surface(const FString& Key, float TileM, const FLinearColor& Tint, float Roughness, bool bMoving)
	{
		FLookCache& C = Cache();
		const FString Id = FString::Printf(TEXT("%s|%.2f|%s|%.2f|%d"), *Key, TileM, *Tint.ToString(), Roughness, bMoving ? 1 : 0);
		if (TObjectPtr<UMaterialInstanceDynamic>* Found = C.Surfaces.Find(Id))
		{
			return *Found;
		}
		if (!C.bTriedWorld)
		{
			C.bTriedWorld = true;
			C.World = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Wm/M_WmWorld.M_WmWorld"));
			C.Moving = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Wm/M_WmMoving.M_WmMoving"));
		}
		UMaterialInterface* Master = (bMoving && C.Moving) ? C.Moving.Get() : C.World.Get();
		if (!Master)
		{
			return nullptr;
		}
		UMaterialInterface* Src = WmAssets::Material({TEXT("/Surfaces/") + Key, TEXT("/MI_")});
		if (!Src)
		{
			return nullptr;
		}
		UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(Master, GetTransientPackage());
		if (UTexture* B = Tex(Src, TEXT("BaseColorTexture"))) M->SetTextureParameterValue(TEXT("BaseColorTexture"), B);
		if (UTexture* N = Tex(Src, TEXT("NormalTexture"))) M->SetTextureParameterValue(TEXT("NormalTexture"), N);
		if (UTexture* O = Tex(Src, TEXT("MetallicRoughnessTexture"))) M->SetTextureParameterValue(TEXT("ORMTexture"), O);
		M->SetScalarParameterValue(TEXT("TileCm"), TileM * 100.f);
		M->SetVectorParameterValue(TEXT("Tint"), Tint);
		M->SetScalarParameterValue(TEXT("RoughnessScale"), Roughness);
		C.Surfaces.Add(Id, M);
		return M;
	}

	bool Skin(UPrimitiveComponent* Comp, const FString& Key, float TileM, const FLinearColor& Tint, float Roughness, bool bMoving)
	{
		if (!Comp)
		{
			return false;
		}
		if (UMaterialInterface* M = Surface(Key, TileM, Tint, Roughness, bMoving))
		{
			Comp->SetMaterial(0, M);
			return true;
		}
		return false;
	}

	TArray<UStaticMesh*> Meshes(const TArray<FString>& Keys)
	{
		return WmAssets::Meshes(Keys);
	}

	FVector SizeM(const UStaticMesh* Mesh)
	{
		return Mesh ? Mesh->GetBoundingBox().GetSize() / 100.f : FVector::OneVector;
	}

	UStaticMeshComponent* Prop(AActor* Owner, UStaticMesh* Mesh, const FVector& Want, const FVector& PosM, const FRotator& Rot, bool bCollide)
	{
		if (!Mesh)
		{
			return nullptr;
		}
		const FBox B = Mesh->GetBoundingBox();
		const FVector Have = (B.GetSize() / 100.f).ComponentMax(FVector(0.001f));
		// Uniform scale from the largest wanted size; axes given explicitly are fitted exactly.
		float Uni = 0.f;
		for (int32 a = 0; a < 3; ++a)
		{
			if (Want[a] > 0.f)
			{
				Uni = FMath::Max(Uni, Want[a] / Have[a]);
			}
		}
		FVector S(Uni);
		for (int32 a = 0; a < 3; ++a)
		{
			if (Want[a] > 0.f)
			{
				S[a] = Want[a] / Have[a];
			}
		}
		UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(Owner);
		C->SetStaticMesh(Mesh);
		C->SetupAttachment(Owner->GetRootComponent());
		// stand the box's bottom-centre on PosM
		const FVector Pivot = FVector(B.GetCenter().X, B.GetCenter().Y, B.Min.Z) * S;
		C->SetRelativeRotation(Rot);
		C->SetRelativeLocation(PosM * 100.f - Rot.RotateVector(Pivot));
		C->SetRelativeScale3D(S);
		C->SetCollisionEnabled(bCollide ? ECollisionEnabled::QueryAndPhysics : ECollisionEnabled::NoCollision);
		C->RegisterComponent();
		Owner->AddInstanceComponent(C);
		return C;
	}

	void Lighter(UStaticMeshComponent* C, int32 Lod)
	{
		if (C && C->GetStaticMesh() && Wm::Handheld())
		{
			C->bOverrideMinLOD = true;
			C->MinLOD = FMath::Clamp(Lod, 0, C->GetStaticMesh()->GetNumLODs() - 1);
			C->MarkRenderStateDirty();
		}
	}

	UHierarchicalInstancedStaticMeshComponent* Scatter(AActor* Owner, UStaticMesh* Mesh, bool bCollide, bool bShadows, float CullM)
	{
		if (!Mesh)
		{
			return nullptr;
		}
		UHierarchicalInstancedStaticMeshComponent* C = NewObject<UHierarchicalInstancedStaticMeshComponent>(Owner);
		C->SetStaticMesh(Mesh);
		C->SetupAttachment(Owner->GetRootComponent());
		C->SetCollisionEnabled(bCollide ? ECollisionEnabled::QueryAndPhysics : ECollisionEnabled::NoCollision);
		C->SetCastShadow(bShadows);
		// small plants stay out of the ray-tracing scene: thousands of them blow the geometry budget
		C->bVisibleInRayTracing = bShadows;
		if (CullM > 0.f)
		{
			C->SetCullDistances(int32(CullM * 80.f), int32(CullM * 100.f));
		}
		C->RegisterComponent();
		Owner->AddInstanceComponent(C);
		return C;
	}
}
