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
	HireWorker = true,
	LearnRecipe = true,
	BuyItem = true,
	BuyUpgrade = true,
	GrantWish = true,
	BuyMarket = true,
	FillPot = true, -- says what was still missing
}

local function request(action: string, a: any?, b: any?)
	task.spawn(function()
		local ok, success, message = pcall(function()
			return requestRemote:InvokeServer(action, a, b)
		end)
		if action == "Sync" then
			return
		elseif not ok then
			BakeryUI.toast("Couldn't reach the bakery, try again")
		elseif message and (not success or ANNOUNCE[action] or message:find(Constants.EnchantedIcon, 1, true)) then
			BakeryUI.toast(message)
		elseif not success then
			BakeryUI.toast("That didn't work")
		end
	end)
end

BakeryUI.init(request)
Tutorial.start(request, BakeryUI.hud())
World.start()
Prompts.start()
Gestures.start()

stateEvent.OnClientEvent:Connect(function(snapshot)
	BakeryUI.setState(snapshot)
	Tutorial.update(snapshot)
end)

openPanel.OnClientEvent:Connect(function(panelId: string, stallId: string?)
	if panelId == "Market" then
		BakeryUI.openMarket(stallId)

	else
		BakeryUI.open(panelId)
	end
end)

notify.OnClientEvent:Connect(function(message: string)
	BakeryUI.toast(message)
end)

-- The first snapshot may have fired before we connected; ask again.
request("Sync")
