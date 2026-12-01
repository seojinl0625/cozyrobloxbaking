--!strict
-- The neighborhood: every player gets their own identical cottage (a "plot").
-- When a player joins they get the first empty plot:
--  * they spawn inside it (Player.RespawnLocation = that cottage's SpawnLocation)
--  * their name goes on the sign over the door
--  * their own enchanted mixing pot and clay oven appear at the kitchen nook
--  * every station in the cottage is theirs: the "Owner" attribute on each station part
--    is set to their UserId (the server checks it, the client hides other prompts)
-- Empty plots have Owner = 0, so nobody can use them until someone moves in.
--
-- Everyone starts with the same things (Constants.StartingCoins/StartingIngredients,
-- one pot, one oven). If more players join than there are plots, the extra player
-- spawns in the first cottage as a visitor and can still bake from the HUD.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Recipes = require(Shared:WaitForChild("Config"):WaitForChild("Recipes"))
local Upgrades = require(Shared:WaitForChild("Config"):WaitForChild("Upgrades"))

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Equipment = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Equipment"))

type Data = PlayerData.Data

type Plot = {
	model: Model,
	spawn: SpawnLocation?,
	nook: CFrame,
	stations: { BasePart },
	signs: { TextLabel },
	owner: Player?,
	kit: Equipment.Kit?,
	items: { [string]: Model }, -- shop furniture and rooms, shown once bought
	locks: { [string]: Model }, -- locked doors in front of rooms not bought yet
	shownKey: string?, -- which items are currently shown, to skip needless work
}

local VACANT = 0
local EMPTY_SIGN = "An empty cottage"

local Plots = {}

local plots: { Plot } = {}
local plotOf: { [Player]: Plot } = {}

local function scan(model: Model): Plot
	local spawn: SpawnLocation? = nil
	local nook: CFrame? = nil
	local stations: { BasePart } = {}
	local signs: { TextLabel } = {}
	local items: { [string]: Model } = {}
	local locks: { [string]: Model } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Model") then
			local itemId = descendant:GetAttribute("ShopItem")
			local lockId = descendant:GetAttribute("LockFor")
			if type(itemId) == "string" then
				items[itemId] = descendant
			elseif type(lockId) == "string" then
				locks[lockId] = descendant
			end
		elseif descendant:IsA("SpawnLocation") then
			spawn = descendant
		elseif descendant:IsA("BasePart") then
			if descendant:GetAttribute("KitchenNook") ~= nil and not nook then
				-- Stand the kit on the floor under the marker.
				nook = descendant.CFrame - Vector3.new(0, descendant.Size.Y / 2, 0)
			end
			if descendant:GetAttribute("BakeryStation") ~= nil then
				table.insert(stations, descendant)
			end
		elseif descendant:IsA("TextLabel") and descendant.Name == "OwnerName" then
			table.insert(signs, descendant)
		end
	end
	if not nook then
		-- No marker: put the kit a little in front of the spawn point.
		local base = if spawn then spawn.CFrame else model:GetPivot()
		nook = CFrame.lookAt((base * CFrame.new(-8, 0, 0)).Position, base.Position)
	end
	return {
		model = model,
		spawn = spawn,
		nook = nook :: CFrame,
		stations = stations,
		signs = signs,
		items = items,
		locks = locks,
		shownKey = nil,
		owner = nil,
		kit = nil,
	}
end

local function setOwner(plot: Plot, player: Player?)
	plot.owner = player
	local id = if player then player.UserId else VACANT
	plot.model:SetAttribute("Owner", id)
	for _, station in plot.stations do
		station:SetAttribute("Owner", id)
	end
	for _, sign in plot.signs do
		sign.Text = if player then ("%s's Bakery"):format(player.DisplayName) else EMPTY_SIGN
	end
end

-- Shows or hides a whole model in place (parts, lights, effects, prompts) without
-- moving it, so prompts stay hooked up. Original values are kept in attributes.
local function setShown(model: Model, shown: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d:GetAttribute("BaseTransparency") == nil then
				d:SetAttribute("BaseTransparency", d.Transparency)
				d:SetAttribute("BaseCollide", d.CanCollide)
				d:SetAttribute("BaseQuery", d.CanQuery)
			end
			d.Transparency = if shown then d:GetAttribute("BaseTransparency") :: number else 1
			d.CanCollide = shown and d:GetAttribute("BaseCollide") == true
			d.CanQuery = shown and d:GetAttribute("BaseQuery") == true
			if d:GetAttribute("BakeryStation") ~= nil then
				d:SetAttribute("Hidden", not shown)
			end
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("LayerCollector") or d:IsA("ProximityPrompt") then
			(d :: any).Enabled = shown
		end
	end
end

local function showItems(plot: Plot, owned: { [string]: boolean })
	local keys = {}
	for id in plot.items do
		if owned[id] then
			table.insert(keys, id)
		end
	end
	table.sort(keys)
	local key = table.concat(keys, ",")
	if key == plot.shownKey then
		return
	end
	plot.shownKey = key
	for id, model in plot.items do
		setShown(model, owned[id] == true)
	end
	for id, model in plot.locks do
		setShown(model, owned[id] ~= true)
	end
end

local function viewFor(data: Data): Equipment.View
	local now = os.time()
	local potState: Equipment.PotState = "Empty"
	local potColor: Color3? = nil
	local potName: string? = nil
	local potLeft = 0
	local recipeId = data.pot.recipeId
	local recipe = if recipeId then Recipes.ById[recipeId] else nil
	if recipe then
		potLeft = (data.pot.readyAt or 0) - now
		potState = if potLeft <= 0 then "Ready" else "Mixing"
		potColor = recipe.glow
		potName = recipe.name
	end
	local ovenCount = Upgrades.ovenCount(data.upgrades)
	local baking, ready = 0, 0
	local ovenTimers: { Equipment.OvenTimer } = {}
	for slot = 1, ovenCount do
		local oven = data.ovens[tostring(slot)]
		if oven then
			local left = oven.readyAt - now
			if left <= 0 then
				ready += 1
			else
				baking += 1
			end
			local baked = Recipes.ById[oven.recipeId]
			table.insert(ovenTimers, { icon = if baked then baked.icon else "🍞", left = left })
		end
	end
	return {
		pot = potState,
		potColor = potColor,
		potName = potName,
		potLeft = potLeft,
		ovenTimers = ovenTimers,
		ovens = ovenCount,
		baking = baking,
		ready = ready,
	}
end

local function claim(player: Player)
	if plotOf[player] then
		return
	end
	local plot: Plot? = nil
	for _, candidate in plots do
		if not candidate.owner then
			plot = candidate
			break
		end
	end
	if not plot then
		warn(("[Plots] Every cottage is taken; %s is visiting. Set Max Players to %d."):format(player.Name, #plots))
		if plots[1] and plots[1].spawn then
			player.RespawnLocation = plots[1].spawn
		end
		return
	end

	plotOf[player] = plot
	setOwner(plot, player)
	plot.kit = Equipment.build(plot.nook, player, plot.model)
	local data = PlayerData.get(player)
	if data and plot.kit then
		Equipment.update(plot.kit, viewFor(data))
	end
	if plot.spawn then
		player.RespawnLocation = plot.spawn
	end
	-- If the character already loaded somewhere else, bring them home.
	if player.Character then
		task.defer(function()
			if player.Parent then
				player:LoadCharacter()
			end
		end)
	end
end

local function release(player: Player)
	local plot = plotOf[player]
	if not plot then
		return
	end
	plotOf[player] = nil
	if plot.kit then
		Equipment.destroy(plot.kit)
		plot.kit = nil
	end
	setOwner(plot, nil)
	showItems(plot, {})
end

-- Repaint a player's pot and oven from their latest data (called on every change).
function Plots.refresh(player: Player, data: Data)
	local plot = plotOf[player]
	if plot and plot.kit then
		Equipment.update(plot.kit, viewFor(data))
	end
	if plot then
		showItems(plot, data.owned)
	end
end

-- Every claimed plot's model, by owner (used by Services/Customers).
function Plots.owners(): { [Player]: Model }
	local result = {}
	for player, plot in plotOf do
		result[player] = plot.model
	end
	return result
end

function Plots.start(models: { Model })
	for _, model in models do
		local plot = scan(model)
		table.insert(plots, plot)
		setOwner(plot, nil)
		showItems(plot, {})
	end

	Players.PlayerAdded:Connect(claim)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		task.spawn(claim, player)
	end

	-- Timers finish without any request, so repaint once a second.
	task.spawn(function()
		while true do
			task.wait(1)
			for player in plotOf do
				local data = PlayerData.get(player)
				if data then
					Plots.refresh(player, data)
				end
			end
		end
	end)
end

return Plots
