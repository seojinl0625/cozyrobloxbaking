--!strict
-- Things to buy for your cottage with glimmer: furniture that appears in a fixed spot,
-- and rooms that expand the cottage. Everything adds Comfort; Comfort brings
-- customers more often and makes them tip more. Rooms with tables add seats, so more
-- customers can wait at once.

local Decor = require(script.Parent:WaitForChild("Decor"))

export type Item = {
	id: string,
	kind: "Furniture" | "Room",
	name: string,
	icon: string,
	description: string,
	price: number,
	comfort: number,
	seats: number?,
}

local list: { Item } = {
	-- Furniture
	{ id = "SleepyCat", kind = "Furniture", name = "Sleepy Cat Basket", icon = "🐈", description = "A ginger cat curled up by the fire.", price = 60, comfort = 2 },
	{ id = "LemonTree", kind = "Furniture", name = "Potted Lemon Tree", icon = "🍋", description = "Bright and fresh by the front window.", price = 90, comfort = 1 },
	{ id = "Armchair", kind = "Furniture", name = "Fireside Armchair", icon = "🛋️", description = "A squashy chair and reading lamp by the hearth.", price = 120, comfort = 2 },
	{ id = "Bookshelf", kind = "Furniture", name = "Storybook Shelf", icon = "📚", description = "Old fairy-tale books with cracked spines.", price = 150, comfort = 2 },
	{ id = "CafeTable", kind = "Furniture", name = "Café Table", icon = "☕", description = "A little table for two. One more customer can wait.", price = 180, comfort = 3, seats = 1 },
	{ id = "Clock", kind = "Furniture", name = "Grandfather Clock", icon = "🕰️", description = "Tick, tock. Very reassuring.", price = 200, comfort = 2 },
	{ id = "Chandelier", kind = "Furniture", name = "Candle Chandelier", icon = "🕯️", description = "A wheel of warm candles over the room.", price = 260, comfort = 3 },

	-- Rooms (cottage expansions)
	{ id = "Loft", kind = "Room", name = "Reading Loft", icon = "🪜", description = "Stairs up to a cosy loft with cushions and books.", price = 900, comfort = 4 },
	{ id = "Sunroom", kind = "Room", name = "Glass Sunroom", icon = "🪴", description = "A bright glasshouse café off the side. Two more customers can wait.", price = 1500, comfort = 5, seats = 2 },
	{ id = "TeaRoom", kind = "Room", name = "Garden Tea Room", icon = "🫖", description = "A whole new room with a tea table. Two more customers can wait.", price = 3000, comfort = 6, seats = 2 },
}

local byId: { [string]: Item } = {}
for _, item in list do
	byId[item.id] = item
end

local Shop = {
	List = list,
	ById = byId,
	BaseSeats = 2, -- customers that can wait at once with no extra seating
}

-- Comfort from furniture and rooms you own, plus decorations you have set out.
function Shop.comfort(owned: { [string]: boolean }, shownDecor: { string }?): number
	local total = 0
	for id in owned do
		local item = byId[id]
		if item then
			total += item.comfort
		end
	end
	if shownDecor then
		for _, id in shownDecor do
			local decoration = Decor.ById[id]
			if decoration then
				total += decoration.comfort
			end
		end
	end
	return total
end

function Shop.seats(owned: { [string]: boolean }): number
	local total = Shop.BaseSeats
	for id in owned do
		local item = byId[id]
		if item and item.seats then
			total += item.seats
		end
	end
	return total
end

return table.freeze(Shop)
