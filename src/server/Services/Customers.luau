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
local SPOTS = {
	Vector3.new(0, 0, 8),
	Vector3.new(-3.5, 0, 8),
	Vector3.new(3.5, 0, 8),
	Vector3.new(-7, 0, 9),
	Vector3.new(7, 0, 9),
	Vector3.new(-2, 0, 11.5),
	Vector3.new(2, 0, 11.5),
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

type State = {
	nextAt: number,
	customers: { Customer },
	reserved: { [string]: boolean }, -- showcase slots a customer is walking over to
}

local Customers = {}

local states: { [Player]: State } = {}
local notify: RemoteEvent? = nil
local folder: Folder
local rng = Random.new()

local function say(player: Player, message: string)
	if notify then
		notify:FireClient(player, message)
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

-- "+12 ✨" floats up over a customer when they pay (instead of a notification).
local function coinPop(customer: Customer, amount: number)
	local root = customer.model.PrimaryPart
	if not root then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "CoinPop"
	gui.Size = UDim2.fromOffset(90, 28)
	gui.StudsOffset = Vector3.new(0, 5.5, 0)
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
			gui.StudsOffset = Vector3.new(0, 5.5 + i * 0.12, 0)
			label.TextTransparency = math.max(0, (i - 8) / 7)
			label.TextStrokeTransparency = 0.3 + 0.7 * label.TextTransparency
		end
		gui:Destroy()
	end)
end

-- Pays the owner for one treat the customer already has in hand.
local function payFor(customer: Customer, data: Data, recipe: Recipes.Recipe, enchanted: boolean): string
	local bonus = if customer.vip then VIP_BONUS else CUSTOMER_BONUS
	local price = math.floor(Upgrades.sellPrice(recipe.sellPrice, data.upgrades, enchanted) * bonus + 0.5)
	local tip = math.floor(price * Shop.comfort(data.owned, data.decor) * 0.01 + 0.5)
	data.coins += price + tip
	data.stats.sold += 1
	data.stats.earned += price + tip
	PlayerData.changed(customer.player)
	coinPop(customer, price + tip)
	local tipText = if tip > 0 then (" (+%d tip)"):format(tip) else ""
	local who = if customer.vip then "VIP " .. customer.visitor.name else customer.visitor.name
	return ("%s %s paid %d %s%s for %s %s"):format(customer.visitor.icon, who, price, Constants.CurrencyIcon, tipText, recipe.icon, recipe.name)
end

-- Serving at the counter: the treat comes out of the shop window.
local function pay(customer: Customer): (boolean, string)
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
	elseif (data.enchanted[recipe.id] or 0) > 0 then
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

-- Holds a little copy of the treat in the customer's hands, welded to them.
local function carry(customer: Customer, recipeId: string)
	local root = customer.model.PrimaryPart :: BasePart
	local treat = TreatModels.build(recipeId, customer.model, root.CFrame * CFrame.new(0, -0.6, -1.1), 0.4)
	for _, d in treat:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.Massless = true
			d.CanCollide = false
			d.CanQuery = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = d
			weld.Parent = d
		end
	end
end

local function clearBubble(customer: Customer)
	local root = customer.model.PrimaryPart
	local old = root and root:FindFirstChild("Order")
	if old then
		old:Destroy()
	end
end

-- If the owner has treats out in a glass showcase, the customer walks over, picks one
-- (their favourite if it's there), then takes it to the counter and pays by itself.
-- Returns false if there was nothing to pick, so they order at the counter instead.
local function browseShowcases(customer: Customer, origin: CFrame, state: State): boolean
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
	state.reserved[key] = true

	walk(customer, { (origin * CFrame.new(Showcase.standPosition(caseIndex))).Position })
	if customer.gone then
		state.reserved[key] = nil
		return true
	end
	face(customer, (origin * CFrame.new(Showcase.Cases[caseIndex].position)).Position)
	local text, bar = bubble(customer)
	local track = bar.Parent
	if track and track:IsA("GuiObject") then
		track.Visible = false
	end
	local peek = data.showcase[key]
	local peekRecipe = if peek then Recipes.ById[peek.recipeId] else nil
	text.Text = ("%s %s\n%s"):format(customer.visitor.icon, customer.visitor.name, if peekRecipe then ("Ooh, %s %s!"):format(peekRecipe.icon, peekRecipe.name) else "Hmm, what looks good...")
	task.wait(1.8)
	state.reserved[key] = nil
	clearBubble(customer)

	-- Still there? (The owner may have taken it back meanwhile.)
	data = PlayerData.get(customer.player)
	local item = if data then data.showcase[key] else nil
	local recipe = if item then Recipes.ById[item.recipeId] else nil
	if not data or not item or not recipe or customer.gone then
		return false
	end
	data.showcase[key] = nil
	PlayerData.changed(customer.player)
	customer.recipeId = recipe.id
	carry(customer, recipe.id)

	-- Over to the counter to pay.
	walk(customer, { (origin * CFrame.new(SPOTS[customer.spot])).Position })
	if customer.gone then
		return true
	end
	face(customer, (origin * CFrame.new(0, 0, 0)).Position)
	payFor(customer, data, recipe, item.enchanted == true) -- the "+N" pop shows it, no notification
	customer.served = true
	local thanks = bubble(customer)
	local thanksTrack = thanks.Parent and thanks.Parent:FindFirstChildWhichIsA("Frame")
	if thanksTrack then
		thanksTrack.Visible = false
	end
	thanks.Text = ("💖 %s"):format(customer.visitor.thanks)
	task.wait(2.5)
	return true
end

local function visit(player: Player, plot: Model, state: State, spot: number)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local origin = plot:GetPivot()
	local visitor = Visitors.List[rng:NextInteger(1, #Visitors.List)]
	local recipeId = chooseOrder(data)
	local recipe = Recipes.ById[recipeId]
	local start = origin * CFrame.new(ENTRY[1])
	local model = Characters.build(visitor.id, CFrame.lookAt(start.Position, (origin * CFrame.new(ENTRY[2])).Position))
	model.Name = ("%s_%s"):format(visitor.id, player.Name)
	model.Parent = folder

	local vip = rng:NextNumber() < VIP_CHANCE
	local customer: Customer = { player = player, visitor = visitor, recipeId = recipeId, model = model, spot = spot, served = false, gone = false, vip = vip }
	if vip then
		Build.sparkleEmitter(model.PrimaryPart :: BasePart, Palette.Starlight, 6, "VipSparkle")
	end
	local patience = if vip then VIP_PATIENCE else PATIENCE
	table.insert(state.customers, customer)

	local route = {}
	for i = 2, #ENTRY do
		table.insert(route, (origin * CFrame.new(ENTRY[i])).Position)
	end
	walk(customer, route)
	if customer.gone then
		return
	end

	local function leave()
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
	local waited = 0
	local root = model.PrimaryPart :: BasePart
	while true do
		local text, bar = bubble(customer)
		text.Text = ("%s %s\n\"%s\" %s %s, please!"):format(visitor.icon, visitor.name, visitor.greeting, recipe.icon, recipe.name)
		root:SetAttribute("BakeryStation", "Customer")
		root:SetAttribute("Owner", player.UserId)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Serve " .. recipe.name
		prompt.ObjectText = visitor.name
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = root
		prompt.Triggered:Connect(function(who)
			if who ~= player or customer.served or customer.gone then
				return
			end
			local ok, message = pay(customer)
			if not ok then
				say(player, message) -- only say something when it didn't work
			end
			if ok then
				customer.served = true
			end
		end)
		-- Only VIPs get a notification (they're in a hurry); everyone else has their bubble.
		if vip and waited == 0 then
			say(player, ("⭐ VIP %s %s wants %s %s, quick!"):format(visitor.icon, visitor.name, recipe.icon, recipe.name))
		end

		local cashierTried = waited
		local spotted = false
		while not customer.served and not customer.gone and waited < patience do
			task.wait(0.5)
			waited += 0.5
			local latest = PlayerData.get(player)
			-- Something just went into a showcase? Go and get it.
			if latest and waited % 1 == 0 then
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
			-- A hired Cashier serves them after a moment, if the treat is in the shop window.
			if latest and latest.workers.Cashier and waited - cashierTried >= 3 then
				cashierTried = waited
				local ok = pay(customer)
				if ok then
					customer.served = true
					Plots.workerSays(player, "Cashier", "Served " .. visitor.name .. " 🛎️")
				end
			end
			bar.Size = UDim2.fromScale(1 - waited / patience, 1)
			bar.BackgroundColor3 = if waited > patience * 0.7 then Palette.RoseDeep else Palette.SageDark
		end
		if customer.gone then
			return
		end
		prompt:Destroy()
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

		text.Text = if customer.served then ("💖 %s"):format(visitor.thanks) else "😔 Maybe next time..."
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

function Customers.start(notifyEvent: RemoteEvent)
	notify = notifyEvent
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
					elseif now >= state.nextAt then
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
