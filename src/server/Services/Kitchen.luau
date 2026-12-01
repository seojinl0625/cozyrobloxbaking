--!strict
-- Gives every player their own kitchen nook inside the cabin: one enchanted mixing
-- pot and one clay oven, with their name above it. Only the owner can use them (the
-- server checks the "Owner" attribute; the client also hides other players' prompts).
--
-- Nooks are any BasePart with a numeric "KitchenNook" attribute (BuildBakery makes
-- six). If a custom Bakery model has none, nooks are laid out in a ring around the
-- spawn point instead. If every nook is taken, a player still has their pot and oven
-- through the HUD buttons, they just don't appear in the world.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local Recipes = require(Shared:WaitForChild("Config"):WaitForChild("Recipes"))
local Upgrades = require(Shared:WaitForChild("Config"):WaitForChild("Upgrades"))

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Equipment = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Equipment"))

type Data = PlayerData.Data

local Kitchen = {}

local nooks: { CFrame } = {}
local nookOwner: { [number]: Player } = {}
local kits: { [Player]: Equipment.Kit } = {}
local folder: Folder

local function findNooks(): { CFrame }
	local found: { { index: number, cframe: CFrame } } = {}
	for _, descendant in Workspace:GetDescendants() do
		local index = descendant:GetAttribute("KitchenNook")
		if descendant:IsA("BasePart") and type(index) == "number" then
			local cf = descendant.CFrame
			-- Stand the kit on the floor under the marker.
			table.insert(found, { index = index, cframe = cf - Vector3.new(0, descendant.Size.Y / 2, 0) })
		end
	end
	table.sort(found, function(a, b)
		return a.index < b.index
	end)
	local result = {}
	for _, entry in found do
		table.insert(result, entry.cframe)
	end
	if #result > 0 then
		return result
	end

	-- Fallback: a ring around the spawn, each nook facing the middle.
	local spawn = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	local centre = if spawn then spawn.Position * Vector3.new(1, 0, 1) else Vector3.zero
	for i = 1, 8 do
		local angle = (i - 1) * math.pi * 2 / 8
		local position = centre + Vector3.new(math.cos(angle) * 22, 0, math.sin(angle) * 22)
		table.insert(result, CFrame.lookAt(position, centre))
	end
	return result
end

local function viewFor(data: Data): Equipment.View
	local now = os.time()
	local potState: Equipment.PotState = "Empty"
	local potColor: Color3? = nil
	local recipe = data.pot.recipeId and Recipes.ById[data.pot.recipeId]
	if recipe then
		potState = if now >= (data.pot.readyAt or 0) then "Ready" else "Mixing"
		potColor = recipe.glow
	end
	local ovenCount = Upgrades.ovenCount(data.upgrades)
	local baking, ready = 0, 0
	for slot = 1, ovenCount do
		local oven = data.ovens[tostring(slot)]
		if oven then
			if now >= oven.readyAt then
				ready += 1
			else
				baking += 1
			end
		end
	end
	return { pot = potState, potColor = potColor, ovens = ovenCount, baking = baking, ready = ready }
end

local function claim(player: Player)
	if kits[player] then
		return
	end
	for index, cframe in nooks do
		if not nookOwner[index] then
			nookOwner[index] = player
			kits[player] = Equipment.build(cframe, player, folder)
			local data = PlayerData.get(player)
			if data then
				Equipment.update(kits[player], viewFor(data))
			end
			return
		end
	end
	warn(("[Kitchen] No free kitchen nook for %s; their pot and oven work from the HUD only."):format(player.Name))
end

local function release(player: Player)
	local kit = kits[player]
	if kit then
		Equipment.destroy(kit)
		kits[player] = nil
	end
	for index, owner in nookOwner do
		if owner == player then
			nookOwner[index] = nil
		end
	end
end

-- Repaint a player's pot and oven from their latest data (called on every change).
function Kitchen.refresh(player: Player, data: Data)
	local kit = kits[player]
	if kit then
		Equipment.update(kit, viewFor(data))
	end
end

function Kitchen.start()
	folder = Instance.new("Folder")
	folder.Name = Constants.KitchensFolderName
	folder.Parent = Workspace
	nooks = findNooks()

	Players.PlayerAdded:Connect(claim)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		task.spawn(claim, player)
	end

	-- Timers finish without any request, so repaint once a second.
	task.spawn(function()
		while true do
			task.wait(1)
			for player in kits do
				local data = PlayerData.get(player)
				if data then
					Kitchen.refresh(player, data)
				end
			end
		end
	end)
end

return Kitchen
