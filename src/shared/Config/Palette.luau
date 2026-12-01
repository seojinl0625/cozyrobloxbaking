--!strict
-- Colors pulled from the Pinterest moodboard. See docs/STYLE_GUIDE.md.
-- Use these everywhere instead of hard-coding Color3 values.

local Palette = {
	-- Walls and paper
	Cream = Color3.fromRGB(246, 232, 210),
	Butter = Color3.fromRGB(250, 241, 222),
	Parchment = Color3.fromRGB(235, 220, 196),

	-- Cabinets and accents
	Sage = Color3.fromRGB(171, 181, 138),
	SageDark = Color3.fromRGB(122, 135, 96),
	DustyTeal = Color3.fromRGB(92, 140, 136),

	-- Wood
	Oak = Color3.fromRGB(205, 160, 112),
	Walnut = Color3.fromRGB(122, 84, 56),
	Crust = Color3.fromRGB(196, 132, 74),

	-- Fabric and plants
	Gingham = Color3.fromRGB(196, 214, 200),
	Leaf = Color3.fromRGB(86, 122, 70),
	Lavender = Color3.fromRGB(164, 146, 196),
	Berry = Color3.fromRGB(196, 72, 72),

	-- Chalkboard and text
	Chalkboard = Color3.fromRGB(46, 50, 46),
	Chalk = Color3.fromRGB(240, 236, 226),
	Ink = Color3.fromRGB(74, 56, 44),

	-- Light
	Bulb = Color3.fromRGB(255, 204, 140),
}

return table.freeze(Palette)
