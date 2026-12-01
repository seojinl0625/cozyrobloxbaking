--!strict
-- The storybook folk who leave wish letters at the wishing well.
-- A wish reads: "<amount> <treat> <reason>", e.g. "2 Starberry Tartlets for my royal pond banquet".

export type Customer = {
	id: string,
	name: string,
	icon: string,
	about: string,
	reasons: { string },
}

local list: { Customer } = {
	{ id = "Puddle", name = "Sir Puddle", icon = "🐸", about = "a frog who swears he is a prince", reasons = { "for my royal pond banquet", "to prove I'm a prince, really" } },
	{ id = "Pip", name = "Pip the Mouse Knight", icon = "🐭", about = "very small, very brave", reasons = { "for the long quest ahead", "to share with my trusty snail" } },
	{ id = "MothQueen", name = "The Moth Queen", icon = "🦋", about = "rules the lantern court", reasons = { "for my lantern court", "for a moonlit ball" } },
	{ id = "Bramble", name = "Old Bramble", icon = "🧙", about = "a hedge witch with a sweet tooth", reasons = { "to sweeten a grumpy spell", "for my cauldron club" } },
	{ id = "Wren", name = "Granny Wren", icon = "🐦", about = "knits scarves for the whole wood", reasons = { "for the nestlings", "for tea with the owls" } },
	{ id = "Bruin", name = "Bruin", icon = "🐻", about = "a sleepy bear", reasons = { "before my long winter nap", "because I smelled them from my cave" } },
	{ id = "Nettle", name = "Nettle", icon = "🧚", about = "a pixie courier", reasons = { "for a midnight delivery", "to bribe a grumpy dragon" } },
	{ id = "Thistledown", name = "Lady Thistledown", icon = "👑", about = "a princess who ran away to the woods", reasons = { "for a secret picnic", "so no one at the castle finds out" } },
	{ id = "Mossback", name = "Mossback", icon = "🪨", about = "a shy troll who lives under the bridge", reasons = { "so travellers will like me", "to say sorry for the toll" } },
}

local byId: { [string]: Customer } = {}
for _, customer in list do
	byId[customer.id] = customer
end

return {
	List = list,
	ById = byId,
}
