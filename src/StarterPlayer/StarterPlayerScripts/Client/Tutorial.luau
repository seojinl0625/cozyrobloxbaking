--!strict
-- One guided batch, resumed from the server snapshot.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Palette = require(Config:WaitForChild("Palette"))
local Ingredients = require(Config:WaitForChild("Ingredients"))
local Recipes = require(Config:WaitForChild("Recipes"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Constants = require(Shared:WaitForChild("Constants"))
local InputHints = require(script.Parent:WaitForChild("InputHints"))
local Prompts = require(script.Parent:WaitForChild("Prompts"))
local Tutorial = {}
type Step = {target: string, title: string, hint: string}
local STEPS: {Step} = {
	{target="Pot", title="Walk to your pot", hint="{E} • Pick bread • Mix 1"},
	{target="Oven", title="Walk to your oven", hint="{E} to bake"},
	{target="Oven", title="Oven ready!", hint="{E} to collect"},
	{target="Case", title="Walk to a glass case", hint="{E}"},
}

local request: (string, any?, any?) -> () = function() end
local gui: ScreenGui? = nil
local card: Frame? = nil
local titleLabel: TextLabel? = nil
local hintLabel: TextLabel? = nil
local timerTrack: Frame? = nil
local timerFill: Frame? = nil
local stepLabel: TextLabel? = nil
local marker: BillboardGui? = nil
local index = 0
local deadline = 0
local duration = 0
local finished = false
local celebration = 0
local bowlHint = STEPS[1].hint
local cancelSkip: (() -> ())? = nil
local skipExpires = 0
local stocked, sold = false, false

local hud: GuiObject? = nil -- the HUD column top-left; the card keeps clear of it

local function pill(parent: GuiObject, name: string, color: Color3): Frame
	local shape = Instance.new("Frame")
	shape.Name = name
	shape.BorderSizePixel = 0
	shape.BackgroundColor3 = color
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = shape
	shape.Parent = parent
	return shape
end

-- The four pictures report progress without taking input or focus.
type Picture = {tile: Frame, outline: UIStroke, check: Frame, clock: Frame?, arrow: Frame?}
local pictures: {Picture} = {}
local strip: Frame? = nil
local function buildPath(parent: Frame)
	local path = pill(parent, "FirstLoaf", Palette.Butter)
	path.Position = UDim2.fromOffset(0, 62)
	path.Size = UDim2.new(1, 0, 0, 32)
	strip = path
	for i, name in {"Mix", "Bake", "TakeOut", "Sell"} do
		local tile = pill(path, name, Palette.Butter)
		tile.Position = UDim2.new((i-1)/4, 3, 0, 2)
		tile.Size = UDim2.new(0.25, -6, 0, 28)
		local border = Instance.new("UIStroke")
		border.Color = Palette.Maroon
		border.Thickness = 2
		border.Parent = tile

		-- Local offsets are measured from the middle of each picture.
		local function detail(label: string, color: Color3, x: number, y: number, w: number, h: number, tilt: number?): Frame
			local part = pill(tile, label, color)
			part.AnchorPoint = Vector2.new(0.5, 0.5)
			part.Position = UDim2.new(0.5, x, 0.5, y)
			part.Size = UDim2.fromOffset(w, h)
			part.Rotation = tilt or 0
			return part
		end
		if i == 1 then
			detail("Spoon", Palette.Walnut, 9, -4, 4, 17, 36)
			detail("Bowl", Palette.SageDark, 4, 4, 22, 13)
			detail("Rim", Palette.Leaf, 4, 0, 26, 6)
			detail("Batter", Palette.Dough, 4, -1, 21, 3)
			detail("Glint", Palette.Gingham, -2, 5, 5, 2, 35)
		elseif i == 2 then
			detail("Clay", Palette.CrustDark, 4, 0, 25, 22)
			detail("Mouth", Palette.Soil, 4, 3, 18, 16)
			detail("Glow", Palette.Crust, 4, 4, 12, 10)
			detail("Fire", Palette.Starlight, 5, 5, 6, 9, 22)
			detail("Hearth", Palette.Walnut, 4, 9, 28, 4)
		elseif i == 3 then
			detail("Board", Palette.Walnut, 4, 8, 29, 4)
			detail("Crust", Palette.CrustDark, 4, 1, 26, 14)
			detail("Loaf", Palette.GoldenCrust, 4, -1, 24, 12)
			for x = -2, 10, 6 do detail("Score", Palette.Butter, x, -2, 3, 8, 28) end
		else
			detail("Wood", Palette.Walnut, 4, 0, 26, 20)
			detail("Glass", Palette.Moonglow, 4, -1, 22, 14)
			detail("Reflection", Palette.Butter, 10, -4, 2, 7, 35)
			detail("Roll", Palette.CrustDark, 0, 3, 9, 6)
			detail("Roll", Palette.GoldenCrust, 9, 3, 8, 6)
			detail("Counter", Palette.Soil, 4, 8, 29, 4)
		end
		local check = detail("Done", Palette.Leaf, -17, -5, 15, 15)
		-- Draw the check directly so no font or emoji support is needed.
		for j, angle in {45, -50} do
			local line = pill(check, "Tick", Palette.Butter)
			line.AnchorPoint = Vector2.new(0.5, 0.5)
			line.Position = UDim2.fromOffset(if j == 1 then 5 else 9, if j == 1 then 8 else 7)
			line.Size = UDim2.fromOffset(if j == 1 then 6 else 9, 2)
			line.Rotation = angle
		end
		local picture: Picture = {tile = tile, outline = border, check = check}
		if i == 2 or i == 3 then
			-- The same corner holds a clock, a go arrow or the finished tick.
			-- Draw once so the symbols work without fonts or image downloads.
			local function stroke(badge: Frame, x: number, y: number, length: number, angle: number)
				local line = pill(badge, "Line", Palette.Butter)
				line.AnchorPoint = Vector2.new(0.5, 0.5)
				line.Position = UDim2.fromOffset(x, y)
				line.Size = UDim2.fromOffset(length, 2)
				line.Rotation = angle
			end
			local clock = detail("Clock", Palette.NightInk, -17, -5, 16, 16)
			stroke(clock, 8, 6, 6, 90)
			stroke(clock, 10, 9, 6, 30)
			local arrow = detail("Go", Palette.Leaf, -17, -5, 16, 16)
			stroke(arrow, 8, 8, 10, 0)
			stroke(arrow, 10, 6, 7, 45)
			stroke(arrow, 10, 10, 7, -45)
			picture.clock, picture.arrow = clock, arrow
		end
		pictures[i] = picture
	end
end

local function updatePath(stage: number)
	for i, picture in pictures do
		if picture.clock then picture.clock.Visible = false end
		if picture.arrow then picture.arrow.Visible = false end
		picture.check.Visible = i < stage
		picture.outline.Enabled = i == stage
		picture.tile.BackgroundColor3 = if i < stage then Palette.Gingham
			elseif i == stage then Palette.Lantern else Palette.Butter
	end
end

local function liveTarget(): BasePart?
	local target = marker and marker.Adornee
	if target and target:IsA("BasePart") and target:IsDescendantOf(Workspace)
		and STEPS[index] and target:GetAttribute("BakeryStation") == STEPS[index].target
		and target:GetAttribute("Owner") == Players.LocalPlayer.UserId and not target:GetAttribute("Hidden") then
		return target
	end
	return nil
end

-- An adjacent station, a guest or the lower Sell bubble may be the
-- only usable control. Never teach a key until our own bubble is up.
local function shownQuick(target: BasePart?): ProximityPrompt?
	local prompt = target and target:FindFirstChild("StationPrompt")
	if prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled
		and prompt:GetAttribute("Quick") == true and Prompts.isShown(prompt) then
		return prompt
	end
	return nil
end

-- The visible oven text can lag the countdown or a new batch. Match the
-- numbered actions from Equipment, never the initial bare "Bake" label.
local function ovenMatches(prompt: ProximityPrompt): boolean
	local text = prompt.ActionText
	if index == 2 then return text:match("^Bake [1-9]%d*$") ~= nil end
	return text == "Collect 1" or text:match("^Collect all %([1-9]%d*%)$") ~= nil
end

local function showStep(step: Step, title: TextLabel, hint: TextLabel, target: BasePart?, prompt: ProximityPrompt?)
	title.Text = step.title
	if not target then
		hint.Text = "Finding your station…"
	elseif not prompt then
		hint.Text = "Follow the hand"
	elseif index == 4 then
		local room = Constants.caseHasRoom(target)
		local action, key = Prompts.caseAction()
		if room == false then
			title.Text, hint.Text = "Case full", "Wait for a spot"
		elseif not room or not key then
			hint.Text = "Wait a moment…"
		elseif key == "gold" then
			title.Text = "Gold for Pip"
			local use = if InputHints.kind() == "Touch" then "Tap top" else InputHints.format(step.hint)
			hint.Text = use .. " • " .. action .. "\nThen Show 1"
		else
			title.Text = "At the glass case"
			local use = if InputHints.kind() == "Touch" then "Tap the top bubble" else InputHints.format(step.hint)
			hint.Text = use .. " • " .. action
		end
	else
		if index == 1 then title.Text = "At your pot" end
		if index == 2 then title.Text = "At your oven" end
		hint.Text = InputHints.format(if index == 1 then bowlHint else step.hint)
	end
end

-- Gameplay lives at the stations. This card only gives directions and
-- reflects server-confirmed progress, even when a timer reaches zero.
local function paint()
	local title, hint, track, fill = titleLabel, hintLabel, timerTrack, timerFill
	if not title or not hint or not track or not fill or finished or index == 0 then return end
	if cancelSkip and os.clock() >= skipExpires then cancelSkip() end
	local remaining = deadline - Workspace:GetServerTimeNow()
	local left = math.max(0, math.ceil(remaining))
	track.Visible = left > 0 and duration > 0
	if track.Visible then fill.Size = UDim2.fromScale(math.clamp(1 - remaining/duration, 0, 1), 1) end
	if index == 5 then
		if sold then
			title.Text, hint.Text = "First sale!", "You earned Glimmer!"
		elseif not stocked then
			title.Text, hint.Text = "Case empty", "Add a treat for Pip."
		elseif Players.LocalPlayer:GetAttribute("PipVisit") then
			title.Text, hint.Text = "Here comes Pip!", "Pip pays at the case"
		elseif Workspace:GetAttribute("IsNight") then
			title.Text, hint.Text = "Pip at sunrise", "Try Sell → Decorate!"
		else
			title.Text, hint.Text = "You did it!", "Pip pays at the case"
		end
		return
	end

	local target = liveTarget()
	local prompt = shownQuick(target)
	if index == 2 or index == 3 then
		local waiting = left > 0 or (prompt ~= nil and not ovenMatches(prompt))
		local picture = pictures[index]
		if picture.clock then picture.clock.Visible = waiting end
		if picture.arrow then picture.arrow.Visible = not waiting and prompt ~= nil end
		if waiting then
			local mixing = index == 2
			if left > 0 then
				title.Text = (if mixing then "Mixing " else "Baking ") .. left .. "s"
			else
				title.Text = if mixing then "Batter ready!" else "Oven ready!"
			end
			hint.Text = if not prompt then "Walk to your oven"
				elseif mixing then "Wait here for Bake"
				elseif left > 0 then "Watch the oven" else "Wait for Collect"
			return
		end
	end
	showStep(STEPS[index], title, hint, target, prompt)
end

local function findTarget(step: Step): BasePart?
	local me = Players.LocalPlayer
	local character = me.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local stations = CollectionService:GetTagged(Constants.StationTag)
	if step.target == "Case" then
		return Constants.caseTarget(if root and root:IsA("BasePart") then root else nil, stations, Workspace, me.UserId)
	end
	local best, bestDistance = nil, math.huge
	for _, d in stations do
		if not d:IsDescendantOf(Workspace) then continue end
		if d:IsA("BasePart") and d:GetAttribute("BakeryStation") == step.target
			and d:GetAttribute("Owner") == me.UserId and not d:GetAttribute("Hidden") then
			local distance = if root and root:IsA("BasePart") then (d.Position - root.Position).Magnitude else 0
			if distance < bestDistance then
				best, bestDistance = d, distance
			end
		end
	end
	return best
end

local function refreshCaseHand()
	if index ~= 4 or not marker then return end
	local current = liveTarget()
	if current and Constants.caseHasRoom(current) then return end
	local target = findTarget(STEPS[4])
	if marker.Adornee ~= target then marker.Adornee = target end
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
	-- Use the same anchors as the pot and oven cards, with room for the 54 px cards below the hand.
	local height = if step.target == "Oven" then 4.8 elseif step.target == "Pot" then 3 else 4.5
	billboard.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	local arrow = Instance.new("TextLabel")
	arrow.BackgroundTransparency = 1
	arrow.Size = UDim2.fromScale(1, 1)
	arrow.Font = Enum.Font.SourceSans
	arrow.TextScaled = true
	arrow.Text = "👇"
	arrow.Parent = billboard
	local offset = if step.target == "Pot" or index == 3 then 1.2 else 0
	billboard.SizeOffset = Vector2.new(0, offset)
	billboard.Parent = gui
	marker = billboard
	task.spawn(function()
		local t = 0
		while marker == billboard do
			t += 0.05
			billboard.SizeOffset = Vector2.new(0, offset + math.sin(t * 5) * 0.09)
			task.wait(0.05)
		end
	end)
end

local layoutConnections: {RBXScriptConnection} = {}
local function closeGuide()
	finished = true
	if cancelSkip then cancelSkip() end
	clearMarker()
	for _, connection in layoutConnections do connection:Disconnect() end
	table.clear(layoutConnections)
	if gui then gui:Destroy() end
	table.clear(pictures)
	strip = nil
	titleLabel, hintLabel, timerTrack, timerFill = nil, nil, nil, nil
	gui, card, stepLabel, hud = nil, nil, nil, nil
end

local function finish()
	if finished then return end
	closeGuide()
	task.delay(0.15, function() request("FinishTutorial") end)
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
	-- In a short landscape window, keep the original compact counter
	-- and leave the play area clear. Keep Skip easy to tap.
	local expanded = width >= 246 and size.Y - top >= 350
	if strip then strip.Visible = expanded end
	frame.Size = UDim2.fromOffset(width, if expanded then 110 else 70)
end

local function build(parent: ScreenGui)
	local frame = Instance.new("Frame")
	frame.Name = "Tutorial"
	frame.Size = UDim2.fromOffset(CARD_WIDTH, 110)
	frame.BackgroundColor3 = Palette.Blush
	frame.BackgroundTransparency = 0.04
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.Lantern
	stroke.Thickness = 2
	stroke.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = frame

	buildPath(frame)
	local stepText = Instance.new("TextLabel")
	stepText.BackgroundColor3 = Palette.Maroon
	stepText.Position = UDim2.fromOffset(0, 13)
	stepText.Size = UDim2.fromOffset(36, 28)
	stepText.Font = Enum.Font.FredokaOne
	stepText.TextSize = 14
	stepText.TextColor3 = Palette.SignCream
	stepText.Parent = frame
	local stepCorner = Instance.new("UICorner")
	stepCorner.CornerRadius = UDim.new(1, 0)
	stepCorner.Parent = stepText

	local function label(name: string, y: number, height: number, fontSize: number): TextLabel
		local text = Instance.new("TextLabel")
		text.Name = name
		text.Position = UDim2.fromOffset(42, y)
		text.Size = UDim2.new(1, -104, 0, height)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.FredokaOne
		text.TextColor3 = Palette.MaroonDark
		text.TextScaled = true
		text.TextWrapped = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = fontSize
		limit.Parent = text
		text.Parent = frame
		return text
	end
	local where = label("Where", 0, 22, 20)
	local how = label("How", 22, 27, 16)
	titleLabel, hintLabel = where, how
	local track = pill(frame, "BakeTime", Palette.Walnut)
	track.Position = UDim2.fromOffset(42, 50)
	track.Size = UDim2.new(1, -104, 0, 4)
	timerTrack = track
	timerFill = pill(track, "Elapsed", Palette.Lantern)

	local skip = Instance.new("TextButton")
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.Position = UDim2.fromScale(1, 0)
	skip.Size = UDim2.fromOffset(56, 54) -- a comfortable thumb-sized target
	skip.BackgroundColor3 = Palette.Cream
	skip.Font = Enum.Font.FredokaOne
	skip.TextSize = 14
	skip.TextColor3 = Palette.Walnut
	skip.Text = "Skip"
	local skipCorner = Instance.new("UICorner")
	skipCorner.CornerRadius = UDim.new(1, 0)
	skipCorner.Parent = skip
	skip.Parent = frame
	-- The original target becomes Keep guide, so a second tap or a
	-- repeated A press cannot end the lesson. Both choices fit above the timer.
	local confirm = Instance.new("TextButton")
	confirm.Name = "ConfirmSkip"
	confirm.Text = "Skip now"
	confirm.Font = Enum.Font.FredokaOne
	confirm.TextSize = 14
	confirm.BackgroundColor3 = Palette.Cream
	confirm.TextColor3 = Palette.Walnut
	confirm.Size = UDim2.new(0.5, -4, 0, 46)
	confirm.Visible = false
	confirm.Parent = frame
	local cornerConfirm = Instance.new("UICorner")
	cornerConfirm.CornerRadius = UDim.new(1, 0)
	cornerConfirm.Parent = confirm
	local readyAt = 0
	local function keepGuide()
		cancelSkip = nil
		confirm.Visible = false
		where.Visible, how.Visible, stepText.Visible = true, true, true
		skip.Text = "Skip"
		skip.Size = UDim2.fromOffset(56, 54)
		skip.BackgroundColor3, skip.TextColor3 = Palette.Cream, Palette.Walnut
		skip.NextSelectionLeft = nil
		if GuiService.SelectedObject == confirm or GuiService.SelectedObject == skip then
			GuiService.SelectedObject = nil
		end
	end
	skip.Activated:Connect(function()
		if finished or not parent.Enabled then return end
		if cancelSkip then keepGuide() return end
		cancelSkip = keepGuide
		readyAt = os.clock() + 0.6
		skipExpires = os.clock() + 8
		where.Visible, how.Visible, stepText.Visible = false, false, false
		skip.Text = "Keep guide"
		skip.Size = UDim2.new(0.5, -4, 0, 46)
		skip.BackgroundColor3, skip.TextColor3 = Palette.Maroon, Palette.SignCream
		confirm.Visible = true
		skip.NextSelectionLeft = confirm
		confirm.NextSelectionRight = skip
		if InputHints.kind() == "Gamepad" then GuiService.SelectedObject = skip end
	end)
	confirm.Activated:Connect(function()
		if finished or not parent.Enabled or not cancelSkip or os.clock() < readyAt then return end
		if os.clock() >= skipExpires then keepGuide() return end
		finish()
	end)

	frame.Parent = parent
	card, stepLabel = frame, stepText

	local function refit()
		if card == frame then
			place(frame, parent)
		end
	end
	table.insert(layoutConnections, parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit))
	if hud then
		table.insert(layoutConnections, hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit))
	end
	refit()
end

-- Called with every state snapshot from the server.
function Tutorial.update(snapshot: any)
	local data = snapshot and snapshot.data
	if not data or finished or not gui then return end
	if data.tutorialDone then
		closeGuide()
		return
	end
	-- A sale or withdrawal can arrive while the final card is still up.
	-- Refresh the message without restarting the five-second celebration.
	stocked, sold = next(data.showcase) ~= nil, data.stats.sold > 0
	if index == 5 then
		if stocked or sold or (not next(data.goods) and not next(data.enchanted)) then
			paint()
			return
		end
		-- Taking the last unsold treat back restores the case step. An old
		-- timer must not finish a second celebration after a quick restock.
		celebration += 1
	end
	local stage, ready = 1, 0
	duration = 0
	if stocked or sold then
		stage = 5
	elseif next(data.goods) or next(data.enchanted) then
		stage = 4
	elseif data.stats.baked > 0 then
		finish()
		return
	elseif next(data.ovens) then
		stage = 3
		ready = math.huge
		for _, oven in data.ovens do
			if oven.readyAt < ready then
				ready = oven.readyAt
				local recipe = Recipes.ById[oven.recipeId]
				duration = if recipe then Upgrades.bakeSeconds(recipe.bakeSeconds, data.upgrades, oven.duration) else 0
			end
		end
	elseif data.pot.recipeId then
		stage, ready = 2, data.pot.readyAt or 0
		duration = Constants.MixSeconds
	end
	-- Choosing or clearing bread does not change the step number.
	if stage == 1 then
		local starter = Ingredients.StarterBasket(data, Recipes.ById[Recipes.StarterId])
		bowlHint = if not starter then "{E} • Check your bowl"
			elseif data.pot.choice then "{E} • Mix 1" else STEPS[1].hint
	end
	if not card then build(gui) end
	deadline = ready
	if stage ~= index then
		if cancelSkip then cancelSkip() end
		index = stage
		updatePath(stage)
		if stepLabel then stepLabel.Text = if stage == 5 then "★" else stage .. "/4" end
		if stage == 5 then
			clearMarker()
			local round = celebration
			task.delay(5, function()
				if round == celebration and index == 5 then finish() end
			end)
		else
			pointAt(STEPS[stage])
		end
	end
	paint()
end

function Tutorial.start(sendRequest: (string, any?, any?) -> (), hudFrame: GuiObject?)
	request = sendRequest
	hud = hudFrame
	task.spawn(function()
		while not finished do
			task.wait(0.25)
			refreshCaseHand()
			paint()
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
			if finished then break end
			local step = STEPS[index]
			if step and not liveTarget() then
				pointAt(step)
			end
		end
	end)
end

function Tutorial.cardBottom(): number
	if gui and gui.Enabled and card then return card.Position.Y.Offset + card.Size.Y.Offset end
	return 0
end

function Tutorial.target(): (BasePart?, BillboardGui?)
	local target = if gui and gui.Enabled then liveTarget() else nil
	return target, if target then marker else nil
end

function Tutorial.covers(left: number, top: number, right: number, bottom: number): boolean
	if not gui or not gui.Enabled or not card then return false end
	local x, y = card.Position.X.Offset, card.Position.Y.Offset
	return left < x + card.Size.X.Offset and right > x and top < y + card.Size.Y.Offset and bottom > y
end

-- The same timer drives the close button while a different menu covers
-- the guide. Closing the menu reveals the hand without using the station.
function Tutorial.menuHint(panelId: string?): string?
	if finished or not panelId or index == 0 or index == 5 then return nil end
	if index == 1 then return if panelId == "Pot" then nil else "🥣 Find pot" end
	if index == 4 then return if panelId == "Display" then nil else "🍰 Find case" end
	if panelId == "Oven" or panelId == "Pot" then return nil end
	local left = math.ceil(deadline - Workspace:GetServerTimeNow())
	if left > 0 then
		return (if index == 2 then "🥣 Mixing " else "🔥 Baking ") .. left .. "s"
	end
	return if index == 2 then "🔥 Find oven" else "🔥 Oven ready!"
end

function Tutorial.setVisible(visible: boolean)
	if not gui then return end
	if not visible and cancelSkip then cancelSkip() end
	gui.Enabled = visible
	-- A kit may have streamed out and back while the menu was open.
	local step = STEPS[index]
	if visible and step and not liveTarget() then pointAt(step) end
	if visible then paint() end
end

return Tutorial
