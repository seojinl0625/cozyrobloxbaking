--!strict
-- Cottage upgrades. Cost of the next level = baseCost * growth ^ currentLevel.

export type Upgrade = {
	id: string,
	name: string,
	icon: string,
	description: string,
	baseCost: number,
	growth: number,
	maxLevel: number,
}

local list: { Upgrade } = {
	{
		id = "Ovens",
		name = "Another Clay Oven",
		icon = "🔥",
		description = "A second (third, fourth...) clay oven: bake more batches at once.",
		baseCost = 80,
		growth = 2.5,
		maxLevel = 5,
	},
	{
		id = "PotSize",
		name = "Bigger Mixing Pot",
		icon = "🥣",
		description = "Room for one more batch of batter at once. Each batch fills one oven.",
		baseCost = 70,
		growth = 2.4,
		maxLevel = 4,
	},
	{
		id = "Showcases",
		name = "Another Glass Showcase",
		icon = "🧁",
		description = "One more whimsical glass case where visitors pick their own treats.",
		baseCost = 120,
		growth = 2.6,
		maxLevel = 3,
	},
	{
		id = "ShowcaseShelves",
		name = "Bigger Showcase Shelves",
		icon = "🪟",
		description = "Two more treat spots in every glass showcase.",
		baseCost = 100,
		growth = 2.5,
		maxLevel = 2,
	},
	{
		id = "OvenSpeed",
		name = "Fire Sprite Helpers",
		icon = "🧚",
		description = "Little sprites fan the flames: 10% faster baking.",
		baseCost = 50,
		growth = 1.8,
		maxLevel = 6,
	},
	{
		id = "GardenBeds",
		name = "New Garden Bed",
		icon = "🌱",
		description = "Grow one more crop at the same time.",
		baseCost = 60,
		growth = 2.3,
		maxLevel = 6,
	},
	{
		id = "GrowSpeed",
		name = "Fairy Rain",
		icon = "🌧️",
		description = "A gentle enchanted drizzle: crops grow 10% faster.",
		baseCost = 45,
		growth = 1.8,
		maxLevel = 6,
	},
	{
		id = "Enchant",
		name = "Moth Queen's Blessing",
		icon = "🦋",
		description = "+4% chance that a bake comes out Enchanted (sells for 3x).",
		baseCost = 90,
		growth = 2.0,
		maxLevel = 8,
	},
	{
		id = "Display",
		name = "Glass Cloche Window",
		icon = "🔔",
		description = "Treats sparkle under glass: +10% sell price.",
		baseCost = 70,
		growth = 1.9,
		maxLevel = 10,
	},
	{
		id = "Decor",
		name = "Fairy Lights & Wildflowers",
		icon = "🌷",
		description = "A cozier cottage: +5% sell price.",
		baseCost = 40,
		growth = 1.7,
		maxLevel = 10,
	},
}

local byId: { [string]: Upgrade } = {}
for _, upgrade in list do
	byId[upgrade.id] = upgrade
end

local Upgrades = {
	List = list,
	ById = byId,
	StartingOvens = 1, -- every player starts with one clay oven (and one enchanted mixing pot)
	StartingGardenBeds = 2,
	BaseEnchantChance = 0.05,
	EnchantChancePerLevel = 0.04,
	EnchantedMultiplier = 3,
}

function Upgrades.costFor(upgradeId: string, currentLevel: number): number?
	local upgrade = byId[upgradeId]
	if not upgrade or currentLevel >= upgrade.maxLevel then
		return nil
	end
	return math.floor(upgrade.baseCost * upgrade.growth ^ currentLevel)
end

-- Glass showcases in the shop, and how many treats each one holds.
function Upgrades.showcaseCount(levels: { [string]: number }): number
	return 1 + (levels.Showcases or 0)
end

function Upgrades.showcaseSlots(levels: { [string]: number }): number
	return 4 + 2 * (levels.ShowcaseShelves or 0)
end

-- How many batches of batter the mixing pot holds at once.
function Upgrades.potBatches(levels: { [string]: number }): number
	return 1 + (levels.PotSize or 0)
end

function Upgrades.ovenCount(levels: { [string]: number }): number
	return Upgrades.StartingOvens + (levels.Ovens or 0)
end

function Upgrades.gardenBedCount(levels: { [string]: number }): number
	return Upgrades.StartingGardenBeds + (levels.GardenBeds or 0)
end

local function faster(baseSeconds: number, level: number): number
	return math.max(1, math.floor(baseSeconds * 0.9 ^ level + 0.5))
end

function Upgrades.bakeSeconds(baseSeconds: number, levels: { [string]: number }): number
	return faster(baseSeconds, levels.OvenSpeed or 0)
end

function Upgrades.growSeconds(baseSeconds: number, levels: { [string]: number }): number
	return faster(baseSeconds, levels.GrowSpeed or 0)
end

function Upgrades.enchantChance(levels: { [string]: number }): number
	return Upgrades.BaseEnchantChance + Upgrades.EnchantChancePerLevel * (levels.Enchant or 0)
end

function Upgrades.sellPrice(basePrice: number, levels: { [string]: number }, enchanted: boolean?): number
	local multiplier = (1 + 0.10 * (levels.Display or 0)) * (1 + 0.05 * (levels.Decor or 0))
	if enchanted then
		multiplier *= Upgrades.EnchantedMultiplier
	end
	return math.floor(basePrice * multiplier + 0.5)
end

return Upgrades
