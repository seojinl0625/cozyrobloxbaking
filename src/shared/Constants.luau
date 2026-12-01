--!strict
return table.freeze({
	GameName = "Moonflour Hollow", -- working title
	CurrencyName = "Glimmer",
	CurrencyIcon = "✨",
	EnchantedIcon = "💫",
	StartingCoins = 30,
	-- A little something so the very first loaf can be baked right away.
	StartingIngredients = { Flour = 4, Milk = 2 },
	RemotesFolderName = "BakeryRemotes",
	DataStoreName = "MoonflourHollow_v2", -- v2: ingredients and treats renamed
	AutosaveSeconds = 60,
	WishSlots = 3,
	-- Every player owns one enchanted mixing pot (mix batter here first) and starts
	-- with one clay oven (bake the batter). More ovens come from Cottage Plans.
	MixSeconds = 5,
	-- One identical cottage per player. Keep Max Players (Game Settings) the same.
	PlotCount = 6,
	FairyBulbTag = "FairyBulb",
})
