# The Fairy Ring Bakery: game concept

*Working title.* A storybook bakery cottage at the edge of an enchanted wood, open at
twilight. You grow magical ingredients, bake glowing treats, and grant the wishes of the
fairy-tale folk who live in the wood.

## What makes it different

A plain "buy, bake, sell, upgrade" bakery already exists on Roblox. Three twists set this one apart:

1. **Your own garden.** Everyday basics (Flour, Rice Flour, Butter, Eggs, Milk, Sugar, Honey)
   come from the pantry. The special ingredients come from your garden beds: Strawberries,
   Red Beans, Cocoa Beans, Pistachios and Matcha. Crops keep growing while you're away.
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
in a ring around the town market, so the market is a short walk from every front gate. Each player spawns on the welcome rug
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
| Wishing Well 💌 | Middle of the town market square | Grant or decline wish letters |
| Recipe Spellbook 📖 | Glowing book on a lectern | Learn new treats |
| Cottage Plans 🏡 | Planner desk | Upgrades |

## Treats

| Treat | From | Needs | Wishes to unlock |
|---|---|---|---|
| 🍞 Country Bread | France | Flour, Milk | starter |
| 🥧 Strawberry Tart | France | Flour, Butter, Sugar, Strawberries | 1 |
| 🍈 Melonpan | Japan | Flour, Sugar, Butter, Eggs | 3 |
| 🍡 Red Bean Mochi | Japan | Rice Flour, Sugar, Red Beans | 6 |
| 🐚 Conchas | Mexico | Flour, Butter, Sugar, Cocoa Beans | 10 |
| 🌸 Macarons | France | Eggs, Sugar, Pistachios, Strawberries | 15 |
| 🍯 Baklava | Turkey and the Middle East | Flour, Butter, Honey, Pistachios | 22 |
| 🍰 Matcha Strawberry Shortcake | Japan | Flour, Eggs, Milk, Sugar, Matcha, Strawberries | 30 |

Names are the real names players already know. The fairy tale lives in the world, the
customers and the glow, not in confusing ingredient names.

Each treat has its own glow colour (in `Recipes.luau`) used for its sparkles, light and UI accent.

## Upgrades

Another Clay Oven, Fire Sprite Helpers (faster baking), New Garden Bed, Fairy Rain
(faster growing), Moth Queen's Blessing (Enchanted chance), Glass Cloche Window (+sell
price), Fairy Lights & Wildflowers (+sell price).

## Furniture, rooms and visitors

Glimmer buys furniture (60 to 260) and whole new rooms (Reading Loft 900, Sunroom 1500,
Tea Room 3000). Everything adds comfort; café tables and the bigger rooms add seats.
Fairy-tale visitors walk in on a timer and order a treat you have in the shop window. They
are public-domain storybook folk drawn in our own look: Red Riding Hood, a woodcutter, a
gingerbread man, a bear, a frog prince, a fairy godmother, a cat in boots and Goldilocks.

## Ideas for later (not built yet)

- Each customer has a friendship meter; at max they gift a decoration or a rare seed.
- Seasons in the wood (bluebell spring, harvest autumn, frost-fair winter) with limited treats.
- Enchanted treats with small effects when a player eats one (float, glow trail, tiny size).
- Per-player cottage plots, decorated freely.
