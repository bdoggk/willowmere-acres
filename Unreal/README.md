# Willowmere Acres: Unreal Engine 5 version

Willowmere Acres is made with Unreal Engine 5.9 (C++). It started as a Godot game; the Godot version is retired.
Game content (crops, prices, Rosa's lines and other numbers) is read straight from the repo's `data/*.json`.

## Milestone 1 (this branch)
- First-person farmer: keyboard and mouse, or an Xbox-style controller
- Grass, trees, a farmhouse, sun, moon and sky that follow the clock
- Day clock: starts at 06:00, 1.2 game minutes per real second; sleep at the house door to end the day,
  or pass out at 02:00 and wake at 08:00
- The Home field (12 x 10 cells of 3 x 3 m): hoe, sow wheat or potatoes, water, harvest.
  Crops grow overnight, twice as fast when watered. Seasons last 7 days; frost ends autumn.
- HUD with day, season, time, money, tools, seeds and harvest
- Saves to JSON every morning, every 5 minutes, on F5 and on quit (`Saved/SaveGames/willowmere_save.json`,
  previous save kept as `.bak`)

## Milestone 2: the market
- Rosa's market stand east of the house, down the path from the front door
- Prices from `data/items.json` drift every morning, staying between 80% and 125% of the base price;
  the menu marks prices that went up or down since yesterday
- Sell one crop, or everything at once; buy wheat and potato seeds 1, 5, 10 or 25 at a time
- Rosa greets you with one of her lines from `data/dialogue.json`
- Prices and total earnings are saved

## Milestone 3: tractor, silo and fuel
- A teal tractor parked by the house: walk up and press E (X) to climb in, again to get out
- Four implements, each working a 6 m strip (two field cells) while lowered and moving:
  plow, seeder (uses your selected seed), harvester header (fills the grain hopper) and a water sprayer
  ($1,200 at Rosa's stand, price from `data/implements.json`)
- Grain hopper: 400 to start, +300 per upgrade at Rosa's, up to 1,000 (from `data/economy.json`).
  Stop beside the silo east of the market to unload it into your store, then sell at the stand
- Fuel: driving uses it, twice as fast with the implement down. Park at the red pump by the silo to refuel at $1.50 per percent
- Tractor position, implement, fuel, hopper and equipment are saved

## Controls
| Keyboard and mouse | Controller | Action |
|---|---|---|
| W A S D / arrows | Left stick (click to jog) | Walk |
| Mouse | Right stick | Look |
| Shift | | Jog |
| Left click / Space | A | Use the tool on the cell you look at |
| E | X | Interact: trade at Rosa's stand, sleep at the front door |
| W/S, A/D, Enter, E/Esc/Backspace | D-pad or stick, A, B | In the market: choose, change amount, buy or sell, close |
| 1 - 4 / mouse wheel | LB / RB | Hoe, seeds, watering can, hands |
| Q | Y | Next seed type |
| In the tractor: W / S, A / D | Left stick | Drive and steer |
| In the tractor: click / Space | A | Lower or raise the implement |
| In the tractor: 1 - 4 / wheel | LB / RB | Plow, seeder, harvester, sprayer |
| F5 / F9 | Start | Save / load |
| Esc twice | | Save and quit |

## Building
Needs Unreal Engine 5.9 and Visual Studio with "Game development with C++".

```
"C:\Program Files\Epic Games\UE_5.9\Engine\Build\BatchFiles\Build.bat" WillowmereAcresEditor Win64 Development -Project="%CD%\WillowmereAcres.uproject"
```

Then open `WillowmereAcres.uproject` and press Play, or run the game directly:

```
"C:\Program Files\Epic Games\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe" "%CD%\WillowmereAcres.uproject" -game -windowed
```

## Tests
- Rules test, no window: add `-game -nullrhi -wmtest` and look for `WMTEST PASSED` in `Saved/Logs/WillowmereAcres.log`.
- Screenshots: add `-game -windowed -resx=1600 -resy=900 -wmshots`; pictures land in `Saved/Shots/`.

Both use their own save file and never touch your real save.

## Code
All in `Source/WillowmereAcres/`:
- `WmGameMode`: rules, clock, seasons, field state, saving, test modes
- `WmCharacter`: first-person farmer, input, tools
- `WmField`: field tiles, plants, highlight
- `WmTractor`: tractor, implements, fuel use, silo and pump stops
- `WmSky`: sun, moon, sky, fog
- `WmHUD`: on-screen display
- `WmBuild`: simple coloured shapes from the engine's basic meshes

The world is built in code at start-up, so there are no binary assets to merge yet.
