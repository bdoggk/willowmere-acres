# Game data

Everything the game sells, grows, unlocks or costs lives in these JSON files.
Edit a number, save, and restart the game (or run the economy simulator). No code changes needed.

If you make a typo, the game tells you which file and line on start-up instead of crashing.
Check your change with the simulator before playing:

    godot --headless --path . --script res://tools/economy_sim.gd

| File | What it controls |
|---|---|
| `crops.json` | Each crop: `days` to grow, `seed` cost, `yield` per plot, `seasons` it can be planted in, `skill` that unlocks it (none = available from the start). `nx`/`nz` = how many plants are drawn per plot. |
| `items.json` | Base sell price of everything (crops, eggs, milk, wool, truffles, fish). Daily market prices move between 80% and 125% of this. `"fish": true` marks pond catches, `"forage": true` things you find growing wild. |
| `fertilizers.json` | `price` per bag, `grow` = extra days of growth each night, `bonus` = extra crops at harvest, `skill` that unlocks it. |
| `animals.json` | `price`, `max` you can own, `feed` scoops eaten per day, `feed_alt` = crops they eat when there's no feed, `product` and how many per day (`per_day`; below 1 = a chance), `skill_bonus` = extra output from a skill. Sheep with `"grazes": true` eat free outside winter. |
| `economy.json` | Starting money, feed and paint prices, hopper upgrade, chance of rain per season. |
| `fields.json` | The farmland you can buy: size in plots (`cw` x `ch`) and price. |
| `implements.json` | Tractor implements and their prices. |
| `skills.json` | The skill trees: branch, level needed (`lvl`), skill needed first (`req`), position in the tree (`pos` = column, row), text. |
| `recipes.json` | The cookbook. `recipes`: what goes in (`need`), what it gives back, its `perk` and for how many `hours`, how you `learn` it and how it looks. Also the `perks`, the `rewards` for trying many dishes, and the size of the `lunchbox`. |
| `decor.json` | Home decorations and house paint colours. |
| `dialogue.json` | Rosa's chit-chat lines. |
| `orders.json` | The order board by the market: reputation `tiers` (name, points needed), `price_bonus_per_tier` (sale price bonus per standing), `pay` / `pay_per_tier` (reward = goods' worth x this), and the `customers` who post orders (name, place, `likes` = items they ask for, `notes` = the line pinned with the order).. Customers with a `visit` hour also walk to the stand each day: `look` = shirt, trousers, hair and skin colours, hat, apron; `chat` = what they say. |
| `letters.json` | The mailbox. `welcome` arrives on day 2, `season` holds one letter per season (spring, summer, autumn, winter) for its first morning, `thanks` one per order-board customer for the morning after you fill their order (always the first time, then with chance `thanks_chance`), and `chatter` is picked at random every `chatter_every` [min, max] days. Each letter has `from` (a customer id from orders.json), `title`, `body` and an optional `gift`: `{"seeds": crop, "n": count}`, `{"item": item, "n": count}` or `{"money": amount}`. Locked crops come as wheat seeds instead. `friends` = each villager's letters for when your friendship with them reaches `at` points (a chat gives 3 a day, a gift of something on their `likes` list 8). |
| `festival.json` | The village festival: which `day` of each season, hours, each season's name, colours and food, what the `games` cost, the `prizes` and their `tickets`, and the letter that announces it |
| `glasshouse.json` | The greenhouse's fruit plants (`price`, `first` and `every` in days, `n` fruit a time) and comforts |
| `festivals.json` | The seasonal fair: which `day_of_season` it falls on, `open`/`close` hours, the `fun` it gives, ribbon `tiers` (`kinds` of goods needed, `name`, `prize`), one entry in `fairs` per season (`name`, `desc`) and the `letter` Rosa sends two days before (`{fair}` becomes the fair's name). |
| `visits.json` | Neighbours who drop in: how often, what they bring, what they ask to see and what they say |
| `birthdays.json` | Party hours and rewards, and for each neighbour: `season` and `day` of their birthday, `fav` (the present they love best), its `hint`, what they say, the `letter` that goes out two days before and the `card` they send on yours |
| `town.json` | The village: opening hours, what each shop `buys` and says, its `treats`, the soup cart, the fountain's `wishes`, the school `quiz` (put the right answer first; the game shuffles them), the evening `song`, and the `styles` of wallpaper, rug and quilt. The first style of each kind is what the house comes with. `want_pay` is how many times the market price a shop pays |
| `horse.json` | Your horse: `price`, the `letter`, `coats`, `names`, saddle `cloths`, flowers for the mane, the `treats` it likes, and the jumping `course` (`laps`, seconds for `gold` and `silver`, seconds added per `fault`, `pay` for the first clear round each day) |
| `furniture.json` | Furniture for the farmhouse. `pieces`: `kind` (floor, rug or wall), `size` in metres, `tall` (how much you bump into), `cols` (its colours), `keep` (can't be put away), `high` (headroom it needs upstairs, if more than `tall`), `use` (what you can do with it; `fun` counts once a day). `start` is how the house looks when you move in. A new `id` needs a function of the same name in `scripts/furnish.gd` and a picture in `icons/furniture/` |
| `upstairs.json` | The room upstairs: what it costs to do up (`price`, `wood`), the furniture it `start`s with, its own wallpaper, the `telescope`'s hours, the `stars` (one `season` each; `lines` join the stars, from 0 to 1 across and down; `not` are the wrong guesses) and the `prizes` for knowing `n` of them |
| `garden.json` | The garden. `pieces`: `kind` (floor or rug), `size`, `tall`, `solids` (the parts you bump into), `cols` and `use`, as for the furniture. `full` is how many fit on the farm. |
| `goals.json` | Valley goals in the journal: `title`, `desc`, the `kind` of progress counted (harvested, orders, fish, wood, built, foraged, friends, gold_ribbons, ribbons, fields, animals, earned, skills, teas, parties, wants, clear_rounds, horse_hearts, home_pieces, dishes, garden_pieces, nature, museum, rocks, shells), the `target` and the `reward` paid the next morning. Keep each `id` once it has shipped: saves remember goals by id. |
| `fish.json` | What bites in the pond and when: `weight` (how common), `seasons` (0 spring to 3 winter), `hours`, `weather`, `deep` (needs the boat), `rare` (gathers in the ripples), `size` in cm, the `hint` in the fish book and the `look` that paints the model. Every kind also needs an entry in `items.json`. `rewards` are [kinds caught, money]. |
| `creatures.json` | Wild things and the museum. `creatures`: `group` (bugs, animals, finds, shells, gems), when and `where` they live (`seasons`, `hours`, `weather`), how they `move`, `weight` (how common), `rare`, `price` for a spare, `hint` in the nature book and `note` in the museum. `digs` is how many twinkling spots a day. `thanks` is paid for each exhibit, `rewards` are [exhibits given, money], and each of the `wings` gives a garden `piece` when it is full. A new creature needs a model in `scripts/critters.gd` and a picture in `icons/nature/` |
| `places.json` | Shell Cove and the old mine: when they open, what Nell and Gus say and sell, how many `shells` a day, and the mine's `levels` (`needs`: rocks broken before the way down opens, `rocks` a day, `gem` chance, `ores`) and `picks`. Sea fish are in `fish.json` with `"sea": true`. |
| `tutorial.json` | Rosa's tour (`tour`: lessons in order), each lesson's words, keys, video and task, and the `gift` at the end. |
| `builds.json` | Woodcutting: `swings` per tree, game `minutes` per swing, lumber per tree (`wood_min`..`wood_max`), `regrow_days`, `firewood_price` per lumber. `projects` = what the workbench builds: `wood`, `price`, `desc`. The project ids are used by the game, so change numbers and text but keep the ids. |

Skill *effects* (what "Green Thumb" actually does) are game rules and live in `scripts/g.gd`.
