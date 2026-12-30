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

local RunService = game:GetService("RunService")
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

-- A short local pour on the dry-to-wet transition. Loading a previously
-- watered bed does not replay it. The server already applied the time saving.
local function sprinkle(soil: BasePart)
	local root = Instance.new("Model")
	root.Name = "GardenShower"
	local can = Instance.new("Model")
	can.Name = "WateringCan"
	can.Parent = root
	local mint = Color3.fromRGB(92, 164, 147)
	local brass = Color3.fromRGB(226, 183, 100)
	local water = Color3.fromRGB(139, 219, 252)
	local function piece(name: string, size: Vector3, at: CFrame, color: Color3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Color = color
		p.Material = Enum.Material.Metal
		p.Size = size
		p.CFrame = at
		p.Parent = can
		return p
	end
	local function tube(name: string, a: Vector3, b: Vector3, width: number, color: Color3)
		local at = CFrame.lookAt((a + b) / 2, b, Vector3.zAxis) * CFrame.Angles(0, math.pi / 2, 0)
		piece(name, Vector3.new((a-b).Magnitude, width, width), at, color).Shape = Enum.PartType.Cylinder
	end
	local up = Vector3.yAxis
	tube("Enamel", -up * 0.52, up * 0.52, 1.12, mint)
	tube("Foot", -up * 0.55, -up * 0.49, 1.16, brass)
	tube("Rim", up * 0.49, up * 0.56, 1.16, brass)
	tube("Opening", up * 0.56, up * 0.57, 0.99, Color3.fromRGB(42, 86, 82))
	local last = Vector3.new(-0.51, 0.4, 0)
	for i = 1, 8 do
		local a = i * math.pi / 8
		local point = Vector3.new(-0.51 - 0.53 * math.sin(a), 0.4 * math.cos(a), 0)
		tube("Handle", last, point, 0.11, mint)
		last = point
	end
	local neck = Vector3.new(1.45, 0.47, 0)
	local tip = Vector3.new(1.65, 0.62, 0)
	tube("Spout", Vector3.new(0.37, -0.34, 0), neck, 0.21, mint)
	tube("Rose", neck, tip, 0.42, brass)
	can.WorldPivot = CFrame.identity

	local drops: {Part} = {}
	for i = 1, 16 do
		local p = piece("Drop", Vector3.new(0.11, 0.23, 0.11), CFrame.identity, water)
		p.Parent = root
		p.Transparency = 1
		p.Material = Enum.Material.SmoothPlastic
		p.CastShadow = false
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		table.insert(drops, p)
	end
	local surface = soil.CFrame * CFrame.new(0, soil.Size.Y / 2, 0)
	local function pose(t: number): CFrame
		local tilt = math.clamp(math.min(t, 1.9 - t) / 0.35, 0, 1)
		local sweep = 1.65 * math.sin((t - 0.88) * 2.9)
		return surface * CFrame.new(-1.7, 3.6, sweep) * CFrame.Angles(0, 0, -1.1 * tilt)
	end
	can:PivotTo(pose(0))
	root.Parent = Workspace
	local elapsed = 0
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed >= 1.9 or not soil.Parent or soil:GetAttribute("Watered") ~= true then
			connection:Disconnect()
			root:Destroy()
			return
		end
		can:PivotTo(pose(elapsed))
		for i, drop in drops do
			local age = (elapsed - 0.35 - i * 0.03) % 0.48
			local start = elapsed - age
			if start < 0.35 or start > 1.4 then
				drop.Transparency = 1
			else
				-- Each drop leaves the moving rose and falls under gravity.
				local from = pose(start) * tip
				local drift = Vector3.new(1.15 + i % 4, -1.2, (i % 5 - 2) * 0.75)
				local point = from + surface:VectorToWorldSpace(drift) * age - up * (10 * age * age)
				drop.Position = point
				drop.Transparency = if point.Y > surface.Position.Y + 0.1 then 0.12 else 1
			end
		end
	end)
end

local function watchBed(soil: BasePart): RBXScriptConnection
	local previous = soil:GetAttribute("Watered")
	return soil:GetAttributeChangedSignal("Watered"):Connect(function()
		local wet = soil:GetAttribute("Watered")
		if previous == false and wet == true then sprinkle(soil) end
		previous = wet
	end)
end

-- Prompts on stations someone else owns (or an empty cottage) are hidden; they come
-- back if the owner changes. The pot and oven are close enough to share
-- a prompt radius. Match the server's choice even when the camera turns.
local machines: { [ProximityPrompt]: BasePart } = {}
-- Each group shares an action key. Pick one reachable part, keeping
-- the quick action and the menu on the same piece of furniture.
type Group = {[ProximityPrompt]: BasePart}
type PromptStatus = {
	caseReady: () -> boolean,
	markedGuest: () -> ProximityPrompt?,
	isShown: (ProximityPrompt) -> boolean,
	shownBillboard: (ProximityPrompt) -> BillboardGui?,
}
local garden: Group = {}
local shop: Group = {}
local guests: Group = {}
local cart: Group = {}
local study: Group = {}
local stalls: Group = {}
local listenersByPrompt: {[ProximityPrompt]: {RBXScriptConnection}} = {}
local function nearest(group: Group, root: BasePart?, orderKey: string?): (BasePart?, number)
	local best: BasePart? = nil
	local distance, order = math.huge, math.huge
	if root then
		for prompt, holder in group do
			local gap = (holder.Position - root.Position).Magnitude
			if gap > prompt.MaxActivationDistance then continue end
			-- The desk, book and room doors share a shortcut. At the
			-- midpoint keep Cottage Plans reachable regardless of camera angle.
			local index = if orderKey then holder:GetAttribute(orderKey) or math.huge
				elseif holder:GetAttribute("BakeryStation") == "Upgrades" then 1 else 2
			if gap < distance or (gap == distance and index < order) then
				best, distance, order = holder, gap, index
			end
		end
	end
	return best, distance
end

local function selectHolder(group: Group, best: BasePart?, waitForTreat: boolean?)
	for prompt, holder in group do
		local enabled = holder == best and not (waitForTreat and prompt:GetAttribute("Quick") == true)
		if prompt.Enabled ~= enabled then prompt.Enabled = enabled end
	end
end

local function currentGuest(prompt: ProximityPrompt, holder: BasePart): boolean
	local round = prompt:GetAttribute("CounterRound")
	return prompt.Parent == holder and holder:GetAttribute("BakeryStation") == "Customer"
		and round ~= nil and holder:GetAttribute("CounterRound") == round
end

-- Cases, Sell and waiting customers share E / X. Keep the nearest
-- furniture accessible even when following a guest across the shop.
local function updateShop(root: BasePart?, prompts: PromptStatus)
	local marked = prompts.markedGuest()
	local fixture, fixtureGap = nearest(shop, root, "CaseIndex")
	local chosen, closest, spot = nil :: ProximityPrompt?, math.huge, math.huge
	local preferredGap = math.huge
	if root then
		-- On the walk back, a matching sale can come into reach before
		-- the starred guest. Keep it out of the way unless approached directly.
		local reservedRecipe = nil
		local target = marked and guests[marked]
		if marked and target and currentGuest(marked, target)
			and (target.Position - root.Position).Magnitude > marked.MaxActivationDistance then
			reservedRecipe = marked:GetAttribute("OrderRecipe")
		end
		for prompt, holder in guests do
			if prompt.Name == "GoldConfirm" or not currentGuest(prompt, holder) then continue end
			local gap = (holder.Position - root.Position).Magnitude
			if gap > prompt.MaxActivationDistance then continue end
			if reservedRecipe and gap > 3 and prompt:GetAttribute("OrderRecipe") == reservedRecipe then
				local step = prompt:GetAttribute("OrderStep")
				if step == "Serve" or step == "Enchanted" then continue end
			end
			local index = prompt:GetAttribute("CounterSpot") or math.huge
			if gap < closest or (gap == closest and index < spot) then
				chosen, closest, spot = prompt, gap, index
			end
			if prompt == marked then preferredGap = gap end
		end
	end
	if fixtureGap <= closest then
		chosen = nil
	else
		fixture = nil
		-- The star wins in a crowd. Stepping right up to another guest
		-- (at least a stud closer) lets a baker change their mind.
		if preferredGap < math.huge and (closest > 3 or preferredGap < closest + 1) then
			chosen = marked
		end
	end
	-- Decide which guest wins before checking visibility. A turn away
	-- from a tracked guest must not substitute a different sale.
	if chosen and not Constants.guestOnScreen(Workspace.CurrentCamera, guests[chosen]) then
		chosen = nil
	end
	-- Keep Open Sell available while a held Tool is still arriving.
	local waitForTreat = fixture ~= nil and fixture:GetAttribute("BakeryStation") == "Case" and not prompts.caseReady()
	selectHolder(shop, fixture, waitForTreat)
	for prompt, holder in guests do
		local enabled = prompt == chosen
		-- Never offer the sale without its guest name and Keep control.
		-- Another prompt can temporarily win the same key in Roblox.
		if chosen and prompt.Name == "GoldConfirm" then
			enabled = chosen.Parent == holder and prompts.isShown(chosen)
				and chosen:GetAttribute("OrderStep") == "Enchanted"
				and chosen:GetAttribute("CounterRound") == prompt:GetAttribute("CounterRound")
				and chosen:GetAttribute("OrderRecipe") == prompt:GetAttribute("OrderRecipe")
		end
		if prompt.Enabled ~= enabled then prompt.Enabled = enabled end
	end
end

local function updateMachines(prompts: PromptStatus, inMenu: boolean)
	-- Menus own input until closed. Disable the native shortcuts as well
	-- as their touch bubbles, including any that stream in while browsing.
	if inMenu then
		selectHolder(machines, nil)
		selectHolder(garden, nil)
		selectHolder(shop, nil)
		selectHolder(cart, nil)
		selectHolder(study, nil)
		selectHolder(stalls, nil)
		selectHolder(guests, nil)
		return
	end
	local player = Players.LocalPlayer
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local base = if root and root:IsA("BasePart") then root else nil
	selectHolder(garden, (nearest(garden, base, "GardenBed")))
	updateShop(base, prompts)
	selectHolder(cart, (nearest(cart, base, "CartIndex")))
	selectHolder(study, (nearest(study, base, nil)))
	selectHolder(stalls, (nearest(stalls, base, nil)))
	local pot: BasePart? = nil
	local oven: BasePart? = nil
	local closest: BasePart? = nil
	if root and root:IsA("BasePart") then
		for _, holder in machines do
			if holder:GetAttribute("Owner") == player.UserId and not holder:GetAttribute("Hidden") then
				if holder:GetAttribute("BakeryStation") == "Pot" then pot = holder else oven = holder end
			end
		end
		closest = if pot and oven then Constants.closestMachine(root, pot, oven) else pot or oven
		if closest and not Constants.atWorktop(root, closest) then closest = nil end
	end
	selectHolder(machines, closest)
end

-- Only the local baker's signs compete for space with their buttons.
-- All sizes are pixel offsets. The server still owns the crop, timer and Enabled.
type SignBox = {x: number, y: number, halfWidth: number, halfHeight: number}
type GardenCard = {
	box: SignBox, tag: BillboardGui, label: TextLabel,
	rank: number, distance: number, index: number,
}
local hiddenSigns: {[TextLabel]: boolean} = {}
local liftedSign: BillboardGui? = nil
local originalOffset: Vector2? = nil

local function projectBox(camera: Camera, position: Vector3, gui: BillboardGui, offset: Vector2): SignBox?
	local point = camera:WorldToViewportPoint(position)
	if point.Z <= 0 then return nil end
	local w, h = gui.Size.X.Offset, gui.Size.Y.Offset
	if w <= 0 or h <= 0 then return nil end
	return {x = point.X + offset.X * w, y = point.Y - offset.Y * h, halfWidth = w/2, halfHeight = h/2}
end

-- Prompts and crop signs float up relative to the camera. The two kitchen
-- timers sit above their machines in world space, even looking straight down.
local function floatingBox(camera: Camera, holder: BasePart, gui: BillboardGui): SignBox?
	local offset = if gui == liftedSign and originalOffset then originalOffset else gui.SizeOffset
	return projectBox(camera, holder.Position + camera.CFrame.UpVector * gui.StudsOffset.Y, gui, offset)
end

local function crowded(a: SignBox, b: SignBox): boolean
	return math.abs(a.x - b.x) < a.halfWidth + b.halfWidth + 6
		and math.abs(a.y - b.y) < a.halfHeight + b.halfHeight + 6
end

local function layoutGarden(prompts: PromptStatus)
	local camera = Workspace.CurrentCamera
	local cards: {GardenCard} = {}
	local reserved: {SignBox} = {}
	if camera then
		for prompt, soil in garden do
			local bubble = if prompt.Enabled then prompts.shownBillboard(prompt) else nil
			if bubble then
				local bounds = floatingBox(camera, soil, bubble)
				if bounds then table.insert(reserved, bounds) end
			end
			local index = soil:GetAttribute("GardenBed")
			if not index then continue end
			local tag = soil:FindFirstChild("GrowTag")
			if not tag or not tag:IsA("BillboardGui") or not tag.Enabled then continue end
			local distance = (camera.CFrame.Position - soil.Position).Magnitude
			if tag.MaxDistance > 0 and distance > tag.MaxDistance then continue end
			local label = tag:FindFirstChildWhichIsA("TextLabel")
			if not label or (not label.Visible and not hiddenSigns[label]) then continue end
			local box = floatingBox(camera, soil, tag)
			if not box or box.x + box.halfWidth < 0 or box.x - box.halfWidth > camera.ViewportSize.X
				or box.y + box.halfHeight < 0 or box.y - box.halfHeight > camera.ViewportSize.Y then continue end
			local rank = if bubble then 0 elseif soil:GetAttribute("Ready") then 1
				elseif soil:GetAttribute("Locked") then 3 else 2
			table.insert(cards, {box = box, tag = tag, label = label, rank = rank, distance = distance, index = index})
		end
	end
	table.sort(cards, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		if a.distance ~= b.distance then return a.distance < b.distance end
		return a.index < b.index
	end)

	local hide: {[TextLabel]: boolean} = {}
	local lift: BillboardGui? = nil
	local shift = 0
	for _, card in cards do
		local box = card.box
		local button = reserved[1]
		if card.rank == 0 and button and crowded(box, button) and camera then
			-- Move the active picture just clear of the button, never the touch target.
			local y = button.y - button.halfHeight - box.halfHeight - 6
			if y < box.halfHeight then y = button.y + button.halfHeight + box.halfHeight + 6 end
			if y + box.halfHeight <= camera.ViewportSize.Y then
				lift, shift = card.tag, (box.y - y) / (box.halfHeight * 2)
				box.y = y
			end
		end
		for _, occupied in reserved do
			if crowded(box, occupied) then hide[card.label] = true break end
		end
		if not hide[card.label] then table.insert(reserved, box) end
	end

	-- A streamed-out bed, new owner or missing camera releases local changes.
	if liftedSign ~= lift then
		if liftedSign and originalOffset then liftedSign.SizeOffset = originalOffset end
		liftedSign = lift
		originalOffset = if lift then lift.SizeOffset else nil
	end
	if lift and originalOffset then
		lift.SizeOffset = Vector2.new(originalOffset.X, originalOffset.Y + shift)
	end
	for label in hiddenSigns do
		if not hide[label] then label.Visible = true end
	end
	for label in hide do
		if label.Visible then label.Visible = false end
	end
	hiddenSigns = hide
end

type KitchenCard = {box: SignBox, gui: BillboardGui, frame: Frame, rank: number}
local timerOrigins: {[BillboardGui]: Vector2} = {}
local hiddenTimers: {[Frame]: boolean} = {}

-- Try the original height first, then the nearest clear edge of any button
-- or earlier timer. Leave the prompt at its natural position throughout.
local function fitTimer(box: SignBox, screen: Vector2, reserved: {SignBox}): boolean
	local x, y = box.halfWidth + 4, box.halfHeight + 4
	if screen.X < x*2 or screen.Y < y*2 then return false end
	box.x = math.clamp(box.x, x, screen.X - x)
	local home = box.y
	local best, distance = home, math.huge
	local function tryHeight(candidate: number)
		local shift = math.abs(candidate - home)
		if shift >= distance or candidate < y or candidate > screen.Y - y then return end
		box.y = candidate
		for _, other in reserved do
			if crowded(box, other) then return end
		end
		best, distance = candidate, shift
	end
	tryHeight(math.clamp(home, y, screen.Y - y))
	for _, other in reserved do
		local gap = other.halfHeight + box.halfHeight + 7
		tryHeight(other.y - gap)
		tryHeight(other.y + gap)
	end
	box.y = best
	return distance < math.huge
end

local function layoutKitchen(prompts: PromptStatus)
	local camera = Workspace.CurrentCamera
	local cards: {KitchenCard} = {}
	local reserved: {SignBox} = {}
	if camera then
		for prompt, holder in machines do
			if holder:GetAttribute("Owner") ~= Players.LocalPlayer.UserId or holder:GetAttribute("Hidden") then continue end
			local bubble = if prompt.Enabled then prompts.shownBillboard(prompt) else nil
			if bubble then
				local button = floatingBox(camera, holder, bubble)
				if button then table.insert(reserved, button) end
			end
			local gui = holder:FindFirstChild("Timer")
			if not gui or not gui:IsA("BillboardGui") or not gui.Enabled or gui.Adornee ~= holder then continue end
			if gui.MaxDistance > 0 and (camera.CFrame.Position - holder.Position).Magnitude > gui.MaxDistance then continue end
			local frame = gui:FindFirstChildWhichIsA("Frame")
			if not frame or (not frame.Visible and not hiddenTimers[frame]) then continue end
			local box = projectBox(camera, holder.Position + gui.StudsOffsetWorldSpace, gui, timerOrigins[gui] or gui.SizeOffset)
			if not box or box.x + box.halfWidth < 0 or box.x - box.halfWidth > camera.ViewportSize.X
				or box.y + box.halfHeight < 0 or box.y - box.halfHeight > camera.ViewportSize.Y then continue end
			local rank = if gui:GetAttribute("NextStep") then 1 elseif bubble then 2
				elseif holder:GetAttribute("BakeryStation") == "Oven" then 3 else 4
			table.insert(cards, {box = box, gui = gui, frame = frame, rank = rank})
		end
	end
	table.sort(cards, function(a, b) return a.rank < b.rank end)
	local moved: {[BillboardGui]: Vector2} = {}
	local hide: {[Frame]: boolean} = {}
	for _, card in cards do
		local gui, box = card.gui, card.box
		local x, y = box.x, box.y
		if camera and fitTimer(box, camera.ViewportSize, reserved) then
			table.insert(reserved, box)
			if x ~= box.x or y ~= box.y then
				local origin = timerOrigins[gui] or gui.SizeOffset
				moved[gui] = origin
				gui.SizeOffset = origin + Vector2.new((box.x - x) / (2 * box.halfWidth), (y - box.y) / (2 * box.halfHeight))
			end
		else
			hide[card.frame] = true
		end
	end
	-- Restore only local overrides. The server decides when each timer ends.
	for gui, origin in timerOrigins do
		if not moved[gui] then gui.SizeOffset = origin end
	end
	for frame in hiddenTimers do
		if not hide[frame] then frame.Visible = true end
	end
	for frame in hide do
		if frame.Visible then frame.Visible = false end
	end
	timerOrigins, hiddenTimers = moved, hide
end

local function gatePrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local holder = prompt.Parent
	if not holder then return end
	-- A new order can arrive before its existing root receives the
	-- station attributes. Keep it disabled until the same round is live.
	local kind = if prompt:GetAttribute("OrderStep") then "Customer" else holder:GetAttribute("BakeryStation")
	if not kind then return end
	if holder:IsA("BasePart") and (kind == "Pot" or kind == "Oven") then
		prompt.Enabled = false
		machines[prompt] = holder
		return
	end
	local proximityPrompt = prompt :: ProximityPrompt
	local isGarden = kind == "Garden" or kind == "Bed"
	local group = if isGarden then garden
		elseif kind == "Recipes" or kind == "Upgrades" or kind == "Shop" then study
		elseif kind == "CartItem" then cart
		elseif kind == "Stall" then stalls
		elseif kind == "Customer" then guests
		elseif kind == "Case" or kind == "Display" then shop else nil
	if holder:IsA("BasePart") and group then
		if listenersByPrompt[proximityPrompt] then return end
		local part = holder :: BasePart
		local function bind()
			local owner = part:GetAttribute("Owner")
			local allowed = if kind == "CartItem" or kind == "Stall" then owner == nil else owner == Players.LocalPlayer.UserId
			group[proximityPrompt] = if allowed and not part:GetAttribute("Hidden") then part else nil
			proximityPrompt.Enabled = false
		end
		local listeners = {
			part:GetAttributeChangedSignal("Owner"):Connect(bind),
			part:GetAttributeChangedSignal("Hidden"):Connect(bind),
			-- Showing a newly bought case can replicate Enabled after Owner.
			proximityPrompt:GetPropertyChangedSignal("Enabled"):Connect(function()
				if not group[proximityPrompt] and proximityPrompt.Enabled then proximityPrompt.Enabled = false end
			end),
		}
		if kind == "Bed" then table.insert(listeners, watchBed(part)) end
		listenersByPrompt[proximityPrompt] = listeners
		bind()
		return
	end
	local function update()
		local owner = holder:GetAttribute("Owner")
		local hidden = holder:GetAttribute("Hidden") == true -- shop items not bought yet
		proximityPrompt.Enabled = not hidden and (owner == nil or owner == Players.LocalPlayer.UserId)
	end
	-- A shopper can change prompts several times on the same root. Release
	-- the old holder listeners as soon as that prompt leaves Workspace.
	if listenersByPrompt[proximityPrompt] then return end
	update()
	listenersByPrompt[proximityPrompt] = {
		holder:GetAttributeChangedSignal("Owner"):Connect(update),
		holder:GetAttributeChangedSignal("Hidden"):Connect(update),
	}
end

-- The server marks only actively mixing spoons. Restore the resting angle
-- when the batch finishes, and release connections when a kitchen streams out.
local stirring: { [Model]: { home: CFrame, connection: RBXScriptConnection } } = {}
local function startSpoon(instance: Instance)
	if not instance:IsA("Model") or stirring[instance] then return end
	-- WorldPivot itself is not replicated. Set the centre before moving the model.
	local home = instance:GetAttribute("StirOrigin")
	if typeof(home) ~= "CFrame" then return end
	instance.WorldPivot = home
	local angle = 0
	local connection = RunService.RenderStepped:Connect(function(dt)
		angle = (angle + dt * 2 * math.pi / 1.6) % (2 * math.pi)
		instance:PivotTo(home * CFrame.Angles(0, angle, 0))
	end)
	stirring[instance] = { home = home, connection = connection }
end

local function stopSpoon(instance: Instance)
	if not instance:IsA("Model") then return end
	local active = stirring[instance]
	if not active then return end
	stirring[instance] = nil
	active.connection:Disconnect()
	if instance.Parent then instance:PivotTo(active.home) end
end

function World.start(prompts: PromptStatus, window: GuiObject)
	CollectionService:GetInstanceAddedSignal("CozyStirring"):Connect(startSpoon)
	CollectionService:GetInstanceRemovedSignal("CozyStirring"):Connect(stopSpoon)
	for _, spoon in CollectionService:GetTagged("CozyStirring") do
		startSpoon(spoon)
	end
	for _, bulb in CollectionService:GetTagged(Constants.FairyBulbTag) do
		twinkle(bulb)
	end
	CollectionService:GetInstanceAddedSignal(Constants.FairyBulbTag):Connect(twinkle)

	for _, descendant in Workspace:GetDescendants() do
		gatePrompt(descendant)
	end
	Workspace.DescendantAdded:Connect(gatePrompt)
	Workspace.DescendantRemoving:Connect(function(instance)
		if not instance:IsA("ProximityPrompt") then return end
		machines[instance] = nil
		local listeners = listenersByPrompt[instance]
		if listeners then
			for _, connection in listeners do connection:Disconnect() end
			listenersByPrompt[instance] = nil
			garden[instance], shop[instance], cart[instance], guests[instance], study[instance], stalls[instance] = nil, nil, nil, nil, nil, nil
		end
	end)
	local function update()
		updateMachines(prompts, window.Visible)
	end
	update()
	window:GetPropertyChangedSignal("Visible"):Connect(update)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		update()
		elapsed += dt
		if elapsed >= 0.1 then
			elapsed = 0
			layoutGarden(prompts)
			layoutKitchen(prompts)
		end
	end)
end

return World
