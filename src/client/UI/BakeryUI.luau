--!strict
-- All of the bakery's screens: HUD, the five station panels and toasts.
-- Panels are rebuilt from the latest server snapshot whenever it changes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Palette = require(Config:WaitForChild("Palette"))
local Ingredients = require(Config:WaitForChild("Ingredients"))
local Recipes = require(Config:WaitForChild("Recipes"))
local Upgrades = require(Config:WaitForChild("Upgrades"))

local Widgets = require(script.Parent:WaitForChild("Widgets"))

type Request = (action: string, a: any?, b: any?) -> ()

local PANELS = {
	{ id = "Pantry", title = "Pantry", icon = "🧺" },
	{ id = "Oven", title = "Ovens", icon = "🔥" },
	{ id = "Display", title = "Display Case", icon = "🥐" },
	{ id = "Recipes", title = "Recipe Board", icon = "📜" },
	{ id = "Upgrades", title = "Bakery Planner", icon = "🪴" },
}

local BakeryUI = {}

local state: any = nil
local clockOffset = 0 -- server os.time() minus local os.clock()
local currentPanel: string? = nil
local request: Request = function() end

local gui: ScreenGui
local coinsLabel: TextLabel
local panel: Frame
local panelTitle: TextLabel
local content: ScrollingFrame
local toastLabel: TextLabel

local function serverNow(): number
	return os.clock() + clockOffset
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	if seconds >= 60 then
		return ("%d:%02d"):format(seconds // 60, seconds % 60)
	end
	return ("%ds"):format(seconds)
end

local function ingredientList(needs: { [string]: number }): string
	local parts = {}
	for _, ingredient in Ingredients.List do
		local amount = needs[ingredient.id]
		if amount then
			table.insert(parts, ("%s%d"):format(ingredient.icon, amount))
		end
	end
	return table.concat(parts, "  ")
end

local function canBake(recipe: Recipes.Recipe): boolean
	for id, amount in recipe.ingredients do
		if (state.data.ingredients[id] or 0) < amount then
			return false
		end
	end
	return true
end

local function clearContent()
	for _, child in content:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

-- Panels -----------------------------------------------------------------------

local renderers: { [string]: () -> () } = {}

function renderers.Pantry()
	local data = state.data
	for i, ingredient in Ingredients.List do
		local have = data.ingredients[ingredient.id] or 0
		local row = Widgets.row(
			content,
			i,
			ingredient.icon,
			ingredient.name,
			("%d coins each  ·  you have %d"):format(ingredient.price, have),
			"Buy 1",
			data.coins >= ingredient.price,
			function()
				request("BuyIngredient", ingredient.id, 1)
			end
		)
		local five = Widgets.button(row, "x5", data.coins >= ingredient.price * 5, function()
			request("BuyIngredient", ingredient.id, 5)
		end)
		five.Size = UDim2.fromOffset(48, 40)
		five.AnchorPoint = Vector2.new(1, 0.5)
		five.Position = UDim2.new(1, -140, 0.5, 0)
	end
end

function renderers.Oven()
	local data = state.data
	local ovenCount = Upgrades.ovenCount(data.upgrades)
	local order = 0
	local firstFree: number? = nil

	for slot = 1, ovenCount do
		order += 1
		local oven = data.ovens[tostring(slot)]
		if oven then
			local recipe = Recipes.ById[oven.recipeId]
			local remaining = oven.readyAt - serverNow()
			if remaining <= 0 then
				Widgets.row(content, order, recipe.icon, ("Oven %d"):format(slot), recipe.name .. " is ready!", "Collect", true, function()
					request("Collect", slot)
				end)
			else
				Widgets.row(content, order, recipe.icon, ("Oven %d"):format(slot), ("Baking %s  ·  %s left"):format(recipe.name, formatTime(remaining)), nil, false, nil)
			end
		else
			firstFree = firstFree or slot
			Widgets.row(content, order, "🫓", ("Oven %d"):format(slot), "Empty and warm", nil, false, nil)
		end
	end

	order += 1
	Widgets.label(content, if firstFree then "Pick something to bake:" else "All ovens are busy.", 16, {
		LayoutOrder = order,
		Font = Widgets.HeadingFont,
	})

	for _, recipe in Recipes.List do
		if data.recipes[recipe.id] then
			order += 1
			local seconds = Upgrades.bakeSeconds(recipe.bakeSeconds, data.upgrades)
			Widgets.row(
				content,
				order,
				recipe.icon,
				recipe.name,
				("%s  ·  %s"):format(ingredientList(recipe.ingredients), formatTime(seconds)),
				"Bake",
				firstFree ~= nil and canBake(recipe),
				function()
					request("StartBake", recipe.id, firstFree)
				end
			)
		end
	end
end

function renderers.Display()
	local data = state.data
	local order = 0
	local total = 0
	for _, recipe in Recipes.List do
		local amount = data.goods[recipe.id]
		if amount and amount > 0 then
			order += 1
			local price = Upgrades.sellPrice(recipe.sellPrice, data.upgrades)
			total += price * amount
			Widgets.row(content, order, recipe.icon, ("%s  x%d"):format(recipe.name, amount), ("%d coins each"):format(price), nil, false, nil)
		end
	end
	if order == 0 then
		Widgets.label(content, "The display case is empty. Bake something in the oven first!", 16, { LayoutOrder = 1 })
	end
	Widgets.row(content, 1000, "🪙", "Sell everything", ("%d coins"):format(total), "Sell", total > 0, function()
		request("SellAll")
	end)
end

function renderers.Recipes()
	local data = state.data
	for i, recipe in Recipes.List do
		local learned = data.recipes[recipe.id] == true
		local subtitle = ("%s  ·  sells for %d"):format(ingredientList(recipe.ingredients), recipe.sellPrice)
		Widgets.row(
			content,
			i,
			recipe.icon,
			recipe.name,
			subtitle,
			if learned then "Learned" else ("%d 🪙"):format(recipe.unlockPrice),
			not learned and data.coins >= recipe.unlockPrice,
			function()
				request("LearnRecipe", recipe.id)
			end
		)
	end
end

function renderers.Upgrades()
	local data = state.data
	for i, upgrade in Upgrades.List do
		local level = data.upgrades[upgrade.id] or 0
		local cost = Upgrades.costFor(upgrade.id, level)
		Widgets.row(
			content,
			i,
			"⭐",
			("%s  (lv %d/%d)"):format(upgrade.name, level, upgrade.maxLevel),
			upgrade.description,
			if cost then ("%d 🪙"):format(cost) else "Maxed",
			cost ~= nil and data.coins >= cost,
			function()
				request("BuyUpgrade", upgrade.id)
			end
		)
	end
end

local function render()
	if not state then
		return
	end
	coinsLabel.Text = ("🪙 %d"):format(state.data.coins)
	if currentPanel then
		clearContent()
		renderers[currentPanel]()
	end
end

-- Construction -----------------------------------------------------------------

local function buildHud()
	local coins = Instance.new("Frame")
	coins.Name = "Coins"
	coins.Size = UDim2.fromOffset(150, 48)
	coins.Position = UDim2.fromOffset(16, 16)
	coins.BackgroundColor3 = Palette.Butter
	Widgets.corner(coins, 24)
	Widgets.stroke(coins, Palette.Walnut, 2)
	coins.Parent = gui
	coinsLabel = Widgets.label(coins, "🪙 ...", 24, {
		Size = UDim2.fromScale(1, 1),
		Font = Widgets.HeadingFont,
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	local bar = Instance.new("Frame")
	bar.Name = "Shortcuts"
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -16)
	bar.Size = UDim2.fromOffset(#PANELS * 66, 60)
	bar.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = bar

	for _, info in PANELS do
		local b = Instance.new("TextButton")
		b.Name = info.id
		b.Size = UDim2.fromOffset(60, 60)
		b.BackgroundColor3 = Palette.Sage
		b.Text = info.icon
		b.TextSize = 28
		b.Font = Enum.Font.SourceSans
		Widgets.corner(b, 16)
		Widgets.stroke(b, Palette.SageDark, 2)
		b.Activated:Connect(function()
			if currentPanel == info.id then
				BakeryUI.close()
			else
				BakeryUI.open(info.id)
			end
		end)
		b.Parent = bar
	end
end

local function buildPanel()
	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.47)
	panel.Size = UDim2.new(0.9, 0, 0.66, 0)
	panel.BackgroundColor3 = Palette.Cream
	panel.Visible = false
	Widgets.corner(panel, 18)
	Widgets.stroke(panel, Palette.Walnut, 3)
	panel.Parent = gui

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 460)
	limit.Parent = panel

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BackgroundColor3 = Palette.Sage
	Widgets.corner(header, 18)
	header.Parent = panel

	panelTitle = Widgets.label(header, "", 26, {
		Font = Widgets.HeadingFont,
		TextColor3 = Palette.Butter,
		Position = UDim2.fromOffset(20, 0),
		Size = UDim2.new(1, -80, 1, 0),
	})

	local close = Instance.new("TextButton")
	close.Text = "✕"
	close.Font = Widgets.HeadingFont
	close.TextSize = 22
	close.TextColor3 = Palette.Butter
	close.BackgroundColor3 = Palette.SageDark
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -12, 0.5, 0)
	close.Size = UDim2.fromOffset(36, 36)
	Widgets.corner(close, 18)
	close.Activated:Connect(function()
		BakeryUI.close()
	end)
	close.Parent = header

	content = Instance.new("ScrollingFrame")
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.Position = UDim2.fromOffset(0, 60)
	content.Size = UDim2.new(1, 0, 1, -64)
	content.CanvasSize = UDim2.new()
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.ScrollBarThickness = 6
	content.ScrollBarImageColor3 = Palette.Oak
	content.Parent = panel
	Widgets.padding(content, 10)

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = content
end

local function buildToast()
	toastLabel = Widgets.label(gui, "", 18, {
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 16),
		Size = UDim2.fromOffset(360, 44),
		BackgroundColor3 = Palette.Chalkboard,
		BackgroundTransparency = 0.1,
		TextColor3 = Palette.Chalk,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	})
	Widgets.corner(toastLabel, 12)
end

-- Public -----------------------------------------------------------------------

function BakeryUI.init(sendRequest: Request)
	request = sendRequest
	gui = Instance.new("ScreenGui")
	gui.Name = "BakeryUI"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	buildHud()
	buildPanel()
	buildToast()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Keep oven timers ticking while the oven panel is open.
	task.spawn(function()
		while true do
			task.wait(0.5)
			if currentPanel == "Oven" then
				render()
			end
		end
	end)
end

function BakeryUI.setState(snapshot: any)
	state = snapshot
	clockOffset = snapshot.serverTime - os.clock()
	render()
end

function BakeryUI.open(panelId: string)
	if not renderers[panelId] then
		return
	end
	currentPanel = panelId
	for _, info in PANELS do
		if info.id == panelId then
			panelTitle.Text = ("%s  %s"):format(info.icon, info.title)
		end
	end
	panel.Visible = true
	render()
end

function BakeryUI.close()
	currentPanel = nil
	panel.Visible = false
end

local toastToken = 0
function BakeryUI.toast(message: string)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = message
	toastLabel.Visible = true
	toastLabel.TextTransparency = 0
	task.delay(2.2, function()
		if token ~= toastToken then
			return
		end
		local tween = TweenService:Create(toastLabel, TweenInfo.new(0.4), { TextTransparency = 1 })
		tween:Play()
		tween.Completed:Wait()
		if token == toastToken then
			toastLabel.Visible = false
		end
	end)
end

return BakeryUI
