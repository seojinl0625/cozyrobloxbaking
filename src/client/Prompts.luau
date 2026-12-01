--!strict
-- Small, storybook-styled E / F prompts, replacing Roblox's big default prompt UI.
-- Every prompt in the game is switched to the Custom style here on the client, and
-- this draws a compact pill when one is in range: a little key badge and the
-- action text. Prompts on the same part (E and F) stack neatly. Touch and gamepad
-- players can tap the pill.

local ProximityPromptService = game:GetService("ProximityPromptService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))

local Prompts = {}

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

local function show(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType, gui: ScreenGui)
	local holder = prompt.Parent
	if not holder or not (holder:IsA("BasePart") or holder:IsA("Attachment") or holder:IsA("Model")) then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Prompt"
	billboard.Adornee = holder :: Instance
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.Size = UDim2.fromOffset(190, 30)
	billboard.StudsOffset = Vector3.new(0, 1.2, 0)
	billboard.ResetOnSpawn = false
	billboard.Parent = gui

	-- Stack: the F prompt carries a UIOffset; turn it into a smaller step down.
	local stackY = if prompt.UIOffset.Y > 0 then 34 else 0
	local pill = Instance.new("TextButton")
	pill.AutoButtonColor = false
	pill.Text = ""
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.new(0.5, 0, 0, stackY)
	pill.Size = UDim2.fromOffset(0, 26)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = Palette.Butter
	pill.BackgroundTransparency = 0.05
	pill.Parent = billboard
	billboard.Size = UDim2.fromOffset(190, 30 + stackY)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = pill
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.Gilt
	stroke.Thickness = 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = pill
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 3)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = pill
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = pill

	local key = Instance.new("TextLabel")
	key.LayoutOrder = 1
	key.Size = UDim2.fromOffset(0, 20)
	key.AutomaticSize = Enum.AutomaticSize.X
	key.BackgroundColor3 = Palette.Twilight
	key.Font = Enum.Font.FredokaOne
	key.TextSize = 13
	key.TextColor3 = Palette.Starlight
	key.Text = keyText(prompt, inputType)
	key.Parent = pill
	local keyCorner = Instance.new("UICorner")
	keyCorner.CornerRadius = UDim.new(1, 0)
	keyCorner.Parent = key
	local keyPadding = Instance.new("UIPadding")
	keyPadding.PaddingLeft = UDim.new(0, 7)
	keyPadding.PaddingRight = UDim.new(0, 7)
	keyPadding.Parent = key

	local action = Instance.new("TextLabel")
	action.LayoutOrder = 2
	action.BackgroundTransparency = 1
	action.Size = UDim2.fromOffset(0, 20)
	action.AutomaticSize = Enum.AutomaticSize.X
	action.Font = Enum.Font.GothamMedium
	action.TextSize = 13
	action.TextColor3 = Palette.Ink
	action.Text = prompt.ActionText
	action.Parent = pill

	local connections = {
		prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
			action.Text = prompt.ActionText
		end),
		pill.Activated:Connect(function()
			prompt:InputHoldBegin()
			task.defer(function()
				prompt:InputHoldEnd()
			end)
		end),
		prompt.Triggered:Connect(function()
			pill.BackgroundColor3 = Palette.Starlight
			TweenService:Create(pill, TweenInfo.new(0.25), { BackgroundColor3 = Palette.Butter }):Play()
		end),
	}

	prompt.PromptHidden:Once(function()
		for _, connection in connections do
			connection:Disconnect()
		end
		billboard:Destroy()
	end)
end

local function restyle(instance: Instance)
	if instance:IsA("ProximityPrompt") then
		instance.Style = Enum.ProximityPromptStyle.Custom
	end
end

function Prompts.start()
	local Workspace = game:GetService("Workspace")
	for _, d in Workspace:GetDescendants() do
		restyle(d)
	end
	Workspace.DescendantAdded:Connect(restyle)
	local gui = Instance.new("ScreenGui")
	gui.Name = "CozyPrompts"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Style == Enum.ProximityPromptStyle.Custom then
			show(prompt, inputType, gui)
		end
	end)
end

return Prompts
