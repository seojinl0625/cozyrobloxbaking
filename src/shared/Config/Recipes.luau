--!strict
-- What can be baked. `unlockPrice` 0 means it is known from the start.
-- bakeSeconds is before oven speed upgrades. sellPrice is before display/decor bonuses.

export type Recipe = {
	id: string,
	name: string,
	icon: string,
	ingredients: { [string]: number },
	bakeSeconds: number,
	sellPrice: number,
	unlockPrice: number,
}

local list: { Recipe } = {
	{
		id = "PlainLoaf",
		name = "Plain Loaf",
		icon = "🍞",
		ingredients = { Flour = 2, Yeast = 1 },
		bakeSeconds = 10,
		sellPrice = 9,
		unlockPrice = 0,
	},
	{
		id = "MilkBread",
		name = "Milk Bread",
		icon = "🥖",
		ingredients = { Flour = 2, Yeast = 1, Milk = 1, Sugar = 1 },
		bakeSeconds = 20,
		sellPrice = 22,
		unlockPrice = 60,
	},
	{
		id = "Croissant",
		name = "Croissant",
		icon = "🥐",
		ingredients = { Flour = 2, Butter = 2, Eggs = 1 },
		bakeSeconds = 30,
		sellPrice = 38,
		unlockPrice = 200,
	},
	{
		id = "CinnamonRoll",
		name = "Cinnamon Roll",
		icon = "🌀",
		ingredients = { Flour = 2, Butter = 1, Sugar = 1, Cinnamon = 1, Yeast = 1 },
		bakeSeconds = 45,
		sellPrice = 65,
		unlockPrice = 600,
	},
	{
		id = "ChocolateBabka",
		name = "Chocolate Babka",
		icon = "🍫",
		ingredients = { Flour = 3, Butter = 2, Eggs = 1, Chocolate = 1, Yeast = 1 },
		bakeSeconds = 60,
		sellPrice = 110,
		unlockPrice = 1500,
	},
	{
		id = "StrawberryCake",
		name = "Strawberry Shortcake",
		icon = "🍰",
		ingredients = { Flour = 2, Eggs = 3, Sugar = 2, Milk = 2, Butter = 1, Strawberry = 2 },
		bakeSeconds = 90,
		sellPrice = 200,
		unlockPrice = 4000,
	},
}

local byId: { [string]: Recipe } = {}
for _, recipe in list do
	byId[recipe.id] = recipe
end

return {
	List = list,
	ById = byId,
}
