-- Project the real World heartbeat into two rows of beds. The existing
-- prompt harness supplies the ownership, range and streaming signals.
local Vector2={new=function(x,y) return {X=x,Y=y} end}
--[[Setup]]
local scene=services.Workspace
local tick=services.RunService.Heartbeat.fire
local add,remove=scene.DescendantAdded.fire,scene.DescendantRemoving.fire
local zoom,scans=6,0
local up=setmetatable({},{__mul=function(_,height) return height end})
local camera={CFrame={Position=position(0),UpVector=up}}
scene.CurrentCamera=camera
function camera:WorldToViewportPoint(p)
 scans+=1
 return {X=p.x,Y=p.y-p.height*zoom,Z=p.depth},true
end
local function billboard(width,height,offset)
 return {Size={X={Offset=width},Y={Offset=height}},SizeOffset=Vector2.new(0,0),
  StudsOffset={Y=offset},MaxDistance=45,Enabled=true,IsA=function(_,class) return class=="BillboardGui" end}
end
local bubble=billboard(230,52,1.2)
local shown=nil
promptStatus.shownBillboard=function(p) return if p==shown then bubble else nil end
local function card(p,index,x,y)
 local holder=p.Parent
 holder.attr.GardenBed=index
 local label={Visible=true}
 local tag=billboard(120,38,4.2)
 tag.FindFirstChildWhichIsA=function(_,class) assert(class=="TextLabel") return label end
 holder.tag=tag
 holder.FindFirstChild=function(self,key) assert(key=="GrowTag") return self.tag end
 holder.Position=setmetatable({X=index*2,x=x,y=y,depth=5},{
  __add=function(a,h) return {x=a.x,y=a.y,height=h,depth=a.depth} end})
 return {tag=tag,label=label,prompt=p,soil=holder}
end
local beds={card(bed,1,160,200)}
for i=2,8 do
 local p=prompt(part(i*2,"Bed",7))
 beds[i]=card(p,i,160,200)
 add(p)
end
local foreign=card(prompt(part(2,"Bed",8)),1,160,200)
add(foreign.prompt)
local function shownCount()
 local n=0
 for _,b in beds do if b.label.Visible and b.tag.Enabled then n+=1 end end
 return n
end
local function yOf(b)
 return b.soil.Position.y-4.2*zoom-b.tag.SizeOffset.Y*b.tag.Size.Y.Offset
end
for _,screen in {{320,568},{568,320}} do
 camera.ViewportSize=Vector2.new(screen[1],screen[2])
 local x,y=screen[1]/2,screen[2]/2
 for i,b in beds do
  b.soil.Position.x=x+(if i<=4 then -65 else 65)
  b.soil.Position.y=y+(i-1)%4*3
  b.soil.attr.Ready=i==3 or i==7
  b.soil.attr.Locked=i==2 or i==5
 end
 zoom,shown=6,nil
 tick(0.11)
 assert(shownCount()==2 and beds[3].label.Visible and beds[7].label.Visible)
 assert(foreign.label.Visible and not foreign.prompt.Enabled)
 local previous=scans
 tick(0.02)
 assert(scans==previous)
 shown=bed
 tick(0.11)
 assert(bed.Enabled and shownCount()==1 and beds[1].label.Visible)
 local gap=y-zoom*1.2-yOf(beds[1])-26-19
 assert(math.abs(gap-6)<0.001 and bubble.SizeOffset.Y==0)
 for i=1,5 do tick(0.11) end
 assert(math.abs(y-zoom*1.2-yOf(beds[1])-51)<0.001)
 -- When the top edge is crowded the picture can fit below the bubble.
 beds[1].soil.Position.y=48
 tick(0.11)
 assert(yOf(beds[1])>=48-zoom*1.2+50.9)
 beds[1].soil.Position.y=y
 beds[1].tag.Enabled=false
 tick(0.11)
 assert(not beds[1].tag.Enabled and beds[1].tag.SizeOffset.Y==0 and shownCount()==0)
 beds[1].tag.Enabled=true
 -- A zoom or camera turn reclaims space. Do not move any touch controls.
 zoom=19
 tick(0.11)
 assert(beds[1].tag.SizeOffset.Y==0 and shownCount()==2)
 shown=nil
 zoom=6
 for i,b in beds do
  b.soil.Position.y=62+math.floor((i-1)%4)*58
 end
 tick(0.11)
 assert(shownCount()==8 and bed.Enabled)
end
-- All eight at one point. Locked beds yield to growing plants. A newly
-- ripe plant wins without a camera change, and late tags are discovered.
for i,b in beds do
 b.soil.Position.x,b.soil.Position.y=160,160
 b.soil.attr.Ready=false
 b.soil.attr.Locked=i==1
end
tick(0.11)
assert(shownCount()==1 and beds[2].label.Visible)
beds[6].soil.attr.Ready=true
tick(0.11)
assert(beds[6].label.Visible and not beds[2].label.Visible)
beds[6].soil.tag=nil
tick(0.11)
assert(beds[2].label.Visible)
beds[6].soil.tag=beds[6].tag
tick(0.11)
assert(not beds[2].label.Visible)
-- The garden sign uses the same key but has no crop of its own.
local sign=prompt(part(1,"Garden",7))
sign.Parent.Position=table.clone(beds[1].soil.Position)
sign.Parent.Position.X=1
add(sign)
shown=sign
tick(0.11)
assert(sign.Enabled and shownCount()==0)
remove(sign)
shown=nil
tick(0.11)
assert(shownCount()==1 and beds[6].label.Visible)
remove(beds[2].prompt)
tick(0.11)
assert(beds[2].label.Visible)
shown=bed
tick(0.11)
assert(beds[1].tag.SizeOffset.Y>0)
bed.Parent.attr.Owner=8
bed.Parent:GetAttributeChangedSignal("Owner").fire()
tick(0.11)
assert(not bed.Enabled and beds[1].tag.SizeOffset.Y==0)
scene.CurrentCamera=nil
tick(0.11)
assert(shownCount()==8)
