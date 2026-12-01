--!strict
-- Bakery upgrades. Cost of the next level = baseCost * growth ^ currentLevel.

export type Upgrade = {
	id: string,
	name: string,
	description: string,
	baseCost: number,
	growth: number,
	maxLevel: number,
}

local list: { Upgrade } = {
	{
		id = "Ovens",
		name = "Extra Oven",
		description = "Bake one more batch at the same time.",
		baseCost = 80,
		growth = 2.5,
		maxLevel = 5,
	},
	{
		id = "OvenSpeed",
		name = "Hotter Ovens",
		description = "Everything bakes 10% faster.",
		baseCost = 50,
		growth = 1.8,
		maxLevel = 6,
	},
	{
		id = "Display",
		name = "Bigger Display Case",
		description = "Fresh bread looks better: +10% sell price.",
		baseCost = 70,
		growth = 1.9,
		maxLevel = 10,
	},
	{
		id = "Decor",
		name = "Cozy Decor",
		description = "Plants, lights and gingham: +5% sell price.",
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
	StartingOvens = 1,
}

function Upgrades.costFor(upgradeId: string, currentLevel: number): number?
	local upgrade = byId[upgradeId]
	if not upgrade or currentLevel >= upgrade.maxLevel then
		return nil
	end
	return math.floor(upgrade.baseCost * upgrade.growth ^ currentLevel)
end

function Upgrades.ovenCount(levels: { [string]: number }): number
	return Upgrades.StartingOvens + (levels.Ovens or 0)
end

function Upgrades.bakeSeconds(baseSeconds: number, levels: { [string]: number }): number
	local multiplier = 0.9 ^ (levels.OvenSpeed or 0)
	return math.max(1, math.floor(baseSeconds * multiplier + 0.5))
end

function Upgrades.sellPrice(basePrice: number, levels: { [string]: number }): number
	local multiplier = (1 + 0.10 * (levels.Display or 0)) * (1 + 0.05 * (levels.Decor or 0))
	return math.floor(basePrice * multiplier + 0.5)
end

return Upgrades
