#include "WmSky.h"

#include "Components/DirectionalLightComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Components/SkyAtmosphereComponent.h"
#include "Components/SkyLightComponent.h"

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

	Fog = CreateDefaultSubobject<UExponentialHeightFogComponent>(TEXT("Fog"));
	Fog->SetupAttachment(RootComponent);
	Fog->SetFogDensity(0.008f);
	Fog->SetFogHeightFalloff(0.2f);
}

void AWmSky::SetTime(float Minutes, bool bRain)
{
	// Sun rises around 06:00 and sets around 20:00; it peaks at 13:00, 62 degrees up.
	const float DayFrac = (FMath::Fmod(Minutes, 1440.f) - 360.f) / 840.f;
	const float Elev = FMath::Sin(DayFrac * PI) * 62.f;            // below zero at night
	const float Yaw = FMath::Lerp(-100.f, 100.f, DayFrac);         // east to west across the south
	Sun->SetWorldRotation(FRotator(-Elev, Yaw, 0.f));

	const float Day = FMath::Clamp((Elev + 4.f) / 14.f, 0.f, 1.f);
	Sun->SetIntensity((bRain ? 3.f : 9.f) * Day);
	Sun->SetVisibility(Day > 0.f);

	// The moon rides opposite the sun.
	Moon->SetWorldRotation(FRotator(-FMath::Max(Elev * -0.8f, 12.f), Yaw + 180.f, 0.f));
	Moon->SetIntensity(0.18f * (1.f - Day));
	Moon->SetVisibility(Day < 1.f);

	SkyLight->SetIntensity(FMath::Lerp(0.25f, bRain ? 0.7f : 1.f, Day));
	Fog->SetFogDensity(bRain ? 0.03f : 0.008f);
}
