--!strict
-- The enchanted treats. Learned in the recipe spellbook for `unlockPrice` glimmer,
-- once the player has granted at least `wishesNeeded` wishes.
-- bakeSeconds is before Fire Sprite upgrades. sellPrice is before shop bonuses.
-- Any bake can come out Enchanted (Upgrades.enchantChance) and then sells for
-- Upgrades.EnchantedMultiplier times as much.

export type Recipe = {
	id: string,
	name: string,
	icon: string,
	flavor: string, -- one line of storybook text
	glow: Color3, -- the colour this treat glows and sparkles in
	ingredients: { [string]: number },
	bakeSeconds: number,
	sellPrice: number,
	unlockPrice: number,
	wishesNeeded: number,
}

local list: { Recipe } = {
	{
		id = "MoonflourLoaf",
		name = "Moonflour Loaf",
		icon = "🍞",
		flavor = "Rises only after dark and glows like a little full moon.",
		glow = Color3.fromRGB(236, 232, 255),
		ingredients = { Moonflour = 2, Moonpetals = 1 },
		bakeSeconds = 12,
		sellPrice = 14,
		unlockPrice = 0,
		wishesNeeded = 0,
	},
	{
		id = "StarberryTartlet",
		name = "Starberry Tartlet",
		icon = "🥧",
		flavor = "Twinkles when you bite it. Best eaten on a picnic blanket.",
		glow = Color3.fromRGB(255, 170, 190),
		ingredients = { Moonflour = 1, Butter = 1, Sugar = 1, Starberries = 2 },
		bakeSeconds = 20,
		sellPrice = 30,
		unlockPrice = 60,
		wishesNeeded = 1,
	},
	{
		id = "DewdropBuns",
		name = "Honey Dewdrop Buns",
		icon = "🍯",
		flavor = "Soft buns with a shimmering drop of dew baked in the middle.",
		glow = Color3.fromRGB(170, 226, 255),
		ingredients = { Moonflour = 2, Honey = 1, Milk = 1, Dewdrops = 2 },
		bakeSeconds = 30,
		sellPrice = 48,
		unlockPrice = 200,
		wishesNeeded = 3,
	},
	{
		id = "RosebriarMacarons",
		name = "Rosebriar Macarons",
		icon = "🌸",
		flavor = "Smell like a castle rose garden. Make a wish before the first bite.",
		glow = Color3.fromRGB(255, 160, 200),
		ingredients = { Eggs = 2, Sugar = 2, BriarRoses = 2 },
		bakeSeconds = 40,
		sellPrice = 70,
		unlockPrice = 500,
		wishesNeeded = 6,
	},
	{
		id = "ToadstoolTart",
		name = "Glowcap Toadstool Tart",
		icon = "🍄",
		flavor = "A tiny mushroom house of pastry with a light left on inside.",
		glow = Color3.fromRGB(150, 255, 200),
		ingredients = { Moonflour = 2, Butter = 2, Eggs = 1, Glowcaps = 2 },
		bakeSeconds = 55,
		sellPrice = 105,
		unlockPrice = 1200,
		wishesNeeded = 10,
	},
	{
		id = "FrostmintMeringue",
		name = "Frostmint Cloud Meringues",
		icon = "☁️",
		flavor = "So light they drift off the plate if you don't hold them.",
		glow = Color3.fromRGB(200, 255, 240),
		ingredients = { Eggs = 3, Sugar = 2, Frostmint = 2 },
		bakeSeconds = 75,
		sellPrice = 150,
		unlockPrice = 2500,
		wishesNeeded = 15,
	},
	{
		id = "GoldenAppleCake",
		name = "Golden Apple Cake",
		icon = "🍰",
		flavor = "One slice and you'll dream of somewhere you've never been.",
		glow = Color3.fromRGB(255, 214, 120),
		ingredients = { Moonflour = 2, Eggs = 2, Butter = 1, Honey = 1, GoldenApples = 1 },
		bakeSeconds = 95,
		sellPrice = 210,
		unlockPrice = 4500,
		wishesNeeded = 22,
	},
	{
		id = "WishingStarCake",
		name = "Wishing Star Cake",
		icon = "🎂",
		flavor = "Three tiers, a sky of sugar stars, and one candle that grants a wish.",
		glow = Color3.fromRGB(255, 236, 160),
		ingredients = { Moonflour = 3, Eggs = 3, Milk = 2, Sugar = 1, Starberries = 2, Moonpetals = 2, Dewdrops = 2 },
		bakeSeconds = 120,
		sellPrice = 360,
		unlockPrice = 9000,
		wishesNeeded = 30,
	},
}

local byId: { [string]: Recipe } = {}
for _, recipe in list do
	byId[recipe.id] = recipe
end

return {
	List = list,
	ById = byId,
	StarterId = "MoonflourLoaf",
}
