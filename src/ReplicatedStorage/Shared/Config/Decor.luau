--!strict
-- Decorations: small standing pieces you set out around your cottage. They are sold at
-- the town market (Config/Market). Limited-edition ones only turn up now and then,
-- when a stall restocks, so grab them while they're there.
--
-- Bought decorations are yours for good. Set out up to Decor.Spots of them at a time
-- (Furniture & Rooms tab); each one adds Comfort while it's set out.

export type Decoration = {
	id: string,
	name: string,
	icon: string,
	description: string,
	price: number,
	comfort: number,
	limited: boolean,
}

local list: { Decoration } = {
	-- Everyday decorations (Flowers and Sweets stalls)
	{ id = "MushroomLamp", name = "Toadstool Lamp", icon = "🍄", description = "A red-capped lamp with glowing spots.", price = 140, comfort = 3, limited = false },
	{ id = "TeacupTower", name = "Teacup Tower", icon = "🫖", description = "Mismatched teacups stacked impossibly high.", price = 110, comfort = 2, limited = false },
	{ id = "FlowerCart", name = "Flower Cart", icon = "🌷", description = "A little wooden cart spilling over with tulips.", price = 180, comfort = 3, limited = false },
	{ id = "OwlPerch", name = "Owl on a Perch", icon = "🦉", description = "A sleepy brown owl who blinks at customers.", price = 160, comfort = 3, limited = false },
	{ id = "CandyToadstools", name = "Candy Toadstools", icon = "🍭", description = "Sugar-pink mushrooms you could almost eat.", price = 120, comfort = 2, limited = false },

	-- Limited editions (turn up at random stalls when the market restocks)
	{ id = "MoonLantern", name = "Crescent Moon Lantern", icon = "🌙", description = "A lantern holding a sliver of real moonlight.", price = 320, comfort = 6, limited = true },
	{ id = "FairyHouse", name = "Fairy Stump House", icon = "🏡", description = "A tiny door and windows in an old tree stump. Someone lives here.", price = 380, comfort = 7, limited = true },
	{ id = "StarJar", name = "Jar of Fallen Stars", icon = "✨", description = "Caught on a clear night. They hum a little.", price = 300, comfort = 6, limited = true },
	{ id = "SnowGlobe", name = "Winter Snow Globe", icon = "❄️", description = "A snowy cottage under glass. It's always snowing inside.", price = 350, comfort = 6, limited = true },
	{ id = "PumpkinCoach", name = "Tiny Pumpkin Coach", icon = "🎃", description = "A pumpkin carriage, just the right size for a mouse.", price = 420, comfort = 8, limited = true },
}

local byId: { [string]: Decoration } = {}
local everyday: { Decoration } = {}
local limited: { Decoration } = {}
for _, item in list do
	byId[item.id] = item
	table.insert(if item.limited then limited else everyday, item)
end

return table.freeze({
	List = list,
	ById = byId,
	Everyday = everyday,
	Limited = limited,
	Spots = 6, -- how many decorations can be set out in a cottage at once
})
