--!strict
-- Client entry point: shows the bakery UI and forwards button presses to the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))
local BakeryUI = require(script.Parent:WaitForChild("UI"):WaitForChild("BakeryUI"))

local remotes = ReplicatedStorage:WaitForChild(Constants.RemotesFolderName)
local requestRemote = remotes:WaitForChild("Request") :: RemoteFunction
local stateEvent = remotes:WaitForChild("State") :: RemoteEvent
local openPanel = remotes:WaitForChild("OpenPanel") :: RemoteEvent

local function request(action: string, a: any?, b: any?)
	task.spawn(function()
		local ok, success, message = pcall(function()
			return requestRemote:InvokeServer(action, a, b)
		end)
		if action == "Sync" then
			return
		elseif not ok then
			BakeryUI.toast("Couldn't reach the bakery, try again")
		elseif message then
			BakeryUI.toast(message)
		elseif not success then
			BakeryUI.toast("That didn't work")
		end
	end)
end

BakeryUI.init(request)

stateEvent.OnClientEvent:Connect(function(snapshot)
	BakeryUI.setState(snapshot)
end)

openPanel.OnClientEvent:Connect(function(panelId: string)
	BakeryUI.open(panelId)
end)

-- The first snapshot may have fired before we connected; ask again.
request("Sync")
