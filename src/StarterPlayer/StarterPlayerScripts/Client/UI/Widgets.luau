--!strict
-- Small helpers that keep every piece of UI on-style (see docs/STYLE_GUIDE.md).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))

local Widgets = {}

Widgets.TitleFont = Enum.Font.Merriweather -- titles (bold via Ornaments.LetterFace), never small text
Widgets.HeadingFont = Enum.Font.FredokaOne
Widgets.BodyFont = Enum.Font.GothamMedium

function Widgets.corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = parent
end

function Widgets.stroke(parent: Instance, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or Palette.Walnut
	s.Thickness = thickness or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

-- A stroke that shimmers from one colour to another (storybook gilt to rose).
function Widgets.gradientStroke(parent: Instance, from: Color3, to: Color3, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = Color3.new(1, 1, 1)
	s.Thickness = thickness or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(from, to)
	g.Rotation = 20
	g.Parent = s
end

function Widgets.padding(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.Parent = parent
end

function Widgets.label(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Widgets.BodyFont
	l.TextSize = size
	l.TextColor3 = Palette.Ink
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Text = text
	l.Size = UDim2.new(1, 0, 0, size + 6)
	if props then
		for key, value in props do
			(l :: any)[key] = value
		end
	end
	l.Parent = parent
	return l
end

-- A label that grows downward to fit its text, so long lines wrap on narrow screens
-- instead of being cut off.
function Widgets.wrapLabel(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local l = Widgets.label(parent, text, size, props)
	l.TextWrapped = true
	l.TextTruncate = Enum.TextTruncate.None
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.Size = UDim2.new(l.Size.X.Scale, l.Size.X.Offset, 0, 0)
	return l
end

-- Tap targets: at least 40 px tall so they're easy to hit with a thumb.
Widgets.ButtonHeight = 40
Widgets.ButtonWidth = 104
Widgets.SmallButtonWidth = 44

function Widgets.button(parent: Instance, text: string, enabled: boolean, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = enabled
	b.Font = Widgets.HeadingFont
	b.TextSize = 15
	b.Text = text
	b.TextColor3 = if enabled then Palette.Butter else Palette.Walnut
	b.BackgroundColor3 = if enabled then Palette.SageDark else Palette.Parchment
	b.BackgroundTransparency = 0
	b.Size = UDim2.fromOffset(Widgets.ButtonWidth, Widgets.ButtonHeight)
	b.Selectable = enabled
	Widgets.corner(b, 10)
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = 15
	fit.MinTextSize = 11
	fit.Parent = b
	b.TextScaled = true
	if enabled then
		b.Activated:Connect(onClick)
	end
	b.Parent = parent
	return b
end

-- Rows narrower than this put their buttons on a line of their own under the text.
local NARROW_ROW = 380

-- A card row: icon, title and subtitle on the left and its buttons on the right.
-- Title and subtitle wrap, and the row grows to fit them. On a narrow screen the
-- buttons drop below the text so the words get the full width.
-- Returns the row and its subtitle label (so a countdown can update it in place).
function Widgets.row(
	parent: Instance,
	order: number,
	icon: string,
	title: string,
	subtitle: string,
	buttonText: string?,
	enabled: boolean,
	onClick: (() -> ())?,
	accent: Color3?, -- a glow colour for magical things (treats, Enchanted goods)
	pictureSize: number?, -- larger pictures for hands-on activities
	lesson: ("Garden" | "Oven" | "Display" | "Compact")? -- one action, with room for the lesson beside it
): (Frame, TextLabel)
	local side = pictureSize or 40
	local inset = side + 6
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -8, 0, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.BackgroundColor3 = Palette.Butter
	Widgets.corner(row, 12)
	Widgets.stroke(row, accent or Palette.Parchment, if accent then 3 else 2)
	local pad = Instance.new("UIPadding")
	-- Two 46px controls plus the list gap fit a short phone's 116px.
	local vertical = if lesson == "Compact" then 3 else 8
	pad.PaddingTop = UDim.new(0, vertical)
	pad.PaddingBottom = UDim.new(0, vertical)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = row
	local minimum = Instance.new("UISizeConstraint")
	minimum.MinSize = Vector2.new(0, side + 2 * vertical)
	minimum.Parent = row

	local iconLabel = Widgets.label(row, icon, 24, {
		Name = "Icon",
		Size = UDim2.fromOffset(side, side),
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Enum.Font.SourceSans,
	})
	iconLabel.TextYAlignment = Enum.TextYAlignment.Center

	local text = Instance.new("Frame")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(inset, 0)
	text.Size = UDim2.new(1, -inset, 0, 0)
	text.AutomaticSize = Enum.AutomaticSize.Y
	text.Parent = row
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 2)
	list.Parent = text

	Widgets.wrapLabel(text, title, 16, {
		Name = "Title",
		LayoutOrder = 1,
		Font = Widgets.HeadingFont,
	})
	local sub = Widgets.wrapLabel(text, subtitle, 14, {
		Name = "Subtitle",
		LayoutOrder = 2,
		TextColor3 = Palette.Walnut,
	})

	-- Buttons line up right to left in here; extra ones (x5, ↩, ✕) are added with
	-- Widgets.rowButton and sit to the left of the main one.
	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.BackgroundTransparency = 1
	actions.AnchorPoint = Vector2.new(1, 0)
	actions.Position = UDim2.fromScale(1, 0)
	actions.Size = UDim2.fromOffset(0, Widgets.ButtonHeight)
	actions.AutomaticSize = Enum.AutomaticSize.X
	actions.Parent = row
	local actionList = Instance.new("UIListLayout")
	actionList.FillDirection = Enum.FillDirection.Horizontal
	actionList.HorizontalAlignment = Enum.HorizontalAlignment.Right
	actionList.SortOrder = Enum.SortOrder.LayoutOrder
	actionList.Padding = UDim.new(0, 6)
	actionList.Parent = actions

	if buttonText and onClick then
		local b = Widgets.button(actions, buttonText, enabled, onClick)
		b.LayoutOrder = 100
	end

	-- Lay the row out for its width: buttons beside the text, or under it.
	local function fit()
		local width = row.AbsoluteSize.X
		local buttons = actions.AbsoluteSize.X
		-- The first garden lesson must fit a short landscape phone. Keep
		-- 140px for words after the row padding, action and gap. On medium
		-- widths the picture shares the action column, above the button.
		local room = width - 16 - buttons - 8
		if lesson == "Garden" then
			if buttons > 0 and room >= 140 and room < inset + 140 then
				text.Position = UDim2.fromOffset(0, 0)
				text.Size = UDim2.new(1, -(buttons + 8), 0, 0)
				iconLabel.Position = UDim2.new(1, -math.floor((buttons + side) / 2), 0, 0)
				actions.Position = UDim2.new(1, 0, 0, side + 4)
				return
			end
			text.Position = UDim2.fromOffset(inset, 0)
			iconLabel.Position = UDim2.fromOffset(0, 0)
		end
		-- Oven and display previews stay on the left, even in landscape.
		-- Allow two lines for the title and keep the timer in the middle.
		local stacked = if lesson == "Garden" then room < 140
			elseif lesson == "Compact" then room < inset + 112
			elseif lesson == "Oven" or lesson == "Display" then room < inset + 80
			else width < NARROW_ROW
		if buttons <= 0 then
			text.Size = UDim2.new(1, -inset, 0, 0)
			actions.Position = UDim2.fromScale(1, 0)
		elseif width > 0 and stacked then
			text.Size = UDim2.new(1, -inset, 0, 0)
			local pictureHeight = if lesson == "Display" then side + 20 else side
			actions.Position = UDim2.new(1, 0, 0, math.max(pictureHeight, text.AbsoluteSize.Y) + 6)
		else
			text.Size = UDim2.new(1, -(inset + buttons + 8), 0, 0)
			actions.Position = UDim2.fromScale(1, 0)
		end
	end
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	actions:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	text:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	row.Parent = parent
	fit()
	return row, sub
end

-- Another button on a row, to the left of its main button (smaller ones like x5 or ↩).
function Widgets.rowButton(row: Frame, text: string, enabled: boolean, onClick: () -> (), small: boolean?): TextButton
	local actions = row:FindFirstChild("Actions") :: Frame
	local b = Widgets.button(actions, text, enabled, onClick)
	if small then
		b.Size = UDim2.fromOffset(Widgets.SmallButtonWidth, Widgets.ButtonHeight)
	end
	b.LayoutOrder = 50
	return b
end

-- The same little bear appears on the first loaf, the home sign and the receipt.
function Widgets.pipBadge(parent: Instance, position: UDim2): (Frame, {Frame})
	local badge = Instance.new("Frame")
	badge.Name = "Pip"
	badge.Size = UDim2.fromOffset(24, 20)
	badge.Position = position
	badge.BackgroundTransparency = 1
	badge.Parent = parent
	local function piece(name: string, color: Color3, x: number, y: number, w: number, h: number)
		local shape = Instance.new("Frame")
		shape.Name = name
		shape.BackgroundColor3 = color
		shape.BorderSizePixel = 0
		shape.Position = UDim2.fromOffset(x, y)
		shape.Size = UDim2.fromOffset(w, h)
		Widgets.corner(shape, 10)
		shape.Parent = badge
		return shape
	end
	for _, x in {0, 16} do
		piece("Ear", Palette.GoldenCrust, x, 0, 8, 8)
		piece("Inner", Palette.Walnut, x+2, 2, 4, 4)
	end
	piece("Fur", Palette.GoldenCrust, 2, 3, 20, 17)
	local eyes = {
		piece("Eye", Palette.NightInk, 6, 8, 3, 4),
		piece("Eye", Palette.NightInk, 15, 8, 3, 4),
	}
	piece("Muzzle", Palette.Butter, 7, 12, 10, 7)
	piece("Nose", Palette.Chocolate, 10, 12, 4, 3)
	return badge, eyes
end

function Widgets.pipSleeping(eyes: {Frame}, asleep: boolean)
	for _, eye in eyes do
		eye.Size = if asleep then UDim2.fromOffset(5, 2) else UDim2.fromOffset(3, 4)
		eye.Rotation = if asleep then (if eye == eyes[1] then 15 else -15) else 0
	end
end

-- A miniature enamel till. The receipt shows the same register with its
-- brass drawer open and coins inside. No image assets or network loads.
function Widgets.register(parent: GuiObject, paid: boolean)
	local view = Instance.new("ViewportFrame")
	view.Name = "BakeryTill"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromOffset(60, 60)
	view.Ambient = Color3.fromRGB(178, 165, 146)
	view.LightColor = Color3.fromRGB(255, 244, 221)
	view.LightDirection = Vector3.new(-0.4, -1, -0.6)
	local camera = Instance.new("Camera")
	-- The open drawer projects towards the camera, below the keys.
	camera.FieldOfView = if paid then 36 else 32
	camera.CFrame = CFrame.lookAt(Vector3.new(2.2, 3.4, 5.2), Vector3.new(0, if paid then -0.12 else 0.15, 0.25))
	camera.Parent = view
	view.CurrentCamera = camera
	local function block(name: string, size: Vector3, at: CFrame, color: Color3)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.Material = if color == Palette.Gilt then Enum.Material.Metal else Enum.Material.SmoothPlastic
		p.Color, p.CFrame, p.Size = color, at, size
		p.Parent = view
		return p
	end
	local point, size = CFrame.new, Vector3.new
	block("OakBase", size(2.32,0.55,1.65), point(0,-0.59,0), Palette.Walnut)
	block("Enamel", size(2.16,0.34,1.58), point(0,-0.16,0), Palette.SageDark)
	block("Hood", size(2.08,0.91,0.66), point(0,0.44,-0.44), Palette.Sage)
	block("Trim", size(2.16,0.10,0.75), point(0,0.91,-0.44), Palette.Gilt)
	block("Window", size(1.65,0.53,0.06), point(0,0.51,-0.09), Palette.NightInk)
	for i = -2, 2 do
		block("Key", size(0.27,0.14,0.29), point(i*0.39,0.08,0.38), if i==2 then Palette.RoseDeep else Palette.Butter)
	end
	block("Slip", size(0.71,0.46,0.04), point(-0.46,1.17,-0.44)*CFrame.Angles(-0.24,0,0), Palette.Cream)
	local z = if paid then 1.67 else 0.84
	block("Drawer", size(2.05,0.42,0.11), point(0,-0.59,z), Palette.Honey)
	block("Handle", size(0.76,0.14,0.16), point(0,-0.59,z+0.11), Palette.Gilt)
	if paid then
		block("Tray", size(2.03,0.15,0.86), point(0,-0.7,1.22), Palette.LogDark)
		for i = -1, 1 do
			block("Coin", size(0.22,0.50,0.50), point(0.61*i,-0.52,1.21)*CFrame.Angles(0,0,math.pi/2), Palette.Gilt).Shape = Enum.PartType.Cylinder
		end
	end
	view.Parent = parent
end

-- A little pastry box in the thank-you card. All parts belong to this
-- ViewportFrame and disappear with the notification.
function Widgets.giftBox(card: Frame)
	local view = Instance.new("ViewportFrame")
	view.Name = "WishParcel"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromOffset(60, 60)
	view.Position = UDim2.fromOffset(2, 0)
	view.Ambient = Color3.fromRGB(176, 156, 144)
	view.LightColor = Color3.fromRGB(255, 242, 219)
	view.LightDirection = Vector3.new(-0.6, -1, -0.4)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 32
	camera.CFrame = CFrame.lookAt(Vector3.new(2.8, 3.6, 4.3), Vector3.new(0, 0.14, 0))
	camera.Parent = view
	view.CurrentCamera = camera

	local function piece(name: string, size: Vector3, at: CFrame, color: Color3)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.Name = name
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Size = size
		part.CFrame = at
		part.Parent = view
		return part
	end
	piece("Box", Vector3.new(2, 0.8, 1.7), CFrame.new(0, -0.12, 0), Palette.Cream)
	piece("Lid", Vector3.new(2.1, 0.22, 1.8), CFrame.new(0, 0.39, 0), Palette.Butter)
	piece("Ribbon", Vector3.new(2.14, 0.04, 0.24), CFrame.new(0, 0.52, 0), Palette.RoseDeep)
	piece("Ribbon", Vector3.new(0.24, 0.04, 1.84), CFrame.new(0, 0.55, 0), Palette.Berry)
	for _, side in {-1, 1} do
		piece("Wrap", Vector3.new(0.24, 1.07, 0.05), CFrame.new(0, 0.015, side * 0.91), Palette.Berry)
		piece("Wrap", Vector3.new(0.05, 1.05, 0.24), CFrame.new(side * 1.06, 0.005, 0), Palette.RoseDeep)
		local loop = piece("Bow", Vector3.new(0.73, 0.32, 0.42),
			CFrame.new(side * 0.38, 0.76, 0) * CFrame.Angles(0, 0, side * 0.28), Palette.RoseDeep)
		loop.Shape = Enum.PartType.Ball
	end
	local knot = piece("Knot", Vector3.new(0.36, 0.34, 0.45), CFrame.new(0, 0.73, 0), Palette.Berry)
	knot.Shape = Enum.PartType.Ball
	local tag = CFrame.new(0.61, 0.535, 0.49) * CFrame.Angles(0, -0.25, 0)
	piece("Tag", Vector3.new(0.48, 0.04, 0.48), tag, Palette.HoneyGlaze)
	local seal = piece("Wax", Vector3.new(0.06, 0.28, 0.28),
		tag * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.pi/2), Palette.Maroon)
	seal.Shape = Enum.PartType.Cylinder
	view.Parent = card
end

-- A practice box for one to three treats. The only thing this control
-- changes is a local count. The separate Give button handles the delivery.
function Widgets.packingBox(parent: GuiObject, source: Model, amount: number, magic: number,
	packed: number, key: number, onPack: (number) -> boolean)
	local card = Instance.new("Frame")
	card.Name = "PastryBox"
	card.LayoutOrder = 2
	card.Size = UDim2.new(1, -8, 0, 172)
	card.BackgroundColor3 = Palette.Gingham
	Widgets.corner(card, 12)
	card.Parent = parent
	local view = Instance.new("ViewportFrame")
	view.Size = UDim2.new(1, -8, 0, 112)
	view.Position = UDim2.fromOffset(4, 2)
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(183, 167, 156)
	view.LightColor = Color3.fromRGB(255, 242, 219)
	view.LightDirection = Vector3.new(-0.5, -1, -0.35)
	local camera = Instance.new("Camera")
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 3.9, 2.6), Vector3.new(0, 0.12, 0))
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = card

	local width = 1.44*amount + 0.12
	local function fit()
		local aspect = math.max(0.6, view.AbsoluteSize.X / math.max(1, view.AbsoluteSize.Y))
		local span = math.max(1.15, (width/2 + 0.14)/aspect)
		camera.FieldOfView = math.deg(2*math.atan(span/3.65))
	end
	view:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	local function piece(name: string, size: Vector3, at: CFrame, color: Color3): Part
		local part = Instance.new("Part")
		part.Name, part.Size, part.CFrame, part.Color = name, size, at, color
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = view
		return part
	end
	local point, size = CFrame.new, Vector3.new
	piece("Kraft", size(width,0.1,1.56), point(0,-0.05,0), Palette.Oak)
	for _, side in {-1,1} do
		piece("Fold", size(width,0.34,0.08), point(0,0.13,side*0.74), Palette.PinkIcing)
		piece("End", size(0.08,0.34,1.4), point(side*(width/2-0.04),0.13,0), Palette.RoseDeep)
	end
	local function center(i: number): number
		return (i-(amount+1)/2)*1.44
	end
	for i=1,amount do
		local mat = piece("Liner", size(0.06,1.32,1.32),
			point(center(i),0.03,0)*CFrame.Angles(0,0,math.pi/2),
			if i > amount-magic then Palette.Starlight else Palette.Cream)
		mat.Shape = Enum.PartType.Cylinder
		if i < amount then
			piece("Divider", size(0.04,0.23,1.4), point(center(i)+0.72,0.115,0), Palette.Butter)
		end
	end
	local decorations: {Instance} = {}
	local function place(i: number)
		local pastry = source:Clone()
		pastry:ScaleTo(0.49)
		pastry:PivotTo(point(center(i),0.06,0))
		pastry.Parent = view
		table.insert(decorations, pastry)
		if i == amount then
			for _,side in {-1,1} do
				local bow = piece("Bow", size(0.44,0.22,0.17),
					point(side*0.21,0.21,0.83)*CFrame.Angles(0,0,side*0.33), Palette.Maroon)
				bow.Shape = Enum.PartType.Ball
				table.insert(decorations, bow)
			end
			local knot = piece("Knot", size(0.18,0.18,0.18), point(0,0.19,0.9), Palette.Gilt)
			knot.Shape = Enum.PartType.Ball
			table.insert(decorations, knot)
		end
	end
	for i=1,packed do place(i) end
	local function caption(): string
		return if packed == amount then "Packed!  •  Again" else ("Pack 1  •  %d/%d"):format(packed,amount)
	end
	local button: TextButton
	button = Widgets.button(card, caption(), true, function()
		local n = if packed == amount then 0 else packed+1
		if card.Parent ~= parent or not onPack(n) then return end
		packed = n
		if n == 0 then
			for _, object in decorations do object:Destroy() end
			table.clear(decorations)
		else
			place(n)
		end
		button.Text = caption()
	end)
	button.Name = "Letter_Pack_" .. tostring(key)
	button.Size = UDim2.new(1, -16, 0, 48)
	button.Position = UDim2.fromOffset(8, 116)
end

-- Order slip with a brass clip and a wax stamp for each finished treat.
-- Keep the original icon, text and controls in their normal responsive layout.
function Widgets.ticket(row: Frame, amount: number, ready: number)
	local icon = row:FindFirstChild("Icon") :: TextLabel
	icon.BackgroundColor3 = Palette.SignCream
	icon.BackgroundTransparency = 0
	Widgets.corner(icon, 4)
	Widgets.stroke(icon, Palette.Oak, 1)
	local clip = Instance.new("Frame")
	clip.Name = "BrassClip"
	clip.Size = UDim2.fromOffset(18, 5)
	clip.Position = UDim2.fromOffset(11, -3)
	clip.BorderSizePixel = 0
	clip.BackgroundColor3 = Palette.Gilt
	Widgets.corner(clip, 2)
	clip.Parent = icon
	for i = 1, math.clamp(amount, 0, 3) do
		local stamped = i <= ready
		local seal = Instance.new("Frame")
		seal.Name = if stamped then "WaxSeal" else "Blank"
		seal.Size = UDim2.fromOffset(9, 9)
		seal.Position = UDim2.fromOffset(16 + (i - (amount + 1) / 2) * 12, 33)
		seal.BorderSizePixel = 0
		seal.BackgroundColor3 = if stamped then Palette.Maroon else Palette.Butter
		Widgets.corner(seal, 5)
		Widgets.stroke(seal, if stamped then Palette.MaroonDark else Palette.Oak, 1)
		seal.Parent = icon
	end
end

return Widgets
