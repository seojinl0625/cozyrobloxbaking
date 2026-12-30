--!strict
local CART_REACH = 7

-- The wagon has seven prompts but only one checkout. Pick the same
-- visible part from either side of the counter, even on an exact tie.
local function cartTarget(root: BasePart, parts: {Instance}, world: Instance, requested: string?): (BasePart?, BasePart?)
	local nearest: BasePart? = nil
	local item: BasePart? = nil
	local distance, order = math.huge, math.huge
	for _, part in parts do
		if not part:IsA("BasePart") or not part:IsDescendantOf(world)
			or part:GetAttribute("BakeryStation") ~= "CartItem" or part:GetAttribute("Hidden")
			or part:GetAttribute("Owner") ~= nil then continue end
		local index = part:GetAttribute("CartIndex")
		if type(index) ~= "number" then continue end
		local gap = (part.Position - root.Position).Magnitude
		if gap < distance or (gap == distance and index < order) then
			nearest, distance, order = part, gap, index
		end
		if requested and part:GetAttribute("IngredientId") == requested then item = part end
	end
	return nearest, if distance <= CART_REACH then item else nil
end

-- A streaming shelf may have its station tag before its slot counts.
-- Unknown capacity comes after a confirmed opening but before a full case.
local function caseHasRoom(holder: Instance): boolean?
	local filled, slots = holder:GetAttribute("CaseFilled"), holder:GetAttribute("CaseSlots")
	if type(filled) ~= "number" or type(slots) ~= "number" then return nil end
	return filled < slots
end

local function caseTarget(root: BasePart?, parts: {Instance}, world: Instance, owner: number,
	openCases: {[number]: boolean}?): BasePart?
	local best: BasePart? = nil
	local rank, distance, order = math.huge, math.huge, math.huge
	for _, part in parts do
		if not part:IsA("BasePart") or not part:IsDescendantOf(world)
			or part:GetAttribute("BakeryStation") ~= "Case" or part:GetAttribute("Hidden")
			or part:GetAttribute("Owner") ~= owner then continue end
		-- Sell has a stock snapshot. Avoid sending a baker back to a case
		-- that looks empty only because its physical count is still loading.
		local index = part:GetAttribute("CaseIndex") or math.huge
		local room = caseHasRoom(part)
		if openCases and (not openCases[index] or room ~= true) then continue end
		local priority = if room then 0 elseif room == nil then 1 else 2
		local gap = if root then (part.Position - root.Position).Magnitude else 0
		if priority < rank or (priority == rank and (gap < distance or (gap == distance and index < order))) then
			best, rank, distance, order = part, priority, gap, index
		end
	end
	return best
end

-- Check again at touch time in case the camera turned since Heartbeat.
local function guestOnScreen(camera: Camera?, holder: BasePart): boolean
	if not camera then return false end
	local point, visible = camera:WorldToViewportPoint(holder.Position)
	return visible and point.Z > 0
end

-- The oven sign and the server use the same action and tray count.
local function ovenAction(ready: number, baking: number, capacity: number, batter: number): string
	if ready > 1 then return ("Collect all (%d)"):format(ready) end
	if ready == 1 then return "Collect 1" end
	if batter > 0 and baking < capacity then return ("Bake %d"):format(math.min(batter, capacity - baking)) end
	return if baking > 0 then "Peek inside" else "Check oven"
end

return table.freeze({
	ovenAction = ovenAction,
	guestOnScreen = guestOnScreen,
	caseTarget = caseTarget,
	caseHasRoom = caseHasRoom,
	CartReach = CART_REACH,
	cartTarget = cartTarget,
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
	-- Both machines face local -Z. The kitchen wall is behind them.
	atWorktop = function(root: BasePart, machine: BasePart): boolean
		return machine.CFrame:PointToObjectSpace(root.Position).Z <= 1
	end,
	-- The prompt ranges overlap in small kitchens. Pick one side of the worktop.
	closestMachine = function(root: BasePart, pot: BasePart, oven: BasePart): BasePart
		return if (root.Position - pot.Position).Magnitude <= (root.Position - oven.Position).Magnitude then pot else oven
	end,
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
	StationTag = "CozyBakeryStation",
	StallTag = "CozyBakeryStall",
	FairyBulbTag = "FairyBulb",
})
