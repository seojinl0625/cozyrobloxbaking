--!strict
-- Shop workers you can hire with glimmer. Each is an original woodland character in a
-- cute apron with one job they do for you while you're busy (Services/Workers runs
-- them every few seconds; World/Characters draws them; Services/Plots stands them in
-- your cottage once hired).

export type Worker = {
	id: string,
	name: string,
	role: string,
	icon: string,
	skill: string,
	greeting: string,
	findHint: string,
	price: number,
	-- Where they stand in the cottage (cottage-local) and what they face.
	position: Vector3,
	facing: Vector3,
}

local FIRST_TURN_SECONDS = 10
local list: { Worker } = {
	{
		id = "Apprentice",
		name = "Maple",
		findHint = "Maple mixes at the pot.",
		greeting = "I mix and pour! Pick a recipe and I’ll wait for you.",
		role = "Baker's Apprentice",
		icon = "🍳",
		skill = ("Mixes and pours. Waits while you pick. At the pot or oven, you get %d seconds to pour first."):format(FIRST_TURN_SECONDS),
		price = 400,
		position = Vector3.new(-21, 0, -3),
		facing = Vector3.new(-1, 0, 0),
	},
	{
		id = "OvenKeeper",
		name = "Ember",
		findHint = "Ember takes treats out of the oven.",
		greeting = "Ding! I take hot treats out of the oven for you.",
		role = "Oven Keeper",
		icon = "🧤",
		skill = ("Takes treats out for you. At the pot or oven, you get %d seconds to collect first."):format(FIRST_TURN_SECONDS),
		price = 300,
		position = Vector3.new(-21, 0, 4),
		facing = Vector3.new(-1, 0, 0),
	},
	{
		id = "Shopkeeper",
		name = "Clementine",
		findHint = "Clementine fills the glass cases.",
		greeting = "I fill your cases. I leave gold treats in your bag!",
		role = "Shopkeeper",
		icon = "🍰",
		skill = "Fills cases with regular treats. Saves a spot for the treat you hold.",
		price = 350,
		position = Vector3.new(-3, 0, 1),
		facing = Vector3.new(0, 0, 1),
	},
	{
		id = "Cashier",
		name = "Bramble",
		findHint = "Bramble serves guests at the counter.",
		greeting = "I serve guests. You choose who gets your gold treats!",
		role = "Cashier",
		icon = "🔔",
		skill = ("Serves regular treats. Nearby? You get %d seconds to serve first."):format(FIRST_TURN_SECONDS),
		price = 600,
		position = Vector3.new(4, 0, 1),
		facing = Vector3.new(0, 0, 1),
	},
	{
		id = "Gardener",
		name = "Fern",
		findHint = "Fern picks crops in the garden.",
		greeting = "I pick crops and spend Glimmer on seeds. I save enough for your chosen bake first.",
		role = "Gardener",
		icon = "🌱",
		skill = ("Nearby? Pick first for %d seconds. Fern saves room and Glimmer for your recipe."):format(FIRST_TURN_SECONDS),
		price = 500,
		position = Vector3.new(43.5, 0, 22),
		facing = Vector3.new(0, 0, 1),
	},
	{
		id = "Crier",
		name = "Wren",
		findHint = "Wren rings a bell by the gate.",
		greeting = "I ring my bell to bring more visitors to your bakery!",
		role = "Town Crier",
		icon = "📣",
		skill = "Rings a bell by your gate so visitors come 25% more often.",
		price = 800,
		position = Vector3.new(-7, 0, 44),
		facing = Vector3.new(0, 0, 1),
	},
}

local byId: { [string]: Worker } = {}
for _, worker in list do
	byId[worker.id] = worker
end

-- Lifetime collections already include earlier visits and multi-oven batches.
-- Buying a machine upgrade cannot change the baker's personal level.
local HIRE_LEVEL = 11
local function level(data: any): number
	local baked = data.stats and data.stats.baked
	if type(baked) ~= "number" or baked < 0 or baked % 1 ~= 0 then return 1 end
	return 1 + baked
end

local function countHired(data: any): number
	local count = 0
	for _, worker in list do
		if data.workers and data.workers[worker.id] == true then count += 1 end
	end
	return count
end

-- One goal for the level notice, Plans and Staff, including older teams.
-- Keep the roster order as the tiebreaker without sorting the shared list.
local function cheapestAvailable(data: any): Worker?
	local best: Worker? = nil
	for _, worker in list do
		if data.workers and data.workers[worker.id] == true then continue end
		if not best or worker.price < best.price then best = worker end
	end
	return best
end

local function canHire(data: any): boolean
	return level(data) >= HIRE_LEVEL and data.upgrades.HireTeam == 1
end

return table.freeze({
	HireLevel = HIRE_LEVEL,
	FirstTurnSeconds = FIRST_TURN_SECONDS,
	level = level,
	countHired = countHired,
	cheapestAvailable = cheapestAvailable,
	canHire = canHire,
	List = list,
	ById = byId,
	CrierBoost = 1.25,
})
