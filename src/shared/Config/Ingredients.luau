--!strict
-- Every ingredient the pantry sells. Prices are first guesses, tune freely.

export type Ingredient = {
	id: string,
	name: string,
	price: number,
	icon: string, -- emoji placeholder until real icons exist
}

local list: { Ingredient } = {
	{ id = "Flour", name = "Flour", price = 2, icon = "🌾" },
	{ id = "Yeast", name = "Yeast", price = 1, icon = "🫧" },
	{ id = "Butter", name = "Butter", price = 4, icon = "🧈" },
	{ id = "Sugar", name = "Sugar", price = 3, icon = "🍬" },
	{ id = "Eggs", name = "Eggs", price = 4, icon = "🥚" },
	{ id = "Milk", name = "Milk", price = 3, icon = "🥛" },
	{ id = "Cinnamon", name = "Cinnamon", price = 8, icon = "🌰" },
	{ id = "Chocolate", name = "Chocolate", price = 12, icon = "🍫" },
	{ id = "Strawberry", name = "Strawberries", price = 15, icon = "🍓" },
}

local byId: { [string]: Ingredient } = {}
for _, ingredient in list do
	byId[ingredient.id] = ingredient
end

return {
	List = list,
	ById = byId,
}
