-- Real station checks, manual controls and controller restoration.
local function act(action, value, seen)
	now+=1
	return Bakery.handle(player,action,value,seen)
end
local function view()
	return {choice=data.pot.choice,added=table.clone(data.pot.added or {})}
end
reset(17,"CountryBread")
data.ingredients={Flour=4,Milk=2}
local empty=view()
assert(not act("DropIngredient","Flour",empty)) -- outside
root.Position.X=0
for _,bad in {false,1,"",{}, {choice="CountryBread",added={Sugar=1}}} do
	assert(not act("DropIngredient","Flour",bad))
end
assert(act("DropIngredient","Flour",empty))
assert(not act("DropIngredient","Flour",empty)) -- same old tap
local one=view()
assert(act("ChoosePotRecipe","StrawberryTart"))
for _,cmd in {"DropIngredient","TakeFromPot","FillPot","MixPot"} do
	assert(not act(cmd,if cmd=="MixPot" then 1 else "Flour",one))
end
assert(changes==2 and data.pot.added.Flour==1 and data.ingredients.Flour==3)
local ok,hint=act("DropIngredient","Strawberries",view())
assert(not ok and hint:find("garden") and not hint:find("cart"))
assert(act("ChoosePotRecipe","CountryBread"))
assert(act("FillPot",nil,view()))
local full=view()
assert(not act("MixPot",2,full)) -- pot too small
data.upgrades.PotSize=1
data.ingredients.Milk=nil
assert(not act("MixPot",2,full)) -- pantry changed
assert(data.pot.added.Milk==1 and data.ingredients.Flour==2 and data.coins==17)
data.ingredients.Milk=1
assert(act("MixPot",2,full))
assert(data.pot.batches==2 and not next(data.ingredients) and data.coins==17)
assert(not act("MixPot",2,full))

-- Minimal frames with parent links. Rebuild the grid on each accepted tap.
local nodes,content,currentPanel,GuiService,closeButton={},{},"Pot",{},{}
local coinsLabel,wishesLabel,renderers,state={},{},{},{}
local Enum={Font={},TextTruncate={},TextXAlignment={},HorizontalAlignment={},SortOrder={},FillDirection={},AutomaticSize={}}
local Palette,Vector2,UDim,UDim2={},{new=function() end},{new=function() end},{
	new=function() end,fromOffset=function(x,y) return {x=x,y=y} end}
local Instance={}
function Instance.new(class)
	local node={IsA=function(_,kind) return kind==class or kind=="GuiObject" end,
		IsDescendantOf=function(_,parent) return parent==content end}
	table.insert(nodes,node)
	return node
end
function content:FindFirstChild(name)
	for _,node in nodes do if node.Name==name then return node end end
end
local function clearContent()
	for _,node in nodes do node.Parent=nil end
	nodes={}
end
local function noop() end
local Widgets={corner=noop,stroke=noop}
function Widgets.label(card,text,size,props)
	if props.Name then card[props.Name]=text end
end
function Widgets.button(parent,text,enabled,click)
	local b=Instance.new("TextButton")
	b.Parent,b.Text,b.Selectable,b.click=parent,text,enabled,if enabled then click else nil
	return b
end
local function ingredientPicture() return {} end
local calls=0
local function request(action,value,seen)
	calls+=1
	assert(Bakery.handle(player,action,value,seen))
end
--[[Cooldown]]
function renderers.Pot()
	local data,order=state.data,1
	local pot=data.pot
	local recipe,potBusy=Recipes.ById[pot.choice],false
	--[[Cards]]
end
--[[Render]]
reset(21,"CountryBread")
data.stats={}
data.ingredients={Flour=2,Milk=1}
state.data=data
local function find(suffix) return assert(content:FindFirstChild("Scoop_CountryBread_"..suffix)) end
now+=1
render()
local old=find("Flour_Add")
assert(find("Flour").Scoops=="○ ○ " and old.Size.y==44 and find("Flour_Undo").Text=="Undo 1")
GuiService.SelectedObject=old
old.click()
old.click()
assert(calls==1 and data.pot.added.Flour==1)
render()
now+=1
old.click()
assert(calls==1 and GuiService.SelectedObject==find("Flour_Add") and find("Flour").Scoops=="● ○ ")
GuiService.SelectedObject.click()
render()
assert(find("Flour").Scoops=="● ● " and GuiService.SelectedObject==find("Flour"))
assert(not GuiService.SelectedObject.click and find("Milk_Add").Selectable)
local undo=find("Flour_Undo")
GuiService.SelectedObject=undo
now+=1
currentPanel=nil
undo.click()
currentPanel="Pot"
state.data=table.clone(data)
undo.click()
assert(calls==2)
state.data=data
undo.click()
render()
assert(GuiService.SelectedObject==find("Flour_Undo") and data.ingredients.Flour==1)
now+=1
find("Fill").click()
render()
now+=1
find("Mix1").click()
assert(data.pot.batches==1 and data.coins==21 and calls==5)
