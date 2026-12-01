--!strict
-- Client-side touches on the world:
--  * a gentle twinkle on some of the cabin's fairy lights
--  * hides the "Mix batter" / "Bake" prompts on other players' kitchens, so you only
--    see your own (the server checks ownership too)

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

local function gatePrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local holder = prompt.Parent
	local owner = if holder then holder:GetAttribute("Owner") else nil
	if owner ~= nil and owner ~= Players.LocalPlayer.UserId then
		(prompt :: ProximityPrompt).Enabled = false
	end
end

function World.start()
	for _, bulb in CollectionService:GetTagged(Constants.FairyBulbTag) do
		twinkle(bulb)
	end
	CollectionService:GetInstanceAddedSignal(Constants.FairyBulbTag):Connect(twinkle)

	local function watchKitchens(folder: Instance)
		for _, descendant in folder:GetDescendants() do
			gatePrompt(descendant)
		end
		folder.DescendantAdded:Connect(gatePrompt)
	end
	task.spawn(function()
		watchKitchens(Workspace:WaitForChild(Constants.KitchensFolderName))
	end)
end

return World
