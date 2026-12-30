local function signal()
 return {Connect=function(self,cb) self.fire=cb return {Disconnect=function() self.fire=nil end} end,
 Once=function(self,cb) self.fire=cb end}
end
-- Both buttons on one case subscribe to the same holder signals.
local function sharedSignal()
 local callbacks={}
 return {Connect=function(self,fn)
  callbacks[fn]=true
  self.fire=function() for cb in callbacks do cb() end end
  return {Disconnect=function()
   callbacks[fn]=nil
   if not next(callbacks) then self.fire=nil end
  end}
 end}
end
local function position(x)
 return setmetatable({X=x},{__sub=function(a,b) return {Magnitude=math.abs(a.X-b.X)} end})
end
local function part(x, station, owner)
 local attributes={Owner=owner,BakeryStation=station}
 local events={}
 return {FindFirstChild=function() return nil end,CFrame={PointToObjectSpace=function(_,v) return {Z=v.Z or 0} end},
 Position=position(x),IsA=function(_,n)return n=="BasePart" end,attr=attributes,
 GetAttribute=function(_,key)return attributes[key] end,GetAttributeChangedSignal=function(_,key)
  events[key]=events[key] or sharedSignal()
  return events[key]
 end}
end
local function prompt(holder,y)
 local changed={}
 return {Parent=holder,MaxActivationDistance=7,Enabled=true,IsA=function(_,n)return n=="ProximityPrompt" end,
 ActionText="Use",UIOffset={Y=y or 0},Triggered=signal(),PromptHidden=signal(),Destroying=signal(),GetPropertyChangedSignal=function(_,key) changed[key]=changed[key] or signal() return changed[key] end,
 GetAttribute=function(self,key) return self[key] end,
 InputHoldBegin=function(self) self.started=true end,InputHoldEnd=function(self) self.done=true end}
end
local root=part(1)
local char={FindFirstChild=function() return root end}
local me={Character=char,UserId=7}
local goldChanged,supplyChanged=sharedSignal(),sharedSignal()
me.supply=3
function me:GetAttribute(key)
 if key=="CaseFillCount" then return self.supply end
 assert(key=="CaseGoldOnly") return self.goldOnly
end
function me:GetAttributeChangedSignal(key)
 if key=="CaseFillCount" then return supplyChanged end
 assert(key=="CaseGoldOnly") return goldChanged
end
local pot=prompt(part(0,"Pot",7))
local oven=prompt(part(6,"Oven",7))
local other=prompt(part(3,"Pot",8))
local bed=prompt(part(2,"Bed",7))
bed.Parent.attr.GardenBed=1
local shop=prompt(part(3,"Stall"))
local services={
 Players={LocalPlayer=me},Workspace={DescendantAdded=signal(),DescendantRemoving=signal(),
 GetDescendants=function() return {pot,oven,other,bed,shop} end},
 RunService={Heartbeat=signal()},CollectionService={GetInstanceAddedSignal=signal,GetInstanceRemovedSignal=signal,GetTagged=function()return {}end},
}
local Constants=(function() --[[Constants]] end)()
local Color3={fromRGB=function() return {} end}
local recipeBook=(function() --[[Recipes]] end)()
local folder={WaitForChild=function(self,key) return if key=="Constants" then Constants elseif key=="Recipes" then recipeBook else self end}
local game={GetService=function(_,k) return services[k] or folder end}
local function require(o)return o end
local Random={new=function() return {} end}
local World=(function() --[[World]] end)()
local promptStatus={shownBillboard=function() return nil end,caseReady=function() return true end,markedGuest=function() return nil end}
local panel={Visible=false,changed=signal()}
function panel:GetPropertyChangedSignal(key) assert(key=="Visible") return self.changed end
World.start(promptStatus,panel)
local function step() services.RunService.Heartbeat.fire(1/60) end
assert(pot.Enabled and not oven.Enabled and not other.Enabled and shop.Enabled and bed.Enabled)
root.Position.Z=4
step()
assert(not pot.Enabled and not oven.Enabled)
root.Position=position(3)
step()
assert(pot.Enabled and not oven.Enabled)
root.Position=position(4)
step()
assert(not pot.Enabled and oven.Enabled)
oven.Parent.attr.Hidden=true
step()
assert(pot.Enabled and not oven.Enabled)
oven.Parent.attr.Hidden=nil
oven.Parent.attr.Owner=6
step()
assert(pot.Enabled and not oven.Enabled)
oven.Parent.attr.Owner=7
step()
assert(not pot.Enabled and oven.Enabled)
services.Workspace.DescendantRemoving.fire(oven)
step()
assert(pot.Enabled)
services.Workspace.DescendantAdded.fire(oven)
step()
assert(oven.Enabled and not pot.Enabled)
me.Character=nil
step()
assert(not pot.Enabled and not oven.Enabled)
me.Character=char
step()
assert(oven.Enabled and not pot.Enabled)
-- The same customer root cycles through guide and purchase prompts.
do
 services.Workspace.CurrentCamera={WorldToViewportPoint=function() return {Z=3},true end}
 local h=part(0,"Customer",8)
 local owner=h:GetAttributeChangedSignal("Owner")
 for i=1,8 do
  local p=prompt(h)
  p.CounterRound,h.attr.CounterRound=i,i
  services.Workspace.DescendantAdded.fire(p)
  assert(not p.Enabled)
  h.attr.Owner=7
  owner.fire()
  step()
  assert(p.Enabled)
  services.Workspace.DescendantRemoving.fire(p)
  assert(not owner.fire and not h:GetAttributeChangedSignal("Hidden").fire)
  h.attr.Owner=8
 end
end
-- Adjacent beds share the same button with each other and the sign.
do
 local sign=prompt(part(-4,"Garden",7))
 sign.MaxActivationDistance=10
 local otherBed=prompt(part(9,"Bed",7))
 otherBed.Parent.attr.GardenBed=2
 otherBed.Parent.attr.Locked=true
 local neighbor=prompt(part(3,"Bed",8))
 neighbor.Parent.attr.GardenBed=1
 local added,removed=services.Workspace.DescendantAdded.fire,services.Workspace.DescendantRemoving.fire
 added(sign)
 added(otherBed)
 added(neighbor)
 local function at(x,chosen)
  root.Position=position(x)
  step()
  for _,p in {sign,bed,otherBed,neighbor} do
   assert(p.Enabled==(p==chosen))
  end
 end
 at(-14,sign)
 at(-1,bed)
 at(3,bed)
 at(5.5,bed)
 at(6,otherBed)
 at(16,otherBed)
 at(16.1,nil)
 otherBed.Parent.attr.Hidden=true
 otherBed.Parent:GetAttributeChangedSignal("Hidden").fire()
 at(6,bed)
 bed.Parent.attr.Owner=0
 bed.Parent:GetAttributeChangedSignal("Owner").fire()
 at(6,sign)
 bed.Parent.attr.Owner=7
 bed.Parent:GetAttributeChangedSignal("Owner").fire()
 at(6,bed)
 me.Character=nil
 at(3,nil)
 me.Character=char
 at(3,bed)
 removed(bed)
 assert(not bed.Parent:GetAttributeChangedSignal("Watered").fire)
 assert(not bed.Parent:GetAttributeChangedSignal("Owner").fire)
 step()
 assert(sign.Enabled)
 added(bed)
 at(3,bed)
 removed(sign)
 removed(otherBed)
 removed(neighbor)
 at(4,bed)
end
-- A counter shares E with cases, and each pair of case prompts
-- must switch together even when the menu streams in first.
do
 local added,removed=services.Workspace.DescendantAdded.fire,services.Workspace.DescendantRemoving.fire
 local function pair(x,index,owner)
  local h=part(x,"Case",owner)
  h.attr.CaseIndex=index
  local e,f=prompt(h),prompt(h,76)
  e.MaxActivationDistance,f.MaxActivationDistance,e.Quick=9,9,true
  added(f)
  added(e)
  return e,f
 end
 local counter=prompt(part(0,"Display",7))
 counter.MaxActivationDistance=10
 added(counter)
 local a,b=pair(12,1,7)
 local c,d=pair(18,3,7)
 local e,f=pair(14,2,8)
 local function at(x,chosen)
  root.Position=position(x)
  step()
  for _,p in {counter,a,b,c,d,e,f} do assert(p.Enabled==(p.Parent==chosen)) end
 end
 at(5,counter.Parent)
 at(6,a.Parent)
 promptStatus.caseReady=function() return false end
 step()
 assert(not a.Enabled and b.Enabled and not counter.Enabled)
 promptStatus.caseReady=function() return true end
 at(15,a.Parent)
 at(15.1,c.Parent)
 at(27,c.Parent)
 at(27.01,nil)
 e.Enabled=true
 e:GetPropertyChangedSignal("Enabled").fire()
 assert(not e.Enabled)
 c.Parent.attr.Hidden=true
 c.Parent:GetAttributeChangedSignal("Hidden").fire()
 at(18,a.Parent)
 a.Parent.attr.Owner=8
 a.Parent:GetAttributeChangedSignal("Owner").fire()
 at(10,counter.Parent)
 at(12,nil)
 c.Parent.attr.Hidden=nil
 c.Parent:GetAttributeChangedSignal("Hidden").fire()
 at(18,c.Parent)
 me.Character=nil
 at(18,nil)
 me.Character=char
 removed(c)
 removed(d)
 assert(not c.Parent:GetAttributeChangedSignal("Owner").fire and not d:GetPropertyChangedSignal("Enabled").fire)
 at(18,nil)
 added(c)
 added(d)
 at(18,c.Parent)
 for _,p in {a,b,c,d,e,f,counter} do removed(p) end
 root.Position=position(4)
 step()
end
local function size(x,y) return {X=x,Y=y} end
local UDim2={fromOffset=size,new=function(a,x,b,y)return size(x,y) end}
local Vector2,Vector3,UDim={new=size},{new=size},{new=size}
local Enum={UserInputType={Touch=1,MouseButton1=2},KeyCode={ButtonX=1,ButtonY=2,ButtonA=3,ButtonB=4},Font={},ProximityPromptInputType={Touch="Touch",Gamepad="Gamepad"},SortOrder={LayoutOrder="LayoutOrder"},
 AutomaticSize={},ApplyStrokeMode={},FillDirection={},VerticalAlignment={}}
local created={}
local Instance={new=function(name)
 local o={IsA=function(_,class) return class==name end,SetAttribute=function(self,k,v) self[k]=v end, GetAttribute=function(self,k) return self[k] end,
 InputBegan=signal(),Activated=signal(),Destroy=function(self)self.destroyed=true end,SizeOffset=size(0,0),
 IsDescendantOf=function(self,root) return self.Parent and self.Parent.root==root and not self.destroyed end}
 if not created[name] then created[name]={} end
 table.insert(created[name],o)
 return o
end}
local task={defer=function(f)f()end}
--[[Prompts]]
promptStatus.caseReady=Prompts.caseReady
promptStatus.markedGuest,promptStatus.isShown=Prompts.markedGuest,Prompts.isShown
local menu=prompt(oven.Parent,76)
show(oven,"Touch",{})
show(menu,"Touch",{})
local function bounds(n)
 local card,pill=created.BillboardGui[n],created.TextButton[n]
 assert(card.Active and pill.Size.Y>=44)
 local y=-(card.SizeOffset.Y+0.5)*card.Size.Y+pill.Position.Y
 return y,y+pill.Size.Y
end
local _,y1=bounds(1)
local y2=bounds(2)
assert(y2-y1>=8)
assert(Prompts.isShown(oven) and created.TextLabel[2].Text=="🔥 Use")
-- Hold the old bubble across a menu opening. Move between worktops
-- and stream in the second shortcut while the panel owns input.
panel.Visible=true
panel.changed.fire()
services.Workspace.DescendantAdded.fire(menu)
step()
assert(not oven.Enabled and not menu.Enabled and not pot.Enabled and not bed.Enabled)
created.TextButton[1].Activated.fire()
created.TextButton[2].Activated.fire()
assert(not oven.started and not menu.started)
root.Position=position(1)
step()
assert(not oven.Enabled and not menu.Enabled and not pot.Enabled and not other.Enabled)
panel.Visible=false
panel.changed.fire()
assert(pot.Enabled and not oven.Enabled and not menu.Enabled and bed.Enabled)
panel.Visible=true
panel.changed.fire()
assert(not pot.Enabled)
root.Position=position(4)
step()
assert(not oven.Enabled and not pot.Enabled)
panel.Visible=false
panel.changed.fire()
assert(oven.Enabled and menu.Enabled and not pot.Enabled and not other.Enabled)
services.Workspace.DescendantRemoving.fire(menu)
created.TextButton[1].Activated.fire()
assert(oven.started and oven.done and not menu.started)
oven.PromptHidden.fire()
assert(created.BillboardGui[1].destroyed and not created.BillboardGui[2].destroyed)
assert(not Prompts.isShown(oven) and Prompts.isShown(menu))
menu.PromptHidden.fire()
-- A changing walk-up button must never apply its new meaning to an
-- old press, even if the old label returns before the finger lifts.
do
 local p=prompt(oven.Parent)
 p.Quick=true
 p.ActionText="Peek inside"
 show(p,"Touch",{})
 local pill=created.TextButton[#created.TextButton]
 local text=created.TextLabel[#created.TextLabel]
 local change=p:GetPropertyChangedSignal("ActionText")
 local enabled=p:GetPropertyChangedSignal("Enabled")
 local function label(value)
  p.ActionText=value
  change.fire()
  assert(text.Text=="🔥 "..value)
 end
 local a,b={UserInputType=1},{UserInputType=1}
 for _,pair in {{"Peek inside","Collect 1"},{"Check oven","Bake 1"},{"Bake 2","Collect 1"},
  {"Collect 1","Collect all (2)"},{"Bake 3","Bake 2"}} do
  label(pair[1])
  pill.InputBegan.fire(a)
  label(pair[2])
  pill.Activated.fire(a)
  assert(not p.started)
  pill.InputBegan.fire(a)
  label(pair[1])
  label(pair[2])
  pill.Activated.fire(a)
  assert(not p.started)
 end
 pill.InputBegan.fire(a)
 p.ActionText="Bake 1" -- change signal not yet delivered
 pill.Activated.fire(a)
 assert(not p.started)
 change.fire()
 pill.InputBegan.fire(a)
 p.Enabled=false enabled.fire()
 p.Enabled=true enabled.fire()
 pill.Activated.fire(a)
 assert(not p.started)
 pill.InputBegan.fire(a)
 pill.InputBegan.fire(b)
 pill.Activated.fire(a)
 assert(not p.started)
 pill.Activated.fire(b)
 assert(p.started and p.done)
 p.started,p.done=nil,nil
 pill.Activated.fire(b)
 assert(not p.started)
 for _,input in {{UserInputType=2},{UserInputType=3,KeyCode=Enum.KeyCode.ButtonA}} do
  pill.InputBegan.fire(input)
  pill.Activated.fire(table.clone(input))
  assert(p.started and p.done)
  p.started,p.done=nil,nil
 end
 pill.InputBegan.fire(a)
 p.PromptHidden.fire()
 assert(not change.fire and not enabled.fire and not pill.Activated.fire and not pill.InputBegan.fire)
 show(p,"Touch",{})
 local fresh=created.TextButton[#created.TextButton]
 fresh.Activated.fire(a)
 assert(not p.started)
 fresh.InputBegan.fire(a)
 fresh.Activated.fire(a)
 assert(p.started and p.done)
 p.Destroying.fire()
 assert(not change.fire and not enabled.fire and not fresh.InputBegan.fire)
end
-- Stay at the oven while its server prompt is replaced. A held touch
-- and a queued release must not carry over, even with identical labels.
do
 local add,remove=services.Workspace.DescendantAdded.fire,services.Workspace.DescendantRemoving.fire
 local dome=oven.Parent
 local old,new=prompt(dome),prompt(dome)
 old.Quick,new.Quick=true,true
 old.ActionText,new.ActionText="Collect 1","Collect 1"
 remove(oven)
 add(old)
 step()
 assert(old.Enabled and not pot.Enabled)
 show(old,"Touch",{})
 local held=created.TextButton[#created.TextButton]
 local finger={UserInputType=Enum.UserInputType.Touch}
 held.InputBegan.fire(finger)
 local late=held.Activated.fire
 remove(old)
 old.Parent=nil
 old.Destroying.fire()
 add(new)
 step()
 assert(not Prompts.isShown(old) and not held.InputBegan.fire and new.Enabled and not pot.Enabled)
 show(new,"Touch",{})
 local fresh=created.TextButton[#created.TextButton]
 late(finger)
 fresh.Activated.fire(finger)
 assert(not old.started and not new.started)
 local original,release=task.defer,nil
 task.defer=function(fn) release=fn end
 fresh.InputBegan.fire(finger)
 fresh.Activated.fire(finger)
 assert(new.started and release)
 remove(new)
 new.Parent=nil
 new.Destroying.fire()
 release()
 task.defer=original
 assert(not new.done and not Prompts.isShown(new))
 add(oven)
 step()
 assert(oven.Enabled and not pot.Enabled)
end
assert(actionLabel(pot.Parent,"Choose a recipe")=="🥣 Choose a recipe")
assert(actionLabel(part(0,"Garden",7),"Open garden")=="🌱 Open garden")
assert(actionLabel(part(0,"Garden",7),"Pick all ripe")=="🧺 Pick all ripe")
bed.ActionText="Water Strawberries"
show(bed,"Touch",{})
assert(Prompts.shownBillboard(bed)==created.BillboardGui[#created.BillboardGui])
local plantLabel=created.TextLabel[#created.TextLabel]
assert(plantLabel.Text=="💧 Water Strawberries")
bed.ActionText="Check garden"
bed:GetPropertyChangedSignal("ActionText").fire()
assert(plantLabel.Text=="🌱 Check garden")
bed.ActionText="Pick Strawberries"
bed:GetPropertyChangedSignal("ActionText").fire()
assert(plantLabel.Text=="🧺 Pick Strawberries")
bed.Destroying.fire()
assert(not Prompts.shownBillboard(bed))
assert(not Prompts.isShown(bed) and not bed:GetPropertyChangedSignal("ActionText").fire)

-- Keep the two case bubbles visible through an equip, a late TreatId,
-- a respawn and an unequip. Only the quick action may change.
do
 local changed,attribute,magic,identity=signal(),signal(),signal(),signal()
 function me:GetPropertyChangedSignal(k) assert(k=="Character") return changed end
 local treat={
  GetAttribute=function(self,key) return if key=="Enchanted" then self.magic elseif key=="TreatKey" then self.key else self.id end,
  GetAttributeChangedSignal=function(_,key) return if key=="Enchanted" then magic elseif key=="TreatKey" then identity else attribute end,
 }
 local function prepare(c)
  c.ChildAdded,c.ChildRemoved=signal(),signal()
  function c:FindFirstChildOfClass(k) assert(k=="Tool") return self.tool end
 end
 prepare(char)
 local glass=part(5,"Case",7)
 local quick,shopMenu=prompt(glass),prompt(glass,76)
 quick.Quick=true
 quick.ActionText="Fill case"
 shopMenu.ActionText="Open Sell"
 show(quick,"Touch",{})
 local button=created.TextButton[#created.TextButton]
 local finger
 local function press()
  finger={UserInputType=Enum.UserInputType.Touch}
  button.InputBegan.fire(finger)
  return finger
 end
 local function release(which) button.Activated.fire(which or finger) end
 local cake=created.TextLabel[#created.TextLabel-1]
 local text=created.TextLabel[#created.TextLabel]
 assert(cake.Text=="🍰" and cake.Name=="StationIcon" and text.TextWrapped)
 show(shopMenu,"Touch",{})
 local lower=created.TextLabel[#created.TextLabel]
 local sell=created.TextLabel[#created.TextLabel-1]
 assert(sell.Text=="💰" and sell.Name=="StationIcon" and lower.TextWrapped)
 assert(text.Text=="Fill case" and lower.Text=="Open Sell")
 char.tool=treat
 char.ChildAdded.fire(treat)
 treat.id="CountryBread"
 attribute.fire()
 assert(text.Text=="Wait…" and cake.Text=="⏳" and not Prompts.caseReady())
 treat.key="CountryBread"
 identity.fire()
 assert(not Prompts.caseReady())
 press()
 treat.magic=false
 magic.fire()
 release()
 assert(not quick.started and Prompts.caseReady())
 assert(text.Text=="Place 1" and lower.Text=="Open Sell" and cake.Text=="🍞")
 press()
 char.tool=nil
 char.ChildRemoved.fire(treat)
 release()
 assert(not quick.started and text.Text=="Fill case" and not attribute.fire and not identity.fire)
 assert(cake.Text=="🍰")
 local nextChar={tool=treat}
 prepare(nextChar)
 me.Character=nextChar
 changed.fire()
 assert(text.Text=="Place 1" and not char.ChildAdded.fire and not char.ChildRemoved.fire)
 me.Character=nil
 changed.fire()
 assert(text.Text=="Fill case" and not nextChar.ChildAdded.fire and not attribute.fire)
 me.Character=char
 char.tool=treat
 changed.fire()
 assert(text.Text=="Place 1")
 glass.attr.CaseIndex,glass.attr.CaseFilled,glass.attr.CaseSlots=3,4,4
 local filled,slots=glass:GetAttributeChangedSignal("CaseFilled"),glass:GetAttributeChangedSignal("CaseSlots")
 filled.fire()
 assert(text.Text=="Case 3 full • View" and lower.Text=="Open Sell" and cake.Text=="🍰")
 glass.attr.CaseFilled=3
 filled.fire()
 assert(text.Text=="Place 1 • Case 3")
 press()
 treat.magic=true
 magic.fire()
 assert(text.Text=="Wait…" and not Prompts.caseReady())
 treat.key="CountryBread|E"
 identity.fire()
 release()
 assert(not quick.started and cake.Text=="🍞" and Prompts.caseReady())
 assert(text.Text=="💫 Place 1 gold • Case 3" and Prompts.caseAction()=="Place 1 gold")
 -- Same action text, different recipe. A release must not place the replacement.
 press()
 treat.id,treat.key="StrawberryTart","StrawberryTart|E"
 attribute.fire()
 release()
 assert(not quick.started and cake.Text=="🥧" and sell.Text=="💰")
 local first=press()
 treat.id,treat.key="CountryBread","CountryBread|E"
 identity.fire()
 press()
 release(first)
 assert(not quick.started)
 release()
 assert(quick.started and quick.done)
 quick.started,quick.done=nil,nil
 release(first)
 assert(not quick.started)
 button.InputBegan.fire({UserInputType=Enum.UserInputType.MouseButton1})
 button.Activated.fire({UserInputType=Enum.UserInputType.MouseButton1})
 assert(quick.started and quick.done)
 quick.started,quick.done=nil,nil
 for _,recipe in recipeBook.List do
  for _,gold in {false,true} do
   treat.id,treat.magic,treat.key=recipe.id,gold,recipe.id..(if gold then "|E" else "")
   identity.fire()
   assert(cake.Text==recipe.icon and lower.Text=="Open Sell")
   assert(Prompts.caseAction()==(if gold then "Place 1 gold" else "Place 1"))
  end
 end
 me.goldOnly=true
 goldChanged.fire()
 assert(text.Text=="💫 Place 1 gold • Case 3" and lower.Text=="Open Sell")
 char.tool=nil
 char.ChildRemoved.fire(treat)
 assert(text.Text=="View gold • Case 3" and Prompts.caseAction()=="View gold" and not magic.fire)
 glass.attr.CaseFilled=4
 filled.fire()
 assert(text.Text=="Case 3 full • View")
 glass.attr.CaseFilled=3
 me.goldOnly=false
 goldChanged.fire()
 assert(text.Text=="Fill 1 • Case 3")
 press()
 glass.attr.CaseSlots=6
 slots.fire()
 release()
 assert(not quick.started and text.Text=="Fill 3 • Case 3")
 press()
 me.supply=2
 supplyChanged.fire()
 release()
 assert(not quick.started and text.Text=="Fill 2 • Case 3")
 me.supply=0
 supplyChanged.fire()
 assert(text.Text=="View case 3" and Prompts.caseAction()=="View case")
 press()
 me.supply=1
 supplyChanged.fire()
 release()
 assert(not quick.started and text.Text=="Fill 1 • Case 3" and Prompts.caseAction()=="Fill 1")
 me.supply=nil
 supplyChanged.fire()
 press()
 assert(text.Text=="Wait…" and not Prompts.caseReady())
 me.supply=3
 supplyChanged.fire()
 release()
 assert(not quick.started)
 assert(cake.Text=="🍰" and sell.Text=="💰" and lower.Text=="Open Sell")
 quick.PromptHidden.fire()
 assert(not filled.fire and not slots.fire and not supplyChanged.fire and not goldChanged.fire and not magic.fire and not identity.fire and not button.InputBegan.fire)
 assert(not changed.fire and not attribute.fire and not char.ChildAdded.fire and not char.ChildRemoved.fire)
 assert(not quick.Destroying.fire)
 show(quick,"Touch",{})
 quick.Destroying.fire()
 assert(not changed.fire and not attribute.fire and not quick.PromptHidden.fire)
 shopMenu.PromptHidden.fire()
 char.tool=nil
end

-- Fixed-width pictures leave room for a two-line free cart preview.
for mode,key in {Keyboard="E",Gamepad="X",Touch="Tap"} do
 for kind,icon in {Upgrades="📋",Recipes="📖",Display="💰",CartItem="🛒",Customer="🥧"} do
  local action=prompt(part(1,kind,7))
  action.KeyboardKeyCode={Name="E"}
  action.GamepadKeyCode=Enum.KeyCode.ButtonX
  action.ActionText=if kind=="CartItem" then "Look • 🍚 Rice Flour • 3 ✨" elseif kind=="Upgrades" then "Cottage plans" elseif kind=="Recipes" then "Open the spellbook" else "Open Sell"
  local screen={AbsoluteSize=size(568,270),resize=signal()}
  function screen:GetPropertyChangedSignal(k) assert(k=="AbsoluteSize") return self.resize end
  if kind=="Customer" then
   action.TreatIcon,action.ObjectText=icon,"The Fairy Godmother"
   action.OrderStep,action.ActionText="Serve","Serve 1"
  end
  show(action,mode,screen)
  local n=#created.TextLabel
  local badge,picture,label=created.TextLabel[n-2],created.TextLabel[n-1],created.TextLabel[n]
  assert(badge.Text==key and picture.Text==icon and label.TextScaled and label.Size.Y==40)
  assert(badge.Size.X==44 and picture.Size.X+label.Size.X+13+12+badge.Size.X<=230)
  if kind=="Customer" then
   local button=created.TextButton[#created.TextButton]
   local card=button.Parent
   local name=created.TextLabel[n-3]
   assert(card.Name=="CounterOrder" and card.Parent==screen and not button.Selectable)
   assert(name.Text==action.ObjectText and name.Parent==card and card.Size.Y>=44)
   for _,dims in {{568,270},{320,568},{414,270},{450,270},{840,320}} do
    screen.AbsoluteSize=size(dims[1],dims[2])
    screen.resize.fire()
    assert(card.Position.Y+name.Position.Y>=4 and card.Position.Y+44<=dims[2]-112)
    assert(card.Position.X>=8 and card.Position.X+card.Size.X<=dims[1]-8)
   end
   assert(label.Text==action.ActionText and picture.Text=="🥧")
  elseif kind=="CartItem" then
   assert(label.Text=="Look\n🍚 Rice Flour • 3 ✨")
   action.ActionText="Look • 🥛 Milk • 3 ✨"
   action:GetPropertyChangedSignal("ActionText").fire()
   assert(label.Text=="Look\n🥛 Milk • 3 ✨" and picture.Text=="🛒")
  else assert(label.Text==action.ActionText) end
  local tap=created.TextButton[#created.TextButton].Activated.fire
  action.PromptHidden.fire()
  tap()
  assert(not action.started and not Prompts.isShown(action) and not screen.resize.fire)
 end
end

-- The lectern and desk are almost nine studs apart, both with E/X.
-- Keep one winner regardless of insertion order or camera angle.
do
 local add,remove=services.Workspace.DescendantAdded.fire,services.Workspace.DescendantRemoving.fire
 local plans=prompt(part(30,"Upgrades",7))
 local book=prompt(part(21,"Recipes",7))
 local otherDesk=prompt(part(24,"Upgrades",8))
 local stall=prompt(part(90,"Stall",nil))
 stall.MaxActivationDistance=12
 add(stall)
 local door=prompt(part(60,"Shop",7))
 door.MaxActivationDistance=12
 add(door)
 local function at(x,winner)
  root.Position=position(x)
  step()
  for _,p in {plans,book,otherDesk,door,stall} do assert(p.Enabled==(p==winner)) end
 end
 for _,p in {book,plans,otherDesk} do p.MaxActivationDistance=10 add(p) end
 at(10,nil)
 at(11,book)
 at(24,book)
 at(25.5,plans)
 at(90,stall)
 at(72,door)
 at(72.01,nil)
 at(40,plans)
 at(40.1,nil)
 at(26,plans)
 show(plans,"Touch",{})
 local tap=created.TextButton[#created.TextButton].Activated.fire
 panel.Visible=true
 panel.changed.fire()
 tap()
 assert(not plans.started and not plans.Enabled and not book.Enabled)
 at(60,nil)
 remove(door)
 at(90,nil)
 remove(stall)
 remove(book)
 add(book)
 at(22,nil)
 panel.Visible=false
 panel.changed.fire()
 assert(book.Enabled and not plans.Enabled)
 tap()
 assert(not plans.started)
 plans.PromptHidden.fire()
 at(25.5,plans)
 plans.Parent.attr.Owner=8
 plans.Parent:GetAttributeChangedSignal("Owner").fire()
 at(26,book)
 book.Parent.attr.Hidden=true
 book.Parent:GetAttributeChangedSignal("Hidden").fire()
 at(26,nil)
 plans.Parent.attr.Owner=7
 plans.Parent:GetAttributeChangedSignal("Owner").fire()
 at(26,plans)
 for _,p in {book,plans,otherDesk} do
  remove(p)
  assert(not p.Parent:GetAttributeChangedSignal("Owner").fire and not p:GetPropertyChangedSignal("Enabled").fire)
 end
 root.Position=position(4)
 step()
end

-- Verify that the UI can follow directions without moving the player or opening
-- a remote station. A bed may be nearer, but the garden sign opens the seed list.
local Workspace,Players=services.Workspace,services.Players
local sign,desk,hidden,case=part(40,"Garden",7),part(60,"Upgrades",7),part(0,"Case",7),part(70,"Case",7)
hidden.attr.Hidden=true
local kit={FindFirstChild=function(_,name) return if name=="MixingPot" then pot.Parent else oven.Parent end}
local parts={other.Parent,bed.Parent,pot.Parent,oven.Parent,sign,desk,hidden,case}
local CollectionService=services.CollectionService
local wagon={}
local stationScans=0
function CollectionService:GetTagged(tag)
 if tag=="BakeryCartItem" then return wagon end
 assert(tag=="CozyBakeryStation")
 stationScans+=1
 return parts
end
for _,p in parts do
 p.Parent=kit
 p.IsDescendantOf=function(_,parent) return parent==Workspace end
end
local ticket,travelForRecipe,caseRecipe
local device,hint
local InputHints={kind=function() return device end,format=function(text)
 assert(text=="{E}" or text=="{F}")
 if text=="{F}" then return if device=="Touch" then "Tap its lower bubble" elseif device=="Gamepad" then "Press Y" else "Press F" end
 return if device=="Touch" then "Tap its bubble" elseif device=="Gamepad" then "Press X" else "Press E"
end}
local BakeryUI={close=function(walking) if not walking then ticket=nil end end,toast=function() end}
function BakeryUI.notify(_,message) hint=message end
local signLabels={}
local Widgets={label=function(parent,text,_,props)
 local label={Text=text,Parent=parent,IsA=function(_,name) return name=="TextLabel" end}
 signLabels[props.Name]=label
 if props.Name=="Caption" then
  local picture=signLabels.StationIcon
  parent.Parent.FindFirstChild=function(_,name,recursive)
   assert(recursive and (name=="Caption" or name=="StationIcon"))
   return if name=="Caption" then label else picture
  end
 end
 return label
end,corner=function() end,stroke=function() end}
local gui={resize=sharedSignal()}
function gui:GetPropertyChangedSignal(key) assert(key=="AbsoluteSize") return self.resize end
Enum.TextXAlignment={}
UDim2.fromScale=size
local function serverNow() return gui.testTime or 100 end
local lifetime=45
services.Debris={AddItem=function(_,marker,seconds) assert(marker.Parent==gui and seconds==lifetime) end}
local function pausePurchases() end
local state={data={tutorialDone=true,pot={},ovens={}}}
local currentPanel,stationPart
local Workers=(function() --[[FindWorkers]] end)()
local function typeof(v)
 if type(v)=="table" and v.PointToObjectSpace and v==me.gate then return "CFrame" end
 return type(v)
end
do
 local Recipes=recipeBook
 local Ingredients=(function() --[[Ingredients]] end)()
 local Upgrades=(function() --[[Upgrades]] end)()
 --[[HomeSelector]]
end
--[[Walk]]
do
 for _,pair in {{90,45},{101,45},{220,135},{230,145},{9999,150}} do
  lifetime=pair[2]
  local mark=drawWaypoint("Garden",part(3,"Bed",7),pair[1],"🍵")
  assert(signLabels.StationIcon.Text=="🍵" and mark:GetAttribute("Destination")=="Garden")
 end
 lifetime=45
end
for id,icon in {Pot="🥣",Oven="🔥",Case="🍰",Display="💰",Garden="🌱",Bed="🌱",Upgrades="📋",CartItem="🛒"} do
 local kind=if id=="Bed" then "Garden" else id
 local mark,caption=drawWaypoint(kind,part(3,id,7))
 assert(mark.Size.X==208 and not mark.Active and mark.LightInfluence==0)
 assert(signLabels.StationIcon.Text==icon and signLabels.StationIcon.Parent.Parent==mark)
 assert(caption==signLabels.Caption and caption.Text==(if kind=="Display" then "Open Sell" else stationNames[kind]))
 caption.Text="Garden • 8s"
 assert(signLabels.StationIcon.Text==icon)
end
root.Position=position(2)
assert(inReach(pot.Parent) and not inReach(oven.Parent))
assert(myStation("Garden")==bed.Parent and myStation("Garden",true)==sign)
bed.Parent.attr.GardenBed=2
assert(myStation("Bed",true,2)==bed.Parent and not myStation("Bed",true,1))
for _,attribute in {"Locked","Hidden","Owner"} do
 local old=bed.Parent.attr[attribute]
 bed.Parent.attr[attribute]=if attribute=="Owner" then 8 else true
 assert(not myStation("Bed",true,2))
 bed.Parent.attr[attribute]=old
end
assert(myStation("Workers")==desk and myStation("Display")==case)
do
 local door=part(14,"Shop",7)
 door.IsDescendantOf=case.IsDescendantOf
 table.insert(parts,door)
 assert(myStation("Shop")==door and inReach(door))
 root.Position=position(1.99)
 assert(not inReach(door))
 root.Position=position(2)
 door.attr.Hidden=true
 assert(not myStation("Shop") and not inReach(door))
 table.remove(parts)
end
assert(myStation("Case",true)==case)
do
 local further=part(90,"Case",7)
 further.IsDescendantOf=case.IsDescendantOf
 table.insert(parts,further)
 case.attr.CaseFilled,case.attr.CaseSlots=4,4
 further.attr.CaseFilled,further.attr.CaseSlots=4,6
 assert(myStation("Case",true)==further and myStation("Display",true)==case)
 further.attr.CaseFilled=6
 assert(myStation("Case",true)==case)
 case.attr.CaseFilled,case.attr.CaseSlots=nil,nil
 table.remove(parts)
end
for mode,key in {Keyboard="Press E",Gamepad="Press X",Touch="Tap the top bubble"} do
 device=mode
 for _,held in {true,false} do
  char.tool=if held then {GetAttribute=function(_,key) if key=="Enchanted" then return false end return "StrawberryTart" end} else nil
  assert(travelForRecipe("Case") and waypoint.Adornee==case)
  assert(hint=="Walk to the glass case.\n"..key.." • "..(if held then "Place 1" else "Fill case"))
 end
end
-- Sell can lead to a counter or a specific shelf. The inputs differ.
for mode,keys in {Keyboard={"Press F","Press E"},Gamepad={"Press Y","Press X"},Touch={"Tap its lower bubble","Tap its bubble"}} do
 device=mode
 assert(travelForRecipe("ShowOne") and waypoint.Adornee==case and waypoint:GetAttribute("ShowOne"))
 assert(waypoint:GetAttribute("Destination")=="Display" and signLabels.Caption.Text=="Open Sell")
 assert(hint=="Walk to the glass case.\n"..keys[1].." • Open Sell, then Show 1")
 BakeryUI.pointTo("Display",case)
 assert(not waypoint:GetAttribute("ShowOne"))
 assert(signLabels.StationIcon.Text=="💰" and signLabels.Caption.Text=="Open Sell")
 assert(hint=="Walk to the glass case.\n"..keys[1].." • Open Sell")
 BakeryUI.pointTo("Display",part(1,"Display",7))
 assert(hint=="Walk to the counter.\n"..keys[2].." • Open Sell")
end
-- Walking from the tart page only marks our own bowl. A missing station
-- must leave the previous trip intact, even if another player's pot is close.
do
 local before=root.Position
 for mode,key in {Keyboard="Press E",Gamepad="Press X",Touch="Tap its bubble"} do
  device=mode
  assert(travelForRecipe("Pot","StrawberryTart"))
  assert(waypoint.Adornee==pot.Parent and signLabels.StationIcon.Text=="🥣")
  assert(hint=="Walk to the bowl.\n"..key and root.Position==before)
  assert(ticket.recipeId=="StrawberryTart" and not ticket.wishKey)
 end
 local oldTicket,oldMarker=ticket,waypoint
 pot.Parent.attr.Owner=8
 assert(not travelForRecipe("Pot","StrawberryTart") and ticket==oldTicket and waypoint==oldMarker)
 pot.Parent.attr.Owner=7
end
-- A chosen trip replaces a passive marker even before the next clock tick.
local oldMark,oldLabel=drawWaypoint("Oven",oven.Parent)
returnGuide={id="Oven",marker=oldMark,label=oldLabel,untilTime=12}
caseRecipe="StrawberryTart"
assert(not inReach(desk) and not inReach(hidden) and not inReach(other.Parent))
assert(travelForRecipe("Pot","CountryBread",42) and waypoint.Adornee==pot.Parent)
assert(not caseRecipe and not returnGuide and oldMark.destroyed)
local first=waypoint
assert(travelForRecipe("Garden") and waypoint.Adornee==sign and first.destroyed)
assert(ticket.recipeId=="CountryBread" and ticket.wishKey==42 and root.Position.X==2)
root.Position=position(5)
assert(inReach(oven.Parent) and not inReach(pot.Parent))
root.Position.Z=4
assert(not inReach(oven.Parent))
root.Position=position(50)
assert(inReach(desk))
me.Character=nil
assert(not inReach(desk) and not myStation("Workers"))

-- The same compass serves both the first loaf and a child-selected trip.
local guideBottom,guidePart=0,pot.Parent
local hand,covered,hud
local Tutorial={target=function() return guidePart,hand end,cardBottom=function() return guideBottom end,
 covers=function() return covered end}
local point,visible,side={X=620,Y=200,Z=4},false,0
local camera={ViewportSize=size(600,480),
 CFrame={PointToObjectSpace=function() return {X=side} end},
 WorldToViewportPoint=function() return point,visible end}
Workspace.CurrentCamera=camera
local Palette={}
local tickTime=100
local os={clock=function() return tickTime end}
--[[Compass]]
me.Character=char
do
 local soil=bed.Parent
 local oldFind=soil.FindFirstChildWhichIsA
 soil.FindFirstChildWhichIsA=function() return bed end
 local neighbor=part(49,"Bed",8)
 neighbor.attr.GardenBed,neighbor.attr.CropId=2,"Strawberries"
 neighbor.IsDescendantOf=soil.IsDescendantOf
 table.insert(parts,neighbor)
 local oldTicket=ticket
 ticket={recipeId="StrawberryTart"}
 local before=root.Position
 soil.attr.CropId="Strawberries"
 assert(travelForRecipe("Garden",nil,nil,2) and waypoint.Adornee==soil)
 local marker,scans=waypoint,stationScans
 assert(marker:GetAttribute("BerryBed")==2 and signLabels.StationIcon.Text=="🍓")
 assert(navigationTarget()==soil and signLabels.Caption.Text=="Water berries")
 soil.attr.Watered=true
 assert(navigationTarget()==soil and signLabels.Caption.Text=="Growing")
 soil.attr.Ready=true
 assert(navigationTarget()==soil and signLabels.Caption.Text=="Pick berries")
 assert(waypoint==marker and stationScans==scans and root.Position==before)
 soil.attr.CropId=""
 navigationTarget()
 assert(marker.destroyed and not waypoint)
 assert(travelForRecipe("Garden",nil,nil,2) and waypoint.Adornee==sign and not waypoint:GetAttribute("BerryBed"))
 soil.attr.CropId="Strawberries"
 assert(travelForRecipe("Garden",nil,nil,2) and waypoint.Adornee==soil)
 soil.attr.Locked=true
 navigationTarget()
 assert(not waypoint and ticket.recipeId=="StrawberryTart")
 soil.attr.CropId,soil.attr.Locked,soil.attr.Ready,soil.attr.Watered=nil,nil,nil,nil
 soil.FindFirstChildWhichIsA=oldFind
 table.remove(parts)
 ticket=oldTicket
end
do
 local stall=part(100,"Stall",nil)
 stall.attr.StallId="Fruit"
 stall.IsDescendantOf=case.IsDescendantOf
 stall.FindFirstChildWhichIsA=function() return nil end
 local tagged=CollectionService.GetTagged
 function CollectionService:GetTagged(tag)
  assert(tag==Constants.StallTag)
  return {stall}
 end
 for _,spot in Market.Stalls do
  stall.attr.StallId=spot.id
  BakeryUI.findStall(spot)
  assert(signLabels.Caption.Text==spot.name and signLabels.StationIcon.Text==spot.icon)
  assert(navigationTarget()==stall and waypoint:GetAttribute("StallId")==spot.id)
  stall.attr.StallId="Other"
  navigationTarget()
  assert(not waypoint)
 end
 CollectionService.GetTagged=tagged
end
root.Position=position(60.5)
local casePrompt,stockPrompt=prompt(case,76),prompt(case)
casePrompt.MaxActivationDistance,stockPrompt.MaxActivationDistance=9,9
stockPrompt.Quick=true
local controls={StationPrompt=stockPrompt,MenuPrompt=casePrompt}
case.FindFirstChild=function(_,key) return controls[key] end
case.FindFirstChildWhichIsA=function() error("Never infer the intended case bubble from child order") end
assert(travelForRecipe("Display") and waypoint.Adornee==case)
visible=true
assert(navigationTarget()==case and waypoint) -- case menu range exceeds bubble range
visible=false
root.Position=position(62)
assert(navigationTarget()==case and waypoint) -- nearby but behind us
assert(compassDirection(camera,case.Position,0)==0)
point.X=-7
assert(compassDirection(camera,case.Position,0)==180)
point.X=324
point.Y=-2
assert(compassDirection(camera,case.Position,0)==-90)
point.Y=492
assert(compassDirection(camera,case.Position,0)==90)
point.Z=-1
side=-1
assert(compassDirection(camera,case.Position,0)==180)
side=0.06
assert(compassDirection(camera,case.Position,180)==180)
side=1
assert(compassDirection(camera,case.Position,180)==0)
point.Z,point.Y,visible=5,200,true
assert(compassDirection(camera,case.Position,0)==nil and navigationTarget()==case and waypoint)
show(stockPrompt,"Touch",{})
assert(navigationTarget()==case and waypoint) -- upper bubble never ends a Sell trip
controls.MenuPrompt=nil
assert(navigationTarget()==case and waypoint)
controls.MenuPrompt=casePrompt
show(casePrompt,"Touch",{})
casePrompt.Enabled=false
assert(navigationTarget()==case and waypoint)
casePrompt.Enabled=true
assert(navigationTarget()==guidePart and not waypoint)
stockPrompt.PromptHidden.fire()
assert(travelForRecipe("Case") and navigationTarget()==case and waypoint)
controls.StationPrompt=casePrompt
assert(navigationTarget()==case and waypoint)
controls.StationPrompt=stockPrompt
show(stockPrompt,"Touch",{})
-- An early prompt can appear before its case counts arrive.
assert(navigationTarget()==case and waypoint)
case.attr.CaseIndex,case.attr.CaseSlots,case.attr.CaseFilled=2,4,1
assert(navigationTarget()==guidePart and not waypoint)
stockPrompt.PromptHidden.fire()
casePrompt.PromptHidden.fire()

-- A helper fills the destination on the walk. Only a stocking sign
-- follows available shelf space. Neither sign activates a prompt.
do
 local otherCase=part(54,"Case",7)
 otherCase.IsDescendantOf=case.IsDescendantOf
 otherCase.attr.CaseIndex,otherCase.attr.CaseSlots=1,4
 local quick=prompt(otherCase)
 quick.Quick,quick.MaxActivationDistance=true,9
 otherCase.FindFirstChild=function(_,key) return if key=="StationPrompt" then quick else nil end
 table.insert(parts,otherCase)
 assert(myStation("Case",true)==case) -- confirmed free before unknown
 otherCase.attr.CaseFilled=0
 assert(myStation("Case",true)==otherCase) -- exact tie, lower index
 root.Position=position(63)
 -- Sell and the physical case must agree. An outdated nearby case,
 -- a different owner or an unloaded shelf cannot start the walk.
 local previous=waypoint
 local close,toast=BakeryUI.close,BakeryUI.toast
 local closes,waits=0,0
 BakeryUI.close=function(walking) assert(walking) closes+=1 end
 BakeryUI.toast=function(text) assert(text:find("Find case")) waits+=1 end
 local available={[1]=true}
 otherCase.attr.CaseFilled=nil
 BakeryUI.findOpenCase(available)
 otherCase.attr.CaseFilled=4
 BakeryUI.findOpenCase(available)
 otherCase.attr.CaseFilled,otherCase.attr.Hidden=0,true
 BakeryUI.findOpenCase(available)
 otherCase.attr.Hidden,otherCase.attr.Owner=nil,8
 BakeryUI.findOpenCase(available)
 assert(waits==4 and closes==0 and waypoint==previous)
 otherCase.attr.Owner=7
 local scansBefore=stationScans
 BakeryUI.findOpenCase(available)
 assert(closes==1 and waypoint.Adornee==otherCase and waypoint:GetAttribute("Destination")=="Case")
 assert(stationScans==scansBefore+1 and not quick.started and not stockPrompt.started)
 assert(BakeryUI.findOpenCase(available,true))
 assert(waypoint.Adornee==otherCase and waypoint:GetAttribute("ShowOne") and waypoint:GetAttribute("Destination")=="Display")
 BakeryUI.close,BakeryUI.toast=close,toast
 assert(travelForRecipe("Case") and waypoint.Adornee==case)
 local mark=waypoint
 local scans=stationScans
 for _=1,10 do assert(navigationTarget()==case) end
 assert(scans==stationScans)
 show(stockPrompt,"Touch",{})
 case.attr.CaseFilled=4
 assert(navigationTarget()==otherCase and waypoint==mark and mark.Adornee==otherCase)
 stockPrompt.PromptHidden.fire()
 case.attr.CaseFilled=1
 assert(navigationTarget()==otherCase) -- do not bounce back
 otherCase.attr.Hidden=true
 assert(navigationTarget()==case)
 otherCase.attr.Hidden=nil
 case.attr.Owner=8
 assert(navigationTarget()==otherCase)
 case.attr.Owner,case.attr.CaseFilled=7,4
 otherCase.attr.CaseFilled=4
 show(stockPrompt,"Touch",{})
 assert(navigationTarget()==case and signLabels.Caption.Text=="Full • View")
 scans=stationScans
 for _=1,4 do tickTime+=0.1 assert(navigationTarget()==case) end
 assert(stationScans==scans)
 otherCase.attr.CaseFilled=3
 tickTime+=0.11
 assert(navigationTarget()==otherCase and waypoint==mark and stationScans==scans+1)
 assert(signLabels.Caption.Text==stationNames.Case)
 stockPrompt.PromptHidden.fire()
 quick.Enabled=false
 show(quick,"Touch",{})
 assert(navigationTarget()==otherCase)
 quick.Enabled=true
 assert(navigationTarget()==guidePart and not waypoint)
 quick.PromptHidden.fire()
 -- Prefer a shelf with space but only finish at the lower Sell prompt.
 assert(travelForRecipe("ShowOne") and waypoint.Adornee==otherCase)
 case.attr.CaseFilled,otherCase.attr.CaseFilled=3,4
 show(stockPrompt,"Touch",{})
 assert(navigationTarget()==case and signLabels.Caption.Text=="Open Sell")
 case.attr.CaseFilled=4
 assert(navigationTarget()==case and signLabels.Caption.Text=="Open Sell")
 show(casePrompt,"Touch",{})
 assert(navigationTarget()==guidePart and not waypoint)
 stockPrompt.PromptHidden.fire()
 casePrompt.PromptHidden.fire()
 otherCase.attr.CaseFilled=3
 assert(travelForRecipe("Display") and waypoint.Adornee==case)
 assert(navigationTarget()==case and signLabels.Caption.Text=="Open Sell")
 show(casePrompt,"Touch",{})
 assert(navigationTarget()==guidePart and not waypoint)
 casePrompt.PromptHidden.fire()
 assert(not quick.started and not stockPrompt.started and not casePrompt.started)
 table.remove(parts)
 case.attr.CaseFilled=1
 root.Position=position(62)
end
assert(travelForRecipe("Garden"))
sign.attr.Owner=8
assert(navigationTarget()==guidePart and not waypoint)
for _,layout in {{320,500,250},{320,640,260},{568,320,78},{1024,760,118},{480,320,220},{375,740,0}} do
 local screen=size(layout[1],layout[2])
 guideBottom=layout[3]
 for _,angle in {0,90,180,-90} do
  local pos=compassPosition(screen,angle)
  assert(pos.X>=36 and pos.X<=screen.X-36 and pos.Y>=36 and pos.Y<=screen.Y-95)
  if guideBottom>145 then assert(pos.Y>=guideBottom+36 or (pos.X>=269 and pos.Y<=108)) end
  if screen.Y>=500 then assert(pos.Y<=screen.Y-140) end
 end
end

-- Drive the actual compass update with Pip behind the baker. The local
-- visitor has no station owner while walking, and never accepts input here.
local cub=part(10,nil,nil)
local model={Name="Pip_Me",PrimaryPart=cub,streamed=true,
 IsA=function(_,name) return name=="Model" end,
 IsDescendantOf=function(self,parent) return self.streamed and parent==Workspace end}
cub.Parent=model
visitingPip=cub
function me:GetAttribute(key)
 if key=="CaseGoldOnly" then return self.goldOnly end
 if key=="CaseFillCount" then return self.supply end
 if key=="BakeryGate" then return self.gate end
 assert(key=="PipVisit")
 return self.visitor
end
me.visitor=model.Name
local refresh,icon
task.spawn=function(fn) refresh=coroutine.wrap(fn) end
task.wait=coroutine.yield
Widgets.corner=function() end
Widgets.stroke=function() end
local stationLabel=Widgets.label
Widgets.label=function(parent)
 if parent.Name~="StationCompass" then return {} end
 icon={}
 return icon
end
gui.Parent,gui.AbsoluteSize=true,size(600,480)
buildCompass()
local disc,bear
for _,object in created.Frame do
 if object.Name=="StationCompass" then disc=object end
 if object.Name=="Pip" then bear=object end
end
assert(bear and bear.Parent==disc and not bear.Selectable and not disc.Active)
local function stepCompass()
 assert(refresh()==0.1)
end
visible=false
point.Z,side=-1,-1
stepCompass()
assert(navigationTarget()==guidePart and disc.Visible and not bear.Visible and icon.Text=="🥣")
guidePart=nil
stepCompass()
assert(disc.Visible and bear.Visible and icon.Text=="" and disc.Position.X==40)
side=1
stepCompass()
assert(disc.Position.X==560)
panel.Visible=true
stepCompass()
assert(not disc.Visible)
panel.Visible=false
-- Offscreen public counters use their own pictures. A reassigned counter
-- must lose the marker, even if its new owner is the local player.
do
 local stall=part(100,"Stall",nil)
 stall.IsDescendantOf=case.IsDescendantOf
 stall.FindFirstChildWhichIsA=function() return nil end
 for _,spot in Market.Stalls do
  stall.attr.StallId,stall.attr.Owner=spot.id,nil
  local mark=drawWaypoint("Stall",stall,nil,spot.icon,spot.name)
  mark:SetAttribute("StallId",spot.id)
  stepCompass()
  assert(disc.Visible and not bear.Visible and icon.Text==spot.icon)
  stall.attr.Owner=7
  stepCompass()
  assert(not waypoint and bear.Visible and mark.destroyed)
 end
end
-- Start at the real desk. Follow the current team's root, never a
-- matching worker on another plot, even during a second hire.
do
 local function checkTeam()
  local before,old,labels,clock=root.Position,desk.Parent,Widgets.label,tickTime
  local function child(o,n) return o[n] end
  local cottage={FindFirstChild=child,attr={Owner=7},GetAttribute=function(o,k) return o.attr[k] end,IsDescendantOf=desk.IsDescendantOf}
  desk.Parent,stationPart,currentPanel=cottage,desk,"Workers"
  Widgets.label=stationLabel
  state.data.workers={}
  local scans=stationScans
  root.Position=position(60)
  BakeryUI.findWorker("OvenKeeper")
  assert(not waypoint)
  for _,worker in Workers.List do
   local id=worker.id
   state.data.workers[id]=true
   root.Position=position(40)
   BakeryUI.findWorker(id)
   assert(not waypoint)
   root.Position=position(60)
   cottage.attr.Owner=8
   BakeryUI.findWorker(id)
   assert(not waypoint)
   cottage.attr.Owner=7
   BakeryUI.findWorker(id)
   local mark=waypoint
   local link=created.ObjectValue[#created.ObjectValue]
   assert(link.Name=="Cottage" and link.Value==cottage and link.Parent==mark)
   function link:IsA(kind) return kind=="ObjectValue" end
   mark.Cottage,mark.FindFirstChild=link,child
   assert(signLabels.Caption.Text==worker.name and signLabels.StationIcon.Text==worker.icon and hint==worker.findHint)
   cottage.Workers=nil
   assert(not navigationTarget() and waypoint==mark)
   local function replace(owner,key)
    local g=part(80,nil,owner)
    g.attr.HelperId=key
    cottage.Workers={FindFirstChild=child,["Worker_"..id]={FindFirstChild=child,Root=g}}
    return g
   end
   replace(8,id)
   assert(not navigationTarget() and not mark.Adornee)
   replace(7,"Different")
   assert(not navigationTarget() and not mark.Adornee)
   local g=replace(7,id)
   assert(navigationTarget()==g and mark.Adornee==g and not mark.RetryUntil)
   stepCompass()
   assert(disc.Visible and not bear.Visible and icon.Text==worker.icon)
   g=replace(7,id)
   root.Position=position(72)
   assert(navigationTarget()==g and mark.Adornee==g)
   if id=="Crier" then
    cottage.Workers=nil
    assert(not navigationTarget() and not mark.Adornee)
    tickTime+=9
    navigationTarget()
   elseif id=="Gardener" then
    cottage.attr.Owner=8
    navigationTarget()
   elseif id=="Apprentice" then
    drawWaypoint("Upgrades",desk)
    assert(mark.destroyed)
    waypoint:Destroy()
    waypoint=nil
   else
    point.Z,visible=5,true
    navigationTarget()
    point.Z,visible=-1,false
   end
   assert(not waypoint and mark.destroyed)
  end
  assert(stationScans==scans)
  root.Position,desk.Parent,Widgets.label,tickTime=before,old,labels,clock
  state.data.workers,stationPart,currentPanel=nil,nil,nil
 end
 checkTeam()
end
desk.FindFirstChildWhichIsA=function() return {Enabled=true,MaxActivationDistance=9} end
assert(travelForRecipe("Workers"))
stepCompass()
assert(navigationTarget()==desk and disc.Visible and not bear.Visible and icon.Text=="📋")
-- The station is in view but its raised sign is clipped or under a card.
do
 local offset=setmetatable({},{__add=function(_,v) return v end})
 local raised={X=300,Y=200,Z=4}
 function camera:WorldToScreenPoint(v) return if v==offset then raised else point end
 local function dimensions(x,y) return {X={Offset=x},Y={Offset=y}} end
 waypoint.StudsOffsetWorldSpace=offset
 waypoint.Size=dimensions(208,42)
 guideBottom=0
 point.X,point.Y,point.Z,visible=300,250,5,true
 stepCompass()
 assert(not disc.Visible and waypoint.Enabled)
 for _,test in {{300,89,4},{103,200,4},{497,200,4},{300,200,-1}} do
  raised.X,raised.Y,raised.Z=test[1],test[2],test[3]
  stepCompass()
  assert(disc.Visible and icon.Text=="📋" and not waypoint.Enabled and not disc.Active)
  assert(disc.Position.X==242 and disc.Position.Y==250)
 end
 raised.X,raised.Y,raised.Z=300,200,4
 covered=true
 stepCompass()
 assert(disc.Visible and not waypoint.Enabled)
 covered=false
 hud={AbsolutePosition=size(12,8),AbsoluteSize=size(216,136)}
 stepCompass()
 assert(disc.Visible and not waypoint.Enabled)
 hud=nil
 stepCompass()
 assert(not disc.Visible and waypoint.Enabled)
 -- Short landscape uses the existing safe lane.
 raised.Y=10
 gui.AbsoluteSize=size(568,320)
 UDim2.fromOffset=dimensions
 stepCompass()
 assert(disc.Visible and disc.Position.X.Offset==528 and disc.Position.Y.Offset==177)
 UDim2.fromOffset=size
 gui.AbsoluteSize=size(600,480)
 visible=false
 stepCompass()
 assert(disc.Visible and waypoint.Enabled)
 -- A visible prompt supersedes the tutorial fallback even if the hand clips.
 hand={GetAttribute=function() return nil end,StudsOffsetWorldSpace=offset,Size=dimensions(50,50),SizeOffset=size(0,0)}
 guidePart=pot.Parent
 local guidePrompt=prompt(guidePart)
 guidePart.FindFirstChildWhichIsA=function() return guidePrompt end
 visible=true
 waypoint:Destroy()
 waypoint=nil
 stepCompass()
 assert(disc.Visible and icon.Text=="🥣")
 show(guidePrompt,"Touch",{})
 stepCompass()
 assert(not disc.Visible)
 guidePrompt.PromptHidden.fire()
 raised.Y=180
 stepCompass()
 assert(not disc.Visible)
 hand,guidePart=nil,nil
 -- While the cue is clipped, only the intended control can replace it.
 root.Position=position(62)
 raised.Y=10
 for _,trip in {"Display","Case"} do
  local sell=trip=="Display"
  local right=if sell then casePrompt else stockPrompt
  local wrong=if sell then stockPrompt else casePrompt
  local picture=if sell then "💰" else "🍰"
  assert(travelForRecipe(trip))
  waypoint.StudsOffsetWorldSpace=offset
  waypoint.Size=dimensions(208,42)
  show(wrong,"Touch",{})
  visible=false
  point.Z=-1
  stepCompass()
  assert(disc.Visible and icon.Text==picture and waypoint)
  point.Z,visible=4,true
  stepCompass()
  assert(disc.Visible and icon.Text==picture and waypoint and not waypoint.Enabled)
  show(right,"Touch",{})
  stepCompass()
  assert(not waypoint and not disc.Visible)
  right.PromptHidden.fire()
  wrong.PromptHidden.fire()
 end
 visible=false
 point.Z=-1
 local soil=bed.Parent
 local find=soil.FindFirstChildWhichIsA
 local labels=Widgets.label
 Widgets.label=stationLabel
 soil.FindFirstChildWhichIsA=function() return bed end
 soil.attr.CropId="Strawberries"
 assert(travelForRecipe("Garden",nil,nil,2))
 stepCompass()
 assert(disc.Visible and icon.Text=="🍓" and waypoint.Adornee==soil)
 soil.attr.CropId=nil
 soil.FindFirstChildWhichIsA=find
 Widgets.label=labels
 assert(travelForRecipe("Workers"))
end
desk.attr.Hidden=true
stepCompass()
assert(not waypoint and disc.Visible and bear.Visible)
point.Z,visible=4,true
stepCompass()
assert(not disc.Visible)
visible=false
me.visitor="Pip_Other"
stepCompass()
assert(not disc.Visible and not navigationTarget())
me.visitor=model.Name
model.streamed=false
stepCompass()
assert(not disc.Visible)
model.streamed=true
model.PrimaryPart=nil
stepCompass()
assert(not disc.Visible)
model.PrimaryPart=cub
me.Character=nil
stepCompass()
assert(not disc.Visible)
me.Character=char
stepCompass()
assert(disc.Visible and bear.Visible)
visitingPip=nil
stepCompass()
assert(not disc.Visible)

-- The wagon belongs to everyone. Follow the closest bubble from
-- another side, with no charge or movement when marking the trip.
do
 local function item(index,x)
  local h=part(x,"CartItem")
  h.attr.CartIndex=index
  h.IsDescendantOf=case.IsDescendantOf
  local p=prompt(h)
  h.FindFirstChildWhichIsA=function() return p end
  services.Workspace.DescendantAdded.fire(p)
  table.insert(wagon,h)
  return h,p
 end
 local a,pa=item(2,100)
 local b,pb=item(1,106)
 root.Position=position(65)
 step()
 assert(travelForRecipe("CartItem") and waypoint.Adornee==a and root.Position.X==65)
 assert(not pa.Enabled and not pb.Enabled)
 visible=false
 stepCompass()
 assert(disc.Visible and icon.Text=="🛒" and not bear.Visible)
 root.Position=position(103)
 step()
 assert(pb.Enabled and not pa.Enabled)
 panel.Visible=true
 panel.changed.fire()
 assert(not pb.Enabled and not pa.Enabled)
 panel.Visible=false
 panel.changed.fire()
 assert(pb.Enabled and not pa.Enabled)
 visible=true
 assert(navigationTarget()==b and waypoint.Adornee==b)
 show(pb,"Touch",{})
 assert(not navigationTarget() and not waypoint)
 pb.PromptHidden.fire()
 b.attr.Hidden=true
 b:GetAttributeChangedSignal("Hidden").fire()
 step()
 assert(pa.Enabled and not pb.Enabled and myStation("CartItem",true)==a)
 a.attr.Owner=8
 a:GetAttributeChangedSignal("Owner").fire()
 step()
 assert(not pa.Enabled and not myStation("CartItem",true))
 services.Workspace.DescendantRemoving.fire(pa)
 services.Workspace.DescendantRemoving.fire(pb)
 assert(not a:GetAttributeChangedSignal("Owner").fire)
end

-- No cottage instances are required on the client. Only an assigned player
-- gets the house cue. Existing trips, menus, tutorial and Pip have priority.
do
 local initial=#created.Frame
 local saved=root.Position
 root.Position={X=0,Y=3,Z=100}
 local gate={Position={X=2,Y=4,Z=9},PointToObjectSpace=function(_,p) return p end}
 local projected
 function camera:WorldToViewportPoint(p) projected=p return point,visible end
 function camera:WorldToScreenPoint(p) assert(p==gate.Position) return point end
 guideBottom=0
 visible=false
 point.Z,side=-1,-1
 stepCompass()
 assert(not disc.Visible)
 me.gate="invalid"
 stepCompass()
 assert(not disc.Visible)
 me.gate=gate
 stepCompass()
 assert(projected==gate.Position and disc.Visible and icon.Text=="🏡" and disc.Position.X==40)
 assert(not disc.Active and not disc.Selectable and not waypoint)
 side=1
 stepCompass()
 assert(disc.Position.X==560)
 point.X,point.Y,point.Z,visible=300,310,5,true
 stepCompass()
 assert(disc.Visible and disc.Position.X==300 and disc.Position.Y==256)
 assert(root.Position.Z==100 and not waypoint and #created.Frame==initial)
 panel.Visible=true
 stepCompass()
 assert(not disc.Visible)
 panel.Visible=false
 guidePart=pot.Parent
 stepCompass()
 assert(not disc.Visible)
 guidePart=nil
 visitingPip=cub
 stepCompass()
 assert(not disc.Visible)
 visible=false
 point.Z=-1
 stepCompass()
 assert(bear.Visible and icon.Text=="")
 visitingPip=nil
 returnGuide={untilTime=100}
 stepCompass()
 assert(not disc.Visible)
 returnGuide=nil
 stepCompass()
 assert(disc.Visible and not bear.Visible and icon.Text=="🏡")
 root.Position=saved
 desk.attr.Hidden=nil
 assert(travelForRecipe("Workers"))
 stepCompass()
 assert(waypoint and disc.Visible and icon.Text=="📋")
 waypoint:Destroy()
 waypoint=nil
 root.Position={X=0,Y=3,Z=2}
 stepCompass()
 assert(disc.Visible and icon.Text=="🏡")
 root.Position.Z=-1
 stepCompass()
 assert(not disc.Visible)
 root.Position.Z=5
 stepCompass()
 assert(not disc.Visible)
 root.Position.Z=10
 stepCompass()
 assert(disc.Visible)
 me.Character=nil
 stepCompass()
 assert(not disc.Visible)
 me.Character=char
 root.Position.Z=-26
 stepCompass()
 assert(not disc.Visible)
 root.Position.Z=100
 stepCompass()
 assert(disc.Visible)
 me.gate=nil
 stepCompass()
 assert(not disc.Visible)
 -- Sweep the visible gate across phone and desktop layouts. The picture
 -- stays in the safe area and the arrow still aims at the actual opening.
 UDim2.fromOffset=function(x,y) return {X={Offset=x},Y={Offset=y}} end
 visible,point.Z=true,5
 for _,layout in {{320,500,250},{320,640,260},{568,320,78},{1024,760,118},{480,320,220},{375,740,0},{1366,768,0}} do
  local screen=size(layout[1],layout[2])
  guideBottom=layout[3]
  for i=0,20 do
   for j=0,10 do
    point.X,point.Y=screen.X*i/20,screen.Y*j/10
    local angle,pos=homePointer(camera,gate.Position,screen,0)
    local x,y=pos.X.Offset,pos.Y.Offset
    assert(x>=36 and y>=36 and x<=screen.X-36 and y<=screen.Y-95)
    if guideBottom>145 then assert(y>=guideBottom+36 or (x>=269 and y<=108)) end
    local dx,dy=point.X-x,point.Y-y
    local rad=math.rad(angle)
    assert(math.abs(dx*math.sin(rad)-dy*math.cos(rad))<0.001 and dx*math.cos(rad)+dy*math.sin(rad)>=0)
   end
  end
 end
 UDim2.fromOffset=size
 root.Position=saved
end

-- A deliberate home trip from town reaches the gate even while the pot
-- is absent. A visitor or a tutorial hint must not steal the route.
do
 local labels,saved,clock=Widgets.label,root.Position,tickTime
 local oldTicket,oldPanel,oldHint=ticket,currentPanel,hint
 local oldScreen=camera.WorldToScreenPoint
 local gate={Position=position(0),PointToObjectSpace=function(_,p) return p end}
 local function stand(z)
  root.Position=position(14)
  root.Position.Z=z
 end
 Widgets.label=stationLabel
 visible,point.Z,side=false,-1,-1
 guideBottom=0
 lifetime=90
 ticket={recipeId="CountryBread",wishKey=42}
 local packed=ticket
 stand(100)
 currentPanel="Market"
 assert(not travelForRecipe("Pot") and not waypoint)
 me.gate=gate
 local priorData=state.data
 local function returning(kind)
  local d={tutorialDone=true,ovens={},pot={},garden={},ingredients={},upgrades={},coins=6,recipes={StrawberryTart=true}}
  if kind=="Garden" then
   d.pot={choice="StrawberryTart",added={Sugar=1,Butter=1,Flour=1,Strawberries=1}}
  elseif kind=="Oven" then d.pot={recipeId="CountryBread",readyAt=104} end
  return d
 end
 for _,trip in {{"Market","Pot",pot.Parent,"🥣"},{"Market","Oven",oven.Parent,"🔥"},{"Pantry","Garden",sign,"🌱"},{"Pantry","Pot",pot.Parent,"🥣"}} do
  local menu,kind,holder,picture=table.unpack(trip)
  state.data=returning(kind)
  local owner,find=holder.attr.Owner,holder.FindFirstChildWhichIsA
  holder.FindFirstChildWhichIsA=function() return nil end
  holder.attr.Owner=8
  stand(100)
  currentPanel=menu
  local before,scans=root.Position,stationScans
  assert(travelForRecipe(kind) and ticket==packed)
  local mark=waypoint
  assert(mark.HomeGate==gate and mark.Destination==kind and not mark.Adornee)
  currentPanel=nil
  visitingPip=cub
  guidePart=pot.Parent
  for i=1,10 do
   stepCompass()
   assert(disc.Visible and icon.Text=="🏡" and not bear.Visible and not mark.Adornee)
  end
  assert(stationScans==scans and root.Position==before)
  stand(-1)
  stepCompass()
  assert(stationScans==scans+1 and not mark.Adornee and not disc.Visible)
  holder.attr.Owner=7
  tickTime+=0.49
  stepCompass()
  assert(stationScans==scans+1 and not mark.Adornee)
  tickTime+=0.02
  stepCompass()
  assert(stationScans==scans+2 and mark.Adornee==holder and disc.Visible and icon.Text==picture)
  for i=1,5 do stepCompass() end
  assert(stationScans==scans+2 and ticket==packed)
  holder.attr.Hidden=true
  stepCompass()
  assert(not mark.Adornee)
  tickTime+=8.5
  stepCompass()
  assert(not waypoint and mark.destroyed)
  holder.attr.Hidden=nil
  holder.attr.Owner,holder.FindFirstChildWhichIsA=owner,find
 end
 guidePart,visitingPip=nil,nil
 -- Run the real compass loop through a timer boundary and helper snapshots.
 -- A route change must update the picture, caption and target together.
 local function checkWalk()
  local gardenOwner=sign.attr.Owner
  sign.attr.Owner=7
  local original={}
  for _,holder in {pot.Parent,oven.Parent,sign} do
   original[holder]=holder.FindFirstChildWhichIsA or false
   holder.FindFirstChildWhichIsA=function() return nil end
  end
  local function start(kind)
   stand(90)
   currentPanel="Pantry"
   state.data=returning(kind)
   assert(travelForRecipe(kind))
   currentPanel=nil
   return waypoint
  end
  local function expect(mark,kind,holder,picture)
   root.Position=position(24)
   root.Position.Z=-2
   stepCompass()
   assert(mark==waypoint and mark.Adornee==holder and mark.Destination==kind)
   assert(icon.Text==picture and signLabels.StationIcon.Text==picture)
   assert(signLabels.Caption.Text==stationNames[kind] and ticket==packed)
  end
  local mark=start("Pot")
  state.data.ovens["1"]={recipeId="CountryBread",readyAt=101}
  local scans=stationScans
  gui.testTime=101
  stepCompass()
  assert(stationScans==scans and icon.Text=="🏡")
  expect(mark,"Oven",oven.Parent,"🔥")
  assert(stationScans==scans+1)
  state.data=returning("Pot") -- Ember picked up the tray.
  expect(mark,"Pot",pot.Parent,"🥣")
  scans=stationScans
  for i=1,20 do stepCompass() end
  assert(stationScans==scans)
  state.data=table.clone(state.data)
  stepCompass()
  assert(stationScans==scans)
  -- No snapshot is required for a timer to finish inside the gate.
  mark=start("Pot")
  state.data.ovens["1"]={recipeId="CountryBread",readyAt=103}
  expect(mark,"Pot",pot.Parent,"🥣")
  gui.testTime=103
  expect(mark,"Oven",oven.Parent,"🔥")
  root.Position=position(6)
  root.Position.Z=-1
  state.data=returning("Pot")
  stepCompass()
  assert(mark.Adornee==oven.Parent and mark.Destination=="Oven")
  -- Retain a deliberate garden visit until Fern supplies the missing berry.
  mark=start("Garden")
  state.data.ovens["1"]={recipeId="CountryBread",readyAt=103}
  expect(mark,"Garden",sign,"🌱")
  state.data=returning("Garden")
  state.data.ingredients.Strawberries=1
  expect(mark,"Pot",pot.Parent,"🥣")
  -- Maple starts a batch while the pot is missing from the client.
  mark=start("Pot")
  pot.Parent.attr.Hidden=true
  stand(-1)
  stepCompass()
  assert(not mark.Adornee and mark.RetryUntil)
  state.data=returning("Oven")
  tickTime+=0.51
  expect(mark,"Oven",oven.Parent,"🔥")
  assert(not mark.RetryUntil and not mark.CheckHomeAt)
  pot.Parent.attr.Hidden=nil
  gui.testTime=nil
  sign.attr.Owner=gardenOwner
  for holder,find in original do holder.FindFirstChildWhichIsA=find or nil end
 end
 checkWalk()
 stand(90)
 currentPanel="Market"
 for _,reason in {"panel","gate","respawn","expired","different"} do
  assert(travelForRecipe("Pot"))
  local mark=waypoint
  if reason=="panel" then panel.Visible=true
  elseif reason=="gate" then me.gate=nil
  elseif reason=="respawn" then me.Character=nil
  elseif reason=="expired" then mark.Parent=nil
  else
   lifetime=45
   drawWaypoint("Upgrades",desk)
   assert(mark.destroyed and waypoint.Adornee==desk)
   waypoint:Destroy()
   waypoint=nil
  end
  stepCompass()
  assert(not waypoint and mark.destroyed)
  me.Character,me.gate,panel.Visible=char,gate,false
 end
 state.data=priorData
 Widgets.label,root.Position,tickTime=labels,saved,clock
 camera.WorldToScreenPoint=oldScreen
 ticket,currentPanel,hint=oldTicket,oldPanel,oldHint
 me.gate=nil
end

-- Directions are private and temporary. They don't operate the machine
-- or replace another trip, the tutorial, an open panel or a wish ticket.
do
 local receive
 local openPanel={OnClientEvent={Connect=function(_,fn) receive=fn end}}
 --[[OpenOrder]]
 Widgets.label=stationLabel
 sign.attr.Owner=7
 local h=part(5,"Customer",7)
 local p=prompt(h)
 p.OrderStep,p.TreatIcon="Pot","🥧"
 p.OrderRecipe,p.CounterRound,h.attr.CounterRound="StrawberryTart",1,1
 function h:IsDescendantOf(w) return w==Workspace end
 function h:FindFirstChild(k) assert(k=="ProximityPrompt") return self.current end
 h.current=p
 function p:IsDescendantOf(w) return self.Parent==h and w==Workspace end
 local function ask() receive("OrderGuide",p.OrderStep,p) end
 root.Position=position(30)
 local saved=root.Position
 guidePart=nil
 ticket={recipeId="CountryBread",wishKey=4}
 assert(not waypoint)
 state.data.tutorialDone=false
 ask()
 assert(not waypoint)
 state.data.tutorialDone=true
 panel.Visible=true
 ask()
 assert(not waypoint)
 panel.Visible=false
 h.attr.Owner=8
 ask()
 assert(not waypoint)
 h.attr.Owner=7
 receive("OrderGuide","Oven",p)
 receive("OrderGuide","Pot",nil)
 assert(not waypoint)
 ask()
 assert(waypoint and waypoint.Adornee==pot.Parent and signLabels.Caption.Text=="★ 🥧  Mixing pot")
 local old=waypoint
 ask()
 assert(old==waypoint and not old.destroyed)
 -- A late request must not replace the current walk or its ticket.
 local savedOrder=Prompts.liveCounter()
 local twin=part(6,"Customer",7)
 twin.attr.CounterRound=5
 twin.FindFirstChild,twin.IsDescendantOf=h.FindFirstChild,h.IsDescendantOf
 local stale=prompt(twin)
 stale.OrderStep,stale.OrderRecipe,stale.CounterRound="Pot","StrawberryTart",4
 twin.current=stale
 BakeryUI.orderGuide("Pot",stale)
 stale.CounterRound,stale.OrderRecipe=5,"MissingRecipe"
 BakeryUI.orderGuide("Pot",stale)
 stale.OrderRecipe,twin.current="StrawberryTart",prompt(twin)
 BakeryUI.orderGuide("Pot",stale)
 assert(old==waypoint and not old.destroyed and Prompts.liveCounter()==savedOrder)
 p.Enabled=false
 assert(navigationTarget()==pot.Parent and waypoint==old)
 p.Enabled=true
 p.Parent=nil
 assert(not navigationTarget() and old.destroyed and not waypoint)
 ask()
 assert(not waypoint)
 p.Parent=h
 p.OrderStep="Oven"
 ask()
 assert(waypoint.Adornee==oven.Parent and signLabels.Caption.Text=="🥧  Clay oven")
 for _,field in {"Owner","CounterRound","Hidden","OrderStep","OrderRecipe"} do
  local obj=if field=="OrderStep" or field=="OrderRecipe" then p else h.attr
  local before=obj[field]
  obj[field]=if field=="Hidden" then true else 8
  local route=waypoint
  navigationTarget()
  assert(route.destroyed and not waypoint)
  obj[field]=before
  state.data.pot.recipeId="CountryBread"
  ask()
  assert(signLabels.Caption.Text=="🍞  Bake this first")
 end
 h.current=nil
 navigationTarget()
 assert(not waypoint)
 h.current=p
 state.data.ovens["1"]={recipeId="StrawberryTart"}
 ask()
 assert(signLabels.Caption.Text=="🥧  Clay oven")
 local ovenGuide=waypoint
 assert(travelForRecipe("Garden"))
 ask()
 assert(waypoint.Adornee==sign and ovenGuide.destroyed and not walkingOrder)
 assert(root.Position==saved and ticket.recipeId=="CountryBread" and ticket.wishKey==4 and not panel.Visible)
end

-- Only the requested visitor should light up, even with two identical
-- orders. The bag and the replacement prompt can replicate either way.
do
 waypoint:Destroy()
 waypoint,ticket,guidePart,visitingPip,returnGuide,caseRecipe=nil,nil,nil,nil,nil,nil
 state.data={tutorialDone=true,goods={},enchanted={}}
 Enum.HighlightDepthMode={AlwaysOnTop=1}
 local function shopper()
  local h=part(1,"Customer",7)
  h.attr.CounterRound=1
  h.Parent={Name="Pip"}
  function h:IsDescendantOf(w) return self.Parent~=nil and w==Workspace end
  h.picture={root=h}
  h.card={FindFirstChild=function(_,key,recursive)
   assert(key=="OrderPicture" and recursive)
   return h.picture
  end}
  function h:FindFirstChild(k)
   if k=="Order" then return self.card end
   assert(k=="ProximityPrompt")
   return self.current
  end
  return h
 end
 local function order(holder,step)
  local p=prompt(holder)
  p.OrderStep,p.OrderRecipe,p.CounterRound,p.TreatIcon=step,"CountryBread",holder.attr.CounterRound,"🍞"
  p.ActionText=if step=="Serve" then "Serve 1" else "Use gold?"
  function p:IsDescendantOf(w) return self.Parent and self.Parent:IsDescendantOf(w) or false end
  holder.current=p
  return p
 end
 local h=shopper()
 local guide=order(h,"Pot")
 guide.ObjectText="Pip"
 do
  local saved=state.data
  state.data={tutorialDone=true,pot={},ovens={},goods={},enchanted={},recipes={CountryBread=true}}
  local tracked=Prompts.trackOrder(guide,"Pot")
  guide.Enabled=false
  currentPanel,panel.Visible="Oven",true
  BakeryUI.orderGuide("Pot",guide,tracked)
  assert(waypoint and waypoint.Adornee==pot.Parent and walkingOrder==guide)
  assert(signLabels.Caption.Text=="★ 🍞  Mixing pot")
  waypoint:Destroy()
  waypoint,walkingOrder=nil,nil
  state.data.goods.CountryBread=1
  BakeryUI.orderGuide("Pot",guide,tracked)
  assert(not waypoint)
  guide.Enabled,currentPanel,panel.Visible,state.data=true,nil,false,saved
 end
 BakeryUI.orderGuide("Pot",guide)
 assert(Prompts.liveCounter().root==h)
 -- The pot window hides the world control, but its exact order is
 -- still valid. A helper can finish a batch before the prompt changes.
 do
  local d={tutorialDone=true,pot={},goods={},enchanted={},recipes={CountryBread=true},ovens={}}
  guide.Enabled=false
  assert(Prompts.potOrder(d).name=="Pip" and Prompts.potOrder(d).root==h)
  for _,pile in {d.goods,d.enchanted} do
   pile.CountryBread=1
   assert(not Prompts.potOrder(d))
   pile.CountryBread=nil
  end
  d.ovens["1"]={recipeId="StrawberryTart"}
  assert(Prompts.potOrder(d))
  d.ovens["2"]={recipeId="CountryBread"}
  assert(not Prompts.potOrder(d))
  d.ovens={}
  d.pot.recipeId="StrawberryTart"
  assert(not Prompts.potOrder(d))
  d.pot={}
  d.recipes.CountryBread=nil
  assert(not Prompts.potOrder(d))
  d.recipes.CountryBread=true
  guide.OrderStep="Oven"
  assert(not Prompts.potOrder(d))
  guide.OrderStep="Pot"
  guide.CounterRound=2
  assert(not Prompts.potOrder(d))
  guide.CounterRound=1
  guide.OrderRecipe="StrawberryTart"
  assert(not Prompts.potOrder(d))
  guide.OrderRecipe="CountryBread"
  assert(Prompts.potOrder(d))
  guide.Parent=nil
  assert(not Prompts.potOrder(d))
 end
 local serve=order(h,"Serve")
 show(serve,"Touch",gui)
 local action=created.TextLabel[#created.TextLabel]
 local twin=order(shopper(),"Serve")
 show(twin,"Touch",gui)
 local otherAction=created.TextLabel[#created.TextLabel]
 point.Z,visible,side=-1,false,-1
 stepCompass()
 assert(not waypoint and not disc.Visible)
 state.data.goods.CountryBread=1
 serve.OrderRecipe="StrawberryTart"
 stepCompass()
 assert(not disc.Visible)
 serve.OrderRecipe="CountryBread"
 local picture=h.picture
 h.picture=nil
 stepCompass()
 assert(created.TextLabel[#created.TextLabel]==otherAction)
 h.picture=picture
 stepCompass()
 local badge=created.TextLabel[#created.TextLabel]
 assert(badge.Parent==picture and badge.Name=="GuestStar" and badge.Text=="★")
 assert(not badge.Active and not badge.Selectable and badge.Position.Y+badge.Size.Y<=0)
 assert(badge.Position.X>=0 and badge.Position.X+badge.Size.X<=46)
 local glow=created.Highlight[#created.Highlight]
 assert(glow.Adornee==h.Parent and disc.Visible and icon.Text=="🍞" and action.Text=="★ Serve 1")
 assert(otherAction.Text=="Serve 1" and not serve.started)
 point.Z,visible=4,true
 stepCompass()
 assert(not disc.Visible and not glow.destroyed)
 assert(not badge.destroyed and created.TextLabel[#created.TextLabel]==badge)
 panel.Visible=true
 stepCompass()
 assert(glow.destroyed and badge.destroyed and action.Text=="Serve 1")
 panel.Visible=false
 point.Z,visible=-1,false
 state.data.goods.CountryBread=nil
 state.data.enchanted.CountryBread=1
 stepCompass()
 assert(not disc.Visible)
 serve.PromptHidden.fire()
 twin.PromptHidden.fire()
 serve=order(h,"Enchanted")
 stepCompass()
 local goldStar=created.TextLabel[#created.TextLabel]
 assert(goldStar.Parent==picture and goldStar.Text=="★" and not goldStar.destroyed)
 show(serve,"Touch",gui)
 action=created.TextLabel[#created.TextLabel]
 assert(disc.Visible and action.Text=="★ 💫 Use gold?")
 ticket={recipeId="CountryBread",wishKey=4}
 stepCompass()
 assert(not disc.Visible and goldStar.destroyed and action.Text=="💫 Use gold?")
 ticket=nil
 stepCompass()
 assert(disc.Visible)
 serve.PromptHidden.fire()
 assert(not gui.resize.fire)
 h.attr.CounterRound=2
 stepCompass()
 assert(not disc.Visible and not Prompts.liveCounter() and created.Highlight[#created.Highlight].destroyed)
 for _,change in {"Owner","Parent","CounterRound"} do
  local nextGuest=shopper()
  Prompts.trackOrder(order(nextGuest,"Pot"),"Pot")
  assert(Prompts.liveCounter())
  if change=="Parent" then nextGuest.Parent=nil else nextGuest.attr[change]=nil end
  assert(not Prompts.liveCounter())
 end
 -- Follow a request from beyond prompt range. Compare identical guests,
 -- then walk up to a different guest, Sell, and both parts of a case.
 local added,removed=Workspace.DescendantAdded.fire,Workspace.DescendantRemoving.fire
 local group={}
 local function add(p,x,spot)
  p.Parent.Position=position(x)
  p.CounterSpot,p.MaxActivationDistance=spot,12
  table.insert(group,p)
  added(p)
  return p
 end
 local function at(x,winner)
  root.Position=position(x)
  step()
  for _,p in group do
   assert(p.Enabled==(winner~=nil and p.Parent==winner.Parent))
  end
 end
 local target=shopper()
 target.Position=position(4)
 local find=order(target,"Pot")
 BakeryUI.orderGuide("Pot",find)
 assert(Prompts.liveCounter().root==target)
 find.Parent=nil
 state.data.enchanted.CountryBread=nil
 state.data.goods.CountryBread=1
 local picked=add(order(target,"Serve"),4,2)
 local neighbor=add(order(shopper(),"Serve"),0,1)
 local foreign=shopper()
 foreign.attr.Owner=8
 add(order(foreign,"Serve"),2,3)
 at(30,nil)
 stepCompass()
 assert(disc.Visible and Prompts.markedGuest()==picked and not picked.Enabled)
 -- The selected guest is out of sight, even though a twin is visible.
 local project=camera.WorldToViewportPoint
 camera.WorldToViewportPoint=function(_,pos) return {Z=5},pos~=target.Position end
 at(2,nil)
 camera.WorldToViewportPoint=project
 point.Z,visible=-1,true
 at(16,nil)
 Workspace.CurrentCamera=nil
 at(2,nil)
 Workspace.CurrentCamera=camera
 point.Z,visible=5,true
 at(16,picked)
 at(2,picked)
 side=1
 stepCompass()
 at(2,picked)
 picked.GamepadKeyCode=Enum.KeyCode.ButtonX
 picked.ObjectText="Pip"
 show(picked,"Gamepad",gui)
 assert(created.TextLabel[#created.TextLabel].Text=="★ Serve 1")
 local lateTap=created.TextButton[#created.TextButton].Activated.fire
 visible=false
 lateTap() -- camera moved between Heartbeat and touch
 assert(not picked.started)
 at(2,nil)
 visible=true
 at(2,picked)
 panel.Visible=true
 panel.changed.fire()
 lateTap()
 assert(not picked.started and not picked.Enabled and not neighbor.Enabled)
 panel.Visible=false
 panel.changed.fire()
 at(0,neighbor)
 lateTap()
 assert(not picked.started)
 picked.PromptHidden.fire()
 assert(not gui.resize.fire)
 at(-5,picked)
 -- The twin is already in reach. Walking toward the selected guest
 -- must not briefly offer a sale to the wrong guest.
 for _,sale in {"Serve","Enchanted"} do
  picked.OrderStep,neighbor.OrderStep=sale,sale
  state.data.goods.CountryBread=if sale=="Serve" then 1 else nil
  state.data.enchanted.CountryBread=if sale=="Enchanted" then 1 else nil
  stepCompass()
  assert(Prompts.markedGuest()==picked)
  at(-8.1,nil)
  at(-8,picked)
  target.Position=position(10)
  at(-3.1,nil)
  at(-3,neighbor)
  neighbor.OrderRecipe="StrawberryTart"
  at(-8.1,neighbor)
  neighbor.OrderRecipe="CountryBread"
  target.Position=position(4)
 end
 picked.OrderStep,neighbor.OrderStep="Serve","Serve"
 state.data.goods.CountryBread,state.data.enchanted.CountryBread=1,nil
 target.attr.CounterRound=nil
 at(-8.1,neighbor)
 target.attr.CounterRound=1
 stepCompass()
 local counter=add(prompt(part(-5,"Display",7)),-5)
 local glass=part(10,"Case",7)
 glass.attr.CaseIndex=1
 local menu=add(prompt(glass,76),10)
 local quick=add(prompt(glass),10)
 at(-8.1,counter)
 at(-4,counter)
 at(10,menu)
 panel.Visible=true
 panel.changed.fire()
 assert(not menu.Enabled and not quick.Enabled and not counter.Enabled)
 panel.Visible=false
 panel.changed.fire()
 assert(menu.Enabled and quick.Enabled)
 at(7,quick)
 at(6,picked)
 me.Character=nil
 at(2,nil)
 me.Character=char
 target.attr.Hidden=true
 target:GetAttributeChangedSignal("Hidden").fire()
 at(2,neighbor)
 target.attr.Hidden=nil
 target:GetAttributeChangedSignal("Hidden").fire()
 at(2,picked)
 target.attr.CounterRound=nil
 at(2,neighbor)
 stepCompass()
 assert(not Prompts.markedGuest() and not disc.Visible)
 target.attr.CounterRound=1
 at(2,neighbor)
 removed(neighbor)
 added(neighbor)
 at(2,neighbor)
 -- A prompt may arrive before Owner and the station on an existing root.
 local late=shopper()
 late.attr.BakeryStation,late.attr.Owner=nil,nil
 local nextOrder=add(order(late,"Pot"),2,4)
 at(2,neighbor)
 late.attr.Owner=7
 late:GetAttributeChangedSignal("Owner").fire()
 at(2,neighbor)
 late.attr.BakeryStation="Customer"
 at(2,nextOrder)
 local left=add(order(shopper(),"Oven"),-2,5)
 local right=add(order(shopper(),"Pot"),6,6)
 for _,p in {left,right} do
  local x=p.Parent.Position.X
  at(x,p)
  p.ObjectText="Pip"
  p.ActionText=if p==left then "Find oven" else "Find pot"
  show(p,"Touch",gui)
  local button=created.TextButton[#created.TextButton]
  assert(button.Parent.Name=="CounterOrder" and not button.Selectable)
  local tap=button.Activated.fire
  p.Parent.attr.CounterRound=2
  tap()
  assert(not p.started)
  p.Parent.attr.CounterRound=1
  tap()
  assert(p.started and p.done)
  p.PromptHidden.fire()
  assert(not gui.resize.fire)
 end
 at(4,picked)
 at(0,neighbor)
 at(-5,counter)
 at(10,quick)
 for _,p in group do
  removed(p)
  assert(not p:GetPropertyChangedSignal("Enabled").fire)
 end
end

-- Use the two physical controls for the same visitor only. The primary
-- key stays put for Keep, including when a tracked order gains its star.
do
 local add,remove=Workspace.DescendantAdded.fire,Workspace.DescendantRemoving.fire
 local h=part(0,"Customer",7)
 h.attr.CounterRound=1
 local ask,give=prompt(h),prompt(h)
 for _,p in {ask,give} do
  p.CounterRound,p.OrderStep,p.OrderRecipe,p.TreatIcon=1,"Enchanted","CountryBread","🍞"
 end
 ask.ActionText,ask.GamepadKeyCode="Use gold?",Enum.KeyCode.ButtonX
 give.Name,give.ActionText,give.GamepadKeyCode="GoldConfirm","Serve gold",Enum.KeyCode.ButtonY
 root.Position=position(1)
 ask.ObjectText="The Fairy Godmother"
 point.Z,visible=4,true
 add(give)
 step()
 assert(not give.Enabled)
 add(ask)
 Prompts.markOrder(ask)
 step()
 assert(ask.Enabled and not give.Enabled)
 gui.AbsoluteSize=size(568,270)
 show(ask,"Gamepad",gui)
 local keep=created.TextLabel[#created.TextLabel]
 local primary=created.TextButton[#created.TextButton]
 local base=primary.Parent
 local original=base.Position
 assert(base.Name=="CounterOrder" and base.Parent==gui and not primary.Selectable)
 local guest=created.TextLabel[#created.TextLabel-3]
 assert(guest.Name=="Guest" and guest.Text==ask.ObjectText and guest.Parent==base)
 assert(keep.Text=="★ 💫 Use gold?" and created.TextLabel[#created.TextLabel-2].Text=="X")
 ask.ActionText="Keep gold"
 ask:GetPropertyChangedSignal("ActionText").fire()
 assert(keep.Text=="★ 💫 Keep gold")
 step()
 assert(give.Enabled)
 show(give,"Gamepad",gui)
 local sale=created.TextButton[#created.TextButton]
 local second=sale.Parent
 assert(original==base.Position and second.Name=="ServeGold" and not sale.Selectable)
 assert(created.TextLabel[#created.TextLabel-2].Text=="Y" and created.TextLabel[#created.TextLabel].Text=="💫 Serve gold")
 -- The screen sizes here are the usable area *after* Roblox insets.
 for _,layout in {{568,270},{568,320},{640,360},{480,270},{320,568},{360,640},{1024,768},{844,320},{568,270}} do
  local w,h=layout[1],layout[2]
  gui.AbsoluteSize=size(w,h)
  gui.resize.fire()
  local left,top=base.Position.X,base.Position.Y
  local right=left+base.Size.X
  assert(left>=8 and right<=w-8 and left==second.Position.X)
  assert(top+guest.Position.Y>=4 and (left>=236 or top+guest.Position.Y>=134))
  assert(primary.Size.Y>=44 and sale.Size.Y>=44)
  assert(second.Position.Y-(top+primary.Size.Y)>=8)
  assert(second.Position.Y+sale.Size.Y<=h-112)
 end
 local tap=sale.Activated.fire
 panel.Visible=true
 panel.changed.fire()
 tap()
 assert(not give.started and not give.Enabled and not ask.Enabled)
 panel.Visible=false
 panel.changed.fire()
 assert(give.Enabled and ask.Enabled)
 visible=false
 step()
 tap()
 assert(not give.started and not ask.Enabled and not give.Enabled)
 visible=true
 step()
 assert(ask.Enabled and give.Enabled)
 give.CounterRound=2
 step()
 assert(not give.Enabled and ask.Enabled)
 give.CounterRound=1
 step()
 assert(give.Enabled)
 ask.PromptHidden.fire()
 step()
 tap()
 assert(ask.Enabled and not give.Enabled and not give.started)
 root.Position=position(20)
 step()
 tap()
 assert(not ask.Enabled and not give.Enabled and not give.started)
 give.Destroying.fire()
 assert(base.destroyed and second.destroyed and not gui.resize.fire)
 give.Enabled=true
 tap()
 assert(not give.started)
 remove(ask)
 remove(give)
 Prompts.markOrder(nil)
end

-- If neither column fits, the readout gives way for just this visit.
do
 local screen={AbsoluteSize=size(414,270),ChildAdded=signal(),ChildRemoved=signal(),resize=signal()}
 function screen:GetPropertyChangedSignal(k) assert(k=="AbsoluteSize") return self.resize end
 function screen:FindFirstChild(k) assert(k=="CounterOrder") return self.order end
 local readout={}
 bindOrderClearance(screen,readout)
 assert(readout.Visible)
 local card={Name="CounterOrder"}
 screen.order=card
 screen.ChildAdded.fire(card)
 assert(not readout.Visible)
 for _,dimensions in {{320,320},{449,371},{450,270},{320,372},{320,568},{568,270},{414,270}} do
  local w,h=dimensions[1],dimensions[2]
  screen.AbsoluteSize=size(w,h)
  screen.resize.fire()
  local keep=orderPosition(screen.AbsoluteSize,false)
  local sell=orderPosition(screen.AbsoluteSize,true)
  assert(sell.Y+44<=h-112 and sell.X>=8 and sell.X+206<=w-8)
  assert(readout.Visible==(keep.Y-28>=136 or keep.X>=236))
 end
 screen.ChildRemoved.fire({Name="ServeGold"})
 assert(not readout.Visible)
 screen.order=nil
 screen.ChildRemoved.fire(card)
 assert(readout.Visible)
end
