--!strict
return table.freeze({
	GameName = "The Fairy Ring Bakery",
	CurrencyName = "Glimmer",
	CurrencyIcon = "✨",
	EnchantedIcon = "💫",
	StartingCoins = 30,
	-- A little something so the very first loaf can be baked right away.
	StartingIngredients = { Flour = 4, Milk = 2 },
	RemotesFolderName = "BakeryRemotes",
	DataStoreName = "MoonflourHollow_v2", -- v2: ingredients and treats renamed. Keeps the old title so saves carry over
	AutosaveSeconds = 60,
	WishSlots = 3,
	-- Every player owns one enchanted mixing pot (mix batter here first) and starts
	-- with one clay oven (bake the batter). More ovens come from Cottage Plans.
	MixSeconds = 5,
	-- One identical cottage per player. Keep Max Players (Game Settings) the same.
	PlotCount = 6,
	-- The village is a ring of cottages around the town market. Each cottage's front
	-- yard runs YardDepth studs from its centre out to the ring road, and cottages sit
	-- VillageRadius studs from the middle of the market (a short walk).
	YardDepth = 55,
	VillageRadius = 140,
	-- Day and night (Services/DayNight). Nights are short; the shop is closed then,
	-- but the garden keeps growing and you can still decorate.
	DaySeconds = 480,
	NightSeconds = 120,
	-- The market restocks every few minutes (Config/Market).
	MarketRestockSeconds = 240,
	FairyBulbTag = "FairyBulb",
})
