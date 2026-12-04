# The Fairy Ring Bakery style guide

Built from the two Pinterest moodboard images (a sage-and-cream cottage kitchen and a warm,
wood-panelled bread shop at dusk), then pushed into a fairy tale. The feeling we want:
**a storybook cottage at twilight, where the bread glows a little.** Warm and handmade first,
magical second. Never neon-arcade, never shiny plastic, never busy.

## 1. Colour palette

All colours live in `src/shared/Config/Palette.luau`. Use the names, not raw RGB.

**Cottage (from the moodboard)**

| Name | RGB | Where |
|---|---|---|
| Cream | 246, 232, 210 | Plaster walls, toadstool stems |
| Butter | 252, 244, 226 | Cards, cake stands, button text |
| Parchment | 236, 220, 192 | UI panels, sacks, pages, wish letters |
| Sage / SageDark | 165, 182, 140 / 108, 126, 88 | Cabinets, wainscot, primary buttons |
| Gingham | 196, 214, 200 | Counter skirts, rugs |
| Oak / Walnut | 202, 158, 110 / 114, 80, 56 | Floors, shelves / timber frame, desks |
| Crust | 204, 140, 80 | Bread |
| Chalkboard / Chalk | 46, 50, 46 / 244, 238, 228 | Menu boards |
| Bulb | 255, 204, 140 | Every warm light |

**Storybook (new)**

| Name | RGB | Where |
|---|---|---|
| Thatch | 198, 164, 104 | Roofs |
| Stone | 176, 166, 154 | Hearth oven, chimney, well, stepping stones |
| Moss / Leaf | 92, 120, 72 / 78, 112, 64 | Lawn, bushes, sprouts |
| Soil | 96, 70, 52 | Garden beds |
| Rose / RoseDeep | 234, 172, 182 / 194, 108, 128 | Front door, flowers, toadstool caps |
| Lavender | 184, 166, 218 | Wishing well glow, flowers, wish rows |
| Toadstool | 198, 74, 66 | Big red mushroom caps (sparingly) |
| Gilt | 214, 176, 100 | Storybook gold trim on all UI |
| Starlight | 255, 226, 150 | Sparkles, fireflies, panel titles |
| Moonglow | 232, 230, 255 | Silver glow, toast text |
| Twilight / NightInk | 70, 64, 112 / 42, 40, 66 | Panel headers, toasts |
| Ink | 78, 58, 56 | All body text on parchment |

Rule of thumb: about 55% cream/parchment/wood, 20% greens, 15% thatch and stone,
10% magic (rose, lavender, glow). Magic colours are accents: the more you use them, the less
magical they feel.

## 2. Materials

- **Walls:** Cream Plaster, Sage Wood wainscot inside, dark Walnut timber beams outside.
- **Roofs:** Thatch-coloured, thick and soft (placeholder uses Grass material).
- **Stone:** Cobblestone for the hearth, chimney and well; Slate for stepping stones.
- **Fabric:** Gingham skirts and rugs; linen sacks.
- **Treats:** built from several small parts in `World/TreatModels`, matte SmoothPlastic,
  soft rounded edges (a disc with a squashed dome on top), warm baked colours (Dough,
  GoldenCrust, CrustDark, Chocolate) plus pastel icing, sprinkles and chips, like the pink
  cookie tray in Seojin's inspiration photo. Each treat gets one small fairy-tale touch (a gold
  star, a dewdrop, a toadstool cap). On display they sit on a cake stand under a glass cloche
  (75% transparency) with a soft light in the treat's glow colour.
- **Neon:** only for things that are actually glowing: bulbs, fire, windows at night,
  glowcaps, blooms in the garden, the wishing well water.
- **Avoid:** Metal on large surfaces, pure white, pure black, saturated primary colours.

## 3. Lighting and atmosphere

- Time of day: twilight (ClockTime about 18.9). Lavender sky, warm windows.
- Atmosphere: soft lilac haze (density about 0.3) so the wood fades into the distance.
- Interior: a log cabin. Fairy lights swag along every rafter with strands dangling down
  (mostly warm white, a few rose, lavender and starlight bulbs; about a third twinkle slowly
  on the client). A stone fireplace and the clay ovens give orange firelight.
- Exterior: cool magic lights (lavender well, mint and silver glowcaps) against warm windows.
- Fireflies drift across the whole lawn (one big box ParticleEmitter, Starlight colour).
- Post-processing: gentle bloom (threshold about 1.1) so neon glows softly; a faint rosy tint.
  Set in `BuildBakery.applyLighting`.

## 4. Magic, but gentle

- Sparkles are small, slow and brief. A "Sparkle" ParticleEmitter on each station puffs when
  something magical happens (a bake finishes, a crop is harvested, a wish is granted).
- Treats on display shimmer slowly (1 to 2 particles per second).
- Smoke from the chimney is pale lilac, not grey.
- No screen shake, no flashing, no loud bursts.

## 5. Props that sell the vibe

- Thatched cottage with a round window on each side of an open rose-pink door, flower boxes.
- Inside: honey and oak log walls, dark rafters and a plank ceiling, a stone fireplace with a
  mantel and the Enchantments chalkboard, little gingham-curtained windows, dried flowers
  hanging upside down from the rafters.
- Each player's kitchen nook: a sage counter with a gingham skirt, an enchanted mixing pot
  (dark sage glaze, gilt band and rim, wooden spoon, hovering stars, batter that glows in the
  treat's colour) and a terracotta clay oven on a stone plinth with painted flowers.
- Raised garden beds with a cream picket fence and a hand-painted sign.
- Wishing well with a tiny thatched roof and paper wish letters floating over glowing water.
- Giant red-and-cream toadstools, clusters of glowcaps, flowering bushes.
- Inside: everything from the original moodboard (open oak shelves, hanging plants, chalkboard
  menus, gingham) plus glowing jars and a spellbook on a lectern.

## 6. UI

- **Panels:** Parchment background, Gilt outline (3px), 18px corners.
- **Panel header:** Twilight band, title in **Fondamento** (storybook calligraphy) in Starlight.
- **Cards:** Butter with a Parchment border. Magical things (ready treats, Enchanted goods,
  learned recipes) get a border in that treat's glow colour; wishes get Lavender.
- **Buttons:** SageDark with Butter text in **Fredoka One**. Disabled buttons are Parchment
  with Walnut text.
- **Body text:** Gotham Medium in Ink. Flavour lines in Source Sans Italic, Walnut.
- **Window:** one storybook window with a tab sidebar (icon + name, icons only on phones),
  a Twilight title bar with three dots, a name tag and a big Rose ✕ close button. Backspace
  and gamepad B close it too. It fits between the top of the screen and the dock. On phones
  the dots and name tag hide and the title shrinks. Drag it by the title bar. The layout
  borrows from WindUI's look; the code is our own.
- **Rows:** title and subtitle wrap and the row grows to fit; on narrow rows the buttons drop
  to their own line under the text. Buttons are at least 40px tall (small ones 44x40).
- **Countdowns:** timers update their text in place; a tab is only rebuilt when a timer runs
  out or something it shows changes, so buttons never jump under a finger.
- **Instructions:** write "{e}" (press E / press X / tap its bubble) instead of "press E" in
  client text, via client/InputHints, so it fits keyboard, gamepad and touch.
- **Notifications:** Twilight cards that slide in at the bottom-right and stack, with a Gilt
  timer bar along the bottom.
- **Popups:** a dimmed screen and a Parchment card with icon, Fondamento title and buttons.
- **HUD:** a top-left column: Butter pills with Gilt borders for ✨ glimmer and 💌 wishes
  granted, the day clock, and the Garden / Home / Market travel buttons. The dock along the
  bottom is a row of Sage buttons with Gilt borders; the open menu's button turns Butter with a
  thicker ring and a gilt pip under it.
- Fondamento is for titles only, never for small text.
- Icons: emoji placeholders for now. Replace with hand-drawn, watercolour-style icons later.
- Keep screens calm: one panel at a time, short gentle tweens only.

## 7. Modelling notes for Blender

- Chunky, rounded, slightly wonky shapes, like illustrations in a picture book. Bevel everything.
- Flat colour or very simple painted textures from the palette; no photo textures.
- Treats should be a little oversized and very readable from a distance.
- Real-world-ish scale: counters about 3.5 studs high, doors about 9 studs.
- Export as FBX, one prop per file, origin at the base centre.
- To hook a model into gameplay, give one of its parts a `BakeryStation` attribute
  (`Pantry`, `Garden`, `Display`, `Wishes`, `Recipes` or `Upgrades`) and a
  ProximityPrompt. The pot and oven are per player and built in code (`World/Equipment`); a
  custom Bakery model only needs one part with a `KitchenNook` attribute where they go
  (on the floor against a wall, front face pointing into the room). Add a ParticleEmitter named `Sparkle` (Rate 0) for the magic puff.
