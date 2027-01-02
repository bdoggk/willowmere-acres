# Willowmere Acres

A cozy, realistic-looking 3D farming life sim made with the Godot 4.3 engine.
It combines big-machine field work (tractor, plow, seeder, harvester, sprayer, fuel,
grain hopper, silo, market prices, buying land) with home-life sim gameplay
(mood, cooking, sleeping, decorating and painting your house, a friendship
with your neighbour Rosa, animals and fishing).

You play in first person on foot (the dot in the middle of the screen is where
your tools land), and the camera swings out behind the tractor when you drive.

## Play on Windows
1. Unzip `WillowmereAcres-Windows.zip`.
2. Double-click `WillowmereAcres.exe`.
   Windows SmartScreen may warn about an unknown publisher (the game isn't code-signed):
   click **More info → Run anyway**.

Needs a graphics card that supports Vulkan or Direct3D 12 (most PCs from the last ~8 years).
If the game runs slowly, use the **Graphics** button on the title screen to switch between
Ultra (the default: sharpest, longest-reaching shadows and stronger bounce light), High (soft shadows, reflections, volumetric light, depth of field), Medium and Low.
Your save is stored in `%APPDATA%\Godot\app_userdata\Willowmere Acres\`. The game saves every morning, when you quit, every few minutes (change it in Esc, Game) and when you press F5. The previous save is kept as `willowmere_save.json.bak`, and the game loads it by itself if the main save is ever damaged.

## Play on Android (handhelds like the AYN Thor)

1. Copy `WillowmereAcres.apk` to the device and open it.
2. If Android asks, allow your file manager or browser to "install unknown apps".
3. Play with the built-in controls or any controller (see the controller table below). There are no touch controls.

Handhelds start on Medium graphics. You can change it in Settings (Start).

## Controls
| Key | Action |
|---|---|
| W A S D / arrow keys | Walk or drive |
| Mouse | Look around (the dot in the middle is where your tools land) |
| V | Switch between first person and third person (follow your farmer). Also in Esc, Game |
| Mouse wheel | Previous / next tool |
| Right click | Same as E |
| E | Interact, get in or out of the tractor, reel in a fish |
| Space or left click | Use tool / raise or lower the tractor implement |
| Hold Tab | Item wheel: point the mouse at a tool, seed or fertilizer and let go to hold it (in the tractor: pick an implement). Seeds and fertilizers appear as you unlock them |
| 1 – 5 | Quick-pick a tool (in the tractor: pick an implement) |
| Q | Next seed type (next fertilizer while holding fertilizer) |
| Shift | Jog |
| G | Decorate the garden |
| F | Eat a packed lunch |
| R | Whistle for your horse |
| H | How-to videos and help |
| K | Farmer menu: character, skills, fish book, calendar, stats (Q/E switch tabs, Enter learns a skill) |
| F5 | Save now |
| Esc | Settings, or close menus |

### Controller

Works with the built-in controls of Android handhelds and with Xbox-style controllers on Windows. Button names follow the Xbox layout: A is the bottom face button. The game switches to controller button names as soon as you press a button, and back to keyboard keys when you press a key.

| Button | Action |
|---|---|
| Left stick | Walk or drive (push gently to walk slowly). Click it to jog |
| Right stick | Look around. Click it to switch between first and third person |
| A | Use tool / raise or lower the tractor implement |
| X | Interact, get in or out of the tractor, reel in a fish |
| Y | Next seed type (next fertilizer while holding fertilizer) |
| LB / RB | Previous / next tool (in the tractor: implement) |
| Hold LT | Item wheel: point with a stick and let go |
| Select | Farmer menu: skills (LT / RT change branch, d-pad picks a skill, A learns it) |
| D-pad up | How-to videos and help |
| D-pad right | Decorate the garden |
| D-pad left | Eat a packed lunch |
| D-pad down | Whistle for your horse |
| Start | Settings, saving and How to play |
| In menus | D-pad or left stick moves, A presses, B goes back, LB / RB switch tabs |

## How to play
- **Fields:** plow or hoe meadow → sow seeds that are in season → water (or let it rain) → harvest when golden.
  Watered crops grow twice as fast. Fertilizer speeds growth and adds yield.
- **Tractor:** press 1–4 to switch between plow, seeder, harvester header and water sprayer.
  Space lowers the implement. Drive next to the silo to unload the hopper; park at the red pump to refuel.
- **Home:** step through the front door into your farmhouse. Go to bed, cook at the stove, read by the window,
  doze by the fire, decorate at the easel, or look through the farm journal at the desk.
- **Selling:** Rosa's market stand east of the house. Prices change daily.
- **Fun:** the one thing to keep up. Sleep, nap, cook, read, sit on the bench or swing,
  cuddle the hens, brush the cows, fish, chat with Rosa.
  A Joyful mood gives +10% sale prices.
- **Seasons:** 7 days each. Frost in winter kills crops outdoors; it's a time to chop wood, build, fish and look after animals (or grow in the greenhouse).
- **Progression:** buy more fields, a water sprayer, a bigger hopper, hens, cows, pigs, sheep and house decorations.
- **Pigs and sheep:** pigs live in the sty north of the coop. Fed pigs (feed, potatoes, carrots or pumpkins) sniff out
  valuable truffles overnight. Sheep graze for free outside winter in the meadow behind the house and grow a fleece
  about every three days: shear them at the gate and sell the wool.
- **Skills:** harvesting, selling, animal chores, fishing, cooking and Rosa's orders give XP.
  You start with 1 skill point and get 2 more every level (4 at every fifth). Spend them in the Farmer menu (K) across five trees:
  Seeds & Soil (unlock carrots, corn, tomatoes, strawberries, pumpkins, sunflowers and lavender, plus
  Rich Compost, Quick-Grow Mix and Golden Tonic fertilizers), Cultivation (faster growth, bigger harvests, cheaper fuel), Husbandry (more eggs and milk, cheaper feed)
  Homestead (better prices, hearty meals, naps, friendships) and Water & Wild (fishing, rowing, foraging and woodcutting). Each skill needs the one above it
  and a minimum level. You start with wheat, potatoes and basic fertilizer. With the fertilizer tool (5) selected,
  Q switches fertilizer type.
  Fill requests on the **order board** beside Rosa's stand: the baker, the school, the inn, the weaver,
  the chef and Rosa each post orders with a due date. Deliveries pay well and build your reputation,
  which raises your sale prices and, at Trusted grower, opens a fourth order slot.
- **Woodcutting and building:** fell grown trees in the woodlot southwest of the fields (look at a tree and press
  interact three times). Stumps sprout and regrow in about six days. Take the lumber to the workbench in the
  woodshed east of the house and build a picnic table by the pond, a compost bin (free fertilizer every morning),
  beehives (honey to sell or deliver), a wood stove (home comfort, brighter winter mornings) and a
  greenhouse whose 12 beds grow any crop in any season, safe from the winter frost. Spare lumber sells as firewood.
- **The greenhouse:** besides the beds it has ten big pots for lemon, fig, banana, pineapple, dragon fruit and vanilla plants, which
  fruit again and again all year. Buy them at the potting bench, along with misters, warm pipes, a peacock chair and butterflies.
  Picking fruit teaches you six new dishes.
- **A living valley:** every morning wild things turn up around the farm, the woodlot and the pond: mushrooms
  (spring, autumn), blackberries (summer, autumn), holly (winter) and fallen branches (lumber). Look for the
  little twinkle in the grass. Mushroom soup and blackberry pie use them. Villagers from the order board walk in
  to Rosa's stand through the day; stop for a chat (Fun +5 once a day each) or give them something they love
  (once a day). Friendship grows from Stranger to Close friend, and good friends write with generous gifts. Ducks paddle on the pond, songbirds
  scatter when you come close, rabbits bolt, butterflies visit the flowers and fireflies come out on warm nights.
- **Visiting the neighbours:** follow the road east past the silo to the signpost. It's a quarter of an hour's walk to
  Applecross Orchard (Mabel), Loomfield (Odessa) or Quint's Kitchen Garden (Arlo). Each has something to help with
  once a day: apple trees to look after, lost lambs to lead home, or a list of vegetables to pick. You're paid,
  fed and sent home with something from the farm, and the first time with a new outfit. They're home from 6am to 8pm.
- **Willowmere village:** the signpost also points to the village, a quarter of an hour away. Go inside Mabel's bakery, the
  Brambly Inn and Odessa's Weaving Shed (open from 9am). Each asks for one thing from the farm every day and pays half as
  much again as the market. Buy a treat, choose wallpaper, rugs and quilts for the farmhouse, have a bowl of soup from
  Arlo's cart, answer Mr. Penhallow's question, make a wish in the fountain, and join the singing at the inn after 6:30pm.
- **Visitors:** every few days a neighbour walks up to your porch with a present. Show them round (they follow you), then
  share a pot of tea in the garden. Ask friends round for tomorrow by talking to them at the market.
- **Birthdays:** each neighbour has one, with a party on the green: a song, a cake, paper hats and presents (worth double
  that day). Find everybody's favourite present on the journal's Friends page. Choose your own birthday at the mirror.
- **Your own horse:** a letter comes on day 4 about gentle cobs looking for a home. Choose one of six at the empty stable
  west of the farm ($1,200), name it, pick its saddle cloth and put flowers in its mane. Whistle with R (d-pad down) and
  it comes to you. Shift gallops, Space jumps, E hops down. Brushing, treats and rides fill its hearts, and each heart
  makes it quicker. It halves the way to the neighbours and the village. Ride the seven jumps in the west meadow
  against the clock for rosettes and a prize each day.
- **The cookbook:** 33 dishes to cook at the stove, each with its own little boost (quick feet, green fingers, angler's luck and
  more) for a few hours. Seven are known from the start; the rest come from levels, friends, fishing and the seasons. Pack up to
  three meals in the lunchbox and eat them anywhere with F. What you cook stands on the kitchen table until morning.
- **Decorate the garden:** press G out on the farm for 37 pieces in several colours, from stepping stones and rose arches to a
  gazebo, a fountain and a wishing well. Put them anywhere on your own land; fences and hedges click together, lamps light at dusk.
- **Furnish the farmhouse:** the easel by the front door has a catalogue of furniture, rugs and pictures. Look at any piece, your
  own bed and table included, and pick it up with E; R turns it, Q changes its colour, X sends it to the attic. Green
  means it fits. You can play the piano, change the record on the gramophone, watch your own fish in the tank and more.
  Every three extra pieces add a little comfort.
- **The room upstairs:** the stairs by the kitchen table go up to a dusty loft. Do it up for $600 and 12 lumber and you get a canopy bed,
  skylights and a second room to furnish. On clear nights after 7pm the telescope shows a star picture to name; there are twelve, three
  a season, and a present for knowing them all.
- **The village festival:** on day 3 of every season the village is out in the square from 11am to 10pm: the Spring Fling, Summer
  Jamboree, Harvest Hop and Winter Warmer. Play ring toss, hook-a-duck and the strength tester, or dance to the band (press the arrows as they
  reach the ring), and swap your tickets for prizes you can't buy, up to a carousel for the garden. From 7pm, send up a sky lantern.
- **Seasonal fairs:** on the last day of every season (days 7, 14, 21 and 28) the valley gathers by Rosa's
  market under bunting and string lights: the Blossom, Midsummer, Harvest and Lantern fairs. Bring a harvest
  basket with one of each good you have; the more kinds, the better the ribbon (bronze, silver, gold, grand
  champion) and the prize money. Rosa writes two days ahead.
- **Shell Cove:** follow the signpost down to the sea. New shells wash up every morning (more after rain), Nell sells ices and
  buys spare shells, and ten kinds of sea fish bite from the beach and the long jetty.
- **The old mine:** borrow Gus's pickaxe and break rocks for copper, iron, silver, gold and eight kinds of crystal, all fresh every
  morning. Break enough and the way down opens: first the Crystal Hollow, then the Starry Deep. Better pickaxes need fewer swings.
- **Fishing:** eighteen kinds in the pond, from minnows to a golden carp. What bites depends on the season, the time of day, the
  weather and where you cast; the fish book in the journal keeps your record of each, with rewards for filling it.
- **Wild things:** eighteen bugs and ten wild animals live round the farm, each with its own season, hour and place. Walk, don't
  jog, to get close: bugs go in the net, and animals hold still for your sketchbook if you do too. Dig where the ground twinkles
  (three fresh spots a day) for twelve buried finds. The nature book in the journal says where and when to look.
- **The village museum:** give Linden one of each bug, sketch, find, shell, crystal and fish, 84 in all. They go on show in the museum, where you
  can walk round and see them: butterflies under glass bells, fish swimming in the big tank. Every wing you finish earns a
  present for the garden, and spares can be sold.
- **The boat:** walk up the dock and row out (steer with the usual walking controls). Some fish
  live only in the deep middle, and rare ones gather where you see ripples. Row back to the dock to step ashore.
- **Rosa's tour:** a new farm starts with an optional tour: twelve short lessons, each with a little video, then you try it
  yourself while an arrow shows where to go. Every video can be watched again under How to play (H, or d-pad up).
- **Valley goals:** 24 long-term milestones in the journal's Stats page (harvests, orders, fish,
  lumber, animals, friends, ribbons, fields, buildings, earnings), each paying a reward the morning after.
- **Mail:** the red flag on the mailbox by the front gate goes up when a letter comes. Neighbours write when a
  season turns, after you fill their orders and now and then just to chat, often with seeds, a little money or
  something from their pantry tucked inside.

## Editing the game
Install Godot 4.3 (free, godotengine.org), choose **Import**, and select this folder's `project.godot`.
All of the game is in `scripts/`:
- `g.gd`: game state, economy, crops, prices, recipes, saving
- `main.gd`: world building, day/night, weather, seasons, controls
- `woodwork.gd`: the woodlot, the woodshed and the things you build there
- `life.gd`: villagers, wildlife and foraging
- `hands.gd`: the first-person hand, its sleeve and the tools it holds
- `wardrobe.gd`: how the farmer looks: hair, hats, outfits, colours, glasses and beards (the pieces are sculpted by `tools/sculpt/wardrobe.py`)
- `sfx.gd`: every sound but the music: footsteps, tools, animals, people murmuring, menus, weather
- `music.gd`: the band: picks a tune for the season, the weather, the hour and where you are
- `sparks.gd`: little bursts of soil, water, seeds, leaves and wood chips as you work
- `portrait.gd`: the living portraits of townspeople in menus, orders and letters
- `folk.gd` also gives townspeople things to carry, umbrellas, scarves and speech bubbles
- The sky in `main.gd` has rainbows the morning after rain, and shooting stars on clear nights
- `animal.gd`: farm animals and their little ones: wandering, naps at night, blinking, looking round, petting
- `tractor.gd`: the tractor, its trim and the four machines
- `home.gd`: inside the farmhouse: the room, its lights and the view from the windows
- `loft.gd`: the room upstairs, dusty or done up, and its telescope (price, first furniture and star pictures in `data/upstairs.json`)
- `arrange.gd`, `furnish.gd`: moving the furniture about, and drawing each piece (catalogue in `data/furniture.json`)
- `garden.gd`, `plot.gd`, `ornaments.gd`: the garden, placing its pieces, and drawing them (catalogue in `data/garden.json`)
- `dishes.gd`: every dish in the cookbook, for its picture and for the kitchen table (recipes in `data/recipes.json`)
- `horse.gd`: the paddock, your horse, riding and the jumping course (prices, coats and times in `data/horse.json`)
- `room.gd`: what every walk-in room shares (walls, windows, lamps, doors); `stable.gd` is inside the barn, `henhouse.gd` inside the coop
- `fair.gd`: the seasonal fair green by the market
- `pond.gd`, `fishes.gd`: the rowing boat, shoals and fish models (kinds in `data/fish.json`; `tools/bake_fish.gd` photographs them for the fish book)
- `cove.gd`, `mine.gd`, `cave.gd`: Shell Cove, the old mine and its three caves (facts in `data/places.json`)
- `wild.gd`, `critters.gd`, `museum.gd`: bugs, wild animals and buried finds, how they look, and the museum they go to (all in `data/creatures.json`)
- `tour.gd`: Rosa's tour for a new farm (lessons and words in `data/tutorial.json`)
- `film.gd`: films the how-to videos in `videos/` by playing the game; run `tools/film.sh NAME...` after a change to how something looks
- `neighbours.gd`: the three neighbours' farms and the signpost that takes you there (words and pay in `data/neighbours.json`)
- `town.gd`, `shop.gd`, `bakes.gd`: the village square, the insides of its three shops, and bread and cakes (words, prices, questions and home styles in `data/town.json`)
- `festival.gd`, `fest_games.gd`: the village festival: stalls, band, dancers and lanterns, and the four games (words, costs and prizes in `data/festival.json`)
- `glasshouse.gd`: the fruit trees and comforts inside the greenhouse (plants and prices in `data/glasshouse.json`)
- `visits.gd`: neighbours who drop in: the walk up the road, following you about, and the tea table (words in `data/visits.json`)
- `party.gd`: birthday parties on the green: the table, cake, balloons and the song (dates, presents and words in `data/birthdays.json`)
- `festive.gd`: each season's own celebration on day 4: the Painted Egg Hunt, Fireworks Night, Pumpkin Night and Snow Day (words and prizes in `data/festivals.json`)
- `props.gd`: roadside dressing: signpost, lamp posts, scarecrows, wheelbarrow, the power line to the farmhouse, and the neighbouring farms and chapel on the hills
- `field.gd`: fields and crops
- `crops.gd`: the crop models
- `nature.gd`: trees, bushes, pines, flowers and pebbles
- `roofs.gd`: the curved, tiled roofs
- `tractor.gd`, `player.gd`, `animal.gd`: vehicles and characters
- `hud.gd`: interface and menus
- `ui.gd`: the menu style: colours, cards, buttons and icon colours
- `b.gd`: 3D model helpers and materials
- `folk.gd`: the people and animals: materials, faces (blinking, looking, talking) and walking.
  Their outfits' colours and faces are in `data/folk.json`; the models are in `models/`
- `look.gd`: overall picture style (light, colour, soft shading)
- `tools/sculpt/`: the scripts that sculpt the models. Only needed to change a shape, not to play or build.
  `tools/studio.gd` takes quick photos of a character
- `audio/`: the original soundtrack and sound effects, generated by `tools/audio/music.py` and `tools/audio/effects.py` (Python + numpy + ffmpeg)
- `textures/`: generated by `tools/gen_textures.py` (Python + numpy + Pillow)

To rebuild the .exe: **Project → Export → Windows Desktop → Export Project**.

## For developers

- **Game content** (crops, prices, animals, skills, recipes, decorations) lives in `data/*.json`. See `data/README.md`.
- **Economy simulator:** `godot --headless --path . --script res://tools/economy_sim.gd -- --runs=300 --days=28`
  prints crop profit per day (with each fertilizer), animal payback times and how five strategies do over many runs.
- **Automated test:** `godot --headless --path . -- --autotest`

### Building the Android APK

You need Godot's Android export templates, `apksigner` and `zipalign` (Android build-tools), and a Java JDK. Set the Android SDK path in Godot's Editor Settings. The release key is not in git: pass it with environment variables:

```
GODOT_ANDROID_KEYSTORE_RELEASE_PATH=android/release.keystore GODOT_ANDROID_KEYSTORE_RELEASE_USER=willowmere GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=... godot --headless --export-release "Android" build/WillowmereAcres.apk
```

Keep `release.keystore` safe: Android only installs an update over the old app if it is signed with the same key. Run the game on a computer with `-- --phone` to try the phone graphics limits.

