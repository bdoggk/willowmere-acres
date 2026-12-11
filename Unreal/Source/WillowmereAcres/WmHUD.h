#pragma once

#include "CoreMinimal.h"
#include "GameFramework/HUD.h"
#include "WmHUD.generated.h"

/** Simple on-screen display: day, time, money, tools, hints and messages. */
UCLASS()
class AWmHUD : public AHUD
{
	GENERATED_BODY()

public:
	virtual void DrawHUD() override;

private:
	void Panel(float X, float Y, float W, float H, float Alpha = 0.45f);
	void Text(const FString& S, float X, float Y, float Scale, const FLinearColor& Color = FLinearColor::White, bool bCentre = false);
	float UI = 1.f;
	float TextUI = 1.f;
};
