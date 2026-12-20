# Megascans for Willowmere Acres

The game uses these free Quixel Megascans from Fab. They are not in git: each person downloads them into
`Unreal/Content/Fab` with the Fab window in the Unreal editor (Window → Fab, sign in, Add to Project).
Without them the game still runs, using plain shapes.

Pick quality **Medium** (2K) unless noted. The trees land in `Content/EuropeanHornbeam` and `Content/BlackAlder`
rather than `Content/Fab`; that's fine. Save all (Ctrl+Shift+S) after importing.

The game finds what's installed at start-up by keywords in the asset paths (see `WmGameMode.cpp`,
`WmField.cpp` and `WmLook.cpp`), so nothing needs placing by hand. Surfaces are drawn through our own
world-aligned material `Content/Wm/M_WmWorld` (in git), which tiles any Megascans surface at real-world
scale on the game's shapes. To rebuild that material, run `Tools/make_materials.py`:

    UnrealEditor-Cmd.exe WillowmereAcres.uproject -run=pythonscript -script=Tools/make_materials.py -AllowCommandletRendering

The log line `Assets: N meshes, M materials found in /Game` tells you what the game sees.

## Trees
- [European Hornbeam](https://www.fab.com/listings/c6f917b6-ffcb-4b86-9d9f-5274ba7f6a8e)
- [European Black Alder](https://www.fab.com/listings/9de7ce19-5813-42d2-a5f0-5e6447006f72)
- [Norway Maple](https://www.fab.com/listings/1f65d477-f44e-4ccb-95c1-788c99e33b56)

## Grass and flowers
- [Wild Grass](https://www.fab.com/listings/971ee9b9-7680-45f1-84bd-013b5e518b23)
- [Grass Clumps](https://www.fab.com/listings/d22b2fc3-9389-4d39-894c-5369a7e49ddf)
- [Tall Grass](https://www.fab.com/listings/e7f99e78-4e0d-4096-8b83-7b6f21044091)
- [Clover Varieties](https://www.fab.com/listings/8747f1bc-1309-45f1-bf82-8d82338e9e61)
- [Field Poppy](https://www.fab.com/listings/66cb2706-bc30-4f26-92ec-cad48723bd4a)
- [Yellow Flower](https://www.fab.com/listings/297473a0-b4d1-4b9d-bf70-e6dffa397624)
- [White Everlasting](https://www.fab.com/listings/a70d2cf8-fddd-4615-8e4b-0fb78961f2f9)

## Crops
- [Wheat](https://www.fab.com/listings/927ec1d0-e08e-46fc-bd23-42237cb49d68)
- [Pumpkin](https://www.fab.com/listings/ef62cf24-abf7-48b8-96d6-552b4ebfa057)

## Ground surfaces
- [Grass Lawn](https://www.fab.com/listings/7c3a681a-2833-4d6e-a749-af3264f024cd): meadow ground
- [Soil](https://www.fab.com/listings/8ef38f43-da68-4b06-9b08-8ba38af8c0ba): field soil
- [Forest Path](https://www.fab.com/listings/b7a8a798-5bf2-4039-a09d-a06f47521c27): dirt paths
- [Gravel on Soil](https://www.fab.com/listings/d1f24f95-7093-4bb0-8aea-afeb7eec805d): yard and pump pad

## Building surfaces
- [Painted Wooden Planks](https://www.fab.com/listings/71b1478e-e329-4d8c-a07b-1f726d36ae7c): house walls
- [Wood Roof Shingles](https://www.fab.com/listings/b629335f-a242-486c-9897-6c6f1c793f0a): roofs
- [Wooden Planks](https://www.fab.com/listings/bfb804ec-90db-4cee-90fb-c4d9f05e82ae): porch, market stand

## Props
- [Modular Wooden Fence](https://www.fab.com/listings/117eb23f-f678-4419-8752-7bc15ebe9620)
- [Round Hay Bale](https://www.fab.com/listings/fc0388e8-5443-4e54-b618-65790804779b)
- [Wooden Crate](https://www.fab.com/listings/ae4d047d-f585-413c-9440-69e1af3935a5)
- [Wooden Barrel](https://www.fab.com/listings/a9d0d237-ef5b-47f3-b153-f6b4ab9733f1)
- [Mossy Rock](https://www.fab.com/listings/03d94d25-4061-4775-857e-59c62d9e600b)
- [Icelandic Boulder](https://www.fab.com/listings/02907ec7-4736-4053-9167-8af9508c6062)

## Machinery and animal surfaces
Search these names in the Fab window (free, Megascans surfaces). They skin the tractor, tools, silo and animals.
- Scratched Painted Metal, Rusty Metal Sheet, Dirty Rubber: tractor, silo, pump, tools
- Plain Wool Fabric: the shearing table and sacks
- Tileable Sheep Fur: sheep fleece
- the scanned tractor tyre (search "tire" under 3D models; the game looks for `yc2kdcsqx`)

## Animals
- **Animal Variety Pack** (free on Fab, by Protofactor): realistic, animated pig. Add it to the project
  (it lands in `Content/AnimalVarietyPack`). The game uses `Pig/Meshes/SK_Pig` and its walk and idle animations.
  Cows, sheep and hens are built from shapes with scanned fur until free realistic ones turn up.

## Pond
The pond's ripples use `Content/Wm/T_Water_TilingNormal_Waves_02` (in git), a copy of a texture from the engine's
own Water plugin, and the material `Content/Wm/M_WmWater` built by `Tools/make_materials.py`.

## Rosa (MetaHuman)
Rosa is the free MetaHuman preset **Hannah** from Fab, added to the project at `Content/Fab/MetaHuman/MHC_Hannah`.
It needs the **MetaHuman Creator** plugin (on in the `.uproject`) and the launcher's **MetaHuman Creator core
data** module (Epic Games Launcher → Unreal Engine → Library → 5.9 → Options).

With the editor closed, run `Tools/build_rosa.ps1`. It gives her a messy bob, brows, lashes and the default
outfit from the MetaHuman plugin, then assembles the optimized character into
`Content/Fab/MetaHuman/Unpacked/MHC_Hannah` (about 5 minutes). The game spawns `BP_MHC_Hannah` behind the
counter playing the plugin's female idle loop. Until she's built, or with `-wmshapes`, Rosa is drawn with shapes.
