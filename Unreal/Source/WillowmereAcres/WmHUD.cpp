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
	TextUI = UI * 1.35f;   // the engine font is small: draw text a bit larger than the boxes
	const float CX = Canvas->ClipX * 0.5f;
	const float CY = Canvas->ClipY * 0.5f;

	// ---- day, time, money (top left)
	Panel(20 * UI, 20 * UI, 330 * UI, 128 * UI);
	Text(FString::Printf(TEXT("Day %d  -  %s"), G->Day, *G->SeasonName()), 36 * UI, 30 * UI, 1.0f, Cream);
	Text(FString::Printf(TEXT("%s   %s"), *Wm::ClockText(G->Time), G->bRain ? TEXT("Rain") : TEXT("Fair")), 36 * UI, 66 * UI, 1.0f, Cream);
	Text(Wm::MoneyText(G->Money), 36 * UI, 102 * UI, 1.0f, Gold);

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
	if (!Store.IsEmpty())
	{
		Text(TEXT("Store: ") + Store, 36 * UI, 160 * UI, 0.75f, Dim);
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
		const float X0 = CX - (BW * 4 + Gap * 3) * 0.5f;
		const float Y0 = Canvas->ClipY - 110 * UI;
		for (int32 i = 0; i < 4; ++i)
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
		if (Seed)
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
		const TArray<FWmMenuRow> Rows = G->MarketRows(P->BuyQty());
		const float W = 760 * UI, RowH = 40 * UI;
		const float X = Canvas->ClipX - W - 40 * UI;
		const float H = (Rows.Num() + 3) * RowH;
		float Y = FMath::Max(40 * UI, CY - H * 0.5f);
		Panel(X, Y, W, H, 0.78f);
		Text(TEXT("Rosa's Market"), X + 24 * UI, Y + 14 * UI, 1.1f, Gold);
		Text(FString::Printf(TEXT("Day %d prices"), G->Day), X + W - 24 * UI - 150 * UI, Y + 20 * UI, 0.7f, Dim);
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
			Text(R.Label, X + (R.bHeading ? 24 : 40) * UI, Y + 4 * UI, R.bHeading ? 0.75f : 0.8f, C);
			if (!R.Right.IsEmpty())
			{
				float TW = 0.f, TH = 0.f;
				GetTextSize(R.Right, TW, TH, GEngine->GetLargeFont(), 0.8f * TextUI);
				Text(R.Right, X + W - 30 * UI - TW, Y + 4 * UI, 0.8f, C);
			}
			Y += RowH;
		}
		const TCHAR* Keys = P->bPad
			? TEXT("D-pad / stick: choose    left / right: amount    A: buy or sell    B: close")
			: TEXT("W / S: choose    A / D: amount    Click, Space or Enter: buy or sell    E or Esc: close");
		Text(Keys, X + 24 * UI, Y + 8 * UI, 0.62f, Dim);
	}

	// ---- controls reminder (bottom left)
	const TCHAR* Help = (P && P->bPad)
		? TEXT("Left stick move (click to jog)   Right stick look   A use   X interact   Start save")
		: TEXT("WASD move   Shift jog   Mouse look   Click/Space use   E interact   F5 save   F9 load   Esc quit");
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
