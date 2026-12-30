--!strict
-- Loads, holds and saves each player's bakery. All state lives on the server;
-- clients only ever get a read-only snapshot.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local Recipes = require(Shared:WaitForChild("Config"):WaitForChild("Recipes"))

export type Oven = {
	recipeId: string,
	readyAt: number, -- os.time() when it finishes; keeps baking while offline
	duration: number?, -- fixed at pouring time, absent from older batches
}

export type Plot = {
	cropId: string,
	duration: number?, -- planting time before watering, absent on older crops
	watered: boolean?, -- missing on older saves and fresh plantings
	readyAt: number, -- os.time() when it can be harvested; keeps growing while offline
}

-- The enchanted mixing pot holds one batch of batter at a time. Empty when recipeId is nil.
export type Pot = {
	recipeId: string?,
	readyAt: number?, -- os.time() when the batter is mixed
	last: string?, -- the last recipe mixed, so E at the pot can mix it again
	batches: number?, -- batches of batter in the pot (a Bigger Mixing Pot holds more)
	choice: string?, -- the recipe picked at the pot, before mixing
	added: { [string]: number }?, -- ingredients dropped into the pot so far
}

export type ShowcaseItem = {
	recipeId: string,
	enchanted: boolean?,
}

export type Wish = {
	customerId: string,
	recipeId: string,
	amount: number,
	reward: number,
	reason: string,
}

export type Data = {
	coins: number, -- shown to players as Glimmer
	ingredients: { [string]: number },
	goods: { [string]: number }, -- ordinary treats waiting in the shop window
	enchanted: { [string]: number }, -- Enchanted treats, sell for more
	upgrades: { [string]: number },
	recipes: { [string]: boolean },
	pot: Pot,
	owned: { [string]: boolean }, -- furniture, rooms (Config/Shop) and decorations (Config/Decor)
	decor: { string }, -- decorations set out in the cottage, in spot order
	workers: { [string]: boolean }, -- shop workers hired (Config/Workers)
	tutorialDone: boolean, -- the first-time tutorial has been finished or skipped
	breadStyle: string, -- cosmetic flour and scoring pattern
	tartStyle: string, -- cosmetic pattern for all displayed strawberry tarts
	showcase: { [string]: ShowcaseItem }, -- treats in the glass showcases, keyed "case:slot"
	market: { cycle: number, bought: { [string]: number } }, -- purchases this restock
	ovens: { [string]: Oven }, -- clay ovens, keyed by slot number as a string ("1", "2"...)
	garden: { [string]: Plot }, -- keyed by bed number as a string
	wishes: { Wish },
	stats: { baked: number, sold: number, earned: number, wishes: number, enchanted: number },
	receipts: { string }, -- Robux purchases already handed over, newest last (Services/Purchases)
	plans: { [string]: { id: string, level: number } }, -- the upgrade level each open Robux offer is for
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

-- A failed read is not evidence of a new player. Never persist a fallback
-- bakery over an existing profile. This flag lives only on the server.
local writable: { [Player]: boolean } = {}
local profiles: { [Player]: Data } = {}
local listeners: { (Player, Data) -> () } = {}

local function defaultData(): Data
	return {
		coins = Constants.StartingCoins,
		ingredients = table.clone(Constants.StartingIngredients),
		goods = {},
		enchanted = {},
		upgrades = {},
		recipes = { [Recipes.StarterId] = true },
		pot = {},
		owned = {},
		decor = {},
		workers = {},
		tutorialDone = false,
		breadStyle = Recipes.BreadStyles[1],
		tartStyle = Recipes.TartStyles[1],
		showcase = {},
		market = { cycle = 0, bought = {} },
		ovens = {},
		garden = {},
		wishes = {},
		stats = { baked = 0, sold = 0, earned = 0, wishes = 0, enchanted = 0 },
		receipts = {},
		plans = {},
	}
end

-- Fill in any fields added after a player's data was first saved.
local function reconcile(saved: any): Data
	local data = defaultData()
	if type(saved) ~= "table" then
		return data
	end
	for key, value in saved do
		local default = (data :: any)[key]
		if default == nil or type(value) ~= type(default) then
			continue
		end
		if key == "stats" then
			-- Merge so stats added later start at their default.
			for statKey, statValue in value do
				if type(statValue) == "number" then
					(data.stats :: any)[statKey] = statValue
				end
			end
		else
			(data :: any)[key] = value
		end
	end
	if not table.find(Recipes.BreadStyles, data.breadStyle) then
		data.breadStyle = Recipes.BreadStyles[1]
	end
	if not table.find(Recipes.TartStyles, data.tartStyle) then
		data.tartStyle = Recipes.TartStyles[1]
	end
	data.recipes[Recipes.StarterId] = true
	return data
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function load(player: Player)
	local saved = nil
	local canSave = false
	if store then
		local ok, result = pcall(function()
			return (store :: DataStore):GetAsync(keyFor(player))
		end)
		if ok and (result == nil or type(result) == "table") then
			saved = result
			canSave = true
		else
			warn("[PlayerData] Load failed for", player.Name, result)
		end
	end
	if player.Parent == nil then
		return
	end
	writable[player] = canSave
	profiles[player] = reconcile(saved)
	PlayerData.changed(player)
end

local function save(player: Player): boolean
	local data = profiles[player]
	if not data or not store or not writable[player] then
		return false
	end
	local ok, err = pcall(function()
		(store :: DataStore):SetAsync(keyFor(player), data)
	end)
	if not ok then
		warn("[PlayerData] Save failed for", player.Name, err)
	end
	return ok
end

function PlayerData.canSave(player: Player): boolean
	return writable[player] == true
end

-- Saves right away. True only once the bakery is safely stored.
function PlayerData.saveNow(player: Player): boolean
	return save(player)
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
	-- This also runs on load. Grant the page before publishing any snapshot,
	-- even when a bulk sale jumps past the last stamp.
	if data.stats.sold >= Recipes.PicnicGoal then
		data.recipes[Recipes.PicnicId] = true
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
		writable[player] = nil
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
