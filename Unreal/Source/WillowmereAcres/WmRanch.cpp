// Animal rules for the game mode: buying, the night's feeding and produce, chores in the yard.
// Numbers come from data/animals.json and data/economy.json.

#include "WmGameMode.h"

#include "Dom/JsonObject.h"
#include "Misc/FileHelper.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonSerializer.h"
#include "WillowmereAcres.h"
#include "WmAnimals.h"

void AWmGameMode::LoadAnimals()
{
	Animals.Reset();
	FString Text;
	TSharedPtr<FJsonValue> V;
	if (FFileHelper::LoadFileToString(Text, *(DataDir() / TEXT("animals.json"))))
	{
		FJsonSerializer::Deserialize(TJsonReaderFactory<>::Create(Text), V);
	}
	if (!V.IsValid() || V->Type != EJson::Object)
	{
		UE_LOG(LogWillowmere, Error, TEXT("animals.json is missing or broken"));
		return;
	}
	for (const auto& Pair : V->AsObject()->Values)
	{
		const TSharedPtr<FJsonObject> O = Pair.Value->AsObject();
		FWmAnimalDef A;
		A.Key = FString(Pair.Key);
		A.Name = O->GetStringField(TEXT("name"));
		A.Price = O->GetNumberField(TEXT("price"));
		A.Max = O->GetIntegerField(TEXT("max"));
		A.Feed = O->GetIntegerField(TEXT("feed"));
		A.Product = O->GetStringField(TEXT("product"));
		A.PerDay = O->GetNumberField(TEXT("per_day"));
		O->TryGetBoolField(TEXT("grazes"), A.bGrazes);
		const TArray<TSharedPtr<FJsonValue>>* Alt;
		if (O->TryGetArrayField(TEXT("feed_alt"), Alt))
		{
			for (const TSharedPtr<FJsonValue>& X : *Alt)
			{
				A.FeedAlt.Add(X->AsString());
			}
		}
		Animals.Add(A.Key, A);
	}
}

TArray<FString> AWmGameMode::SellOrder() const
{
	TArray<FString> Out = CropOrder;
	for (const FString& K : Wm::AnimalKinds())
	{
		if (const FWmAnimalDef* A = Animals.Find(K))
		{
			Out.AddUnique(A->Product);
		}
	}
	for (const FString& K : FishKeys)
	{
		Out.AddUnique(K);
	}
	if (BasePrice.Contains(TEXT("wood")))
	{
		Out.AddUnique(TEXT("wood"));
	}
	return Out;
}

FString AWmGameMode::BuyAnimal(const FString& Kind)
{
	const FWmAnimalDef* A = Animals.Find(Kind);
	if (!A)
	{
		return TEXT("");
	}
	if (Herd.FindRef(Kind) >= MaxOf(Kind))
	{
		static const TMap<FString, FString> Full = {
			{TEXT("hen"), TEXT("The coop is full.")}, {TEXT("cow"), TEXT("The barn is full.")},
			{TEXT("pig"), TEXT("The pig sty is full.")}, {TEXT("sheep"), TEXT("The paddock has all the sheep it can take.")}};
		return Full.FindRef(Kind);
	}
	if (Money + 0.001 < A->Price)
	{
		return FString::Printf(TEXT("Not enough money. You need %s."), *Wm::MoneyText(A->Price));
	}
	Money -= A->Price;
	Herd.FindOrAdd(Kind) += 1;
	if (Yard)
	{
		Yard->Sync();
	}
	static const TMap<FString, FString> Hello = {
		{TEXT("hen"), TEXT("A new hen joins the flock! She's in the yard behind the house.")},
		{TEXT("cow"), TEXT("A new cow moves into the barn behind the house!")},
		{TEXT("pig"), TEXT("A new pig trots into the sty, snuffling happily!")},
		{TEXT("sheep"), TEXT("A new sheep joins the flock in the yard!")}};
	return Hello.FindRef(Kind);
}

FString AWmGameMode::BuyFeed(int32 N)
{
	const double Cost = FeedPrice * N;
	if (N <= 0)
	{
		return TEXT("");
	}
	if (Money + 0.001 < Cost)
	{
		return FString::Printf(TEXT("Not enough money. You need %s."), *Wm::MoneyText(Cost));
	}
	Money -= Cost;
	Feed += N;
	return FString::Printf(TEXT("Bought %d scoops of animal feed for %s."), N, *Wm::MoneyText(Cost));
}

void AWmGameMode::AnimalNight(int32 OldSeason, TArray<FString>& Report)
{
	const bool bWinter = OldSeason == 3 || Season() == 3;
	for (const FString& K : Wm::AnimalKinds())
	{
		const FWmAnimalDef* A = Animals.Find(K);
		const int32 N = Herd.FindRef(K);
		if (!A || N <= 0)
		{
			continue;
		}
		// Each animal eats its scoops of feed, or a crop it likes from the store if the feed has run out.
		// Sheep graze for free outside winter.
		int32 Fed = 0;
		for (int32 i = 0; i < N; ++i)
		{
			if (A->bGrazes && !bWinter)
			{
				++Fed;
				continue;
			}
			// Thrifty Feed: three nights in ten an animal is fed without using any.
			if (HasSkill(TEXT("thrifty_feed")) && FMath::FRand() < 0.3f)
			{
				++Fed;
				continue;
			}
			if (Feed >= A->Feed)
			{
				Feed -= A->Feed;
				++Fed;
				continue;
			}
			for (const FString& Alt : A->FeedAlt)
			{
				if (Inv.FindRef(Alt) >= A->Feed)
				{
					Inv[Alt] -= A->Feed;
					++Fed;
					break;
				}
			}
		}

		if (A->Product == TEXT("wool"))
		{
			const int32 Before = WoolReady();
			WoolGrow += Fed * A->PerDay;
			if (WoolReady() > Before)
			{
				Report.Add(FString::Printf(TEXT("The sheep's fleeces are thick: %d bags of wool ready to shear."), WoolReady()));
			}
		}
		else
		{
			// Whole products every night, plus a chance at the fraction (pigs find a truffle about one night in three).
			int32 Made = 0;
			for (int32 i = 0; i < Fed; ++i)
			{
				Made += FMath::FloorToInt(A->PerDay);
				const float Frac = A->PerDay - FMath::FloorToFloat(A->PerDay);
				if (Frac > 0.f && FMath::FRand() < Frac)
				{
					++Made;
				}
				// Good Layers and Dairy Hand: a chance at a second egg or bottle
				if ((K == TEXT("hen") && HasSkill(TEXT("good_layers")) && FMath::FRand() < 0.4f)
					|| (K == TEXT("cow") && HasSkill(TEXT("dairy_hand")) && FMath::FRand() < 0.5f))
				{
					++Made;
				}
			}
			Waiting.FindOrAdd(A->Product) += Made;
			if (Fed == N && Made > 0)
			{
				static const TMap<FString, FString> Lines = {
					{TEXT("egg"), TEXT("Your hens laid %d eggs.")}, {TEXT("milk"), TEXT("Your cows gave %d bottles of milk.")},
					{TEXT("truffle"), TEXT("Your pigs sniffed out %d truffles overnight!")}};
				Report.Add(Lines.FindRef(A->Product).Replace(TEXT("%d"), *FString::FromInt(Made)));
			}
		}
		if (Fed < N)
		{
			FString Alts = FString::Join(A->FeedAlt, TEXT(", "));
			Report.Add(FString::Printf(TEXT("%d %s went hungry. They eat %d feed, or %d %s from the store."),
				N - Fed, *(A->Name.ToLower() + (N - Fed == 1 ? TEXT("") : TEXT("s"))).Replace(TEXT("sheeps"), TEXT("sheep")), A->Feed, A->Feed, *Alts));
		}
	}
	if (Yard)
	{
		Yard->Sync();
	}
}

FString AWmGameMode::StationAt(const FVector& Pos) const
{
	for (const FString& K : Wm::AnimalKinds())
	{
		if (FVector::Dist2D(Pos, Wm::StationPos(K)) < 230.f)
		{
			return K;
		}
	}
	return TEXT("");
}

FString AWmGameMode::ChoreHint(const FString& Kind) const
{
	const FWmAnimalDef* A = Animals.Find(Kind);
	if (!A)
	{
		return TEXT("");
	}
	if (Herd.FindRef(Kind) <= 0)
	{
		return FString::Printf(TEXT("i:No %ss here yet. Rosa sells them."), *A->Name.ToLower()).Replace(TEXT("sheeps"), TEXT("sheep"));
	}
	if (Kind == TEXT("sheep"))
	{
		if (WoolReady() > 0)
		{
			return FString::Printf(TEXT("Shear %d bags of wool"), WoolReady());
		}
	}
	else if (const int32 W = Waiting.FindRef(A->Product); W > 0)
	{
		static const TMap<FString, FString> Names = {{TEXT("egg"), TEXT("eggs")}, {TEXT("milk"), TEXT("bottles of milk")}, {TEXT("truffle"), TEXT("truffles")}};
		return FString::Printf(TEXT("Collect %d %s"), W, *Names.FindRef(A->Product));
	}
	if (ChoreDay.FindRef(Kind) == Day)
	{
		static const TMap<FString, FString> Done = {
			{TEXT("hen"), TEXT("i:The hens had their cuddles today.")}, {TEXT("cow"), TEXT("i:The cows are brushed and shiny.")},
			{TEXT("pig"), TEXT("i:The pigs had their back scratches today.")}, {TEXT("sheep"), TEXT("i:The flock had a visit today.")}};
		return Done.FindRef(Kind);
	}
	static const TMap<FString, FString> Pet = {
		{TEXT("hen"), TEXT("Pet the hens")}, {TEXT("cow"), TEXT("Brush the cows")}, {TEXT("pig"), TEXT("Scratch the pigs")}, {TEXT("sheep"), TEXT("Pet the sheep")}};
	return Pet.FindRef(Kind);
}

FString AWmGameMode::Chore(const FString& Kind)
{
	const FWmAnimalDef* A = Animals.Find(Kind);
	if (!A || Herd.FindRef(Kind) <= 0)
	{
		return TEXT("");
	}
	FString Msg;
	if (Kind == TEXT("sheep") && WoolReady() > 0)
	{
		const int32 N = WoolReady();
		WoolGrow -= N;
		Inv.FindOrAdd(TEXT("wool")) += N;
		Time += 30.f;
		GainXp(N * 4.0);
		Msg = FString::Printf(TEXT("Sheared %d bags of wool."), N);
	}
	else if (Kind != TEXT("sheep") && Waiting.FindRef(A->Product) > 0)
	{
		const int32 N = Waiting[A->Product];
		Waiting[A->Product] = 0;
		Inv.FindOrAdd(A->Product) += N;
		GainXp(N * (A->Product == TEXT("truffle") ? 6.0 : (A->Product == TEXT("milk") ? 3.0 : 2.0)));
		static const TMap<FString, FString> Lines = {
			{TEXT("egg"), TEXT("Collected %d eggs.")}, {TEXT("milk"), TEXT("Collected %d bottles of milk.")},
			{TEXT("truffle"), TEXT("Collected %d truffles. The pigs look very proud.")}};
		Msg = Lines.FindRef(A->Product).Replace(TEXT("%d"), *FString::FromInt(N));
	}
	else if (ChoreDay.FindRef(Kind) != Day)
	{
		ChoreDay.Add(Kind, Day);
		Time += Kind == TEXT("cow") ? 20.f : 15.f;
		GainXp(HasSkill(TEXT("gentle_hands")) ? 6.0 : 3.0);
		static const TMap<FString, FString> Lines = {
			{TEXT("hen"), TEXT("The hens cluck happily.")}, {TEXT("cow"), TEXT("The cows lean into the brush, mooing softly.")},
			{TEXT("pig"), TEXT("The pigs flop over for belly rubs.")}, {TEXT("sheep"), TEXT("The sheep crowd round, baaing softly.")}};
		Msg = Lines.FindRef(Kind);
	}
	if (Yard)
	{
		Yard->Sync();
	}
	return Msg;
}
