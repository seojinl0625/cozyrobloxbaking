--!strict
-- One page of treats above the dock. Carry owns the inventory. This bar
-- only equips Tools and never places, sells or consumes a treat.
local GuiService = game:GetService("GuiService")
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

local SIZE, STEP = 44, 48

local function button(name: string, parent: Instance): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = UDim2.fromOffset(SIZE, SIZE)
	b.BackgroundColor3 = Palette.Maroon
	b.Text = ""
	b.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = b
	b.Parent = parent
	return b
end

local function label(b: TextButton, name: string, x: number, y: number, w: number, h: number, size: number): TextLabel
	local part = Instance.new("TextLabel")
	part.Name = name
	part.BackgroundTransparency = 1
	part.Position = UDim2.fromOffset(x, y)
	part.Size = UDim2.fromOffset(w, h)
	part.Font = Enum.Font.SourceSansBold
	part.TextSize = size
	part.TextColor3 = Palette.Ink
	part.Text = ""
	part.Parent = b
	return part
end

local function arrow(row: Frame, name: string, glyph: string): (TextButton, TextLabel)
	local b = button(name, row)
	local icon = label(b, "Arrow", 0, 0, SIZE, 25, 22)
	icon.Text, icon.TextColor3 = glyph, Palette.SignCream
	local caption = label(b, "Caption", 0, 24, SIZE, 17, 15)
	caption.TextColor3 = Palette.Lantern
	return b, caption
end

-- Put the same check beside the arrow that takes the shortest route
-- back to the equipped treat. Paging never changes what is in hand.
local function pageMark(b: TextButton): TextLabel
	local mark = label(b, "HeldPage", 28, 0, 16, 16, 15)
	mark.Text, mark.TextColor3 = "✓", Palette.MaroonDark
	mark.BackgroundTransparency, mark.BackgroundColor3 = 0, Palette.Mint
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(1, 0), mark
	mark.Visible = false
	return mark
end

local function makeSlot(row: Frame)
	local b = button("Treat", row)
	local rim = Instance.new("UIStroke")
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Parent = b
	local picture = label(b, "Picture", 8, 6, 28, 24, 21)
	picture.Font = Enum.Font.SourceSans
	local key = label(b, "Key", 1, 0, 12, 14, 13)
	local gold = label(b, "Gold", 28, 0, 16, 16, 14)
	gold.Text = Constants.EnchantedIcon
	gold.Font = Enum.Font.SourceSans
	gold.BackgroundColor3, gold.BackgroundTransparency = Palette.Twilight, 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(1, 0), gold
	local check = label(b, "Held", 1, 26, 15, 17, 17)
	check.Text, check.TextColor3 = "✓", Palette.Leaf
	local count = label(b, "Count", 14, 28, 28, 15, 14)
	count.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize, limit.MaxTextSize, limit.Parent = 10, 14, count
	return {button=b, rim=rim, picture=picture, key=key, gold=gold, check=check, count=count}
end

type Slot = typeof(makeSlot(nil :: any))

local function disconnect(connections: {RBXScriptConnection})
	for _, link in connections do link:Disconnect() end
	table.clear(connections)
end

function TreatBar.start(gui: ScreenGui, panel: Frame)
	task.spawn(hideDefaultHotbar)
	local row = Instance.new("Frame")
	row.Name = "TreatBar"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -64)
	row.Visible = false
	row.Parent = gui
	local previous, back = arrow(row, "Previous", "◀")
	local following, counter = arrow(row, "Next", "▶")
	back.Text = "Back"
	local leftMark, rightMark = pageMark(previous), pageMark(following)

	local slots: {[Tool]: Slot} = {}
	local watched: {[Tool]: {RBXScriptConnection}} = {}
	local visible: {Tool} = {}
	local page, pages = 1, 1
	local pending = false

	local function toggle(tool: Tool)
		local view = slots[tool]
		if pending or panel.Visible or not row.Visible or not view or not view.button.Visible
			or view.button.Name ~= Recipes.ToolKey(tool) or UserInputService:GetFocusedTextBox() then return end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then return end
		if tool.Parent == character then
			humanoid:UnequipTools()
		elseif tool.Parent and tool.Parent == player:FindFirstChildOfClass("Backpack") then
			humanoid:EquipTool(tool)
		end
	end

	local redraw: (number?, boolean?) -> ()
	local function queue()
		if pending then return end
		pending = true
		task.defer(function()
			pending = false
			redraw()
		end)
	end

	-- A Tool moves between containers on every equip. Keep one listener
	-- set for its lifetime and remove it when the stack leaves both.
	local function inventory(): {Tool}
		local present: {[Tool]: boolean} = {}
		local list: {Tool} = {}
		for _, container in {player:FindFirstChildOfClass("Backpack"), player.Character} do
			if not container then continue end
			for _, tool in container:GetChildren() do
				if not tool:IsA("Tool") then continue end
				present[tool] = true
				if not watched[tool] then
					watched[tool] = {
						tool:GetPropertyChangedSignal("Name"):Connect(queue),
						tool:GetAttributeChangedSignal("TreatKey"):Connect(queue),
						tool:GetAttributeChangedSignal("TreatId"):Connect(queue),
						tool:GetAttributeChangedSignal("Enchanted"):Connect(queue),
					}
				end
				local key = Recipes.ToolKey(tool)
				if not key then continue end
				if not slots[tool] then
					local view = makeSlot(row)
					slots[tool] = view
					view.button.Activated:Connect(function() toggle(tool) end)
				end
				local view = slots[tool]
				view.button.Name = key
				table.insert(list, tool)
			end
		end
		for tool, links in watched do
			if not present[tool] then
				disconnect(links)
				watched[tool] = nil
			end
			if slots[tool] and (not present[tool] or not Recipes.ToolKey(tool)) then
				slots[tool].button:Destroy()
				slots[tool] = nil
			end
		end
		table.sort(list, function(a,b) return slots[a].button.Name < slots[b].button.Name end)
		return list
	end

	redraw = function(turn: number?, bumper: boolean?)
		local selected = GuiService.SelectedObject
		local inBar = selected and selected.Parent == row
		local focus: string? = nil
		local held: string? = nil
		for _, tool in visible do
			local b = slots[tool].button
			if selected == b then focus = b.Name end
			if tool.Parent == player.Character then held = b.Name end
		end
		local list = inventory()
		table.clear(visible)
		-- Leave both bottom corners for movement and jump. Short last
		-- pages keep the arrows in place so a second tap can't hit a tool.
		local screen = gui.AbsoluteSize
		local margin = if screen.X > screen.Y then 96 else 64
		local room = math.max(3, math.floor((screen.X - 2 * margin + STEP - SIZE) / STEP))
		local capacity = if #list > math.min(room, #KEYS) then math.min(#KEYS, room - 2) else math.max(1, #list)
		pages = math.max(1, math.ceil(#list / capacity))
		page = math.min(page, pages)
		if turn then
			page = (page - 1 + turn) % pages + 1
		elseif focus or held then
			for index, tool in list do
				if slots[tool].button.Name == (focus or held) then page = math.ceil(index / capacity) break end
			end
		end
		local width = (capacity + (if pages > 1 then 2 else 0)) * STEP - (STEP - SIZE)
		row.Size = UDim2.fromOffset(width, SIZE)
		row.Visible = #list > 0 and not panel.Visible and screen.X >= width
		previous.Visible, following.Visible = pages > 1, pages > 1
		previous.Position = UDim2.fromOffset(0,0)
		following.Position = UDim2.fromOffset(width - SIZE, 0)
		counter.Text = ("%d/%d"):format(page, pages)
		local start = (page - 1) * capacity
		local length = math.min(#list - start, capacity)
		local offset = (width - (length * STEP - (STEP - SIZE))) / 2
		local restore: TextButton? = nil
		leftMark.Visible, rightMark.Visible = false, false
		for index, tool in list do
			local view = slots[tool]
			local b = view.button
			local position = index - start
			b.Visible = position >= 1 and position <= length
			local equipped = tool.Parent == player.Character
			if not b.Visible then
				if equipped then
					local forward = (math.ceil(index / capacity) - page) % pages
					local mark = if forward <= pages - forward then rightMark else leftMark
					mark.Visible = true
				end
				continue
			end
			visible[position] = tool
			local gold = tool:GetAttribute("Enchanted") == true
			b.Position = UDim2.fromOffset(offset + (position-1)*STEP, 0)
			b.BackgroundColor3 = if gold then Palette.Starlight else Palette.Butter
			view.rim.Color = if equipped then Palette.Leaf elseif gold then Palette.Twilight else Palette.Oak
			view.rim.Thickness = if equipped then 3 else 1.5
			view.picture.Text = Recipes.ById[tostring(tool:GetAttribute("TreatId"))].icon
			view.gold.Visible, view.check.Visible = gold, equipped
			view.key.Text = if UserInputService.KeyboardEnabled then tostring(position) else ""
			view.count.Text = string.match(tool.Name, "×(%d+)") or ""
			if b.Name == focus then restore = b end
		end
		if not row.Visible then
			if inBar then GuiService.SelectedObject = nil end
		elseif bumper or (turn and focus) then
			GuiService.SelectedObject = slots[visible[1]].button
		elseif focus then
			-- If the selected pile sold out, don't move A onto a gold copy.
			GuiService.SelectedObject = restore
		elseif inBar and pages == 1 then
			GuiService.SelectedObject = nil
		end
	end

	local function turn(direction: number, bumper: boolean)
		if pending or panel.Visible or not row.Visible or UserInputService:GetFocusedTextBox() then return end
		if pages == 1 then
			if bumper then GuiService.SelectedObject = slots[visible[1]].button end
			return
		end
		redraw(direction, bumper)
	end
	previous.Activated:Connect(function() turn(-1, false) end)
	following.Activated:Connect(function() turn(1, false) end)
	local containers: {RBXScriptConnection} = {}
	local function bind()
		disconnect(containers)
		for _, container in {player:FindFirstChildOfClass("Backpack"), player.Character} do
			if container then
				table.insert(containers, container.ChildAdded:Connect(queue))
				table.insert(containers, container.ChildRemoved:Connect(queue))
			end
		end
		queue()
	end
	local function bagChanged(child: Instance)
		if child:IsA("Backpack") then bind() end
	end
	player.ChildAdded:Connect(bagChanged)
	player.ChildRemoved:Connect(bagChanged)
	player:GetPropertyChangedSignal("Character"):Connect(bind)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(queue)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		row.Visible = false
		queue()
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or panel.Visible or pending or not row.Visible then return end
		if input.KeyCode == Enum.KeyCode.ButtonL1 then turn(-1,true) return end
		if input.KeyCode == Enum.KeyCode.ButtonR1 then turn(1,true) return end
		local index = table.find(KEYS, input.KeyCode)
		if index and visible[index] then toggle(visible[index]) end
	end)
	bind()
end

return TreatBar
