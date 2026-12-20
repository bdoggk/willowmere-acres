#include "WmHUD.h"

#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
#include "WmCharacter.h"
#include "WmGameMode.h"
#include "WmTractor.h"

namespace
{
	const FLinearColor Cream(1.f, 0.95f, 0.85f);
	const FLinearColor Gold(1.f, 0.85f, 0.4f);
	const FLinearColor Dim(0.8f, 0.8f, 0.78f);
}

void AWmHUD::Panel(float X, float Y, float W, float H, float Alpha)
{
	DrawRect(FLinearColor(0.05f, 0.04f, 0.03f, Alpha), X, Y, W, H);
}

void AWmHUD::Text(const FString& S, float X, float Y, float Scale, const FLinearColor& Color, bool bCentre)
{
	UFont* Font = GEngine->GetLargeFont();
	float W = 0.f, H = 0.f;
	if (bCentre)
	{
		GetTextSize(S, W, H, Font, Scale * TextUI);
	}
	// soft shadow so text reads on bright sky and snow
	DrawText(S, FLinearColor(0, 0, 0, 0.6f), X - W * 0.5f + 1.5f * UI, Y + 1.5f * UI, Font, Scale * TextUI);
	DrawText(S, Color, X - W * 0.5f, Y, Font, Scale * TextUI);
}

void AWmHUD::DrawHUD()
{
	Super::DrawHUD();
	AWmGameMode* G = GetWorld()->GetAuthGameMode<AWmGameMode>();
	AWmCharacter* P = Cast<AWmCharacter>(GetOwningPawn());
	if (!G || !Canvas)
	{
		return;
	}
	UI = Canvas->ClipY / 1080.f;
	TextUI = UI * (Wm::Handheld() ? 1.6f : 1.35f);   // bigger still on the handheld's 6-inch screen   // the engine font is small: draw text a bit larger than the boxes
	const float CX = Canvas->ClipX * 0.5f;
	const float CY = Canvas->ClipY * 0.5f;

	// ---- day, time, money, level (top left)
	Panel(20 * UI, 20 * UI, 330 * UI, 168 * UI);
	Text(FString::Printf(TEXT("Day %d  -  %s"), G->Day, *G->SeasonName()), 36 * UI, 30 * UI, 1.0f, Cream);
	Text(FString::Printf(TEXT("%s   %s"), *Wm::ClockText(G->Time), G->bRain ? TEXT("Rain") : TEXT("Fair")), 36 * UI, 66 * UI, 1.0f, Cream);
	Text(Wm::MoneyText(G->Money), 36 * UI, 102 * UI, 1.0f, Gold);
	{
		const int32 Lv = G->Level();
		const double A = AWmGameMode::XpFor(Lv), B = AWmGameMode::XpFor(Lv + 1);
		const int32 Pts = G->SkillPoints();
		Text(Pts > 0 ? FString::Printf(TEXT("Level %d   %d point%s to spend"), Lv, Pts, Pts == 1 ? TEXT("") : TEXT("s")) : FString::Printf(TEXT("Level %d"), Lv),
			36 * UI, 138 * UI, 0.7f, Pts > 0 ? Gold : Dim);
		DrawRect(FLinearColor(0, 0, 0, 0.5f), 36 * UI, 168 * UI, 298 * UI, 8 * UI);
		DrawRect(FLinearColor(0.55f, 0.8f, 0.45f), 36 * UI, 168 * UI, 298 * UI * float(FMath::Clamp((G->Xp - A) / (B - A), 0.0, 1.0)), 8 * UI);
	}

	// ---- harvest store (under it)
	FString Store;
	for (const FString& K : G->CropOrder)
	{
		const int32 N = G->Inv.FindRef(K);
		if (N > 0)
		{
			Store += FString::Printf(TEXT("%s%s %d"), Store.IsEmpty() ? TEXT("") : TEXT("   "), *G->Crops[K].Name, N);
		}
	}
	if (const int32 Wood = G->Inv.FindRef(TEXT("wood")); Wood > 0)
	{
		Store += FString::Printf(TEXT("%sWood %d"), Store.IsEmpty() ? TEXT("") : TEXT("   "), Wood);
	}
	if (!Store.IsEmpty())
	{
		Text(TEXT("Store: ") + Store, 36 * UI, 198 * UI, 0.75f, Dim);
	}
	if (G->Order.IsSet())
	{
		const int32 Left = FMath::Max(0, G->Order.Due - G->Day);
		Text(FString::Printf(TEXT("Rosa's order: %d %s, %s  (have %d)"), G->Order.Qty, *G->ItemNames.FindRef(G->Order.Item).ToLower(),
			Left == 0 ? TEXT("due today") : *FString::Printf(TEXT("%d day%s left"), Left, Left == 1 ? TEXT("") : TEXT("s")), G->Inv.FindRef(G->Order.Item)),
			36 * UI, 228 * UI, 0.75f, Gold);
	}

	if (P)
	{
		// ---- crosshair and hint
		DrawRect(FLinearColor(1, 1, 1, 0.8f), CX - 2 * UI, CY - 2 * UI, 4 * UI, 4 * UI);
		if (!P->Prompt.IsEmpty())
		{
			Text(P->Prompt, CX, CY + 50 * UI, 0.85f, Cream, true);
		}

		// ---- tool bar (bottom centre)
		const float BW = 150 * UI, BH = 58 * UI, Gap = 10 * UI;
		const int32 NTools = P->Driving ? int32(EWmImplement::Count) : int32(EWmTool::Count);
		const float X0 = CX - (BW * NTools + Gap * (NTools - 1)) * 0.5f;
		const float Y0 = Canvas->ClipY - 110 * UI;
		for (int32 i = 0; i < NTools; ++i)
		{
			const bool bSel = P->Driving ? int32(P->Driving->Implement) == i : int32(P->Tool) == i;
			const float X = X0 + i * (BW + Gap);
			if (bSel)
			{
				DrawRect(Gold, X - 3 * UI, Y0 - 3 * UI, BW + 6 * UI, BH + 6 * UI);
			}
			Panel(X, Y0, BW, BH, bSel ? 0.8f : 0.5f);
			const FString Key = P->bPad ? TEXT("") : FString::Printf(TEXT("%d  "), i + 1);
			const bool bOwned = !P->Driving || G->ImplementOwned(EWmImplement(i));
			const FString Name = P->Driving ? Wm::ImplementName(EWmImplement(i)) : Wm::ToolName(EWmTool(i));
			Text(Key + Name, X + BW * 0.5f, Y0 + 14 * UI, 0.8f, bSel ? Gold : (bOwned ? Cream : FLinearColor(0.5f, 0.5f, 0.48f)), true);
		}
		const FWmCrop* Seed = G->Crops.Find(G->SelSeed);
		const FWmFert* Fert = G->FertDefs.Find(G->SelFert);
		if (P->Tool == EWmTool::Fert && !P->Driving && Fert)
		{
			Text(FString::Printf(TEXT("Fertilizer: %s  x%d   (%s next kind)"), *Fert->Name, G->Ferts.FindRef(G->SelFert), P->bPad ? TEXT("Y") : TEXT("Q")),
				CX, Y0 + BH + 12 * UI, 0.75f, Dim, true);
		}
		else if (Seed)
		{
			Text(FString::Printf(TEXT("Seeds: %s  x%d   (%s next seed)"), *Seed->Name, G->Seeds.FindRef(G->SelSeed), P->bPad ? TEXT("Y") : TEXT("Q")),
				CX, Y0 + BH + 12 * UI, 0.75f, Dim, true);
		}
		if (P->bPad)
		{
			Text(P->Driving ? TEXT("LB / RB change implement") : TEXT("LB / RB change tool"), CX, Y0 - 34 * UI, 0.7f, Dim, true);
		}

		// ---- tractor gauges (above the tool bar)
		if (P->Driving)
		{
			const AWmTractor* T = P->Driving;
			const float GW = 640 * UI;
			const float GX = CX - GW * 0.5f, GY = Y0 - 120 * UI;
			Panel(GX, GY, GW, 70 * UI, 0.55f);
			const FString Line = FString::Printf(TEXT("%d km/h     %s %s     Hopper %d / %d"),
				FMath::RoundToInt(FMath::Abs(T->Speed) * 3.6f), *Wm::ImplementName(T->Implement), T->bLowered ? TEXT("down") : TEXT("up"),
				G->HopperTotal(), G->HopperCap);
			Text(Line, CX, GY + 8 * UI, 0.8f, Cream, true);
			// fuel bar
			const float BX = GX + 20 * UI, BY = GY + 46 * UI, BWid = GW - 40 * UI;
			DrawRect(FLinearColor(0, 0, 0, 0.5f), BX, BY, BWid, 12 * UI);
			const FLinearColor FuelCol = G->Fuel < 15.f ? FLinearColor(0.85f, 0.25f, 0.2f) : FLinearColor(0.9f, 0.75f, 0.3f);
			DrawRect(FuelCol, BX, BY, BWid * FMath::Clamp(G->Fuel / 100.f, 0.f, 1.f), 12 * UI);
			Text(FString::Printf(TEXT("Fuel %d%%"), FMath::RoundToInt(G->Fuel)), BX, BY - 26 * UI, 0.6f, Dim);
		}
	}

	// ---- market menu (right side)
	if (P && P->bMenu)
	{
		const TArray<FWmMenuRow> Rows = P->MenuRows();
		// rows shrink to fit between the messages at the top and the tool bar
		const float W = 760 * UI;
		const float Room = Canvas->ClipY - 250 * UI;
		const float RowH = FMath::Min(40 * UI, Room / (Rows.Num() + 3));
		const float RowScale = RowH / (40 * UI);
		const float X = Canvas->ClipX - W - 40 * UI;
		const float H = (Rows.Num() + 3) * RowH;
		float Y = 90 * UI + FMath::Max(0.f, (Room - H) * 0.5f);
		Panel(X, Y, W, H, 0.78f);
		Text(P->bBuildMenu ? TEXT("Workbench") : TEXT("Rosa's Market"), X + 24 * UI, Y + 14 * UI, 1.1f, Gold);
		Text(P->bBuildMenu ? FString::Printf(TEXT("%d wood"), G->Inv.FindRef(TEXT("wood"))) : FString::Printf(TEXT("Day %d prices"), G->Day), X + W - 24 * UI - 150 * UI, Y + 20 * UI, 0.7f, Dim);
		Y += RowH * 1.5f;
		for (int32 i = 0; i < Rows.Num(); ++i)
		{
			const FWmMenuRow& R = Rows[i];
			const bool bSel = i == P->MenuIndex;
			if (bSel)
			{
				DrawRect(FLinearColor(1.f, 0.85f, 0.4f, 0.22f), X + 10 * UI, Y - 4 * UI, W - 20 * UI, RowH);
				DrawRect(Gold, X + 10 * UI, Y - 4 * UI, 4 * UI, RowH);
			}
			const FLinearColor C = R.bHeading ? Gold : (R.bEnabled ? Cream : FLinearColor(0.55f, 0.55f, 0.52f));
			Text(R.Label, X + (R.bHeading ? 24 : 40) * UI, Y + 3 * UI, (R.bHeading ? 0.75f : 0.8f) * RowScale, C);
			if (!R.Right.IsEmpty())
			{
				float TW = 0.f, TH = 0.f;
				GetTextSize(R.Right, TW, TH, GEngine->GetLargeFont(), 0.8f * RowScale * TextUI);
				Text(R.Right, X + W - 30 * UI - TW, Y + 3 * UI, 0.8f * RowScale, C);
			}
			Y += RowH;
		}
		const TCHAR* Keys = P->bBuildMenu
			? (P->bPad ? TEXT("D-pad / stick: choose    A: build    B: close") : TEXT("W / S: choose    Click, Space or Enter: build    E or Esc: close"))
			: P->bPad
			? TEXT("D-pad / stick: choose    left / right: amount    A: buy or sell    B: close")
			: TEXT("W / S: choose    A / D: amount    Click, Space or Enter: buy or sell    E or Esc: close");
		Text(Keys, X + 24 * UI, Y + 8 * UI, 0.62f, Dim);
	}

	if (P && P->bJournal)
	{
		DrawJournal(G, P);
	}

	// ---- controls reminder (bottom left)
	const TCHAR* Help = (P && P->bPad)
		? TEXT("Left stick move (click to jog)   Right stick look   A use   X interact   View journal   Start save / quit")
		: TEXT("WASD move   Shift jog   Mouse look   Click/Space use   E interact   K journal   F5 save   F9 load   Esc quit");
	Text(Help, 24 * UI, Canvas->ClipY - 36 * UI, 0.6f, Dim);

	// ---- messages (top centre)
	float TY = 30 * UI;
	for (const FWmToast& T : G->Toasts)
	{
		Panel(CX - 420 * UI, TY - 6 * UI, 840 * UI, 42 * UI, 0.5f);
		Text(T.Text, CX, TY, 0.85f, Cream, true);
		TY += 50 * UI;
	}

	// ---- sleep fade
	if (G->SleepFade > 0.f)
	{
		const float A = FMath::Clamp(G->SleepFade / 1.2f, 0.f, 1.f);
		DrawRect(FLinearColor(0.01f, 0.01f, 0.03f, A), 0, 0, Canvas->ClipX, Canvas->ClipY);
		Text(FString::Printf(TEXT("Day %d"), G->Day), CX, CY - 30 * UI, 1.6f, FLinearColor(1, 0.95f, 0.85f, A), true);
	}
}

float AWmHUD::Wrapped(const FString& S, float X, float Y, float W, float Scale, const FLinearColor& Color)
{
	UFont* Font = GEngine->GetLargeFont();
	TArray<FString> Words;
	S.ParseIntoArray(Words, TEXT(" "));
	FString Line;
	float Y0 = Y, LW = 0.f, LH = 0.f;
	for (const FString& Word : Words)
	{
		const FString Try = Line.IsEmpty() ? Word : Line + TEXT(" ") + Word;
		GetTextSize(Try, LW, LH, Font, Scale * TextUI);
		if (LW > W && !Line.IsEmpty())
		{
			DrawText(Line, Color, X, Y, Font, Scale * TextUI);
			Y += LH * 1.1f;
			Line = Word;
		}
		else
		{
			Line = Try;
		}
	}
	if (!Line.IsEmpty())
	{
		GetTextSize(Line, LW, LH, Font, Scale * TextUI);
		DrawText(Line, Color, X, Y, Font, Scale * TextUI);
		Y += LH * 1.1f;
	}
	return Y - Y0;
}

void AWmHUD::DrawJournal(AWmGameMode* G, AWmCharacter* P)
{
	const FLinearColor Ink(0.08f, 0.05f, 0.02f);
	const FLinearColor Paper(0.93f, 0.88f, 0.76f);
	const FLinearColor Faded(0.36f, 0.3f, 0.22f);
	const FLinearColor Green(0.35f, 0.55f, 0.25f);
	const float W = 1480 * UI, H = 860 * UI;
	const float X = (Canvas->ClipX - W) * 0.5f, Y = (Canvas->ClipY - H) * 0.5f;

	// a dimmed world behind an open notebook
	DrawRect(FLinearColor(0, 0, 0, 0.45f), 0, 0, Canvas->ClipX, Canvas->ClipY);
	DrawRect(FLinearColor(0.3f, 0.2f, 0.12f), X - 10 * UI, Y - 10 * UI, W + 20 * UI, H + 20 * UI);
	DrawRect(Paper, X, Y, W, H);
	DrawRect(FLinearColor(0.6f, 0.5f, 0.38f), X + W * 0.6f, Y + 20 * UI, 2 * UI, H - 40 * UI);   // the spine

	auto Ink1 = [&](const FString& S, float TX, float TY, float Scale, const FLinearColor& C, bool bCentre = false) {
		UFont* Font = GEngine->GetLargeFont();
		float TW = 0.f, TH = 0.f;
		if (bCentre)
		{
			GetTextSize(S, TW, TH, Font, Scale * TextUI);
		}
		DrawText(S, C, TX - TW * 0.5f, TY, Font, Scale * TextUI);
	};

	// ---- title, level and points
	const int32 Lv = G->Level();
	const double A = AWmGameMode::XpFor(Lv), B = AWmGameMode::XpFor(Lv + 1);
	Ink1(TEXT("Farm Journal"), X + 40 * UI, Y + 26 * UI, 1.3f, Ink);
	Ink1(FString::Printf(TEXT("Level %d     %d / %d XP     %d skill point%s"), Lv, int32(G->Xp - A), int32(B - A), G->SkillPoints(), G->SkillPoints() == 1 ? TEXT("") : TEXT("s")),
		X + 40 * UI, Y + 80 * UI, 0.85f, Faded);
	DrawRect(FLinearColor(0.75f, 0.68f, 0.55f), X + 40 * UI, Y + 120 * UI, 520 * UI, 8 * UI);
	DrawRect(Green, X + 40 * UI, Y + 120 * UI, 520 * UI * float(FMath::Clamp((G->Xp - A) / (B - A), 0.0, 1.0)), 8 * UI);

	// ---- branch tabs
	const float TabW = 205 * UI, TabY = Y + 150 * UI;
	for (int32 i = 0; i < G->Branches.Num(); ++i)
	{
		const bool bSel = i == P->JournalBranch;
		const float TX = X + 40 * UI + i * (TabW + 8 * UI);
		DrawRect(bSel ? FLinearColor(0.42f, 0.3f, 0.18f) : FLinearColor(0.82f, 0.75f, 0.62f), TX, TabY, TabW, 44 * UI);
		Ink1(G->Branches[i].Value, TX + TabW * 0.5f, TabY + 7 * UI, 0.8f, bSel ? Paper : Ink, true);
	}

	// ---- the branch's tree: 3 columns, 4 rows, lines from each skill to the one it needs
	const FString Branch = G->Branches.IsValidIndex(P->JournalBranch) ? G->Branches[P->JournalBranch].Key : FString();
	const TArray<FString> List = G->BranchSkills(Branch);
	const float GX = X + 50 * UI, GY = TabY + 80 * UI;
	const float NW = 250 * UI, NH = 104 * UI, ColStep = 290 * UI, RowStep = 140 * UI;
	auto NodePos = [&](const FWmSkill& S) { return FVector2D(GX + S.Col * ColStep, GY + S.Row * RowStep); };
	for (const FString& K : List)
	{
		const FWmSkill& S = G->SkillDefs[K];
		if (const FWmSkill* R = G->SkillDefs.Find(S.Req))
		{
			const FVector2D From = NodePos(*R) + FVector2D(NW * 0.5f, NH);
			const FVector2D To = NodePos(S) + FVector2D(NW * 0.5f, 0.f);
			const FLinearColor LC = G->HasSkill(S.Req) ? FLinearColor(0.42f, 0.3f, 0.18f) : FLinearColor(0.72f, 0.65f, 0.52f);
			DrawLine(From.X, From.Y, From.X, (From.Y + To.Y) * 0.5f, LC, 3 * UI);
			DrawLine(From.X, (From.Y + To.Y) * 0.5f, To.X, (From.Y + To.Y) * 0.5f, LC, 3 * UI);
			DrawLine(To.X, (From.Y + To.Y) * 0.5f, To.X, To.Y, LC, 3 * UI);
		}
	}
	for (const FString& K : List)
	{
		const FWmSkill& S = G->SkillDefs[K];
		const FVector2D N = NodePos(S);
		const bool bHave = G->HasSkill(K);
		const bool bCan = G->SkillBlock(K).IsEmpty();
		const bool bSel = K == P->JournalSel;
		if (bSel)
		{
			DrawRect(FLinearColor(0.85f, 0.55f, 0.15f), N.X - 5 * UI, N.Y - 5 * UI, NW + 10 * UI, NH + 10 * UI);
		}
		const FLinearColor Fill = bHave ? FLinearColor(0.62f, 0.75f, 0.45f) : (bCan ? FLinearColor(0.98f, 0.92f, 0.7f) : FLinearColor(0.8f, 0.74f, 0.63f));
		DrawRect(FLinearColor(0.42f, 0.3f, 0.18f), N.X, N.Y, NW, NH);
		DrawRect(Fill, N.X + 3 * UI, N.Y + 3 * UI, NW - 6 * UI, NH - 6 * UI);
		Ink1(S.Name, N.X + NW * 0.5f, N.Y + 16 * UI, 0.82f, bHave || bCan ? Ink : Faded, true);
		Ink1(bHave ? TEXT("Learned") : (bCan ? TEXT("Ready to learn") : FString::Printf(TEXT("Level %d"), S.Lvl)), N.X + NW * 0.5f, N.Y + 60 * UI, 0.64f,
			bHave ? FLinearColor(0.2f, 0.38f, 0.12f) : (bCan ? FLinearColor(0.6f, 0.35f, 0.05f) : Faded), true);
	}

	// ---- the selected skill, on the right-hand page
	if (const FWmSkill* S = G->SkillDefs.Find(P->JournalSel))
	{
		const float PX = X + W * 0.6f + 40 * UI, PW = W * 0.4f - 80 * UI;
		float PY = Y + 60 * UI;
		Ink1(S->Name, PX, PY, 1.05f, Ink);
		PY += 64 * UI;
		Ink1(FString::Printf(TEXT("Needs level %d%s"), S->Lvl, S->Req.IsEmpty() ? TEXT("") : *(TEXT(" and ") + G->SkillDefs.FindRef(S->Req).Name)), PX, PY, 0.74f, Faded);
		PY += 50 * UI;
		PY += Wrapped(S->Desc, PX, PY, PW, 0.86f, Ink) + 20 * UI;
		const FString Note = G->SkillNote(S->Key);
		if (!Note.IsEmpty())
		{
			PY += Wrapped(Note, PX, PY, PW, 0.76f, FLinearColor(0.5f, 0.22f, 0.05f)) + 20 * UI;
		}
		if (!S->Flavor.IsEmpty())
		{
			PY += Wrapped(TEXT("\"") + S->Flavor + TEXT("\""), PX, PY, PW, 0.76f, Faded) + 28 * UI;
		}
		const FString Block = G->SkillBlock(S->Key);
		const FString Status = Block.IsEmpty() ? (P->bPad ? TEXT("Press A to learn") : TEXT("Click or press Space to learn")) : Block;
		DrawRect(Block.IsEmpty() ? FLinearColor(0.42f, 0.3f, 0.18f) : FLinearColor(0.82f, 0.75f, 0.62f), PX, PY, PW, 54 * UI);
		Ink1(Status, PX + PW * 0.5f, PY + 10 * UI, 0.8f, Block.IsEmpty() ? Paper : Ink, true);
	}

	const TCHAR* Keys = P->bPad
		? TEXT("D-pad / stick: choose    LB / RB: branch    A: learn    B or View: close")
		: TEXT("WASD / arrows: choose    1-4 or mouse wheel: branch    Click / Space: learn    K, Tab or Esc: close");
	Ink1(Keys, X + 40 * UI, Y + H - 50 * UI, 0.7f, Faded);
}
