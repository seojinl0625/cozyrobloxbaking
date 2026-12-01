--!strict
-- Baked treats you can hold. Every kind of treat in your shop window is also a Tool in
-- your backpack, built from the same model as the treats under the glass cloches and
-- in the showcases (World/TreatModels). Its name shows how many you have. Equip one
-- and press E at a glass showcase to set it down inside (Bakery's quick action reads
-- the equipped tool); press E without one to fill the case with a mix of everything.
--
-- The shop window counts (data.goods / data.enchanted) stay the saved truth; the tools
-- are kept in step with them whenever the player's data changes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Recipes = require(Shared:WaitForChild("Config"):WaitForChild("Recipes"))
local Constants = require(Shared:WaitForChild("Constants"))

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local TreatModels = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("TreatModels"))
local Build = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Build"))

type Data = PlayerData.Data

local Carry = {}

local HELD_SCALE = 0.55

local function toolKey(recipeId: string, enchanted: boolean): string
	return recipeId .. (if enchanted then "|E" else "")
end

local function buildTool(recipe: Recipes.Recipe, enchanted: boolean): Tool
	local tool = Instance.new("Tool")
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("TreatId", recipe.id)
	tool:SetAttribute("Enchanted", enchanted)
	tool:SetAttribute("TreatKey", toolKey(recipe.id, enchanted))
	tool.ToolTip = if enchanted then "Enchanted! Press E at a glass showcase to set it inside" else "Press E at a glass showcase to set it inside"

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 0.4, 0.4)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.Massless = true
	handle.Anchored = false
	handle.CFrame = CFrame.new()
	handle.Parent = tool

	-- The treat sits on top of the hand, a little in front.
	local model = TreatModels.build(recipe.id, tool, CFrame.new(0, 0.1, -0.2), HELD_SCALE)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = d
			weld.Parent = d
		end
	end
	if enchanted then
		Build.sparkleEmitter(handle, recipe.glow, 3, "EnchantedSparkle")
	end
	tool.Grip = CFrame.new(0, -0.2, 0.3)
	return tool
end

local function toolsOf(player: Player): { [string]: Tool }
	local found: { [string]: Tool } = {}
	local containers: { Instance } = {}
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		table.insert(containers, backpack)
	end
	if player.Character then
		table.insert(containers, player.Character)
	end
	for _, container in containers do
		for _, child in container:GetChildren() do
			local key = child:GetAttribute("TreatKey")
			if child:IsA("Tool") and type(key) == "string" then
				if found[key] then
					child:Destroy() -- a duplicate, keep one
				else
					found[key] = child
				end
			end
		end
	end
	return found
end

-- Makes the player's treat tools match their shop window.
function Carry.sync(player: Player, data: Data)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local existing = toolsOf(player)
	local wanted: { [string]: boolean } = {}
	for _, recipe in Recipes.List do
		for _, enchanted in { false, true } do
			local pile = if enchanted then data.enchanted else data.goods
			local amount = pile[recipe.id] or 0
			if amount > 0 then
				local key = toolKey(recipe.id, enchanted)
				wanted[key] = true
				local tool = existing[key]
				if not tool then
					tool = buildTool(recipe, enchanted)
					tool.Parent = backpack
				end
				local name = ("%s%s ×%d"):format(if enchanted then Constants.EnchantedIcon .. " " else "", recipe.name, amount)
				if tool.Name ~= name then
					tool.Name = name
				end
			end
		end
	end
	for key, tool in existing do
		if not wanted[key] then
			tool:Destroy()
		end
	end
end

-- The treat the player is holding right now, if any.
function Carry.held(player: Player): (string?, boolean)
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local id = tool and tool:GetAttribute("TreatId")
	if type(id) == "string" then
		return id, (tool :: Tool):GetAttribute("Enchanted") == true
	end
	return nil, false
end

function Carry.start()
	local function hook(player: Player)
		-- A new character gets a fresh backpack: hand the treats back.
		player.CharacterAdded:Connect(function()
			task.wait(0.2)
			local data = PlayerData.get(player)
			if data then
				Carry.sync(player, data)
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
end

return Carry
