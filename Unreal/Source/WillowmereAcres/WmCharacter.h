#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "WmTypes.h"
#include "WmCharacter.generated.h"

class UCameraComponent;
class UInputAction;
class UInputMappingContext;
class UStaticMeshComponent;
struct FInputActionValue;
class AWmGameMode;

/** The farmer, seen in first person. Input actions are built in code for keyboard, mouse and Xbox-style pads. */
UCLASS()
class AWmCharacter : public ACharacter
{
	GENERATED_BODY()

public:
	AWmCharacter();

	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;
	virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;
	virtual void NotifyControllerChanged() override;

	EWmTool Tool = EWmTool::Hoe;
	/** Field cell the player is looking at, or -1. */
	int32 TargetCell = -1;
	/** One-line hint for the HUD: what pressing Use or Interact will do. */
	FString Prompt;
	bool bNearDoor = false;
	bool bNearStand = false;

	// ---- market menu ----
	bool bMenu = false;
	int32 MenuIndex = 0;
	int32 BuyQtyIndex = 2;   // into Wm::BuySizes()
	int32 BuyQty() const;
	void OpenMarket();
	void CloseMenu();
	/** Move the selection up (-1) or down (+1), skipping headings and greyed-out rows. */
	void MenuStep(int32 Dir);
	void MenuConfirm();
	/** True after a gamepad button or stick was used last, so the HUD shows pad buttons. */
	bool bPad = false;

	void SetView(const FVector& Pos, float Yaw, float Pitch);
	void SelectTool(EWmTool NewTool);
	void UseTool();

private:
	void BuildInput();
	void UpdateTarget();
	void UpdateToolModel();
	AWmGameMode* Game() const;

	void OnMove(const FInputActionValue& V);
	void OnMovePad(const FInputActionValue& V);
	void OnLook(const FInputActionValue& V);
	void OnLookPad(const FInputActionValue& V);
	void OnUse();
	void OnInteract();
	void OnJogStart();
	void OnJogStop();
	void OnJogToggle();
	void OnNextSeed();
	void OnNextTool();
	void OnPrevTool();
	void OnTool1();
	void OnTool2();
	void OnTool3();
	void OnTool4();
	void OnSave();
	void OnLoad();
	void OnQuit();
	void OnBack();
	void OnMenuNav(const FInputActionValue& V);

	UPROPERTY() TObjectPtr<UCameraComponent> Camera;
	UPROPERTY() TObjectPtr<USceneComponent> ToolRoot;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> ToolHandle;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> ToolHead;

	UPROPERTY() TObjectPtr<UInputMappingContext> Context;
	UPROPERTY() TMap<FName, TObjectPtr<UInputAction>> Actions;

	FVector2D PadLook = FVector2D::ZeroVector;
	FVector2D NavInput = FVector2D::ZeroVector;
	float NavCooldown = 0.f;
	bool bJog = false;
	double QuitArmedUntil = 0.0;
	float Swing = 0.f;
};
