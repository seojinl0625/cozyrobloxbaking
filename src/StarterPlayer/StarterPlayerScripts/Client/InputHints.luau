--!strict
-- Words for "use this" that match how the player is playing: "press E" on a
-- keyboard, "press X" on a gamepad (Roblox's default prompt button, see World/Build),
-- and "tap its bubble" on a phone or tablet. Text written with {e} / {E} / {f} / {F}
-- placeholders gets the right words; InputHints.changed fires when the player
-- switches, so text on screen can be refreshed.

local UserInputService = game:GetService("UserInputService")

local InputHints = {}

export type Kind = string -- "Keyboard", "Gamepad" or "Touch"

local function kindOf(inputType: Enum.UserInputType): Kind?
	if inputType == Enum.UserInputType.Touch then
		return "Touch"
	elseif inputType.Name:sub(1, 7) == "Gamepad" then
		return "Gamepad"
	elseif inputType == Enum.UserInputType.Keyboard or inputType.Name:sub(1, 5) == "Mouse" then
		return "Keyboard"
	end
	return nil
end

local function startingKind(): Kind
	local kind = kindOf(UserInputService:GetLastInputType())
	if kind then
		return kind
	end
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "Touch" else "Keyboard"
end

local current: Kind = startingKind()

local changedEvent = Instance.new("BindableEvent")
InputHints.changed = changedEvent.Event

UserInputService.LastInputTypeChanged:Connect(function(inputType: Enum.UserInputType)
	local kind = kindOf(inputType)
	if kind and kind ~= current then
		current = kind :: Kind
		changedEvent:Fire(kind)
	end
end)

function InputHints.kind(): Kind
	return current
end

-- "press E" (the quick action at a station) in the player's own input.
function InputHints.use(): string
	if current == "Gamepad" then
		return "press X"
	elseif current == "Touch" then
		return "tap its bubble"
	end
	return "press E"
end

-- "press F" (the station's menu).
function InputHints.menu(): string
	if current == "Gamepad" then
		return "press Y"
	elseif current == "Touch" then
		return "tap its lower bubble"
	end
	return "press F"
end

-- How to close a menu.
function InputHints.close(): string
	if current == "Gamepad" then
		return "B closes"
	elseif current == "Touch" then
		return "tap ✕ to close"
	end
	return "Backspace closes"
end

local function capital(text: string): string
	return text:sub(1, 1):upper() .. text:sub(2)
end

function InputHints.format(text: string): string
	return (
		text:gsub("{e}", InputHints.use())
			:gsub("{E}", capital(InputHints.use()))
			:gsub("{f}", InputHints.menu())
			:gsub("{F}", capital(InputHints.menu()))
	)
end

-- Server messages are written for keyboards ("Press E at the mixing pot"); reword them.
function InputHints.reword(message: string): string
	if current == "Keyboard" then
		return message
	end
	return (message:gsub("Press E", capital(InputHints.use())):gsub("press E", InputHints.use()))
end

return InputHints
