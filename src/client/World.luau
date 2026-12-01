--!strict
-- Client-side touches on the world:
--  * a gentle twinkle on some of the cabin's fairy lights
--  * hides station prompts in other players' cottages, so you only see your own
--    (the server checks ownership too)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))

local World = {}

local rng = Random.new()

local function twinkle(bulb: Instance)
	-- About one bulb in three twinkles, each at its own slow pace.
	if not bulb:IsA("BasePart") or rng:NextNumber() > 0.35 then
		return
	end
	task.delay(rng:NextNumber(0, 3), function()
		local info = TweenInfo.new(rng:NextNumber(0.9, 2.2), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		TweenService:Create(bulb, info, { Transparency = rng:NextNumber(0.35, 0.6) }):Play()
	end)
end

-- Prompts on stations someone else owns (or an empty cottage) are hidden; they come
-- back if the owner changes.
local function gatePrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local holder = prompt.Parent
	if not holder or holder:GetAttribute("BakeryStation") == nil then
		return
	end
	local proximityPrompt = prompt :: ProximityPrompt
	local function update()
		local owner = holder:GetAttribute("Owner")
		local hidden = holder:GetAttribute("Hidden") == true -- shop items not bought yet
		proximityPrompt.Enabled = not hidden and (owner == nil or owner == Players.LocalPlayer.UserId)
	end
	update()
	holder:GetAttributeChangedSignal("Owner"):Connect(update)
	holder:GetAttributeChangedSignal("Hidden"):Connect(update)
end

function World.start()
	for _, bulb in CollectionService:GetTagged(Constants.FairyBulbTag) do
		twinkle(bulb)
	end
	CollectionService:GetInstanceAddedSignal(Constants.FairyBulbTag):Connect(twinkle)

	for _, descendant in Workspace:GetDescendants() do
		gatePrompt(descendant)
	end
	Workspace.DescendantAdded:Connect(gatePrompt)
end

return World
