// Building details: windows, doors, trim and the farmhouse itself. All original shapes, dressed
// with the scanned plank, shingle and stone surfaces when they're installed.

#include "WmArch.h"

#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "GameFramework/Actor.h"
#include "WmBuild.h"
#include "WmLook.h"
#include "WmTypes.h"

namespace WmArch
{
	USceneComponent* Pivot(AActor* Owner, const FVector& PosM, float Yaw, USceneComponent* Parent)
	{
		USceneComponent* P = NewObject<USceneComponent>(Owner);
		P->SetupAttachment(Parent ? Parent : Owner->GetRootComponent());
		P->SetRelativeLocation(PosM * 100.f);
		P->SetRelativeRotation(FRotator(0.f, Yaw, 0.f));
		P->RegisterComponent();
		Owner->AddInstanceComponent(P);
		return P;
	}

	UStaticMeshComponent* Board(AActor* Owner, USceneComponent* At, const FVector& SizeM, const FVector& PosM, const FLinearColor& Color,
		const FRotator& Rot, bool bCollide)
	{
		UStaticMeshComponent* C = WmBuild::Part(Owner, TEXT("Cube"), SizeM, PosM, Color, Rot, At, bCollide);
		WmLook::Skin(C, TEXT("Painted_Wooden_Planks"), 1.f, Color);
		return C;
	}

	UStaticMeshComponent* Glass(AActor* Owner, USceneComponent* At, const FVector& SizeM, const FVector& PosM)
	{
		UStaticMeshComponent* C = WmBuild::Part(Owner, TEXT("Cube"), SizeM, PosM, WmBuild::Hex(TEXT("2e3d47")), FRotator::ZeroRotator, At, false);
		WmLook::Skin(C, TEXT("Scratched_Painted_Metal"), 3.f, FLinearColor(0.05f, 0.065f, 0.08f), 0.04f);
		return C;
	}

	void Window(AActor* O, USceneComponent* At, float W, float H, const FLinearColor& Trim, const FLinearColor& Shutter, int32 Cols, int32 Rows)
	{
		// a dark reveal behind the sash, then the glass a little in front of it
		WmBuild::Part(O, TEXT("Cube"), FVector(0.04f, W + 0.04f, H + 0.04f), FVector(0.f, 0.f, 0.f), WmBuild::Hex(TEXT("1c1a18")), FRotator::ZeroRotator, At, false);
		Glass(O, At, FVector(0.02f, W, H), FVector(0.025f, 0.f, 0.f));
		// sash
		const float S = 0.06f;
		Board(O, At, FVector(0.05f, W, S), FVector(0.045f, 0.f, H * 0.5f - S * 0.5f), Trim);
		Board(O, At, FVector(0.05f, W, S), FVector(0.045f, 0.f, -H * 0.5f + S * 0.5f), Trim);
		Board(O, At, FVector(0.05f, S, H), FVector(0.045f, W * 0.5f - S * 0.5f, 0.f), Trim);
		Board(O, At, FVector(0.05f, S, H), FVector(0.045f, -W * 0.5f + S * 0.5f, 0.f), Trim);
		// glazing bars
		for (int32 c = 1; c < Cols; ++c)
		{
			Board(O, At, FVector(0.04f, 0.03f, H - S), FVector(0.045f, -W * 0.5f + W * c / Cols, 0.f), Trim);
		}
		for (int32 r = 1; r < Rows; ++r)
		{
			Board(O, At, FVector(0.04f, W - S, r * 2 == Rows ? 0.05f : 0.03f), FVector(0.045f, 0.f, -H * 0.5f + H * r / Rows), Trim);   // a thicker meeting rail mid-way
		}
		// casing, drip cap and sill
		const float Cw = 0.12f;
		Board(O, At, FVector(0.04f, Cw, H + 0.06f), FVector(0.07f, W * 0.5f + Cw * 0.5f, 0.f), Trim);
		Board(O, At, FVector(0.04f, Cw, H + 0.06f), FVector(0.07f, -W * 0.5f - Cw * 0.5f, 0.f), Trim);
		Board(O, At, FVector(0.04f, W + Cw * 2.f + 0.06f, 0.16f), FVector(0.07f, 0.f, H * 0.5f + 0.08f), Trim);
		Board(O, At, FVector(0.09f, W + Cw * 2.f + 0.12f, 0.035f), FVector(0.09f, 0.f, H * 0.5f + 0.175f), Trim);
		Board(O, At, FVector(0.14f, W + Cw * 2.f + 0.1f, 0.05f), FVector(0.09f, 0.f, -H * 0.5f - 0.04f), Trim, FRotator(-6.f, 0.f, 0.f));
		Board(O, At, FVector(0.04f, W + Cw * 2.f - 0.02f, 0.08f), FVector(0.06f, 0.f, -H * 0.5f - 0.11f), Trim);   // apron
		// louvred shutters, hooked back against the wall
		if (Shutter.A > 0.f)
		{
			const float Sw = W * 0.48f;
			for (float Side : {-1.f, 1.f})
			{
				const float Y = Side * (W * 0.5f + Cw + 0.03f + Sw * 0.5f);
				Board(O, At, FVector(0.035f, 0.05f, H), FVector(0.03f, Y - Sw * 0.5f + 0.025f, 0.f), Shutter);
				Board(O, At, FVector(0.035f, 0.05f, H), FVector(0.03f, Y + Sw * 0.5f - 0.025f, 0.f), Shutter);
				for (float Z : {-H * 0.5f + 0.04f, 0.f, H * 0.5f - 0.04f})
				{
					Board(O, At, FVector(0.035f, Sw, 0.08f), FVector(0.03f, Y, Z), Shutter);
				}
				const int32 Slats = FMath::Max(3, FMath::RoundToInt(H / 0.075f / 2.f));
				for (int32 k = 0; k < Slats * 2; ++k)
				{
					const float Z = -H * 0.5f + 0.1f + (H - 0.2f) * (k + 0.5f) / (Slats * 2);
					if (FMath::Abs(Z) < 0.06f)
					{
						continue;   // the middle rail
					}
					Board(O, At, FVector(0.05f, Sw - 0.08f, 0.012f), FVector(0.025f, Y, Z), Shutter, FRotator(-35.f, 0.f, 0.f));
				}
			}
		}
	}

	void Door(AActor* O, USceneComponent* At, float W, float H, const FLinearColor& Color, const FLinearColor& Trim)
	{
		// the door slab sits a little into the wall
		Board(O, At, FVector(0.05f, W, H), FVector(0.f, 0.f, H * 0.5f), Color);
		// stiles and rails, then two raised panels below and a glass lite above
		Board(O, At, FVector(0.025f, 0.12f, H), FVector(0.035f, W * 0.5f - 0.06f, H * 0.5f), Color);
		Board(O, At, FVector(0.025f, 0.12f, H), FVector(0.035f, -W * 0.5f + 0.06f, H * 0.5f), Color);
		for (float Z : {0.11f, H * 0.5f, H - 0.07f})
		{
			Board(O, At, FVector(0.025f, W - 0.24f, Z < 0.2f ? 0.22f : 0.14f), FVector(0.035f, 0.f, Z), Color);
		}
		for (float Y : {-W * 0.21f, W * 0.21f})
		{
			Board(O, At, FVector(0.03f, W * 0.3f, H * 0.3f), FVector(0.035f, Y, H * 0.25f + 0.04f), Color);
			Board(O, At, FVector(0.02f, W * 0.24f, H * 0.24f), FVector(0.05f, Y, H * 0.25f + 0.04f), Color);
		}
		Board(O, At, FVector(0.02f, 0.06f, H * 0.3f), FVector(0.035f, 0.f, H * 0.25f + 0.04f), Color);
		const float LiteH = H * 0.3f, LiteZ = H * 0.72f;
		Glass(O, At, FVector(0.02f, W - 0.28f, LiteH), FVector(0.03f, 0.f, LiteZ));
		Board(O, At, FVector(0.035f, 0.03f, LiteH), FVector(0.04f, 0.f, LiteZ), Trim);
		Board(O, At, FVector(0.035f, W - 0.28f, 0.03f), FVector(0.04f, 0.f, LiteZ), Trim);
		// brass knob, plate and kick plate
		const FLinearColor Brass = WmBuild::Hex(TEXT("b8913f"));
		auto Metal = [&](UStaticMeshComponent* C) { WmLook::Skin(C, TEXT("Scratched_Painted_Metal"), 0.3f, FLinearColor(0.9f, 0.68f, 0.3f), 0.25f); };
		Metal(WmBuild::Part(O, TEXT("Cube"), FVector(0.01f, 0.06f, 0.2f), FVector(0.055f, W * 0.5f - 0.1f, H * 0.47f), Brass, FRotator::ZeroRotator, At, false));
		Metal(WmBuild::Part(O, TEXT("Sphere"), FVector(0.07f), FVector(0.1f, W * 0.5f - 0.1f, H * 0.47f), Brass, FRotator::ZeroRotator, At, false));
		Metal(WmBuild::Part(O, TEXT("Cube"), FVector(0.01f, W - 0.1f, 0.18f), FVector(0.05f, 0.f, 0.1f), Brass, FRotator::ZeroRotator, At, false));
		// transom window above, and the casing round both
		Glass(O, At, FVector(0.02f, W, 0.3f), FVector(0.02f, 0.f, H + 0.2f));
		for (int32 k = 1; k < 4; ++k)
		{
			Board(O, At, FVector(0.03f, 0.025f, 0.3f), FVector(0.03f, -W * 0.5f + W * k / 4.f, H + 0.2f), Trim);
		}
		Board(O, At, FVector(0.04f, W, 0.05f), FVector(0.03f, 0.f, H + 0.025f), Trim);
		const float Cw = 0.14f;
		Board(O, At, FVector(0.05f, Cw, H + 0.4f), FVector(0.06f, W * 0.5f + Cw * 0.5f, (H + 0.4f) * 0.5f), Trim);
		Board(O, At, FVector(0.05f, Cw, H + 0.4f), FVector(0.06f, -W * 0.5f - Cw * 0.5f, (H + 0.4f) * 0.5f), Trim);
		Board(O, At, FVector(0.05f, W + Cw * 2.f + 0.06f, 0.2f), FVector(0.06f, 0.f, H + 0.45f), Trim);
		Board(O, At, FVector(0.12f, W + Cw * 2.f + 0.16f, 0.05f), FVector(0.09f, 0.f, H + 0.575f), Trim);
		Board(O, At, FVector(0.18f, W + 0.1f, 0.03f), FVector(0.07f, 0.f, 0.015f), WmBuild::Hex(TEXT("8a6a45")));   // threshold
	}

	void Farmhouse(AActor* O)
	{
		const FVector H = Wm::HousePos() / 100.f;
		const FLinearColor Siding = WmBuild::Hex(TEXT("e9dcc0"));
		const FLinearColor WallTint(1.f, 0.97f, 0.9f);
		const FLinearColor Trim(1.08f, 1.06f, 1.02f);
		const FLinearColor Shutter(0.2f, 0.33f, 0.27f);
		const FLinearColor DoorCol(0.42f, 0.13f, 0.1f);   // a deep barn red
		const FLinearColor RoofCol = WmBuild::Hex(TEXT("7a3b2e"));
		const FLinearColor RoofTint(0.75f, 0.55f, 0.5f);
		const FLinearColor Deck(0.78f, 0.62f, 0.46f);
		const float Front = H.X - 4.f, Back = H.X + 4.f, Side = 5.5f;
		auto Wall = [&](const FVector& Size, const FVector& Pos, const FRotator& Rot = FRotator::ZeroRotator) {
			WmLook::Skin(WmBuild::Part(O, TEXT("Cube"), Size, Pos, Siding, Rot), TEXT("Painted_Wooden_Planks"), 2.f, WallTint);
		};
		auto Roof = [&](const FVector& Size, const FVector& Pos, const FRotator& Rot) {
			WmLook::Skin(WmBuild::Part(O, TEXT("Cube"), Size, Pos, RoofCol, Rot), TEXT("Wood_Roof_Shingles"), 2.f, RoofTint);
		};

		// ---- body, stone foundation and roof (the ridge runs along Y)
		Wall(FVector(8.f, 11.f, 4.f), H + FVector(0, 0, 2.f));
		WmLook::Skin(WmBuild::Part(O, TEXT("Cube"), FVector(8.3f, 11.3f, 0.45f), H + FVector(0, 0, 0.225f), WmBuild::Hex(TEXT("8b8478"))),
			TEXT("Stony_Soil"), 0.9f, FLinearColor(0.78f, 0.76f, 0.72f));
		Roof(FVector(5.0f, 12.f, 0.25f), H + FVector(-2.1f, 0, 5.25f), FRotator(30.f, 0, 0));
		Roof(FVector(5.0f, 12.f, 0.25f), H + FVector(2.1f, 0, 5.25f), FRotator(-30.f, 0, 0));
		WmBuild::Part(O, TEXT("Cube"), FVector(0.3f, 12.1f, 0.12f), H + FVector(0, 0, 6.52f), WmBuild::Hex(TEXT("4a2a22")));   // ridge cap
		// gable ends: narrow siding boards tucked under the roof, with rake boards along the slopes
		for (int32 i = 0; i < 12; ++i)
		{
			const float Zt = 4.f + (i + 1) * 0.2f;
			const float HalfW = 4.27f - (Zt - 3.95f) / 0.577f;
			if (HalfW <= 0.05f)
			{
				break;
			}
			for (float Y : {-Side + 0.05f, Side - 0.05f})
			{
				Wall(FVector(HalfW * 2.f, 0.1f, 0.2f), FVector(H.X, H.Y + Y, Zt - 0.1f));
			}
		}
		for (float Y : {-Side - 0.04f, Side + 0.04f})
		{
			Board(O, nullptr, FVector(4.9f, 0.06f, 0.22f), FVector(H.X - 2.1f, H.Y + Y, 5.02f), Trim, FRotator(30.f, 0, 0));
			Board(O, nullptr, FVector(4.9f, 0.06f, 0.22f), FVector(H.X + 2.1f, H.Y + Y, 5.02f), Trim, FRotator(-30.f, 0, 0));
		}
		// fascia along both eaves, a frieze board under them, and corner boards
		for (float X : {-4.3f, 4.3f})
		{
			Board(O, nullptr, FVector(0.05f, 12.f, 0.2f), FVector(H.X + X, H.Y, 3.98f), Trim);
		}
		for (float X : {Front - 0.02f, Back + 0.02f})
		{
			Board(O, nullptr, FVector(0.04f, 11.f, 0.26f), FVector(X, H.Y, 3.84f), Trim);
		}
		for (float X : {Front - 0.02f, Back + 0.02f})
		{
			for (float Y : {-Side - 0.02f, Side + 0.02f})
			{
				Board(O, nullptr, FVector(0.18f, 0.18f, 3.6f), FVector(X, H.Y + Y, 2.25f), Trim);
			}
		}
		// brick chimney with a capped crown
		const FVector Ch = H + FVector(1.5f, 3.5f, 0.f);
		WmLook::Skin(WmBuild::Part(O, TEXT("Cube"), FVector(0.7f, 0.7f, 2.6f), Ch + FVector(0, 0, 5.9f), WmBuild::Hex(TEXT("8a5a44"))),
			TEXT("Stony_Soil"), 0.5f, FLinearColor(0.62f, 0.32f, 0.24f));
		WmBuild::Part(O, TEXT("Cube"), FVector(0.82f, 0.82f, 0.1f), Ch + FVector(0, 0, 7.15f), WmBuild::Hex(TEXT("5c5650")));
		for (float Y : {-0.14f, 0.14f})
		{
			WmBuild::Part(O, TEXT("Cylinder"), FVector(0.16f, 0.16f, 0.25f), Ch + FVector(0, Y, 7.3f), WmBuild::Hex(TEXT("7a4a3a")));
		}

		// ---- windows: two each side of the door, two at the back, one on each gable wall and a small attic one above it
		const FLinearColor NoShutter(0, 0, 0, 0);
		for (float Y : {-3.2f, 3.2f})
		{
			Window(O, Pivot(O, FVector(Front, H.Y + Y, 2.33f), 180.f), 1.2f, 1.45f, Trim, Shutter, 2, 4);
			Window(O, Pivot(O, FVector(Back, H.Y + Y, 2.33f), 0.f), 1.2f, 1.45f, Trim, Shutter, 2, 4);
		}
		for (float S : {-1.f, 1.f})
		{
			Window(O, Pivot(O, FVector(H.X - 1.2f, H.Y + S * Side, 2.33f), S * 90.f), 1.1f, 1.4f, Trim, Shutter, 2, 4);
			Window(O, Pivot(O, FVector(H.X, H.Y + S * (Side + 0.05f), 4.9f), S * 90.f), 0.6f, 0.6f, Trim, NoShutter, 2, 2);
		}

		// ---- front door, up on the porch
		const float DeckZ = 0.45f;
		Door(O, Pivot(O, FVector(Front, H.Y, DeckZ), 180.f), 1.0f, 2.15f, DoorCol, Trim);

		// ---- covered front porch: deck, steps, posts, railings and a low shed roof
		const float Depth = 2.5f, HalfW = 4.3f;
		const float PostX = Front - Depth + 0.16f;
		WmLook::Skin(WmBuild::Part(O, TEXT("Cube"), FVector(Depth, HalfW * 2.f, DeckZ), FVector(Front - Depth * 0.5f, H.Y, DeckZ * 0.5f), WmBuild::Hex(TEXT("8a6a45"))),
			TEXT("Painted_Planks"), 1.2f, Deck);
		Board(O, nullptr, FVector(0.04f, HalfW * 2.f + 0.04f, 0.3f), FVector(Front - Depth - 0.01f, H.Y, DeckZ - 0.17f), Trim);   // rim board
		WmLook::Skin(WmBuild::Part(O, TEXT("Cube"), FVector(0.36f, 2.1f, DeckZ * 0.5f), FVector(Front - Depth - 0.18f, H.Y, DeckZ * 0.25f), WmBuild::Hex(TEXT("8a6a45"))),
			TEXT("Painted_Planks"), 1.2f, Deck);
		const float PostTop = 3.0f;
		for (float Y : {-HalfW + 0.12f, -1.2f, 1.2f, HalfW - 0.12f})
		{
			Board(O, nullptr, FVector(0.17f, 0.17f, PostTop - DeckZ), FVector(PostX, H.Y + Y, (PostTop + DeckZ) * 0.5f), Trim, FRotator::ZeroRotator, true);
			Board(O, nullptr, FVector(0.24f, 0.24f, 0.22f), FVector(PostX, H.Y + Y, DeckZ + 0.11f), Trim);
			Board(O, nullptr, FVector(0.24f, 0.24f, 0.08f), FVector(PostX, H.Y + Y, PostTop - 0.08f), Trim);
		}
		// railings: front, either side of the steps, and the two ends
		auto Rail = [&](const FVector& From, const FVector& To) {
			const FVector D = To - From;
			const float Len = D.Size2D();
			const FRotator Yaw(0.f, FMath::RadiansToDegrees(FMath::Atan2(D.Y, D.X)), 0.f);
			const FVector Mid = (From + To) * 0.5f;
			Board(O, nullptr, FVector(Len, 0.09f, 0.06f), Mid + FVector(0, 0, DeckZ + 0.92f), Trim, Yaw, true);
			Board(O, nullptr, FVector(Len, 0.07f, 0.05f), Mid + FVector(0, 0, DeckZ + 0.1f), Trim, Yaw);
			const int32 N = FMath::FloorToInt(Len / 0.13f);
			for (int32 k = 1; k < N; ++k)
			{
				Board(O, nullptr, FVector(0.04f, 0.04f, 0.78f), From + D * (float(k) / N) + FVector(0, 0, DeckZ + 0.51f), Trim);
			}
		};
		for (float S : {-1.f, 1.f})
		{
			Rail(FVector(PostX, H.Y + S * 1.29f, 0.f), FVector(PostX, H.Y + S * (HalfW - 0.21f), 0.f));
			Rail(FVector(PostX + 0.09f, H.Y + S * (HalfW - 0.12f), 0.f), FVector(Front - 0.05f, H.Y + S * (HalfW - 0.12f), 0.f));
		}
		// beam, roof and fascia: the roof leans on the wall above the windows and falls to the posts
		Board(O, nullptr, FVector(0.2f, HalfW * 2.f + 0.3f, 0.22f), FVector(PostX, H.Y, PostTop + 0.11f), Trim);
		const float Pitch = 11.f, RoofLen = Depth + 0.35f;
		const float WallZ = 3.62f;
		const float Drop = FMath::Tan(FMath::DegreesToRadians(Pitch));
		Roof(FVector(RoofLen, HalfW * 2.f + 0.6f, 0.1f), FVector(Front - RoofLen * 0.5f, H.Y, WallZ - RoofLen * 0.5f * Drop), FRotator(Pitch, 0, 0));
		Board(O, nullptr, FVector(0.04f, HalfW * 2.f + 0.6f, 0.16f), FVector(Front - RoofLen - 0.01f, H.Y, WallZ - RoofLen * Drop - 0.05f), Trim);
		WmLook::Skin(WmBuild::Part(O, TEXT("Cube"), FVector(RoofLen - 0.2f, HalfW * 2.f + 0.3f, 0.02f),
			FVector(Front - RoofLen * 0.5f + 0.1f, H.Y, WallZ - RoofLen * 0.5f * Drop - 0.08f), WmBuild::Hex(TEXT("dfe6e0")), FRotator(Pitch, 0, 0), nullptr, false),
			TEXT("Painted_Wooden_Planks"), 0.8f, FLinearColor(0.85f, 0.95f, 0.95f));   // a pale porch ceiling
	}
}
