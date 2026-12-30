--!strict
-- Day and night over the village. A long day (Constants.DaySeconds) and a short night
-- (Constants.NightSeconds), looping forever. The sun and sky follow Lighting.ClockTime,
-- and the ambient light, haze and fog colours ease between day and night.
--
-- At night the shop is closed: no customers come and the shop window doesn't sell
-- (see Customers and Bakery). The garden keeps growing, ovens keep baking, and you can
-- still buy and arrange decorations.
--
-- The client reads two attributes on Workspace for the HUD clock:
--   IsNight      (boolean)
--   PhaseEndsAt  (number, in Workspace:GetServerTimeNow() time)

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))

local DAY = Constants.DaySeconds
local NIGHT = Constants.NightSeconds
local CYCLE = DAY + NIGHT
local SUNRISE, SUNSET = 6.5, 18.5 -- ClockTime at the start of day and of night

-- Light at full day and full night; dawn and dusk are in between.
local DAY_LOOK = {
	brightness = 2.2,
	ambient = Color3.fromRGB(150, 132, 120),
	outdoor = Color3.fromRGB(170, 156, 150),
	haze = Color3.fromRGB(236, 222, 214),
	decay = Color3.fromRGB(196, 170, 160),
}
local NIGHT_LOOK = {
	brightness = 0.8,
	ambient = Color3.fromRGB(92, 82, 120),
	outdoor = Color3.fromRGB(96, 92, 150),
	haze = Color3.fromRGB(120, 112, 170),
	decay = Color3.fromRGB(64, 56, 112),
}

local DayNight = {}

local started = os.clock()
local night = false
local listeners: { (boolean) -> () } = {}

-- 0 at full day, 1 at full night, easing through dawn and dusk.
local function darkness(clockTime: number): number
	local c = clockTime % 24
	if c >= 8 and c <= 17 then
		return 0
	elseif c >= 19.5 or c <= 5 then
		return 1
	elseif c > 17 then
		return (c - 17) / 2.5
	end
	return 1 - (c - 5) / 3
end

local function applyLook(clockTime: number)
	local t = darkness(clockTime)
	t = t * t * (3 - 2 * t) -- smoothstep
	Lighting.ClockTime = clockTime % 24
	Lighting.Brightness = DAY_LOOK.brightness + (NIGHT_LOOK.brightness - DAY_LOOK.brightness) * t
	Lighting.Ambient = DAY_LOOK.ambient:Lerp(NIGHT_LOOK.ambient, t)
	Lighting.OutdoorAmbient = DAY_LOOK.outdoor:Lerp(NIGHT_LOOK.outdoor, t)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Color = DAY_LOOK.haze:Lerp(NIGHT_LOOK.haze, t)
		atmosphere.Decay = DAY_LOOK.decay:Lerp(NIGHT_LOOK.decay, t)
		atmosphere.Density = 0.22 + 0.14 * t
	end
end

-- Every "Open"/"Closed" board in the village (see BuildBakery's openSign).
local function updateOpenSigns()
	for _, d in Workspace:GetDescendants() do
		if d:IsA("TextLabel") and d.Name == "OpenSignText" then
			d.Text = if night then "Closed\nfor the night" else "Open!"
			d.TextColor3 = if night then Color3.fromRGB(220, 210, 255) else Color3.fromRGB(253, 239, 206) -- moonlit lilac / sign cream
		end
	end
end

function DayNight.isNight(): boolean
	return night
end

-- Called with true at nightfall and false at sunrise.
function DayNight.onChanged(callback: (boolean) -> ())
	table.insert(listeners, callback)
end

function DayNight.start()
	started = os.clock()
	local lastNight: boolean? = nil
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.1 then
			return
		end
		accumulator = 0
		local t = (os.clock() - started) % CYCLE
		local clockTime, remaining
		if t < DAY then
			night = false
			clockTime = SUNRISE + (SUNSET - SUNRISE) * (t / DAY)
			remaining = DAY - t
		else
			night = true
			clockTime = SUNSET + (24 - SUNSET + SUNRISE) * ((t - DAY) / NIGHT)
			remaining = CYCLE - t
		end
		applyLook(clockTime)
		if night ~= lastNight then
			lastNight = night
			-- Clients count down from a shared deadline. Only publish the
			-- pair at startup, sunrise and sunset, independently of lighting.
			Workspace:SetAttribute("PhaseEndsAt", Workspace:GetServerTimeNow() + remaining)
			Workspace:SetAttribute("IsNight", night)
			updateOpenSigns()
			for _, callback in listeners do
				task.spawn(callback, night)
			end
		end
	end)
end

return DayNight
