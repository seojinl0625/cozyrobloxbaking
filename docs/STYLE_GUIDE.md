# Cozy Bakery style guide

Built from the two Pinterest moodboard images: a sage-and-cream cottage kitchen and a warm,
wood-panelled bread shop at dusk. The feeling we want: **a quiet evening bakery that smells
like fresh bread.** Soft, warm, a little handmade. Never neon, never shiny, never busy.

## 1. Colour palette

All colours live in `src/shared/Config/Palette.luau`. Use the names, not raw RGB.

| Role | Name | RGB | Where |
|---|---|---|---|
| Walls, panels | Cream | 246, 232, 210 | Plaster walls, UI panel background |
| Highlights | Butter | 250, 241, 222 | Cards, oven body, button text |
| Paper | Parchment | 235, 220, 196 | Flour sacks, card borders |
| Cabinets | Sage | 171, 181, 138 | Cabinets, wainscot, UI headers |
| Buttons | SageDark | 122, 135, 96 | Primary buttons, trim |
| Accent | DustyTeal | 92, 140, 136 | Pans, kettles, small props |
| Light wood | Oak | 205, 160, 112 | Shelves, floors, counters |
| Dark wood | Walnut | 122, 84, 56 | Frames, outlines, desk |
| Bread | Crust | 196, 132, 74 | Loaves and baked goods |
| Fabric | Gingham | 196, 214, 200 | Sink skirts, counter cloths, rugs |
| Plants | Leaf | 86, 122, 70 | Trailing pothos, potted herbs |
| Flowers | Lavender | 164, 146, 196 | Small bundles on counters |
| Pop | Berry | 196, 72, 72 | Strawberries, a red notebook. Use sparingly |
| Signs | Chalkboard | 46, 50, 46 | Menu boards, toast messages |
| Sign text | Chalk | 240, 236, 226 | Text on chalkboards |
| Body text | Ink | 74, 56, 44 | All UI text on cream |
| Light | Bulb | 255, 204, 140 | Every light source |

Rule of thumb: about 60% cream/butter, 25% wood, 10% sage, 5% everything else.

## 2. Materials

- **Walls:** Plaster in Cream, with a Sage wood wainscot along the bottom third.
- **Wood:** WoodPlanks for floors, Wood for shelves and cabinets. Keep the grain visible.
- **Fabric:** Gingham (green-white or cream-white check) for skirts under sinks and on
  counter fronts. Linen-look for bread cloths and sacks.
- **Bread:** Sand or matte materials in Crust tones, slightly rounded. No glossy bread.
- **Glass:** jars and display cases at 50 to 60% transparency, never fully clear.
- **Avoid:** Neon (except light bulbs), Metal on large surfaces, pure white, pure black.

## 3. Lighting

- Time of day: early evening (ClockTime around 18.5), so windows read as dusk blue against
  warm interiors.
- Every light is warm Bulb amber. Exposed bulbs on wall sconces or sagging string lights.
- Ovens glow orange from inside.
- Post-processing: light warm tint, gentle bloom on bulbs, a touch less saturation.
  Set in `BuildBakery.applyLighting`.

## 4. Props that sell the vibe

- Open oak shelves with brackets, stacked with jars, cookbooks, and bowls.
- Trailing plants hanging from shelves and ceiling corners.
- Chalkboard menus in walnut frames with hand-lettered style text.
- Rustic bread displays: loaves on wooden trays, small price tags, wicker baskets.
- Vintage cream stove, a kettle, wooden spoons in a crock, a little lavender.
- A gingham or patterned rug on a checker or wood floor.

## 5. UI

- Panels are Cream with a Walnut outline and 18px rounded corners. Headers are Sage.
- Cards inside panels are Butter with a soft Parchment border.
- Primary buttons are SageDark with Butter text. Disabled buttons fade to Oak.
- Fonts: **Fredoka One** for headings and buttons (soft and round), **Gotham Medium** for
  body text.
- Messages (toasts) look like little chalkboards: Chalkboard background, Chalk text.
- Icons: emoji placeholders for now. Replace with hand-drawn style icons later.
- Keep screens calm: one panel at a time, no flashing, short gentle tweens only.

## 6. Modelling notes for Blender

- Chunky, slightly rounded shapes with bevels. Low-poly but soft, not sharp.
- Flat colour or very simple textures from the palette above; no photo textures.
- Real-world-ish scale: counters about 3.5 studs high, doors about 8 studs.
- Export as FBX, one prop per file, origin at the base centre.
- To hook a model into gameplay, give one of its parts a `BakeryStation` attribute
  (`Pantry`, `Oven`, `Display`, `Recipes` or `Upgrades`) and a ProximityPrompt.
