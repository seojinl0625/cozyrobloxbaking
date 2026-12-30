--!strict
-- What this player can be offered for Robux, and the live price of each product.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Robux = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Robux"))

local ROBUX_SIGN = utf8.char(0xE002) -- the Robux symbol in Roblox fonts

local RobuxShop = {}

local prices: { [string]: number } = {}
local asked: { [string]: boolean } = {}
local onPrice: () -> () = function() end

function RobuxShop.onPrice(callback: () -> ())
	onPrice = callback
end

local function onSale(product: Robux.Product): boolean
	return product.id ~= 0 or RunService:IsStudio()
end

local function permitted(): boolean
	return Players.LocalPlayer:GetAttribute(Robux.Attribute) == true
end

function RobuxShop.packs(): { Robux.Product }
	local packs = {}
	if permitted() then
		for _, product in Robux.List do
			if product.kind == "Glimmer" and onSale(product) then table.insert(packs, product) end
		end
	end
	return packs
end

-- The product for the next level of an upgrade, if it can be offered.
function RobuxShop.plan(upgradeId: string, cost: number): Robux.Product?
	local product = Robux.forPlan(upgradeId, cost)
	return if product and permitted() and onSale(product) then product else nil
end

-- Prices can differ between players, so always ask Roblox for this player's own.
function RobuxShop.label(product: Robux.Product): string
	local price = if product.id == 0 then product.robux else prices[product.key]
	if price then return ("%s %d"):format(ROBUX_SIGN, price) end
	if not asked[product.key] then
		asked[product.key] = true
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfoAsync(product.id, Enum.InfoType.Product)
			end)
			if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
				prices[product.key] = info.PriceInRobux
				onPrice()
			else
				task.wait(10)
				asked[product.key] = nil -- the next redraw asks again
			end
		end)
	end
	return ROBUX_SIGN .. " Price"
end

return RobuxShop
