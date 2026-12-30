--!strict
-- The treats: real bakes from around the world (France, Japan, Mexico, Turkey...). Learned in the recipe spellbook for `unlockPrice` glimmer,
-- once the player has granted at least `wishesNeeded` wishes. Pip gives the picnic page for sales instead.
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

local PICNIC_ID = "PawprintCookie"

local list: { Recipe } = {
	{
		id = "CountryBread",
		name = "Country Bread",
		icon = "🍞",
		flavor = "A crusty French-style loaf. The whole lane smells of it.",
		glow = Color3.fromRGB(255, 226, 180),
		ingredients = { Flour = 2, Milk = 1 },
		bakeSeconds = 12,
		sellPrice = 14,
		unlockPrice = 0,
		wishesNeeded = 0,
	},
	{
		id = "StrawberryTart",
		name = "Strawberry Tart",
		icon = "🥧",
		flavor = "Buttery pastry, vanilla cream and glossy strawberries, like a Paris patisserie.",
		glow = Color3.fromRGB(255, 170, 190),
		ingredients = { Flour = 1, Butter = 1, Sugar = 1, Strawberries = 2 },
		bakeSeconds = 20,
		sellPrice = 30,
		unlockPrice = 60,
		wishesNeeded = 1,
	},
	{
		id = PICNIC_ID,
		name = "Pawprint Cookie",
		icon = "🐾",
		flavor = "Pip stamps a little paw in caramel on warm butter cookies.",
		glow = Color3.fromRGB(255, 205, 133),
		ingredients = { Flour = 1, Butter = 1, Sugar = 1 },
		bakeSeconds = 15,
		sellPrice = 20,
		unlockPrice = 0,
		wishesNeeded = 0,
	},
	{
		id = "Melonpan",
		name = "Melonpan",
		icon = "🍈",
		flavor = "A Japanese sweet bun with a crackly cookie crust on top.",
		glow = Color3.fromRGB(220, 240, 170),
		ingredients = { Flour = 2, Sugar = 1, Butter = 1, Eggs = 1 },
		bakeSeconds = 30,
		sellPrice = 48,
		unlockPrice = 200,
		wishesNeeded = 3,
	},
	{
		id = "RedBeanMochi",
		name = "Red Bean Mochi",
		icon = "🍡",
		flavor = "Soft, chewy Japanese rice cakes filled with sweet red bean.",
		glow = Color3.fromRGB(255, 196, 210),
		ingredients = { RiceFlour = 2, Sugar = 1, RedBeans = 2 },
		bakeSeconds = 40,
		sellPrice = 70,
		unlockPrice = 500,
		wishesNeeded = 6,
	},
	{
		id = "Conchas",
		name = "Conchas",
		icon = "🐚",
		flavor = "Mexican sweet bread with a seashell sugar topping, vanilla and chocolate.",
		glow = Color3.fromRGB(240, 200, 170),
		ingredients = { Flour = 2, Butter = 1, Sugar = 1, Cocoa = 2 },
		bakeSeconds = 55,
		sellPrice = 105,
		unlockPrice = 1200,
		wishesNeeded = 10,
	},
	{
		id = "Macarons",
		name = "Macarons",
		icon = "🌸",
		flavor = "Crisp French almond cookies with pistachio and strawberry fillings.",
		glow = Color3.fromRGB(255, 160, 200),
		ingredients = { Eggs = 2, Sugar = 2, Pistachios = 1, Strawberries = 1 },
		bakeSeconds = 75,
		sellPrice = 150,
		unlockPrice = 2500,
		wishesNeeded = 15,
	},
	{
		id = "Baklava",
		name = "Baklava",
		icon = "🍯",
		flavor = "Layers of flaky pastry, honey and pistachios, from Turkey and the Middle East.",
		glow = Color3.fromRGB(255, 210, 110),
		ingredients = { Flour = 1, Butter = 2, Honey = 1, Pistachios = 2 },
		bakeSeconds = 95,
		sellPrice = 210,
		unlockPrice = 4500,
		wishesNeeded = 22,
	},
	{
		id = "MatchaShortcake",
		name = "Matcha Strawberry Shortcake",
		icon = "🍰",
		flavor = "A Japanese celebration cake: matcha sponge, whipped cream and strawberries.",
		glow = Color3.fromRGB(190, 230, 170),
		ingredients = { Flour = 2, Eggs = 3, Milk = 2, Sugar = 1, Matcha = 2, Strawberries = 2 },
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

-- Wait for all three attributes. A partly replicated gold Tool must
-- never briefly look like the ordinary copy of the same recipe.
local function toolKey(tool: Tool): string?
	local id, gold = tool:GetAttribute("TreatId"), tool:GetAttribute("Enchanted")
	if type(id) ~= "string" or not byId[id] or type(gold) ~= "boolean" then return nil end
	local key = id .. (if gold then "|E" else "")
	return if tool:GetAttribute("TreatKey") == key then key else nil
end

return {
	ToolKey = toolKey,
	List = list,
	ById = byId,
	PicnicId = PICNIC_ID,
	PicnicGoal = 5,
	StarterId = "CountryBread",
	BreadStyles = table.freeze({"Classic", "Wheat", "Sun"}),
	TartStyles = table.freeze({"Ring", "Flower", "Heart"}),
}
