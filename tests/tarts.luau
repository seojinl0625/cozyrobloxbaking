-- Headless pattern checks. Use actual style selection and serving code with
-- simple stand-ins for the Studio renderer, widgets and showcase Instances.
local Color3={fromRGB=function() return {} end}
local Recipes=(function() --[[Recipes]] end)()
local Upgrades=(function() --[[Upgrades]] end)()
local now=10
local os={clock=function() return now end}
local player={}
local actions={}
--[[Style]]
local tart={recipeId="StrawberryTart",enchanted=true}
local data={recipes={},breadStyle="Classic",tartStyle="Ring",coins=12,upgrades={Showcases=1},
	showcase={["1:1"]=tart,["2:1"]={recipeId="CountryBread"}}}
assert(not actions.SetTartStyle(player,data,"Flower"))
data.recipes.StrawberryTart=true
assert(not actions.SetTartStyle(player,data,"Ring"))
assert(not actions.SetTartStyle(player,data,"Unknown"))
assert(not actions.SetTartStyle(player,data,{}))
local renders={}
local Showcase={fill=function(_,_,index,items,capacity,style,bread)
	if index==1 then assert(items[1]==tart and items[1].enchanted) end
	table.insert(renders,{index,style,bread,capacity})
end}
local hitbox={GetAttribute=function(self,k) return self[k] end,SetAttribute=function(self,k,v) self[k]=v end}
local tag={IsA=function(_,class) return class=="TextLabel" end}
local case={FindFirstChild=function(_,name)
 return if name=="CaseHitbox" then hitbox elseif name=="CaseLabel" then tag else nil
end}
local plot={cases={case,{FindFirstChild=function() end}},caseKeys={},caseCount=2,model={GetPivot=function() end}}
--[[Cases]]
showCases(plot,data)
showCases(plot,data)
assert(#renders==2 and renders[1][4]==4 and renders[2][4]==4)
assert(hitbox.CaseFilled==1 and hitbox.CaseSlots==4 and tag.Text=="Case 1 • 1/4")
assert(actions.SetTartStyle(player,data,"Heart"))
assert(not actions.SetTartStyle(player,data,"Flower"))
showCases(plot,data)
assert(#renders==3 and renders[3][1]==1 and renders[3][2]=="Heart")
assert(data.coins==12 and data.showcase["1:1"]==tart)

assert(not actions.SetBreadStyle(player,data,"Sun")) -- shared cooldown
now+=3
for _,bad in {"Classic","Heart","",false,{}} do assert(not actions.SetBreadStyle(player,data,bad)) end
local loaf=data.showcase["2:1"]
assert(actions.SetBreadStyle(player,data,"Wheat"))
showCases(plot,data)
showCases(plot,data)
assert(#renders==4 and renders[4][1]==2 and renders[4][3]=="Wheat")
assert(data.showcase["2:1"]==loaf and data.showcase["1:1"]==tart and data.coins==12)
assert(not actions.SetTartStyle(player,data,"Ring"))

for i=2,4 do data.showcase["1:"..i]=loaf end
showCases(plot,data)
assert(hitbox.CaseFilled==4 and tag.Text=="Case 1 • 4/4")
data.showcase["1:3"]=nil
showCases(plot,data)
assert(hitbox.CaseFilled==3 and tag.Text=="Case 1 • 3/4")
assert(hitbox.CaseViewUntil==now+0.7)
data.upgrades.ShowcaseShelves=2
showCases(plot,data)
assert(hitbox.CaseSlots==8 and tag.Text=="Case 1 • 3/8")
local function noop() end
local Palette={}
local Vector3={new=function(x,y,z) return {X=x,Y=y,Z=z} end}
local CFrame={Angles=noop,lookAt=noop}
local builders={}
local puck,disc=noop,noop
local function blob(ctx,name,x,y,z,size)
	ctx[name]=(ctx[name] or 0)+1
	if name~="Flute" then
		assert(math.sqrt(x*x+z*z)+math.max(size.X,size.Z)/2 < 0.86)
		assert(y-size.Y/2 >= 0.48 and y+size.Y/2 < 1.1)
	end
	return {SetAttribute=function(_,name,step) assert(name=="ToppingStep" and step>=1 and step<=4) end}
end
--[[Model]]
for _,style in Recipes.TartStyles do
	local ctx={style=style}
	builders.StrawberryTart(ctx)
	assert(ctx.Flute==16)
	if style=="Heart" then assert(ctx.HeartBerry==10)
	elseif style=="Flower" then assert(ctx.BerryPetal==6 and ctx.SliceCore==6)
	else assert(ctx.Strawberry==8) end
end

local state={data=data}
local content,buttons={AbsoluteSize={X=220,Y=400}},{}
local requests,paused,loaded=0,0,true
local function pausePurchases() paused+=1 end
local function request(action,style)
	assert((action=="SetTartStyle" or action=="SetBreadStyle") and actions[action](player,data,style))
	requests+=1
end
local BakeryUI={open=function(panel) assert(panel=="Display") end}
local Widgets={corner=noop,stroke=noop,label=function() return {} end,
	button=function(_,label,_,click)
		buttons[label]={click=click}
		return buttons[label]
	end}
local Vector2,UDim2,Enum={}, {new=function(...) return {...} end,fromOffset=function(...) return {...} end}, {TextXAlignment={}}
local refit,card
local Instance={new=function(class)
	local obj={GetPropertyChangedSignal=function()
		return {Connect=function(_,callback) refit=callback end}
	end}
	if class=="Frame" then card=obj end
	return obj
end}
local source={IsA=function() return true end,Clone=function() return {Destroy=noop} end}
local folder={FindFirstChild=function(_,style) assert(table.find(Recipes.TartStyles,style) or table.find(Recipes.BreadStyles,style)) return source end}
local ReplicatedStorage={FindFirstChild=function() return if loaded then folder else nil end}
--[[Editor]]
now+=3
showPatternEditor(data.tartStyle)
patternEditor()
assert(buttons.Use.Name=="ApplyPattern" and buttons.Next.Name=="NextPattern")
assert(buttons.Use.Size[4]==50)
content.AbsoluteSize={X=432,Y=160}
refit()
assert(buttons.Use.Size[2]==46 and buttons.Back.Position[4]==107)
buttons.Use.click()
assert(requests==0)
buttons.Next.click()
assert(patternDraft=="Ring" and data.tartStyle=="Heart")
patternEditor() -- snapshot refresh must preserve the local draft
buttons.Next.click()
assert(patternDraft=="Flower")
buttons.Use.click()
assert(data.tartStyle=="Flower" and requests==1)
buttons.Next.click()
buttons.Back.click()
assert(not patternDraft and paused>=2 and data.tartStyle=="Flower")
loaded=false
showPatternEditor("Ring")
patternEditor()
buttons.Use.click()
assert(requests==1)

-- Unavailable previews, canceled drafts, and stale buttons cannot apply a design.
now+=3
showPatternEditor("Wheat",true)
patternEditor()
assert(card.Name=="BreadEditor")
buttons.Next.click()
buttons.Use.click()
assert(requests==1 and data.breadStyle=="Wheat" and patternDraft=="Sun")
local stale,staleNext=buttons.Use.click,buttons.Next.click
card.Parent=nil
loaded=true
patternEditor()
stale()
staleNext()
assert(requests==1 and patternDraft=="Sun")
buttons.Use.click()
assert(requests==2 and data.breadStyle=="Sun" and data.tartStyle=="Flower")
buttons.Next.click()
assert(patternDraft=="Classic")
buttons.Back.click()
assert(not patternDraft and data.breadStyle=="Sun" and data.coins==12)
