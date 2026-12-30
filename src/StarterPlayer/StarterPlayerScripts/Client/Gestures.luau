--!strict
-- Moves an avatar's arm for the baking moves the server announces (see
-- server/Services/Gestures): a circling stir, and a lift-and-tip pour. It works by
-- nudging the shoulder and wrist joints (Motor6D.C0) on every client for a few
-- seconds, on top of whatever animation is playing, then putting them back.
-- Works for R15 and R6 avatars.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Gestures = {}

local playing: { [Model]: boolean } = {}

local function joint(character: Model, partName: string, jointName: string): Motor6D?
	local holder = character:FindFirstChild(partName)
	local motor = holder and holder:FindFirstChild(jointName)
	return if motor and motor:IsA("Motor6D") then motor else nil
end

local function play(player: Player, kind: string, duration: number)
	local character = player.Character
	if not character or playing[character] then
		return
	end
	local shoulder = joint(character, "RightUpperArm", "RightShoulder") or joint(character, "Torso", "Right Shoulder")
	if not shoulder then
		return
	end
	local isR6 = shoulder.Name == "Right Shoulder"
	local wrist = joint(character, "RightHand", "RightWrist")
	local shoulderC0 = shoulder.C0
	local wristC0 = if wrist then wrist.C0 else nil
	playing[character] = true

	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if t >= duration or not shoulder.Parent then
			connection:Disconnect()
			shoulder.C0 = shoulderC0
			if wrist and wristC0 then
				wrist.C0 = wristC0
			end
			playing[character] = nil
			return
		end
		-- Ease in and out over the first and last 0.3 seconds.
		local blend = math.min(1, t / 0.3, (duration - t) / 0.3)
		local lift, swing, roll = 0, 0, 0
		local tip = 0
		if kind == "Stir" then
			-- Arm forward and down into the pot, circling.
			lift = -1.0
			swing = math.cos(t * 7) * 0.35
			roll = math.sin(t * 7) * 0.25
		else
			-- Lift the jug out in front, then tip it over.
			lift = -1.35
			tip = math.min(1, t / (duration * 0.5)) * 1.3
		end
		if isR6 then
			-- R6 shoulders turn about their own X axis differently; this reads the same.
			shoulder.C0 = shoulderC0 * CFrame.Angles(0, 0, -lift * blend) * CFrame.Angles(swing * blend, 0, 0) * CFrame.Angles(0, roll * blend - tip * blend * 0.6, 0)
		else
			shoulder.C0 = shoulderC0 * CFrame.Angles(lift * blend, swing * blend, roll * blend)
			if wrist and wristC0 then
				wrist.C0 = wristC0 * CFrame.Angles(0, 0, -tip * blend)
			end
		end
	end)
end

function Gestures.start()
	local remotes = ReplicatedStorage:WaitForChild("BakeryRemotes")
	local event = remotes:WaitForChild("Gesture") :: RemoteEvent
	event.OnClientEvent:Connect(function(player: Player, kind: string, duration: number)
		play(player, kind, duration)
	end)
end

return Gestures
