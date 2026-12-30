--!strict
-- The neighborhood: every player gets their own identical cottage (a "plot").
-- When a player joins they get the first empty plot:
--  * they spawn inside it (Player.RespawnLocation = that cottage's SpawnLocation)
--  * their name goes on the sign over the door
--  * their own enchanted mixing pot and clay oven appear at the kitchen nook
--  * every station in the cottage is theirs: the "Owner" attribute on each station part
--    is set to their UserId (the server checks it, the client hides other prompts)
-- Empty plots have Owner = 0, so nobody can use them until someone moves in.
--
-- Everyone starts with the same things (Constants.StartingCoins/StartingIngredients,
-- one pot, one oven). If more players join than there are plots, the extra player
-- spawns in the first cottage as a visitor with no workstations.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local Palette = require(Shared:WaitForChild("Config"):WaitForChild("Palette"))
local Recipes = require(Shared:WaitForChild("Config"):WaitForChild("Recipes"))
local Upgrades = require(Shared:WaitForChild("Config"):WaitForChild("Upgrades"))
local Ingredients = require(Shared:WaitForChild("Config"):WaitForChild("Ingredients"))

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Village = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Village"))
local Equipment = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Equipment"))
local Crops = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Crops"))
local DecorModels = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Decor"))
local Showcase = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Showcase"))
local Characters = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Characters"))
local Workers = require(Shared:WaitForChild("Config"):WaitForChild("Workers"))

type Data = PlayerData.Data

-- One raised garden bed: its soil (the station), the plants drawn on it, and the
-- floating tag with the crop and time left.
type Bed = {
	soil: BasePart,
	prompt: ProximityPrompt?,
	tag: BillboardGui?,
	label: TextLabel?,
	growth: {track: Frame, fill: Frame}?,
	plants: Model?,
	key: string?, -- what's drawn now ("crop:stage", "empty", "locked"), to skip rebuilds
}

type Plot = {
	model: Model,
	spawn: SpawnLocation?,
	nook: CFrame,
	stations: { BasePart },
	signs: { TextLabel },
	owner: Player?,
	kit: Equipment.Kit?,
	items: { [string]: Model }, -- shop furniture and rooms, shown once bought
	locks: { [string]: Model }, -- locked doors in front of rooms not bought yet
	shownKey: string?, -- which items are currently shown, to skip needless work
	beds: { [number]: Bed },
	gardenPrompt: ProximityPrompt?,
	decorFolder: Folder?, -- decorations set out by the owner
	decorKey: string?,
	cases: { [number]: Model }, -- glass showcases (shown up to the owner's count)
	caseCount: number?,
	caseKeys: { [number]: string }, -- what each case shows now, to skip rebuilds
	workerFolder: Folder?, -- hired shop workers standing at their posts
	workerKey: string?,
}

local VACANT = 0
local EMPTY_SIGN = "An empty cottage"

local Plots = {}

local plots: { Plot } = {}
local plotOf: { [Player]: Plot } = {}

local function scan(model: Model): Plot
	local spawn: SpawnLocation? = nil
	local nook: CFrame? = nil
	local stations: { BasePart } = {}
	local signs: { TextLabel } = {}
	local items: { [string]: Model } = {}
	local locks: { [string]: Model } = {}
	local beds: { [number]: Bed } = {}
	local gardenPrompt: ProximityPrompt? = nil
	local cases: { [number]: Model } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Model") then
			local caseIndex = descendant:GetAttribute("ShowcaseIndex")
			if type(caseIndex) == "number" then
				cases[caseIndex] = descendant
			end
			local itemId = descendant:GetAttribute("ShopItem")
			local lockId = descendant:GetAttribute("LockFor")
			if type(itemId) == "string" then
				items[itemId] = descendant
			elseif type(lockId) == "string" then
				locks[lockId] = descendant
			end
		elseif descendant:IsA("SpawnLocation") then
			spawn = descendant
		elseif descendant:IsA("BasePart") then
			if descendant:GetAttribute("KitchenNook") ~= nil and not nook then
				-- Stand the kit on the floor under the marker.
				nook = descendant.CFrame - Vector3.new(0, descendant.Size.Y / 2, 0)
			end
			local station = descendant:GetAttribute("BakeryStation")
			if station ~= nil then
				table.insert(stations, descendant)
				if station == "Garden" then gardenPrompt = descendant:FindFirstChildWhichIsA("ProximityPrompt") end
			end
			local bedIndex = descendant:GetAttribute("GardenBed")
			if type(bedIndex) == "number" then
				local tag = descendant:FindFirstChild("GrowTag")
				beds[bedIndex] = {
					soil = descendant,
					prompt = descendant:FindFirstChildWhichIsA("ProximityPrompt"),
					tag = if tag and tag:IsA("BillboardGui") then tag else nil,
					label = if tag then tag:FindFirstChildWhichIsA("TextLabel") else nil,
					plants = nil,
					key = nil,
				}
			end
		elseif descendant:IsA("TextLabel") and descendant.Name == "OwnerName" then
			table.insert(signs, descendant)
		end
	end
	if not nook then
		-- No marker: put the kit a little in front of the spawn point.
		local base = if spawn then spawn.CFrame else model:GetPivot()
		nook = CFrame.lookAt((base * CFrame.new(-8, 0, 0)).Position, base.Position)
	end
	return {
		model = model,
		spawn = spawn,
		nook = nook :: CFrame,
		stations = stations,
		signs = signs,
		items = items,
		locks = locks,
		shownKey = nil,
		beds = beds,
		gardenPrompt = gardenPrompt,
		decorFolder = nil,
		decorKey = nil,
		cases = cases,
		caseCount = nil,
		caseKeys = {},
		workerFolder = nil,
		workerKey = nil,
		owner = nil,
		kit = nil,
	}
end

local function setOwner(plot: Plot, player: Player?)
	-- A guest may share a spawn but has no gate of their own. Publish the
	-- claimed gate's pose so the compass can work before the plot streams in.
	local previous = plot.owner
	if previous and previous ~= player then previous:SetAttribute("BakeryGate", nil) end
	plot.owner = player
	if player then
		local gate = plot.model:GetPivot() * CFrame.new(0, 4, Village.yardFenceZ(Constants.YardDepth))
		player:SetAttribute("BakeryGate", gate)
	end
	local id = if player then player.UserId else VACANT
	plot.model:SetAttribute("Owner", id)
	for _, station in plot.stations do
		station:SetAttribute("Owner", id)
	end
	for _, sign in plot.signs do
		sign.Text = if player then ("%s's Bakery"):format(player.DisplayName) else EMPTY_SIGN
	end
end

-- Shows or hides a whole model in place (parts, lights, effects, prompts) without
-- moving it, so prompts stay hooked up. Original values are kept in attributes.
local function setShown(model: Model, shown: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d:GetAttribute("BaseTransparency") == nil then
				d:SetAttribute("BaseTransparency", d.Transparency)
				d:SetAttribute("BaseCollide", d.CanCollide)
				d:SetAttribute("BaseQuery", d.CanQuery)
			end
			d.Transparency = if shown then d:GetAttribute("BaseTransparency") :: number else 1
			d.CanCollide = shown and d:GetAttribute("BaseCollide") == true
			d.CanQuery = shown and d:GetAttribute("BaseQuery") == true
			if d:GetAttribute("BakeryStation") ~= nil then
				d:SetAttribute("Hidden", not shown)
			end
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("LayerCollector") or d:IsA("ProximityPrompt") then
			(d :: any).Enabled = shown
		end
	end
end

local function showItems(plot: Plot, owned: { [string]: boolean })
	local keys = {}
	for id in plot.items do
		if owned[id] then
			table.insert(keys, id)
		end
	end
	table.sort(keys)
	local key = table.concat(keys, ",")
	if key == plot.shownKey then
		return
	end
	plot.shownKey = key
	for id, model in plot.items do
		setShown(model, owned[id] == true)
	end
	for id, model in plot.locks do
		setShown(model, owned[id] ~= true)
	end
end

local function clock(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return ("%d:%02d"):format(seconds // 60, seconds % 60)
end

-- Add a strip only on first planting. Reuse it across stages and crops.
local function growthStrip(label: TextLabel)
	local track = Instance.new("Frame")
	track.Name = "Growth"
	track.Position = UDim2.new(0, 14, 1, -9)
	track.Size = UDim2.new(1, -28, 0, 4)
	track.BorderSizePixel = 0
	track.BackgroundColor3 = Palette.Gingham
	track.Parent = label
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Palette.Leaf
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = track
	return {track = track, fill = fill}
end

-- Draws every garden bed from the owner's data (nil for an empty cottage): the
-- crop's plants at their growth stage, the floating tag, and what E does there.
local function showGarden(plot: Plot, data: Data?)
	local now = os.time()
	local bedCount = if data then Upgrades.gardenBedCount(data.upgrades) else 0
	local ripe, picked = false, false
	for index, bed in plot.beds do
		local growing = if data then data.garden[tostring(index)] else nil
		local crop = if growing then Ingredients.ById[growing.cropId] else nil
		local key, stage, left, progress = "empty", 0, 0, 0
		if not data then
			key = "vacant"
		elseif index > bedCount then
			key = "locked"
		elseif growing and crop then
			local total = Upgrades.growSeconds(crop.growSeconds :: number, data.upgrades, growing.duration)
			left = growing.readyAt - now
			progress = math.clamp(1 - left / total, 0, 1)
			stage = Crops.stageFor(progress)
			key = ("%s:%d"):format(crop.id, stage)
		end

		local wet = growing ~= nil and stage > 0 and growing.watered == true
		local changed = key ~= bed.key
		if changed or (stage > 0 and bed.soil:GetAttribute("Watered") ~= wet) then
			-- A queued Pick must not water a seed Fern just planted.
			-- Keep the pause on this bed through the empty-to-seed repaint.
			local harvested = bed.soil:GetAttribute("Ready") == true and stage < Crops.Stages
			local watered = wet and bed.soil:GetAttribute("Watered") == false
			if harvested then picked = true end
			if not data then
				bed.soil:SetAttribute("GardenActionAfter", nil)
			elseif harvested or watered then
				bed.soil:SetAttribute("GardenActionAfter", os.clock() + 0.7)
			end
			if changed then
				bed.key = key
				if bed.plants then
					bed.plants:Destroy()
					bed.plants = nil
				end
				if crop and stage > 0 then
					local soilTop = bed.soil.CFrame * CFrame.new(0, bed.soil.Size.Y / 2, 0)
					bed.plants = Crops.build(crop.id, stage, bed.soil, soilTop)
				end
			end
			bed.soil:SetAttribute("CropId", if crop and stage > 0 then crop.id else "")
			bed.soil:SetAttribute("Ready", stage >= Crops.Stages)
			bed.soil:SetAttribute("Locked", key == "locked")
			bed.soil:SetAttribute("Watered", if stage > 0 then wet else nil)
			bed.soil.Color = if key == "locked" then Color3.fromRGB(150, 128, 108)
				elseif wet then Color3.fromRGB(62, 44, 35) else Color3.fromRGB(96, 70, 52)
		end

		-- The tag and prompt text change every second while something grows.
		local tagText: string? = nil
		local action = "Plant a seed"
		if key == "locked" then
			local cost = if data then Upgrades.costFor("GardenBeds", data.upgrades.GardenBeds or 0) else nil
			tagText = if cost then ("🔒 Next · %d ✨"):format(cost) else "🔒 New Garden Bed"
			action = if cost then "See next bed" else "Locked"
		elseif crop and stage >= Crops.Stages then
			ripe = true
			tagText = ("%s ✓ Pick!"):format(crop.icon)
			action = "Pick " .. crop.name
		elseif crop then
			tagText = ("%s %s %s"):format(crop.icon, if wet then "🌱" else "💧", clock(left))
			action = if wet then "Check garden" else "Water " .. crop.name
		end
		if bed.tag then
			if stage > 0 and bed.label and not bed.growth then
				bed.growth = growthStrip(bed.label)
			end
			if bed.growth then
				bed.growth.track.Visible = stage > 0
				bed.growth.fill.Size = UDim2.fromScale(progress, 1)
			end
			if changed then bed.tag.Size = UDim2.fromOffset(120, if stage > 0 then 38 else 30) end
			bed.tag.Enabled = tagText ~= nil
		end
		if bed.label and tagText then
			bed.label.Text = tagText
		end
		if bed.prompt and bed.prompt.ActionText ~= action then
			bed.prompt.ActionText = action
		end
	end
	local sign = plot.gardenPrompt
	local action = if ripe then "Pick all ripe" else "Open garden"
	if sign then
		if not data or ripe then
			if sign:GetAttribute("GardenActionAfter") then sign:SetAttribute("GardenActionAfter", nil) end
		elseif picked then
			sign:SetAttribute("GardenActionAfter", os.clock() + 0.7)
		end
		if sign.ActionText ~= action then sign.ActionText = action end
	end
end

-- Shows the owner's glass showcases and the treats stocked in them. An empty cottage
-- shows just the first, empty case.
local function showCases(plot: Plot, data: Data?)
	local count = if data then Upgrades.showcaseCount(data.upgrades) else 1
	if count ~= plot.caseCount then
		plot.caseCount = count
		for index, model in plot.cases do
			setShown(model, index <= count)
		end
	end
	local slots = if data then Upgrades.showcaseSlots(data.upgrades) else 4
	local origin = plot.model:GetPivot()
	for index, model in plot.cases do
		local items: { [number]: Showcase.SlotItem } = {}
		-- A vacant or locked case has no linen. A newly claimed or purchased
		-- case needs a repaint even when both inventories are empty.
		local capacity = if data and index <= count then slots else 0
		local parts = { tostring(capacity) }
		local filled = 0
		if data and capacity > 0 then
			for slot = 1, slots do
				local item = data.showcase[("%d:%d"):format(index, slot)]
				if item then
					items[slot] = item
					if item.recipeId == "StrawberryTart" then
						table.insert(parts, data.tartStyle)
					elseif item.recipeId == "CountryBread" then
						table.insert(parts, data.breadStyle)
					end
					filled += 1
					table.insert(parts, ("%d=%s%s"):format(slot, item.recipeId, if item.enchanted then "*" else ""))
				end
			end
		end
		local key = table.concat(parts, ",")
		if plot.caseKeys[index] ~= key then
			plot.caseKeys[index] = key
			Showcase.fill(model, origin, index, items, capacity, if data then data.tartStyle else nil, if data then data.breadStyle else nil)
			local holder = model:FindFirstChild("CaseHitbox")
			if holder then
				-- A shopper can free a slot while a tap on View is in flight.
				-- Briefly keep the old, non-moving action on the server.
				local oldSlots = holder:GetAttribute("CaseSlots")
				if data and filled < slots and oldSlots and holder:GetAttribute("CaseFilled") == oldSlots then
					holder:SetAttribute("CaseViewUntil", os.clock() + 0.7)
				end
				holder:SetAttribute("CaseFilled", filled)
				holder:SetAttribute("CaseSlots", slots)
			end
			local label = model:FindFirstChild("CaseLabel", true)
			if label and label:IsA("TextLabel") then
				label.Text = ("Case %d • %d/%d"):format(index, filled, slots)
			end
		end
	end
end

-- Stands each hired shop worker at their post in the cottage.
local function showWorkers(plot: Plot, hired: { [string]: boolean })
	local ids = {}
	for _, worker in Workers.List do
		if hired[worker.id] then
			table.insert(ids, worker.id)
		end
	end
	local key = table.concat(ids, ",")
	if key == plot.workerKey then
		return
	end
	plot.workerKey = key
	if plot.workerFolder then
		plot.workerFolder:Destroy()
		plot.workerFolder = nil
	end
	if #ids == 0 then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Workers"
	local origin = plot.model:GetPivot()
	for _, id in ids do
		local worker = Workers.ById[id]
		local model = Characters.build(id, origin * CFrame.lookAt(worker.position, worker.position + worker.facing))
		model.Name = "Worker_" .. id
		local root = model.PrimaryPart
		if root then
			root:SetAttribute("Owner", plot.model:GetAttribute("Owner"))
			root:SetAttribute("HelperId", id)
		end
		-- Keep the Staff picture and name still while the lower line changes.
		local tag = Instance.new("BillboardGui")
		tag.Name = "WorkerTag"
		tag.Size = UDim2.fromOffset(148, 44)
		tag.StudsOffsetWorldSpace = Vector3.new(0, 4.8, 0)
		tag.MaxDistance = 32
		tag.LightInfluence = 0
		tag.Adornee = model.PrimaryPart
		local board = Instance.new("Frame")
		board.Name = "Sign"
		board.Size = UDim2.fromScale(1, 1)
		board.BackgroundColor3 = Palette.Chalkboard
		board.BorderSizePixel = 0
		board.Parent = tag
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = board
		local function line(name: string, text: string, x: number, y: number, width: number, height: number, size: number): TextLabel
			local label = Instance.new("TextLabel")
			label.Name = name
			label.Size = UDim2.fromOffset(width, height)
			label.Position = UDim2.fromOffset(x, y)
			label.BackgroundTransparency = 1
			label.Font = if name == "Job" then Enum.Font.SourceSans else Enum.Font.FredokaOne
			label.TextScaled = true
			label.TextColor3 = Palette.Chalk
			label.Text = text
			local fit = Instance.new("UITextSizeConstraint")
			fit.MinTextSize, fit.MaxTextSize = 11, size
			fit.Parent = label
			label.Parent = board
			return label
		end
		line("Job", worker.icon, 3, 4, 36, 36, 26)
		line("Helper", worker.name, 39, 2, 105, 20, 16)
		local role = if id == "Apprentice" then "Apprentice" else worker.role
		local label = line("Say", role, 39, 22, 105, 20, 14)
		label:SetAttribute("Default", role)
		tag.Parent = model
		model.Parent = folder
	end
	folder.Parent = plot.model
	plot.workerFolder = folder
end

-- A hired worker's tag shows what they just did for a few seconds.
function Plots.workerSays(player: Player, workerId: string, text: string)
	local plot = plotOf[player]
	local folder = plot and plot.workerFolder
	local model = folder and folder:FindFirstChild("Worker_" .. workerId)
	local tag = model and model:FindFirstChild("WorkerTag")
	local found = tag and tag:FindFirstChild("Say", true)
	if not found or not found:IsA("TextLabel") then
		return
	end
	local label = found :: TextLabel
	label.Text = text
	label.TextColor3 = Palette.Lantern
	local stamp = (label:GetAttribute("Stamp") or 0) + 1
	label:SetAttribute("Stamp", stamp)
	task.delay(4, function()
		if label.Parent and label:GetAttribute("Stamp") == stamp then
			label.Text = label:GetAttribute("Default") :: string
			label.TextColor3 = Palette.Chalk
		end
	end)
end

-- Stands the owner's chosen decorations on the cottage's decoration spots.
local function showDecor(plot: Plot, shown: { string })
	local key = table.concat(shown, ",")
	if key == plot.decorKey then
		return
	end
	plot.decorKey = key
	if plot.decorFolder then
		plot.decorFolder:Destroy()
		plot.decorFolder = nil
	end
	if #shown == 0 then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Decorations"
	local origin = plot.model:GetPivot()
	for i, id in shown do
		local spot = DecorModels.SpotPositions[i]
		if spot then
			-- Face the middle of the room.
			local base = origin * CFrame.lookAt(spot, Vector3.new(0, 0, 0))
			DecorModels.build(id, folder, base)
		end
	end
	folder.Parent = plot.model
	plot.decorFolder = folder
end

local function viewFor(data: Data): Equipment.View
	local now = os.time()
	local potState: Equipment.PotState = "Empty"
	local potColor: Color3? = nil
	local potName: string? = nil
	local potIcon: string? = nil
	local potLeft, added, needed = 0, 0, 0
	local recipeId = data.pot.recipeId
	local recipe = if recipeId then Recipes.ById[recipeId] else nil
	if recipe then
		potLeft = (data.pot.readyAt or 0) - now
		potState = if potLeft <= 0 then "Ready" else "Mixing"
		potColor = recipe.glow
		potIcon = recipe.icon
		potName = if (data.pot.batches or 1) > 1 then ("%d× %s"):format(data.pot.batches :: number, recipe.name) else recipe.name
	elseif data.pot.choice then
		local picked = Recipes.ById[data.pot.choice]
		if picked then
			potState = "Filling"
			potName, potIcon = picked.name, picked.icon
			local bowl = data.pot.added or {}
			for id, count in picked.ingredients do
				needed += count
				added += math.clamp(bowl[id] or 0, 0, count)
			end
		end
	end
	local ovenCount = Upgrades.ovenCount(data.upgrades)
	local baking, ready = 0, 0
	local ovenTimers: { Equipment.OvenTimer } = {}
	-- Identify only what a press can move. Time left, decorations and
	-- neighboring trays still baking should never interrupt a press.
	local ovenBatchKey = ""
	for slot = 1, ovenCount do
		local oven = data.ovens[tostring(slot)]
		if oven then
			local left = oven.readyAt - now
			if left <= 0 then
				ready += 1
				ovenBatchKey ..= ("%d:%s:%s|"):format(slot, oven.recipeId, tostring(oven.readyAt))
			else
				baking += 1
			end
			local baked = Recipes.ById[oven.recipeId]
			table.insert(ovenTimers, {
				icon = if baked then baked.icon else "🍞", left = left, slot = slot,
				recipeId = oven.recipeId,
				duration = if baked then Upgrades.bakeSeconds(baked.bakeSeconds, data.upgrades, oven.duration) else 1,
			})
		end
	end
	if ready == 0 and potState == "Ready" and baking < ovenCount then
		ovenBatchKey = ("%s:%s:%d"):format(recipeId or "", tostring(data.pot.readyAt), data.pot.batches or 1)
	end
	return {
		ovenBatchKey = ovenBatchKey,
		pot = potState,
		potColor = potColor,
		potName = potName,
		potIcon = potIcon,
		potLeft = potLeft,
		potBatches = data.pot.batches or 1,
		potAdded = added,
		potNeeded = needed,
		ovenTimers = ovenTimers,
		breadStyle = data.breadStyle,
		tartStyle = data.tartStyle,
		ovens = ovenCount,
		baking = baking,
		ready = ready,
	}
end

local function claim(player: Player)
	if plotOf[player] then
		return
	end
	local plot: Plot? = nil
	for _, candidate in plots do
		if not candidate.owner then
			plot = candidate
			break
		end
	end
	if not plot then
		warn(("[Plots] Every cottage is taken; %s is visiting. Set Max Players to %d."):format(player.Name, #plots))
		local first = plots[1] and plots[1].spawn
		if first then
			player.RespawnLocation = first
		end
		return
	end

	plotOf[player] = plot
	setOwner(plot, player)
	plot.kit = Equipment.build(plot.nook, player, plot.model)
	local data = PlayerData.get(player)
	if data and plot.kit then
		Equipment.update(plot.kit, viewFor(data))
	end
	local home = plot.spawn
	if home then
		player.RespawnLocation = home
	end
	-- If the character already loaded somewhere else, bring them home.
	if player.Character then
		task.defer(function()
			if player.Parent then
				player:LoadCharacter()
			end
		end)
	end
end

local function release(player: Player)
	local plot = plotOf[player]
	if not plot then
		return
	end
	plotOf[player] = nil
	if plot.kit then
		Equipment.destroy(plot.kit)
		plot.kit = nil
	end
	setOwner(plot, nil)
	showItems(plot, {})
	showGarden(plot, nil)
	showDecor(plot, {})
	showCases(plot, nil)
	showWorkers(plot, {})
end

-- Repaint a player's pot and oven from their latest data (called on every change).
function Plots.refresh(player: Player, data: Data)
	local plot = plotOf[player]
	if plot and plot.kit then
		Equipment.update(plot.kit, viewFor(data))
	end
	if plot then
		showItems(plot, data.owned)
		showGarden(plot, data)
		showDecor(plot, data.decor)
		showCases(plot, data)
		showWorkers(plot, data.workers)
	end
end

-- For a quick prompt, check its exact holder so a nearby second case or bed
-- cannot stand in for a distant one. Ignore hidden or detached stations.
function Plots.nearStation(player: Player, kinds: { [string]: boolean }, range: number, expected: BasePart?): boolean
	local plot = plotOf[player]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not plot or not root or not root:IsA("BasePart") then
		return false
	end
	local here = root.Position
	local function nearby(station: BasePart): boolean
		local kind = station:GetAttribute("BakeryStation")
		return (expected == nil or station == expected)
			and type(kind) == "string" and kinds[kind] == true
			and station:GetAttribute("Owner") == player.UserId
			and station:GetAttribute("Hidden") ~= true
			and station:IsDescendantOf(workspace)
			and (station.Position - here).Magnitude <= range
	end
	if kinds.Pot or kinds.Oven then
		local kit = plot.kit
		if not kit then return false end
		local pot, oven = kit.potPrompt.Parent, kit.ovenPrompt.Parent
		if pot and pot:IsA("BasePart") and oven and oven:IsA("BasePart") then
			local machine = Constants.closestMachine(root, pot, oven)
			return nearby(machine) and Constants.atWorktop(root, machine)
		end
		local single = pot or oven
		return single ~= nil and single:IsA("BasePart") and nearby(single) and Constants.atWorktop(root, single)
	end
	for _, station in plot.stations do
		if nearby(station) then return true end
	end
	return false
end

-- Every claimed plot's model, by owner (used by Services/Customers).
function Plots.owners(): { [Player]: Model }
	local result = {}
	for player, plot in plotOf do
		result[player] = plot.model
	end
	return result
end

function Plots.start(models: { Model })
	for _, model in models do
		local plot = scan(model)
		table.insert(plots, plot)
		setOwner(plot, nil)
		showItems(plot, {})
		showGarden(plot, nil)
		showCases(plot, nil)
	end

	Players.PlayerAdded:Connect(claim)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		task.spawn(claim, player)
	end

	-- Timers finish without any request, so repaint once a second.
	task.spawn(function()
		while true do
			task.wait(1)
			for player in plotOf do
				local data = PlayerData.get(player)
				if data then
					Plots.refresh(player, data)
				end
			end
		end
	end)
end

return Plots
