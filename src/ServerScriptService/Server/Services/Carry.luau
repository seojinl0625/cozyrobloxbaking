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

-- Repaint only the pastry. Keep the same handle and equipped Tool.
local function dressTool(tool: Tool, handle: BasePart, recipeId: string, style: string?)
	local previous = tool:FindFirstChild(recipeId)
	if previous then previous:Destroy() end
	-- The treat sits on top of the hand, a little in front.
	local model = TreatModels.build(recipeId, tool, handle.CFrame * CFrame.new(0, 0.1, -0.2), HELD_SCALE, style)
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
	tool:SetAttribute("TreatStyle", style)
end

local function buildTool(recipe: Recipes.Recipe, enchanted: boolean, style: string?): Tool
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
	dressTool(tool, handle, recipe.id, style)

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

-- One counter trip per baker. This is only a brief limit on automatic
-- sales and stocking. The player's own actions still use the whole bag.
type GuestTrip = {root: BasePart, round: number, recipeId: string, seconds: number, untilTime: number?}
local guestTrips: {[Player]: GuestTrip} = {}

function Carry.trackGuest(player: Player, root: BasePart, recipeId: string, seconds: number)
	local round = root:GetAttribute("CounterRound")
	if type(round) ~= "number" then return end
	guestTrips[player] = {root = root, round = round, recipeId = recipeId, seconds = seconds}
end

function Carry.collected(player: Player, recipeId: string)
	local trip = guestTrips[player]
	if trip and trip.recipeId == recipeId and not trip.untilTime then
		trip.untilTime = os.clock() + trip.seconds
	end
end

-- Only ordinary treats need protection from helpers. A gold plate
-- still keeps the guest at the counter for the same walk back.
function Carry.guestTurn(player: Player, data: Data): (string?, BasePart?, number)
	local trip = guestTrips[player]
	if not trip then return nil, nil, 0 end
	local root, deadline = trip.root, trip.untilTime
	if not root.Parent or root:GetAttribute("Owner") ~= player.UserId
		or root:GetAttribute("BakeryStation") ~= "Customer" or root:GetAttribute("CounterRound") ~= trip.round then
		guestTrips[player] = nil
	elseif deadline then
		local left = deadline - os.clock()
		local plain = (data.goods[trip.recipeId] or 0) > 0
		if left > 0 and (plain or (data.enchanted[trip.recipeId] or 0) > 0) then
			return if plain then trip.recipeId else nil, root, left
		end
		guestTrips[player] = nil
	end
	return nil, nil, 0
end

-- Keep just the ordinary copies taken back from cases out of automatic
-- sales and restocking. Manual actions still have access to the whole bag.
local returns: {[Player]: {[string]: {count: number, untilTime: number}}} = {}

function Carry.returnCount(player: Player, recipeId: string): number
	local bag = returns[player]
	local entry = bag and bag[recipeId]
	return if entry and os.clock() < entry.untilTime then entry.count else 0
end

function Carry.takenBack(player: Player, recipeId: string, seconds: number)
	local bag = returns[player] or {}
	returns[player] = bag
	bag[recipeId] = {count = Carry.returnCount(player, recipeId) + 1, untilTime = os.clock() + seconds}
end

-- Makes the player's treat tools match their shop window.
function Carry.sync(player: Player, data: Data)
	Carry.guestTurn(player, data) -- also retire a spent plate during respawn
	local bag = returns[player]
	if bag then
		for id, entry in bag do
			entry.count = math.min(entry.count, data.goods[id] or 0)
			if entry.count == 0 or os.clock() >= entry.untilTime then bag[id] = nil end
		end
		if not next(bag) then returns[player] = nil end
	end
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
				local style = if recipe.id == Recipes.StarterId then data.breadStyle
					elseif recipe.id == "StrawberryTart" then data.tartStyle else nil
				if not tool then
					tool = buildTool(recipe, enchanted, style)
					tool.Parent = backpack
				elseif tool:GetAttribute("TreatStyle") ~= style then
					local handle = tool:FindFirstChild("Handle")
					if handle and handle:IsA("BasePart") then dressTool(tool, handle, recipe.id, style) end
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
	Players.PlayerRemoving:Connect(function(player)
		guestTrips[player] = nil
		returns[player] = nil
	end)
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
