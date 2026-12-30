-- Mount the real TreatBar with deferred replication and observable signal lifetimes.
local function signal()
	local callbacks={}
	return {
		Connect=function(_,fn)
			callbacks[fn]=(callbacks[fn] or 0)+1
			return {Disconnect=function()
				callbacks[fn]=if callbacks[fn]==1 then nil else callbacks[fn]-1
			end}
		end,
		fire=function(...) for f in callbacks do f(...) end end,
		count=function() local n=0 for _,v in callbacks do n+=v end return n end,
	}
end
local function object(class)
	local o={class=class,props={},attrs={},values={},kids={},ChildAdded=signal(),ChildRemoved=signal(),Activated=signal()}
	function o:IsA(k) return self.class==k end
	function o:GetChildren() return self.kids end
	function o:FindFirstChildOfClass(k)
		for _,c in self.kids do if c.class==k then return c end end
	end
	function o:GetAttribute(k) return self.values[k] end
	function o:GetAttributeChangedSignal(k) self.attrs[k]=self.attrs[k] or signal() return self.attrs[k] end
	function o:GetPropertyChangedSignal(k) self.props[k]=self.props[k] or signal() return self.props[k] end
	function o:Destroy() self.dead=true self.Parent=nil end
	return setmetatable(o,{__newindex=function(self,k,v)
		rawset(self,k,v)
		if k=="Parent" and v then table.insert(v.kids,self) end
	end})
end
local function move(c,to)
	local old=c.Parent
	if old then
		table.remove(old.kids,table.find(old.kids,c))
		c.Parent=nil
		old.ChildRemoved.fire(c)
	end
	if to then c.Parent=to to.ChildAdded.fire(c) end
end
local function child(parent,name)
	for _,v in parent.kids do if not v.dead and v.Name==name then return v end end
	error("Missing "..name)
end
local function resize(w,h) return {X=w,Y=h} end
local Instance,UDim2,UDim,Vector2={new=object},{new=function(_,_,_,y) return {Y=y} end,fromOffset=resize},{new=resize},{new=resize}
local keys={}
for _,k in {"One","Two","Three","Four","Five","Six","Seven","Eight","Nine","ButtonL1","ButtonR1"} do keys[k]=k end
local Enum={KeyCode=keys,Font={},CoreGuiType={},ApplyStrokeMode={}}
local gui,panel,player,character,bag=object("ScreenGui"),object("Frame"),object("Player"),object("Model"),object("Backpack")
local humanoid=object("Humanoid")
move(humanoid,character)
move(bag,player)
player.Character=character
gui.AbsoluteSize=resize(320,568)
panel.Visible=false
local events={}
local task={spawn=function(fn) fn() end,defer=function(fn) table.insert(events,fn) end}
local function flush()
	assert(#events<=1)
	while #events>0 do table.remove(events,1)() end
end
local Players={LocalPlayer=player}
local GuiService={}
local StarterGui={SetCoreGuiEnabled=function() end}
local UserInputService={InputBegan=signal(),GetFocusedTextBox=function(self) return self.typing end}
local Palette={}
--[[Bar]]
local toggles=0
function humanoid:EquipTool(t) assert(t.Parent==bag) toggles+=1 move(t,character) end
function humanoid:UnequipTools() toggles+=1 move(character:FindFirstChildOfClass("Tool"),bag) end
local function input(key,used) UserInputService.InputBegan.fire({KeyCode=key},used) end
local function make(id,gold)
	local t=object("Tool")
	t.Name=id.." ×123"
	t.values={TreatId=id,Enchanted=gold,TreatKey=id..(if gold then "|E" else "")}
	move(t,bag)
	return t
end
TreatBar.start(gui,panel)
flush()
local row=child(gui,"TreatBar")
assert(not row.Visible and row.Position.Y==-64)
local stacks={}
for _,recipe in Recipes.List do
	for _,gold in {false,true} do
		local t=make(recipe.id,gold)
		stacks[t.values.TreatKey]=t
	end
end
local prev,nxt=child(row,"Previous"),child(row,"Next")
local function fit(x,y)
	gui.AbsoluteSize=resize(x,y)
	gui.props.AbsoluteSize.fire()
	flush()
end
for _,size in {{320,568},{568,270},{375,740},{414,270},{768,1024},{1280,720}} do
	fit(size[1],size[2])
	local width=row.Size.X
	assert(row.Visible and width<=size[1]-128 and row.Size.Y==44)
	local seen={}
	local pages=tonumber(child(nxt,"Caption").Text:match("/(%d+)"))
	for n=1,pages do
		assert(child(nxt,"Caption").Text==n.."/"..pages)
		local bounds={}
		for _,b in row.kids do
			if b.Visible and not b.dead then
				assert(b.Size.X==44 and b.Size.Y==44 and b.Position.X>=0 and b.Position.X+44<=width)
				for _,x in bounds do assert(math.abs(x-b.Position.X)>=48) end
				table.insert(bounds,b.Position.X)
				if b~=prev and b~=nxt then
					local t=stacks[b.Name]
					assert(t and not seen[b.Name] and child(b,"Gold").Visible==t.values.Enchanted)
					assert(child(b,"Count").Text=="123" and child(b,"Key").Text=="")
					seen[b.Name]=true
				end
			end
		end
		nxt.Activated.fire()
	end
	for key in stacks do assert(seen[key]) end
	assert(toggles==0)
end
fit(320,568)
input("ButtonL1")
local focus=GuiService.SelectedObject
assert(focus.Visible and child(nxt,"Caption").Text=="9/9")
local t=stacks[focus.Name]
for i=1,40 do
	focus.Activated.fire()
	flush()
	assert(child(focus,"Held").Visible==(i%2==1) and t.props.Name.count()==1 and t.attrs.Enchanted.count()==1)
end
assert(toggles==40 and t.Parent==bag)
t.Name="New ×8"
t.props.Name.fire()
flush()
fit(568,270)
assert(GuiService.SelectedObject==focus and focus.Visible and child(focus,"Count").Text=="8")
panel.Visible=true
panel.props.Visible.fire()
flush()
assert(not row.Visible and not GuiService.SelectedObject)
input("ButtonR1")
input("One")
focus.Activated.fire()
assert(toggles==40)
panel.Visible=false
panel.props.Visible.fire()
flush()
input("ButtonR1")
focus=GuiService.SelectedObject
t=stacks[focus.Name]
UserInputService.typing=true
input("One")
UserInputService.typing=false
input("One",true)
assert(toggles==40)
input("One")
flush()
assert(t.Parent==character and toggles==41)
move(t,nil)
focus.Activated.fire()
flush()
focus.Activated.fire()
assert(toggles==41 and not GuiService.SelectedObject and focus.dead and t.props.Name.count()==0)
-- Backpack may arrive long after a replacement character. No stale bindings.
local oldBag=bag
move(bag,nil)
player.Character=object("Model")
player.props.Character.fire()
flush()
assert(not row.Visible and oldBag.ChildAdded.count()==0 and character.ChildAdded.count()==0)
for _,item in stacks do assert(item.props.Name.count()==0) end
bag=object("Backpack")
move(bag,player)
local late=make("CountryBread",true)
late.values.Enchanted=nil
flush()
assert(not row.Visible)
late.values.Enchanted=true
late.attrs.Enchanted.fire()
flush()
assert(row.Visible and not nxt.Visible and child(child(row,"CountryBread|E"),"Gold").Visible)
input("ButtonR1")
assert(GuiService.SelectedObject==child(row,"CountryBread|E"))

-- Page away from the equipped gold loaf. Selection is not an equip.
player.Character=character
player.props.Character.fire()
for _,recipe in Recipes.List do
	make(recipe.id,false)
	if recipe.id~="CountryBread" then make(recipe.id,true) end
end
fit(320,568)
local loaf=child(row,"CountryBread|E")
local left,right=child(prev,"HeldPage"),child(nxt,"HeldPage")
assert(loaf.Visible and not left.Visible and not right.Visible)
loaf.Activated.fire()
flush()
assert(late.Parent==character and child(loaf,"Held").Visible)
input("ButtonR1")
local other=GuiService.SelectedObject
assert(other~=loaf and not loaf.Visible and left.Visible and not right.Visible)
assert(late.Parent==character and toggles==42)
late.Name="Gold loaf ×2"
late.props.Name.fire()
flush()
assert(GuiService.SelectedObject==other and left.Visible and not loaf.Visible)
-- Removing an earlier stack and changing capacity changes the route, not the Tool.
for _,item in bag:GetChildren() do
	if item.values.TreatId=="Baklava" then move(item,nil) break end
end
flush()
assert(GuiService.SelectedObject==other and late.Parent==character)
fit(568,270)
assert(GuiService.SelectedObject==other and late.Parent==character)
for i=1,10 do
	if loaf.Visible then break end
	assert(left.Visible~=right.Visible)
	input(if left.Visible then "ButtonL1" else "ButtonR1")
end
assert(loaf.Visible and not left.Visible and not right.Visible and child(loaf,"Gold").Visible)
input("ButtonL1")
assert(not loaf.Visible and right.Visible and not left.Visible)
move(late,nil)
flush()
assert(not left.Visible and not right.Visible and loaf.dead and toggles==42)
