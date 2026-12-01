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
	price: number,
	-- Where they stand in the cottage (cottage-local) and what they face.
	position: Vector3,
	facing: Vector3,
}

local list: { Worker } = {
	{
		id = "Apprentice",
		name = "Pip",
		role = "Baker's Apprentice",
		icon = "🧑‍🍳",
		skill = "Mixes your last recipe whenever the pot is empty, and pours ready batter into free ovens.",
		price = 400,
		position = Vector3.new(-21, 0, -3),
		facing = Vector3.new(-1, 0, 0),
	},
	{
		id = "OvenKeeper",
		name = "Ember",
		role = "Oven Keeper",
		icon = "🧤",
		skill = "Takes finished treats out of the ovens the moment they're done.",
		price = 300,
		position = Vector3.new(-21, 0, 4),
		facing = Vector3.new(-1, 0, 0),
	},
	{
		id = "Shopkeeper",
		name = "Clementine",
		role = "Shopkeeper",
		icon = "🧁",
		skill = "Keeps the glass showcases full from the shop window.",
		price = 350,
		position = Vector3.new(-3, 0, 1),
		facing = Vector3.new(0, 0, 1),
	},
	{
		id = "Cashier",
		name = "Bramble",
		role = "Cashier",
		icon = "🔔",
		skill = "Serves visitors waiting at the counter, if the treat they want is in the shop window.",
		price = 600,
		position = Vector3.new(4, 0, 1),
		facing = Vector3.new(0, 0, 1),
	},
	{
		id = "Gardener",
		name = "Fern",
		role = "Gardener",
		icon = "🌱",
		skill = "Picks ripe crops and plants the same seed again (if you can afford it).",
		price = 500,
		position = Vector3.new(43.5, 0, 22),
		facing = Vector3.new(0, 0, 1),
	},
	{
		id = "Crier",
		name = "Wren",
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

return table.freeze({
	List = list,
	ById = byId,
	CrierBoost = 1.25,
})
