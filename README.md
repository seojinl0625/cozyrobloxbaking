# Moonflour Hollow (working title)

A cozy, fairy-tale Roblox baking game. Run a storybook bakery cottage at the edge of an
enchanted wood: grow magical ingredients, bake glowing treats, and grant the wishes of the
folk who live in the wood. See [docs/CONCEPT.md](docs/CONCEPT.md) for the full concept and
[docs/STYLE_GUIDE.md](docs/STYLE_GUIDE.md) for the look.

## Core loop

1. **Peddler's Cart**: buy everyday basics (Moonflour, butter, eggs...) with ✨ glimmer.
2. **Enchanted Garden**: plant seeds for magical crops (Moonpetals, Starberries, Glowcaps...).
   They keep growing while you're away.
3. **Enchanted Mixing Pot**: mix ingredients into batter (the spoon stirs itself).
4. **Clay Oven**: bake the batter. Sometimes it comes out **Enchanted** 💫 and sells for 3x.
5. **Wishing Well**: storybook customers leave wish letters. Granting one pays more than
   selling, and counts towards unlocking new recipes.
6. **Shop Window**: sell everything else.
7. **Recipe Spellbook**: learn new treats with glimmer once you've granted enough wishes.
8. **Cottage Plans**: upgrades (more clay ovens and garden beds, faster baking and growing,
   better Enchanted chance, higher prices).

Players spawn inside the cottage, a log cabin with fairy lights dangling from the rafters.
Each player gets their own kitchen nook with their name above it: one enchanted mixing pot
and one clay oven (six nooks along the side walls; set **Max Players to 6** in Game Settings,
or extra players use their pot and oven from the HUD only).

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

To build a place file without Studio: `rojo build -o MoonflourHollow.rbxlx`.

## Project layout

```
src/
  shared/            ReplicatedStorage.Shared
    Config/          Palette, Ingredients, Recipes, Customers, Upgrades (all balance numbers live here)
    Constants.luau
  server/            ServerScriptService.Server
    Main.server.luau Remotes, leaderstats, station prompts
    Services/        PlayerData (DataStore), Bakery (the loop, validates every request), Wishes,
                     Kitchen (gives each player a nook with their pot and oven)
    World/           BuildBakery: placeholder cottage + cabin interior, garden, well, lighting
                     Equipment: the enchanted mixing pot and clay oven models
                     Build: shared part helpers
  client/            StarterPlayerScripts.Client
    Main.client.luau
    World.luau       Fairy-light twinkle, hides other players' kitchen prompts
    UI/              BakeryUI (HUD, window, notifications, popups), Widgets (styled building blocks)
docs/CONCEPT.md      The fairy-tale concept, treats, customers and upgrades
docs/STYLE_GUIDE.md  Colours, materials, lighting and UI rules
```

## Replacing the placeholder bakery

`BuildBakery` only runs when Workspace has no model named `Bakery`. Build or import your
own `Bakery` model and the game uses it instead. Any part with a `BakeryStation`
attribute (`Pantry`, `Garden`, `Display`, `Wishes`, `Recipes`, `Upgrades`) and a
ProximityPrompt child becomes a working station. Add parts with a numeric `KitchenNook`
attribute (1, 2, 3...) where each player's pot and oven should appear: on the floor against
a wall, front face pointing into the room. Without any, nooks are placed in a ring around
the spawn.
