--!strict
return table.freeze({
	GameName = "Moonflour Hollow", -- working title
	CurrencyName = "Glimmer",
	CurrencyIcon = "✨",
	EnchantedIcon = "💫",
	StartingCoins = 30,
	-- A little something so the very first loaf can be baked right away.
	StartingIngredients = { Moonflour = 4, Moonpetals = 2 },
	RemotesFolderName = "BakeryRemotes",
	DataStoreName = "MoonflourHollow_v1",
	AutosaveSeconds = 60,
	WishSlots = 3,
})
