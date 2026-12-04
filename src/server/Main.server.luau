--!strict
-- Server entry point. Wires remotes, player data, the bakery loop, world stations and
-- the neighborhood of identical cottages (one per player, each with its own spawn,
-- enchanted mixing pot and clay oven).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local PlayerData = require(script.Parent.Services.PlayerData)
local Bakery = require(script.Parent.Services.Bakery)
local Wishes = require(script.Parent.Services.Wishes)
local Plots = require(script.Parent.Services.Plots)
local Customers = require(script.Parent.Services.Customers)
local DayNight = require(script.Parent.Services.DayNight)
local Carry = require(script.Parent.Services.Carry)
local Gestures = require(script.Parent.Services.Gestures)
local Workers = require(script.Parent.Services.Workers)
local BuildBakery = require(script.Parent.World.BuildBakery)
local IngredientModels = require(script.Parent.World.IngredientModels)

-- Remotes ------------------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = Constants.RemotesFolderName

local request = Instance.new("RemoteFunction")
request.Name = "Request" -- client -> server: (action, a, b) -> (ok, message)
request.Parent = remotes

local stateEvent = Instance.new("RemoteEvent")
stateEvent.Name = "State" -- server -> client: snapshot of the player's bakery
stateEvent.Parent = remotes

local openPanel = Instance.new("RemoteEvent")
openPanel.Name = "OpenPanel" -- server -> client: a station was used
openPanel.Parent = remotes

local gesture = Instance.new("RemoteEvent")
gesture.Name = "Gesture" -- server -> all clients: play a baking move on an avatar
gesture.Parent = remotes

local notify = Instance.new("RemoteEvent")
notify.Name = "Notify" -- server -> client: a short message to show
notify.Parent = remotes

remotes.Parent = ReplicatedStorage

-- Little 3D models of every ingredient, for the pictures in the mixing pot's recipe screen.
IngredientModels.publishPreviews()

-- A puff of sparkles at the station when something magical happens.
-- Any station part with a ParticleEmitter named "Sparkle" joins in.
local SPARKLE_STATIONS = {
	StartMix = "Pot",
	StartBake = "Oven",
	Collect = "Oven",
	CollectAll = "Oven",
	HarvestAll = "Garden",
	GrantWish = "Wishes",
	LearnRecipe = "Recipes",
	BuyItem = "Shop",
}

-- A player's own pot and oven only sparkle for them.
local function sparkle(stationId: string, player: Player)
	for _, descendant in Workspace:GetDescendants() do
		if descendant:IsA("ParticleEmitter") and descendant.Name == "Sparkle" then
			local holder = descendant.Parent
			local owner = holder and holder:GetAttribute("Owner")
			if holder and holder:GetAttribute("BakeryStation") == stationId and (owner == nil or owner == player.UserId) then
				descendant:Emit(24)
			end
		end
	end
end

request.OnServerInvoke = function(player, action, a, b)
	local ok, message = Bakery.handle(player, action, a, b)
	local stationId = if ok and type(action) == "string" then SPARKLE_STATIONS[action] else nil
	if stationId then
		task.spawn(sparkle, stationId, player)
	end
	return ok, message
end

-- Player state -------------------------------------------------------------
local function ensureLeaderstats(player: Player): IntValue
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		local coins = Instance.new("IntValue")
		coins.Name = Constants.CurrencyName
		coins.Parent = stats
		stats.Parent = player
	end
	return (stats :: Instance):FindFirstChild(Constants.CurrencyName) :: IntValue
end

PlayerData.onChanged(function(player, data)
	Wishes.refill(data) -- keeps the wishing well full, including on first load
	ensureLeaderstats(player).Value = data.coins
	Plots.refresh(player, data)
	Carry.sync(player, data)
	stateEvent:FireClient(player, {
		data = data,
		serverTime = os.time(),
	})
end)

Players.PlayerRemoving:Connect(Bakery.forget)

-- World --------------------------------------------------------------------
-- One cottage template, copied onto every plot in the neighborhood. A hand-made
-- "Bakery" model in ServerStorage (or Workspace) is used as the template if present.
local template = ServerStorage:FindFirstChild("Bakery") or Workspace:FindFirstChild("Bakery")
if template and template:IsA("Model") then
	template.Parent = ServerStorage
else
	template = BuildBakery.buildCottage()
end
local plotModels = BuildBakery.buildNeighborhood(template :: Model, Constants.PlotCount)
BuildBakery.applyLighting()

local function hookPrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local holder = prompt.Parent
	local stationId = if holder then holder:GetAttribute("BakeryStation") else nil
	if not holder or type(stationId) ~= "string" then
		return
	end
	(prompt :: ProximityPrompt).Triggered:Connect(function(player)
		local owner = holder:GetAttribute("Owner")
		if owner ~= nil and owner ~= player.UserId then
			notify:FireClient(player, "This isn't your cottage. Yours has your name over the door!")
			return
		end
		-- At the peddler's cart: E buys one of that item.
		if stationId == "CartItem" then
			local ingredientId = holder:GetAttribute("IngredientId")
			local amount = 1
			local ok, message = Bakery.handle(player, "BuyIngredient", ingredientId, amount)
			local puff = holder:FindFirstChild("Sparkle")
			if ok and puff and puff:IsA("ParticleEmitter") then
				puff:Emit(16)
			elseif not ok and message then
				notify:FireClient(player, message)
			end
			return
		end
		-- E at a quick station does the next step right away; everything else (and F)
		-- opens the station's menu.
		if stationId == "Bed" and holder:GetAttribute("Ready") ~= true then
			local cropId = holder:GetAttribute("CropId")
			if holder:GetAttribute("Locked") == true then
				-- E at a locked bed buys the next garden bed straight away.
				local ok, message = Bakery.handle(player, "BuyUpgrade", "GardenBeds")
				notify:FireClient(player, if ok then "🌱 A new garden bed is ready to plant!" else message or "Can't buy that yet")
				return
			elseif cropId == nil or cropId == "" then
				openPanel:FireClient(player, "Garden") -- empty bed: choose a seed
				return
			end
		end
		if prompt:GetAttribute("Quick") == true and stationId then
			local choice = Bakery.needsChoice(player, stationId :: string)
			if choice then
				openPanel:FireClient(player, choice)
				return
			end
		end
		if (prompt:GetAttribute("Quick") == true or stationId == "Bed") and Bakery.QuickStations[stationId :: string] then
			local ok, message = Bakery.handle(player, "Quick", stationId, holder:GetAttribute("GardenBed") or holder:GetAttribute("CaseIndex"))
			-- Successes show in the world (sparkles, the oven, the case); only speak up when
			-- something didn't work, or for an Enchanted bake.
			if message and (not ok or message:find(Constants.EnchantedIcon, 1, true)) then
				notify:FireClient(player, message)
			end
			if ok then
				task.spawn(sparkle, stationId, player)
			end
			return
		end
		if stationId == "Case" then
			openPanel:FireClient(player, "Display") -- the showcases are managed from the shop window tab
			return
		end
		if stationId == "Stall" then
			openPanel:FireClient(player, "Market", holder:GetAttribute("StallId"))
			return
		end
		openPanel:FireClient(player, stationId)
	end)
end

for _, descendant in Workspace:GetDescendants() do
	hookPrompt(descendant)
end
Workspace.DescendantAdded:Connect(hookPrompt)

Plots.start(plotModels)
Customers.start(notify)
DayNight.onChanged(function(isNight)
	local message = if isNight
		then "🌙 Night: the shop is closed. Tend the garden or decorate."
		else "☀️ Morning: the shop is open!"
	for _, player in Players:GetPlayers() do
		notify:FireClient(player, message)
	end
end)
DayNight.start()
Carry.start()
Gestures.start(gesture)
Workers.start()
PlayerData.start()
