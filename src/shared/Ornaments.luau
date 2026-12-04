--!strict
-- The storybook ornaments from the store art (marketing/): a crescent moon, twinkling
-- sparkles, gold leaf sprigs, a little pink heart and pink gingham, all drawn with
-- plain Frames so they work in screen UI and on SurfaceGui signs alike (Roblox fonts
-- don't reliably have ☾ or ✦). Everything is sized by scale inside its container, so
-- an ornament grows with whatever box it's given.
--
-- Ornaments.signFace draws a whole sign: maroon board, cream serif lettering with a
-- dark outline, moon and sparkles above, sprigs and a heart below. Used by the world's
-- signs (server, World/Build.storySign) and the UI's title bar (client).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))

local Ornaments = {}

-- The lettering on signs and titles: a bold storybook serif.
Ornaments.LetterFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)

local function frame(parent: Instance, name: string, position: UDim2, size: UDim2, color: Color3, z: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Position = position
	f.Size = size
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end

local function round(f: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
end

-- A transparent box of fixed shape (width / height) at `position`, `size` by scale.
local function box(parent: Instance, name: string, position: UDim2, size: UDim2, aspect: number, z: number?): Frame
	local f = frame(parent, name, position, size, Color3.new(), z)
	f.BackgroundTransparency = 1
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = aspect
	a.Parent = f
	return f
end

-- A crescent moon: a gold disc with a second disc in the background colour cut
-- out of its upper right.
function Ornaments.crescent(parent: Instance, position: UDim2, size: UDim2, color: Color3, background: Color3, z: number?): Frame
	local z0 = z or 2
	local holder = box(parent, "Crescent", position, size, 1, z0)
	local disc = frame(holder, "Moon", UDim2.new(), UDim2.fromScale(1, 1), color, z0)
	round(disc)
	local cut = frame(holder, "MoonCut", UDim2.fromScale(0.3, -0.1), UDim2.fromScale(0.84, 0.84), background, z0 + 1)
	round(cut)
	return holder
end

-- A four-pointed twinkle: two slim ovals crossing, with a bright middle.
function Ornaments.sparkle(parent: Instance, position: UDim2, size: UDim2, color: Color3, z: number?): Frame
	local z0 = z or 2
	local holder = box(parent, "Sparkle", position, size, 1, z0)
	local tall = frame(holder, "Ray", UDim2.fromScale(0.41, 0), UDim2.fromScale(0.18, 1), color, z0)
	round(tall)
	local wide = frame(holder, "Ray", UDim2.fromScale(0, 0.41), UDim2.fromScale(1, 0.18), color, z0)
	round(wide)
	local middle = frame(holder, "Core", UDim2.fromScale(0.32, 0.32), UDim2.fromScale(0.36, 0.36), color, z0)
	round(middle)
	return holder
end

-- A heart: two round lobes over a diamond.
function Ornaments.heart(parent: Instance, position: UDim2, size: UDim2, color: Color3, z: number?): Frame
	local z0 = z or 2
	local holder = box(parent, "Heart", position, size, 1.1, z0)
	for _, x in { 0.02, 0.44 } do
		local lobe = frame(holder, "Lobe", UDim2.fromScale(x, 0.04), UDim2.fromScale(0.54, 0.58), color, z0)
		round(lobe)
	end
	local point = frame(holder, "Point", UDim2.fromScale(0.5, 0.52), UDim2.fromScale(0.5, 0.56), color, z0)
	point.AnchorPoint = Vector2.new(0.5, 0.5)
	point.Rotation = 45
	return holder
end

-- A leaf sprig: a slim stem with leaves along it. `flip` mirrors it (sprigs come in
-- pairs facing the heart).
function Ornaments.sprig(parent: Instance, position: UDim2, size: UDim2, color: Color3, flip: boolean?, z: number?): Frame
	local z0 = z or 2
	local holder = box(parent, "Sprig", position, size, 2.6, z0)
	local stem = frame(holder, "Stem", UDim2.fromScale(0.04, 0.48), UDim2.fromScale(0.9, 0.07), color, z0)
	round(stem)
	local leaves = {
		{ x = 0.16, up = true },
		{ x = 0.3, up = false },
		{ x = 0.44, up = true },
		{ x = 0.58, up = false },
		{ x = 0.72, up = true },
	}
	for _, leaf in leaves do
		local x = if flip then 1 - leaf.x else leaf.x
		local l = frame(holder, "Leaf", UDim2.fromScale(x, if leaf.up then 0.3 else 0.68), UDim2.fromScale(0.2, 0.3), color, z0)
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Rotation = (if leaf.up then -30 else 30) * (if flip then -1 else 1)
		round(l)
	end
	-- A leaf at the tip, pointing away from the heart.
	local tip = frame(holder, "Leaf", UDim2.fromScale(if flip then 0.06 else 0.94, 0.51), UDim2.fromScale(0.2, 0.26), color, z0)
	tip.AnchorPoint = Vector2.new(0.5, 0.5)
	round(tip)
	return holder
end

-- A strip of pink gingham, `rows` squares tall, with `cell` pixel squares. It fills
-- its parent's width (extra squares are clipped).
function Ornaments.gingham(parent: Instance, cell: number, rows: number, columns: number, z: number?): Frame
	local strip = frame(parent, "Gingham", UDim2.new(), UDim2.new(1, 0, 0, cell * rows), Palette.Blush, z)
	strip.ClipsDescendants = true
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(cell, cell)
	grid.CellPadding = UDim2.new()
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.FillDirectionMaxCells = columns
	grid.Parent = strip
	local mid = Palette.Rose
	for r = 0, rows - 1 do
		for c = 0, columns - 1 do
			local color = if r % 2 == 0 and c % 2 == 0
				then Palette.GinghamRose
				elseif r % 2 == 1 and c % 2 == 1 then Palette.Blush
				else mid
			local square = frame(strip, "Square", UDim2.new(), UDim2.new(), color, z)
			square.LayoutOrder = r * columns + c
		end
	end
	return strip
end

-- Cream storybook lettering with a dark maroon outline.
function Ornaments.letters(label: TextLabel, outline: number?)
	label.FontFace = Ornaments.LetterFace
	label.TextColor3 = Palette.SignCream
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color = Palette.MaroonDark
	stroke.Thickness = outline or 2
	stroke.Parent = label
end

-- A whole sign face inside `container` (a Frame filling a SurfaceGui, say): maroon
-- board with a gold inner edge, lettering, and ornaments. `aspect` is the board's
-- width / height; long thin boards get the ornaments at the ends instead of above
-- and below. Returns the text label (callers that change the text later name it).
function Ornaments.signFace(container: GuiObject, text: string, aspect: number): TextLabel
	local board = frame(container, "Board", UDim2.new(), UDim2.fromScale(1, 1), Palette.Maroon, 1)
	local edge = Instance.new("UIStroke")
	edge.Color = Palette.Lantern
	edge.Thickness = 4
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local inset = frame(board, "Edge", UDim2.fromScale(0.5, 0.5), UDim2.new(1, -16, 1, -16), Palette.Maroon, 1)
	inset.AnchorPoint = Vector2.new(0.5, 0.5)
	inset.BackgroundTransparency = 1
	edge.Parent = inset
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = inset

	local label = Instance.new("TextLabel")
	label.Name = "SignText"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.TextScaled = true
	label.Text = text
	label.ZIndex = 3
	Ornaments.letters(label, 3)
	label.Parent = board

	if aspect > 3 then
		-- Long board: moon on the left, heart on the right, sparkles beside them.
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(0.68, 0.62)
		Ornaments.crescent(board, UDim2.fromScale(0.075, 0.52), UDim2.fromScale(0.42, 0.42), Palette.Lantern, Palette.Maroon)
		Ornaments.sparkle(board, UDim2.fromScale(0.125, 0.3), UDim2.fromScale(0.18, 0.18), Palette.Lantern)
		Ornaments.heart(board, UDim2.fromScale(0.925, 0.52), UDim2.fromScale(0.34, 0.34), Palette.PinkHeart)
		Ornaments.sparkle(board, UDim2.fromScale(0.875, 0.72), UDim2.fromScale(0.16, 0.16), Palette.Lantern)
	else
		-- Taller board: moon and sparkles on top, sprig · heart · sprig underneath.
		label.Position = UDim2.fromScale(0.5, 0.52)
		label.Size = UDim2.fromScale(0.84, 0.4)
		Ornaments.crescent(board, UDim2.fromScale(0.5, 0.2), UDim2.fromScale(0.16, 0.16), Palette.Lantern, Palette.Maroon)
		Ornaments.sparkle(board, UDim2.fromScale(0.37, 0.21), UDim2.fromScale(0.08, 0.08), Palette.Lantern)
		Ornaments.sparkle(board, UDim2.fromScale(0.63, 0.21), UDim2.fromScale(0.08, 0.08), Palette.Lantern)
		Ornaments.sprig(board, UDim2.fromScale(0.31, 0.82), UDim2.fromScale(0.3, 0.14), Palette.Lantern, false)
		Ornaments.heart(board, UDim2.fromScale(0.5, 0.82), UDim2.fromScale(0.14, 0.14), Palette.PinkHeart)
		Ornaments.sprig(board, UDim2.fromScale(0.69, 0.82), UDim2.fromScale(0.3, 0.14), Palette.Lantern, true)
	end
	return label
end

return Ornaments
