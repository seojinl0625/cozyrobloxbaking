--!strict
-- Loads, holds and saves each player's bakery. All state lives on the server;
-- clients only ever get a read-only snapshot.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

export type Oven = {
	recipeId: string,
	readyAt: number, -- os.time() when it finishes; keeps baking while offline
}

export type Data = {
	coins: number,
	ingredients: { [string]: number },
	goods: { [string]: number },
	upgrades: { [string]: number },
	recipes: { [string]: boolean },
	ovens: { [string]: Oven }, -- keyed by slot number as a string ("1", "2"...)
	stats: { baked: number, sold: number, earned: number },
}

local PlayerData = {}

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Constants.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn("[PlayerData] DataStore unavailable, progress will not save:", result)
	end
end

local profiles: { [Player]: Data } = {}
local listeners: { (Player, Data) -> () } = {}

local function defaultData(): Data
	return {
		coins = Constants.StartingCoins,
		ingredients = {},
		goods = {},
		upgrades = {},
		recipes = { PlainLoaf = true },
		ovens = {},
		stats = { baked = 0, sold = 0, earned = 0 },
	}
end

-- Fill in any fields added after a player's data was first saved.
local function reconcile(saved: any): Data
	local data = defaultData()
	if type(saved) ~= "table" then
		return data
	end
	for key, value in saved do
		if (data :: any)[key] ~= nil and type(value) == type((data :: any)[key]) then
			(data :: any)[key] = value
		end
	end
	data.recipes.PlainLoaf = true
	return data
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function load(player: Player)
	local saved = nil
	if store then
		local ok, result = pcall(function()
			return (store :: DataStore):GetAsync(keyFor(player))
		end)
		if ok then
			saved = result
		else
			warn("[PlayerData] Load failed for", player.Name, result)
		end
	end
	if player.Parent == nil then
		return
	end
	profiles[player] = reconcile(saved)
	PlayerData.changed(player)
end

local function save(player: Player)
	local data = profiles[player]
	if not data or not store then
		return
	end
	local ok, err = pcall(function()
		(store :: DataStore):SetAsync(keyFor(player), data)
	end)
	if not ok then
		warn("[PlayerData] Save failed for", player.Name, err)
	end
end

function PlayerData.get(player: Player): Data?
	return profiles[player]
end

-- Call after every change so the client UI and leaderstats refresh.
function PlayerData.changed(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	for _, listener in listeners do
		task.spawn(listener, player, data)
	end
end

function PlayerData.onChanged(listener: (Player, Data) -> ())
	table.insert(listeners, listener)
end

function PlayerData.start()
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
	end)

	game:BindToClose(function()
		if RunService:IsStudio() and not store then
			return
		end
		local pending = 0
		for player in profiles do
			pending += 1
			task.spawn(function()
				save(player)
				pending -= 1
			end)
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait()
		end
	end)

	task.spawn(function()
		while true do
			task.wait(Constants.AutosaveSeconds)
			for player in profiles do
				task.spawn(save, player)
			end
		end
	end)
end

return PlayerData
