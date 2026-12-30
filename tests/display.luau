-- Exercise the Sell panel against real actions, with a controllable clock.
local Color3={fromRGB=function() return {} end}
local Recipes=(function() --[[Recipes]] end)()
local Upgrades=(function() --[[Upgrades]] end)()
local now=10
local os={clock=function() return now end}
local Constants={CurrencyName="Glimmer",EnchantedIcon="*"}
local Workers={FirstTurnSeconds=10}
local UDim2={fromOffset=function(w,h) return {w=w,h=h} end,new=function(w,_,_,h) return {w=w,h=h} end}
local Carry={held=function() return "CountryBread",false end}
--[[Trips]]
local player={}
local CURRENCY,ENCHANTED="G","*"
local night=false
local Players={LocalPlayer={GetAttribute=function(self,key)
	assert(key=="PipVisit")
	return self[key]
end}}
local DayNight={isNight=function() return night end}
local Workspace={GetAttribute=function(_,key) assert(key=="IsNight") return night end}
local content,Vector2,currentPanel,BakeryUI={},{zero=0},"Display",{}
local watchKey
--[[Actions]]
local data={goods={CountryBread=1,StrawberryTart=1},enchanted={StrawberryTart=2},
	recipes={StrawberryTart=true},tartStyle="Heart",stats={sold=1},coins=500,wishes={{recipeId="CountryBread",amount=1}},
	showcase={},upgrades={}}
local function show(id,magic)
	local _,key=Upgrades.firstCaseSpace(data.upgrades,data.showcase)
	return actions.DisplayOne(player,data,id,{enchanted=magic,key=key or "1:1"})
end
assert(not show({},true) and not show("Unknown",true))
assert(not show("CountryBread",true) and not show("StrawberryTart",nil))
assert(not show("CountryBread",0) and not show("CountryBread","false"))
assert(not next(data.showcase) and data.goods.CountryBread==1)

local state={data=data}
local renderers,Palette={},{}
local Enum={Font={SourceSans=1}}
local InputHints={format=function(text) return text end}
local notes={}
local function note(index,text) notes[index]=text end
local GuiService={}
local shelfTitle
local function heading(_,text)
	if text=="Glass showcases" then
		shelfTitle={Name="TextLabel",AbsolutePosition={Y=503},IsA=function(_,kind) return kind=="TextLabel" end,
			IsDescendantOf=function(_,root) return root==content end}
		return shelfTitle
	end
end
local rows,requests={},0
local icon={Visible=true,IsA=function(_,class) return class=="TextLabel" end}
local function control(button)
	function button:SetAttribute(key,value) self[key]=value end
	function button:GetAttribute(key) return self[key] end
	function button:IsA(kind) return kind=="GuiObject" or kind=="TextButton" end
	function button:IsDescendantOf(root) return root==content end
	return button
end
local Widgets={register=function(row,paid) assert(row.order==981 and not paid) end,row=function(_,order,_icon,title,subtitle,label,enabled,click,accent,side,lesson)
	local actions={IsA=function(_,kind) return kind=="Frame" end,fill=control({Text=label,Selectable=enabled}),FindFirstChildWhichIsA=function(self) return self.fill end}
	local row={Parent=content,FindFirstChild=function(_,key) return if key=="Actions" then actions else icon end,
		order=order,title=title,details=subtitle,side=side,lesson=lesson,label=label,enabled=enabled,click=click}
	row.LayoutOrder=order
	function row:IsA(kind) return kind=="GuiObject" end
	actions.Parent=row
	actions.fill.Parent=actions
	rows[order]=row
	if label then rows[label]=row end
	return row,{}
end}
function Widgets.rowButton(row,name,enabled,click)
	local button=control({click=click,enabled=enabled,owner=row,Text=name,Selectable=enabled,Parent=row:FindFirstChild("Actions")})
	rows[name]=button
	return button
end
local function request(action,id,offer)
	requests+=1
	assert(action=="DisplayOne" and actions.DisplayOne(player,data,id,offer))
end
--[[Cooldown]]
local trip=nil
local function travelForRecipe(panel,id)
	assert(panel=="Pot")
	trip=id
end
local ready=false
local clone={}
local source={IsA=function(_,class) return class=="Model" end,Clone=function() return clone end}
local ReplicatedStorage={FindFirstChild=function(_,id)
	if id=="BreadPreviews" or id=="TartPreviews" or id=="TreatPreviews" then return nil end
	assert(id==Recipes.PicnicId)
	return ready and source
end}
local Instance={new=function(class) return {ClassName=class} end}
Widgets.corner=function() end
local Vector3,CFrame={new=function() end},{lookAt=function() end}
--[[Display]]
renderers.Display()
assert(rows.Empty and not rows.Empty.enabled and rows.Empty.Size.h==44)
assert(rows[990].label=="Decorate" and rows[991].title=="Display tarts")
assert(icon.Visible and not rows[0].label and not rows[0].enabled)
assert(rows[2].details:find("wish") and not rows[4].details:find("wish"))
assert(rows[5].enabled and rows[5].label=="Show 1" and rows[5].details:find("with Sell"))
local showMagic=rows[5].click
showMagic()
assert(data.showcase["1:1"].enchanted and data.enchanted.StrawberryTart==1)
assert(data.goods.CountryBread==1 and data.goods.StrawberryTart==1)
renderers.Display()
do
	local take=rows["Take back 1"]
	local buttons=take.owner:FindFirstChild("Actions")
	local width=math.floor(320*0.96)-56-20-8-16-16 -- sidebar, gutters, padding and scrollbar
	assert(buttons.Size.h==44 and buttons.fill.Size.h==44 and take.Size.h==44)
	assert(buttons.fill.Size.w>=44 and buttons.fill.Size.w+6+take.Size.w<=width)
end
for _,key in {2,4,5,"Sell extras","Check all","Fill 2","Take back 1","See cost"} do rows[key].click() end
assert(requests==1 and data.coins==500 and data.stats.sold==1)
now+=1
rows[4].click()
assert(requests==2 and data.goods.StrawberryTart==nil and not data.showcase["1:2"].enchanted)
rows={}
renderers.Display()
assert(not rows[4] and rows[5].title:find("Enchanted"))
-- Bulk Fill never spends gold. Only an attached, current Show 1 may move it.
local stale=rows[5]
assert(actions.StockCase(player,data,1))
assert(not data.showcase["1:4"] and data.enchanted.StrawberryTart==1)
stale.Parent=nil
renderers.Display()
assert(not rows.Fill.enabled and rows[5].enabled and notes[1]:find("Show 1"))
now+=1
rows.Fill.click()
stale.click()
currentPanel="Pot"
rows[5].click()
currentPanel="Display"
state.data=table.clone(data)
rows[5].click()
state.data=data
assert(requests==2 and data.enchanted.StrawberryTart==1)
rows[5].click()
rows[5].click()
assert(requests==3 and data.showcase["1:4"].enchanted and not next(data.enchanted))
assert(not show("StrawberryTart",true))
data.goods.CountryBread=1
renderers.Display()
assert(rows[2].label=="Cases full" and not rows[2].enabled)
assert(not show("CountryBread",false) and data.goods.CountryBread==1)
assert(not actions.PlaceTreat(player,data,2))
data.upgrades.Showcases=1
assert(not actions.PlaceTreat(player,data,1)) -- held placement cannot spill into case 2
local ok,message=show("CountryBread",false)
assert(ok and message:find("case 2") and data.showcase["2:1"].recipeId=="CountryBread")
local quote=Upgrades.caseQuote(data,1)
assert(not actions.ClearCase(player,data,1) and not actions.ClearCase(player,data,1,{}))
assert(not actions.ClearCase(player,data,2,quote))
local first=data.showcase["1:1"]
for _,replacement in {{recipeId="CountryBread",enchanted=true},{recipeId="StrawberryTart"}} do
	data.showcase["1:1"]=replacement
	assert(not actions.ClearCase(player,data,1,quote))
	assert(data.showcase["1:1"]==replacement and not next(data.goods) and not next(data.enchanted))
end
data.showcase["1:1"]=nil
assert(not actions.ClearCase(player,data,1,quote) and data.showcase["1:4"])
data.showcase["1:1"]=first
data.showcase["2:3"]={recipeId="CountryBread"}
local okTake,msg=actions.ClearCase(player,data,1,quote)
assert(okTake and msg:find("Case 1") and msg:find("4 treats back in your bag"))
assert(not actions.ClearCase(player,data,1,quote) and data.showcase["2:3"])
assert(Carry.returnCount(player,"StrawberryTart")==1 and Carry.returnCount(player,"CountryBread")==1)
assert(data.goods.CountryBread==1 and data.goods.StrawberryTart==1 and data.enchanted.StrawberryTart==2)
assert(actions.PlaceTreat(player,data,2) and data.showcase["2:2"] and not data.showcase["1:1"])
assert(not show("CountryBread",false) and data.showcase["1:1"]==nil)
assert(data.coins==500 and data.stats.sold==1 and #data.wishes==1)

night=true
data.stats.sold=0
renderers.Display()
assert(rows[990].LayoutOrder==-1 and rows[991].LayoutOrder~=-1)
local oldLoaf=rows[990]
oldLoaf.Parent=nil
oldLoaf.click()
night=false
renderers.Display()
assert(rows[990].LayoutOrder~=-1)
night=true
data.stats.sold=1
renderers.Display()
assert(rows[990].LayoutOrder~=-1 and data.coins==500)
night=false
ready=true
data.stats.sold=5
data.recipes[Recipes.PicnicId]=true
renderers.Display()
assert(not icon.Visible and clone.Parent.Name=="PicnicPrize" and clone.Parent.Parent==rows[0])
assert(rows[0].label=="To pot" and rows[0].enabled)
pausePurchases()
rows[0].click()
assert(not trip)
now+=1
rows[0].click()
assert(trip==Recipes.PicnicId and data.coins==500)

--[[CheckoutTests]]

-- Walk every owned shelf, including sparse holes in a full case.
for cases=1,4 do
	for level=0,2 do
		local levels={Showcases=cases-1,ShowcaseShelves=level}
		local occupied={}
		for i=1,cases do
			for slot=1,4+2*level do
				local index,key=Upgrades.firstCaseSpace(levels,occupied)
				assert(index==i and key==("%d:%d"):format(i,slot))
				occupied[key]=true
			end
		end
		assert(not Upgrades.firstCaseSpace(levels,occupied))
		occupied["1:2"]=nil
		assert(select(2,Upgrades.firstCaseSpace(levels,occupied))=="1:2")
	end
end

-- Only the height component of transforms is needed to test shelf contact.
local transform={}
local function height(y) return setmetatable({Y=y},transform) end
transform.__mul=function(a,b) return height(a.Y+b.Y) end
local CFrame={new=function(_,y) return height(y) end}
local Enum={Material={Metal=1}}
local Palette={Starlight=1,Gilt=2,Frosting=3}
local function ghost(p) return p end
local parts={}
local Build={cylinder=function(_,name,height,diameter,at,color)
	parts[name]={low=at.Y-height/2,high=at.Y+height/2,width=diameter,color=color}
	return {}
end}
--[[Plate]]
for _,enchanted in {false,true} do
	local top=plate({},height(2.98),enchanted).Y
	local rim,face=parts.PlateRim,parts.Porcelain
	assert(math.abs(rim.low-2.98)<0.00001 and rim.width<1.4 and face.width<rim.width)
	assert(math.abs(face.low-rim.high)<0.00001 and math.abs(top-face.high)<0.00001)
	assert(rim.color==(if enchanted then Palette.Starlight else Palette.Gilt))
end

-- Every occupancy pattern for 4, 6 and 8 plates. Expected round-robin
-- order is fixed independently of the production planner.
do
	local sequence={"CountryBread","StrawberryTart","Melonpan","CountryBread","StrawberryTart","CountryBread","CountryBread","CountryBread"}
	for level=0,2 do
		local capacity=4+level*2
		for mask=0,2^capacity-1 do
			local batch={goods={CountryBread=6,StrawberryTart=2,Melonpan=1},enchanted={Macarons=8},
				upgrades={ShowcaseShelves=level},showcase={}}
			local open={}
			for slot=1,capacity do
				local key="1:"..slot
				if math.floor(mask/2^(slot-1))%2==1 then
					batch.showcase[key]={recipeId="Macarons",enchanted=true}
				else
					table.insert(open,key)
				end
			end
			local plan=Upgrades.fillPlan(batch,Recipes.List,1)
			assert(#plan==#open and batch.goods.CountryBread==6 and batch.goods.StrawberryTart==2)
			for i,key in open do
				assert(not batch.showcase[key] and plan[i].key==key and plan[i].id==sequence[i])
			end
			assert(actions.StockCase(player,batch,1,Upgrades.fillQuote(Upgrades.caseQuote(batch,1),plan))==(#open>0))
			for i,key in open do assert(batch.showcase[key].recipeId==sequence[i]) end
			assert(batch.enchanted.Macarons==8)
		end
	end
end
