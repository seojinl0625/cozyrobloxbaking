--!strict
-- Small helpers that keep every piece of UI on-style (see docs/STYLE_GUIDE.md).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Palette"))

local Widgets = {}

Widgets.TitleFont = Enum.Font.Fondamento -- storybook titles only, never small text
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

function Widgets.button(parent: Instance, text: string, enabled: boolean, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = enabled
	b.Font = Widgets.HeadingFont
	b.TextSize = 18
	b.Text = text
	b.TextColor3 = if enabled then Palette.Butter else Palette.Walnut
	b.BackgroundColor3 = if enabled then Palette.SageDark else Palette.Parchment
	b.BackgroundTransparency = 0
	b.Size = UDim2.fromOffset(120, 40)
	Widgets.corner(b, 10)
	if enabled then
		b.Activated:Connect(onClick)
	end
	b.Parent = parent
	return b
end

-- A card row: icon, title, subtitle on the left and an action button on the right.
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
): Frame
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -8, 0, 64)
	row.BackgroundColor3 = Palette.Butter
	Widgets.corner(row, 12)
	Widgets.stroke(row, accent or Palette.Parchment, if accent then 3 else 2)

	local iconLabel = Widgets.label(row, icon, 30, {
		Size = UDim2.fromOffset(48, 64),
		Position = UDim2.fromOffset(8, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Enum.Font.SourceSans,
	})
	iconLabel.TextYAlignment = Enum.TextYAlignment.Center

	Widgets.label(row, title, 20, {
		Font = Widgets.HeadingFont,
		Position = UDim2.fromOffset(60, 8),
		Size = UDim2.new(1, -200, 0, 24),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	Widgets.label(row, subtitle, 14, {
		Name = "Subtitle",
		Position = UDim2.fromOffset(60, 34),
		Size = UDim2.new(1, -200, 0, 22),
		TextColor3 = Palette.Walnut,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	if buttonText and onClick then
		local b = Widgets.button(row, buttonText, enabled, onClick)
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -12, 0.5, 0)
	end

	row.Parent = parent
	return row
end

return Widgets
