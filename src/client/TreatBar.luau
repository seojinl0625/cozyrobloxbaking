--!strict
-- Held treats, in our own little row just above the bottom bar. Roblox's default
-- backpack hotbar sat in the very bottom middle of the screen, which pushed the
-- bottom bar up; it's hidden here and replaced by small treat slots that only show
-- when you have treats. Tap a slot (or press 1 to 9) to hold that treat, tap it
-- again to put it away. Holding a treat and pressing E at a glass showcase sets it
-- inside (see Services/Carry).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared:WaitForChild("Config"):WaitForChild("Palette"))
local Recipes = require(Shared:WaitForChild("Config"):WaitForChild("Recipes"))
local Constants = require(Shared:WaitForChild("Constants"))

local TreatBar = {}

local player = Players.LocalPlayer
local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine }

local row: Frame
local slots: { Tool } = {}

local function hideDefaultHotbar()
	for _ = 1, 20 do
		if pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end) then
			return
		end
		task.wait(0.5)
	end
end

local function treats(): { Tool }
	local list: { Tool } = {}
	for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if container then
			for _, child in container:GetChildren() do
				if child:IsA("Tool") and child:GetAttribute("TreatId") ~= nil then
					table.insert(list, child)
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return tostring(a:GetAttribute("TreatKey")) < tostring(b:GetAttribute("TreatKey"))
	end)
	return list
end

local function toggle(tool: Tool)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if tool.Parent == character then
		humanoid:UnequipTools()
	else
		humanoid:EquipTool(tool)
	end
end

local function redraw()
	for _, child in row:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	slots = treats()
	row.Visible = #slots > 0
	for i, tool in slots do
		local recipe = Recipes.ById[tostring(tool:GetAttribute("TreatId"))]
		local held = tool.Parent == player.Character
		local enchanted = tool:GetAttribute("Enchanted") == true
		local amount = string.match(tool.Name, "×(%d+)") or ""
		local b = Instance.new("TextButton")
		b.LayoutOrder = i
		b.AutoButtonColor = true
		b.Size = UDim2.fromOffset(40, 40)
		b.BackgroundColor3 = if held then Palette.Butter else Palette.Parchment
		b.Font = Enum.Font.SourceSans
		b.TextSize = 22
		b.Text = if recipe then recipe.icon else "🍰"
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = b
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = if held then Palette.Gilt elseif enchanted and recipe then recipe.glow else Palette.Oak
		stroke.Thickness = if held then 2.5 else 1.5
		stroke.Parent = b
		local count = Instance.new("TextLabel")
		count.BackgroundTransparency = 1
		count.AnchorPoint = Vector2.new(1, 1)
		count.Position = UDim2.new(1, -2, 1, 0)
		count.Size = UDim2.fromOffset(30, 14)
		count.Font = Enum.Font.FredokaOne
		count.TextSize = 12
		count.TextXAlignment = Enum.TextXAlignment.Right
		count.TextColor3 = Palette.Ink
		count.Text = (if enchanted then Constants.EnchantedIcon else "") .. amount
		count.Parent = b
		if i <= #KEYS then
			local key = Instance.new("TextLabel")
			key.BackgroundTransparency = 1
			key.Position = UDim2.fromOffset(3, 1)
			key.Size = UDim2.fromOffset(12, 12)
			key.Font = Enum.Font.FredokaOne
			key.TextSize = 10
			key.TextColor3 = Palette.Walnut
			key.Text = tostring(i)
			key.Parent = b
		end
		b.Activated:Connect(function()
			toggle(tool)
		end)
		b.Parent = row
	end
end

local pending = false
local function queueRedraw()
	if pending then
		return
	end
	pending = true
	task.defer(function()
		pending = false
		redraw()
	end)
end

local function watch(container: Instance?)
	if not container then
		return
	end
	container.ChildAdded:Connect(queueRedraw)
	container.ChildRemoved:Connect(queueRedraw)
	-- Names change as counts change (Carry renames the tools).
	container.DescendantAdded:Connect(function(d)
		if d:IsA("Tool") then
			d:GetPropertyChangedSignal("Name"):Connect(queueRedraw)
		end
	end)
	for _, child in container:GetChildren() do
		if child:IsA("Tool") then
			child:GetPropertyChangedSignal("Name"):Connect(queueRedraw)
		end
	end
end

function TreatBar.start(gui: ScreenGui)
	task.spawn(hideDefaultHotbar)
	row = Instance.new("Frame")
	row.Name = "TreatBar"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -64) -- just above the bottom bar
	row.Size = UDim2.new(0.9, 0, 0, 40)
	row.Visible = false
	row.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 5)
	layout.Parent = row

	watch(player:FindFirstChildOfClass("Backpack") or player:WaitForChild("Backpack", 10))
	watch(player.Character)
	player.CharacterAdded:Connect(function(character)
		watch(character)
		task.wait(0.3)
		local backpack = player:FindFirstChildOfClass("Backpack")
		watch(backpack)
		queueRedraw()
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local index = table.find(KEYS, input.KeyCode)
		if index and slots[index] then
			toggle(slots[index])
		end
	end)
	queueRedraw()
end

return TreatBar
