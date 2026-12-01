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
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Ingredients = require(Config:WaitForChild("Ingredients"))

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Bakery = require(script.Parent:WaitForChild("Bakery"))
local Plots = require(script.Parent:WaitForChild("Plots"))

type Data = PlayerData.Data

local TICK = 4 -- seconds between rounds of work

local Workers = {}

local jobs: { [string]: (Player, Data) -> string? } = {}

jobs.OvenKeeper = function(player, _data)
	if Bakery.run(player, "CollectAll") then
		return "Took the treats out of the oven 🔥"
	end
	return nil
end

jobs.Apprentice = function(player, data)
	local before = data.pot.recipeId
	local ok, message = Bakery.run(player, "Quick", "Pot")
	if not ok then
		return nil
	end
	return if before then "Poured the batter 🥣" else (message or "Started mixing 🥄")
end

jobs.Shopkeeper = function(player, data)
	local stocked = 0
	for case = 1, Upgrades.showcaseCount(data.upgrades) do
		if Bakery.run(player, "StockCase", case) then
			stocked += 1
		end
	end
	return if stocked > 0 then "Filled the showcases ✨" else nil
end

jobs.Gardener = function(player, data)
	-- Note what's ripe, pick it all, then sow the same crops again.
	local replant: { [number]: string } = {}
	for bed = 1, Upgrades.gardenBedCount(data.upgrades) do
		local growing = data.garden[tostring(bed)]
		if growing and os.time() >= growing.readyAt then
			replant[bed] = growing.cropId
		end
	end
	if not next(replant) or not Bakery.run(player, "HarvestAll") then
		return nil
	end
	local sown = 0
	for bed, cropId in replant do
		local crop = Ingredients.ById[cropId]
		if crop and data.coins >= (crop.seedPrice or math.huge) and Bakery.run(player, "PlantSeed", cropId, bed) then
			sown += 1
		end
	end
	return if sown > 0 then "Picked the ripe crops and sowed new seeds 🌱" else "Picked the ripe crops 🌱"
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
