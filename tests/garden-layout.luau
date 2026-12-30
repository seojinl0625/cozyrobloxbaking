-- Drive the production row and its three resize signals. Supply simulated
-- bounds as fixtures since the offline Luau runner has no Roblox text engine.
local Widgets={corner=function() end,stroke=function() end}
local Palette={}
local Enum={TextXAlignment={},TextYAlignment={},TextTruncate={},Font={},AutomaticSize={},SortOrder={},FillDirection={},HorizontalAlignment={}}
local Vector2={new=function(x,y) return {X=x,Y=y} end}
local UDim={new=function(scale,offset) return {Scale=scale,Offset=offset} end}
local UDim2={new=function(a,b,c,d) return {X=UDim.new(a,b),Y=UDim.new(c,d)} end}
function UDim2.fromOffset(x,y) return UDim2.new(0,x,0,y) end
function UDim2.fromScale(x,y) return UDim2.new(x,0,y,0) end
local objects={}
local Instance={}
function Instance.new(kind)
	local obj={AbsoluteSize=Vector2.new(0,0),Activated={Connect=function() end}}
	function obj:FindFirstChild(name)
		for _,part in objects do
			if part.Parent==self and part.Name==name then return part end
		end
	end
	function obj:GetPropertyChangedSignal(key)
		assert(key=="AbsoluteSize")
		return {Connect=function(_,fn) self.resize=fn end}
	end
	table.insert(objects,obj)
	return obj
end
--[[Widgets]]
local parent={}
local row=Widgets.row(parent,-1,"🌱","Strawberry Tart","1 seed → 4 berries\nNeed 2 more 🍓\n9 ✨ at the pot\nNeed 9 more ✨",nil,false,nil,{},44,"Garden")
local text,icon,actions=row:FindFirstChild("Text"),row:FindFirstChild("Icon"),row:FindFirstChild("Actions")
local plant=Widgets.rowButton(row,"Plant 6 ✨",true,function() error("resize spent Glimmer") end)
plant.Size=UDim2.fromOffset(116,48)
actions.AbsoluteSize=Vector2.new(116,48)
actions.resize()
local function x(dim,width) return dim.X.Scale*width+dim.X.Offset end
local function resize(width,space)
	local inner=width-16
	row.AbsoluteSize=Vector2.new(width,0)
	row.resize()
	text.AbsoluteSize=Vector2.new(x(text.Size,inner),94) -- title, gap and four lines
	text.resize()
	local left=x(text.Position,inner)
	local right=left+text.AbsoluteSize.X
	local buttonX=x(actions.Position,inner)-116
	local iconX=x(icon.Position,inner)
	local buttonY=actions.Position.Y.Offset
	assert(left>=0 and right<=inner and buttonX>=0 and iconX>=0 and iconX+44<=inner)
	assert(plant.Parent==actions and plant.Size.Y.Offset==48 and plant.Size.X.Offset==116)
	assert(iconX+44<=left or iconX>=right)
	assert(buttonY>=94+6 or buttonX>=right+8)
	assert(iconX+44<=buttonX or buttonY>=44+4)
	assert(math.max(94,buttonY+48)+16<=space)
	if width<280 then
		assert(buttonY==100 and left==50)
	elseif width<330 then
		assert(left==0 and buttonY==48 and iconX==buttonX+36)
	else
		assert(buttonY==0 and left==50)
	end
end
for _,screen in {{320,568},{414,270},{480,280},{568,320},{667,375},{1024,768},{320,568}} do
	local panel=math.min(720,math.floor(screen[1]*0.96))
	local height=math.clamp(screen[2]-80,200,480)
	local width=panel-(if panel<600 then 56 else 168)-20-16-8
	resize(width,height-68-16)
end
for _,width in {279,280,329,330,343,344,379,380,280,279} do
	resize(width,if width<280 then 300 else 116)
end
-- No action while waiting for ripening. Restore the full text area.
actions.AbsoluteSize=Vector2.new(0,0)
actions.resize()
assert(text.Position.X.Offset==50 and text.Size.X.Offset==-50 and icon.Position.X.Offset==0)
-- Other rows retain the normal stacking rule.
local standard=Widgets.row(parent,0,"🍓","Bed 1","Water",nil,false,nil,nil,56)
local buttons=standard:FindFirstChild("Actions")
buttons.AbsoluteSize=Vector2.new(104,40)
for _,width in {379,380,379} do
	standard.AbsoluteSize=Vector2.new(width,0)
	standard.resize()
	assert(buttons.Position.Y.Offset==(if width==379 then 62 else 0))
end

-- The oven has a fixed-origin viewport and a separate touch surface.
-- Unlike the garden picture, neither can move above the action column.
for _,step in {"Mixing","Bake","Brush","Add berries","Collect"} do
	local decorating=step=="Brush" or step=="Add berries"
	local side=if decorating then 80 else 64
	local width=if step=="Mixing" then 0 else 104
	local height=if decorating then 46 else 48
	local card=Widgets.row(parent,1,"",step,"",nil,false,nil,nil,side,"Oven")
	local holder=card:FindFirstChild("Actions")
	local words=card:FindFirstChild("Text")
	local slot=card:FindFirstChild("Icon")
	holder.AbsoluteSize=Vector2.new(width,height)
	holder.resize()
	for _,screen in {{320,568},{414,270},{480,280},{568,320},{667,375},{1024,768},{320,568}} do
		local panel=math.min(720,math.floor(screen[1]*0.96))
		local space=math.clamp(screen[2]-80,200,480)-68-16
		local outer=panel-(if panel<600 then 56 else 168)-20-16-8
		local inner=outer-16
		card.AbsoluteSize=Vector2.new(outer,0)
		card.resize()
		-- Two title lines, two timer lines and the progress bar.
		words.AbsoluteSize=Vector2.new(x(words.Size,inner),if decorating then 88 else 78)
		words.resize()
		assert(slot.Size.X.Offset==side and not slot.Position)
		local left=x(words.Position,inner)
		local right=left+words.AbsoluteSize.X
		local y=holder.Position.Y.Offset
		local bottom=math.max(side,words.AbsoluteSize.Y,y+height)+16
		assert(left==side+6 and right<=inner and words.AbsoluteSize.X>=80)
		assert(bottom<=space)
		if width>0 then
			if screen[1]==320 then assert(y>=words.AbsoluteSize.Y+6)
			else assert(y==0 and right+8<=x(holder.Position,inner)-width) end
		end
	end
end

-- Pip sits below the plate and must clear Show 1 even with a short hint.
for _,gold in {false,true} do
	local card=Widgets.row(parent,1,"🍞",if gold then "Gold loaf" else "Your loaf",
		"Pip visits at sunrise.\n+ Case 2 • Spot 1",nil,false,nil,nil,56,"Display")
	local badge,eyes=Widgets.pipBadge(card,UDim2.fromOffset(16,56))
	Widgets.pipSleeping(eyes,true)
	local holder=card:FindFirstChild("Actions")
	local words=card:FindFirstChild("Text")
	local plate=card:FindFirstChild("Icon")
	holder.AbsoluteSize=Vector2.new(104,48)
	holder.resize()
	for _,screen in {{280,568},{320,568},{414,270},{480,280},{568,320},{667,375},{1024,768},{320,568}} do
		local panel=math.min(720,math.floor(screen[1]*0.96))
		local space=math.clamp(screen[2]-80,200,480)-68-16
		local outer=panel-(if panel<600 then 56 else 168)-20-16-8
		local inner=outer-16
		card.AbsoluteSize=Vector2.new(outer,0)
		card.resize()
		local left=x(words.Position,inner)
		local right=left+x(words.Size,inner)
		assert(left==62 and right<=inner and plate.Size.X.Offset==56 and not plate.Position)
		assert(badge.Position.Y.Offset==56 and badge.Position.X.Offset+badge.Size.X.Offset<=left)
		for _,textHeight in {54,94} do
			words.AbsoluteSize=Vector2.new(right-left,textHeight)
			words.resize()
			local y=holder.Position.Y.Offset
			local bottom=math.max(textHeight,76,y+48)+16
			assert(bottom<=space)
			if screen[1]<=320 then
				assert(y>=math.max(76,textHeight)+6)
			else
				assert(y==0 and right+8<=x(holder.Position,inner)-104)
			end
		end
	end
end

-- Keep the safe choice visible above both the loaf and the first tart,
-- including the new directions after Learn. Simulate a phone rotation.
for _,step in {
	{44,"Granny Wren","1 loaf • +29 ✨","Gold loaf","From case"},
	{36,"Strawberry Tart","Seed 6 + pantry 9","Recipe only","Need 1 more"},
	{36,"Strawberry Tart","Seed 6 + pantry 9","Learned!","Walk to the pot"},
} do
	local pair,side={},step[1]
	for i=1,2 do
		local card=Widgets.row(parent,i,"",step[i*2],step[i*2+1],nil,false,nil,nil,side,"Compact")
		local holder=card:FindFirstChild("Actions")
		holder.AbsoluteSize=Vector2.new(104,46)
		holder.resize()
		table.insert(pair,card)
	end
	for _,screen in {{320,568},{414,270},{480,280},{568,320},{667,375},{1024,768},{320,568}} do
		local panel=math.min(720,math.floor(screen[1]*0.96))
		local space=math.clamp(screen[2]-80,200,480)-68-16
		local outer=panel-(if panel<600 then 56 else 168)-20-16-8
		local total=8
		for _,card in pair do
			local holder=card:FindFirstChild("Actions")
			local words=card:FindFirstChild("Text")
			local pad
			for _,child in objects do
				if child.Parent==card and child.PaddingTop then pad=child end
			end
			local inner=outer-pad.PaddingLeft.Offset-pad.PaddingRight.Offset
			card.AbsoluteSize=Vector2.new(outer,0)
			card.resize()
			words.AbsoluteSize=Vector2.new(x(words.Size,inner),42)
			words.resize()
			local y=holder.Position.Y.Offset
			local left=x(words.Position,inner)
			local right=left+words.AbsoluteSize.X
			assert(left==side+6 and words.AbsoluteSize.X>=112 and right<=inner)
			if screen[1]==320 then assert(y>=math.max(side,42)+6)
			else assert(y==0 and right+8<=x(holder.Position,inner)-104) end
			total+=pad.PaddingTop.Offset+math.max(side,words.AbsoluteSize.Y,y+46)+pad.PaddingBottom.Offset
		end
		assert(total<=space)
	end
end

-- Use the real compact row and supply strip placement with a two-line
-- price card. The full-width action needs another 48px after the 8px gap.
do
	local KitchenCard={}
	--[[Supplies]]
	local card=Widgets.row(parent,1,"🥧","Berry tart","11 - 9 = 2 left",nil,false,nil,nil,36,"Compact")
	local fitRow=card.resize
	local words=card:FindFirstChild("Text")
	local strip=Instance.new("Frame")
	strip.Name="TartSupplies"
	strip.Size=UDim2.fromOffset(120,36)
	KitchenCard.fitSupplies(card,strip)
	local pad,inset
	for _,part in objects do
		if part.Parent==card and part.PaddingTop then pad=part end
	end
	for _,screen in {{320,568},{414,270},{480,280},{568,320},{667,375},{1024,768},{320,568}} do
		local panel=math.min(720,math.floor(screen[1]*0.96))
		local width=panel-(if panel<600 then 56 else 168)-20-16-8
		local space=math.clamp(screen[2]-80,200,480)-68-16
		card.AbsoluteSize=Vector2.new(width,0)
		fitRow()
		card.resize()
		local inner=width-pad.PaddingLeft.Offset-pad.PaddingRight.Offset
		local room=x(words.Size,inner)
		local height=42
		if screen[1]==320 then
			assert(strip.Parent==words and room>=120 and (not inset or not inset.Parent))
			height+=2+strip.Size.Y.Offset
		else
			for _,part in objects do
				if part.Parent==words and part.PaddingRight then inset=part end
			end
			assert(strip.Parent==card and inset and room-inset.PaddingRight.Offset>=110)
			local left=x(strip.Position,inner)
			assert(left>=x(words.Position,inner)+room-inset.PaddingRight.Offset+8)
			assert(left+strip.Size.X.Offset<=inner and strip.Position.Y.Offset+strip.Size.Y.Offset<=height)
		end
		assert(pad.PaddingTop.Offset+height+pad.PaddingBottom.Offset+8+48<=space)
	end
end
