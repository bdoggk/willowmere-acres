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
class AWmTractor;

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
	bool bNearBench = false;
	/** The woodlot tree in front of you, with the axe out, or -1. */
	int32 TargetTree = -1;
	bool bNearTractor = false;
	/** The yard station you are standing at ("hen", "cow", "pig", "sheep"), or empty. */
	FString Station;
	/** Standing where you can cast into the pond. */
	bool bNearPond = false;
	/** The rod is out (shown while fishing). */
	bool bRodOut = false;

	// ---- tractor ----
	/** The tractor the farmer is sitting in, or null when on foot. */
	UPROPERTY() TObjectPtr<AWmTractor> Driving;
	void EnterTractor(AWmTractor* T);
	/** Climb out beside the tractor. Returns false if it is still moving too fast. */
	bool ExitTractor();
	void SelectImplement(int32 Index);
	/** A spot on the ground beside the tractor's door, for climbing out (and for saving). */
	FVector BesideTractor() const;
	/** Steady drive input used by the screenshot mode (zero = use the player's input). */
	FVector2D AutoDrive = FVector2D::ZeroVector;

	// ---- market menu ----
	bool bMenu = false;
	/** The open menu is the workbench's, not Rosa's market. */
	bool bBuildMenu = false;
	TArray<FWmMenuRow> MenuRows() const;
	void OpenBuild();
	int32 MenuIndex = 0;
	int32 BuyQtyIndex = 2;   // into Wm::BuySizes()
	int32 BuyQty() const;
	void OpenMarket();
	void CloseMenu();
	/** Move the selection up (-1) or down (+1), skipping headings and greyed-out rows. */
	void MenuStep(int32 Dir);
	void MenuConfirm();
	// ---- skills journal ----
	bool bJournal = false;
	int32 JournalBranch = 0;
	FString JournalSel;          // selected skill key
	void OpenJournal();
	void CloseJournal();
	/** Move the selection through the branch's tree, by grid direction. */
	void JournalMove(int32 DX, int32 DY);
	void JournalTab(int32 Dir);
	void JournalLearn();

	/** True after a gamepad button or stick was used last, so the HUD shows pad buttons. */
	bool bPad = false;

	void SetView(const FVector& Pos, float Yaw, float Pitch);
	void SelectTool(EWmTool NewTool);
	void UseTool();

private:
	void BuildInput();
	void UpdateTarget();
	void UpdateToolModel();
	void UpdateFishing(class AWmGameMode* G);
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
	void OnTool5();
	void OnTool6();
	void OnJournal();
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
	FVector2D DriveInput = FVector2D::ZeroVector;
	float LastTractorYaw = 0.f;
	float NavCooldown = 0.f;
	bool bJog = false;
	double QuitArmedUntil = 0.0;
	float Swing = 0.f;
};
