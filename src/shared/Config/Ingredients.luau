--!strict
-- Every ingredient in the game. Numbers are first guesses, tune freely.
--
-- Two kinds:
--   source = "Pantry": everyday basics, bought at the pantry for `price`.
--   source = "Garden": crops you grow. Plant a seed for `seedPrice`, wait `growSeconds`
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
	-- Market basics (bought at the pantry)
	{ id = "Flour", name = "Flour", icon = "🌾", source = "Pantry", price = 2, flavor = "Stone-ground at the mill by the river." },
	{ id = "RiceFlour", name = "Rice Flour", icon = "🍚", source = "Pantry", price = 3, flavor = "Soft and silky, for chewy mochi." },
	{ id = "Butter", name = "Butter", icon = "🧈", source = "Pantry", price = 4, flavor = "Churned this morning at the farm." },
	{ id = "Eggs", name = "Eggs", icon = "🥚", source = "Pantry", price = 4, flavor = "Fresh from the hens next door." },
	{ id = "Milk", name = "Milk", icon = "🥛", source = "Pantry", price = 3, flavor = "Creamy and cold in a glass bottle." },
	{ id = "Sugar", name = "Sugar", icon = "🍬", source = "Pantry", price = 3, flavor = "Sweet, sparkly, and good in everything." },
	{ id = "Honey", name = "Honey", icon = "🍯", source = "Pantry", price = 5, flavor = "From the beehives behind the market." },

	-- Garden crops
	{ id = "Strawberries", name = "Strawberries", icon = "🍓", source = "Garden", seedPrice = 6, growSeconds = 45, yield = 4, flavor = "Sun-warm and very red." },
	{ id = "RedBeans", name = "Red Beans", icon = "🫘", source = "Garden", seedPrice = 8, growSeconds = 60, yield = 4, flavor = "Simmered into sweet red bean paste (anko)." },
	{ id = "Cocoa", name = "Cocoa Beans", icon = "🍫", source = "Garden", seedPrice = 12, growSeconds = 80, yield = 4, flavor = "Roasted and ground for rich chocolate." },
	{ id = "Pistachios", name = "Pistachios", icon = "🥜", source = "Garden", seedPrice = 16, growSeconds = 100, yield = 3, flavor = "Bright green and buttery." },
	{ id = "Matcha", name = "Matcha", icon = "🍵", source = "Garden", seedPrice = 24, growSeconds = 130, yield = 3, flavor = "Green tea leaves, stone-milled into powder." },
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
