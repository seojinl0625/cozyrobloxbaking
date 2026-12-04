--!strict
-- A short first-time tutorial: five little steps shown in a small card at the top of
-- the screen (beside the HUD, or under it on a narrow phone), with a bouncing 👇 over the place to go. Each step finishes by itself
-- when you do it (mix, bake, collect, stock a showcase, buy at the cart). "Skip"
-- ends it. When it's done the server remembers (data.tutorialDone), so it only ever
-- shows once.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared:WaitForChild("Config"):WaitForChild("Palette"))
local Ingredients = require(Shared:WaitForChild("Config"):WaitForChild("Ingredients"))
local InputHints = require(script.Parent:WaitForChild("InputHints"))

local Tutorial = {}

type Data = any
type Step = {
	text: string,
	target: string, -- BakeryStation kind to point at
	ingredient: string?, -- for the cart: which item to point at
	shared: boolean?, -- the station belongs to the whole town (the market cart), not your plot
	done: (data: Data, start: Data) -> boolean,
}

local function pantryCount(data: Data): number
	local n = 0
	for _, ingredient in Ingredients.Pantry do
		n += data.ingredients[ingredient.id] or 0
	end
	return n
end

local STEPS: { Step } = {
	{
		text = "Walk to your mixing pot and {e}. Pick Country Bread, press Add all, then Mix batter.",
		target = "Pot",
		done = function(data)
			return data.pot.recipeId ~= nil
		end,
	},
	{
		text = "Once it's stirred, press Bake batch (or {e} at the clay oven) to bake it.",
		target = "Oven",
		done = function(data)
			return next(data.ovens) ~= nil
		end,
	},
	{
		text = "When the bread is baked, {e} at the oven to take it out.",
		target = "Oven",
		done = function(data, start)
			return (data.stats.baked or 0) > (start.stats.baked or 0)
		end,
	},
	{
		text = "{E} at a glass showcase to set your bread out. Visitors buy it themselves!",
		target = "Case",
		done = function(data)
			return next(data.showcase) ~= nil
		end,
	},
	{
		text = "Running low? Use the 🎪 Market button (top left) or follow the lane, then {e} at an item on the Peddler's Cart.",
		target = "CartItem",
		ingredient = "Flour",
		shared = true,
		done = function(data, start)
			return pantryCount(data) > pantryCount(start)
		end,
	},
}

local request: (string, any?, any?) -> () = function() end
local gui: ScreenGui? = nil
local card: Frame? = nil
local textLabel: TextLabel? = nil
local stepLabel: TextLabel? = nil
local marker: BillboardGui? = nil
local index = 0
local start: Data = nil
local finished = false
local latest: Data = nil
local hud: GuiObject? = nil -- the HUD column top-left; the card keeps clear of it
local rawText = "" -- the current step's text before {e} placeholders are filled in

local function setText(text: string)
	rawText = text
	if textLabel then
		textLabel.Text = InputHints.format(text)
	end
end

-- One of my own stations of this kind, or a town one for shared steps (the closest).
local function findTarget(step: Step): BasePart?
	local me = Players.LocalPlayer
	local character = me.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local best, bestDistance = nil, math.huge
	for _, d in Workspace:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("BakeryStation") == step.target and (step.shared or d:GetAttribute("Owner") == me.UserId) then
			if not step.ingredient or d:GetAttribute("IngredientId") == step.ingredient then
				local distance = if root and root:IsA("BasePart") then (d.Position - root.Position).Magnitude else 0
				if distance < bestDistance then
					best, bestDistance = d, distance
				end
			end
		end
	end
	return best
end

local function clearMarker()
	if marker then
		marker:Destroy()
		marker = nil
	end
end

local function pointAt(step: Step)
	clearMarker()
	local target = findTarget(step)
	if not target or not gui then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "TutorialArrow"
	billboard.Adornee = target
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.Size = UDim2.fromOffset(50, 50)
	billboard.StudsOffset = Vector3.new(0, 4.5, 0)
	local arrow = Instance.new("TextLabel")
	arrow.BackgroundTransparency = 1
	arrow.Size = UDim2.fromScale(1, 1)
	arrow.Font = Enum.Font.SourceSans
	arrow.TextScaled = true
	arrow.Text = "👇"
	arrow.Parent = billboard
	billboard.Parent = gui
	marker = billboard
	task.spawn(function()
		local t = 0
		while marker == billboard do
			t += 0.05
			billboard.StudsOffset = Vector3.new(0, 4.5 + math.sin(t * 5) * 0.4, 0)
			task.wait(0.05)
		end
	end)
end

local function finish()
	if finished then
		return
	end
	finished = true
	clearMarker()
	if card then
		card:Destroy()
		card = nil
	end
	request("FinishTutorial")
end

local function show(i: number)
	index = i
	start = latest
	local step = STEPS[i]
	if not step then
		-- All done: a last friendly line, then away.
		if textLabel and stepLabel then
			stepLabel.Text = "✨"
			setText("You're all set! Grow magic crops in the garden and grant wishes to learn new recipes.")
		end
		clearMarker()
		task.delay(6, finish)
		return
	end
	if textLabel and stepLabel then
		stepLabel.Text = ("%d/%d"):format(i, #STEPS)
		setText(step.text)
	end
	pointAt(step)
end

local CARD_WIDTH = 440
local MARGIN = 12

-- Place the card at the top, centred if it fits, otherwise beside the HUD column,
-- and on very narrow screens under it, using the full width.
local function place(frame: Frame, screen: ScreenGui)
	local size = screen.AbsoluteSize
	if size.X <= 0 then
		return
	end
	local hudRight, hudBottom = 0, 0
	if hud and hud.Parent then
		hudRight = hud.AbsolutePosition.X + hud.AbsoluteSize.X
		hudBottom = hud.AbsolutePosition.Y + hud.AbsoluteSize.Y
	end
	local width = math.min(CARD_WIDTH, size.X - MARGIN * 2)
	local left = math.floor((size.X - width) / 2)
	local top = 8
	if left < hudRight + MARGIN then
		left = hudRight + MARGIN
		width = math.min(CARD_WIDTH, size.X - left - MARGIN)
		if width < 260 then
			left, top = MARGIN, hudBottom + 8
			width = size.X - MARGIN * 2
		end
	end
	frame.Position = UDim2.fromOffset(left, top)
	frame.Size = UDim2.fromOffset(width, 0)
end

local function build(parent: ScreenGui)
	local frame = Instance.new("Frame")
	frame.Name = "Tutorial"
	frame.AutomaticSize = Enum.AutomaticSize.Y -- grows when the text wraps onto more lines
	frame.Size = UDim2.fromOffset(CARD_WIDTH, 0)
	frame.BackgroundColor3 = Palette.Parchment
	frame.BackgroundTransparency = 0.04
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.Gilt
	stroke.Thickness = 2
	stroke.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = frame

	local stepText = Instance.new("TextLabel")
	stepText.BackgroundColor3 = Palette.Twilight
	stepText.Position = UDim2.fromOffset(0, 4)
	stepText.Size = UDim2.fromOffset(36, 28)
	stepText.Font = Enum.Font.FredokaOne
	stepText.TextSize = 14
	stepText.TextColor3 = Palette.Starlight
	stepText.Parent = frame
	local stepCorner = Instance.new("UICorner")
	stepCorner.CornerRadius = UDim.new(1, 0)
	stepCorner.Parent = stepText

	local body = Instance.new("TextLabel")
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(44, 0)
	body.Size = UDim2.new(1, -44 - 66, 0, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.Font = Enum.Font.GothamMedium
	body.TextSize = 14
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.TextColor3 = Palette.Ink
	body.Parent = frame
	local minimum = Instance.new("UISizeConstraint")
	minimum.MinSize = Vector2.new(0, 36)
	minimum.Parent = body

	local skip = Instance.new("TextButton")
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.Position = UDim2.fromScale(1, 0)
	skip.Size = UDim2.fromOffset(58, 36) -- a comfortable thumb-sized target
	skip.BackgroundColor3 = Palette.Cream
	skip.Font = Enum.Font.FredokaOne
	skip.TextSize = 14
	skip.TextColor3 = Palette.Walnut
	skip.Text = "Skip"
	local skipCorner = Instance.new("UICorner")
	skipCorner.CornerRadius = UDim.new(1, 0)
	skipCorner.Parent = skip
	skip.Parent = frame
	skip.Activated:Connect(finish)

	frame.Parent = parent
	card, textLabel, stepLabel = frame, body, stepText

	local function refit()
		if card == frame then
			place(frame, parent)
		end
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	if hud then
		hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	end
	refit()
end

-- Called with every state snapshot from the server.
function Tutorial.update(snapshot: any)
	local data = snapshot and snapshot.data
	if not data or finished then
		return
	end
	latest = data
	if data.tutorialDone then
		finished = true
		clearMarker()
		if card then
			card:Destroy()
			card = nil
		end
		return
	end
	if index == 0 then
		-- Someone who has already baked doesn't need it.
		if (data.stats.baked or 0) > 0 then
			finish()
			return
		end
		if gui then
			build(gui)
			show(1)
		end
		return
	end
	local step = STEPS[index]
	if step and start and step.done(data, start) then
		show(index + 1)
	end
end

function Tutorial.start(sendRequest: (string, any?, any?) -> (), hudFrame: GuiObject?)
	request = sendRequest
	hud = hudFrame
	-- Instructions follow the player's input: "press E", "press X" or "tap its bubble".
	InputHints.changed:Connect(function()
		if textLabel and rawText ~= "" then
			textLabel.Text = InputHints.format(rawText)
		end
	end)
	local screen = Instance.new("ScreenGui")
	screen.Name = "CozyTutorial"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = false -- same coordinates as the HUD, so the card can keep clear of it
	screen.DisplayOrder = 5
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
	-- The arrow's target may stream in or move (the kit appears after you join).
	task.spawn(function()
		while not finished do
			task.wait(3)
			local step = STEPS[index]
			if step and (not marker or not marker.Adornee or not marker.Adornee.Parent) then
				pointAt(step)
			end
		end
	end)
end

return Tutorial
