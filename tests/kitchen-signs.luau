-- Drive the production prompt selector and both local layouts. Tilt changes
-- the projected height of the kitchen timers, but not the camera-facing key.
local Vector2={}
local vector={__add=function(a,b) return Vector2.new(a.X+b.X,a.Y+b.Y) end}
function Vector2.new(x,y) return setmetatable({X=x,Y=y},vector) end
--[[Setup]]
local scene=services.Workspace
local tick=services.RunService.Heartbeat.fire
local up=setmetatable({},{__mul=function(_,h) return {key=h} end})
local camera={CFrame={Position=position(0),UpVector=up}}
scene.CurrentCamera=camera
local tilt,zoom,scans=0.5,9,0
function camera:WorldToViewportPoint(p)
 scans+=1
 return {X=p.x,Y=p.y-zoom*(p.offset.key or p.offset.world*tilt),Z=p.z},true
end
local function attach(p,height)
 local holder=p.Parent
 holder.Position=setmetatable({X=holder.Position.X,x=160,y=150,z=20},{
  __add=function(a,b) return {x=a.x,y=a.y,z=a.z,offset=b} end})
 local gui={Size={X={Offset=170},Y={Offset=54}},SizeOffset=Vector2.new(0,0),
  StudsOffsetWorldSpace={world=height},MaxDistance=80,Enabled=true,Adornee=holder,
  IsA=function(_,c) return c=="BillboardGui" end,
  GetAttribute=function(self,key) assert(key=="NextStep") return self.nextStep end,
  frame={Visible=true},FindFirstChildWhichIsA=function(self,c) assert(c=="Frame") return self.frame end}
 holder.FindFirstChild=function(_,name) assert(name=="Timer") return gui end
 return gui
end
local bowl,tray=attach(pot,3),attach(oven,4.8)
local button={Size={X={Offset=230},Y={Offset=52}},SizeOffset=Vector2.new(0,0),StudsOffset={Y=1.2}}
local shown=pot
promptStatus.shownBillboard=function(p) return if p==shown then button else nil end
local function center(gui)
 local p=(gui.Adornee or shown.Parent).Position
 local h=if gui==button then 1.2 else gui.StudsOffsetWorldSpace.world*tilt
 return p.x+gui.SizeOffset.X*gui.Size.X.Offset,p.y-zoom*h-gui.SizeOffset.Y*gui.Size.Y.Offset
end
local function apart(a,b)
 local x,y=center(a)
 local bx,by=center(b)
 assert(math.abs(x-bx)>=(a.Size.X.Offset+b.Size.X.Offset)/2+5.99 or
  math.abs(y-by)>=(a.Size.Y.Offset+b.Size.Y.Offset)/2+5.99)
end
for _,screen in {{320,568},{568,320},{900,600}} do
 local w,h=screen[1],screen[2]
 camera.ViewportSize=Vector2.new(w,h)
 for _,active in {pot,oven} do
  root.Position=position(active.Parent.Position.X)
  shown=active
  for _,width in {170,200,290,240} do
   tray.Size.X.Offset=width
   for _,angle in {0,0.5,1} do
    tilt=angle
    pot.Parent.Position.x,oven.Parent.Position.x=w/2-25,w/2+25
    pot.Parent.Position.y,oven.Parent.Position.y=h/2,h/2+5
    tick(0.11)
    assert(active.Enabled and bowl.frame.Visible and tray.frame.Visible)
    apart(bowl,tray)
    apart(bowl,button)
    apart(tray,button)
    for _,card in {bowl,tray} do
     local x,y=center(card)
     assert(x>=card.Size.X.Offset/2 and x<=w-card.Size.X.Offset/2 and y>=27 and y<=h-27)
     tick(0.11)
     local tx,ty=center(card)
     assert(math.abs(tx-x)<0.01 and math.abs(ty-y)<0.01)
    end
    assert(button.SizeOffset.X==0 and button.SizeOffset.Y==0)
   end
  end
 end
end
-- One slot above a low prompt. A ready tray wins even beside the pot.
camera.ViewportSize=Vector2.new(320,140)
root.Position=position(0)
shown,tilt=pot,0
for _,p in {pot,oven} do p.Parent.Position.x,p.Parent.Position.y=160,112 end
tray.nextStep=true
tick(0.11)
assert(pot.Enabled and not bowl.frame.Visible and tray.frame.Visible)
apart(tray,button)
tray.nextStep,bowl.nextStep=nil,true
tick(0.11)
assert(bowl.frame.Visible and not tray.frame.Visible)
assert(bowl.Enabled and tray.Enabled and not oven.Enabled)
-- A temporarily detached or replaced timer must not keep stale overrides.
tray.Adornee=nil
tick(0.11)
assert(tray.frame.Visible and tray.SizeOffset.Y==0)
tray.Adornee=oven.Parent
tick(0.11)
assert(not tray.frame.Visible)
tray.Enabled=false
tick(0.11)
assert(tray.frame.Visible and not tray.Enabled)
tray=attach(oven,4.8)
tick(0.11)
assert(not tray.frame.Visible)
pot.Parent.attr.Owner=8
tick(0.11)
assert(bowl.SizeOffset.Y==0 and tray.frame.Visible and not pot.Enabled)
pot.Parent.attr.Owner=7
tick(0.11)
assert(bowl.SizeOffset.Y~=0)
scene.DescendantRemoving.fire(pot)
tick(0.11)
assert(bowl.SizeOffset.Y==0 and tray.frame.Visible)
scene.DescendantAdded.fire(pot)
tick(0.11)
assert(not tray.frame.Visible)
scene.CurrentCamera=nil
tick(0.11)
assert(tray.frame.Visible and bowl.SizeOffset.Y==0)
scene.CurrentCamera=camera
camera.ViewportSize=Vector2.new(900,600)
shown=nil
tilt=1
pot.Parent.Position.x,oven.Parent.Position.x=190,620
tick(0.11)
assert(bowl.SizeOffset.Y==0 and tray.SizeOffset.Y==0)
local before=scans
tick(0.02)
assert(scans==before)
