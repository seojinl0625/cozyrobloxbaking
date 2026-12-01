--!strict
-- Baking moves. When a player mixes batter, their avatar stirs with a big wooden
-- spoon; when they pour batter into an oven, they tip a ceramic batter jug with a
-- glowing stream of batter. The prop is a real object welded to the avatar's right
-- hand (made here, so everyone sees it); the arm movement is done on every client
-- by client/Gestures, which moves the shoulder (and wrist) joints for a few seconds.
-- No animation assets need uploading.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))
local Build = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Build"))

export type Kind = "Stir" | "Pour"

local Gestures = {}

Gestures.Durations = { Stir = 3, Pour = 2.2 }

local remote: RemoteEvent? = nil
local busy: { [Player]: boolean } = {}

local function rightHand(character: Model): BasePart?
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	return if hand and hand:IsA("BasePart") then hand else nil
end

local function weldAll(model: Model, hand: BasePart)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = hand
			weld.Part1 = d
			weld.Parent = d
		end
	end
end

-- A big wooden spoon held bowl-down, as if stirring a pot.
local function spoon(hand: BasePart): Model
	local model = Instance.new("Model")
	model.Name = "StirringSpoon"
	local grip = hand.CFrame * CFrame.new(0, -hand.Size.Y / 2, 0)
	Build.part(model, "SpoonHandle", Vector3.new(0.22, 2.6, 0.22), grip * CFrame.new(0, -0.9, -0.2) * CFrame.Angles(math.rad(-20), 0, 0), Palette.Oak, Enum.Material.Wood)
	Build.ball(model, "SpoonBowl", Vector3.new(0.6, 0.3, 0.8), grip * CFrame.new(0, -2.2, -0.65) * CFrame.Angles(math.rad(-20), 0, 0), Palette.Oak, Enum.Material.Wood)
	Build.ball(model, "Batter", Vector3.new(0.45, 0.18, 0.6), grip * CFrame.new(0, -2.15, -0.62) * CFrame.Angles(math.rad(-20), 0, 0), Palette.Dough, Enum.Material.SmoothPlastic)
	weldAll(model, hand)
	return model
end

-- A cream ceramic jug with a pink band, a spout and a glowing stream of batter.
local function jug(hand: BasePart, glow: Color3): Model
	local model = Instance.new("Model")
	model.Name = "BatterJug"
	local grip = hand.CFrame * CFrame.new(0, -hand.Size.Y / 2 - 0.1, -0.5)
	Build.cylinder(model, "JugBody", 1.3, 1.1, grip * CFrame.new(0, -0.2, -0.3), Palette.Frosting, Enum.Material.SmoothPlastic)
	Build.cylinder(model, "JugBand", 0.25, 1.14, grip * CFrame.new(0, -0.05, -0.3), Palette.PinkIcing, Enum.Material.SmoothPlastic)
	Build.cylinder(model, "Batter", 0.05, 0.95, grip * CFrame.new(0, 0.42, -0.3), glow, Enum.Material.Neon)
	Build.part(model, "Spout", Vector3.new(0.35, 0.3, 0.5), grip * CFrame.new(0, 0.35, -0.95) * CFrame.Angles(math.rad(25), 0, 0), Palette.Frosting, Enum.Material.SmoothPlastic)
	Build.part(model, "Handle", Vector3.new(0.15, 0.9, 0.2), grip * CFrame.new(0, -0.15, 0.32), Palette.Frosting, Enum.Material.SmoothPlastic)
	local stream = Build.part(model, "BatterStream", Vector3.new(0.18, 1.6, 0.18), grip * CFrame.new(0, -0.5, -1.15), glow, Enum.Material.Neon)
	stream.Transparency = 0.15
	Build.sparkleEmitter(stream, glow, 6, "BatterSparkle")
	weldAll(model, hand)
	return model
end

-- Plays a move for the player: the prop appears in their hand, every client moves
-- their arm, then the prop goes away. A move already playing isn't restarted.
function Gestures.play(player: Player, kind: Kind, glow: Color3?)
	local character = player.Character
	local hand = character and rightHand(character)
	if busy[player] or not character or not hand then
		return
	end
	busy[player] = true
	local prop = if kind == "Stir" then spoon(hand) else jug(hand, glow or Palette.Dough)
	prop.Parent = character
	if remote then
		remote:FireAllClients(player, kind, Gestures.Durations[kind])
	end
	task.delay(Gestures.Durations[kind], function()
		prop:Destroy()
		busy[player] = nil
	end)
end

function Gestures.start(gestureEvent: RemoteEvent)
	remote = gestureEvent
end

return Gestures
