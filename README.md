# Moonflour Hollow (working title)

A cozy, fairy-tale Roblox baking game. Run a storybook bakery cottage at the edge of an
enchanted wood: grow magical ingredients, bake glowing treats, and grant the wishes of the
folk who live in the wood. See [docs/CONCEPT.md](docs/CONCEPT.md) for the full concept and
[docs/STYLE_GUIDE.md](docs/STYLE_GUIDE.md) for the look.

## Core loop

1. **Peddler's Cart**: buy everyday basics (Moonflour, butter, eggs...) with ✨ glimmer.
2. **Enchanted Garden**: plant seeds for magical crops (Moonpetals, Starberries, Glowcaps...).
   They keep growing while you're away.
3. **Hearth Ovens**: bake a treat. Sometimes it comes out **Enchanted** 💫 and sells for 3x.
4. **Wishing Well**: storybook customers leave wish letters. Granting one pays more than
   selling, and counts towards unlocking new recipes.
5. **Shop Window**: sell everything else.
6. **Recipe Spellbook**: learn new treats with glimmer once you've granted enough wishes.
7. **Cottage Plans**: upgrades (more hearths and garden beds, faster baking and growing,
   better Enchanted chance, higher prices).

Each station is a ProximityPrompt in the world, and also a shortcut button at the bottom of
the screen. Progress saves with DataStores.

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
    Services/        PlayerData (DataStore), Bakery (the loop, validates every request), Wishes
    World/           BuildBakery: placeholder cottage, garden, well, lighting
  client/            StarterPlayerScripts.Client
    Main.client.luau
    UI/              BakeryUI (HUD and panels), Widgets (styled building blocks)
docs/CONCEPT.md      The fairy-tale concept, treats, customers and upgrades
docs/STYLE_GUIDE.md  Colours, materials, lighting and UI rules
```

## Replacing the placeholder bakery

`BuildBakery` only runs when Workspace has no model named `Bakery`. Build or import your
own `Bakery` model and the game uses it instead. Any part with a `BakeryStation`
attribute (`Pantry`, `Garden`, `Oven`, `Display`, `Wishes`, `Recipes`, `Upgrades`) and a
ProximityPrompt child becomes a working station.
