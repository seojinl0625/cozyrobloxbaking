--!strict
-- The town market's six stalls. Each stall shows a few offers that change every time
-- the market restocks (Constants.MarketRestockSeconds). Every player can buy each offer
-- up to `limit` times per restock. Often a stall also has a limited-edition decoration.
--
-- The stock is worked out from the restock number alone (a seeded Random), so the
-- server and every client agree on it without sending anything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))
local Decor = require(script.Parent:WaitForChild("Decor"))

export type Offer = {
	key: string, -- unique in a restock, e.g. "Fruit:Strawberries"
	stallId: string,
	kind: "Ingredient" | "Decor",
	id: string,
	amount: number, -- how many you get for one purchase
	price: number,
	limit: number, -- purchases per player per restock
	limited: boolean, -- a limited-edition decoration
}

export type Stall = {
	id: string,
	name: string,
	icon: string,
	-- What this stall can stock: ingredients as { id, amount, price }, decorations by id.
	ingredients: { { id: string, amount: number, price: number } },
	decor: { string },
	shows: number, -- offers shown per restock (before any limited edition)
}

local stalls: { Stall } = {
	{ id = "Fruit", name = "Fruit Stall", icon = "🍓", shows = 2, decor = {}, ingredients = {
		{ id = "Strawberries", amount = 4, price = 14 },
		{ id = "Pistachios", amount = 3, price = 40 },
		{ id = "Cocoa", amount = 4, price = 38 },
	} },
	{ id = "Flowers", name = "Flower Stall", icon = "💐", shows = 2, ingredients = {}, decor = { "MushroomLamp", "FlowerCart", "OwlPerch" } },
	{ id = "Bakery", name = "Miller's Stall", icon = "🌾", shows = 2, decor = {}, ingredients = {
		{ id = "Flour", amount = 12, price = 18 },
		{ id = "RiceFlour", amount = 8, price = 18 },
		{ id = "Sugar", amount = 8, price = 18 },
	} },
	{ id = "Dairy", name = "Dairy Stall", icon = "🥛", shows = 2, decor = {}, ingredients = {
		{ id = "Milk", amount = 8, price = 18 },
		{ id = "Butter", amount = 6, price = 18 },
		{ id = "Eggs", amount = 6, price = 18 },
	} },
	{ id = "Spices", name = "Spice Stall", icon = "🫙", shows = 2, decor = {}, ingredients = {
		{ id = "Matcha", amount = 3, price = 60 },
		{ id = "RedBeans", amount = 4, price = 26 },
		{ id = "Cocoa", amount = 4, price = 36 },
		{ id = "Honey", amount = 5, price = 18 },
	} },
	{ id = "Sweets", name = "Sweet Stall", icon = "🍭", shows = 2, ingredients = {
		{ id = "Honey", amount = 4, price = 16 },
		{ id = "Sugar", amount = 10, price = 22 },
	}, decor = { "TeacupTower", "CandyToadstools" } },
}

local byId: { [string]: Stall } = {}
for _, stall in stalls do
	byId[stall.id] = stall
end

local LIMITED_CHANCE = 0.45 -- per stall, per restock

local Market = {
	Stalls = stalls,
	ById = byId,
	RestockSeconds = Constants.MarketRestockSeconds,
}

-- Which restock it is at a given Workspace:GetServerTimeNow() time.
function Market.cycle(serverTime: number): number
	return math.floor(serverTime / Market.RestockSeconds)
end

-- Seconds until the next restock.
function Market.restockIn(serverTime: number): number
	return Market.RestockSeconds - (serverTime % Market.RestockSeconds)
end

-- Everything for sale in one restock, stall by stall (same answer everywhere).
function Market.stock(cycle: number): { [string]: { Offer } }
	local result: { [string]: { Offer } } = {}
	for stallIndex, stall in stalls do
		local rng = Random.new(cycle * 97 + stallIndex * 13)
		local pool: { Offer } = {}
		for _, entry in stall.ingredients do
			local wiggle = rng:NextNumber(0.85, 1.15)
			table.insert(pool, {
				key = ("%s:%s"):format(stall.id, entry.id),
				stallId = stall.id,
				kind = "Ingredient",
				id = entry.id,
				amount = entry.amount,
				price = math.max(1, math.floor(entry.price * wiggle + 0.5)),
				limit = rng:NextInteger(2, 4),
				limited = false,
			})
		end
		for _, decorId in stall.decor do
			local item = Decor.ById[decorId]
			if item then
				table.insert(pool, {
					key = ("%s:%s"):format(stall.id, decorId),
					stallId = stall.id,
					kind = "Decor",
					id = decorId,
					amount = 1,
					price = item.price,
					limit = 1,
					limited = false,
				})
			end
		end
		-- Shuffle and keep a few.
		for i = #pool, 2, -1 do
			local j = rng:NextInteger(1, i)
			pool[i], pool[j] = pool[j], pool[i]
		end
		local offers: { Offer } = {}
		for i = 1, math.min(stall.shows, #pool) do
			table.insert(offers, pool[i])
		end
		if rng:NextNumber() < LIMITED_CHANCE and #Decor.Limited > 0 then
			local item = Decor.Limited[rng:NextInteger(1, #Decor.Limited)]
			local special: Offer = {
				key = ("%s:%s"):format(stall.id, item.id),
				stallId = stall.id,
				kind = "Decor",
				id = item.id,
				amount = 1,
				price = item.price,
				limit = 1,
				limited = true,
			}
			table.insert(offers, 1, special)
		end
		result[stall.id] = offers
	end
	return result
end

return table.freeze(Market)
