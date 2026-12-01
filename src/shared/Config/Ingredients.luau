--!strict
-- Every ingredient in the game. Numbers are first guesses, tune freely.
--
-- Two kinds:
--   source = "Pantry": everyday basics, bought from the peddler's cart for `price`.
--   source = "Garden": magical crops. Plant a seed for `seedPrice`, wait `growSeconds`
--                      (before Fairy Rain upgrades), harvest `yield` of them.

export type Ingredient = {
	id: string,
	name: string,
	icon: string, -- emoji placeholder until real icons exist
	source: "Pantry" | "Garden",
	price: number?,
	seedPrice: number?,
	growSeconds: number?,
	yield: number?,
	flavor: string,
}

local list: { Ingredient } = {
	-- Peddler's cart basics
	{ id = "Moonflour", name = "Moonflour", icon = "🌾", source = "Pantry", price = 2, flavor = "Milled from wheat that grew under a full moon." },
	{ id = "Butter", name = "Meadow Butter", icon = "🧈", source = "Pantry", price = 4, flavor = "Churned by the dairy hares on the hill." },
	{ id = "Eggs", name = "Bluebird Eggs", icon = "🥚", source = "Pantry", price = 4, flavor = "Pale blue and still warm." },
	{ id = "Milk", name = "Cloud Milk", icon = "🥛", source = "Pantry", price = 3, flavor = "So light it nearly floats out of the jug." },
	{ id = "Sugar", name = "Star Sugar", icon = "🍬", source = "Pantry", price = 3, flavor = "Each grain twinkles once, then settles." },
	{ id = "Honey", name = "Wild Honey", icon = "🍯", source = "Pantry", price = 5, flavor = "From the hives in the hollow oak." },

	-- Enchanted garden crops
	{ id = "Moonpetals", name = "Moonpetals", icon = "🌼", source = "Garden", seedPrice = 6, growSeconds = 45, yield = 4, flavor = "Only open at night. Glow faintly silver." },
	{ id = "Starberries", name = "Starberries", icon = "🍓", source = "Garden", seedPrice = 8, growSeconds = 60, yield = 4, flavor = "Five-pointed and fizzy on the tongue." },
	{ id = "Dewdrops", name = "Dewdrops", icon = "💧", source = "Garden", seedPrice = 12, growSeconds = 80, yield = 4, flavor = "Gathered from lily pads before sunrise." },
	{ id = "BriarRoses", name = "Briar Roses", icon = "🌹", source = "Garden", seedPrice = 16, growSeconds = 100, yield = 3, flavor = "From a hedge that once hid a whole castle." },
	{ id = "Glowcaps", name = "Glowcaps", icon = "🍄", source = "Garden", seedPrice = 24, growSeconds = 130, yield = 3, flavor = "Mushrooms that light the path home." },
	{ id = "Frostmint", name = "Frostmint", icon = "🌿", source = "Garden", seedPrice = 30, growSeconds = 160, yield = 3, flavor = "Leaves rimmed with frost, even in summer." },
	{ id = "GoldenApples", name = "Golden Apples", icon = "🍎", source = "Garden", seedPrice = 40, growSeconds = 200, yield = 2, flavor = "Heavy, shining, and very hard to grow." },
}

local byId: { [string]: Ingredient } = {}
local pantry: { Ingredient } = {}
local garden: { Ingredient } = {}
for _, ingredient in list do
	byId[ingredient.id] = ingredient
	table.insert(if ingredient.source == "Garden" then garden else pantry, ingredient)
end

return {
	List = list,
	ById = byId,
	Pantry = pantry,
	Garden = garden,
}
