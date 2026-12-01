# Moonflour Hollow: game concept

*Working title.* A storybook bakery cottage at the edge of an enchanted wood, open at
twilight. You grow magical ingredients, bake glowing treats, and grant the wishes of the
fairy-tale folk who live in the wood.

## What makes it different

A plain "buy, bake, sell, upgrade" bakery already exists on Roblox. Three twists set this one apart:

1. **The enchanted garden.** Everyday basics (Moonflour, Meadow Butter, Bluebird Eggs, Cloud
   Milk, Star Sugar, Wild Honey) come from the peddler's cart. The magic comes from your own
   garden beds: Moonpetals, Starberries, Dewdrops, Briar Roses, Glowcaps, Frostmint and Golden
   Apples. Crops keep growing while you're away.
2. **Wish letters.** Storybook customers drop letters into the wishing well: Sir Puddle (a
   frog who swears he is a prince), Pip the Mouse Knight, the Moth Queen, Old Bramble the
   hedge witch, Granny Wren, Bruin the sleepy bear, Nettle the pixie courier, Lady
   Thistledown the runaway princess and Mossback the shy bridge troll. A wish pays about 1.75x
   what the shop window would.
3. **The story moves you forward.** Each page of the recipe spellbook needs glimmer *and* a
   number of wishes granted. You can't just grind coins; you have to help the wood.

On top of that, any bake can come out **Enchanted** 💫 (5% to start, more with the Moth
Queen's Blessing). Enchanted treats sell for 3x and glow in the shop window.

## Core loop

Garden + peddler → Enchanted mixing pot → Clay oven → (sometimes Enchanted!) → Wishing well
or Shop window → Spellbook and Cottage plans.

The world is a neighborhood of identical cottages, one per player (6, matching Max Players),
in two rows facing each other across a village green. Each player spawns on the welcome rug
inside their own cottage, which is a warm log cabin with fairy lights dangling from the
rafters, and starts with exactly the same things as everyone else: the same glimmer and
ingredients, **one enchanted mixing pot and one clay oven**. Their name hangs over the door
and only they can use the stations inside; neighbours can visit. Mixing takes a
few seconds (the spoon stirs by itself); then the batter is poured into a free clay oven.

| Station | In the world | What it does |
|---|---|---|
| Peddler's Cart 🧺 | Pantry cabinets, back-left | Buy everyday basics |
| Enchanted Garden 🌱 | Raised beds outside, right | Plant seeds, harvest magic crops |
| Mixing Pot 🥣 | Your kitchen nook (left wall) | Mix ingredients into batter |
| Clay Ovens 🔥 | Your kitchen nook, beside the pot | Bake the batter, collect treats |
| Shop Window 🧁 | Counter with glass cloches | Sell everything |
| Wishing Well 💌 | Stone well outside, front left | Grant or decline wish letters |
| Recipe Spellbook 📖 | Glowing book on a lectern | Learn new treats |
| Cottage Plans 🏡 | Planner desk | Upgrades |

## Treats

| Treat | Needs | Wishes to unlock |
|---|---|---|
| 🍞 Moonflour Loaf | Moonflour, Moonpetals | starter |
| 🥧 Starberry Tartlet | Moonflour, Butter, Sugar, Starberries | 1 |
| 🍯 Honey Dewdrop Buns | Moonflour, Honey, Milk, Dewdrops | 3 |
| 🌸 Rosebriar Macarons | Eggs, Sugar, Briar Roses | 6 |
| 🍄 Glowcap Toadstool Tart | Moonflour, Butter, Eggs, Glowcaps | 10 |
| ☁️ Frostmint Cloud Meringues | Eggs, Sugar, Frostmint | 15 |
| 🍰 Golden Apple Cake | Moonflour, Eggs, Butter, Honey, Golden Apples | 22 |
| 🎂 Wishing Star Cake | lots, including three garden crops | 30 |

Each treat has its own glow colour (in `Recipes.luau`) used for its sparkles, light and UI accent.

## Upgrades

Another Clay Oven, Fire Sprite Helpers (faster baking), New Garden Bed, Fairy Rain
(faster growing), Moth Queen's Blessing (Enchanted chance), Glass Cloche Window (+sell
price), Fairy Lights & Wildflowers (+sell price).

## Ideas for later (not built yet)

- Customers walk up to the cottage as NPCs, with their wish letter in a speech bubble.
- Each customer has a friendship meter; at max they gift a decoration or a rare seed.
- Seasons in the wood (bluebell spring, harvest autumn, frost-fair winter) with limited treats.
- Enchanted treats with small effects when a player eats one (float, glow trail, tiny size).
- Per-player cottage plots, decorated freely.
