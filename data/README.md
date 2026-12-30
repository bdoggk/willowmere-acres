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
| `recipes.json` | Cooking: ingredients needed, Hunger and Fun restored. |
| `decor.json` | Home decorations and house paint colours. |
| `dialogue.json` | Rosa's chit-chat lines. |
| `orders.json` | The order board by the market: reputation `tiers` (name, points needed), `price_bonus_per_tier` (sale price bonus per standing), `pay` / `pay_per_tier` (reward = goods' worth x this), and the `customers` who post orders (name, place, `likes` = items they ask for, `notes` = the line pinned with the order).. Customers with a `visit` hour also walk to the stand each day: `look` = shirt, trousers, hair and skin colours, hat, apron; `chat` = what they say. |
| `letters.json` | The mailbox. `welcome` arrives on day 2, `season` holds one letter per season (spring, summer, autumn, winter) for its first morning, `thanks` one per order-board customer for the morning after you fill their order (always the first time, then with chance `thanks_chance`), and `chatter` is picked at random every `chatter_every` [min, max] days. Each letter has `from` (a customer id from orders.json), `title`, `body` and an optional `gift`: `{"seeds": crop, "n": count}`, `{"item": item, "n": count}` or `{"money": amount}`. Locked crops come as wheat seeds instead. `friends` = each villager's letters for when your friendship with them reaches `at` points (a chat gives 3 a day, a gift of something on their `likes` list 8). |
| `festivals.json` | The seasonal fair: which `day_of_season` it falls on, `open`/`close` hours, the `fun` it gives, ribbon `tiers` (`kinds` of goods needed, `name`, `prize`), one entry in `fairs` per season (`name`, `desc`) and the `letter` Rosa sends two days before (`{fair}` becomes the fair's name). |
| `goals.json` | Valley goals in the journal: `title`, `desc`, the `kind` of progress counted (harvested, orders, fish, wood, built, foraged, friends, gold_ribbons, ribbons, fields, animals, earned, skills), the `target` and the `reward` paid the next morning. Keep each `id` once it has shipped: saves remember goals by id. |
| `builds.json` | Woodcutting: `swings` per tree, `energy` and game `minutes` per swing, lumber per tree (`wood_min`..`wood_max`), `regrow_days`, `firewood_price` per lumber. `projects` = what the workbench builds: `wood`, `price`, `desc`. The project ids are used by the game, so change numbers and text but keep the ids. |

| `preserves.json` | The preserves shed's machines (built at the workbench as `preserves` in `builds.json`): `inputs` = the recipes it takes, tried in order (`{"item": count}` per batch), `output` = what it makes (one per batch, overnight), `cap` = most batches a night. Goods kept for board orders are never used. |
| `orchard.json` | The orchard east of the East field: `grow_days` until a young tree bears, and one row of three plots per entry in `trees` (`price` of a young tree, `fruit` it bears, the `seasons` it fruits in, `per_day` fruit added each morning up to `cap`). |
| `sprinklers.json` | Sprinklers for a field, put in at the valve by its north-west corner: `wood` and `price`, and the game minutes they spray (`spray_from`, `spray_to`; 360 = 6:00). |
| `birthdays.json` | Each villager's birthday (`season`, `day` 1 to 7; ids from orders.json), `gift_mult` = how many times a birthday gift counts, and the `lines` they say when you remember. Rosa gets cake instead. |

Skill *effects* (what "Green Thumb" actually does) are game rules and live in `scripts/g.gd`.
