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
	accent: Color3? -- a glow colour for magical things (treats, Enchanted goods)
): (Frame, TextLabel)
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -8, 0, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.BackgroundColor3 = Palette.Butter
	Widgets.corner(row, 12)
	Widgets.stroke(row, accent or Palette.Parchment, if accent then 3 else 2)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = row
	local minimum = Instance.new("UISizeConstraint")
	minimum.MinSize = Vector2.new(0, 56)
	minimum.Parent = row

	local iconLabel = Widgets.label(row, icon, 24, {
		Name = "Icon",
		Size = UDim2.fromOffset(40, 40),
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Enum.Font.SourceSans,
	})
	iconLabel.TextYAlignment = Enum.TextYAlignment.Center

	local text = Instance.new("Frame")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(46, 0)
	text.Size = UDim2.new(1, -46, 0, 0)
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
		if buttons <= 0 then
			text.Size = UDim2.new(1, -46, 0, 0)
			actions.Position = UDim2.fromScale(1, 0)
		elseif width > 0 and width < NARROW_ROW then
			text.Size = UDim2.new(1, -46, 0, 0)
			actions.Position = UDim2.new(1, 0, 0, math.max(40, text.AbsoluteSize.Y) + 6)
		else
			text.Size = UDim2.new(1, -(46 + buttons + 8), 0, 0)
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

return Widgets
