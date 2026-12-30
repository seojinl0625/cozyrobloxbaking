--!strict
-- Server entry point. Wires remotes, player data, the bakery loop, world stations and
-- the neighborhood of identical cottages (one per player, each with its own spawn,
-- enchanted mixing pot and clay oven).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local PlayerData = require(script.Parent.Services.PlayerData)
local Bakery = require(script.Parent.Services.Bakery)
local Purchases = require(script.Parent.Services.Purchases)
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

-- Before the world is built, so no receipt can arrive without a handler.
Purchases.start(function(player, message)
	notify:FireClient(player, message)
end)

-- Little 3D models of every ingredient, for the pictures in the mixing pot's recipe screen.
IngredientModels.publishPreviews()

-- Preview the same geometry that is placed under glass.
local TreatModels = require(script.Parent.World.TreatModels)
local Recipes = require(Shared.Config.Recipes)
local patterns = Instance.new("Folder")
patterns.Name = "TartPreviews"
for _, style in Recipes.TartStyles do
	local model = TreatModels.build("StrawberryTart", patterns, CFrame.identity, 1, style)
	model.Name = style
end
patterns.Parent = ReplicatedStorage
local loaves = Instance.new("Folder")
loaves.Name = "BreadPreviews"
for _, style in Recipes.BreadStyles do
	local model = TreatModels.build(Recipes.StarterId, loaves, CFrame.identity, 1, style)
	model.Name = style
end
loaves.Parent = ReplicatedStorage
TreatModels.build(Recipes.PicnicId, ReplicatedStorage, CFrame.identity, 1)

-- The fresh tray reuses the existing cookie, bread and tart patterns.
local previews = Instance.new("Folder")
previews.Name = "TreatPreviews"
for _, recipe in Recipes.List do
	if recipe.id ~= "StrawberryTart" and recipe.id ~= Recipes.PicnicId and recipe.id ~= Recipes.StarterId then
		TreatModels.build(recipe.id, previews, CFrame.identity, 1)
	end
end
local Showcase = require(script.Parent.World.Showcase)
Showcase.previewPlate(previews)
previews.Parent = ReplicatedStorage

-- A puff of sparkles at the station when something magical happens.
-- Any station part with a ParticleEmitter named "Sparkle" joins in.
local SPARKLE_STATIONS = {
	MixPot = "Pot",
	BasketMix = "Pot",
	StartBake = "Oven",
	Collect = "Oven",
	CollectAll = "Oven",
	HarvestAll = "Garden",
	GrantWish = "Wishes",
	LearnRecipe = "Recipes",
}

-- A physical prompt already tells us which case, bed or oven to light.
-- Menu actions search just the small set of live station holders.
local function sparkle(stationId: string, player: Player, source: Instance?)
	local function emit(holder: Instance)
		if not holder:IsDescendantOf(Workspace) or holder:GetAttribute("Hidden")
			or holder:GetAttribute("BakeryStation") ~= stationId then return end
		local owner = holder:GetAttribute("Owner")
		if owner ~= nil and owner ~= player.UserId then return end
		local effect = holder:FindFirstChild("Sparkle")
		if effect and effect:IsA("ParticleEmitter") then effect:Emit(24) end
	end
	if source then
		emit(source)
		return
	end
	for _, holder in CollectionService:GetTagged(Constants.StationTag) do
		emit(holder)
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
	Bakery.syncCase(player, data)
	Carry.sync(player, data)
	stateEvent:FireClient(player, {
		data = data,
		serverTime = os.time(),
		sessionOnly = not PlayerData.canSave(player),
		wishKeys = Wishes.keys(data),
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
	-- Customer orders have a short-lived Serve handler in Customers.
	if stationId == "Customer" then return end
	-- Includes prebuilt cottages and dynamically created kitchen kits.
	holder:AddTag(Constants.StationTag)
	if stationId == "Stall" then holder:AddTag(Constants.StallTag) end
	prompt.Triggered:Connect(function(player)
		-- A queued callback may outlive the tray it was drawn for.
		if stationId == "Oven" and (not prompt.Enabled or prompt.Parent ~= holder
			or holder:FindFirstChild("StationPrompt") ~= prompt) then return end
		if holder:GetAttribute("Hidden") == true then return end
		local owner = holder:GetAttribute("Owner")
		if owner ~= nil and owner ~= player.UserId then
			notify:FireClient(player, "This isn't your cottage. Yours has your name over the door!")
			return
		end
		local caseId = if stationId == "Case" then tostring(holder:GetAttribute("CaseIndex")) else nil
		-- The nearest item opens the whole cart. Looking is always free.
		if stationId == "CartItem" and holder:IsA("BasePart") then
			openPanel:FireClient(player, "Pantry", holder:GetAttribute("IngredientId"))
			return
		end
		-- E at a quick station does the next step right away; everything else (and F)
		-- opens the station's menu.
		if stationId == "Bed" or stationId == "Garden" then
			local source = if stationId == "Bed" then holder else prompt
			if os.clock() < (source:GetAttribute("GardenActionAfter") or 0) then return end
		end
		if stationId == "Bed" and holder:GetAttribute("Ready") ~= true then
			local cropId = holder:GetAttribute("CropId")
			if holder:GetAttribute("Locked") == true then
				-- Looking at a locked bed is free. Only the priced button buys it.
				openPanel:FireClient(player, "Garden", "GardenBeds")
				return
			elseif cropId == nil or cropId == "" or holder:GetAttribute("Watered") == true then
				openPanel:FireClient(player, "Garden") -- choose a seed or check the growing timer
				return
			elseif holder:GetAttribute("Watered") == false then
				local bed = holder:GetAttribute("GardenBed")
				local data = PlayerData.get(player)
				local plant = data and data.garden[tostring(bed)]
				if plant and plant.cropId == cropId then
					local _, message = Bakery.handle(player, "WaterBed", bed, {cropId = cropId, readyAt = plant.readyAt})
					if message then notify:FireClient(player, message) end
				end
				return
			end
		end
		local extra: any = holder:GetAttribute("GardenBed") or holder:GetAttribute("CaseIndex")
		if prompt:GetAttribute("Quick") == true and stationId then
			if stationId == "Oven" and Bakery.ovenSettling(player) then return end
			-- The same button can move to a glass case after the last guest.
			if stationId == "Case" and (Customers.justServed(player) or Bakery.caseSettling(player)) then return end
			if stationId == "Case" and os.clock() < (holder:GetAttribute("CaseViewUntil") or 0) then
				openPanel:FireClient(player, "Display", caseId)
				return
			end
			local choice, trays = Bakery.needsChoice(player, stationId :: string, holder:GetAttribute("CaseIndex"), prompt.ActionText)
			if stationId == "Oven" then extra = trays end
			if choice then
				openPanel:FireClient(player, choice, caseId)
				return
			end
		end
		if (prompt:GetAttribute("Quick") == true or stationId == "Bed") and Bakery.QuickStations[stationId :: string] then
			local ok, message = Bakery.handle(player, "Quick", stationId, extra, holder :: BasePart)
			-- Only the owner gets a basket receipt. Leave the sale fields
			-- empty so the crop pictures cannot trigger a guest payment.
			if ok and message and (stationId == "Bed" or stationId == "Garden") then
				notify:FireClient(player, message, nil, nil, true)
			elseif message and (not ok or message:find(Constants.EnchantedIcon, 1, true)) then
				notify:FireClient(player, message)
			end
			if ok then
				task.spawn(sparkle, stationId, player, holder)
			end
			return
		end
		if stationId == "Case" then
			openPanel:FireClient(player, "Display", caseId)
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
Customers.start(notify, openPanel)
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
