--!strict
-- Everything sold for Robux. Each entry is a Developer Product made in Creator
-- Dashboard (Monetization > Developer Products). Paste its ID into `id`.
-- While an ID is 0 that product stays hidden in the live game. In Studio it shows
-- with its suggested price so the layout can be checked.
--
-- `robux` is only the suggested price. Players always see and pay the price set on
-- the dashboard.

export type Product = {
	key: string, -- used in saves, so never rename one
	id: number,
	kind: "Glimmer" | "Plan",
	name: string,
	icon: string,
	robux: number,
	-- Glimmer: how much the pack adds. Plan: the most a level may cost in Glimmer to be
	-- sold with this product (also what is paid out if that level is no longer free to buy).
	glimmer: number,
}

local list: { Product } = {
	{ key = "GlimmerPouch", id = 0, kind = "Glimmer", name = "Pouch of Glimmer", icon = "👛", robux = 49, glimmer = 500 },
	{ key = "GlimmerJar", id = 0, kind = "Glimmer", name = "Jar of Glimmer", icon = "🫙", robux = 129, glimmer = 1500 },
	{ key = "GlimmerBasket", id = 0, kind = "Glimmer", name = "Basket of Glimmer", icon = "🧺", robux = 299, glimmer = 4000 },
	{ key = "GlimmerChest", id = 0, kind = "Glimmer", name = "Chest of Glimmer", icon = "🎁", robux = 799, glimmer = 12000 },

	-- The next level of a cottage upgrade, right away. Smallest first.
	{ key = "PlanSmall", id = 0, kind = "Plan", name = "Small Upgrade", icon = "🌱", robux = 19, glimmer = 150 },
	{ key = "PlanMedium", id = 0, kind = "Plan", name = "Medium Upgrade", icon = "🌿", robux = 59, glimmer = 600 },
	{ key = "PlanLarge", id = 0, kind = "Plan", name = "Large Upgrade", icon = "🌷", robux = 149, glimmer = 2000 },
	{ key = "PlanGrand", id = 0, kind = "Plan", name = "Grand Upgrade", icon = "🌳", robux = 449, glimmer = 6500 },
}

local byKey: { [string]: Product } = {}
for _, product in list do
	byKey[product.key] = product
end

local Robux = {
	List = list,
	ByKey = byKey,
	Attribute = "RobuxShop", -- set on a player by the server when they may be offered Robux purchases
}

function Robux.byProductId(id: number): Product?
	if id == 0 then return nil end
	for _, product in list do
		if product.id == id then return product end
	end
	return nil
end

-- The product that covers an upgrade level with this Glimmer cost. Opening hiring is
-- earned by baking, and the very last levels cost more than any product covers.
function Robux.forPlan(upgradeId: string, cost: number?): Product?
	if not cost or upgradeId == "HireTeam" then return nil end
	for _, product in list do
		if product.kind == "Plan" and cost <= product.glimmer then return product end
	end
	return nil
end

return Robux
