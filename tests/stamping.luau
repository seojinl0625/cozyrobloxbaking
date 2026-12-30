-- Run the cookie timer and both kitchen panels with a simulated display.
local id=Recipes.PicnicId
local function cookie(deadline) return {recipeId=id,readyAt=deadline} end
local data={coins=47,upgrades={Ovens=1},pot={},goods={},enchanted={},stats={baked=0},
	ovens={["2"]=cookie(115),["1"]=cookie(115)}}
local state={data=data}
local rows,renderers,Palette,GuiService={},{},{},{}
local coinsLabel,wishesLabel,closeButton={},{},{IsA=function() return true end,Name="Close",IsDescendantOf=function() return false end}
local currentPanel="Pot"
local calls,marks=0,0
local function travelForRecipe(id)
	assert(id=="Oven")
	marks+=1
end
local function request(action,slot,seen)
	calls+=1
	if action=="StartBake" or action=="Collect" or action=="CollectAll" then assert(type(seen)=="table") end
	assert(actions[action](nil,data,slot,seen))
end
local function noop() end
local Prompts=Prompts or {liveCounter=noop,potOrder=noop}
local function serverNow() return now end
local function live(label,fn) label.Text=fn() end
local formatTime=tostring
local flipsAt,expandRow,heading,potRow,firstFreeOven,note=noop,noop,noop,noop,noop,noop
local InputHints={format=tostring}
local Instance={pictures={},frames={}}
function Instance.new(class)
	local obj={Rotation=0,Destroy=function(self) self.destroyed=true end}
	if class=="ImageButton" then
		obj.InputBegan={Connect=function(self,fn) self.fire=fn end}
		obj.Activated={Connect=function(self,fn) self.fire=fn end}
		table.insert(Instance.pictures,obj)
	elseif class=="Frame" then
		table.insert(Instance.frames,obj)
	end
	return obj
end
local UDim2={new=noop,fromScale=noop,fromOffset=noop}
local Vector3,CFrame,TweenInfo={new=noop},{lookAt=noop},{new=noop}
local TweenService={Create=function(_,part,_,target)
	return {Play=function() for k,v in target do part[k]=v end end}
end}
local loaded=true
local previews={}
local source={IsA=function(_,class) return class=="Model" end, Clone=function()
	local parts={}
	for _,x in {2,-1,1,-2,0,0,0} do
		local name=if x~=0 then "Toe" elseif #parts==4 then "Paw" else "Heel"
		table.insert(parts,{Name=name,Position={X=x},IsA=function() return true end})
	end
	table.insert(parts,{Name="Biscuit",IsA=function() return true end})
	if Instance.partial then table.remove(parts,1) end
	table.insert(previews,parts)
	return {GetChildren=function() return parts end}
end}
local ReplicatedStorage={FindFirstChild=function(_,name)
	if name=="TreatPreviews" or name=="BreadPreviews" or name=="TartPreviews" then return nil end
	assert(name==id)
	return loaded and source
end}
local content={}
function content:GetDescendants()
	local out={}
	for _,row in rows do table.insert(out,row.button) end
	return out
end
function content:FindFirstChild(name)
	for _,b in self:GetDescendants() do if b.Name==name then return b end end
end
local function clearContent()
	watchKey=nil
	for _,row in rows do row.Parent=nil end
	rows,previews={},{}
	Instance.pictures,Instance.frames={},{}
end
local Enum={UserInputType={Touch=1,MouseButton1=2},KeyCode={ButtonA=3,Return=4,Space=5},UserInputState={End=6,Cancel=7}}
--[[KitchenTouch]]
-- Hold across a row replacement with no Activated event on the old button.
local function holdDecoration(button,kind,key)
	local changed
	local input={UserInputType=kind,KeyCode=key,UserInputState=0}
	function input:GetPropertyChangedSignal(name)
		assert(name=="UserInputState")
		return {Connect=function(_,fn)
			changed=fn
			return {Disconnect=function() changed=nil end}
		end}
	end
	button.InputBegan.fire(input)
	assert(changed)
	changed()
	assert(changed)
	return function(final)
		input.UserInputState=final
		changed()
		assert(not changed)
	end, function() return changed==nil end
end
local Widgets={corner=noop}
function Widgets.row(_,order,_,title,hint,label,enabled,click,_,side,lesson)
	local row={lesson=lesson,title=title,hint=hint,Parent=content,LayoutOrder=order,IsA=function() return true end}
	local button={Text=label,Selectable=enabled,Name="Button",Parent={Parent=row},
		IsDescendantOf=function() return true end,IsA=function() return true end}
	button.InputBegan={Connect=function(self,fn) self.fire=fn end}
	row.InputBegan={Connect=function(self,fn) self.fire=fn end}
	row.button,row.click=button,click
	local icon={Size=side,Visible=true,IsA=function() return true end}
	row.icon,row.actions,row.text=icon,{},{}
	row.AbsoluteSize={X=200}
	function row:GetPropertyChangedSignal(key)
		assert(key=="AbsoluteSize")
		return {Connect=function(_,fn) self.resize=fn end}
	end
	function row:FindFirstChild(name) return if name=="Icon" then icon elseif name=="Actions" then row.actions elseif name=="Text" then row.text else {} end
	function row:FindFirstChildWhichIsA() return button end
	rows[order]=row
	return row,{}
end
function Widgets.rowButton(row,_,enabled,click)
	row.click=click
	row.button.Selectable=enabled
	return row.button
end
--[[Cooldown]]
--[[Timer]]
--[[Stamp]]
--[[Ovens]]
function renderers.Pot() kitchenNext(true) end
--[[Render]]
local function check(parts,n)
	local count=0
	for _,part in parts do
		if part.Name=="Biscuit" then continue end
		local filled=part.Transparency==0
		if part.Name=="Toe" then
			if filled then count+=1 end
			assert(filled==(part.Position.X<=({-3,-2,-1,1,2})[n+1]))
		else
			assert(filled==(n==4))
		end
	end
	assert(count==n)
end
render()
local first=rows[-1]
assert(first.button.Name=="KitchenOven" and first.button.Text=="Stamp 0/4")
check(previews[1],0)
first.click()
check(previews[1],1)
GuiService.SelectedObject=first.button
data.ovens["1"]=cookie(115) -- snapshot refresh
render()
assert(GuiService.SelectedObject==rows[-1].button)
first.click() -- destroyed button
rows[-1].click()
check(previews[1],2)
currentPanel="Oven"
GuiService.SelectedObject=nil
render()
check(previews[1],2)
check(previews[2],0)
rows[2].click()
check(previews[2],1)
rows[1].click()
rows[1].click()
check(previews[1],4)
assert(rows[1].button.Text=="Again!")
rows[1].click()
check(previews[1],1)
GuiService.SelectedObject=rows[2].button
render()
assert(GuiService.SelectedObject==rows[2].button)
now=114 -- long enough before expiry for the tap guard to wear off
rows[2].click()
check(previews[2],2)
local stale=rows[2].click
now=115
stale()
check(previews[2],2)
render()
assert(GuiService.SelectedObject==rows[2].button and rows[2].button.Text=="Collect")
rows[2].click()
rows[3].click()
assert(calls==0 and data.coins==47 and not next(data.goods))
now=116
rows[2].click()
assert(calls==1 and data.goods[id]==1)
now=117
rows[1].click()
assert(calls==2 and data.goods[id]==2)
data.ovens["1"]=cookie(132)
currentPanel="Pot"
GuiService.SelectedObject=nil
loaded=false
render()
assert(#previews==0 and rows[-1].button.Text=="Stamp 0/4")
rows[-1].click()
loaded=true
render()
check(previews[1],1)
now=131.9
rows[-1].click()
GuiService.SelectedObject=rows[-1].button
now=132
render()
assert(GuiService.SelectedObject==rows[-1].button and rows[-1].button.Text=="Find oven")
rows[-1].click()
assert(calls==2)
now=133
rows[-1].click()
assert(calls==2 and marks==1)
currentPanel="Oven"
render()
rows[1].click()
assert(calls==3 and data.goods[id]==3 and data.coins==47 and data.stats.baked==3)

-- With no recent stamp, only the release guard can prevent collection.
for _,control in {
	{kind=Enum.UserInputType.Touch}, {kind=Enum.UserInputType.MouseButton1},
	{key=Enum.KeyCode.ButtonA}, {key=Enum.KeyCode.Return}, {key=Enum.KeyCode.Space},
} do
	local before=calls
	data.ovens["1"]=cookie(now+15)
	render()
	local release=holdDecoration(rows[1].button,control.kind,control.key)
	now+=16
	render()
	assert(rows[1].button.Text=="Collect" and now>=nextPurchase)
	release(if control.key==Enum.KeyCode.Space then Enum.UserInputState.Cancel else Enum.UserInputState.End)
	rows[1].click()
	assert(calls==before and data.ovens["1"])
	now+=1
	rows[1].click()
	rows[1].click()
	assert(calls==before+1 and data.goods[id]==calls and data.stats.baked==calls)
end

-- A partial cookie has no reliable left-to-right order. Play on the
-- fallback until the next snapshot and retain the drawing on arrival.
do
	local before=calls
	Palette.Maroon,Palette.Parchment="filled","empty"
	Instance.partial=true
	data.ovens["1"]=cookie(now+15)
	render()
	local pic=Instance.pictures[1]
	assert(pic.Name=="DecorateTreat" and pic.Size==80 and pic.Parent==rows[1] and not pic.Selectable)
	assert(rows[1].icon.Visible and rows[1].button.Selectable)
	local function dots(n)
		local count=0
		for _,frame in Instance.frames do
			if frame.Parent==pic then
				count+=1
				assert(frame.BackgroundColor3==(if count<=n then "filled" else "empty"))
			end
		end
		assert(count==4)
	end
	content:swipes(pic)
	dots(0)
	content:tap(pic)
	dots(1)
	rows[1].click()
	dots(2)
	for i=3,4 do content:tap(pic) dots(i) end
	assert(rows[1].button.Text=="Again!")
	pic.Activated.fire({UserInputType=Enum.UserInputType.MouseButton1})
	dots(1)
	Instance.partial=false
	render()
	assert(not rows[1].icon.Visible)
	content:tap(pic) -- old card
	check(previews[1],1)
	local fresh=Instance.pictures[1]
	content:tap(fresh)
	check(previews[1],2)
	local finger=content:press(fresh)
	now+=15
	render()
	assert(#Instance.pictures==0 and rows[1].button.Text=="Collect" and now>=nextPurchase)
	finger:finish()
	assert(not next(content.scrollers))
	rows[1].click()
	assert(before==calls and data.ovens["1"])
	now+=1
	rows[1].click()
	assert(calls==before+1 and data.goods[id]==calls)
end
