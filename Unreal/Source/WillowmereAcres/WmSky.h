#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "WmSky.generated.h"

class UDirectionalLightComponent;
class USkyAtmosphereComponent;
class USkyLightComponent;
class UExponentialHeightFogComponent;
class UPostProcessComponent;
class UVolumetricCloudComponent;

/** Sun, moon, sky and fog, driven by the time of day. */
UCLASS()
class AWmSky : public AActor
{
	GENERATED_BODY()

public:
	AWmSky();

	/** Minutes since midnight (can run past 1440 until 02:00). */
	void SetTime(float Minutes, bool bRain);

private:
	UPROPERTY() TObjectPtr<UDirectionalLightComponent> Sun;
	UPROPERTY() TObjectPtr<UDirectionalLightComponent> Moon;
	UPROPERTY() TObjectPtr<USkyAtmosphereComponent> Atmosphere;
	UPROPERTY() TObjectPtr<USkyLightComponent> SkyLight;
	UPROPERTY() TObjectPtr<UExponentialHeightFogComponent> Fog;
	UPROPERTY() TObjectPtr<UPostProcessComponent> Exposure;
	UPROPERTY() TObjectPtr<UVolumetricCloudComponent> Clouds;
};
