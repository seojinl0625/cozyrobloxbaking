# Cozy Bakery

A cozy Roblox game where you slowly grow a little bakery: buy ingredients, bake bread,
sell it, learn new recipes and upgrade your shop.

## Core loop

1. **Pantry**: buy ingredients with coins.
2. **Ovens**: bake a recipe. Each oven holds one batch and keeps baking while you're away.
3. **Display case**: sell everything you've baked for coins.
4. **Recipe board**: learn new bakes (Plain Loaf → Milk Bread → Croissant → Cinnamon Roll →
   Chocolate Babka → Strawberry Shortcake).
5. **Bakery planner**: buy upgrades (more ovens, faster ovens, better display, cozier decor).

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
3. Press **Play**. A placeholder bakery is built for you on the server.
4. To test saving in Studio: Game Settings → Security → turn on
   **Enable Studio Access to API Services** (requires the place to be saved to Roblox first).

To build a place file without Studio: `rojo build -o CozyBakery.rbxlx`.

## Project layout

```
src/
  shared/            ReplicatedStorage.Shared
    Config/          Palette, Ingredients, Recipes, Upgrades (all balance numbers live here)
    Constants.luau
  server/            ServerScriptService.Server
    Main.server.luau Remotes, leaderstats, station prompts
    Services/        PlayerData (DataStore), Bakery (the loop, validates every request)
    World/           BuildBakery: placeholder map and lighting
  client/            StarterPlayerScripts.Client
    Main.client.luau
    UI/              BakeryUI (HUD and panels), Widgets (styled building blocks)
docs/STYLE_GUIDE.md  Colours, materials, lighting and UI rules from the moodboard
```

## Replacing the placeholder bakery

`BuildBakery` only runs when Workspace has no model named `Bakery`. Build or import your
own `Bakery` model and the game uses it instead. Any part with a `BakeryStation`
attribute (`Pantry`, `Oven`, `Display`, `Recipes`, `Upgrades`) and a ProximityPrompt
child becomes a working station.
