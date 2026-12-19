// The skills journal: XP, levels, skill points, and what each skill does.
// Rules from the Godot version (g.gd: xp_for, level, skill_points, skill_block, unlock_skill,
// growth_per_night, price). Content from data/skills.json and data/fertilizers.json.

#include "WmGameMode.h"

#include "Dom/JsonObject.h"
#include "Misc/FileHelper.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonSerializer.h"

namespace
{
	TSharedPtr<FJsonObject> ReadObject(const FString& Path)
	{
		FString Text;
		TSharedPtr<FJsonObject> O;
		if (FFileHelper::LoadFileToString(Text, *Path))
		{
			FJsonSerializer::Deserialize(TJsonReaderFactory<>::Create(Text), O);
		}
		return O;
	}
}

void AWmGameMode::LoadSkills()
{
	SkillDefs.Reset();
	SkillOrder.Reset();
	Branches.Reset();
	if (TSharedPtr<FJsonObject> Root = ReadObject(DataDir() / TEXT("skills.json")))
	{
		for (const TSharedPtr<FJsonValue>& B : Root->GetArrayField(TEXT("branches")))
		{
			const TArray<TSharedPtr<FJsonValue>>& Pair = B->AsArray();
			if (Pair.Num() == 2)
			{
				Branches.Add({Pair[0]->AsString(), Pair[1]->AsString()});
			}
		}
		for (const auto& It : Root->GetObjectField(TEXT("skills"))->Values)
		{
			const TSharedPtr<FJsonObject> O = It.Value->AsObject();
			FWmSkill S;
			S.Key = It.Key;
			S.Branch = O->GetStringField(TEXT("branch"));
			S.Name = O->GetStringField(TEXT("name"));
			S.Lvl = O->GetIntegerField(TEXT("lvl"));
			S.Req = O->GetStringField(TEXT("req"));
			const TArray<TSharedPtr<FJsonValue>>& Pos = O->GetArrayField(TEXT("pos"));
			if (Pos.Num() == 2)
			{
				S.Col = int32(Pos[0]->AsNumber());
				S.Row = int32(Pos[1]->AsNumber());
			}
			O->TryGetStringField(TEXT("desc"), S.Desc);
			O->TryGetStringField(TEXT("flavor"), S.Flavor);
			SkillDefs.Add(S.Key, S);
			SkillOrder.Add(S.Key);
		}
	}

	FertDefs.Reset();
	FertOrder.Reset();
	if (TSharedPtr<FJsonObject> Root = ReadObject(DataDir() / TEXT("fertilizers.json")))
	{
		for (const auto& It : Root->Values)
		{
			const TSharedPtr<FJsonObject> O = It.Value->AsObject();
			FWmFert F;
			F.Key = It.Key;
			F.Name = O->GetStringField(TEXT("name"));
			F.Price = O->GetNumberField(TEXT("price"));
			F.Grow = O->GetNumberField(TEXT("grow"));
			F.Bonus = O->GetIntegerField(TEXT("bonus"));
			F.Skill = O->GetStringField(TEXT("skill"));
			O->TryGetStringField(TEXT("desc"), F.Desc);
			FertDefs.Add(F.Key, F);
			FertOrder.Add(F.Key);
		}
	}
	UE_LOG(LogTemp, Display, TEXT("Willowmere: %d skills in %d branches, %d fertilizers"), SkillDefs.Num(), Branches.Num(), FertDefs.Num());
}

int32 AWmGameMode::Level() const
{
	int32 Lv = 1;
	while (Xp >= XpFor(Lv + 1))
	{
		++Lv;
	}
	return Lv;
}

FString AWmGameMode::SkillBlock(const FString& Id) const
{
	const FWmSkill* S = SkillDefs.Find(Id);
	if (!S)
	{
		return TEXT("Unknown skill");
	}
	if (HasSkill(Id))
	{
		return TEXT("Learned");
	}
	if (!S->Req.IsEmpty() && !HasSkill(S->Req))
	{
		const FWmSkill* R = SkillDefs.Find(S->Req);
		return TEXT("Needs ") + (R ? R->Name : S->Req) + TEXT(" first");
	}
	if (Level() < S->Lvl)
	{
		return TEXT("Reach level ") + FString::FromInt(S->Lvl);
	}
	if (SkillPoints() <= 0)
	{
		return TEXT("No skill points left: level up to earn more");
	}
	return TEXT("");
}

FString AWmGameMode::LearnSkill(const FString& Id)
{
	if (!SkillBlock(Id).IsEmpty())
	{
		return TEXT("");
	}
	Skills.Add(Id);
	FString Msg = TEXT("Skill learned: ") + SkillDefs[Id].Name + TEXT(".");
	for (const FString& K : CropOrder)
	{
		if (Crops[K].Skill == Id)
		{
			Seeds.FindOrAdd(K) += 10;
			Msg += TEXT(" Rosa now sells ") + Crops[K].Name.ToLower() + TEXT(" seeds, and slipped you 10 to start.");
		}
	}
	for (const FString& K : FertOrder)
	{
		if (FertDefs[K].Skill == Id)
		{
			Ferts.FindOrAdd(K) += 10;
			SelFert = K;
			Msg += TEXT(" 10 bags of ") + FertDefs[K].Name + TEXT(" added.");
		}
	}
	return Msg;
}

void AWmGameMode::GainXp(double V)
{
	if (V <= 0.0)
	{
		return;
	}
	const int32 Before = Level();
	Xp += V;
	const int32 After = Level();
	if (After > Before)
	{
		Say(TEXT("Level up! You are level ") + FString::FromInt(After) + TEXT(" with ") + FString::FromInt(SkillPoints())
			+ TEXT(" skill points. Open your journal (K, or the View button) to learn new skills."), 7.f);
	}
}

FString AWmGameMode::SkillNote(const FString& Id) const
{
	// The journal's descriptions come from the shared data. These say how a skill works in this
	// version where its part of the farm hasn't been built yet.
	static const TMap<FString, FString> Notes = {
		{TEXT("gentle_hands"), TEXT("For now: looking after the animals gives double XP.")},
		{TEXT("loyal_companion"), TEXT("Biscuit the dog hasn't moved in yet. This takes effect when he does.")},
		{TEXT("hearty_cook"), TEXT("Takes effect when the kitchen opens.")},
		{TEXT("early_riser"), TEXT("Takes effect when energy comes to the farm.")},
		{TEXT("rosas_favourite"), TEXT("Takes effect with Rosa's order board.")},
		{TEXT("cozy_home"), TEXT("Takes effect when you can decorate the house.")}};
	return Notes.FindRef(Id);
}

TArray<FString> AWmGameMode::BranchSkills(const FString& Branch) const
{
	TArray<FString> Out;
	for (const FString& K : SkillOrder)
	{
		if (SkillDefs[K].Branch == Branch)
		{
			Out.Add(K);
		}
	}
	return Out;
}

bool AWmGameMode::FertUnlocked(const FString& Key) const
{
	const FWmFert* F = FertDefs.Find(Key);
	return F && (F->Skill.IsEmpty() || HasSkill(F->Skill));
}

void AWmGameMode::NextFert()
{
	const int32 Cur = FertOrder.IndexOfByKey(SelFert);
	for (int32 i = 1; i <= FertOrder.Num(); ++i)
	{
		const FString& K = FertOrder[(Cur + i + FertOrder.Num()) % FertOrder.Num()];
		if (FertUnlocked(K))
		{
			SelFert = K;
			return;
		}
	}
}

FString AWmGameMode::BuyFert(const FString& Key, int32 N)
{
	const FWmFert* F = FertDefs.Find(Key);
	if (!F || !FertUnlocked(Key) || N <= 0)
	{
		return TEXT("Rosa doesn't sell that yet.");
	}
	const double Cost = F->Price * N;
	if (Money + 0.001 < Cost)
	{
		return TEXT("You can't afford that.");
	}
	Money -= Cost;
	Ferts.FindOrAdd(Key) += N;
	return FString::Printf(TEXT("Bought %d bags of %s."), N, *F->Name);
}

float AWmGameMode::GrowthPerNight(bool bWatered, const FString& Fert) const
{
	const FWmFert* F = FertDefs.Find(Fert);
	const float Fg = F ? F->Grow : 0.f;
	const float Base = bWatered ? 1.f : (HasSkill(TEXT("deep_roots")) ? 0.75f : 0.5f);
	const float Gr = Base + Fg * (HasSkill(TEXT("rich_soil")) ? 2.f : 1.f);
	return Gr * (HasSkill(TEXT("green_thumb")) ? 1.15f : 1.f);
}

int32 AWmGameMode::HarvestYield(const FWmCell& C) const
{
	const FWmCrop* Crop = Crops.Find(C.C);
	if (!Crop)
	{
		return 0;
	}
	const FWmFert* F = FertDefs.Find(C.F);
	const float N = (Crop->Yield + (F ? F->Bonus : 0)) * (HasSkill(TEXT("bountiful")) ? 1.25f : 1.f);
	return FMath::RoundToInt(N);
}
