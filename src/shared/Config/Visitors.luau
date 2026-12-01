--!strict
-- Fairy-tale folk who walk into your cottage to buy treats. These are old public-domain
-- story archetypes in this game's own look (built from parts in World/Characters).

export type Visitor = {
	id: string,
	name: string,
	icon: string,
	greeting: string,
	thanks: string,
}

local list: { Visitor } = {
	{ id = "RedHood", name = "Little Red Hood", icon = "🧺", greeting = "Something for Grandma's basket, please!", thanks = "Grandma will love this!" },
	{ id = "Woodcutter", name = "The Woodcutter", icon = "🪓", greeting = "A hungry day in the forest. What do you have?", thanks = "That'll keep me chopping till sundown." },
	{ id = "Gingerbread", name = "The Gingerbread Man", icon = "🍪", greeting = "Quick, before the fox sees me!", thanks = "Run, run, as fast as I can!" },
	{ id = "Bear", name = "Little Bear", icon = "🐻", greeting = "Not too hot, not too cold, please.", thanks = "Just right!" },
	{ id = "FrogPrince", name = "The Frog Prince", icon = "🐸", greeting = "A royal treat for a royal frog!", thanks = "Ribbit! Most excellent." },
	{ id = "Godmother", name = "The Fairy Godmother", icon = "🪄", greeting = "Oh my stars, something sweet, dear?", thanks = "How simply magical!" },
	{ id = "PussInBoots", name = "Puss in Boots", icon = "🐱", greeting = "A treat for a cat of distinction.", thanks = "Magnifique!" },
	{ id = "Goldilocks", name = "Goldilocks", icon = "👧", greeting = "I promise I won't eat anyone else's.", thanks = "This one is just right!" },
}

local byId: { [string]: Visitor } = {}
for _, visitor in list do
	byId[visitor.id] = visitor
end

return {
	List = list,
	ById = byId,
}
