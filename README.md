# The Fairy Ring Bakery

Store art (thumbnail and three previews) is in [`marketing/`](marketing/); the UI and signs follow its look (see docs/STYLE_GUIDE.md).

A cozy, fairy-tale Roblox baking game. Run a storybook bakery cottage at the edge of an
enchanted wood: grow magical ingredients, bake glowing treats, and grant the wishes of the
folk who live in the wood. See [docs/CONCEPT.md](docs/CONCEPT.md) for the full concept and
[docs/STYLE_GUIDE.md](docs/STYLE_GUIDE.md) for the look.

## Core loop

1. **Peddler's Cart**: one wooden cart for the whole server, just inside the Town Market arch,
   with every basic ingredient on it
   as a real object (a flour sack, rice flour, butter on a board, a basket of eggs, milk
   bottles, a jar of sugar cubes, a honey pot). Walk up to one and press **E** to buy one.
2. **Enchanted Garden**: plant seeds for strawberries, red beans, cocoa, pistachios and matcha.
   They keep growing while you're away, and you can watch them grow: each crop is its own
   plant (a strawberry clump, a bean vine up a cane, a cocoa tree, a pistachio tree, a tea
   bush) that goes from seeded soil to sprout, young plant, flowers and finally fruit. A tag
   over each bed shows the time left. Press **E** at a ripe bed to pick it.
3. **Enchanted Mixing Pot**: choose a recipe with the recipe toggle, drop each ingredient into
   the pot one at a time (they tumble in with a splash), then stir it into batter.
4. **Clay Oven**: bake the batter. Sometimes it comes out **Enchanted** 💫 and sells for 3x.
5. **Wishing Well**: storybook customers leave wish letters. Granting one pays more than
   selling, and counts towards unlocking new recipes.
6. **Shop Window**: sell everything else.
7. **Recipe Spellbook**: learn new treats with glimmer once you've granted enough wishes.
8. **Cottage Plans**: upgrades (more clay ovens and garden beds, faster baking and growing,
   better Enchanted chance, higher prices).
9. **Furniture & Rooms**: spend glimmer on furniture (a sleepy cat, lemon tree, armchair,
   bookshelf, café table, grandfather clock, chandelier) and on new rooms that grow the
   cottage (a reading loft, a glass sunroom, a thatched tea room). Bought pieces appear in
   your own cottage. Each adds **comfort** (visitors come more often and tip more) and some add
   **seats** (more visitors can wait at once).
10. **Fairy-tale visitors**: every 20 to 35 seconds or so (sooner with more comfort), a visitor
   walks up the lane, through your gate and to your counter: Red Riding Hood, a woodcutter, a
   gingerbread man, a bear, a frog prince, a fairy godmother, a cat in boots, Goldilocks. Their
   order floats over their head with a patience bar. Press E to serve them from your shop window
   for 25% more than the window price (VIPs pay 2.5x), plus a comfort tip. If they wait too
   long, they leave.

Inside, the cabin isn't a plain box: a bay window seat, a stone inglenook by the fireplace,
an L-shaped kitchen nook, and side doors that open onto the sunroom and tea room once bought.

The world is a little village of identical cottages in a ring around the town market, each
front gate a short walk down a cobbled path to the stalls and the wishing well (a ring road
with lamps and bunting joins the gates). Each player gets their own cottage, with
their name on the sign over the door, and spawns inside it: a log cabin with fairy lights
dangling from the rafters, their own enchanted mixing pot and clay oven, and every other
station. Everyone starts with the same glimmer and ingredients. There are 6 cottages
(`Constants.PlotCount`), so set **Max Players to 6** in Game Settings. You can walk over and
visit a neighbour, but only the owner can use a cottage's stations.

**Day and night:** an 8 minute day and a 2 minute night (`Constants.DaySeconds`,
`NightSeconds`), with the sky and light easing between them and a clock on the HUD. At night
the shop is closed (no visitors, the shop window won't sell, the board by the gate says
"Closed for the night"), but the garden keeps growing, ovens keep baking, and you can shop
at the market and set out decorations.

**Town market:** every stall can be shopped at: walk up and press E. Stock changes every
4 minutes (`Constants.MarketRestockSeconds`) and each offer has a per-player limit per restock.
Stalls sell ingredient bundles and decorations, and often a ⭐ limited-edition decoration
(Config/Market, Config/Decor). Decorations stand on six spots in your cottage; set them out or
put them away from the Furniture & Rooms tab. They add comfort while set out.

**Treats you can hold:** every treat in your shop window is also a Tool, using the same model
as the treats under the glass cloches. They sit in a small treat row just above the bottom
bar (client/TreatBar replaces Roblox's default hotbar so the bottom bar can sit at the very
bottom). Tap a treat or press 1 to 9 to hold it, then press **E** at a showcase to set it inside. Empty-handed, E fills the case with a mix.

**Baking moves:** when you mix, your avatar stirs with a big wooden spoon; when you pour batter
into an oven, it tips a ceramic batter jug with a glowing stream (props welded to the hand,
arm moved by client/Gestures, no animation uploads needed).

**Glass showcases:** whimsical glass cases in a neat row along the counter beside the register (carved walnut base, curved glass
top, fairy lights, a moon on top). Press **E** at a case to fill it from your shop window; the
treats sit inside on little shelves. Visitors walk to a case, pick a treat (their favourite if
it's there), carry it to the counter and pay by themselves. If the cases are empty they order
at the counter, but keep watching the cases: the moment you set a treat in one, they go and
fetch it themselves and pay, so you never have to hand anything over. Buy more cases (up to 4) and bigger shelves (4, 6 or 8 treats per
case) from the Shop Window tab or Cottage Plans.

**Shop helpers:** hire woodland helpers with glimmer in the 🍳 Staff tab. Each wears their own
cute apron, stands at their post in your cottage, and has one skill (their name tag shows what
they just did):
- 🍳 Pip the Baker's Apprentice (400): mixes your last recipe and pours ready batter into ovens.
- 🧤 Ember the Oven Keeper (300): takes finished treats out of the ovens.
- 🧁 Clementine the Shopkeeper (350): keeps the glass showcases full.
- 🔔 Bramble the Cashier (600): serves visitors waiting at the counter.
- 🌱 Fern the Gardener (500): picks ripe crops and sows the same seeds again.
- 📣 Wren the Town Crier (800): rings the bell out front so visitors come 25% more often.

**Walls, windows and doors:** every wall is cut with real openings (glazed windows in front and
back, doorways to the Sunroom and Tea Room, the bay window), with log frames that stick out
slightly past the plaster so no two surfaces share a plane (that is what made them flicker).

**Growing the bakery:** buy more garden beds (also by pressing E at a locked bed), more clay
ovens, and a Bigger Mixing Pot that mixes several batches at once (each fills one oven), from
the Garden, Oven and Pot tabs or Cottage Plans.

**The world:** a forest of mixed trees (pines, birches, autumn maples, apple and blossom trees)
rings the village, with rolling hills beyond. Fairy-lit trees, string lights, path lanterns and
lanterns at every gate light the town, and the paths are 3D gravel.

**Work in person:** the mixing pot, clay oven and garden have no buttons in the bottom bar.
Walk up to them and press **E**; their window closes again when you walk away (and the server
refuses pot, oven and garden actions from across the map). Shop helpers still work on their own.

**Tutorial:** new bakers get five short steps in a small card at the top (mix, bake, collect,
stock a showcase, buy at the market cart) with a bouncing 👇 over where to go. Skip ends it; it only
shows once. The card keeps clear of the HUD (under it on narrow phones), and its instructions
follow the player's input: "press E" on a keyboard, "press X" on a gamepad, "tap its bubble" on touch.

**One key, E:** at the mixing pot and clay oven, **E** does the next step (pour the batter,
bake, collect). When the pot is empty, E opens the pot's recipe screen: choose a recipe and
each ingredient shows as a little 3D picture with how many it needs and how many are in your
pantry. **Add all** puts in one batch (or **Add 1** at a time, **↩** to take one back), then
**Mix batter** and, once it's stirred, **Bake batch** (a bigger pot mixes extra batches straight
from your pantry). The pictures are the ingredient models from World/IngredientModels, published
to ReplicatedStorage.IngredientPreviews at startup. At the garden, E harvests
whatever is ripe, or opens the seed list if nothing is. Glass showcases still have F to open the
shop window. Regular visitors wait about two minutes; about one in five is a ⭐ VIP who only waits
40 seconds but pays 2.5x (VIPs are the only visitors that send a notification; everyone else pays
with a little "+N" floating over their head). Notifications are small, at most two at a time,
and only for problems or real news. Travel buttons in the HUD (top left, under the day clock) take you to
your Garden, Home or the Market, and every button in the bottom bar (the dock) has a label and
lights up while its menu is open. Menus close with the ✕ button, Backspace or gamepad B.

Each station is a ProximityPrompt in the world, and also a shortcut button at the bottom of
the screen that opens its tab in the storybook window. Progress saves with DataStores.

## Getting started

You need [Rokit](https://github.com/rojo-rbx/rokit) (or install Rojo 7.4 yourself) and the
Rojo plugin in Roblox Studio.

```sh
rokit install          # installs rojo, selene and stylua from rokit.toml
rojo serve             # start the sync server
```

1. In Studio, create a new **Baseplate** place and delete the Baseplate part.
2. Open the Rojo plugin and click **Connect**.
3. Press **Play**. A placeholder cottage, garden and wishing well are built for you on the server.
4. To test saving in Studio: Game Settings → Security → turn on
   **Enable Studio Access to API Services** (requires the place to be saved to Roblox first).

To build a place file without Studio: `rojo build -o FairyRingBakery.rbxlx`.

## Project layout

```
src/
  shared/            ReplicatedStorage.Shared
    Config/          Palette, Ingredients, Recipes, Customers, Upgrades, Shop, Visitors, Workers
                     (all balance numbers live here)
    Constants.luau
  server/            ServerScriptService.Server
    Main.server.luau Remotes, leaderstats, station prompts
    Services/        PlayerData (DataStore), Bakery (the loop, validates every request), Wishes,
                     Plots (gives each player a cottage: spawn, sign, pot and oven, bought items)
                     Customers (fairy-tale NPC visitors on a timer)
    World/           BuildBakery: cottage template, neighborhood layout, lighting
                     Equipment: the enchanted mixing pot and clay oven models
                     Rooms: bay window, inglenook, shop furniture and rooms
                     Characters: the fairy-tale visitor models
                     Crops: each garden crop's plant at every growth stage
                     Village: yard, village props, town market stalls, wishing well
                     Decor: the decoration models
                     TreatModels: the treat models on trays and in cloches
                     Build: shared part helpers
  client/            StarterPlayerScripts.Client
    Main.client.luau
    World.luau       Fairy-light twinkle, hides other players' kitchen prompts
    UI/              BakeryUI (HUD, window, notifications, popups), Widgets (styled building blocks)
docs/CONCEPT.md      The fairy-tale concept, treats, customers and upgrades
docs/STYLE_GUIDE.md  Colours, materials, lighting and UI rules
```

## Replacing the placeholder bakery

Put your own Model named `Bakery` in ServerStorage and it is copied onto every plot instead
of the built one. Set its origin (WorldPivot) to the middle of the floor with the front door
facing +Z, and include a SpawnLocation inside. Any part with a `BakeryStation` attribute
(`Pantry`, `Garden`, `Display`, `Wishes`, `Recipes`, `Upgrades`) and a ProximityPrompt
child becomes a working station. Add one part with a `KitchenNook` attribute where the
owner's pot and oven should appear (on the floor against a wall, front face pointing into
the room), and a TextLabel named `OwnerName` for the door sign.
