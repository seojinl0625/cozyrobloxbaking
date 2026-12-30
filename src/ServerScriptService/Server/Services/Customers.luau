--!strict
-- Fairy-tale customers who visit each player's cottage on a timer.
--
-- Every so often (sooner with more Comfort, see Config/Shop) a visitor walks up the
-- lane, through the gate and in the front door, and stands at the shop counter with
-- an order in a speech bubble. The owner serves them with the "Serve" prompt if they
-- have that treat in their shop window (ordinary first, then Enchanted). Customers pay
-- a little more than the shop window does, plus a tip from Comfort. If nobody serves
-- them before their patience runs out, they leave without buying.
--
-- About one visitor in five is a VIP (a gold star over their order and a sparkle
-- trail): they won't wait as long, but they pay a lot more glimmer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Constants = require(Shared:WaitForChild("Constants"))
local Palette = require(Config:WaitForChild("Palette"))
local Recipes = require(Config:WaitForChild("Recipes"))
local Shop = require(Config:WaitForChild("Shop"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Visitors = require(Config:WaitForChild("Visitors"))
local Workers = require(Config:WaitForChild("Workers"))

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Carry = require(script.Parent:WaitForChild("Carry"))
local Plots = require(script.Parent:WaitForChild("Plots"))
local DayNight = require(script.Parent:WaitForChild("DayNight"))
local Characters = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Characters"))
local Build = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Build"))
local Showcase = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Showcase"))
local TreatModels = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("TreatModels"))

type Data = PlayerData.Data

local WALK_SPEED = 9
local PATIENCE = 110 -- seconds a regular customer waits at the counter
local VIP_PATIENCE = 40 -- VIPs are in a hurry...
local VIP_CHANCE = 0.2
local VIP_BONUS = 2.5 -- ...but pay much more than the shop window
local FIRST_VISIT = 12 -- seconds after joining
local CUSTOMER_BONUS = 1.25 -- customers pay more than the shop window

-- Where customers wait, in front of the counter (cottage-local).
-- Leave a full tray turning radius between the front row and the gingham.
local SPOTS = {
	Vector3.new(0, 0, 8.9),
	Vector3.new(-3.5, 0, 8.9),
	Vector3.new(3.5, 0, 8.9),
	Vector3.new(-7, 0, 9),
	Vector3.new(7, 0, 9),
	Vector3.new(-3.5, 0, 13.2),
	Vector3.new(3.5, 0, 13.2),
}
-- The way in: along the lane, through the gate, in the front door.
-- They come from the market side of the ring road (YardDepth + 10), in through the
-- front gate, up the stepping stones and in the front door.
local YARD = Constants.YardDepth
local ENTRY = { Vector3.new(0, 0, YARD + 10), Vector3.new(0, 0, YARD - 12), Vector3.new(0, 0, 30), Vector3.new(0, 0, 20) }

type Customer = {
	player: Player,
	visitor: Visitors.Visitor,
	recipeId: string,
	model: Model,
	spot: number,
	served: boolean,
	gone: boolean,
	vip: boolean,
}

type GoldOffer = {
	customer: Customer, source: ProximityPrompt, confirm: ProximityPrompt,
	character: Model?, count: number, expires: number,
}

type State = {
	gold: GoldOffer?,
	nextCounterTap: number?,
	serveAfter: number?,
	nextAt: number,
	customers: { Customer },
	reserved: { [string]: boolean }, -- showcase slots a customer is walking over to
}

local Customers = {}

local PIP: Visitors.Visitor = {
	id = "Pip", name = "Pip", icon = "🐻",
	greeting = "Hi, baker!", thanks = "My picnic is ready! Thank you!",
}

-- Give a new baker room to learn. A stocked case gets one friendly visitor
-- on the next daytime tick. Skipping still allows normal counter orders.
local function visitDue(data: Data, state: State, now: number): boolean
	if data.stats.sold == 0 then
		if #state.customers > 0 then return false end
		if next(data.showcase) then return true end
		if not data.tutorialDone then return false end
	end
	return now >= state.nextAt
end

local states: { [Player]: State } = {}
local notify: RemoteEvent? = nil
local orderGuide: RemoteEvent
local folder: Folder
local rng = Random.new()

local function say(player: Player, message: string, treatIcon: string?, saleAmount: number?)
	if notify then
		notify:FireClient(player, message, treatIcon, saleAmount)
	end
end

local function interval(data: Data): number
	local comfort = Shop.comfort(data.owned, data.decor)
	local seconds = rng:NextNumber(22, 34) / (1 + comfort * 0.04)
	if data.workers.Crier then
		seconds /= Workers.CrierBoost -- the Town Crier rings in more visitors
	end
	return seconds
end

local function chooseOrder(data: Data): string
	local known, inStock = {}, {}
	for _, recipe in Recipes.List do
		if data.recipes[recipe.id] then
			table.insert(known, recipe.id)
			if (data.goods[recipe.id] or 0) + (data.enchanted[recipe.id] or 0) > 0 then
				table.insert(inStock, recipe.id)
			end
		end
	end
	if #inStock > 0 and rng:NextNumber() < 0.65 then
		return inStock[rng:NextInteger(1, #inStock)]
	end
	return known[rng:NextInteger(1, #known)]
end

-- Walks the character's root through world-space points, bobbing a little.
local function walk(customer: Customer, points: { Vector3 })
	local root = customer.model.PrimaryPart :: BasePart
	local position = root.Position - Vector3.new(0, Characters.RootHeight, 0)
	local stride = 0
	for _, target in points do
		while not customer.gone do
			local delta = (target - position) * Vector3.new(1, 0, 1)
			local distance = delta.Magnitude
			if distance < 0.05 then
				break
			end
			local dt = RunService.Heartbeat:Wait()
			if customer.gone then return end
			local step = math.min(distance, WALK_SPEED * dt)
			position += delta.Unit * step
			stride += step
			local bob = math.abs(math.sin(stride * 1.4)) * 0.35
			root.CFrame = CFrame.lookAt(position, position + delta.Unit) * CFrame.new(0, Characters.RootHeight + bob, 0)
		end
	end
	root.CFrame = CFrame.new(position) * root.CFrame.Rotation * CFrame.new(0, Characters.RootHeight, 0)
end

local function face(customer: Customer, towards: Vector3)
	local root = customer.model.PrimaryPart :: BasePart
	local feet = root.Position - Vector3.new(0, Characters.RootHeight, 0)
	root.CFrame = CFrame.lookAt(feet, Vector3.new(towards.X, feet.Y, towards.Z)) * CFrame.new(0, Characters.RootHeight, 0)
end

local function bubble(customer: Customer): (TextLabel, Frame)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Order"
	-- The VIP tab and the owner's tracking star sit across the top edge.
	gui.ClipsDescendants = false
	gui.Size = UDim2.fromOffset(230, 70)
	gui.StudsOffset = Vector3.new(0, 4.6, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	gui.Parent = customer.model.PrimaryPart
	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Palette.Butter
	card.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.Gilt
	stroke.Thickness = if customer.vip then 4 else 2
	if customer.vip then
		card.BackgroundColor3 = Palette.Starlight
		local star = Instance.new("TextLabel")
		star.BackgroundColor3 = Palette.Gilt
		star.Size = UDim2.fromOffset(64, 22)
		star.Position = UDim2.new(0.5, -32, 0, -14)
		star.Font = Enum.Font.GothamBold
		star.TextSize = 14
		star.TextColor3 = Palette.Butter
		star.Text = "⭐ VIP"
		star.ZIndex = 2
		star.Parent = card
		local starCorner = Instance.new("UICorner")
		starCorner.CornerRadius = UDim.new(1, 0)
		starCorner.Parent = star
	end
	stroke.Parent = card
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(8, 4)
	text.Size = UDim2.new(1, -16, 1, -16)
	text.Font = Enum.Font.GothamMedium
	text.TextSize = 15
	text.TextWrapped = true
	text.TextColor3 = Palette.Ink
	text.Parent = card
	local barBack = Instance.new("Frame")
	barBack.BorderSizePixel = 0
	barBack.BackgroundColor3 = Palette.Parchment
	barBack.Position = UDim2.new(0, 10, 1, -10)
	barBack.Size = UDim2.new(1, -20, 0, 5)
	barBack.Parent = card
	local bar = Instance.new("Frame")
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = Palette.SageDark
	bar.Size = UDim2.fromScale(1, 1)
	bar.Parent = barBack
	return text, bar
end

-- Anchor to the order card, then rise in screen space. At every zoom
-- the bottom edge starts above the 35px half-card and 14px VIP tab.
local function coinPop(customer: Customer, amount: number)
	local root = customer.model.PrimaryPart
	if not root then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "CoinPop"
	gui.Size = UDim2.fromOffset(90, 28)
	gui.StudsOffset = Vector3.new(0, 4.6, 0)
	gui.SizeOffset = Vector2.new(0, 2.6)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 60
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 20
	label.TextColor3 = Palette.Butter
	label.TextStrokeColor3 = Palette.NightInk
	label.TextStrokeTransparency = 0.3
	label.Text = ("+%d %s"):format(amount, Constants.CurrencyIcon)
	label.Parent = gui
	gui.Parent = root
	task.spawn(function()
		for i = 1, 15 do
			task.wait(0.07)
			if customer.gone or not root.Parent or gui.Parent ~= root then break end
			gui.SizeOffset = Vector2.new(0, 2.6 + i / 14)
			label.TextTransparency = math.max(0, (i - 8) / 7)
			label.TextStrokeTransparency = 0.3 + 0.7 * label.TextTransparency
		end
		gui:Destroy()
	end)
end

-- A small wooden tray with handles back to both hands. Assemble it out
-- of view and weld everything once, so it follows the visitor's walk.
local function carry(customer: Customer, recipeId: string, style: string?, enchanted: boolean)
	local root = customer.model.PrimaryPart
	if not root or customer.gone then return end
	local tray = Instance.new("Model")
	tray.Name = "PicnicTray"
	tray.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local base = root.CFrame * CFrame.new(0, -0.65, -1.95)
	Build.part(tray, "Board", Vector3.new(2.72, 0.1, 1.34), base, Palette.Oak, Enum.Material.Wood)
	for _, side in {-1, 1} do
		Build.part(tray, "Grip", Vector3.new(0.15, 0.14, 1.52),
			root.CFrame * CFrame.new(side * 1.3, -0.65, -0.79), Palette.Walnut, Enum.Material.Wood)
	end
	Build.cylinder(tray, "Liner", 0.04, 1.22, base * CFrame.new(0, 0.07, 0),
		if enchanted then Palette.Starlight else Palette.Butter)
	TreatModels.build(recipeId, tray, base * CFrame.new(0, 0.09, 0), 0.45, style)
	for _, d in tray:GetDescendants() do
		if d:IsA("BasePart") then
			Build.ghost(d)
			d.Anchored = false
			d.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = d
			weld.Parent = d
		end
	end
	tray.Parent = customer.model
end

-- Both the counter and the case remove stock before calling this once.
local function payFor(customer: Customer, data: Data, recipe: Recipes.Recipe, enchanted: boolean): string
	local bonus = if customer.vip then VIP_BONUS else CUSTOMER_BONUS
	local price = math.floor(Upgrades.sellPrice(recipe.sellPrice, data.upgrades, enchanted) * bonus + 0.5)
	local tip = math.floor(price * Shop.comfort(data.owned, data.decor) * 0.01 + 0.5)
	local style = if recipe.id == "CountryBread" then data.breadStyle elseif recipe.id == "StrawberryTart" then data.tartStyle else nil
	customer.served = true
	local root = customer.model and customer.model.PrimaryPart
	if root then root:SetAttribute("CounterRound", nil) end
	data.coins += price + tip
	data.stats.sold += 1
	data.stats.earned += price + tip
	PlayerData.changed(customer.player)
	coinPop(customer, price + tip)
	-- The first sale has its own picnic receipt. Later payments share
	-- one short display next to the owner's balance, even off camera.
	local paid = price + tip
	say(customer.player, ("%s paid +%d %s"):format(customer.visitor.name, paid, Constants.CurrencyIcon),
		recipe.icon, if data.stats.sold == 1 then nil else paid)
	carry(customer, recipe.id, style, enchanted)
	local tipText = if tip > 0 then (" (+%d tip)"):format(tip) else ""
	local who = if customer.vip then "VIP " .. customer.visitor.name else customer.visitor.name
	return ("%s %s paid %d %s%s for %s %s"):format(customer.visitor.icon, who, price, Constants.CurrencyIcon, tipText, recipe.icon, recipe.name)
end

-- Serving at the counter: the treat comes out of the shop window.
local function pay(customer: Customer, allowGold: boolean?): (boolean, string)
	if customer.served or customer.gone then return false, "Order closed" end
	local data = PlayerData.get(customer.player)
	local recipe = Recipes.ById[customer.recipeId]
	if not data or not recipe then
		return false, "Your cottage is still loading"
	end
	local enchanted = false
	if (data.goods[recipe.id] or 0) > 0 then
		data.goods[recipe.id] -= 1
		if data.goods[recipe.id] <= 0 then
			data.goods[recipe.id] = nil
		end
	elseif allowGold and (data.enchanted[recipe.id] or 0) > 0 then
		enchanted = true
		data.enchanted[recipe.id] -= 1
		if data.enchanted[recipe.id] <= 0 then
			data.enchanted[recipe.id] = nil
		end
	else
		return false, ("You don't have a %s yet. Bake one, then serve!"):format(recipe.name)
	end
	return true, payFor(customer, data, recipe, enchanted)
end

local function clearBubble(customer: Customer)
	local root = customer.model.PrimaryPart
	local old = root and root:FindFirstChild("Order")
	if old then
		old:Destroy()
	end
end

-- The order and the walk-up control share one picture. Keep the long
-- recipe name on its own lines, clear of the VIP badge and patience bar.
local function showOrder(text: TextLabel, visitor: Visitors.Visitor, recipe: Recipes.Recipe, browsing: boolean?): TextLabel
	local picture = Instance.new("TextLabel")
	picture.Name = "OrderPicture"
	picture.BackgroundTransparency = 1
	picture.Position = UDim2.fromOffset(5, 11)
	picture.Size = UDim2.fromOffset(46, 44)
	picture.Font = Enum.Font.SourceSans
	picture.TextSize = 34
	picture.Text = recipe.icon
	picture.Parent = text.Parent
	text.Position = UDim2.fromOffset(51, 9)
	text.Size = UDim2.fromOffset(174, 49)
	text.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MinTextSize, fit.MaxTextSize = 12, 16
	fit.Parent = text
	text.Text = if browsing then ("%s likes\n%s!"):format(visitor.name, recipe.name)
		else ("%s\n1 %s, please!"):format(visitor.name, recipe.name)
	return picture
end

-- If the owner has treats out in a glass showcase, the customer walks over, picks one
-- (their favourite if it's there), pays, then walks to the counter to say thanks.
-- Returns false if there was nothing to pick, so they order at the counter instead.
local function browseShowcases(customer: Customer, origin: CFrame, state: State): boolean
	if customer.gone or customer.served then return true end
	local data = PlayerData.get(customer.player)
	if not data then
		return false
	end
	local favourite, anyKey = nil, nil
	local keys = {}
	for key, item in data.showcase do
		if not state.reserved[key] then
			table.insert(keys, key)
			if item.recipeId == customer.recipeId then
				favourite = key
			end
		end
	end
	if #keys == 0 then
		return false
	end
	anyKey = keys[rng:NextInteger(1, #keys)]
	local key = favourite or anyKey
	local caseIndex = tonumber(string.match(key, "^(%d+):"))
	if not caseIndex or not Showcase.Cases[caseIndex] then
		return false
	end
	-- Reserve the original plate. The baker can still take it back or
	-- give it away, even if another copy immediately fills the same slot.
	local plate = data.showcase[key]
	local recipe = if plate then Recipes.ById[plate.recipeId] else nil
	if not plate or not recipe then return false end
	state.reserved[key] = true

	walk(customer, { (origin * CFrame.new(Showcase.standPosition(caseIndex))).Position })
	data = PlayerData.get(customer.player)
	if customer.gone or customer.served or not data or data.showcase[key] ~= plate then
		state.reserved[key] = nil
		return customer.gone or customer.served
	end
	face(customer, (origin * CFrame.new(Showcase.Cases[caseIndex].position)).Position)
	local text, bar = bubble(customer)
	local track = bar.Parent
	if track and track:IsA("GuiObject") then
		track.Visible = false
	end
	showOrder(text, customer.visitor, recipe, true)
	task.wait(1.8)
	state.reserved[key] = nil
	if customer.gone or customer.served then return true end
	clearBubble(customer)

	data = PlayerData.get(customer.player)
	if not data or data.showcase[key] ~= plate then
		return false
	end
	-- Remove and pay together before any animation can yield or the owner can leave.
	data.showcase[key] = nil
	customer.recipeId = recipe.id
	payFor(customer, data, recipe, plate.enchanted == true)

	-- Over to the counter to thank the baker.
	walk(customer, { (origin * CFrame.new(SPOTS[customer.spot])).Position })
	if customer.gone then
		return true
	end
	face(customer, (origin * CFrame.new(0, 0, 0)).Position)
	local thanks = bubble(customer)
	local thanksTrack = thanks.Parent and thanks.Parent:FindFirstChildWhichIsA("Frame")
	if thanksTrack then
		thanksTrack.Visible = false
	end
	thanks.Text = ("💖 %s"):format(customer.visitor.thanks)
	task.wait(2.5)
	return true
end

local function orderStep(data: Data, id: string): string
	if (data.goods[id] or 0) > 0 then return "Serve" end
	if (data.enchanted[id] or 0) > 0 then return "Enchanted" end
	-- An occupied bowl must be poured before another recipe can start.
	if data.pot.recipeId then return "Oven" end
	for _, oven in data.ovens do
		if oven.recipeId == id then return "Oven" end
	end
	return "Pot"
end

local orderLabels: { [string]: string } = {
	Pot = "Find pot", Oven = "Find oven", Serve = "Serve 1", Enchanted = "Use gold?",
}

-- Only one counter guest can offer a gold sale at a time. Keep uses
-- the original key. The sale always requires a fresh, separate button.
local function closeGold(state: State, source: ProximityPrompt?)
	local offer = state.gold
	if not offer or (source and offer.source ~= source) then return end
	state.gold = nil
	offer.confirm:Destroy()
	if offer.source.Parent then offer.source.ActionText = orderLabels.Enchanted end
end

local function counterInReach(player: Player, root: BasePart, source: ProximityPrompt): boolean
	local character = player.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	return body ~= nil and body:IsA("BasePart") and (body.Position - root.Position).Magnitude <= source.MaxActivationDistance
		and source.Parent == root and root:GetAttribute("Owner") == player.UserId
		and root:GetAttribute("BakeryStation") == "Customer" and root:GetAttribute("CounterRound") ~= nil
		and root:GetAttribute("CounterRound") == source:GetAttribute("CounterRound")
end

local function validGold(offer: GoldOffer, data: Data?, state: State): boolean
	local customer = offer.customer
	local root = customer.model.PrimaryPart
	if not data or not root or customer.gone or customer.served or os.clock() >= offer.expires
		or offer.confirm.Parent ~= root or not counterInReach(customer.player, root, offer.source)
		or customer.player.Character ~= offer.character or customer.recipeId ~= offer.source:GetAttribute("OrderRecipe")
		or orderStep(data, customer.recipeId) ~= "Enchanted" or data.enchanted[customer.recipeId] ~= offer.count then
		return false
	end
	-- A newly stocked shelf cannot divert this guest during the walk.
	local _, waitingRoot = Carry.guestTurn(customer.player, data)
	if waitingRoot ~= root then
		for key in data.showcase do
			if not state.reserved[key] then return false end
		end
	end
	return true
end

local function offerGold(customer: Customer, state: State, source: ProximityPrompt, data: Data)
	local player, root = customer.player, customer.model.PrimaryPart
	if not root or not counterInReach(player, root, source) then return end
	local confirm = Instance.new("ProximityPrompt")
	confirm.Name = "GoldConfirm"
	confirm.ActionText = "Serve gold"
	confirm.ObjectText = source.ObjectText
	confirm.KeyboardKeyCode = Enum.KeyCode.F
	confirm.GamepadKeyCode = Enum.KeyCode.ButtonY
	confirm.HoldDuration = 0
	confirm.RequiresLineOfSight = false
	confirm.MaxActivationDistance = source.MaxActivationDistance
	for _, key in {"OrderStep", "OrderRecipe", "CounterRound", "CounterSpot", "TreatIcon"} do
		confirm:SetAttribute(key, source:GetAttribute(key))
	end
	local now = os.clock()
	local offer: GoldOffer = {customer = customer, source = source, confirm = confirm, character = player.Character,
		count = data.enchanted[customer.recipeId], expires = now + 12}
	state.gold = offer
	confirm.Triggered:Connect(function(who)
		if who ~= player or state.gold ~= offer then return end
		local latest = PlayerData.get(player)
		if not validGold(offer, latest, state) then closeGold(state, source) return end
		if os.clock() < now + 0.6 or os.clock() < (state.nextCounterTap or 0) then return end
		closeGold(state, source)
		state.nextCounterTap = os.clock() + 0.6
		local ok, message = pay(customer, true)
		if not ok then say(player, message) end
	end)
	source.ActionText = "Keep gold"
	confirm.Parent = root
end

-- Give each action its own prompt instance. A late Find tap can never
-- become a sale, and a plain sale can never silently take a gold treat.
local function makeOrderPrompt(customer: Customer, state: State, step: string, afterChange: boolean): ProximityPrompt
	local player, root = customer.player, customer.model.PrimaryPart :: BasePart
	local recipe = Recipes.ById[customer.recipeId]
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = orderLabels[step]
	prompt.ObjectText = customer.visitor.name
	prompt:SetAttribute("TreatIcon", recipe.icon)
	prompt:SetAttribute("OrderStep", step)
	prompt:SetAttribute("OrderRecipe", recipe.id)
	prompt:SetAttribute("CounterRound", root:GetAttribute("CounterRound"))
	prompt:SetAttribute("CounterSpot", customer.spot)
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	local sellAfter = if afterChange then os.clock() + 0.6 else 0
	prompt.Triggered:Connect(function(who)
		if who ~= player or customer.served or customer.gone or prompt.Parent ~= root then return end
		-- A second tap can land on the next guest when a sale clears the
		-- current button. This brief guard belongs to this bakery only.
		if os.clock() < (state.nextCounterTap or 0) then return end
		local latest = PlayerData.get(player)
		if not latest or orderStep(latest, customer.recipeId) ~= step then return end
		-- Find and Keep share their screen position with a possible next
		-- guest. Leave time to lift a finger before accepting a plain sale.
		if step ~= "Serve" then state.serveAfter = os.clock() + 0.6 end
		local keep = state.gold and state.gold.source == prompt
		closeGold(state, nil)
		if keep then return end
		if step == "Pot" or step == "Oven" then
			for key in latest.showcase do
				if not state.reserved[key] then
					say(player, "They’re checking the glass case!")
					return
				end
			end
			if not counterInReach(player, root, prompt) then return end
			Carry.trackGuest(player, root, customer.recipeId, Workers.FirstTurnSeconds)
			orderGuide:FireClient(player, "OrderGuide", step, prompt)
			return
		end
		if step == "Enchanted" then
			offerGold(customer, state, prompt, latest)
			return
		end
		if os.clock() < math.max(sellAfter, state.serveAfter or 0) then return end
		state.nextCounterTap = os.clock() + 0.6
		local ok, message = pay(customer)
		if not ok then say(player, message) end
	end)
	prompt.Parent = root
	return prompt
end

local function visit(player: Player, plot: Model, state: State, spot: number)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local origin = plot:GetPivot()
	local first = data.stats.sold == 0
	local visitor = if first then PIP else Visitors.List[rng:NextInteger(1, #Visitors.List)]
	local recipeId = chooseOrder(data)
	local recipe = Recipes.ById[recipeId]
	local start = origin * CFrame.new(ENTRY[1])
	local model = Characters.build(visitor.id, CFrame.lookAt(start.Position, (origin * CFrame.new(ENTRY[2])).Position))
	model.Name = ("%s_%s"):format(visitor.id, player.Name)
	model.Parent = folder

	local vip = not first and rng:NextNumber() < VIP_CHANCE
	local customer: Customer = { player = player, visitor = visitor, recipeId = recipeId, model = model, spot = spot, served = false, gone = false, vip = vip }
	if vip then
		Build.sparkleEmitter(model.PrimaryPart :: BasePart, Palette.Starlight, 6, "VipSparkle")
	end
	local patience = if vip then VIP_PATIENCE else PATIENCE
	table.insert(state.customers, customer)
	if data.workers and data.workers.Crier then
		Plots.workerSays(player, "Crier", "Guest here!")
	end
	-- Only the baker's HUD follows this visit. A skipped guide can bring
	-- Pip to the counter before the baker fills the case.
	if first then
		player:SetAttribute("PipVisit", model.Name)
		if next(data.showcase) then say(player, "🐻 Pip is coming for a treat!") end
	end

	local route = {}
	for i = 2, #ENTRY do
		table.insert(route, (origin * CFrame.new(ENTRY[i])).Position)
	end
	walk(customer, route)
	if customer.gone then
		return
	end

	local function stopTracking()
		if first and player:GetAttribute("PipVisit") == model.Name then
			player:SetAttribute("PipVisit", nil)
		end
	end

	local function leave()
		if customer.gone then return end
		stopTracking()
		local out = { (origin * CFrame.new(0, 0, 20)).Position, (origin * CFrame.new(0, 0, 30)).Position, (origin * CFrame.new(ENTRY[2])).Position, (origin * CFrame.new(ENTRY[1])).Position }
		walk(customer, out)
		customer.gone = true
		model:Destroy()
		local index = table.find(state.customers, customer)
		if index then
			table.remove(state.customers, index)
		end
	end

	-- First stop: the glass showcases, if anything is in them.
	if browseShowcases(customer, origin, state) then
		if not customer.gone then
			leave()
		end
		return
	end

	-- Nothing in the showcases: order at the counter instead.
	walk(customer, { (origin * CFrame.new(SPOTS[spot])).Position })
	if customer.gone then
		return
	end
	face(customer, (origin * CFrame.new(0, 0, 0)).Position)

	-- At the counter: show the order and a Serve prompt only the owner sees. While they
	-- wait, they keep an eye on the glass showcases: as soon as the owner sets a treat
	-- in one, they go and fetch it themselves and pay (no handing over needed).
	local waited, round = 0, 0
	local root = model.PrimaryPart :: BasePart
	while true do
		local text, bar = bubble(customer)
		local picture = showOrder(text, visitor, recipe)
		-- A prompt can change while the same customer waits. Returning
		-- from an unsuccessful trip to a case starts a different turn.
		round += 1
		root:SetAttribute("CounterRound", round)
		root:SetAttribute("BakeryStation", "Customer")
		root:SetAttribute("Owner", player.UserId)
		local step = orderStep(data, recipeId)
		local prompt = makeOrderPrompt(customer, state, step, false)
		-- Only VIPs get a notification (they're in a hurry); everyone else has their bubble.
		if vip and waited == 0 then
			say(player, ("⭐ VIP %s %s wants %s %s, quick!"):format(visitor.icon, visitor.name, recipe.icon, recipe.name))
		end

		local cashierAfter = waited + 3
		local firstTurnUntil = waited + Workers.FirstTurnSeconds
		local spotted = false
		local walkLeft = 0
		while not customer.served and not customer.gone and (waited < patience or walkLeft > 0) do
			task.wait(0.5)
			-- A manual serve can finish during the wait, before a cashier gets a turn.
			if customer.served or customer.gone then break end
			waited += 0.5
			local latest = PlayerData.get(player)
			local offer = state.gold
			if offer and offer.source == prompt and not validGold(offer, latest, state) then closeGold(state, prompt) end
			-- While the baker walks back, this guest waits at the counter.
			-- Other guests can still browse or buy spare copies.
			local reservedId, waitingRoot, remaining = nil, nil, 0
			if latest then reservedId, waitingRoot, remaining = Carry.guestTurn(player, latest) end
			-- Use the existing collection deadline, never a new timer on
			-- arrival. Bound the whole visit even if a new trip replaces it.
			walkLeft = if waitingRoot == root then math.min(remaining, patience + Workers.FirstTurnSeconds - waited) else 0
			if waited > patience and walkLeft <= 0 then break end
			if latest and waitingRoot ~= root and waited % 1 == 0 then
				for key in latest.showcase do
					if not state.reserved[key] then
						spotted = true
						break
					end
				end
				if spotted then
					break
				end
			end
			if latest then
				local nextStep = orderStep(latest, recipeId)
				if nextStep ~= step then
					prompt:Destroy()
					step = nextStep
					if step == "Serve" then firstTurnUntil = waited + Workers.FirstTurnSeconds end
					prompt = makeOrderPrompt(customer, state, step, true)
				end
			end
			-- A fresh Serve prompt gives a nearby baker the first turn.
			-- Bramble can sell spare copies, never the one in the baker's hand.
			if latest and waitingRoot ~= root and latest.workers.Cashier and step == "Serve" and waited >= cashierAfter
				and (waited >= firstTurnUntil or not counterInReach(player, root, prompt)) then
				local held, gold = Carry.held(player)
				local keep = if reservedId == recipeId or (held == recipeId and not gold) then 1 else 0
				keep = math.max(keep, Carry.returnCount(player, recipeId))
				if (latest.goods[recipeId] or 0) > keep then
					cashierAfter = waited + 3
					if pay(customer) then
						state.nextCounterTap = os.clock() + 0.7
						Plots.workerSays(player, "Cashier", "Served " .. recipe.icon)
					end
				end
			end
			if walkLeft > patience - waited then
				bar.Size = UDim2.fromScale(walkLeft / Workers.FirstTurnSeconds, 1)
				bar.BackgroundColor3 = Palette.Gilt
			else
				bar.Size = UDim2.fromScale(1 - waited / patience, 1)
				bar.BackgroundColor3 = if waited > patience * 0.7 then Palette.RoseDeep else Palette.SageDark
			end
		end
		if customer.gone then
			return
		end
		closeGold(state, prompt)
		prompt:Destroy()
		root:SetAttribute("CounterRound", nil)
		root:SetAttribute("BakeryStation", nil)

		if spotted and not customer.served then
			clearBubble(customer)
			if browseShowcases(customer, origin, state) then
				if not customer.gone then
					leave()
				end
				return
			end
			if customer.gone then
				return
			end
			-- Someone else got there first: back to the counter to keep waiting.
			walk(customer, { (origin * CFrame.new(SPOTS[spot])).Position })
			if customer.gone then
				return
			end
			face(customer, (origin * CFrame.new(0, 0, 0)).Position)
			clearBubble(customer)
			continue
		end

		picture:Destroy()
		text.Position = UDim2.fromOffset(8, 9)
		text.Size = UDim2.fromOffset(214, 49)
		-- During the goodbye there are no more shelf checks. Stocking a
		-- loaf now must wait for a new visit, even if Pip is still visible.
		if not customer.served then stopTracking() end
		text.Text = if customer.served then ("💖 %s"):format(visitor.thanks)
			elseif first then "🐻 See you soon!" else "😔 Maybe next time..."
		local track = bar.Parent
		if track and track:IsA("GuiObject") then
			track.Visible = false
		end
		task.wait(2.5)
		break
	end

	-- Leave the way they came.
	leave()
end

local function freeSpot(state: State, seats: number): number?
	for spot = 1, math.min(seats, #SPOTS) do
		local taken = false
		for _, customer in state.customers do
			if customer.spot == spot then
				taken = true
				break
			end
		end
		if not taken then
			return spot
		end
	end
	return nil
end

local function clear(player: Player)
	player:SetAttribute("PipVisit", nil)
	local state = states[player]
	if not state then
		return
	end
	for _, customer in state.customers do
		customer.gone = true
		customer.model:Destroy()
	end
	states[player] = nil
end

function Customers.justServed(player: Player): boolean
	local state = states[player]
	return state ~= nil and os.clock() < (state.nextCounterTap or 0)
end

function Customers.start(notifyEvent: RemoteEvent, openPanel: RemoteEvent)
	notify = notifyEvent
	orderGuide = openPanel
	folder = Instance.new("Folder")
	folder.Name = "Customers"
	folder.Parent = Workspace
	Players.PlayerRemoving:Connect(clear)

	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for player, plot in Plots.owners() do
				local data = PlayerData.get(player)
				if data then
					local state = states[player]
					if not state then
						state = { nextAt = now + FIRST_VISIT, customers = {}, reserved = {} }
						states[player] = state
					end
					if DayNight.isNight() then
						-- The shop is closed: the first visitor comes a little after sunrise.
						state.nextAt = math.max(state.nextAt, now + 8)
					elseif visitDue(data, state, now) then
						state.nextAt = now + interval(data)
						local spot = freeSpot(state, Shop.seats(data.owned))
						if spot then
							task.spawn(visit, player, plot, state, spot)
						end
					end
				end
			end
		end
	end)
end

return Customers
