--!strict
-- Server entry point. Wires remotes, player data, the bakery loop, world stations and
-- each player's kitchen (enchanted mixing pot + clay oven).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local PlayerData = require(script.Parent.Services.PlayerData)
local Bakery = require(script.Parent.Services.Bakery)
local Wishes = require(script.Parent.Services.Wishes)
local Kitchen = require(script.Parent.Services.Kitchen)
local BuildBakery = require(script.Parent.World.BuildBakery)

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

local notify = Instance.new("RemoteEvent")
notify.Name = "Notify" -- server -> client: a short message to show
notify.Parent = remotes

remotes.Parent = ReplicatedStorage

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
	Kitchen.refresh(player, data)
	stateEvent:FireClient(player, {
		data = data,
		serverTime = os.time(),
	})
end)

Players.PlayerRemoving:Connect(Bakery.forget)

-- World --------------------------------------------------------------------
BuildBakery.build()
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
			notify:FireClient(player, "That's someone else's kitchen. Yours has your name above it!")
			return
		end
		openPanel:FireClient(player, stationId)
	end)
end

for _, descendant in Workspace:GetDescendants() do
	hookPrompt(descendant)
end
Workspace.DescendantAdded:Connect(hookPrompt)

Kitchen.start()
PlayerData.start()
