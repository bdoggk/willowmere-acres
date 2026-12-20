#include "WmCharacter.h"

#include "Camera/CameraComponent.h"
#include "Components/CapsuleComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/LocalPlayer.h"
#include "EnhancedInputComponent.h"
#include "EnhancedInputSubsystems.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/PlayerController.h"
#include "InputAction.h"
#include "InputMappingContext.h"
#include "InputModifiers.h"
#include "Kismet/KismetSystemLibrary.h"
#include "WmBuild.h"
#include "WmLook.h"
#include "WmPond.h"
#include "WmField.h"
#include "WmGameMode.h"
#include "WmTractor.h"

namespace
{
	constexpr float WalkSpeed = 380.f;
	constexpr float JogSpeed = 700.f;
	constexpr float Reach = 480.f;       // how far you can work, in cm
	constexpr float MouseDegrees = 0.12f;
	constexpr float PadDegreesPerSec = 140.f;
}

AWmCharacter::AWmCharacter()
{
	PrimaryActorTick.bCanEverTick = true;

	GetCapsuleComponent()->InitCapsuleSize(34.f, 90.f);
	bUseControllerRotationYaw = true;
	bUseControllerRotationPitch = false;
	GetCharacterMovement()->MaxWalkSpeed = WalkSpeed;
	GetCharacterMovement()->bOrientRotationToMovement = false;
	GetCharacterMovement()->MaxStepHeight = 35.f;

	Camera = CreateDefaultSubobject<UCameraComponent>(TEXT("Camera"));
	Camera->SetupAttachment(GetCapsuleComponent());
	Camera->SetRelativeLocation(FVector(0.f, 0.f, 70.f));   // eyes about 1.6 m above the ground
	Camera->bUsePawnControlRotation = true;
	Camera->SetFieldOfView(80.f);

	ToolRoot = CreateDefaultSubobject<USceneComponent>(TEXT("ToolRoot"));
	ToolRoot->SetupAttachment(Camera);
	ToolRoot->SetRelativeLocation(FVector(48.f, 24.f, -30.f));

	ToolHandle = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("ToolHandle"));
	ToolHandle->SetupAttachment(ToolRoot);
	ToolHead = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("ToolHead"));
	ToolHead->SetupAttachment(ToolRoot);
	for (UStaticMeshComponent* C : {ToolHandle.Get(), ToolHead.Get()})
	{
		C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		C->SetCastShadow(false);
	}
}

AWmGameMode* AWmCharacter::Game() const
{
	return GetWorld() ? GetWorld()->GetAuthGameMode<AWmGameMode>() : nullptr;
}

/** Hints name the tool's number key, like "(1)": drop it for controller players. */
static FString HintText(FString H, bool bPad)
{
	for (int32 i = 1; bPad && i <= int32(EWmTool::Count); ++i)
	{
		H.ReplaceInline(*FString::Printf(TEXT(" (%d)"), i), TEXT(""));
	}
	return H;
}

void AWmCharacter::BeginPlay()
{
	Super::BeginPlay();
	bPad = Wm::Handheld();   // the handheld is played with its controls only
	UpdateToolModel();
}

// ---------------------------------------------------------------- input

void AWmCharacter::BuildInput()
{
	if (Context)
	{
		return;
	}
	Context = NewObject<UInputMappingContext>(this, TEXT("WmContext"));

	auto Action = [this](const TCHAR* Name, EInputActionValueType Type) {
		UInputAction* A = NewObject<UInputAction>(this, Name);
		A->ValueType = Type;
		Actions.Add(Name, A);
		return A;
	};
	auto Swizzle = [this]() { return NewObject<UInputModifierSwizzleAxis>(Context); };
	auto Negate = [this]() { return NewObject<UInputModifierNegate>(Context); };
	auto DeadZone = [this]() {
		UInputModifierDeadZone* D = NewObject<UInputModifierDeadZone>(Context);
		D->LowerThreshold = 0.18f;
		return D;
	};
	auto Map = [this](UInputAction* A, const FKey& Key, TArray<UInputModifier*> Mods = {}) {
		FEnhancedActionKeyMapping& M = Context->MapKey(A, Key);
		for (UInputModifier* Mod : Mods)
		{
			M.Modifiers.Add(Mod);
		}
	};

	UInputAction* Move = Action(TEXT("Move"), EInputActionValueType::Axis2D);
	Map(Move, EKeys::W, {Swizzle()});
	Map(Move, EKeys::S, {Swizzle(), Negate()});
	Map(Move, EKeys::D);
	Map(Move, EKeys::A, {Negate()});
	Map(Move, EKeys::Up, {Swizzle()});
	Map(Move, EKeys::Down, {Swizzle(), Negate()});
	Map(Move, EKeys::Right);
	Map(Move, EKeys::Left, {Negate()});

	Map(Action(TEXT("MovePad"), EInputActionValueType::Axis2D), EKeys::Gamepad_Left2D, {DeadZone()});
	Map(Action(TEXT("Look"), EInputActionValueType::Axis2D), EKeys::Mouse2D);
	Map(Action(TEXT("LookPad"), EInputActionValueType::Axis2D), EKeys::Gamepad_Right2D, {DeadZone()});

	UInputAction* Use = Action(TEXT("Use"), EInputActionValueType::Boolean);
	Map(Use, EKeys::LeftMouseButton);
	Map(Use, EKeys::SpaceBar);
	Map(Use, EKeys::Gamepad_FaceButton_Bottom);

	UInputAction* Interact = Action(TEXT("Interact"), EInputActionValueType::Boolean);
	Map(Interact, EKeys::E);
	Map(Interact, EKeys::Gamepad_FaceButton_Left);

	Map(Action(TEXT("Jog"), EInputActionValueType::Boolean), EKeys::LeftShift);
	Map(Action(TEXT("JogToggle"), EInputActionValueType::Boolean), EKeys::Gamepad_LeftThumbstick);

	UInputAction* NextSeed = Action(TEXT("NextSeed"), EInputActionValueType::Boolean);
	Map(NextSeed, EKeys::Q);
	Map(NextSeed, EKeys::Gamepad_FaceButton_Top);

	UInputAction* NextTool = Action(TEXT("NextTool"), EInputActionValueType::Boolean);
	Map(NextTool, EKeys::Gamepad_RightShoulder);
	Map(NextTool, EKeys::MouseScrollDown);
	UInputAction* PrevTool = Action(TEXT("PrevTool"), EInputActionValueType::Boolean);
	Map(PrevTool, EKeys::Gamepad_LeftShoulder);
	Map(PrevTool, EKeys::MouseScrollUp);

	Map(Action(TEXT("Tool1"), EInputActionValueType::Boolean), EKeys::One);
	Map(Action(TEXT("Tool2"), EInputActionValueType::Boolean), EKeys::Two);
	Map(Action(TEXT("Tool3"), EInputActionValueType::Boolean), EKeys::Three);
	Map(Action(TEXT("Tool4"), EInputActionValueType::Boolean), EKeys::Four);
	Map(Action(TEXT("Tool5"), EInputActionValueType::Boolean), EKeys::Five);
	Map(Action(TEXT("Tool6"), EInputActionValueType::Boolean), EKeys::Six);
	UInputAction* Journal = Action(TEXT("Journal"), EInputActionValueType::Boolean);
	Map(Journal, EKeys::K);
	Map(Journal, EKeys::Tab);
	Map(Journal, EKeys::Gamepad_Special_Left);

	UInputAction* Save = Action(TEXT("Save"), EInputActionValueType::Boolean);
	Map(Save, EKeys::F5);
	Map(Save, EKeys::Gamepad_Special_Right);
	Map(Action(TEXT("Load"), EInputActionValueType::Boolean), EKeys::F9);
	UInputAction* Quit = Action(TEXT("Quit"), EInputActionValueType::Boolean);
	Map(Quit, EKeys::Escape);
	// not Android_Back: Unreal sends it for the View button too, which would quit from the journal (see OnSave)
	UInputAction* Back = Action(TEXT("Back"), EInputActionValueType::Boolean);
	Map(Back, EKeys::Gamepad_FaceButton_Right);
	Map(Back, EKeys::BackSpace);
	// d-pad moves through menus (and does nothing while walking)
	UInputAction* Nav = Action(TEXT("MenuNav"), EInputActionValueType::Axis2D);
	Map(Nav, EKeys::Gamepad_DPad_Up, {Swizzle()});
	Map(Nav, EKeys::Gamepad_DPad_Down, {Swizzle(), Negate()});
	Map(Nav, EKeys::Gamepad_DPad_Right);
	Map(Nav, EKeys::Gamepad_DPad_Left, {Negate()});
	UInputAction* Confirm = Action(TEXT("MenuConfirm"), EInputActionValueType::Boolean);
	Map(Confirm, EKeys::Enter);
}

void AWmCharacter::NotifyControllerChanged()
{
	Super::NotifyControllerChanged();
	BuildInput();
	if (APlayerController* PC = Cast<APlayerController>(Controller))
	{
		if (UEnhancedInputLocalPlayerSubsystem* Sub = ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PC->GetLocalPlayer()))
		{
			Sub->AddMappingContext(Context, 0);
		}
		PC->SetInputMode(FInputModeGameOnly());
		PC->SetShowMouseCursor(false);
	}
}

void AWmCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
	Super::SetupPlayerInputComponent(PlayerInputComponent);
	BuildInput();
	UEnhancedInputComponent* In = Cast<UEnhancedInputComponent>(PlayerInputComponent);
	if (!In)
	{
		return;
	}
	auto A = [this](const TCHAR* Name) { return Actions.FindRef(Name).Get(); };
	In->BindAction(A(TEXT("Move")), ETriggerEvent::Triggered, this, &AWmCharacter::OnMove);
	In->BindAction(A(TEXT("MovePad")), ETriggerEvent::Triggered, this, &AWmCharacter::OnMovePad);
	In->BindAction(A(TEXT("Look")), ETriggerEvent::Triggered, this, &AWmCharacter::OnLook);
	In->BindAction(A(TEXT("LookPad")), ETriggerEvent::Triggered, this, &AWmCharacter::OnLookPad);
	In->BindAction(A(TEXT("LookPad")), ETriggerEvent::Completed, this, &AWmCharacter::OnLookPad);
	In->BindAction(A(TEXT("Use")), ETriggerEvent::Started, this, &AWmCharacter::OnUse);
	In->BindAction(A(TEXT("Interact")), ETriggerEvent::Started, this, &AWmCharacter::OnInteract);
	In->BindAction(A(TEXT("Jog")), ETriggerEvent::Started, this, &AWmCharacter::OnJogStart);
	In->BindAction(A(TEXT("Jog")), ETriggerEvent::Completed, this, &AWmCharacter::OnJogStop);
	In->BindAction(A(TEXT("JogToggle")), ETriggerEvent::Started, this, &AWmCharacter::OnJogToggle);
	In->BindAction(A(TEXT("NextSeed")), ETriggerEvent::Started, this, &AWmCharacter::OnNextSeed);
	In->BindAction(A(TEXT("NextTool")), ETriggerEvent::Started, this, &AWmCharacter::OnNextTool);
	In->BindAction(A(TEXT("PrevTool")), ETriggerEvent::Started, this, &AWmCharacter::OnPrevTool);
	In->BindAction(A(TEXT("Tool1")), ETriggerEvent::Started, this, &AWmCharacter::OnTool1);
	In->BindAction(A(TEXT("Tool2")), ETriggerEvent::Started, this, &AWmCharacter::OnTool2);
	In->BindAction(A(TEXT("Tool3")), ETriggerEvent::Started, this, &AWmCharacter::OnTool3);
	In->BindAction(A(TEXT("Tool4")), ETriggerEvent::Started, this, &AWmCharacter::OnTool4);
	In->BindAction(A(TEXT("Tool5")), ETriggerEvent::Started, this, &AWmCharacter::OnTool5);
	In->BindAction(A(TEXT("Tool6")), ETriggerEvent::Started, this, &AWmCharacter::OnTool6);
	In->BindAction(A(TEXT("Journal")), ETriggerEvent::Started, this, &AWmCharacter::OnJournal);
	In->BindAction(A(TEXT("Save")), ETriggerEvent::Started, this, &AWmCharacter::OnSave);
	In->BindAction(A(TEXT("Load")), ETriggerEvent::Started, this, &AWmCharacter::OnLoad);
	In->BindAction(A(TEXT("Quit")), ETriggerEvent::Started, this, &AWmCharacter::OnQuit);
	In->BindAction(A(TEXT("Back")), ETriggerEvent::Started, this, &AWmCharacter::OnBack);
	In->BindAction(A(TEXT("MenuNav")), ETriggerEvent::Triggered, this, &AWmCharacter::OnMenuNav);
	In->BindAction(A(TEXT("MenuConfirm")), ETriggerEvent::Started, this, &AWmCharacter::OnUse);
}

void AWmCharacter::OnMove(const FInputActionValue& V)
{
	bPad = Wm::Handheld();
	const FVector2D In = V.Get<FVector2D>().GetClampedToMaxSize(1.f);
	if (bMenu || bJournal)
	{
		NavInput = In;
		return;
	}
	if (Driving)
	{
		DriveInput = In;
		return;
	}
	const FRotator Yaw(0.f, GetControlRotation().Yaw, 0.f);
	AddMovementInput(FRotationMatrix(Yaw).GetUnitAxis(EAxis::X), In.Y);
	AddMovementInput(FRotationMatrix(Yaw).GetUnitAxis(EAxis::Y), In.X);
}

void AWmCharacter::OnMovePad(const FInputActionValue& V)
{
	bPad = true;
	const FVector2D In = V.Get<FVector2D>();
	if (bMenu || bJournal)
	{
		NavInput = In;
		return;
	}
	if (Driving)
	{
		DriveInput = In;
		return;
	}
	const FRotator Yaw(0.f, GetControlRotation().Yaw, 0.f);
	// Push the stick gently to walk slowly: movement input keeps the stick's size.
	AddMovementInput(FRotationMatrix(Yaw).GetUnitAxis(EAxis::X), In.Y);
	AddMovementInput(FRotationMatrix(Yaw).GetUnitAxis(EAxis::Y), In.X);
}

void AWmCharacter::OnLook(const FInputActionValue& V)
{
	const FVector2D In = V.Get<FVector2D>();
	if (!In.IsNearlyZero())
	{
		bPad = Wm::Handheld();
	}
	if (Controller && !bMenu)
	{
		FRotator R = Controller->GetControlRotation();
		R.Yaw += In.X * MouseDegrees;
		R.Pitch = FMath::Clamp(FRotator::NormalizeAxis(R.Pitch) + In.Y * MouseDegrees, -85.f, 85.f);
		Controller->SetControlRotation(R);
	}
}

void AWmCharacter::OnLookPad(const FInputActionValue& V)
{
	PadLook = V.Get<FVector2D>();
#if PLATFORM_ANDROID
	PadLook.Y = -PadLook.Y;   // measured on the AYN Thor: stick up arrives as -1 there (+1 on the PC)
#endif
	if (!PadLook.IsNearlyZero())
	{
		bPad = true;
	}
}

void AWmCharacter::OnUse()
{
	if (bJournal)
	{
		JournalLearn();
		return;
	}
	if (bMenu)
	{
		MenuConfirm();
		return;
	}
	if (Driving)
	{
		Driving->ToggleLowered();
		return;
	}
	if (AWmGameMode* G = Game(); G && G->FishState != AWmGameMode::EFish::None)
	{
		G->Say(G->Reel(), 3.f);
		return;
	}
	UseTool();
}

void AWmCharacter::OnMenuNav(const FInputActionValue& V)
{
	bPad = true;
	if (bMenu || bJournal)
	{
		NavInput = V.Get<FVector2D>();
	}
}

void AWmCharacter::OnBack()
{
	if (bJournal)
	{
		CloseJournal();
		return;
	}
	if (bMenu)
	{
		CloseMenu();
	}
}

// ---------------------------------------------------------------- market menu

int32 AWmCharacter::BuyQty() const
{
	return Wm::BuySizes()[FMath::Clamp(BuyQtyIndex, 0, Wm::BuySizes().Num() - 1)];
}

void AWmCharacter::OpenMarket()
{
	AWmGameMode* G = Game();
	if (!G)
	{
		return;
	}
	bMenu = true;
	bBuildMenu = false;
	MenuIndex = -1;
	MenuStep(1);
	G->Say(G->RosaGreeting(), 6.f);
}

TArray<FWmMenuRow> AWmCharacter::MenuRows() const
{
	const AWmGameMode* G = Game();
	if (!G)
	{
		return {};
	}
	return bBuildMenu ? G->BuildRows() : G->MarketRows(BuyQty());
}

void AWmCharacter::OpenBuild()
{
	bMenu = true;
	bBuildMenu = true;
	MenuIndex = -1;
	MenuStep(1);
}

void AWmCharacter::CloseMenu()
{
	bMenu = false;
	NavInput = FVector2D::ZeroVector;
}

void AWmCharacter::MenuStep(int32 Dir)
{
	AWmGameMode* G = Game();
	if (!G)
	{
		return;
	}
	const TArray<FWmMenuRow> Rows = MenuRows();
	const int32 N = Rows.Num();
	int32 i = MenuIndex;
	for (int32 Tries = 0; Tries < N; ++Tries)
	{
		i = (i + Dir + N) % N;
		if (Rows[i].bEnabled || (!Rows[i].bHeading && Rows[i].IsShopRow()))
		{
			MenuIndex = i;   // greyed-out seed rows stay selectable so you can see the price
			return;
		}
	}
}

void AWmCharacter::MenuConfirm()
{
	AWmGameMode* G = Game();
	if (!G)
	{
		return;
	}
	const TArray<FWmMenuRow> Rows = MenuRows();
	if (!Rows.IsValidIndex(MenuIndex))
	{
		return;
	}
	const FWmMenuRow Row = Rows[MenuIndex];
	if (Row.Kind == FWmMenuRow::Close)
	{
		CloseMenu();
		return;
	}
	const FString Msg = Row.Kind == FWmMenuRow::Build ? G->BuildProject(Row.Key) : G->MarketAct(Row, BuyQty());
	if (!Msg.IsEmpty())
	{
		G->Say(Msg, 3.f);
	}
	// Rows can disappear after selling; keep the cursor on something selectable.
	const TArray<FWmMenuRow> After = MenuRows();
	MenuIndex = FMath::Min(MenuIndex, After.Num() - 1);
	if (!After[MenuIndex].bEnabled && !After[MenuIndex].IsShopRow())
	{
		MenuStep(1);
	}
}

void AWmCharacter::OnInteract()
{
	AWmGameMode* G = Game();
	if (!G || G->SleepFade > 0.f)
	{
		return;
	}
	if (bJournal)
	{
		CloseJournal();
	}
	else if (bMenu)
	{
		CloseMenu();
	}
	else if (G->FishState != AWmGameMode::EFish::None)
	{
		G->Say(G->Reel(), 3.f);
	}
	else if (Driving)
	{
		if (!ExitTractor())
		{
			G->SayOnce(TEXT("stop_first"), TEXT("Slow down before you climb out."), 3.f);
		}
	}
	else if (bNearStand)
	{
		OpenMarket();
	}
	else if (bNearBench)
	{
		OpenBuild();
	}
	else if (bNearDoor)
	{
		G->Sleep();
	}
	else if (bNearPond)
	{
		const float Yaw = Controller ? Controller->GetControlRotation().Yaw : GetActorRotation().Yaw;
		const FString Msg = G->StartFishing(GetActorLocation(), Yaw);
		if (!Msg.IsEmpty())
		{
			Swing = 1.f;
			G->Say(Msg, 2.5f);
		}
	}
	else if (!Station.IsEmpty())
	{
		const FString Msg = G->Chore(Station);
		if (!Msg.IsEmpty())
		{
			G->Say(Msg, 3.f);
		}
	}
	else if (bNearTractor && G->Tractor)
	{
		EnterTractor(G->Tractor);
	}
}

void AWmCharacter::OnJogStart()
{
	bJog = true;
	GetCharacterMovement()->MaxWalkSpeed = JogSpeed;
}

void AWmCharacter::OnJogStop()
{
	bJog = false;
	GetCharacterMovement()->MaxWalkSpeed = WalkSpeed;
}

void AWmCharacter::OnJogToggle()
{
	bJog ? OnJogStop() : OnJogStart();
}

void AWmCharacter::OnNextSeed()
{
	AWmGameMode* G = Game();
	if (!G || bJournal)
	{
		return;
	}
	if (Tool == EWmTool::Fert && !Driving)
	{
		G->NextFert();
		const FWmFert* F = G->FertDefs.Find(G->SelFert);
		G->Say(F ? FString::Printf(TEXT("%s: %s"), *F->Name, *F->Desc) : FString(), 3.f);
		return;
	}
	G->NextSeed();
	SelectTool(EWmTool::Seeds);
}

void AWmCharacter::OnNextTool()
{
	if (bJournal)
	{
		JournalTab(1);
		return;
	}
	if (Driving)
	{
		AWmGameMode* G = Game();
		int32 I = int32(Driving->Implement);
		for (int32 n = 0; n < int32(EWmImplement::Count); ++n)
		{
			I = (I + 1) % int32(EWmImplement::Count);
			if (G && G->ImplementOwned(EWmImplement(I)))
			{
				break;
			}
		}
		SelectImplement(I);
		return;
	}
	SelectTool(EWmTool((uint8(Tool) + 1) % uint8(EWmTool::Count)));
}

void AWmCharacter::OnPrevTool()
{
	if (bJournal)
	{
		JournalTab(-1);
		return;
	}
	if (Driving)
	{
		AWmGameMode* G = Game();
		const int32 N = int32(EWmImplement::Count);
		int32 I = int32(Driving->Implement);
		for (int32 n = 0; n < N; ++n)
		{
			I = (I + N - 1) % N;
			if (G && G->ImplementOwned(EWmImplement(I)))
			{
				break;
			}
		}
		SelectImplement(I);
		return;
	}
	SelectTool(EWmTool((uint8(Tool) + uint8(EWmTool::Count) - 1) % uint8(EWmTool::Count)));
}

void AWmCharacter::OnTool1() { bJournal ? JournalTab(0 - JournalBranch) : (Driving ? SelectImplement(0) : SelectTool(EWmTool::Hoe)); }
void AWmCharacter::OnTool2() { bJournal ? JournalTab(1 - JournalBranch) : (Driving ? SelectImplement(1) : SelectTool(EWmTool::Seeds)); }
void AWmCharacter::OnTool3() { bJournal ? JournalTab(2 - JournalBranch) : (Driving ? SelectImplement(2) : SelectTool(EWmTool::Can)); }
void AWmCharacter::OnTool4() { bJournal ? JournalTab(3 - JournalBranch) : (Driving ? SelectImplement(3) : SelectTool(EWmTool::Hand)); }
void AWmCharacter::OnTool6()
{
	if (!bJournal && !Driving)
	{
		SelectTool(EWmTool::Axe);
	}
}

void AWmCharacter::OnTool5()
{
	if (!bJournal && !Driving)
	{
		SelectTool(EWmTool::Fert);
	}
}

// ---------------------------------------------------------------- skills journal

void AWmCharacter::OnJournal()
{
	bJournal ? CloseJournal() : OpenJournal();
}

void AWmCharacter::OpenJournal()
{
	AWmGameMode* G = Game();
	if (!G || G->Branches.IsEmpty())
	{
		return;
	}
	if (bMenu)
	{
		CloseMenu();
	}
	bJournal = true;
	G->bJournalOpen = true;
	NavInput = FVector2D::ZeroVector;
	JournalTab(0);
}

void AWmCharacter::CloseJournal()
{
	bJournal = false;
	NavInput = FVector2D::ZeroVector;
	if (AWmGameMode* G = Game())
	{
		G->bJournalOpen = false;
	}
}

void AWmCharacter::JournalTab(int32 Dir)
{
	AWmGameMode* G = Game();
	if (!G || G->Branches.IsEmpty())
	{
		return;
	}
	const int32 N = G->Branches.Num();
	const int32 Old = JournalBranch;
	JournalBranch = ((JournalBranch + Dir) % N + N) % N;
	const TArray<FString> List = G->BranchSkills(G->Branches[JournalBranch].Key);
	if (JournalBranch != Old || !List.Contains(JournalSel))
	{
		// start on the first skill you can learn, else the first one
		JournalSel = List.IsEmpty() ? FString() : List[0];
		for (const FString& K : List)
		{
			if (G->SkillBlock(K).IsEmpty())
			{
				JournalSel = K;
				break;
			}
		}
	}
}

void AWmCharacter::JournalMove(int32 DX, int32 DY)
{
	AWmGameMode* G = Game();
	const FWmSkill* Cur = G ? G->SkillDefs.Find(JournalSel) : nullptr;
	if (!Cur)
	{
		return;
	}
	// The nearest skill that way: straight lines first, then diagonals.
	FString Best;
	int32 BestScore = MAX_int32;
	for (const FString& K : G->BranchSkills(Cur->Branch))
	{
		const FWmSkill& S = G->SkillDefs[K];
		const int32 Dx = S.Col - Cur->Col, Dy = S.Row - Cur->Row;
		const int32 Along = DX != 0 ? Dx * DX : Dy * DY;
		const int32 Across = DX != 0 ? FMath::Abs(Dy) : FMath::Abs(Dx);
		if (Along <= 0)
		{
			continue;
		}
		const int32 Score = Along + Across * 3;
		if (Score < BestScore)
		{
			BestScore = Score;
			Best = K;
		}
	}
	if (!Best.IsEmpty())
	{
		JournalSel = Best;
	}
	else if (DX != 0)
	{
		JournalTab(DX);   // past the edge: the next branch
	}
}

void AWmCharacter::JournalLearn()
{
	AWmGameMode* G = Game();
	if (!G || JournalSel.IsEmpty())
	{
		return;
	}
	const FString Block = G->SkillBlock(JournalSel);
	G->Say(Block.IsEmpty() ? G->LearnSkill(JournalSel) : Block, 4.f);
}

// ---------------------------------------------------------------- tractor

void AWmCharacter::SelectImplement(int32 Index)
{
	AWmGameMode* G = Game();
	if (!Driving || !G)
	{
		return;
	}
	const EWmImplement I = EWmImplement(FMath::Clamp(Index, 0, int32(EWmImplement::Count) - 1));
	if (!G->ImplementOwned(I))
	{
		G->SayOnce(TEXT("no_sprayer"), TEXT("You don't own a water sprayer yet. Rosa sells one."), 4.f);
		return;
	}
	if (I != Driving->Implement)
	{
		Driving->SetImplement(I);
	}
}

void AWmCharacter::EnterTractor(AWmTractor* T)
{
	if (!T)
	{
		return;
	}
	Driving = T;
	SetActorEnableCollision(false);
	GetCharacterMovement()->DisableMovement();
	AttachToComponent(T->Seat(), FAttachmentTransformRules::SnapToTargetNotIncludingScale);
	LastTractorYaw = T->GetActorRotation().Yaw;
	if (Controller)
	{
		Controller->SetControlRotation(FRotator(-12.f, LastTractorYaw, 0.f));
	}
	UpdateToolModel();
	if (AWmGameMode* G = Game())
	{
		G->SayOnce(TEXT("tractor_help"), bPad
			? TEXT("Left stick drives. A lowers or raises the implement, LB / RB pick one, X gets out.")
			: TEXT("W / S drive, A / D steer. Click lowers or raises the implement, 1-4 pick one, E gets out."), 60.f);
	}
}

FVector AWmCharacter::BesideTractor() const
{
	if (!Driving)
	{
		return GetActorLocation();
	}
	const FVector Side = -Driving->GetActorRightVector() * 230.f;   // the driver's left
	FVector P = Driving->GetActorLocation() + Side;
	P.Z = 100.f;
	return P;
}

bool AWmCharacter::ExitTractor()
{
	if (!Driving || FMath::Abs(Driving->Speed) > 1.5f)
	{
		return false;
	}
	const FVector Out = BesideTractor();
	Driving->Speed = 0.f;
	Driving = nullptr;
	DetachFromActor(FDetachmentTransformRules::KeepWorldTransform);
	SetActorRotation(FRotator(0.f, GetControlRotation().Yaw, 0.f));
	SetActorLocation(Out, false, nullptr, ETeleportType::TeleportPhysics);
	SetActorEnableCollision(true);
	GetCharacterMovement()->SetMovementMode(MOVE_Walking);
	UpdateToolModel();
	return true;
}

void AWmCharacter::OnSave()
{
	if (AWmGameMode* G = Game())
	{
		// the handheld has no Esc: Start saves, and Start again quits
		const double Now = FPlatformTime::Seconds();
		const bool bSaved = G->SaveGame();
		if (Wm::Handheld() && bSaved)
		{
			if (Now < QuitArmedUntil)
			{
				UKismetSystemLibrary::QuitGame(this, Cast<APlayerController>(Controller), EQuitPreference::Quit, false);
				return;
			}
			QuitArmedUntil = Now + 3.0;
			G->Say(TEXT("Game saved. Press Start again to quit."), 3.f);
			return;
		}
		G->Say(bSaved ? TEXT("Game saved.") : TEXT("Could not save the game."), 2.f);
	}
}

void AWmCharacter::OnLoad()
{
	if (AWmGameMode* G = Game())
	{
		G->Say(G->LoadGame() ? TEXT("Save loaded.") : TEXT("No save to load yet."), 2.f);
	}
}

void AWmCharacter::OnQuit()
{
	if (bJournal)
	{
		CloseJournal();
		return;
	}
	if (bMenu)
	{
		CloseMenu();
		return;
	}
	AWmGameMode* G = Game();
	const double Now = FPlatformTime::Seconds();
	if (Now < QuitArmedUntil)
	{
		if (G)
		{
			G->SaveGame();
		}
		UKismetSystemLibrary::QuitGame(this, Cast<APlayerController>(Controller), EQuitPreference::Quit, false);
		return;
	}
	QuitArmedUntil = Now + 3.0;
	if (G)
	{
		G->Say(TEXT("Press Esc again to save and quit."), 3.f);
	}
}

// ---------------------------------------------------------------- tools

void AWmCharacter::SelectTool(EWmTool NewTool)
{
	Tool = NewTool;
	UpdateToolModel();
}

void AWmCharacter::UseTool()
{
	AWmGameMode* G = Game();
	if (!G || G->SleepFade > 0.f || bMenu)
	{
		return;
	}
	Swing = 1.f;
	if (Tool == EWmTool::Axe)
	{
		if (TargetTree >= 0)
		{
			const FString Msg = G->Chop(TargetTree);
			if (!Msg.IsEmpty())
			{
				G->Say(Msg, 4.f);
			}
		}
		else
		{
			G->SayOnce(TEXT("axe_where"), TEXT("Chop trees in the woodlot, north-west of the house beside the animal yard."), 20.f);
		}
		return;
	}
	if (TargetCell < 0)
	{
		return;
	}
	const FString Msg = G->Act(TargetCell, Tool);
	if (!Msg.IsEmpty())
	{
		G->Say(Msg, 2.5f);
	}
}

void AWmCharacter::UpdateToolModel()
{
	ToolHandle->SetVisibility(false);
	ToolHead->SetVisibility(false);
	if (Driving)
	{
		return;
	}
	const FLinearColor Wood = WmBuild::Hex(TEXT("8a6a45"));
	// Shapes in the hand, covered with scanned wood, steel or cloth when installed.
	auto Set = [](UStaticMeshComponent* C, const TCHAR* MeshName, const FVector& Size, const FVector& Pos, const FRotator& Rot, const FLinearColor& Col,
				   const TCHAR* Surf = nullptr, float Tile = 0.3f, const FLinearColor& Tint = FLinearColor::White) {
		C->SetStaticMesh(WmBuild::Mesh(MeshName));
		C->SetMaterial(0, WmBuild::Mat(Col));
		if (Surf)
		{
			WmLook::Skin(C, Surf, Tile, Tint, 1.f, true);
		}
		C->SetRelativeScale3D(Size);
		C->SetRelativeLocation(Pos * 100.f);
		C->SetRelativeRotation(Rot);
		C->SetVisibility(true);
	};
	switch (Tool)
	{
	case EWmTool::Hoe:
		Set(ToolHandle, TEXT("Cylinder"), FVector(0.028f, 0.028f, 0.75f), FVector(0.f, 0.f, 0.05f), FRotator(-35.f, 0.f, 0.f), Wood,
			TEXT("Painted_Planks"), 0.25f, FLinearColor(0.75f, 0.6f, 0.45f));
		Set(ToolHead, TEXT("Cube"), FVector(0.11f, 0.15f, 0.012f), FVector(0.25f, 0.f, 0.36f), FRotator(-100.f, 0.f, 0.f), WmBuild::Hex(TEXT("7d8288")),
			TEXT("Rusty_Metal_Sheet"), 0.2f, FLinearColor(0.8f, 0.8f, 0.8f));
		break;
	case EWmTool::Seeds:
		Set(ToolHead, TEXT("Sphere"), FVector(0.2f, 0.18f, 0.22f), FVector(0.f, 0.f, 0.f), FRotator::ZeroRotator, WmBuild::Hex(TEXT("cdb98a")),
			TEXT("Plain_Wool_Fabric"), 0.15f, FLinearColor(0.85f, 0.72f, 0.5f));
		Set(ToolHandle, TEXT("Cylinder"), FVector(0.08f, 0.08f, 0.05f), FVector(0.f, 0.f, 0.12f), FRotator::ZeroRotator, WmBuild::Hex(TEXT("a68c5c")),
			TEXT("Plain_Wool_Fabric"), 0.15f, FLinearColor(0.7f, 0.58f, 0.4f));
		break;
	case EWmTool::Can:
		Set(ToolHead, TEXT("Cylinder"), FVector(0.17f, 0.17f, 0.2f), FVector(0.f, 0.f, 0.f), FRotator::ZeroRotator, WmBuild::Hex(TEXT("4f8a78")),
			TEXT("Scratched_Painted_Metal"), 0.3f, WmBuild::Hex(TEXT("4f8a78")) * 1.3f);
		Set(ToolHandle, TEXT("Cylinder"), FVector(0.025f, 0.025f, 0.26f), FVector(0.12f, 0.f, 0.06f), FRotator(-55.f, 0.f, 0.f), WmBuild::Hex(TEXT("4f8a78")),
			TEXT("Scratched_Painted_Metal"), 0.3f, WmBuild::Hex(TEXT("4f8a78")) * 1.3f);
		break;
	case EWmTool::Axe:
		Set(ToolHandle, TEXT("Cylinder"), FVector(0.035f, 0.035f, 0.7f), FVector(0.f, 0.f, 0.05f), FRotator(-35.f, 0.f, 0.f), Wood,
			TEXT("Painted_Planks"), 0.25f, FLinearColor(0.75f, 0.6f, 0.45f));
		Set(ToolHead, TEXT("Cube"), FVector(0.14f, 0.022f, 0.09f), FVector(0.24f, 0.f, 0.31f), FRotator(-35.f, 0.f, 0.f), WmBuild::Hex(TEXT("6e7378")),
			TEXT("Rusty_Metal_Sheet"), 0.2f, FLinearColor(0.75f, 0.75f, 0.75f));
		break;
	case EWmTool::Fert:
		Set(ToolHead, TEXT("Cylinder"), FVector(0.2f, 0.16f, 0.26f), FVector(0.f, 0.f, 0.f), FRotator(0.f, 0.f, 8.f), WmBuild::Hex(TEXT("6b7a3a")),
			TEXT("Plain_Wool_Fabric"), 0.15f, FLinearColor(0.45f, 0.52f, 0.28f));
		Set(ToolHandle, TEXT("Cylinder"), FVector(0.12f, 0.1f, 0.05f), FVector(0.f, 0.f, 0.15f), FRotator::ZeroRotator, WmBuild::Hex(TEXT("4c5a28")),
			TEXT("Plain_Wool_Fabric"), 0.15f, FLinearColor(0.35f, 0.4f, 0.2f));
		break;
	default:
		break;
	}
}

void AWmCharacter::UpdateFishing(AWmGameMode* G)
{
	// No walking on water: off the jetty, the pond pushes you back to the bank.
	if (!Driving)
	{
		const FVector P = GetActorLocation();
		const FVector2D Off = FVector2D(P) - FVector2D(Wm::PondPos());
		const float Edge = Wm::PondR - 60.f;
		if (Off.Size() < Edge && !Wm::OnDock(P))
		{
			const FVector2D Out = Off.GetSafeNormal() * Edge;
			SetActorLocation(FVector(Wm::PondPos().X + Out.X, Wm::PondPos().Y + Out.Y, P.Z), false, nullptr, ETeleportType::TeleportPhysics);
		}
	}
	if (!G)
	{
		return;
	}
	const bool bFishing = G->FishState != AWmGameMode::EFish::None;
	// walk off and the line comes in
	if (bFishing && FVector::Dist2D(GetActorLocation(), G->FishFrom) > 300.f)
	{
		G->StopFishing();
		G->Say(TEXT("You pulled your line in."), 2.f);
	}
	const bool bNowFishing = G->FishState != AWmGameMode::EFish::None;
	if (bNowFishing != bRodOut)
	{
		bRodOut = bNowFishing;
		if (bRodOut)
		{
			// a long rod held out over the water
			ToolHead->SetVisibility(false);
			ToolHandle->SetStaticMesh(WmBuild::Mesh(TEXT("Cylinder")));
			ToolHandle->SetMaterial(0, WmBuild::Mat(WmBuild::Hex(TEXT("4a3626"))));
			WmLook::Skin(ToolHandle, TEXT("Painted_Planks"), 0.25f, FLinearColor(0.45f, 0.32f, 0.22f), 1.f, true);
			ToolHandle->SetRelativeScale3D(FVector(0.009f, 0.009f, 1.7f));
			ToolHandle->SetRelativeRotation(FRotator(-58.f, 0.f, 0.f));
			ToolHandle->SetRelativeLocation(FVector(55.f, 12.f, 25.f));
			ToolHandle->SetVisibility(true);
		}
		else
		{
			UpdateToolModel();
		}
	}
	if (bRodOut && G->Pond)
	{
		G->Pond->SetLine(ToolHandle->GetComponentTransform().TransformPosition(FVector(0.f, 0.f, 50.f)));
	}
}

void AWmCharacter::SetView(const FVector& Pos, float Yaw, float Pitch)
{
	SetActorLocation(Pos, false, nullptr, ETeleportType::TeleportPhysics);
	if (Controller)
	{
		Controller->SetControlRotation(FRotator(Pitch, Yaw, 0.f));
	}
}

void AWmCharacter::UpdateTarget()
{
	AWmGameMode* G = Game();
	TargetCell = -1;
	if (!G || !G->Field)
	{
		return;
	}
	const FVector From = Camera->GetComponentLocation();
	const FVector To = From + Camera->GetForwardVector() * Reach;
	FHitResult Hit;
	FCollisionQueryParams Params(TEXT("WmTarget"), false, this);
	if (GetWorld()->LineTraceSingleByChannel(Hit, From, To, ECC_Visibility, Params))
	{
		TargetCell = G->Field->IndexAt(Hit.ImpactPoint);
	}
	G->Field->SetHighlight(TargetCell);
}

void AWmCharacter::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);

	if (Controller && !PadLook.IsNearlyZero())
	{
		FRotator R = Controller->GetControlRotation();
		R.Yaw += PadLook.X * PadDegreesPerSec * DeltaSeconds;
		R.Pitch = FMath::Clamp(FRotator::NormalizeAxis(R.Pitch) + PadLook.Y * PadDegreesPerSec * 0.7f * DeltaSeconds, -85.f, 85.f);
		Controller->SetControlRotation(R);
	}

	if (bJournal)
	{
		NavCooldown -= DeltaSeconds;
		if (NavInput.Size() < 0.4f)
		{
			NavCooldown = 0.f;
		}
		else if (NavCooldown <= 0.f)
		{
			if (FMath::Abs(NavInput.Y) >= FMath::Abs(NavInput.X))
			{
				JournalMove(0, NavInput.Y > 0 ? -1 : 1);
			}
			else
			{
				JournalMove(NavInput.X > 0 ? 1 : -1, 0);
			}
			NavCooldown = 0.25f;
		}
		NavInput = FVector2D::ZeroVector;
	}

	if (bMenu)
	{
		NavCooldown -= DeltaSeconds;
		if (NavInput.Size() < 0.4f)
		{
			NavCooldown = 0.f;   // released: the next push moves at once
		}
		else if (NavCooldown <= 0.f)
		{
			if (FMath::Abs(NavInput.Y) >= FMath::Abs(NavInput.X))
			{
				MenuStep(NavInput.Y > 0 ? -1 : 1);
			}
			else
			{
				BuyQtyIndex = FMath::Clamp(BuyQtyIndex + (NavInput.X > 0 ? 1 : -1), 0, Wm::BuySizes().Num() - 1);
			}
			NavCooldown = 0.22f;
		}
		NavInput = FVector2D::ZeroVector;   // refreshed every frame while held
		// walk away and the menu closes
		if (FVector::Dist2D(GetActorLocation(), bBuildMenu ? Wm::WorkbenchPos() : Wm::StandFront()) > 400.f)
		{
			CloseMenu();
		}
	}

	if (Driving)
	{
		Driving->Drive(AutoDrive.IsZero() ? DriveInput : AutoDrive, DeltaSeconds);
		DriveInput = FVector2D::ZeroVector;   // refreshed every frame while held
		// turn the view with the tractor
		const float Yaw = Driving->GetActorRotation().Yaw;
		if (Controller)
		{
			FRotator R = Controller->GetControlRotation();
			R.Yaw += FRotator::NormalizeAxis(Yaw - LastTractorYaw);
			Controller->SetControlRotation(R);
		}
		LastTractorYaw = Yaw;
		TargetCell = -1;
		if (AWmGameMode* GM = Game(); GM && GM->Field)
		{
			GM->Field->SetHighlight(-1);
		}
	}
	else
	{
		UpdateTarget();
	}

	// A little swing of the held tool when it is used
	Swing = FMath::Max(0.f, Swing - DeltaSeconds * 4.f);
	ToolRoot->SetRelativeRotation(FRotator(-45.f * FMath::Sin(Swing * PI), 0.f, 0.f));

	AWmGameMode* G = Game();
	UpdateFishing(G);
	bNearDoor = FVector::Dist2D(GetActorLocation(), Wm::DoorPos()) < 300.f;
	bNearStand = !Driving && FVector::Dist2D(GetActorLocation(), Wm::StandFront()) < 260.f;
	bNearBench = !Driving && FVector::Dist2D(GetActorLocation(), Wm::WorkbenchPos()) < 260.f;
	TargetTree = (!Driving && Tool == EWmTool::Axe && G) ? G->TreeAt(GetActorLocation(), GetControlRotation().Vector()) : -1;
	bNearDoor = bNearDoor && !Driving;
	bNearTractor = !Driving && G && G->Tractor && FVector::Dist2D(GetActorLocation(), G->Tractor->GetActorLocation()) < 380.f;
	Station = (!Driving && G) ? G->StationAt(GetActorLocation()) : FString();
	bNearPond = !Driving && Wm::CanFishFrom(GetActorLocation());
	Prompt.Reset();
	if (!G)
	{
		return;
	}
	if (bMenu)
	{
		return;
	}
	if (Driving)
	{
		const FString Imp = Wm::ImplementName(Driving->Implement).ToLower();
		Prompt = FString::Printf(TEXT("%s  %s the %s     %s  Get out"), bPad ? TEXT("[A]") : TEXT("[Click]"),
			Driving->bLowered ? TEXT("Raise") : TEXT("Lower"), *Imp, bPad ? TEXT("[X]") : TEXT("[E]"));
	}
	else if (G->FishState == AWmGameMode::EFish::Bite)
	{
		Prompt = FString::Printf(TEXT("Bite!  %s  Reel in now!"), bPad ? TEXT("[X]") : TEXT("[E]"));
	}
	else if (G->FishState == AWmGameMode::EFish::Wait)
	{
		Prompt = FString::Printf(TEXT("Fishing...     %s  Reel in"), bPad ? TEXT("[X]") : TEXT("[E]"));
	}
	else if (bNearStand)
	{
		Prompt = FString::Printf(TEXT("%s  Trade with Rosa"), bPad ? TEXT("[X]") : TEXT("[E]"));
	}
	else if (bNearBench)
	{
		Prompt = FString::Printf(TEXT("%s  Build at the workbench  (%d wood)"), bPad ? TEXT("[X]") : TEXT("[E]"), G->Inv.FindRef(TEXT("wood")));
	}
	else if (TargetTree >= 0)
	{
		const int32 Left = Wm::ChopsPerTree - (G->Hits.IsValidIndex(TargetTree) ? G->Hits[TargetTree] : 0);
		Prompt = FString::Printf(TEXT("%s  Chop the tree  (%d more swing%s)"), bPad ? TEXT("[A]") : TEXT("[Click]"), Left, Left == 1 ? TEXT("") : TEXT("s"));
	}
	else if (bNearDoor)
	{
		Prompt = FString::Printf(TEXT("%s  Sleep until morning"), bPad ? TEXT("[X]") : TEXT("[E]"));
	}
	else if (bNearPond)
	{
		Prompt = FString::Printf(TEXT("%s  Fish in the pond"), bPad ? TEXT("[X]") : TEXT("[E]"));
	}
	else if (!Station.IsEmpty())
	{
		const FString H = G->ChoreHint(Station);
		Prompt = H.StartsWith(TEXT("i:")) ? HintText(H.Mid(2), bPad) : FString::Printf(TEXT("%s  %s"), bPad ? TEXT("[X]") : TEXT("[E]"), *H);
	}
	else if (TargetCell >= 0)
	{
		const FString H = G->Hint(TargetCell, Tool);
		if (H.StartsWith(TEXT("i:")))
		{
			Prompt = HintText(H.Mid(2), bPad);   // information only, nothing to press
		}
		else if (!H.IsEmpty())
		{
			Prompt = FString::Printf(TEXT("%s  %s"), bPad ? TEXT("[A]") : TEXT("[Click]"), *H);
		}
	}
}
