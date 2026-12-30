--!strict
-- Small, storybook-styled E / F prompts, replacing Roblox's big default prompt UI.
-- Every prompt in the game is switched to the Custom style here on the client, and
-- this draws a compact pill when one is in range: a little key badge and the
-- action text. Prompts on the same part (E and F) stack neatly. Touch and gamepad
-- players can tap the pill.

local ProximityPromptService = game:GetService("ProximityPromptService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))
local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))

local Recipes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Recipes"))

local Prompts = {}

-- Sell and stocking share a glass case but use different controls.
local pictures: {[string]: string} = {
	Pot="🥣", Oven="🔥", Case="🍰", Display="💰", Garden="🌱", Bed="🌱",
	Upgrades="📋", Workers="📋", Recipes="📖", CartItem="🛒",
}

function Prompts.stationIcon(id: string): string
	return pictures[id] or "⭐"
end

-- Match the server's bed prompt, including ripening during a walk.
function Prompts.berryCaption(soil: Instance): string
	if soil:GetAttribute("Ready") then return "Pick berries" end
	return if soil:GetAttribute("Watered") then "Growing" else "Water berries"
end

-- Select the requested bubble even if its sibling replicated first.
function Prompts.destinationPrompt(holder: BasePart, cue: BillboardGui): ProximityPrompt?
	if holder:GetAttribute("BakeryStation") ~= "Case" then
		return holder:FindFirstChildWhichIsA("ProximityPrompt")
	end
	local wantQuick = cue:GetAttribute("Destination") ~= "Display"
	local prompt = holder:FindFirstChild(if wantQuick then "StationPrompt" else "MenuPrompt")
	if not prompt or not prompt:IsA("ProximityPrompt") or (prompt:GetAttribute("Quick") == true) ~= wantQuick then
		return nil
	end
	return prompt
end

-- Mirror Carry.held for the label only. The server checks the equipped
-- tool again when the player actually uses the case.
local function equippedTool(): Tool?
	local character = Players.LocalPlayer.Character
	return if character then character:FindFirstChildOfClass("Tool") else nil
end

-- Wait for a confirmed held treat or the first bag count before enabling E or X.
function Prompts.caseReady(): boolean
	local tool = equippedTool()
	if tool then return Recipes.ToolKey(tool) ~= nil end
	return type(Players.LocalPlayer:GetAttribute("CaseFillCount")) == "number"
end

-- One snapshot drives the sign, the recipe picture and the tap check.
local function caseDetails(holder: Instance?): (string, string, string?)
	local icon = pictures.Case
	local suffix = ""
	local room: number? = nil
	local view = "View case"
	if holder then
		local index = holder:GetAttribute("CaseIndex")
		local filled, slots = holder:GetAttribute("CaseFilled"), holder:GetAttribute("CaseSlots")
		if type(index) == "number" and type(filled) == "number" and type(slots) == "number" then
			if filled >= slots then return ("Case %d full • View"):format(index), icon, "full" end
			suffix = (" • Case %d"):format(index)
			view = ("View case %d"):format(index)
			room = slots - filled
		end
	end
	local tool = equippedTool()
	if tool then
		local key = Recipes.ToolKey(tool)
		if not key then return "Wait…", "⏳", nil end
		local recipe = Recipes.ById[tostring(tool:GetAttribute("TreatId"))]
		local place = "Place 1"
		if tool:GetAttribute("Enchanted") then
			place = if holder then Constants.EnchantedIcon .. " Place 1 gold" else "Place 1 gold"
		end
		return place .. suffix, recipe.icon, key
	end
	if Players.LocalPlayer:GetAttribute("CaseGoldOnly") == true then return "View gold" .. suffix, icon, "gold" end
	local supply = Players.LocalPlayer:GetAttribute("CaseFillCount")
	if type(supply) ~= "number" then return "Wait…", "⏳", nil end
	if supply == 0 then return view, icon, "empty" end
	-- A guide without a target cannot know how many open slots are left.
	if not room and supply > 1 then return "Fill case", icon, "fill" end
	local amount = math.min(supply, room or supply)
	return ("Fill %d"):format(amount) .. suffix, icon, "fill:" .. tostring(amount)
end

-- The guide needs the same action identity as the bubble, including
-- the gap while a held treat's attributes are still arriving.
function Prompts.caseAction(holder: Instance?): (string, string?)
	local text, _, key = caseDetails(holder)
	return text, key
end

local function watchCase(label: TextLabel, picture: TextLabel, holder: Instance, pill: TextButton): (() -> (), (InputObject) -> boolean)
	local watchers: {RBXScriptConnection} = {}
	local function clear()
		for _, connection in watchers do connection:Disconnect() end
		table.clear(watchers)
	end
	local shown: string? = nil
	local pressed: string? = nil
	local finger: InputObject? = nil
	local function refresh()
		local text, icon, key = caseDetails(holder)
		if key ~= shown then pressed, finger = nil, nil end
		shown = key
		label.Text, picture.Text = text, icon
	end
	-- The last copy can sell while a finger is still on Place 1. Never
	-- let releasing that touch fill the case or place a different treat.
	local down = pill.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
			or input.KeyCode == Enum.KeyCode.ButtonA then
			pressed = shown
			finger = if input.UserInputType == Enum.UserInputType.Touch then input else nil
		end
	end)
	local function accept(input: InputObject): boolean
		-- A second finger may start a fresh tap before the first lifts.
		if (finger or input.UserInputType == Enum.UserInputType.Touch) and input ~= finger then return false end
		local _, _, current = caseDetails(holder)
		local ok = pressed ~= nil and pressed == shown and shown == current
		pressed, finger = nil, nil
		return ok
	end
	local function bind()
		clear()
		local character = Players.LocalPlayer.Character
		if character then
			table.insert(watchers, character.ChildAdded:Connect(bind))
			table.insert(watchers, character.ChildRemoved:Connect(bind))
			local tool = equippedTool()
			if tool then
				table.insert(watchers, tool:GetAttributeChangedSignal("TreatKey"):Connect(refresh))
				table.insert(watchers, tool:GetAttributeChangedSignal("TreatId"):Connect(refresh))
				table.insert(watchers, tool:GetAttributeChangedSignal("Enchanted"):Connect(refresh))
			end
		end
		refresh()
	end
	local filled = holder:GetAttributeChangedSignal("CaseFilled"):Connect(refresh)
	local slots = holder:GetAttributeChangedSignal("CaseSlots"):Connect(refresh)
	local gold = Players.LocalPlayer:GetAttributeChangedSignal("CaseGoldOnly"):Connect(refresh)
	local supply = Players.LocalPlayer:GetAttributeChangedSignal("CaseFillCount"):Connect(refresh)
	local changed = Players.LocalPlayer:GetPropertyChangedSignal("Character"):Connect(bind)
	bind()
	return function()
		down:Disconnect()
		filled:Disconnect()
		slots:Disconnect()
		gold:Disconnect()
		supply:Disconnect()
		changed:Disconnect()
		clear()
	end, accept
end

local GAMEPAD_LABELS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.ButtonX] = "X",
	[Enum.KeyCode.ButtonY] = "Y",
	[Enum.KeyCode.ButtonA] = "A",
	[Enum.KeyCode.ButtonB] = "B",
}

local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "Tap"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return GAMEPAD_LABELS[prompt.GamepadKeyCode] or prompt.GamepadKeyCode.Name
	end
	return prompt.KeyboardKeyCode.Name
end

-- Enabled prompts may still be hidden by another station using the
-- same key. The compass waits for the actual bubble on the destination.
local visible: {[ProximityPrompt]: Instance} = {}
function Prompts.isShown(prompt: ProximityPrompt): boolean
	return visible[prompt] ~= nil
end

local function actionLabel(holder: Instance, text: string): string
	local kind = holder:GetAttribute("BakeryStation")
	if kind == "Pot" or kind == "Oven" then return Prompts.stationIcon(kind) .. " " .. text end
	if kind == "CartItem" then
		-- Leave the item picture, name and price together under the free action.
		return (text:gsub("^Look • ", "Look\n"))
	end
	if kind == "Garden" or kind == "Bed" then
		if text:sub(1, 5) == "Pick " then return "🧺 " .. text end
		if text:sub(1, 6) == "Water " then return "💧 " .. text end
		return Prompts.stationIcon(kind) .. " " .. text
	end
	return text
end

-- Reserve the actual bubble dimensions when laying out nearby crop signs.
function Prompts.shownBillboard(prompt: ProximityPrompt): BillboardGui?
	local host = visible[prompt]
	return if host and host:IsA("BillboardGui") then host else nil
end

-- Keep a requested counter trip separate from recipe and wish tickets.
-- The root distinguishes twins and the round expires on a trip to a case.
export type CounterOrder = { root: BasePart, round: number, id: string, icon: string, name: string }
local counterOrder: CounterOrder? = nil
function Prompts.liveCounter()
	local order = counterOrder
	if order then
		local root = order.root
		if not root:IsDescendantOf(Workspace) or root:GetAttribute("Owner") ~= Players.LocalPlayer.UserId
			or root:GetAttribute("BakeryStation") ~= "Customer" or root:GetAttribute("CounterRound") ~= order.round then
			counterOrder = nil
		end
	end
	return counterOrder
end

-- A delayed Find may refer to an old turn on the same character. Validate
-- before replacing a different guest. Enabled goes false on the walk away.
local function tripMatches(prompt: ProximityPrompt, step: string, guest: CounterOrder): boolean
	local root = guest.root
	return (step == "Pot" or step == "Oven") and prompt.Parent == root
		and root:IsDescendantOf(Workspace) and root:GetAttribute("Owner") == Players.LocalPlayer.UserId
		and root:GetAttribute("BakeryStation") == "Customer" and not root:GetAttribute("Hidden")
		and root:GetAttribute("CounterRound") == guest.round and prompt:GetAttribute("CounterRound") == guest.round
		and prompt:GetAttribute("OrderRecipe") == guest.id and prompt:GetAttribute("OrderStep") == step
		and root:FindFirstChild("ProximityPrompt") == prompt
end

function Prompts.trackOrder(prompt: ProximityPrompt, step: string): CounterOrder?
	local root = prompt.Parent
	local round, id = prompt:GetAttribute("CounterRound"), prompt:GetAttribute("OrderRecipe")
	local recipe = if type(id) == "string" then Recipes.ById[id] else nil
	if not root or not root:IsA("BasePart") or type(round) ~= "number" or not recipe then return nil end
	local guest = {root = root, round = round, id = recipe.id, icon = recipe.icon, name = prompt.ObjectText}
	if not tripMatches(prompt, step, guest) then return nil end
	counterOrder = guest
	return guest
end

function Prompts.walkingTo(prompt: ProximityPrompt, step: string): boolean
	return counterOrder ~= nil and tripMatches(prompt, step, counterOrder)
end

-- The player has walked away from the customer, so Enabled is normally
-- false. Match their current request and the bag before suggesting a bake.
function Prompts.potOrder(data: any): CounterOrder?
	local order = Prompts.liveCounter()
	if not order or not data.tutorialDone or data.pot.recipeId then return nil end
	local id = order.id
	if not data.recipes[id] or (data.goods[id] or 0) > 0 or (data.enchanted[id] or 0) > 0 then return nil end
	for _, batch in data.ovens do
		if batch.recipeId == id then return nil end
	end
	local prompt = order.root:FindFirstChild("ProximityPrompt")
	if prompt and prompt:IsA("ProximityPrompt") and tripMatches(prompt, "Pot", order) then
		return order
	end
	return nil
end

-- Only the exact live Serve button gets a star. Another customer may
-- have the same face and recipe, even at the very next counter spot.
local orderLabels: { [ProximityPrompt]: TextLabel } = {}
local markedOrder: ProximityPrompt? = nil
local function customerText(prompt: ProximityPrompt): string
	local star = if prompt == markedOrder then "★ " else ""
	local magic = if prompt:GetAttribute("OrderStep") == "Enchanted" then Constants.EnchantedIcon .. " " else ""
	return star .. magic .. prompt.ActionText
end

function Prompts.markedGuest(): ProximityPrompt?
	return markedOrder
end

function Prompts.markOrder(prompt: ProximityPrompt?)
	if markedOrder == prompt then return end
	local previous = markedOrder
	markedOrder = prompt
	if previous and orderLabels[previous] then
		orderLabels[previous].Text = customerText(previous)
	end
	if prompt and orderLabels[prompt] then
		orderLabels[prompt].Text = customerText(prompt)
	end
end

-- The held treats occupy the bottom 108 pixels, including the dock.
-- All orders use the same primary position. Only a confirmed gold
-- choice gets the second row. Keep never moves onto Serve.
local ORDER_WIDTH = 206
local HUD_CLEARANCE = 236 -- HUD ends at x=228
local ORDER_LANDSCAPE = HUD_CLEARANCE + ORDER_WIDTH + 8
local ORDER_TALL = 112 + 96 + 28 + 136 -- dock, buttons, name, HUD

-- A small split-screen window may fit neither beside nor below the HUD.
-- Only the readout yields. The treat bar and shortcuts stay accessible.
local function bindOrderClearance(gui: ScreenGui, hud: GuiObject)
	local function fit()
		local screen = gui.AbsoluteSize
		hud.Visible = screen.X >= ORDER_LANDSCAPE or screen.Y >= ORDER_TALL
			or gui:FindFirstChild("CounterOrder") == nil
	end
	local function changed(child: Instance)
		if child.Name == "CounterOrder" then fit() end
	end
	gui.ChildAdded:Connect(changed)
	gui.ChildRemoved:Connect(changed)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
end

local function orderPosition(screen: Vector2, confirm: boolean): UDim2
	local x = math.floor((screen.X - ORDER_WIDTH) / 2)
	local y = screen.Y - 112 - 96
	-- In short landscape layouts fit beside the 216-pixel status column.
	-- Leave the lower corners free for movement and jumping.
	if screen.Y < ORDER_TALL and screen.X >= ORDER_LANDSCAPE then x = math.max(x, HUD_CLEARANCE) end
	return UDim2.fromOffset(x, y + (if confirm then 52 else 0))
end

local function orderRow(gui: ScreenGui, prompt: ProximityPrompt): (Frame, RBXScriptConnection)
	local confirm = prompt.Name == "GoldConfirm"
	local row = Instance.new("Frame")
	row.Name = if confirm then "ServeGold" else "CounterOrder"
	row.Size = UDim2.fromOffset(ORDER_WIDTH, 44)
	row.BackgroundTransparency = 1
	local function fit()
		row.Position = orderPosition(gui.AbsoluteSize, confirm)
	end
	fit()
	if not confirm then
		local guest = Instance.new("TextLabel")
		guest.Name = "Guest"
		guest.Position = UDim2.fromOffset(8, -28)
		guest.Size = UDim2.fromOffset(190, 24)
		guest.Font = Enum.Font.FredokaOne
		guest.Text = prompt.ObjectText
		guest.TextSize = 15
		guest.TextColor3 = Palette.SignCream
		guest.BackgroundColor3 = Palette.Maroon
		guest.Parent = row
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = guest
	end
	row.Parent = gui
	return row, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
end

local function show(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType, gui: ScreenGui)
	local holder = prompt.Parent
	if not holder or not (holder:IsA("BasePart") or holder:IsA("Attachment") or holder:IsA("Model")) then
		return
	end
	local kind = holder:GetAttribute("BakeryStation")
	local customer = kind == "Customer"
	local host: Instance
	local resize: RBXScriptConnection? = nil
	if customer then
		host, resize = orderRow(gui, prompt)
	else
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "Prompt"
		billboard.Adornee = holder :: Instance
		billboard.AlwaysOnTop = true
		billboard.LightInfluence = 0
		billboard.Active = true
		billboard.Size = UDim2.fromOffset(230, 52)
		-- Leave 8 pixels between paired case buttons.
		if prompt.UIOffset.Y > 0 then
			billboard.SizeOffset = Vector2.new(0, -1)
		end
		billboard.StudsOffset = Vector3.new(0, 1.2, 0)
		billboard.ResetOnSpawn = false
		billboard.Parent = gui
		host = billboard
	end
	visible[prompt] = host

	local pill = Instance.new("TextButton")
	pill.AutoButtonColor = false
	pill.Text = ""
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.new(0.5, 0, 0, if customer then 0 else 4)
	if customer then pill.Selectable = false end
	pill.Size = UDim2.fromOffset(0, 44)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = if prompt.Name == "GoldConfirm" then Palette.Lantern else Palette.Blush
	pill.BackgroundTransparency = 0.05
	pill.Parent = host
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = pill
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.Lantern
	stroke.Thickness = 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = pill
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 3)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = pill
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = pill

	local quickCase = kind == "Case" and prompt:GetAttribute("Quick") == true
	local badge = kind == "Customer" or kind == "Case" or kind == "Display" or kind == "CartItem" or kind == "Upgrades" or kind == "Recipes"
	local key = Instance.new("TextLabel")
	key.LayoutOrder = 1
	key.Size = UDim2.fromOffset(if badge then 44 else 0, 32)
	if not badge then key.AutomaticSize = Enum.AutomaticSize.X end
	key.BackgroundColor3 = Palette.Maroon
	key.Font = Enum.Font.FredokaOne
	key.TextSize = 15
	key.TextColor3 = Palette.SignCream
	key.Text = keyText(prompt, inputType)
	key.Parent = pill
	local keyCorner = Instance.new("UICorner")
	keyCorner.CornerRadius = UDim.new(1, 0)
	keyCorner.Parent = key
	local keyPadding = Instance.new("UIPadding")
	keyPadding.PaddingLeft = UDim.new(0, 7)
	keyPadding.PaddingRight = UDim.new(0, 7)
	keyPadding.Parent = key

	local picture: TextLabel? = nil
	if badge then
		picture = Instance.new("TextLabel")
		picture.Name = "StationIcon"
		picture.LayoutOrder = 2
		picture.BackgroundTransparency = 1
		picture.Size = UDim2.fromOffset(26, 38)
		picture.Font = Enum.Font.SourceSans
		picture.TextSize = 22
		picture.Text = if kind == "Customer" then prompt:GetAttribute("TreatIcon") or "🍰"
			else Prompts.stationIcon(if kind == "Case" and not quickCase then "Display" else kind)
		picture.Parent = pill
	end
	local action = Instance.new("TextLabel")
	action.LayoutOrder = 3
	action.BackgroundTransparency = 1
	if badge then
		-- Keep both case buttons aligned, including while a treat is equipped.
		action.Size = UDim2.fromOffset(if customer then 108 else 130, 40)
		action.TextWrapped = true
		action.TextScaled = true
		local fit = Instance.new("UITextSizeConstraint")
		fit.MinTextSize, fit.MaxTextSize = 11, 14
		fit.Parent = action
	else
		action.Size = UDim2.fromOffset(0, 20)
		action.AutomaticSize = Enum.AutomaticSize.X
	end
	action.Font = Enum.Font.GothamMedium
	action.TextSize = 14
	action.TextColor3 = Palette.Ink
	action.Text = actionLabel(holder, prompt.ActionText)
	action.Parent = pill
	if kind == "Customer" then
		orderLabels[prompt] = action
		action.Text = customerText(prompt)
	end

	local acceptPress: ((InputObject) -> boolean)? = nil
	local connections = {
		pill.Activated:Connect(function(input)
			if visible[prompt] ~= host or not prompt.Enabled or prompt.Parent ~= holder then return end
			if acceptPress and not acceptPress(input) then return end
			if customer and (not holder:IsA("BasePart") or holder:GetAttribute("Hidden")
				or holder:GetAttribute("Owner") ~= Players.LocalPlayer.UserId
				or holder:GetAttribute("CounterRound") ~= prompt:GetAttribute("CounterRound")
				or not Constants.guestOnScreen(Workspace.CurrentCamera, holder)) then return end
			prompt:InputHoldBegin()
			task.defer(function()
				if prompt.Parent == holder then prompt:InputHoldEnd() end
			end)
		end),
		prompt.Triggered:Connect(function()
			pill.BackgroundColor3 = Palette.Lantern
			TweenService:Create(pill, TweenInfo.new(0.25), { BackgroundColor3 = Palette.Blush }):Play()
		end),
	}

	local unbind: (() -> ())? = nil
	if quickCase then
		unbind, acceptPress = watchCase(action, picture :: TextLabel, holder, pill)
	elseif kind == "Oven" and prompt:GetAttribute("Quick") == true then
		-- A press belongs to the displayed action, including its tray count.
		-- A change back to the original label still needs a new press.
		local pressed: string? = nil
		local finger: InputObject? = nil
		local device: Enum.UserInputType? = nil
		local function cancel()
			pressed, finger, device = nil, nil, nil
		end
		table.insert(connections, prompt:GetPropertyChangedSignal("Enabled"):Connect(cancel))
		table.insert(connections, prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
			cancel()
			action.Text = actionLabel(holder, prompt.ActionText)
		end))
		table.insert(connections, pill.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1
				and input.KeyCode ~= Enum.KeyCode.ButtonA then return end
			cancel()
			if not prompt.Enabled or action.Text ~= actionLabel(holder, prompt.ActionText) then return end
			pressed, device = prompt.ActionText, kind
			if kind == Enum.UserInputType.Touch then finger = input end
		end))
		acceptPress = function(input: InputObject): boolean
			if device ~= input.UserInputType or (finger and input ~= finger) then return false end
			local ok = pressed ~= nil and pressed == prompt.ActionText
			cancel()
			return ok
		end
	else
		table.insert(connections, prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
			action.Text = if kind == "Customer" then customerText(prompt) else actionLabel(holder, prompt.ActionText)
		end))
	end
	local function hide()
		if visible[prompt] == host then
			visible[prompt], orderLabels[prompt] = nil, nil
		end
		if unbind then unbind() end
		for _, connection in connections do
			connection:Disconnect()
		end
		if resize then resize:Disconnect() end
		host:Destroy()
	end
	table.insert(connections, prompt.PromptHidden:Connect(hide))
	table.insert(connections, prompt.Destroying:Connect(hide))
end

local function restyle(instance: Instance)
	if instance:IsA("ProximityPrompt") then
		instance.Style = Enum.ProximityPromptStyle.Custom
	end
end

function Prompts.start(hud: GuiObject)
	for _, d in Workspace:GetDescendants() do
		restyle(d)
	end
	Workspace.DescendantAdded:Connect(restyle)
	local gui = Instance.new("ScreenGui")
	gui.Name = "CozyPrompts"
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 1
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	bindOrderClearance(gui, hud)
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Style == Enum.ProximityPromptStyle.Custom then
			show(prompt, inputType, gui)
		end
	end)
end

return Prompts
