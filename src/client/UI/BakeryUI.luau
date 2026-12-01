--!strict
-- All of the cottage's screens: HUD, the seven station panels and toasts.
-- Panels are rebuilt from the latest server snapshot whenever it changes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Palette = require(Config:WaitForChild("Palette"))
local Ingredients = require(Config:WaitForChild("Ingredients"))
local Recipes = require(Config:WaitForChild("Recipes"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Customers = require(Config:WaitForChild("Customers"))
local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))

local Widgets = require(script.Parent:WaitForChild("Widgets"))

type Request = (action: string, a: any?, b: any?) -> ()

local PANELS = {
	{ id = "Pantry", title = "Peddler's Cart", icon = "🧺" },
	{ id = "Garden", title = "Enchanted Garden", icon = "🌱" },
	{ id = "Oven", title = "Hearth Ovens", icon = "🔥" },
	{ id = "Display", title = "Shop Window", icon = "🧁" },
	{ id = "Wishes", title = "Wishing Well", icon = "💌" },
	{ id = "Recipes", title = "Recipe Spellbook", icon = "📖" },
	{ id = "Upgrades", title = "Cottage Plans", icon = "🏡" },
}

local CURRENCY = Constants.CurrencyIcon
local ENCHANTED = Constants.EnchantedIcon

local BakeryUI = {}

local state: any = nil
local clockOffset = 0 -- server os.time() minus local os.clock()
local currentPanel: string? = nil
local request: Request = function() end

local gui: ScreenGui
local coinsLabel: TextLabel
local wishesLabel: TextLabel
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

local function note(order: number, text: string)
	Widgets.label(content, text, 14, {
		LayoutOrder = order,
		Font = Enum.Font.SourceSansItalic,
		TextColor3 = Palette.Walnut,
		Size = UDim2.new(1, -24, 0, 18),
	})
end

local function heading(order: number, text: string)
	Widgets.label(content, text, 16, {
		LayoutOrder = order,
		Font = Widgets.HeadingFont,
		Size = UDim2.new(1, -16, 0, 22),
	})
end

local function smallButton(row: Frame, text: string, enabled: boolean, rightOffset: number, onClick: () -> ())
	local b = Widgets.button(row, text, enabled, onClick)
	b.Size = UDim2.fromOffset(48, 40)
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -rightOffset, 0.5, 0)
end

function renderers.Pantry()
	local data = state.data
	heading(0, "Everyday basics. The magic ones grow in the garden.")
	for i, ingredient in Ingredients.Pantry do
		local price = ingredient.price :: number
		local have = data.ingredients[ingredient.id] or 0
		local row = Widgets.row(
			content,
			i,
			ingredient.icon,
			ingredient.name,
			("%d %s each  ·  you have %d"):format(price, CURRENCY, have),
			"Buy 1",
			data.coins >= price,
			function()
				request("BuyIngredient", ingredient.id, 1)
			end
		)
		smallButton(row, "x5", data.coins >= price * 5, 140, function()
			request("BuyIngredient", ingredient.id, 5)
		end)
	end
end

function renderers.Garden()
	local data = state.data
	local beds = Upgrades.gardenBedCount(data.upgrades)
	local order = 0
	local firstFree: number? = nil
	local anyRipe = false

	for bed = 1, beds do
		order += 1
		local plot = data.garden[tostring(bed)]
		local crop = plot and Ingredients.ById[plot.cropId]
		if plot and crop then
			local remaining = plot.readyAt - serverNow()
			if remaining <= 0 then
				anyRipe = true
				Widgets.row(content, order, crop.icon, ("Bed %d"):format(bed), ("%d %s are ripe!"):format(crop.yield or 1, crop.name), nil, false, nil, Palette.Starlight)
			else
				Widgets.row(content, order, crop.icon, ("Bed %d"):format(bed), ("Growing %s  ·  %s left"):format(crop.name, formatTime(remaining)), nil, false, nil)
			end
		else
			firstFree = firstFree or bed
			Widgets.row(content, order, "🟫", ("Bed %d"):format(bed), "Freshly turned soil", nil, false, nil)
		end
	end

	order += 1
	Widgets.row(content, order, "🧺", "Harvest", "Gather everything that's ripe", "Harvest", anyRipe, function()
		request("HarvestAll")
	end)

	order += 1
	heading(order, if firstFree then "Plant a seed:" else "Every bed is busy growing.")

	for _, crop in Ingredients.Garden do
		order += 1
		local seconds = Upgrades.growSeconds(crop.growSeconds :: number, data.upgrades)
		local seedPrice = crop.seedPrice :: number
		Widgets.row(
			content,
			order,
			crop.icon,
			crop.name,
			("%d %s  ·  %s  ·  gives %d  ·  have %d"):format(seedPrice, CURRENCY, formatTime(seconds), crop.yield or 1, data.ingredients[crop.id] or 0),
			"Plant",
			firstFree ~= nil and data.coins >= seedPrice,
			function()
				request("PlantSeed", crop.id, firstFree)
			end
		)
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
		local recipe = oven and Recipes.ById[oven.recipeId]
		if oven and recipe then
			local remaining = oven.readyAt - serverNow()
			if remaining <= 0 then
				Widgets.row(content, order, recipe.icon, ("Hearth %d"):format(slot), recipe.name .. " is ready!", "Collect", true, function()
					request("Collect", slot)
				end, recipe.glow)
			else
				Widgets.row(content, order, recipe.icon, ("Hearth %d"):format(slot), ("Baking %s  ·  %s left"):format(recipe.name, formatTime(remaining)), nil, false, nil)
			end
		else
			firstFree = firstFree or slot
			Widgets.row(content, order, "🪵", ("Hearth %d"):format(slot), "Embers glowing, ready to bake", nil, false, nil)
		end
	end

	order += 1
	heading(order, if firstFree then "Pick something to bake:" else "All hearths are busy.")
	order += 1
	note(order, ("Each bake has a %d%% chance to come out Enchanted %s"):format(math.floor(Upgrades.enchantChance(data.upgrades) * 100 + 0.5), ENCHANTED))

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
				end,
				recipe.glow
			)
		end
	end
end

function renderers.Display()
	local data = state.data
	local order = 0
	local total = 0
	for _, recipe in Recipes.List do
		for _, enchanted in { false, true } do
			local pile = if enchanted then data.enchanted else data.goods
			local amount = pile[recipe.id]
			if amount and amount > 0 then
				order += 1
				local price = Upgrades.sellPrice(recipe.sellPrice, data.upgrades, enchanted)
				total += price * amount
				local name = if enchanted then ("%s Enchanted %s"):format(ENCHANTED, recipe.name) else recipe.name
				Widgets.row(content, order, recipe.icon, ("%s  x%d"):format(name, amount), ("%d %s each"):format(price, CURRENCY), nil, false, nil, if enchanted then recipe.glow else nil)
			end
		end
	end
	if order == 0 then
		Widgets.label(content, "The shop window is empty. Bake something in the hearth first!", 16, { LayoutOrder = 1 })
	else
		note(999, "Tip: wishes at the wishing well pay more than the window does.")
	end
	Widgets.row(content, 1000, CURRENCY, "Sell everything", ("%d %s"):format(total, Constants.CurrencyName:lower()), "Sell", total > 0, function()
		request("SellAll")
	end)
end

function renderers.Wishes()
	local data = state.data
	heading(0, "Letters fluttering up from the well:")
	for i, wish in data.wishes do
		local customer = Customers.ById[wish.customerId]
		local recipe = Recipes.ById[wish.recipeId]
		if customer and recipe then
			local have = (data.goods[recipe.id] or 0) + (data.enchanted[recipe.id] or 0)
			local row = Widgets.row(
				content,
				i * 2 - 1,
				customer.icon,
				customer.name,
				("%d× %s %s  ·  have %d"):format(wish.amount, recipe.icon, recipe.name, have),
				("+%d %s"):format(wish.reward, CURRENCY),
				have >= wish.amount,
				function()
					request("GrantWish", i)
				end,
				Palette.Lavender
			)
			smallButton(row, "✕", true, 140, function()
				request("DeclineWish", i)
			end)
			note(i * 2, ('"...%s." %s, %s'):format(wish.reason, customer.name, customer.about))
		end
	end
	note(100, ("Wishes granted: %d. Granting wishes unlocks new spellbook pages."):format(data.stats.wishes or 0))
end

function renderers.Recipes()
	local data = state.data
	local wishes = data.stats.wishes or 0
	for i, recipe in Recipes.List do
		local learned = data.recipes[recipe.id] == true
		local enoughWishes = wishes >= recipe.wishesNeeded
		local subtitle
		if learned or enoughWishes then
			subtitle = ("%s  ·  sells for %d"):format(ingredientList(recipe.ingredients), recipe.sellPrice)
		else
			subtitle = ("🔒 Grant %d wishes to unlock  (%d/%d)"):format(recipe.wishesNeeded, wishes, recipe.wishesNeeded)
		end
		Widgets.row(
			content,
			i * 2 - 1,
			recipe.icon,
			recipe.name,
			subtitle,
			if learned then "Learned" else ("%d %s"):format(recipe.unlockPrice, CURRENCY),
			not learned and enoughWishes and data.coins >= recipe.unlockPrice,
			function()
				request("LearnRecipe", recipe.id)
			end,
			if learned then recipe.glow else nil
		)
		note(i * 2, recipe.flavor)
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
			upgrade.icon,
			("%s  (lv %d/%d)"):format(upgrade.name, level, upgrade.maxLevel),
			upgrade.description,
			if cost then ("%d %s"):format(cost, CURRENCY) else "Maxed",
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
	coinsLabel.Text = ("%s %d"):format(CURRENCY, state.data.coins)
	wishesLabel.Text = ("💌 %d"):format(state.data.stats.wishes or 0)
	if currentPanel then
		clearContent()
		renderers[currentPanel]()
	end
end

-- Construction -----------------------------------------------------------------

local function buildHud()
	local function pill(name: string, x: number, width: number): TextLabel
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.Size = UDim2.fromOffset(width, 48)
		frame.Position = UDim2.fromOffset(x, 16)
		frame.BackgroundColor3 = Palette.Butter
		Widgets.corner(frame, 24)
		Widgets.stroke(frame, Palette.Gilt, 2)
		frame.Parent = gui
		return Widgets.label(frame, "...", 24, {
			Size = UDim2.fromScale(1, 1),
			Font = Widgets.HeadingFont,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
	end
	coinsLabel = pill("Glimmer", 16, 150)
	wishesLabel = pill("Wishes", 174, 100)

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
		Widgets.stroke(b, Palette.Gilt, 2)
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
	panel.BackgroundColor3 = Palette.Parchment
	panel.Visible = false
	Widgets.corner(panel, 18)
	Widgets.stroke(panel, Palette.Gilt, 3)
	panel.Parent = gui

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 460)
	limit.Parent = panel

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BackgroundColor3 = Palette.Twilight
	Widgets.corner(header, 18)
	header.Parent = panel

	panelTitle = Widgets.label(header, "", 30, {
		Font = Widgets.TitleFont,
		TextColor3 = Palette.Starlight,
		Position = UDim2.fromOffset(20, 0),
		Size = UDim2.new(1, -80, 1, 0),
	})

	local close = Instance.new("TextButton")
	close.Text = "✕"
	close.Font = Widgets.HeadingFont
	close.TextSize = 22
	close.TextColor3 = Palette.Twilight
	close.BackgroundColor3 = Palette.Starlight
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
	content.ScrollBarImageColor3 = Palette.Gilt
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
		BackgroundColor3 = Palette.Twilight,
		BackgroundTransparency = 0.05,
		TextColor3 = Palette.Moonglow,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	})
	toastLabel.Position = UDim2.new(0.5, 0, 0, 72)
	toastLabel.Size = UDim2.fromOffset(420, 44)
	Widgets.corner(toastLabel, 12)
	Widgets.stroke(toastLabel, Palette.Gilt, 2)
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
			if currentPanel == "Oven" or currentPanel == "Garden" then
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
