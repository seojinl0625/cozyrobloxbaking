--!strict
-- Each player's own kitchen: an enchanted mixing pot on a little counter and a clay
-- oven beside it, built at a kitchen nook. The server repaints them as the player's
-- bakery changes (batter glowing in the pot, fire in the oven).
--
-- Layout is relative to the nook's CFrame: origin on the floor against the wall,
-- LookVector pointing into the room, RightVector running along the wall.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))

local Build = require(script.Parent:WaitForChild("Build"))

local part, ball, cylinder, light, ghost = Build.part, Build.ball, Build.cylinder, Build.light, Build.ghost

export type PotState = "Empty" | "Mixing" | "Ready"

export type OvenTimer = {
	icon: string,
	left: number, -- seconds until done; 0 or less means ready
}

export type View = {
	pot: PotState,
	potColor: Color3?, -- glow of the batter in the pot
	potName: string?, -- the treat being mixed
	potLeft: number, -- seconds of mixing left
	ovenTimers: { OvenTimer }, -- one per busy oven
	ovens: number, -- how many ovens the player owns
	baking: number,
	ready: number,
}

export type Kit = {
	model: Model,
	liquid: BasePart,
	liquidLight: PointLight,
	swirl: ParticleEmitter,
	fire: BasePart,
	fireLight: PointLight,
	smoke: ParticleEmitter,
	readyGlow: ParticleEmitter,
	status: TextLabel,
	potPrompt: ProximityPrompt,
	ovenPrompt: ProximityPrompt,
	potTimer: Timer,
	ovenTimer: Timer,
}

-- A small floating card above the pot or oven with a countdown, visible to anyone
-- nearby, so you can glance at it after closing the menu or walking away.
export type Timer = {
	gui: BillboardGui,
	title: TextLabel,
	time: TextLabel,
}

local EMPTY_BATTER = Color3.fromRGB(240, 226, 200)

local Equipment = {}

local function buildPot(model: Model, at: CFrame, ownerId: number): (BasePart, PointLight, ParticleEmitter, ProximityPrompt)
	-- Counter with a gingham skirt.
	part(model, "NookCounter", Vector3.new(4.4, 3.4, 3.2), at * CFrame.new(-2.6, 1.7, -1.7), Palette.Sage, Enum.Material.Wood)
	part(model, "NookCounterTop", Vector3.new(4.8, 0.4, 3.6), at * CFrame.new(-2.6, 3.6, -1.7), Palette.Oak, Enum.Material.Wood)
	part(model, "NookSkirt", Vector3.new(4.4, 2.6, 0.1), at * CFrame.new(-2.6, 1.5, -3.36), Palette.Gingham, Enum.Material.Fabric)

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

	-- A wooden spoon that leans on the rim.
	local spoonTop = (centre * CFrame.new(0.8, 2.9, 0.4)).Position
	local spoonBottom = (centre * CFrame.new(0.1, 0.9, 0)).Position
	Build.strand(model, "Spoon", spoonBottom, spoonTop, 0.22, Palette.Oak, Enum.Material.Wood)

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
	return liquid, liquidLight, swirl, prompt
end

local function buildOven(model: Model, at: CFrame, ownerId: number): (BasePart, PointLight, ParticleEmitter, ParticleEmitter, ProximityPrompt)
	local base = at * CFrame.new(2.6, 0, -2.4)
	part(model, "OvenPlinth", Vector3.new(4.4, 1.4, 4.4), base * CFrame.new(0, 0.7, 0), Palette.Stone, Enum.Material.Cobblestone)
	local dome = ball(model, "ClayOven", Vector3.new(4.2, 4.6, 4.2), base * CFrame.new(0, 3.3, 0), Palette.Clay, Enum.Material.Plaster)
	-- The arched mouth faces into the room (-Z), with a lighter clay lip.
	ball(model, "OvenLip", Vector3.new(2.6, 2.3, 0.5), base * CFrame.new(0, 2.6, -1.85), Palette.ClayLight, Enum.Material.Plaster)
	ball(model, "OvenMouth", Vector3.new(2, 1.7, 0.5), base * CFrame.new(0, 2.5, -1.98), Palette.NightInk, Enum.Material.Slate)
	local fire = ball(model, "OvenFire", Vector3.new(1.4, 0.9, 0.3), base * CFrame.new(0, 2.15, -2.02), Palette.Ember, Enum.Material.Neon)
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

	local prompt = Build.station(dome, "Oven", "Bake", Palette.Starlight, "Clay Oven")
	prompt.MaxActivationDistance = 9
	Build.quickKey(prompt)
	dome:SetAttribute("Owner", ownerId)
	local readyGlow = Build.sparkleEmitter(dome, Palette.Starlight, 0, "ReadyGlow")
	return fire, fireLight, smoke, readyGlow, prompt
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return ("%d:%02d"):format(seconds // 60, seconds % 60)
end

local function buildTimer(model: Model, adornee: BasePart, height: number): Timer
	local gui = Instance.new("BillboardGui")
	gui.Name = "Timer"
	gui.Adornee = adornee
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.Size = UDim2.fromOffset(170, 54)
	gui.MaxDistance = 80
	gui.LightInfluence = 0
	gui.Enabled = false
	gui.Parent = model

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

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(6, 3)
	title.Size = UDim2.new(1, -12, 0, 18)
	title.Font = Enum.Font.GothamMedium
	title.TextSize = 13
	title.TextColor3 = Palette.Moonglow
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Text = ""
	title.Parent = card

	local time = Instance.new("TextLabel")
	time.BackgroundTransparency = 1
	time.Position = UDim2.fromOffset(6, 21)
	time.Size = UDim2.new(1, -12, 0, 30)
	time.Font = Enum.Font.FredokaOne
	time.TextSize = 24
	time.TextColor3 = Palette.Starlight
	time.TextScaled = false
	time.Text = ""
	time.Parent = card
	return { gui = gui, title = title, time = time }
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

	local liquid, liquidLight, swirl, potPrompt = buildPot(model, at, owner.UserId)
	local fire, fireLight, smoke, readyGlow, ovenPrompt = buildOven(model, at, owner.UserId)
	local potTimer = buildTimer(model, model:FindFirstChild("MixingPot") :: BasePart, 3)
	local ovenTimer = buildTimer(model, model:FindFirstChild("ClayOven") :: BasePart, 4.8)
	local status = buildPlaque(model, at, owner.DisplayName)

	model.Parent = parent
	return {
		model = model,
		liquid = liquid,
		liquidLight = liquidLight,
		swirl = swirl,
		fire = fire,
		fireLight = fireLight,
		smoke = smoke,
		readyGlow = readyGlow,
		status = status,
		potPrompt = potPrompt,
		ovenPrompt = ovenPrompt,
		potTimer = potTimer,
		ovenTimer = ovenTimer,
	}
end

function Equipment.update(kit: Kit, view: View)
	local glow = view.potColor or EMPTY_BATTER
	if view.pot == "Empty" then
		kit.liquid.Color = EMPTY_BATTER
		kit.liquid.Material = Enum.Material.SmoothPlastic
		kit.liquidLight.Enabled = false
		kit.swirl.Rate = 0
	else
		kit.liquid.Color = glow
		kit.liquid.Material = Enum.Material.Neon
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

	local potText = if view.pot == "Mixing" then "🥣 stirring" elseif view.pot == "Ready" then "🥣 batter ready" else "🥣 empty"
	local ovenText = if view.ready > 0 then ("🔥 %d ready!"):format(view.ready) elseif baking then ("🔥 %d/%d baking"):format(view.baking, view.ovens) else ("🔥 %d oven%s"):format(view.ovens, if view.ovens == 1 then "" else "s")
	kit.status.Text = ("%s  ·  %s"):format(potText, ovenText)

	-- What pressing E will do right now.
	kit.potPrompt.ActionText = if view.pot == "Mixing" then "Stirring..." elseif view.pot == "Ready" then "Pour into oven" else "Choose a recipe"
	kit.ovenPrompt.ActionText = if view.ready > 0 then "Collect treats" elseif view.pot == "Ready" then "Bake batter" elseif baking then "Baking..." elseif view.pot == "Mixing" then "Batter mixing..." else "Choose a recipe"

	-- Countdown over the pot.
	local pot = kit.potTimer
	pot.gui.Enabled = view.pot ~= "Empty"
	if view.pot == "Mixing" then
		pot.title.Text = ("🥣 Mixing %s"):format(view.potName or "batter")
		pot.time.Text = formatTime(view.potLeft)
	elseif view.pot == "Ready" then
		pot.title.Text = ("🥣 %s batter"):format(view.potName or "The")
		pot.time.Text = "Ready to bake!"
	end

	-- Countdown over the oven: every busy oven, soonest first.
	local oven = kit.ovenTimer
	oven.gui.Enabled = #view.ovenTimers > 0
	if #view.ovenTimers > 0 then
		local timers = table.clone(view.ovenTimers)
		table.sort(timers, function(a, b)
			return a.left < b.left
		end)
		local parts = {}
		for i, timer in timers do
			if i > 3 then
				break
			end
			table.insert(parts, ("%s %s"):format(timer.icon, if timer.left <= 0 then "Ready!" else formatTime(timer.left)))
		end
		oven.title.Text = if timers[1].left <= 0 then "🔥 Clay oven: collect me!" else "🔥 Baking"
		oven.time.Text = table.concat(parts, "  ")
		oven.time.TextSize = if #parts > 1 then 18 else 24
		oven.gui.Size = UDim2.fromOffset(if #parts > 1 then 90 * #parts + 20 else 170, 54)
	end
end

function Equipment.destroy(kit: Kit)
	kit.model:Destroy()
end

return Equipment
