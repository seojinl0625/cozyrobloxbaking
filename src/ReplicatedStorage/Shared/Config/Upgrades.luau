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
		id = "HireTeam",
		name = "Open hiring",
		icon = "🍳",
		description = "Unlock hiring once. Choose and pay for each helper in Staff.",
		baseCost = 50,
		growth = 1,
		maxLevel = 1,
	},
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
		icon = "🍰",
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
		description = "New seeds grow 10% faster. Plants already growing keep their timers.",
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

-- A speed purchase only changes future batches. Old saves have a finish
-- time alone, so estimate their progress with the current speed.
function Upgrades.bakeSeconds(baseSeconds: number, levels: { [string]: number }, duration: number?): number
	if type(duration) == "number" and duration > 0 and duration <= baseSeconds then return duration end
	return faster(baseSeconds, levels.OvenSpeed or 0)
end

-- Watering moves the harvest deadline forward without changing this baseline.
function Upgrades.growSeconds(baseSeconds: number, levels: { [string]: number }, duration: number?): number
	if type(duration) == "number" and duration >= 1 and duration <= baseSeconds and duration % 1 == 0 then
		return duration
	end
	return faster(baseSeconds, levels.GrowSpeed or 0)
end

function Upgrades.enchantChance(levels: { [string]: number }): number
	return Upgrades.BaseEnchantChance + Upgrades.EnchantChancePerLevel * (levels.Enchant or 0)
end

-- Builds the next level. Call it only once the level is paid for, in Glimmer or Robux.
-- Before a speed change, freeze the best estimate for older plantings. Never move readyAt.
function Upgrades.raise(data: any, upgradeId: string, crops: { [string]: any })
	if upgradeId == "GrowSpeed" and data.garden then
		for _, plant in data.garden do
			local crop = crops[plant.cropId]
			if crop and crop.growSeconds then
				plant.duration = Upgrades.growSeconds(crop.growSeconds, data.upgrades, plant.duration)
			end
		end
	end
	data.upgrades[upgradeId] = (data.upgrades[upgradeId] or 0) + 1
end

-- Every outcome of a bake, in numbers. Roblox asks for this wherever currency that can
-- be bought with Robux is spent on something with a random result.
function Upgrades.oddsText(levels: { [string]: number }): string
	local lucky = math.floor(Upgrades.enchantChance(levels) * 100 + 0.5)
	return ("Every bake: %d%% Enchanted (sells for %dx), %d%% regular."):format(lucky, Upgrades.EnchantedMultiplier, 100 - lucky)
end

function Upgrades.sellPrice(basePrice: number, levels: { [string]: number }, enchanted: boolean?): number
	local multiplier = (1 + 0.10 * (levels.Display or 0)) * (1 + 0.05 * (levels.Decor or 0))
	if enchanted then
		multiplier *= Upgrades.EnchantedMultiplier
	end
	return math.floor(basePrice * multiplier + 0.5)
end

-- The register never counts a display case towards a letter. A visitor
-- could buy that treat at any time. Repeated requests add up.
export type Sale = {
	lines: {{id: string, enchanted: boolean, amount: number, value: number}},
	count: number, total: number, forWishes: number, magic: number, quote: string,
}
function Upgrades.shopSale(data: any, recipes: {any}, extras: boolean): Sale
	local needed: {[string]: number} = {}
	for _, wish in data.wishes do
		local amount = wish.amount
		if type(wish.recipeId) == "string" then
			-- If an old letter has no usable quantity, keep that entire pile.
			needed[wish.recipeId] = (needed[wish.recipeId] or 0)
				+ (if type(amount) == "number" and amount > 0 and amount % 1 == 0 then amount else math.huge)
		end
	end
	local sale: Sale = {lines = {}, count = 0, total = 0, forWishes = 0, magic = 0, quote = ""}
	local parts = {if extras then "extra" else "all", tostring(data.stats.sold)}
	for _, recipe in recipes do
		local id = recipe.id
		for _, enchanted in {false, true} do
			local pile = if enchanted then data.enchanted else data.goods
			local stock = pile[id] or 0
			if stock <= 0 then continue end
			local keep = if enchanted then stock else math.min(stock, needed[id] or 0)
			if enchanted then sale.magic += keep else sale.forWishes += keep end
			local amount = if extras then stock - keep else stock
			local price = Upgrades.sellPrice(recipe.sellPrice, data.upgrades, enchanted)
			table.insert(parts, ("%s:%s:%d:%d:%d"):format(id, if enchanted then "E" else "P", stock, keep, price))
			if amount > 0 then
				table.insert(sale.lines, {id = id, enchanted = enchanted, amount = amount, value = amount * price})
				sale.count += amount
				sale.total += amount * price
			end
		end
	end
	sale.quote = table.concat(parts, "|")
	return sale
end

-- A customer or helper may change a shelf while Take back is in flight.
-- Compare the displayed case only, including gaps and gold plates.
function Upgrades.caseQuote(data: any, index: number): string
	local parts = {tostring(index)}
	for slot = 1, Upgrades.showcaseSlots(data.upgrades) do
		local item = data.showcase[("%d:%d"):format(index, slot)]
		if item then
			table.insert(parts, ("%d:%s:%s"):format(slot, item.recipeId, if item.enchanted then "E" else "P"))
		end
	end
	return table.concat(parts, "|")
end

-- Plan one ordinary treat per recipe each round, in the same order as
-- the recipe book. Helpers can leave copies and a slot for the baker.
export type CaseMove = {key: string, id: string}
function Upgrades.fillPlan(data: any, recipes: {any}, index: number, keep: {[string]: number}?, keepSlot: string?): {CaseMove}
	local plan: {CaseMove} = {}
	local used: {[string]: number} = {}
	local slots = Upgrades.showcaseSlots(data.upgrades)
	local slot = 1
	while slot <= slots do
		local before = #plan
		for _, recipe in recipes do
			local id = recipe.id
			local taken = used[id] or 0
			if (data.goods[id] or 0) <= taken + (if keep then keep[id] or 0 else 0) then continue end
			while slot <= slots do
				local key = ("%d:%d"):format(index, slot)
				slot += 1
				if key ~= keepSlot and not data.showcase[key] then
					table.insert(plan, {key = key, id = id})
					used[id] = taken + 1
					break
				end
			end
			if slot > slots then break end
		end
		if #plan == before then break end
	end
	return plan
end

function Upgrades.fillQuote(shelf: string, plan: {CaseMove}): string
	local parts = {shelf}
	for _, move in plan do
		table.insert(parts, move.key .. "=" .. move.id)
	end
	return table.concat(parts, "|")
end

-- The Sell panel and server search the same unlocked spaces, shelf by shelf.
-- When placing a held treat, only the case in front of the player is eligible.
function Upgrades.firstCaseSpace(levels: { [string]: number }, items: { [string]: any }, onlyCase: number?): (number?, string?)
	local cases, slots = Upgrades.showcaseCount(levels), Upgrades.showcaseSlots(levels)
	for index = 1, cases do
		if not onlyCase or index == onlyCase then
			for slot = 1, slots do
				local key = ("%d:%d"):format(index, slot)
				if not items[key] then return index, key end
			end
		end
	end
	return nil, nil
end

-- Plan a wish without moving anything. The UI and server both count ordinary
-- treats before enchanted ones, using the backpack first within each group.
export type Parcel = {
	plain: number, magic: number, slots: {string}, enchanted: number, packed: number,
}

-- The order of selected slots separates ordinary treats from gold ones.
-- Ignore all inventory outside this particular gift.
function Upgrades.parcelQuote(parcel: Parcel): string
	return ("%d/%d/%d/"):format(parcel.plain, parcel.magic, parcel.enchanted) .. table.concat(parcel.slots, ",")
end

function Upgrades.wishParcel(data: any, id: string, amount: number): Parcel
	local plain = math.min(amount, data.goods[id] or 0)
	local parcel: Parcel = {plain = plain, magic = 0, slots = {}, enchanted = 0, packed = plain}
	local cases, slots = Upgrades.showcaseCount(data.upgrades), Upgrades.showcaseSlots(data.upgrades)
	for _, magic in {false, true} do
		if magic then
			parcel.magic = math.min(amount - parcel.packed, data.enchanted[id] or 0)
			parcel.packed += parcel.magic
			parcel.enchanted = parcel.magic
		end
		if parcel.packed == amount then break end
		for case = 1, cases do
			for slot = 1, slots do
				local key = ("%d:%d"):format(case, slot)
				local item = data.showcase[key]
				if item and item.recipeId == id and (item.enchanted == true) == magic then
					table.insert(parcel.slots, key)
					parcel.packed += 1
					if magic then parcel.enchanted += 1 end
					if parcel.packed == amount then return parcel end
				end
			end
		end
	end
	return parcel
end

return Upgrades
