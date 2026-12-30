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

-- One recipe at a time. The pot and the shelf both count towards this batch.
-- The client renders this quote and the server recomputes it at checkout.
export type Basket = {
	cost: number,
	basics: {string},
	crops: {string},
	fromShelf: {[string]: number},
	missing: {[string]: number},
	gift: boolean,
	quote: string,
}

local function basket(data: any, recipe: {id: string, ingredients: {[string]: number}}): Basket
	local added = data.pot.added or {}
	local basics, crops, fromShelf, shortages = {}, {}, {}, {}
	local lines = {recipe.id}
	local cost = 0
	for _, item in list do
		local needed = recipe.ingredients[item.id]
		if not needed then continue end
		local remaining = math.max(0, needed - (added[item.id] or 0))
		local take = math.min(remaining, data.ingredients[item.id] or 0)
		fromShelf[item.id] = take
		local missing = remaining - take
		if missing > 0 then
			shortages[item.id] = missing
			local name = ("%d %s %s"):format(missing, item.icon, item.name)
			table.insert(lines, item.id .. "=" .. missing)
			if item.source == "Garden" then
				table.insert(crops, name)
			else
				table.insert(basics, name)
				cost += missing * (item.price :: number)
			end
		end
	end
	-- A stranded baker can always get back to selling one loaf. Never give loose stock.
	local gift = recipe.id == "CountryBread" and cost > data.coins and not data.pot.recipeId
		and next(data.ovens) == nil and next(data.goods) == nil
		and next(data.enchanted) == nil and next(data.showcase) == nil
	if gift then cost = 0 end
	table.insert(lines, if gift then "gift" else tostring(cost))
	return {
		cost = cost, basics = basics, crops = crops, fromShelf = fromShelf, missing = shortages,
		gift = gift, quote = table.concat(lines, "|"),
	}
end

-- The first loaf card and its walking directions must agree on whether
-- the next tap uses only pantry stock. Partial bowls use the full menu.
local function starterBasket(data: any, recipe: {id: string, ingredients: {[string]: number}}): Basket?
	local pot = data.pot
	if not data.recipes or not data.recipes[recipe.id] or pot.recipeId
		or (pot.choice and pot.choice ~= recipe.id) or (pot.added and next(pot.added)) then return nil end
	for id, learned in data.recipes do
		if learned and id ~= recipe.id then return nil end
	end
	local offer = basket(data, recipe)
	return if offer.cost == 0 and not offer.gift and #offer.crops == 0 then offer else nil
end

-- Planted crops cover future harvests, never today's mixing bowl.
-- Count each unlocked bed once. A dry crop still ripens without water.
local function seedPlan(data: any, listForBatch: Basket, bedCount: number)
	local price = 0
	local grow: {string} = {}
	local planted: {string} = {}
	local covered: {[string]: boolean} = {}
	for _, crop in garden do
		local missing = listForBatch.missing[crop.id]
		if not missing then continue end
		local harvest = crop.yield :: number
		for bed = 1, bedCount do
			local plant = data.garden and data.garden[tostring(bed)]
			if plant and plant.cropId == crop.id then missing -= harvest end
			if missing <= 0 then break end
		end
		local name = crop.icon .. " " .. crop.name
		if missing > 0 then
			price += math.ceil(missing / harvest) * (crop.seedPrice :: number)
			table.insert(grow, name)
		else
			covered[crop.id] = true
			table.insert(planted, name)
		end
	end
	return {cost = price, grow = grow, planted = planted, covered = covered}
end

-- Learning buys only the recipe. Keep the first batch estimate in the
-- confirmation too, since a harvest or visitor sale can change the decision.
local function lessonBudget(data: any, recipe: {id: string, ingredients: {[string]: number}, unlockPrice: number}, beds: number)
	local supplies = basket(data, recipe)
	local seed = seedPlan(data, supplies, beds).cost
	return {
		left = data.coins - recipe.unlockPrice,
		seed = seed,
		pantry = supplies.cost,
		quote = table.concat({recipe.id, recipe.unlockPrice, data.coins, seed, supplies.cost}, "|"),
	}
end

-- The first tart offers one seed in an empty garden. A changed recipe,
-- harvest or new plant cancels the offer even if the seed still costs six.
local function tartSeedOffer(data: any, recipe: {id: string, ingredients: {[string]: number}}, bed: number)
	if bed ~= 1 or next(data.garden) or data.pot.choice ~= recipe.id or data.pot.recipeId
		or not data.recipes[recipe.id] then return nil end
	local supplies = basket(data, recipe)
	local missing = supplies.missing.Strawberries
	local price = byId.Strawberries.seedPrice :: number
	if not missing or data.coins < price then return nil end
	local left = data.coins - price
	return {
		left = left, missing = missing, pantry = supplies.cost,
		key = table.concat({"GardenSeed", "Strawberries", bed, price, left, missing, supplies.cost, supplies.quote}, "_"),
	}
end

return {
	TartSeedOffer = tartSeedOffer,
	LessonBudget = lessonBudget,
	SeedPlan = seedPlan,
	BasketFor = basket,
	StarterBasket = starterBasket,
	List = list,
	ById = byId,
	Pantry = pantry,
	Garden = garden,
}
