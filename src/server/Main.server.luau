--!strict
-- Server entry point. Wires remotes, player data, the bakery loop and world stations.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local PlayerData = require(script.Parent.Services.PlayerData)
local Bakery = require(script.Parent.Services.Bakery)
local Wishes = require(script.Parent.Services.Wishes)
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

remotes.Parent = ReplicatedStorage

-- A puff of sparkles at the station when something magical happens.
-- Any station part with a ParticleEmitter named "Sparkle" joins in.
local SPARKLE_STATIONS = {
	Collect = "Oven",
	CollectAll = "Oven",
	HarvestAll = "Garden",
	GrantWish = "Wishes",
	LearnRecipe = "Recipes",
}

local function sparkle(stationId: string)
	for _, descendant in Workspace:GetDescendants() do
		if descendant:IsA("ParticleEmitter") and descendant.Name == "Sparkle" then
			local holder = descendant.Parent
			if holder and holder:GetAttribute("BakeryStation") == stationId then
				descendant:Emit(24)
			end
		end
	end
end

request.OnServerInvoke = function(player, action, a, b)
	local ok, message = Bakery.handle(player, action, a, b)
	local stationId = ok and type(action) == "string" and SPARKLE_STATIONS[action]
	if stationId then
		task.spawn(sparkle, stationId)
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
	local stationId = prompt.Parent and prompt.Parent:GetAttribute("BakeryStation")
	if type(stationId) ~= "string" then
		return
	end
	prompt.Triggered:Connect(function(player)
		openPanel:FireClient(player, stationId)
	end)
end

for _, descendant in Workspace:GetDescendants() do
	hookPrompt(descendant)
end
Workspace.DescendantAdded:Connect(hookPrompt)

PlayerData.start()
