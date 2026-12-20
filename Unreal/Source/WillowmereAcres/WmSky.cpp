#include "WmSky.h"

#include "UObject/ConstructorHelpers.h"

#include "Components/DirectionalLightComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Components/PostProcessComponent.h"
#include "Components/SkyAtmosphereComponent.h"
#include "Components/SkyLightComponent.h"
#include "Components/VolumetricCloudComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "WmBuild.h"
#include "WmTypes.h"

AWmSky::AWmSky()
{
	PrimaryActorTick.bCanEverTick = false;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));

	Sun = CreateDefaultSubobject<UDirectionalLightComponent>(TEXT("Sun"));
	Sun->SetupAttachment(RootComponent);
	Sun->SetMobility(EComponentMobility::Movable);
	Sun->SetAtmosphereSunLight(true);
	Sun->SetAtmosphereSunLightIndex(0);
	Sun->SetIntensity(9.f);
	Sun->SetLightColor(FLinearColor(1.f, 0.96f, 0.9f));
	Sun->bUseTemperature = false;
	Sun->SetDynamicShadowDistanceMovableLight(12000.f);
	Sun->ForwardShadingPriority = 1;
	Sun->bCastCloudShadows = true;   // the sun wins over the moon for fog and translucency

	Moon = CreateDefaultSubobject<UDirectionalLightComponent>(TEXT("Moon"));
	Moon->SetupAttachment(RootComponent);
	Moon->SetMobility(EComponentMobility::Movable);
	Moon->SetAtmosphereSunLight(true);
	Moon->SetAtmosphereSunLightIndex(1);
	Moon->SetIntensity(0.15f);
	Moon->SetLightColor(FLinearColor(0.6f, 0.7f, 1.f));
	Moon->SetCastShadows(false);

	Atmosphere = CreateDefaultSubobject<USkyAtmosphereComponent>(TEXT("Atmosphere"));
	Atmosphere->SetupAttachment(RootComponent);

	SkyLight = CreateDefaultSubobject<USkyLightComponent>(TEXT("SkyLight"));
	SkyLight->SetupAttachment(RootComponent);
	SkyLight->SetMobility(EComponentMobility::Movable);
	SkyLight->bRealTimeCapture = true;
	SkyLight->SetIntensity(1.f);

	// Real volumetric clouds, lit by the sun and moon.
	Clouds = CreateDefaultSubobject<UVolumetricCloudComponent>(TEXT("Clouds"));
	Clouds->SetupAttachment(RootComponent);
	Clouds->SetLayerBottomAltitude(2.5f);   // km
	Clouds->SetLayerHeight(5.f);
	static ConstructorHelpers::FObjectFinder<UMaterialInterface> CloudMat(TEXT("/Engine/EngineSky/VolumetricClouds/m_SimpleVolumetricCloud_Inst.m_SimpleVolumetricCloud_Inst"));
	if (CloudMat.Succeeded())
	{
		Clouds->SetMaterial(CloudMat.Object);
	}

	Fog = CreateDefaultSubobject<UExponentialHeightFogComponent>(TEXT("Fog"));
	Fog->SetupAttachment(RootComponent);
	Fog->SetFogDensity(0.008f);
	Fog->SetFogHeightFalloff(0.2f);
	Fog->SetVolumetricFog(true);
	Fog->SetVolumetricFogScatteringDistribution(0.6f);

	// Keep the camera's exposure in a daylight range so nights actually get dark
	// instead of the eye adaptation brightening them back up.
	Exposure = CreateDefaultSubobject<UPostProcessComponent>(TEXT("Exposure"));
	Exposure->SetupAttachment(RootComponent);
	Exposure->bUnbound = true;
	FPostProcessSettings& PP = Exposure->Settings;
	PP.bOverride_AutoExposureMethod = true;
	PP.AutoExposureMethod = AEM_Histogram;
	PP.bOverride_AutoExposureMinBrightness = true;
	PP.AutoExposureMinBrightness = 0.3f;     // EV100
	PP.bOverride_AutoExposureMaxBrightness = true;
	PP.AutoExposureMaxBrightness = 4.0f;
	PP.bOverride_AutoExposureSpeedUp = true;
	PP.AutoExposureSpeedUp = 2.f;
	PP.bOverride_AutoExposureSpeedDown = true;
	PP.AutoExposureSpeedDown = 1.f;
}

void AWmSky::BuildDome()
{
	UMaterialInterface* M = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Wm/M_WmSky.M_WmSky"));
	if (Dome || !M)
	{
		return;
	}
	DomeMat = UMaterialInstanceDynamic::Create(M, this);
	Dome = NewObject<UStaticMeshComponent>(this);
	Dome->SetStaticMesh(WmBuild::Mesh(TEXT("Sphere")));
	Dome->SetMaterial(0, DomeMat);
	Dome->SetupAttachment(RootComponent);
	Dome->SetRelativeScale3D(FVector(10000.f));   // 5 km all round
	Dome->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Dome->SetCastShadow(false);
	Dome->RegisterComponent();
}

void AWmSky::SetTime(float Minutes, bool bRain)
{
	// Sun rises around 06:00 and sets around 20:00; it peaks at 13:00, 62 degrees up.
	const float DayFrac = (FMath::Fmod(Minutes, 1440.f) - 360.f) / 840.f;
	const float Elev = FMath::Sin(DayFrac * PI) * 62.f;            // below zero at night
	const float Yaw = FMath::Lerp(-100.f, 100.f, DayFrac);         // east to west across the south
	Sun->SetWorldRotation(FRotator(-Elev, Yaw, 0.f));

	const float Day = FMath::Clamp((Elev + 4.f) / 14.f, 0.f, 1.f);
	// The sun stays on below the horizon so the sky turns to dusk and night by itself.
	Sun->SetIntensity((bRain ? 3.f : 9.f) * FMath::Max(Day, 0.02f));

	// The moon rides opposite the sun.
	Moon->SetWorldRotation(FRotator(-FMath::Max(Elev * -0.8f, 12.f), Yaw + 180.f, 0.f));
	Moon->SetIntensity(0.4f * (1.f - Day));

	SkyLight->SetIntensity(FMath::Lerp(0.35f, bRain ? 0.7f : 1.f, Day));
	Fog->SetFogDensity(bRain ? 0.03f : 0.008f);

	if (Wm::Handheld())
	{
		// no Lumen on the handheld: the sky light alone fills the shade, so it's stronger,
		// and a faint blue glow in the sky keeps the farm readable after dark
		// (it starts while the sun is still low, or dusk would be darker than midnight)
		const float Bright = FMath::Clamp((Elev - 4.f) / 14.f, 0.f, 1.f);
		BuildDome();
		SkyLight->SetIntensity(FMath::Lerp(1.6f, bRain ? 1.f : 1.25f, Bright));
		if (DomeMat)
		{
			DomeMat->SetVectorParameterValue(TEXT("Night"), FLinearColor(0.16f, 0.23f, 0.38f) * (1.f - Bright));
		}
	}
}
