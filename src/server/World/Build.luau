--!strict
-- Small part-building helpers shared by the placeholder cottage (BuildBakery) and the
-- per-player kitchen equipment (Equipment). Everything is anchored plain parts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))
local Ornaments = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ornaments"))

local Build = {}

function Build.part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Decorative bits that players should walk through and that never block clicks.
function Build.ghost(p: BasePart): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- A squashable sphere: a SpecialMesh stretches it to any size.
function Build.ball(parent: Instance, name: string, size: Vector3, cframe: CFrame | Vector3, color: Color3, material: Enum.Material?): Part
	local cf = if typeof(cframe) == "Vector3" then CFrame.new(cframe) else cframe
	local p = Build.part(parent, name, size, cf, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- Upright cylinder (Roblox cylinders run along X, so tip it onto its end).
function Build.cylinder(parent: Instance, name: string, height: number, diameter: number, cframe: CFrame | Vector3, color: Color3, material: Enum.Material?): Part
	local cf = if typeof(cframe) == "Vector3" then CFrame.new(cframe) else cframe
	local p = Build.part(parent, name, Vector3.new(height, diameter, diameter), cf * CFrame.Angles(0, 0, math.rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A log lying along the X axis of `cframe`.
function Build.log(parent: Instance, name: string, length: number, diameter: number, cframe: CFrame, color: Color3): Part
	local p = Build.part(parent, name, Vector3.new(length, diameter, diameter), cframe, color, Enum.Material.Wood)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A thin beam (wire, rope, string) between two points.
function Build.strand(parent: Instance, name: string, from: Vector3, to: Vector3, thickness: number, color: Color3, material: Enum.Material?): Part
	local length = (to - from).Magnitude
	local p = Build.part(parent, name, Vector3.new(thickness, thickness, length), CFrame.lookAt((from + to) / 2, to), color, material)
	Build.ghost(p)
	return p
end

function Build.light(parent: Instance, color: Color3, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	return l
end

-- Named "Sparkle" so the server can puff it when something magical happens here.
function Build.sparkleEmitter(parent: Instance, color: Color3, idleRate: number?, name: string?): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name or "Sparkle"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.8, 1.6)
	e.Speed = NumberRange.new(2, 5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 2, 0)
	e.Rate = idleRate or 0
	e.Parent = parent
	return e
end

-- Turns a part into a station: a BakeryStation attribute, a ProximityPrompt and sparkles.
function Build.station(target: BasePart, stationId: string, actionText: string, sparkleColor: Color3?, objectText: string?): ProximityPrompt
	target:SetAttribute("BakeryStation", stationId)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StationPrompt"
	prompt.ActionText = actionText
	prompt.ObjectText = objectText or ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = target
	Build.sparkleEmitter(target, sparkleColor or Palette.Starlight)
	return prompt
end

-- Gives a station a quick action: E (the station's own prompt) does the obvious next
-- step right away (see Bakery's quick actions), and a second prompt on F opens the
-- station's menu. Main reads the "Quick" attribute on the prompt.
-- E only: the station's quick action (Services/Bakery quick.*). When there's a choice
-- to make, such as which recipe to mix, the server opens a picker instead.
function Build.quickKey(prompt: ProximityPrompt): ProximityPrompt
	prompt:SetAttribute("Quick", true)
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	return prompt
end

function Build.quickKeys(prompt: ProximityPrompt, menuText: string): ProximityPrompt
	prompt:SetAttribute("Quick", true)
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	local menu = Instance.new("ProximityPrompt")
	menu.Name = "MenuPrompt"
	menu.ActionText = menuText
	menu.ObjectText = prompt.ObjectText
	menu.KeyboardKeyCode = Enum.KeyCode.F
	menu.GamepadKeyCode = Enum.KeyCode.ButtonY
	menu.HoldDuration = 0
	menu.MaxActivationDistance = prompt.MaxActivationDistance
	menu.RequiresLineOfSight = false
	menu.UIOffset = Vector2.new(0, 76) -- sit just under the E prompt
	menu.Parent = prompt.Parent
	return menu
end

-- A storybook sign like the store art (marketing/): the board turns maroon with a gold
-- rim, puffy cloud scallops along its top and bottom edges, and a face (or two) with
-- cream lettering, a crescent moon, sparkles, leaf sprigs and a heart (Ornaments).
-- `faces` are the board's lettered sides. Returns the text labels, one per face.
function Build.storySign(board: BasePart, faces: { Enum.NormalId }, text: string, pixelsPerStud: number?): { TextLabel }
	local parent = board.Parent or board
	local size = board.Size
	board.Color = Palette.Maroon
	board.Material = Enum.Material.SmoothPlastic
	local thick = size.Z
	-- Gold rim: a slightly bigger, thinner plate behind the board, showing round its edge.
	local rim = Build.ghost(Build.part(parent, board.Name .. "Rim", Vector3.new(size.X + 0.3, size.Y + 0.3, thick * 0.7), board.CFrame, Palette.Lantern, Enum.Material.Metal))
	rim.Anchored = true
	-- Cloud scallops: round bumps along the top and bottom edges, each with a gold rim.
	local bump = math.clamp(size.Y * 0.55, 0.5, 2.4)
	local count = math.max(2, math.floor(size.X / (bump * 1.1)))
	for _, edge in { 1, -1 } do
		local diameter = if edge == 1 then bump else bump * 0.75
		for i = 0, count - 1 do
			local x = (i - (count - 1) / 2) * (size.X - diameter) / math.max(1, count - 1)
			local big = edge == 1 and i == count // 2 and count % 2 == 1
			local d = if big then diameter * 1.35 else diameter
			local at = board.CFrame * CFrame.new(x, edge * (size.Y / 2 - d * 0.18), 0) * CFrame.Angles(math.rad(90), 0, 0)
			Build.ghost(Build.cylinder(parent, "SignScallop", thick, d, at, Palette.Maroon, Enum.Material.SmoothPlastic))
			Build.ghost(Build.cylinder(parent, "SignScallopRim", thick * 0.7, d + 0.3, at, Palette.Lantern, Enum.Material.Metal))
		end
	end
	local labels = {}
	for _, face in faces do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "StorySign"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = pixelsPerStud or 50
		gui.LightInfluence = 0.15
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.Parent = board
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.fromScale(1, 1)
		holder.Parent = gui
		local horizontal = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then size.Z else size.X
		table.insert(labels, Ornaments.signFace(holder, text, horizontal / size.Y))
	end
	return labels
end

return Build
