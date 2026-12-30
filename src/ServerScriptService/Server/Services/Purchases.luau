--!strict
-- Robux purchases: opens Roblox's purchase window and hands over what was paid for.
-- A purchase is acknowledged only after the reward and its receipt are saved together,
-- so a crash or a failed save can neither lose a purchase nor pay it out twice.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Robux = require(Config:WaitForChild("Robux"))
local Ingredients = require(Config:WaitForChild("Ingredients"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))

type Data = PlayerData.Data

local RECEIPTS_KEPT = 50
local PROFILE_WAIT = 60 -- receipts can arrive before the bakery has loaded
local SAVE_TRIES = 3

local Purchases = {}

local allowed: { [Player]: boolean } = {}
local tell: (Player, string) -> () = function() end

-- Glimmer buys ingredients, and any bake may come out Enchanted. Once Glimmer is sold
-- for Robux that counts as a paid random item, which some players may not be offered.
-- They keep the whole game and earn their Glimmer by baking. Unknown means no.
local function checkPolicy(player: Player)
	for try = 1, 3 do
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if player.Parent == nil then return end
		if ok and type(info) == "table" then
			allowed[player] = info.ArePaidRandomItemsRestricted == false
			break
		end
		if RunService:IsStudio() then
			allowed[player] = true
			break
		end
		task.wait(2 * try)
		if player.Parent == nil then return end
	end
	player:SetAttribute(Robux.Attribute, allowed[player] == true)
end

-- Opens the Roblox window. Nothing is granted here: that waits for the receipt.
local function prompt(player: Player, product: Robux.Product): (boolean, string?)
	if not allowed[player] then
		return false, "Robux purchases aren't available for you right now."
	end
	if product.id == 0 then
		return false, "This isn't on sale yet."
	end
	if not PlayerData.canSave(player) then
		return false, "Your bakery can't save right now, so Robux purchases are paused."
	end
	local ok, err = pcall(function()
		MarketplaceService:PromptProductPurchase(player, product.id)
	end)
	if not ok then
		warn("[Purchases] Prompt failed:", err)
		return false, "The shop didn't open. Try again soon."
	end
	return true, nil
end

function Purchases.buyGlimmer(player: Player, key: any): (boolean, string?)
	local product = if type(key) == "string" then Robux.ByKey[key] else nil
	if not product or product.kind ~= "Glimmer" then
		return false, "Unknown pack"
	end
	return prompt(player, product)
end

-- A receipt only names the product, so remember which level it was for. This is part of
-- the save: the receipt may arrive on a later visit.
function Purchases.buyPlan(player: Player, data: Data, upgradeId: any, quote: any): (boolean, string?)
	if type(upgradeId) ~= "string" or not Upgrades.ById[upgradeId] then
		return false, "Unknown upgrade"
	end
	local level = data.upgrades[upgradeId] or 0
	if type(quote) ~= "table" or quote.level ~= level then
		return false, "Check the new upgrade price first."
	end
	local product = Robux.forPlan(upgradeId, Upgrades.costFor(upgradeId, level))
	if not product then
		return false, "Save up Glimmer for this one."
	end
	local before = data.plans[product.key]
	data.plans[product.key] = { id = upgradeId, level = level }
	local ok, message = prompt(player, product)
	if not ok then data.plans[product.key] = before end
	return ok, message
end

local function grant(data: Data, product: Robux.Product): string
	if product.kind == "Plan" then
		local plan = data.plans[product.key]
		data.plans[product.key] = nil
		local upgrade = if plan then Upgrades.ById[plan.id] else nil
		-- Still the same level that was offered? Then build it.
		if plan and upgrade and (data.upgrades[plan.id] or 0) == plan.level
			and Robux.forPlan(plan.id, Upgrades.costFor(plan.id, plan.level)) == product then
			Upgrades.raise(data, plan.id, Ingredients.ById)
			return ("%s %s is ready. Thank you!"):format(upgrade.icon, upgrade.name)
		end
	end
	data.coins += product.glimmer
	return ("+%d Glimmer. Thank you!"):format(product.glimmer)
end

function Purchases.receipt(info: { [string]: any }): Enum.ProductPurchaseDecision
	local later = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then return later end
	local product = Robux.byProductId(info.ProductId)
	if not product then
		warn("[Purchases] No product in Config/Robux has the ID", info.ProductId)
		return later
	end
	local waited = 0
	while not PlayerData.get(player) and player.Parent ~= nil and waited < PROFILE_WAIT do
		waited += task.wait(0.5)
	end
	local data = PlayerData.get(player)
	if not data or not PlayerData.canSave(player) then return later end

	-- No waiting between the check and the grant: the same receipt can be sent twice.
	if not table.find(data.receipts, info.PurchaseId) then
		local message = grant(data, product)
		table.insert(data.receipts, info.PurchaseId)
		while #data.receipts > RECEIPTS_KEPT do
			table.remove(data.receipts, 1)
		end
		PlayerData.changed(player)
		tell(player, message)
	end
	for try = 1, SAVE_TRIES do
		if PlayerData.saveNow(player) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		if try < SAVE_TRIES then task.wait(2 * try) end
	end
	return later
end

-- Start this first: without a receipt handler Roblox marks purchases as delivered.
function Purchases.start(notify: (Player, string) -> ())
	tell = notify
	MarketplaceService.ProcessReceipt = Purchases.receipt
	Players.PlayerAdded:Connect(checkPolicy)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPolicy, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		allowed[player] = nil
	end)
end

return Purchases
