--!strict
-- Fairy-tale cottagecore palette. See docs/STYLE_GUIDE.md.
-- The moodboard's warm cottage colours, plus a little twilight magic.
-- Use these names everywhere instead of hard-coding Color3 values.

local Palette = {
	-- Cottage walls and paper
	Cream = Color3.fromRGB(246, 232, 210),
	Butter = Color3.fromRGB(252, 244, 226),
	Parchment = Color3.fromRGB(236, 220, 192),

	-- Garden greens
	Sage = Color3.fromRGB(165, 182, 140),
	SageDark = Color3.fromRGB(108, 126, 88),
	Moss = Color3.fromRGB(92, 120, 72),
	Leaf = Color3.fromRGB(78, 112, 64),
	Gingham = Color3.fromRGB(196, 214, 200),

	-- Wood, stone, straw and bread
	Oak = Color3.fromRGB(202, 158, 110),
	Walnut = Color3.fromRGB(114, 80, 56),
	Stone = Color3.fromRGB(176, 166, 154),
	Thatch = Color3.fromRGB(198, 164, 104),
	Crust = Color3.fromRGB(204, 140, 80),
	Soil = Color3.fromRGB(96, 70, 52),

	-- Baking (treat models; matte, warm, like a picture-book bakery)
	Dough = Color3.fromRGB(240, 206, 152), -- pale golden biscuit and sponge
	GoldenCrust = Color3.fromRGB(222, 164, 96), -- well-baked tops
	CrustDark = Color3.fromRGB(168, 104, 58), -- scoring, edges, browned bits
	Chocolate = Color3.fromRGB(96, 58, 42),
	Frosting = Color3.fromRGB(252, 244, 236), -- buttercream, meringue, flour dust
	PinkIcing = Color3.fromRGB(246, 200, 206),
	Mint = Color3.fromRGB(196, 236, 214),
	HoneyGlaze = Color3.fromRGB(240, 176, 70),
	Honey = Color3.fromRGB(186, 132, 82), -- cabin logs, warm and golden
	LogDark = Color3.fromRGB(150, 102, 64), -- alternate log courses, rafters
	Clay = Color3.fromRGB(196, 116, 82), -- clay ovens
	ClayLight = Color3.fromRGB(222, 156, 118),
	Ember = Color3.fromRGB(255, 150, 80), -- fire inside the ovens

	-- Flowers, berries and toadstools
	Rose = Color3.fromRGB(234, 172, 182),
	RoseDeep = Color3.fromRGB(194, 108, 128),
	Lavender = Color3.fromRGB(184, 166, 218),
	Toadstool = Color3.fromRGB(198, 74, 66),
	Berry = Color3.fromRGB(196, 72, 72),

	-- Magic
	Gilt = Color3.fromRGB(214, 176, 100), -- storybook gold trim
	Starlight = Color3.fromRGB(255, 226, 150), -- sparkles, fireflies
	Moonglow = Color3.fromRGB(232, 230, 255), -- soft silver-lilac glow
	Twilight = Color3.fromRGB(70, 64, 112), -- dusk sky, wish letters, toasts
	NightInk = Color3.fromRGB(42, 40, 66),

	-- Storybook signs and UI (from the store art in marketing/)
	Maroon = Color3.fromRGB(122, 28, 48), -- sign boards, title bars, dock
	MaroonDark = Color3.fromRGB(82, 16, 30), -- lettering outlines, shadows
	SignCream = Color3.fromRGB(253, 239, 206), -- serif lettering on maroon
	Lantern = Color3.fromRGB(242, 196, 110), -- sign gold edges, moons, sprigs
	Blush = Color3.fromRGB(250, 222, 220), -- UI paper, pink gingham light
	PinkHeart = Color3.fromRGB(242, 150, 164), -- the little heart under sign text
	GinghamRose = Color3.fromRGB(222, 140, 156), -- pink gingham dark squares

	-- Chalkboards and text
	Chalkboard = Color3.fromRGB(46, 50, 46),
	Chalk = Color3.fromRGB(244, 238, 228),
	Ink = Color3.fromRGB(78, 58, 56),

	-- Light
	Bulb = Color3.fromRGB(255, 204, 140),
	FairyWarm = Color3.fromRGB(255, 222, 170), -- most fairy-light bulbs
}

return table.freeze(Palette)
