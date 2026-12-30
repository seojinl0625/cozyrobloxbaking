--!strict
-- Each player's own kitchen: an enchanted mixing pot on a little counter and a clay
-- oven beside it, built at a kitchen nook. The server repaints them as the player's
-- bakery changes (batter glowing in the pot, fire in the oven).
--
-- Layout is relative to the nook's CFrame: origin on the floor against the wall,
-- LookVector pointing into the room, RightVector running along the wall.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))
local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))

local TreatModels = require(script.Parent:WaitForChild("TreatModels"))
local Build = require(script.Parent:WaitForChild("Build"))

local part, ball, cylinder, light, ghost = Build.part, Build.ball, Build.cylinder, Build.light, Build.ghost

export type PotState = "Empty" | "Filling" | "Mixing" | "Ready"

export type OvenTimer = {
	recipeId: string,
	duration: number,
	slot: number,
	icon: string,
	left: number, -- seconds until done; 0 or less means ready
}

export type View = {
	pot: PotState,
	ovenBatchKey: string,
	potColor: Color3?, -- glow of the batter in the pot
	potName: string?, -- the treat being mixed
	potIcon: string?,
	potLeft: number, -- seconds of mixing left
	potBatches: number,
	potAdded: number,
	potNeeded: number,
	tartStyle: string?,
	breadStyle: string?,
	ovenTimers: { OvenTimer }, -- one per busy oven
	ovens: number, -- how many ovens the player owns
	baking: number,
	ready: number,
}

type Batter = {
	mound: BasePart,
	folds: { BasePart },
	oven: { BasePart },
}

export type Kit = {
	batter: Batter,
	model: Model,
	liquid: BasePart,
	spoon: Model,
	liquidLight: PointLight,
	swirl: ParticleEmitter,
	fire: BasePart,
	fireLight: PointLight,
	smoke: ParticleEmitter,
	readyGlow: ParticleEmitter,
	status: TextLabel,
	potPrompt: ProximityPrompt,
	ovenPrompt: ProximityPrompt,
	ovenBatchKey: string,
	potTimer: Timer,
	ovenTimer: Timer,
	peel: CFrame,
	bakeKey: string?,
	bakeModel: Model?,
}

-- A small floating card above the pot or oven with a countdown, visible to anyone
-- nearby, so you can glance at it after closing the menu or walking away.
export type Timer = {
	gui: BillboardGui,
	title: TextLabel,
	time: TextLabel,
	picture: TextLabel?,
	fill: Frame,
}

local EMPTY_BATTER = Color3.fromRGB(240, 226, 200)

local Equipment = {}

-- A little flared willow basket with a bent wood handle on the counter.
local function eggBasket(model: Model, base: CFrame)
	for band = 0, 4 do
		local color = if band % 2 == 0 then Palette.Honey else Palette.Oak
		ghost(cylinder(model, "WillowBand", 0.09, 0.82 + band * 0.065,
			base * CFrame.new(0, 0.045 + band * 0.09, 0), color, Enum.Material.Wood))
	end
	local last = (base * CFrame.new(0.49, 0.39, 0)).Position
	for i = 1, 8 do
		local angle = i * math.pi / 8
		local point = (base * CFrame.new(0.49 * math.cos(angle), 0.39 + 0.64 * math.sin(angle), 0)).Position
		Build.strand(model, "WillowHandle", last, point, 0.065, Palette.Walnut, Enum.Material.Wood)
		last = point
	end
	for i, shell in {Palette.Butter, Palette.Dough, Palette.Cream} do
		local angle = (i - 1) * math.pi * 2 / 3 - math.pi / 2
		ghost(ball(model, "FarmEgg", Vector3.new(0.36, 0.5, 0.36),
			base * CFrame.new(0.25 * math.cos(angle), 0.49, 0.25 * math.sin(angle)), shell))
	end
end

-- The spoon already rotates locally. A few folds trail the scoop without
-- adding a second animation or moving parts across the network.
local function buildBatter(model: Model, spoon: Model, centre: CFrame): Batter
	local surface = centre * CFrame.new(0, 1.31, 0)
	local mound = ghost(ball(model, "BatterMound", Vector3.new(1.56, 0.2, 1.56), surface, Palette.Dough))
	mound.Transparency = 1
	local folds: { BasePart } = {}
	for i = 1, 3 do
		local arc = surface * CFrame.Angles(0, -0.64 * i, 0) * CFrame.new(0.49, 0.06, 0)
		local fold = ghost(ball(spoon, "BatterFold", Vector3.new(0.31, 0.35 - i * 0.05, 0.49),
			arc * CFrame.Angles(0, 0.28, 0), Palette.Butter))
		fold.Transparency = 1
		table.insert(folds, fold)
	end

	-- A tiny clay oven on the front is visible even from below the rim.
	local face = centre * CFrame.new(0, 0.04, -1.44)
	local oven = {
		ghost(ball(model, "OvenBadge", Vector3.new(1.1, 0.95, 0.2), face, Palette.ClayLight)),
		ghost(ball(model, "BadgeMouth", Vector3.new(0.72, 0.62, 0.14), face * CFrame.new(0, -0.07, -0.08), Palette.NightInk)),
		ghost(ball(model, "BadgeEmber", Vector3.new(0.39, 0.36, 0.1), face * CFrame.new(0, -0.14, -0.15), Palette.Ember, Enum.Material.Neon)),
	}
	for _, piece in oven do piece.Transparency = 1 end
	return { mound = mound, folds = folds, oven = oven }
end

local function showBatter(batter: Batter, view: View, tint: Color3)
	local mixing, ready = view.pot == "Mixing", view.pot == "Ready"
	local filling = view.pot == "Filling" and view.potAdded > 0
	local mound = batter.mound
	mound.Transparency = if filling or mixing or ready then 0 else 1
	if filling or mixing or ready then
		local height = if filling then 0.12 + 0.22 * view.potAdded / math.max(1, view.potNeeded)
			elseif ready then 0.82 elseif view.potLeft <= Constants.MixSeconds / 2 then 0.48 else 0.2
		mound.Size = Vector3.new(1.56, height, 1.56)
		mound.Color = if filling then Palette.Cream else Palette.Dough:Lerp(tint, 0.55)
	end
	for _, fold in batter.folds do fold.Transparency = if mixing then 0 else 1 end
	for _, piece in batter.oven do piece.Transparency = if ready then 0 else 1 end
end

local function buildPot(model: Model, at: CFrame, ownerId: number): (BasePart, PointLight, ParticleEmitter, ProximityPrompt, Model, Batter)
	-- Counter with a gingham skirt.
	part(model, "NookCounter", Vector3.new(4.4, 3.4, 3.2), at * CFrame.new(-2.6, 1.7, -1.7), Palette.Sage, Enum.Material.Wood)
	part(model, "NookCounterTop", Vector3.new(4.8, 0.4, 3.6), at * CFrame.new(-2.6, 3.6, -1.7), Palette.Oak, Enum.Material.Wood)
	part(model, "NookSkirt", Vector3.new(4.4, 2.6, 0.1), at * CFrame.new(-2.6, 1.5, -3.36), Palette.Gingham, Enum.Material.Fabric)

	eggBasket(model, at * CFrame.new(-4.39, 3.8, -2.76) * CFrame.Angles(0, 0.24, 0))

	-- The pot: a round-bellied glazed pot with a gilt band, on three little feet.
	local centre = at * CFrame.new(-2.6, 5.1, -1.7)
	for i = 1, 3 do
		local angle = i * math.pi * 2 / 3
		ball(model, "PotFoot", Vector3.new(0.5, 0.5, 0.5), centre * CFrame.new(math.cos(angle) * 0.8, -1.1, math.sin(angle) * 0.8), Palette.Gilt, Enum.Material.SmoothPlastic)
	end
	local belly = ball(model, "MixingPot", Vector3.new(2.8, 2.3, 2.8), centre, Palette.SageDark, Enum.Material.SmoothPlastic)
	cylinder(model, "PotBand", 0.3, 2.85, centre * CFrame.new(0, 0.1, 0), Palette.Gilt, Enum.Material.SmoothPlastic)
	cylinder(model, "PotRim", 0.45, 2.1, centre * CFrame.new(0, 1.05, 0), Palette.Gilt, Enum.Material.SmoothPlastic)
	local liquid = cylinder(model, "Batter", 0.12, 1.75, centre * CFrame.new(0, 1.25, 0), EMPTY_BATTER, Enum.Material.SmoothPlastic)
	ghost(liquid)
	local liquidLight = light(liquid, EMPTY_BATTER, 10, 1.2)
	liquidLight.Enabled = false

	-- The pivot stays on the batter surface. Only clients rotate the spoon.
	local spoon = Instance.new("Model")
	spoon.Name = "MixingSpoon"
	spoon.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local surface = centre * CFrame.new(0, 1.31, 0)
	local head = surface * CFrame.new(0.43, 0.04, 0) * CFrame.Angles(0, 0, -0.4)
	ghost(ball(spoon, "Scoop", Vector3.new(0.2, 0.62, 0.4), head, Palette.Oak, Enum.Material.Wood))
	local shaft = head * CFrame.new(0, 0.98, 0)
	ghost(cylinder(spoon, "Handle", 1.62, 0.16, shaft, Palette.Oak, Enum.Material.Wood))
	ghost(cylinder(spoon, "Band", 0.09, 0.18, head * CFrame.new(0, 1.63, 0), Palette.Walnut, Enum.Material.Wood))
	ghost(ball(spoon, "Knob", Vector3.new(0.2, 0.24, 0.2), head * CFrame.new(0, 1.78, 0), Palette.Oak, Enum.Material.Wood))
	spoon:SetAttribute("StirOrigin", surface)
	local batter = buildBatter(model, spoon, centre)
	spoon.WorldPivot = surface
	spoon.Parent = model

	-- Little stars that hover around the pot: it's enchanted, after all.
	for i = 1, 3 do
		local angle = i * 2.2
		local star = ball(model, "PotStar", Vector3.new(0.25, 0.25, 0.25), centre * CFrame.new(math.cos(angle) * 1.9, 1.6 + i * 0.35, math.sin(angle) * 1.9), Palette.Starlight, Enum.Material.Neon)
		ghost(star)
	end

	local swirl = Build.sparkleEmitter(liquid, Palette.Moonglow, 0, "Swirl")
	swirl.Speed = NumberRange.new(0.5, 1.5)
	swirl.SpreadAngle = Vector2.new(25, 25)
	swirl.EmissionDirection = Enum.NormalId.Right -- the cylinder's axis points up
	swirl.RotSpeed = NumberRange.new(-120, 120)

	local prompt = Build.station(belly, "Pot", "Mix batter", Palette.Moonglow, "Enchanted Mixing Pot")
	prompt.MaxActivationDistance = 9
	Build.quickKey(prompt)
	belly:SetAttribute("Owner", ownerId)
	return liquid, liquidLight, swirl, prompt, spoon, batter
end

-- Rest the peel on the hearth with its grip pointing into the room.
-- Its frame is the top face, where the bottom of the dough sits.
local function buildPeel(model: Model, base: CFrame): CFrame
	ghost(part(model, "BakingStone", Vector3.new(2.85, 0.18, 1.96),
		base * CFrame.new(0, 1.66, -2.65), Palette.Stone, Enum.Material.Slate))
	local surface = base * CFrame.new(0, 1.85, -3.08)
	ghost(part(model, "PeelBlade", Vector3.new(1.62, 0.10, 1.58),
		surface * CFrame.new(0, -0.05, 0), Palette.Oak, Enum.Material.Wood))
	ghost(Build.log(model, "PeelGrip", 1.14, 0.16,
		surface * CFrame.new(0, -0.05, -1.28) * CFrame.Angles(0, math.pi/2, 0), Palette.Walnut))
	ghost(part(model, "BrassCollar", Vector3.new(0.28, 0.13, 0.36),
		surface * CFrame.new(0, -0.04, -0.82), Palette.Gilt, Enum.Material.Metal))
	for _, side in {-1, 1} do
		ghost(cylinder(model, "Rivet", 0.025, 0.055,
			surface * CFrame.new(side * 0.085, 0.03, -0.72), Palette.Walnut, Enum.Material.Metal))
	end
	return surface
end

-- Small, flour-dusted shapes until the finished recipe goes on the peel.
local function dough(parent: Model, at: CFrame, id: string, risen: boolean, style: string?)
	local color = if risen then Palette.GoldenCrust else Palette.Dough
	if id == "CountryBread" then
		local h = if risen then 0.49 else 0.29
		ghost(ball(parent, "Loaf", Vector3.new(1.06, h, 0.67), at * CFrame.new(0, h/2, 0), color))
		TreatModels.loafMarks(style, h, function(x, y, z, length, width, tilt)
			ghost(ball(parent, "Score", Vector3.new(length*0.44, 0.055, width*0.44),
				at * CFrame.new(x/2, (h+y)/2-0.012, z/2) * tilt, Palette.Cream))
		end)
	elseif id == "RedBeanMochi" then
		TreatModels.mochiBoard(parent, at, 0.5, if risen then 2 else 0)
	elseif id == "Conchas" then
		TreatModels.conchas(parent, at, 0.5, if risen then 2 else 1)
	elseif id == "Macarons" then
		local h = if risen then 0.27 else 0.15
		for i = -1, 1 do
			ghost(ball(parent, "Round", Vector3.new(0.45, h, 0.45),
				at * CFrame.new(i * 0.28, h/2, if i == 0 then 0.23 else -0.18), color))
		end
	elseif id == "Baklava" then
		TreatModels.baklava(parent, at, 0.5, if risen then 2 else 1)
	elseif id == "Melonpan" then
		local h = if risen then 0.45 else 0.26
		ghost(ball(parent, "Bun", Vector3.new(0.92, h, 0.92), at * CFrame.new(0, h/2, 0), color))
	else
		local h = if id == "MatchaShortcake" then 0.31 elseif id == "PawprintCookie" then 0.09 else 0.17
		if not risen then h *= 0.65 end
		ghost(cylinder(parent, "PastryBase", h, 0.97, at * CFrame.new(0, h/2, 0),
			if id == "MatchaShortcake" then Palette.Sage else color))
	end
end

-- A pop-up check mark beside the board lets players see readiness without
-- reading the clock or relying on the change in crust color.
local function readyFlag(parent: Model, surface: CFrame)
	local at = surface * CFrame.new(-1.06, 0.8, 0)
	ghost(cylinder(parent, "FlagPost", 0.9, 0.065, at * CFrame.new(0, -0.45, 0), Palette.Gilt, Enum.Material.Metal))
	ghost(part(parent, "ReadyFlag", Vector3.new(0.64, 0.52, 0.07), at, Palette.Leaf, Enum.Material.Wood))
	ghost(part(parent, "Tick", Vector3.new(0.19, 0.065, 0.04),
		at * CFrame.new(0.135, -0.064, -0.04) * CFrame.Angles(0, 0, 0.78), Palette.Butter))
	ghost(part(parent, "Tick", Vector3.new(0.38, 0.065, 0.04),
		at * CFrame.new(-0.066, 0, -0.04) * CFrame.Angles(0, 0, -0.78), Palette.Butter))
end

local function showBake(kit: Kit, timer: OvenTimer?, view: View)
	local stage, key = 0, nil
	local pattern = ""
	if timer and TreatModels.has(timer.recipeId) then
		stage = if timer.left <= 0 then 3 elseif timer.left <= timer.duration / 2 then 2 else 1
		if timer.recipeId == "CountryBread" then
			pattern = view.breadStyle or "Classic"
		elseif stage == 3 and timer.recipeId == "StrawberryTart" then
			pattern = view.tartStyle or "Ring"
		end
		key = timer.recipeId .. "/" .. tostring(stage) .. "/" .. pattern
	end
	if kit.bakeKey == key then return end
	if kit.bakeModel then kit.bakeModel:Destroy() end
	kit.bakeKey, kit.bakeModel = key, nil
	if not timer or not key then return end
	local model = Instance.new("Model")
	model.Name = "HearthBake"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	-- Keep asymmetric cuts facing the same way as the dough rises.
	local at = kit.peel * CFrame.Angles(0, math.pi, 0)
	if stage == 3 then
		TreatModels.build(timer.recipeId, model, at, 0.5, pattern)
		readyFlag(model, kit.peel)
	else
		dough(model, at, timer.recipeId, stage == 2, pattern)
	end
	model.Parent = kit.model
	kit.bakeModel = model
end

local function buildOven(model: Model, at: CFrame, ownerId: number): (BasePart, PointLight, ParticleEmitter, ParticleEmitter, ProximityPrompt, CFrame)
	local base = at * CFrame.new(2.6, 0, -2.4)
	part(model, "OvenPlinth", Vector3.new(4.4, 1.4, 4.4), base * CFrame.new(0, 0.7, 0), Palette.Stone, Enum.Material.Cobblestone)
	local dome = ball(model, "ClayOven", Vector3.new(4.2, 4.6, 4.2), base * CFrame.new(0, 3.3, 0), Palette.Clay, Enum.Material.Plaster)
	-- The arched mouth faces into the room (-Z), with a lighter clay lip.
	ball(model, "OvenLip", Vector3.new(2.6, 2.3, 0.5), base * CFrame.new(0, 2.6, -1.85), Palette.ClayLight, Enum.Material.Plaster)
	ball(model, "OvenMouth", Vector3.new(2, 1.7, 0.5), base * CFrame.new(0, 2.5, -1.98), Palette.NightInk, Enum.Material.Slate)
	-- Fired clay voussoirs around the mouth and a projecting stone hearth.
	for i = -4, 4 do
		local theta = math.rad(i * 20)
		local tint = Palette.Clay:Lerp(Palette.ClayLight, (i * 7 % 5) / 6)
		ghost(part(model, "ArchBrick", Vector3.new(0.33, 0.27, 0.34),
			base * CFrame.new(0, 2.5, -2.08) * CFrame.Angles(0, 0, theta) * CFrame.new(0, 1.04, 0),
			tint, Enum.Material.Sandstone))
	end
	local peel = buildPeel(model, base)
	local fire = ball(model, "OvenFire", Vector3.new(1.4, 0.9, 0.3), base * CFrame.new(0, 2.15, -2.22), Palette.Ember, Enum.Material.Neon)
	ghost(fire)
	fire.Transparency = 1
	local fireLight = light(fire, Palette.Ember, 12, 1.4)
	fireLight.Enabled = false
	-- Painted flowers on the dome.
	for i, color in { Palette.Rose, Palette.Butter, Palette.Lavender } do
		local angle = math.rad(-40 + (i - 1) * 40)
		ball(model, "OvenFlower", Vector3.new(0.5, 0.5, 0.3), base * CFrame.Angles(0, angle, 0) * CFrame.new(0, 4.4, -1.6), color, Enum.Material.SmoothPlastic)
	end
	local chimney = cylinder(model, "OvenChimney", 1.4, 0.9, base * CFrame.new(0.6, 5.8, 0.6), Palette.ClayLight, Enum.Material.Plaster)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Color = ColorSequence.new(Palette.Moonglow, Palette.Lavender)
	smoke.LightEmission = 0.3
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1.6) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(2, 3)
	smoke.Speed = NumberRange.new(1.5, 2.5)
	smoke.SpreadAngle = Vector2.new(10, 10)
	smoke.EmissionDirection = Enum.NormalId.Right -- up, along the cylinder
	smoke.Rate = 0
	smoke.Parent = chimney
	-- A stack of firewood beside the plinth.
	for i = 0, 2 do
		Build.log(model, "Firewood", 1.6, 0.45, base * CFrame.new(-1.8 + i * 0.5, 0.25 + (i % 2) * 0.35, 2.4 - i * 0.1) * CFrame.Angles(0, math.rad(90), 0), Palette.Walnut)
	end

	local prompt = Build.station(dome, "Oven", "Check oven", Palette.Starlight, "Clay Oven")
	prompt.MaxActivationDistance = 9
	Build.quickKey(prompt)
	dome:SetAttribute("Owner", ownerId)
	local readyGlow = Build.sparkleEmitter(dome, Palette.Starlight, 0, "ReadyGlow")
	return fire, fireLight, smoke, readyGlow, prompt, peel
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return ("%d:%02d"):format(seconds // 60, seconds % 60)
end

local function buildTimer(adornee: BasePart, height: number, showRecipe: boolean?): Timer
	local gui = Instance.new("BillboardGui")
	gui.Name = "Timer"
	gui.Adornee = adornee
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.Size = UDim2.fromOffset(170, 54)
	gui.MaxDistance = 80
	gui.LightInfluence = 0
	gui.Enabled = false
	gui.Parent = adornee

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Palette.Twilight
	card.BackgroundTransparency = 0.1
	card.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.Gilt
	stroke.Thickness = 2
	stroke.Parent = card

	-- Keep the picture outside the title so even a long name cannot hide it.
	local picture: TextLabel? = nil
	local left = if showRecipe then 39 else 6
	if showRecipe then
		local badge = Instance.new("TextLabel")
		badge.Name = "RecipePicture"
		badge.BackgroundTransparency = 1
		badge.Position = UDim2.fromOffset(5, 4)
		badge.Size = UDim2.fromOffset(34, 36)
		badge.Font = Enum.Font.SourceSans
		badge.TextSize = 26
		badge.TextColor3 = Palette.Moonglow
		badge.Text = ""
		badge.Parent = card
		picture = badge
	end

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(left, 1)
	title.Size = UDim2.new(1, -left - 6, 0, 17)
	title.Font = Enum.Font.GothamMedium
	title.TextSize = 13
	title.TextColor3 = Palette.Moonglow
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Text = ""
	title.Parent = card

	local time = Instance.new("TextLabel")
	time.BackgroundTransparency = 1
	time.Position = UDim2.fromOffset(left, 18)
	time.Size = UDim2.new(1, -left - 6, 0, 25)
	time.Font = Enum.Font.FredokaOne
	time.TextSize = if showRecipe then 20 else 22
	time.TextColor3 = Palette.Starlight
	time.TextScaled = false
	time.Text = ""
	time.Parent = card

	-- Both strips reuse the existing one-second clock and resize with the card.
	local track = Instance.new("Frame")
	track.Name = "Progress"
	track.BorderSizePixel = 0
	track.BackgroundColor3 = Palette.NightInk
	track.Position = UDim2.fromOffset(12, 44)
	track.Size = UDim2.new(1, -24, 0, 6)
	track.Parent = card
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = Palette.Starlight
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = track
	for _, bar in {track, fill} do
		local edge = Instance.new("UICorner")
		edge.CornerRadius = UDim.new(0, 3)
		edge.Parent = bar
	end
	return { gui = gui, title = title, time = time, picture = picture, fill = fill }
end

local function showProgress(timer: Timer, fraction: number)
	timer.fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
end

local function buildPlaque(model: Model, at: CFrame, ownerName: string): TextLabel
	local anchor = part(model, "NameAnchor", Vector3.new(0.2, 0.2, 0.2), at * CFrame.new(0, 11, -1.5), Palette.Oak)
	anchor.Transparency = 1
	ghost(anchor)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Plaque"
	billboard.Size = UDim2.fromOffset(220, 58)
	billboard.MaxDistance = 45
	billboard.LightInfluence = 0
	billboard.Parent = anchor

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 30)
	title.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
	title.TextSize = 22
	title.TextColor3 = Palette.SignCream
	title.TextStrokeColor3 = Palette.MaroonDark
	title.TextStrokeTransparency = 0.1
	title.Text = ("%s's kitchen"):format(ownerName)
	title.Parent = billboard

	local status = Instance.new("TextLabel")
	status.Name = "Status"
	status.BackgroundTransparency = 1
	status.Position = UDim2.fromOffset(0, 30)
	status.Size = UDim2.new(1, 0, 0, 24)
	status.Font = Enum.Font.GothamMedium
	status.TextSize = 16
	status.TextColor3 = Palette.Moonglow
	status.TextStrokeColor3 = Palette.NightInk
	status.TextStrokeTransparency = 0.4
	status.Text = ""
	status.Parent = billboard
	return status
end

function Equipment.build(at: CFrame, owner: Player, parent: Instance): Kit
	local model = Instance.new("Model")
	model.Name = ("%sKitchen"):format(owner.Name)
	model:SetAttribute("Owner", owner.UserId)

	local liquid, liquidLight, swirl, potPrompt, spoon, batter = buildPot(model, at, owner.UserId)
	local fire, fireLight, smoke, readyGlow, ovenPrompt, peel = buildOven(model, at, owner.UserId)
	local potTimer = buildTimer(model:FindFirstChild("MixingPot") :: BasePart, 3, true)
	local ovenTimer = buildTimer(model:FindFirstChild("ClayOven") :: BasePart, 4.8)
	local status = buildPlaque(model, at, owner.DisplayName)

	model.Parent = parent
	return {
		model = model,
		liquid = liquid,
		batter = batter,
		spoon = spoon,
		liquidLight = liquidLight,
		swirl = swirl,
		fire = fire,
		fireLight = fireLight,
		smoke = smoke,
		readyGlow = readyGlow,
		status = status,
		potPrompt = potPrompt,
		ovenPrompt = ovenPrompt,
		ovenBatchKey = "",
		potTimer = potTimer,
		ovenTimer = ovenTimer,
		peel = peel,
	}
end

local function ovenLabel(view: View): string
	return Constants.ovenAction(view.ready, view.baking, view.ovens,
		if view.pot == "Ready" then view.potBatches else 0)
end

-- Roblox sends the prompt instance with a native E/X press. Give the
-- next action its own instance so a late press cannot select a new batch.
local function updateOvenPrompt(kit: Kit, view: View)
	local prompt = kit.ovenPrompt
	local label = ovenLabel(view)
	if label == prompt.ActionText and kit.ovenBatchKey == view.ovenBatchKey then return end
	local holder = prompt.Parent
	if not holder then return end
	local replacement = prompt:Clone()
	replacement.ActionText = label
	prompt.Enabled = false
	prompt:Destroy()
	kit.ovenPrompt = replacement
	kit.ovenBatchKey = view.ovenBatchKey
	-- Parenting last lets the existing station listeners bind a fully
	-- configured prompt without adding another sparkle emitter.
	replacement.Parent = holder
end

function Equipment.update(kit: Kit, view: View)
	if view.pot == "Mixing" then
		kit.spoon:AddTag("CozyStirring")
	else
		kit.spoon:RemoveTag("CozyStirring")
	end
	local glow = view.potColor or EMPTY_BATTER
	showBatter(kit.batter, view, glow)
	if view.pot == "Empty" or view.pot == "Filling" then
		kit.liquid.Color = EMPTY_BATTER
		kit.liquidLight.Enabled = false
		kit.swirl.Rate = 0
	else
		kit.liquid.Color = glow
		kit.liquidLight.Color = glow
		kit.liquidLight.Enabled = true
		kit.swirl.Color = ColorSequence.new(glow)
		kit.swirl.Rate = if view.pot == "Mixing" then 14 else 3
	end

	local baking = view.baking > 0
	kit.fire.Transparency = if baking then 0 else 1
	kit.fireLight.Enabled = baking
	kit.smoke.Rate = if baking then 3 else 0
	kit.readyGlow.Rate = if view.ready > 0 then 4 else 0

	local potText = if view.pot == "Mixing" then "🥣 stirring" elseif view.pot == "Ready" then "🥣 batter ready"
		elseif view.pot == "Filling" then (if view.potAdded > 0 then "🥣 filling" else "🥣 picked") else "🥣 empty"
	local ovenText = if view.ready > 0 then ("🔥 %d ready!"):format(view.ready) elseif baking then ("🔥 %d/%d baking"):format(view.baking, view.ovens) else ("🔥 %d oven%s"):format(view.ovens, if view.ovens == 1 then "" else "s")
	kit.status.Text = ("%s  ·  %s"):format(potText, ovenText)

	-- What pressing E will do right now.
	kit.potPrompt.ActionText = if view.pot == "Mixing" then "Check the pot" elseif view.pot == "Ready" then "Check batter"
		elseif view.pot == "Filling" then "Open recipe" else "Choose a recipe"
	updateOvenPrompt(kit, view)

	-- Countdown over the pot.
	local pot = kit.potTimer
	pot.gui.Enabled = view.pot ~= "Empty"
	if pot.picture then pot.picture.Text = view.potIcon or "" end
	if view.pot == "Filling" then
		showProgress(pot, view.potAdded / math.max(1, view.potNeeded))
		pot.title.Text = view.potName or "Recipe"
		pot.time.Text = if view.potAdded == 0 then "Picked" elseif view.potAdded == view.potNeeded then "Mix now!"
			else ("🥣 %d / %d"):format(view.potAdded, view.potNeeded)
	elseif view.pot == "Mixing" then
		showProgress(pot, 1 - view.potLeft / Constants.MixSeconds)
		pot.title.Text = ("Mixing %s"):format(view.potName or "batter")
		pot.time.Text = formatTime(view.potLeft)
	elseif view.pot == "Ready" then
		showProgress(pot, 1)
		pot.title.Text = if view.baking + view.ready >= view.ovens
			then ("%d left in pot"):format(view.potBatches)
			else view.potName or "Batter ready"
		pot.time.Text = if view.ready > 0 then "Collect first" elseif baking and view.baking >= view.ovens then "Ovens busy"
			else "🔥 To oven!"
	else
		showProgress(pot, 0)
	end

	-- Sort by finish time, with the lowest slot breaking ties on the peel.
	local oven = kit.ovenTimer
	oven.gui.Enabled = #view.ovenTimers > 0
	-- If a small screen only has room for one card, show what comes next.
	local waiting = view.pot == "Ready"
	local ovenFirst = view.ready > 0 or (waiting and view.baking >= view.ovens)
	oven.gui:SetAttribute("NextStep", ovenFirst)
	pot.gui:SetAttribute("NextStep", waiting and not ovenFirst)
	local timers = table.clone(view.ovenTimers)
	table.sort(timers, function(a, b)
		return a.left < b.left or (a.left == b.left and a.slot < b.slot)
	end)
	-- Match the treat on the wooden peel, including ties and partial collection.
	local lead = timers[1]
	showBake(kit, lead, view)
	showProgress(oven, if lead then 1 - lead.left / math.max(1, lead.duration) else 0)
	if lead then
		oven.title.Text = if baking and view.ready > 0 then ("🔥 %d ready • %d baking"):format(view.ready, view.baking)
			elseif baking then ("🔥 %d baking"):format(view.baking)
			else ("🔥 %d ready!"):format(view.ready)
		-- Beyond three ovens, group finished treats as pictures to leave
		-- room for the next countdown even when five are waiting.
		local compact = #timers > 3
		local parts = {}
		for _, timer in timers do
			if timer.left <= 0 then
				table.insert(parts, if compact then timer.icon else timer.icon .. " Ready!")
			else
				local prefix = if compact and view.ready == 0 then "Next  " else ""
				table.insert(parts, prefix .. timer.icon .. " " .. formatTime(timer.left))
				if compact then break end
			end
		end
		oven.time.Text = table.concat(parts, "  ")
		oven.time.TextSize = if #parts > 1 then 18 else 22
		oven.gui.Size = UDim2.fromOffset(if compact then 240 elseif #parts > 1 then 90 * #parts + 20 else 170, 54)
	end
end

function Equipment.destroy(kit: Kit)
	kit.model:Destroy()
end

return Equipment
