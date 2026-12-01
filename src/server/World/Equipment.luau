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

export type View = {
	pot: PotState,
	potColor: Color3?, -- glow of the batter in the pot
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
}

local EMPTY_BATTER = Color3.fromRGB(240, 226, 200)

local Equipment = {}

local function buildPot(model: Model, at: CFrame, ownerId: number): (BasePart, PointLight, ParticleEmitter)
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
	belly:SetAttribute("Owner", ownerId)
	return liquid, liquidLight, swirl
end

local function buildOven(model: Model, at: CFrame, ownerId: number): (BasePart, PointLight, ParticleEmitter, ParticleEmitter)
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
	dome:SetAttribute("Owner", ownerId)
	local readyGlow = Build.sparkleEmitter(dome, Palette.Starlight, 0, "ReadyGlow")
	return fire, fireLight, smoke, readyGlow
end

local function buildPlaque(model: Model, at: CFrame, ownerName: string): TextLabel
	local anchor = part(model, "NameAnchor", Vector3.new(0.2, 0.2, 0.2), at * CFrame.new(0, 7.6, -2), Palette.Oak)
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
	title.Font = Enum.Font.Fondamento
	title.TextSize = 24
	title.TextColor3 = Palette.Starlight
	title.TextStrokeColor3 = Palette.NightInk
	title.TextStrokeTransparency = 0.4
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

	local liquid, liquidLight, swirl = buildPot(model, at, owner.UserId)
	local fire, fireLight, smoke, readyGlow = buildOven(model, at, owner.UserId)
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
end

function Equipment.destroy(kit: Kit)
	kit.model:Destroy()
end

return Equipment
