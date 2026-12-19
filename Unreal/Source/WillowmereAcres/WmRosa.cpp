// Rosa: friendship and her orders. Rules from the Godot version (g.gd talk_rosa, make_order,
// deliver_order): chat once a day, gifts at 30 / 60 / 90 friendship, an order every couple of days
// that pays 1.7 times the market price.

#include "WmGameMode.h"

#include "Components/TextRenderComponent.h"

FString AWmGameMode::FriendLabel() const
{
	if (Friend >= 90) return TEXT("Best friends");
	if (Friend >= 60) return TEXT("Close friends");
	if (Friend >= 30) return TEXT("Friends");
	if (Friend >= 10) return TEXT("Friendly");
	return TEXT("Acquaintance");
}

FString AWmGameMode::TalkRosa()
{
	if (TalkedDay == Day)
	{
		return TEXT("Rosa: We already caught up today. Come by tomorrow!");
	}
	TalkedDay = Day;
	Friend = FMath::Min(100, Friend + (HasSkill(TEXT("rosas_favourite")) ? 9 : 6));
	GainXp(3.0);
	Time += 15.f;
	FString Line = TEXT("Rosa: ") + (RosaLines.IsEmpty() ? FString(TEXT("Lovely to see you.")) : RosaLines[(Day + Friend) % RosaLines.Num()]);
	for (int32 Th : {30, 60, 90})
	{
		if (Friend < Th || GiftsGiven.Contains(Th))
		{
			continue;
		}
		GiftsGiven.Add(Th);
		if (Th == 30)
		{
			const FString Gift = CropUnlocked(TEXT("sunflower")) ? TEXT("sunflower") : TEXT("wheat");
			Seeds.FindOrAdd(Gift) += 20;
			Line += TEXT("  She hands you a pouch: 20 ") + Crops.FindRef(Gift).Name.ToLower() + TEXT(" seeds. \"For a friend.\"");
		}
		else if (Th == 60)
		{
			Ferts.FindOrAdd(TEXT("basic")) += 40;
			Line += TEXT("  She gives you 40 bags of fertilizer from her shed.");
		}
		else
		{
			Money += 500.0;
			Line += TEXT("  She presses $500 into your hand. \"For the farm. Don't argue.\"");
		}
	}
	UpdateBoard();
	return Line;
}

FWmOrder AWmGameMode::MakeOrder() const
{
	static const TArray<FString> SeasonKeys = {TEXT("spring"), TEXT("summer"), TEXT("autumn"), TEXT("winter")};
	TArray<FString> Pool;
	for (const FString& K : CropOrder)
	{
		if (Crops[K].Seasons.Contains(SeasonKeys[Season()]) && CropUnlocked(K))
		{
			Pool.Add(K);
		}
	}
	if (Herd.FindRef(TEXT("hen")) > 0) Pool.Add(TEXT("egg"));
	if (Herd.FindRef(TEXT("cow")) > 0) Pool.Add(TEXT("milk"));
	if (Herd.FindRef(TEXT("sheep")) > 0) Pool.Add(TEXT("wool"));
	FWmOrder O;
	if (Pool.IsEmpty())
	{
		return O;
	}
	O.Item = Pool[FMath::RandHelper(Pool.Num())];
	if (O.Item == TEXT("egg")) O.Qty = 6 + FMath::RandHelper(7);
	else if (O.Item == TEXT("milk") || O.Item == TEXT("wool")) O.Qty = 3 + FMath::RandHelper(4);
	else if (O.Item == TEXT("pumpkin")) O.Qty = 4 + FMath::RandHelper(6);
	else if (O.Item == TEXT("sunflower") || O.Item == TEXT("strawberry") || O.Item == TEXT("lavender")) O.Qty = 12 + FMath::RandHelper(20);
	else O.Qty = 25 + FMath::RandHelper(50);
	O.Due = Day + 3 + FMath::RandHelper(3);
	const double Pay = 1.7 * (HasSkill(TEXT("rosas_favourite")) ? 1.25 : 1.0);
	O.Reward = FMath::RoundToInt(BasePrice.FindRef(O.Item) * O.Qty * Pay);
	return O;
}

FString AWmGameMode::DeliverOrder()
{
	if (!Order.IsSet())
	{
		return TEXT("");
	}
	const int32 Have = Inv.FindRef(Order.Item);
	const FString Name = ItemNames.FindRef(Order.Item).ToLower();
	if (Have < Order.Qty)
	{
		return FString::Printf(TEXT("You need %d %s. You have %d."), Order.Qty, *Name, Have);
	}
	Inv[Order.Item] -= Order.Qty;
	Money += Order.Reward;
	Earned += Order.Reward;
	Friend = FMath::Min(100, Friend + (HasSkill(TEXT("rosas_favourite")) ? 15 : 10));
	GainXp(30.0);
	const FString Msg = FString::Printf(TEXT("Order delivered! +%s, and Rosa beams at you."), *Wm::MoneyText(Order.Reward));
	Order = FWmOrder();
	UpdateBoard();
	return Msg;
}

double AWmGameMode::SeedCost(const FString& Crop) const
{
	const FWmCrop* C = Crops.Find(Crop);
	return C ? C->SeedPrice * (1.0 - Friend / 400.0) : 0.0;
}

void AWmGameMode::UpdateBoard()
{
	if (!BoardText || !BoardNote)
	{
		return;
	}
	BoardNote->SetVisibility(true, true);
	if (Order.IsSet())
	{
		const int32 Left = FMath::Max(0, Order.Due - Day);
		BoardText->SetText(FText::FromString(FString::Printf(TEXT("WANTED\n%d %s\n%s\nPays %s"), Order.Qty, *ItemNames.FindRef(Order.Item).ToLower(),
			Left == 0 ? TEXT("today!") : *FString::Printf(TEXT("within %d day%s"), Left, Left == 1 ? TEXT("") : TEXT("s")), *Wm::MoneyText(Order.Reward))));
	}
	else
	{
		BoardText->SetText(FText::FromString(TEXT("No orders\ntoday.\nCome back\nsoon! - R")));
	}
}
