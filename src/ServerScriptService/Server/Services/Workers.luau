--!strict
-- Hired shop workers at work. Every few seconds each hired worker does their one job
-- for their player (through Bakery.run, so the same rules apply as when you do it
-- yourself), and their name tag shows what they just did.
--
-- The Cashier and the Town Crier work inside Services/Customers instead: the Cashier
-- serves visitors waiting at the counter, the Crier brings visitors more often.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Staff = require(Config:WaitForChild("Workers"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Recipes = require(Config:WaitForChild("Recipes"))
local Ingredients = require(Config:WaitForChild("Ingredients"))

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Bakery = require(script.Parent:WaitForChild("Bakery"))
local Plots = require(script.Parent:WaitForChild("Plots"))

type Data = PlayerData.Data

local TICK = 4 -- seconds between rounds of work

local Workers = {}

local jobs: { [string]: (Player, Data) -> string? } = {}

-- The two worktops share a short walk. A fresh batch stays available
-- at either one. Walking away never requires a second trip to resume.
local KITCHEN = {Pot = true, Oven = true}
local POT_ONLY = {Pot = true}
local function atKitchen(player: Player, kinds: {[string]: boolean}): boolean
	return Plots.nearStation(player, kinds, Bakery.QuickStations.Oven.range, nil)
end

jobs.OvenKeeper = function(player, data)
	if not next(data.ovens) then return nil end
	local through = if atKitchen(player, KITCHEN) then os.time() - Staff.FirstTurnSeconds else nil
	local before = data.stats.baked
	if Bakery.run(player, "CollectAll", through) then
		return ("Collected %d"):format(data.stats.baked - before)
	end
	return nil
end

jobs.Apprentice = function(player, data)
	local before = data.pot.recipeId
	-- A choice reserves even an empty pot while its owner shops or gardens.
	local choice = data.pot.choice
	if not before and choice and data.recipes[choice] and Recipes.ById[choice] then
		return nil
	end
	if before then
		local ready = data.pot.readyAt or 0
		local now = os.time()
		if now < ready or (now < ready + Staff.FirstTurnSeconds and atKitchen(player, KITCHEN)) then
			return nil
		end
	elseif atKitchen(player, POT_ONLY) then
		-- A child may still be browsing the recipe pictures.
		return nil
	end
	local batches = data.pot.batches or 1
	local ok = Bakery.run(player, "Quick", "Pot")
	if not ok then
		return nil
	end
	if before then
		local left = if data.pot.recipeId then data.pot.batches or 1 else 0
		return ("Poured %d"):format(batches - left)
	end
	local recipe = data.pot.recipeId and Recipes.ById[data.pot.recipeId]
	return if recipe then "Mixing " .. recipe.icon else "Mixing"
end

jobs.Shopkeeper = function(player, data)
	local stocked = 0
	for case = 1, Upgrades.showcaseCount(data.upgrades) do
		if Bakery.run(player, "StockCase", case) then
			stocked += 1
		end
	end
	return if stocked > 0 then ("Stocked %d %s"):format(stocked, if stocked == 1 then "case" else "cases") else nil
end

jobs.Gardener = function(player, data)
	if not next(data.garden) then return nil end
	-- Use the same deadline for picking and buying replacement seeds,
	-- even if another bed ripens during this round.
	local reach = Bakery.QuickStations.Garden
	local through = os.time()
	if Plots.nearStation(player, reach.kinds, reach.range, nil) then
		through -= Staff.FirstTurnSeconds
	end
	local replant: { [number]: string } = {}
	local beds = Upgrades.gardenBedCount(data.upgrades)
	for bed = 1, beds do
		local growing = data.garden[tostring(bed)]
		if growing and through >= growing.readyAt then
			replant[bed] = growing.cropId
		end
	end
	if not next(replant) or not Bakery.run(player, "HarvestAll", through) then
		return nil
	end
	-- Price one batch after picking so the fresh harvest counts toward the recipe.
	local choice = data.pot.choice
	local recipe = if choice and not data.pot.recipeId and data.recipes[choice] then Recipes.ById[choice] else nil
	local reserve, space = 0, beds
	if recipe then
		local basket = Ingredients.BasketFor(data, recipe)
		local seeds = Ingredients.SeedPlan(data, basket, beds)
		reserve = if basket.gift then data.coins else basket.cost + seeds.cost
		-- Leave a bed for each missing crop, even if other seeds are affordable.
		space -= #seeds.grow
		for bed = 1, beds do
			if data.garden[tostring(bed)] then space -= 1 end
		end
	end

	local spent = 0
	for bed = 1, beds do
		if space <= 0 then break end
		local cropId = replant[bed]
		if not cropId then continue end
		local crop = Ingredients.ById[cropId]
		local price = crop and crop.seedPrice
		if price and data.coins - price >= reserve and Bakery.run(player, "PlantSeed", cropId, bed) then
			spent += price
			space -= 1
		end
	end
	if spent > 0 then return ("Seeds -%d ✨"):format(spent) end
	return if recipe then "Picked for free!" else "Picked crops"
end

local function work(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	for id, job in jobs do
		if data.workers[id] then
			local ok, said = pcall(job, player, data)
			if ok and said then
				Plots.workerSays(player, id, said)
			elseif not ok then
				warn("[Workers]", id, said)
			end
		end
	end
end

function Workers.start()
	task.spawn(function()
		while true do
			task.wait(TICK)
			for _, player in Players:GetPlayers() do
				task.spawn(work, player)
			end
		end
	end)
end

return Workers
