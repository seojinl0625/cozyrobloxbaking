-- Exercise the actual models and prompt callbacks with a clock and lightweight
-- instances. Track translation, yaw and a final local roll for the angled crust seams.
local function noop() end
local Enum={Material={Fabric='Fabric'},ModelStreamingMode={Atomic=1},SurfaceType={},MeshType={},PartType={}}
local ColorSequence,UDim2={new=noop},{fromOffset=function(x,y) return {X=x,Y=y} end}
Color3.fromRGB=function() return {Lerp=function(self) return self end} end
local Palette=(function() --[[Palette]] end)()
local mt={}
local function point(x,y,z,yaw,roll) return setmetatable({X=x or 0,Y=y or 0,Z=z or 0,yaw=yaw or 0,roll=roll or 0},mt) end
mt.__mul=function(a,b)
	if type(b)=="number" then return point(a.X*b,a.Y*b,a.Z*b) end
	local cos,sin=math.cos(a.yaw),math.sin(a.yaw)
	return point(a.X+b.X*cos+b.Z*sin,a.Y+b.Y,a.Z+b.Z*cos-b.X*sin,a.yaw+b.yaw,a.roll+b.roll)
end
local Vector3,CFrame={new=point},{new=point,Angles=function(_,yaw,roll) return point(0,0,0,yaw,roll) end,identity=point()}
local Instance={new=function(class)
	local obj={class=class,children={},Destroy=function(self) self.dead=true end}
	local attrs={}
	function obj:SetAttribute(k,v) attrs[k]=v end
	function obj:GetAttribute(k) return attrs[k] end
	return setmetatable(obj,{__newindex=function(self,key,value)
		if key=="Parent" then
			table.insert(value.children,self)
			value[self.Name or class]=self
		end
		rawset(self,key,value)
	end})
end}
local Build={}
--[[Build]]
local part,ball,cylinder,ghost=Build.part,Build.ball,Build.cylinder,Build.ghost
--[[Models]]
local Equipment,Bakery,quick={},{QuickStations={Oven=true}},{}
local d={pot={},ovens={},upgrades={Ovens=1},goods={},enchanted={},stats={baked=0,enchanted=0},tartStyle="Heart"}
local PlayerData={get=function() return d end}
--[[View]]
local EMPTY_BATTER=Palette.Cream
--[[Batter]]
--[[Peel]]
local UDim={new=function(scale,offset) return {Scale=scale,Offset=offset} end}
Enum.Font,Enum.TextTruncate={},{}
UDim2.new=function(x,dx,y,dy) return {X=x,Y=y,dx=dx,dy=dy} end
UDim2.fromScale=function(x,y) return UDim2.new(x,0,y,0) end
--[[Clock]]
--[[Update]]
--[[Choice]]
--[[Quick]]
local function timer(pot)
	local machine=Instance.new("Part")
	local card=buildTimer(machine,if pot then 3 else 4.8,pot)
	assert(machine.Timer==card.gui and card.gui.Adornee==machine)
	local track=card.fill.Parent
	assert(track.Parent.Parent==card.gui and track.Fill==card.fill and card.fill.Size.X==0)
	assert(track.Size.X==1 and track.Size.dx==-2*track.Position.X)
	assert(track.Position.Y+track.Size.dy<=card.gui.Size.Y)
	assert(card.title.Position.Y+card.title.Size.dy<=card.time.Position.Y)
	assert(card.time.Position.Y+card.time.Size.dy<=track.Position.Y)
	if pot then
		assert(card.picture.Position.X+card.picture.Size.X<=card.title.Position.X)
		assert(card.picture.Position.Y+card.picture.Size.Y<=track.Position.Y)
	else
		assert(not card.picture)
	end
	return card
end
-- A replacement enters Workspace when parented. Cloning copies the
-- station settings but never a connection from the retired button.
local added
local function ovenPrompt()
	local holder={AddTag=function(_,tag) assert(tag=="CozyBakeryStation") end,
		GetAttribute=function(_,k) return ({Owner=7,BakeryStation="Oven"})[k] end,
		FindFirstChild=function(self,k) return self[k] end}
	local function make(original)
		local p={Name="StationPrompt",ActionText="Check oven",Quick=true,Enabled=true,
			KeyboardKeyCode="E",GamepadKeyCode="X",MaxActivationDistance=9,
			IsA=function(_,name) return name=="ProximityPrompt" end,
			GetAttribute=function(self,key) return self[key] end}
		if original then
			for _,key in {"Name","ActionText","Quick","Enabled","KeyboardKeyCode","GamepadKeyCode","MaxActivationDistance"} do
				p[key]=original[key]
			end
		end
		p.Triggered={Connect=function(_,fn) assert(not p.fire) p.fire=fn end}
		p.Clone=make
		function p:Destroy()
			assert(self.Parent==holder and holder.StationPrompt==self and not self.Enabled)
			self.dead=true
			self.Parent=nil
			holder.StationPrompt=nil
		end
		return setmetatable(p,{__newindex=function(self,key,value)
			rawset(self,key,value)
			if key=="Parent" then
				assert(value==holder and not holder.StationPrompt)
				assert(self.Quick and self.Enabled and self.Name=="StationPrompt")
				assert(self.KeyboardKeyCode=="E" and self.GamepadKeyCode=="X" and self.MaxActivationDistance==9)
				holder.StationPrompt=self
				if added then added(self) end
			end
		end})
	end
	local first=make()
	first.Parent=holder
	return first
end
local function fresh()
	local model=Instance.new("Model")
	local spoon=Instance.new("Model")
	spoon.Parent=model
	function spoon:AddTag(tag) assert(tag=="CozyStirring") self.stirring=true end
	function spoon:RemoveTag(tag) assert(tag=="CozyStirring") self.stirring=false end
	return {model=model,peel=buildPeel(model,point()),spoon=spoon,batter=buildBatter(model,spoon,point()),
		liquid={},liquidLight={},swirl={},fire={},fireLight={},smoke={},readyGlow={},status={},
		potPrompt={},ovenPrompt=ovenPrompt(),ovenBatchKey="",potTimer=timer(true),ovenTimer=timer(false)}
end
local kit=fresh()
local function refresh()
	Equipment.update(kit,viewFor(d))
	return kit.bakeModel
end
local function decorative(model)
	for _,v in model.children do
		if v.class=="Part" then
			assert(v.Anchored and v.CanCollide==false and v.CanQuery==false and v.CanTouch==false and v.Color)
		end
		decorative(v)
	end
end
decorative(kit.model)
local blade=kit.model.PeelBlade
assert(math.abs(blade.CFrame.Y+blade.Size.Y/2-kit.peel.Y)<0.001)
assert(not refresh() and not kit.ovenTimer.gui.Enabled)
for _,recipe in Recipes.List do
	for speed=0,6 do
		d.upgrades.OvenSpeed=speed
		local duration=Upgrades.bakeSeconds(recipe.bakeSeconds,d.upgrades)
		local deadline=now+duration
		d.ovens["2"]={recipeId=recipe.id,readyAt=deadline}
		local raw=refresh()
		local strip=kit.ovenTimer.fill
		assert(strip.Size.X==0)
		assert(raw and not raw.ReadyFlag and kit.fireLight.Enabled)
		decorative(raw)
		now+=1
		assert(refresh()==raw and strip==kit.ovenTimer.fill)
		assert(math.abs(strip.Size.X-1/duration)<0.00001)
		now=deadline-math.floor(duration/2)
		local risen=refresh()
		assert(strip.Size.X>=0.5 and strip.Size.X<1)
		assert(raw.dead and risen~=raw and not risen.ReadyFlag)
		decorative(risen)
		if recipe.id=="CountryBread" then
			assert(risen.Loaf.Size.Y>raw.Loaf.Size.Y and risen.Score and risen.Loaf.Color==Palette.GoldenCrust)
		end
		now=deadline
		local ready=refresh()
		assert(strip.Size.X==1 and risen.dead and ready.ReadyFlag and ready.Tick and not kit.fireLight.Enabled)
		assert(ready[recipe.id].WorldPivot.Y==kit.peel.Y and refresh()==ready)
		decorative(ready)
		if recipe.id=="Baklava" then
			local centers={}
			for i,tray in {raw,risen,ready.Baklava} do
				local plate=tray.Plate
				assert(math.abs(plate.CFrame.Y-plate.Size.X/2-kit.peel.Y)<0.0001)
				local count=0
				for _,part in tray.children do
					if part.Name=="PastryLayer" or part.Name=="HoneyGlaze" then
						local p=part.CFrame
						count+=1
						if i==1 then
							centers[count]=p
						else
							assert(p.X==centers[count].X and p.Z==centers[count].Z and p.Y>centers[count].Y)
							centers[count]=p
						end
					end
				end
				assert(count==5 and (tray.Pistachio~=nil)==(i==3))
			end
		end
		if recipe.id=="Conchas" then
			local stages={raw,risen,ready.Conchas}
			local first={}
			for stage,tray in stages do
				local buns,caps=0,0
				for _,v in tray.children do
					if v.Name=="Bun" then
						buns+=1
						local p=v.CFrame
						assert(math.abs(p.Y-v.Size.Y/2-kit.peel.Y)<0.0001)
						if stage==1 then first[buns]=p else
							assert(p.X==first[buns].X and p.Z==first[buns].Z and p.Y>first[buns].Y)
						end
					elseif v.Name=="Topping" then caps+=1 end
				end
				assert(buns==3 and caps==(if stage==1 then 0 else 3))
				assert((tray.Fan~=nil)==(stage==3))
			end
		end
		if recipe.id=="RedBeanMochi" then
			local function checkTray(tray,wrapped)
				assert(math.abs(tray.Board.CFrame.Y-tray.Board.Size.Y/2-kit.peel.Y)<0.0001)
				local count=0
				for _,v in tray.children do
					if v.Name=="Mochi" then
						count+=1
						local round=v:GetAttribute("MochiStep")<=wrapped
						assert(v.Size.Y==(if round then 0.28 else 0.1))
						assert(math.abs(v.CFrame.Y-v.Size.Y/2-kit.peel.Y-0.08)<0.0001)
					end
				end
				assert(count==3 and (tray.BlossomHeart~=nil)==(wrapped==3))
			end
			checkTray(raw,0)
			checkTray(risen,2)
			checkTray(ready.RedBeanMochi,3)
		end
		assert(d.ovens["2"].readyAt==deadline and d.stats.baked==0)
		kit=fresh()
		assert(refresh()[recipe.id] and kit.bakeModel.ReadyFlag and kit.ovenTimer.fill.Size.X==1)
		table.clear(d.ovens)
		assert(not refresh() and kit.ovenTimer.fill.Size.X==0)
	end
end
-- A clock correction or an old save can leave more time than the current
-- speed estimate. Never let the strip spill past either edge.
d.ovens["1"]={recipeId="CountryBread",readyAt=now+90}
refresh()
assert(kit.ovenTimer.fill.Size.X==0 and d.ovens["1"].readyAt==now+90)
d.ovens["1"].readyAt=now-70
refresh()
assert(kit.ovenTimer.fill.Size.X==1 and kit.bakeModel.ReadyFlag)
table.clear(d.ovens)
-- The visual must never shrink after buying an upgrade during a bake.
d.upgrades.OvenSpeed=0
d.pot={recipeId="CountryBread",readyAt=now}
assert(actions.StartBake(nil,d,1) and d.ovens["1"].duration==12)
now+=6
local half=refresh()
assert(half.Loaf.Color==Palette.GoldenCrust and kit.ovenTimer.fill.Size.X==0.5)
d.upgrades.OvenSpeed=4
assert(refresh()==half and d.ovens["1"].readyAt==now+6)
kit=fresh()
assert(refresh().Loaf.Color==Palette.GoldenCrust and kit.ovenTimer.fill.Size.X==0.5)
table.clear(d.ovens)
local opened,denied,trigger
local notify={FireClient=function() denied=true end}
local openPanel={FireClient=function(_,_,panel) opened=panel end}
local task={spawn=noop}
Bakery.caseSettling=function() return false end -- real cooldown in shop-turn.luau
Bakery.ovenSettling=function() return false end -- real cooldown in first-turn.luau
Bakery.handle=function(player,action,station,trays,holder)
	assert(action=="Quick" and station=="Oven" and holder:GetAttribute("BakeryStation")=="Oven")
	return quick.Oven(player,d,trays)
end
--[[Hook]]
added=hookPrompt
hookPrompt(kit.ovenPrompt)
trigger=function(player) kit.ovenPrompt.fire(player) end
local me={UserId=7}
refresh()
trigger(me)
assert(opened=="Oven" and kit.ovenPrompt.ActionText=="Check oven")
opened=nil
d.upgrades.OvenSpeed=0
d.ovens["2"]={recipeId="StrawberryTart",readyAt=now+5}
d.pot={recipeId="CountryBread",readyAt=now+1}
refresh()
trigger(me)
assert(kit.ovenPrompt.ActionText=="Peek inside" and opened=="Oven" and not d.ovens["1"])
now+=1
refresh()
assert(kit.ovenPrompt.ActionText=="Bake 1")
assert(Bakery.needsChoice(me,"Pot")=="Pot" and kit.potPrompt.ActionText=="Check batter")
trigger(me)
assert(d.ovens["1"].recipeId=="CountryBread" and not d.pot.recipeId)
d.pot={recipeId="CountryBread",readyAt=now}
opened=nil
refresh()
trigger(me)
assert(opened=="Oven" and kit.ovenPrompt.ActionText=="Peek inside" and d.pot.recipeId)
now+=4
local tart=refresh()
assert(tart.StrawberryTart and kit.fireLight.Enabled and kit.ovenPrompt.ActionText=="Collect 1")
d.tartStyle="Ring"
assert(refresh()~=tart and tart.dead)
trigger({UserId=8})
assert(denied and d.ovens["2"])
trigger(me)
assert(d.stats.baked==1 and d.goods.StrawberryTart==1 and d.ovens["1"] and not d.ovens["2"])
assert(refresh().Loaf and not kit.bakeModel.ReadyFlag)
d.ovens["2"]={recipeId="Baklava",readyAt=d.ovens["1"].readyAt}
now=d.ovens["1"].readyAt
assert(refresh().CountryBread)
assert(actions.Collect(me,d,1) and refresh().Baklava)
trigger(me)
assert(not refresh() and d.stats.baked==3 and d.pot.recipeId)

-- A delayed press identifies the old prompt, even across two
-- identical Collect 1 labels. Unrelated countdowns keep their prompt.
do
	local saved=d
	d={pot={},ovens={["1"]={recipeId="CountryBread",readyAt=now+2}},
		upgrades={Ovens=1},stats={baked=0,enchanted=0},goods={},enchanted={}}
	opened=nil
	refresh()
	local peek=kit.ovenPrompt
	local dome=peek.Parent
	now+=1
	refresh()
	assert(peek==kit.ovenPrompt and peek.ActionText=="Peek inside")
	now+=1
	refresh()
	local one=kit.ovenPrompt
	assert(peek.dead and not peek.Parent and one.ActionText=="Collect 1")
	peek.fire(me)
	assert(not opened and d.stats.baked==0)
	d.ovens["2"]={recipeId="Melonpan",readyAt=now+3}
	d.breadStyle="Wheat"
	refresh()
	assert(one==kit.ovenPrompt)
	d.ovens["1"]=nil
	now+=3
	refresh()
	local two=kit.ovenPrompt
	assert(one.dead and two.ActionText==one.ActionText and dome.StationPrompt==two)
	one.fire(me)
	assert(not opened and d.stats.baked==0 and d.ovens["2"])
	d.ovens["2"]={recipeId="Melonpan",readyAt=now-1}
	refresh()
	assert(two.dead and kit.ovenPrompt.ActionText=="Collect 1")
	two.fire(me)
	assert(d.stats.baked==0 and not opened)
	trigger(me)
	assert(d.stats.baked==1 and d.goods.Melonpan==1)
	d.pot={recipeId="CountryBread",readyAt=now}
	refresh()
	local pour=kit.ovenPrompt
	d.pot={recipeId="StrawberryTart",readyAt=now}
	refresh()
	assert(pour.dead and kit.ovenPrompt.ActionText=="Bake 1")
	pour.fire(me)
	assert(not next(d.ovens) and not opened and d.pot.recipeId=="StrawberryTart")
	trigger(me)
	assert(d.ovens["1"].recipeId=="StrawberryTart" and not d.pot.recipeId)
	d=saved
end

-- Five pot sizes, six oven sizes, and every number of spaces available.
do
	local saved=d
	for count=1,6 do
		for occupied=0,count do
			for batches=1,5 do
				d={pot={recipeId="CountryBread",readyAt=now,batches=batches},ovens={},
					upgrades={Ovens=count-1,PotSize=batches-1},stats={baked=0,enchanted=0},goods={},enchanted={}}
				for i=1,occupied do d.ovens[tostring(i)]={recipeId="StrawberryTart",readyAt=now+5} end
				refresh()
				local pours=math.min(batches,count-occupied)
				local prompt=kit.ovenPrompt
				assert(kit.ovenTimer.gui:GetAttribute("NextStep")==(pours==0))
				assert(kit.potTimer.gui:GetAttribute("NextStep")==(pours>0))
				assert(prompt.ActionText==(if pours==0 then "Peek inside" else "Bake "..pours))
				trigger(me)
				refresh()
				local left=batches-pours
				assert((d.pot.batches or 0)==left)
				for i=1,count do
					local tray=d.ovens[tostring(i)]
					if i<=occupied then assert(tray.recipeId=="StrawberryTart")
					elseif i<=occupied+pours then assert(tray.recipeId=="CountryBread")
					else assert(not tray) end
				end
				if left>0 then
					assert(kit.potTimer.title.Text==left.." left in pot" and kit.potTimer.picture.Text==Recipes.ById.CountryBread.icon and kit.potTimer.time.Text=="Ovens busy")
					d.ovens["1"].readyAt=now
					refresh()
					assert(kit.ovenTimer.gui:GetAttribute("NextStep") and not kit.potTimer.gui:GetAttribute("NextStep"))
					assert(prompt.dead and kit.ovenPrompt.ActionText=="Collect 1" and kit.potTimer.time.Text=="Collect first")
					trigger(me)
					refresh()
					assert(d.pot.batches==left and kit.ovenPrompt.ActionText=="Bake 1")
				end
			end
		end
	end
	d=saved
end

-- Every split of finished and active ovens, including ties. The first
-- active timer must still be visible behind five finished pictures.
do
	local saved=d
	d={pot={},ovens={},upgrades={},goods={},enchanted={},stats={baked=0,enchanted=0}}
	local card=kit.ovenTimer
	for count=1,6 do
		d.upgrades.Ovens=count-1
		for ready=0,count do
			d.ovens={}
			for slot=count,1,-1 do
				d.ovens[tostring(slot)]={recipeId=Recipes.List[slot].id,
					readyAt=if slot<=ready then now else now+5}
			end
			local model=refresh()
			assert(model and refresh()==model and card.gui.Enabled)
			assert(card.gui.Size.X<=290 and card.gui.Size.Y==54)
			assert(card.gui:GetAttribute("NextStep")==(ready>0) and not kit.potTimer.gui:GetAttribute("NextStep"))
			local title=card.title.Text
			-- Same finish time, different durations. Match the lowest slot on the peel.
			assert(card.fill.Size.X==(if ready>0 then 1 else 1-5/Recipes.List[1].bakeSeconds))
			if ready>0 then
				assert(title:find(ready.." ready") and card.time.Text:find(Recipes.List[1].icon))
				local label=if ready==1 then "Collect 1" else ("Collect all (%d)"):format(ready)
				assert(kit.ovenPrompt.ActionText==label)
			else
				assert(kit.ovenPrompt.ActionText=="Peek inside")
			end
			if ready<count then
				assert(title:find((count-ready).." baking") and kit.fireLight.Enabled)
				assert(card.time.Text:find(Recipes.List[ready+1].icon.." 0:05"))
			else
				assert(not card.time.Text:find(":") and not kit.fireLight.Enabled)
			end
			for i=1,ready do assert(card.time.Text:find(Recipes.List[i].icon)) end
		end
	end
	d.ovens["5"].readyAt=now+9
	d.ovens["6"].readyAt=now+3
	assert(refresh() and card.time.Text:find(Recipes.List[6].icon.." 0:03"))
	trigger(me)
	assert(d.stats.baked==4 and refresh() and card.fill.Size.X==1-3/Recipes.List[6].bakeSeconds and card.time.Text:find("0:03") and card.time.Text:find("0:09"))
	now+=3
	assert(refresh().ReadyFlag and kit.ovenPrompt.ActionText=="Collect 1" and card.time.Text:find("0:06"))
	trigger(me)
	assert(d.stats.baked==5 and refresh() and card.fill.Size.X==1-6/Recipes.List[5].bakeSeconds and d.ovens["5"] and not d.ovens["6"])
	now+=6
	refresh()
	trigger(me)
	assert(d.stats.baked==6 and not refresh() and not card.gui.Enabled)
	d=saved
end

-- Exercise the real hook and server decision. A free slot in another
-- case must never cause an automatic placement at a full one.
do
 local untilTime
 local holder={AddTag=noop,GetAttribute=function(_,k)
  return ({Owner=7,BakeryStation="Case",CaseIndex=2,CaseViewUntil=untilTime})[k]
 end}
 local use
 local stock=0
 Bakery.QuickStations.Case=true
 Bakery.handle=function(_,action,kind,index,h)
  assert(action=="Quick" and kind=="Case" and index==2 and h==holder)
  stock+=1
  return true
 end
 hookPrompt({IsA=function() return true end,Parent=holder,Triggered={Connect=function(_,fn) use=fn end},
  GetAttribute=function(_,k) return k=="Quick" end})
 d.upgrades.Showcases=1
 d.showcase={}
 for i=1,4 do d.showcase["2:"..i]={recipeId="CountryBread"} end
 opened=nil
 use(me)
 assert(opened=="Display" and stock==0 and not d.showcase["1:1"])
 d.showcase["2:3"]=nil
 untilTime=os.clock()+0.7
 opened=nil
 use(me)
 assert(opened=="Display" and stock==0)
 untilTime=os.clock()-0.1
 opened=nil
 -- Same key, new target after the final guest disappears.
 states[me]={nextCounterTap=os.clock()+0.6}
 use(me)
 assert(not opened and stock==0 and not Customers.justServed({UserId=8}))
 local menu
 hookPrompt({IsA=function() return true end,Parent=holder,Triggered={Connect=function(_,fn) menu=fn end},
  GetAttribute=function() return false end})
 menu(me)
 assert(opened=="Display" and stock==0)
 opened=nil
 states[me].nextCounterTap=os.clock()-0.01
 use(me)
 assert(not opened and stock==1)
end
