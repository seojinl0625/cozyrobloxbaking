--!strict
-- Client entry point: shows the bakery UI and forwards button presses to the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))
local BakeryUI = require(script.Parent:WaitForChild("UI"):WaitForChild("BakeryUI"))
local World = require(script.Parent:WaitForChild("World"))
local Prompts = require(script.Parent:WaitForChild("Prompts"))
local Gestures = require(script.Parent:WaitForChild("Gestures"))
local Tutorial = require(script.Parent:WaitForChild("Tutorial"))

local remotes = ReplicatedStorage:WaitForChild(Constants.RemotesFolderName)
local requestRemote = remotes:WaitForChild("Request") :: RemoteFunction
local stateEvent = remotes:WaitForChild("State") :: RemoteEvent
local openPanel = remotes:WaitForChild("OpenPanel") :: RemoteEvent
local notify = remotes:WaitForChild("Notify") :: RemoteEvent

-- Actions whose good news is worth a note. Everything else shows its result in the
-- world or in the open tab, so only a problem gets a note.
local ANNOUNCE = {
	ClearBowl = true,
	ClearCase = true,
	DisplayOne = true,
	WaterBed = true,
	HireWorker = true,
	LearnRecipe = true,
	BuyItem = true,
	BuyUpgrade = true,
	BuyMarket = true,
	FillPot = true, -- says what was still missing
}

-- Wait for the reply even if a snapshot or a fast sale frees a slot first.
local pending: {[string]: boolean} = {}
local function request(action: string, a: any?, b: any?)
	if action == "BuyIngredient" or action == "DisplayOne" then
		if pending[action] then
			if action == "DisplayOne" then
				BakeryUI.displayResult(b, false)
				BakeryUI.toast("Still placing a treat. Try again soon.")
			end
			return
		end
		pending[action] = true
	end
	task.spawn(function()
		local ok, success, message = pcall(function()
			return requestRemote:InvokeServer(action, a, b)
		end)
		pending[action] = nil
		if action == "DisplayOne" and BakeryUI.displayResult(b, ok and success == true) then return end
		if action == "Sync" then
			return
		elseif not ok then
			BakeryUI.toast("Couldn't reach the bakery, try again")
		elseif success and (action == "SellExtras" or action == "SellAll" or action == "BuyIngredient") and message then
			BakeryUI.receipt(message)
		elseif success and action == "HarvestAll" and message then
			BakeryUI.harvest(message)
		elseif success and action == "GrantWish" and message then
			BakeryUI.wishThanks(message)
		elseif message and (not success or ANNOUNCE[action] or message:find(Constants.EnchantedIcon, 1, true)) then
			BakeryUI.toast(message)
		elseif not success then
			BakeryUI.toast("That didn't work")
		end
	end)
end

BakeryUI.init(request)
Tutorial.start(request, BakeryUI.hud())
local window = BakeryUI.window()
window:GetPropertyChangedSignal("Visible"):Connect(function()
	Tutorial.setVisible(not window.Visible)
end)
World.start(Prompts, window)
Prompts.start(BakeryUI.hud())
Gestures.start()

stateEvent.OnClientEvent:Connect(function(snapshot)
	BakeryUI.setState(snapshot)
	Tutorial.update(snapshot)
end)

openPanel.OnClientEvent:Connect(function(panelId: string, stallId: string?, order: ProximityPrompt?)
	if panelId == "OrderGuide" then
		if order and stallId then BakeryUI.orderGuide(stallId, order) end
	elseif panelId == "Display" then
		-- A fresh visit to the counter clears any previous case choice.
		BakeryUI.open(panelId, tonumber(stallId or "") or 0)
	elseif panelId == "Market" then
		BakeryUI.openMarket(stallId)
	elseif panelId == "Garden" then
		BakeryUI.openGarden(stallId == "GardenBeds")
	elseif panelId == "Pantry" and stallId then
		BakeryUI.openPantry(stallId)
	else
		BakeryUI.open(panelId)
	end
end)

notify.OnClientEvent:Connect(function(message: string, treatIcon: string?, saleAmount: number?, harvest: boolean?)
	if harvest then
		BakeryUI.harvest(message)
	elseif treatIcon and saleAmount then
		BakeryUI.saleStamp(treatIcon, saleAmount)
	elseif treatIcon then
		BakeryUI.firstSale(message, treatIcon)
	else
		BakeryUI.toast(message)
	end
end)

-- The first snapshot may have fired before we connected; ask again.
request("Sync")
