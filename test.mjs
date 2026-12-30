import {LuauState} from 'luau-web'
import fs from 'node:fs'
const vm=await LuauState.createAsync()
for(const f of process.argv.slice(2))vm.loadstring(fs.readFileSync(f,'utf8'),f,true)
console.log(process.argv.length-2,"compiled")
const server=fs.readFileSync('src/ServerScriptService/Server/Services/Bakery.luau','utf8')
const guestTrips=fs.readFileSync('src/ServerScriptService/Server/Services/Carry.luau','utf8')
const tripCode='do\n'+section(guestTrips,'type GuestTrip =','-- Makes the player')+'end'
const code=server.slice(server.indexOf('local function count'), server.indexOf('function actions.HireWorker'))
await vm.loadstring(`
local quiet=true
local Carry={held=function() return nil,false end}
${tripCode}
local Constants={MixSeconds=6,EnchantedIcon="*"}
local loaf={id="CountryBread",name="Bread",icon="🍞",ingredients={Flour=2,Milk=1},bakeSeconds=12}
local Recipes={StarterId=loaf.id,ById={CountryBread=loaf},List={loaf}}
local Ingredients={List={{id="Flour"},{id="Milk"}}, ById={Milk={name="Milk"}}}
local function one() return 1 end
local Upgrades={potBatches=one,ovenCount=one,bakeSeconds=function(s) return s end,
showcaseCount=one,showcaseSlots=one,firstCaseSpace=function() return 1,"1:1" end,enchantChance=function() return 0.1 end}
${section(fs.readFileSync('src/ReplicatedStorage/Shared/Config/Upgrades.luau','utf8'),'export type CaseMove', 'function Upgrades.fillQuote')}
local rng={NextNumber=one}
${code}
for reserved=0,2 do
 for _,magic in {false,true} do
  rng.NextNumber=function() return if magic then 0 else 1 end
  local d={stats={baked=0,enchanted=0},ingredients={Flour=2-reserved,Milk=1},
   pot={choice=loaf.id,added=if reserved>0 then {Flour=reserved} else nil},
   recipes={CountryBread=true},ovens={},goods={},enchanted={},showcase={}}
  local function act(n)
   if n==1 then
    actions.FillPot(nil,d,nil,{choice=loaf.id,added=d.pot.added or {}})
    return actions.MixPot(nil,d,1,{choice=loaf.id,added=d.pot.added})
   elseif n==2 then return actions.StartBake(nil,d,1)
   elseif n==3 then return actions.CollectAll(nil,d)
   else return actions.StockCase(nil,d,1) end
  end
  assert(not act(3))
  assert(act(1))
  assert(not next(d.ingredients))
  assert(not act(1) and not act(2))
  d.pot.readyAt=0
  assert(act(2))
  assert(not act(3))
  d.ovens["1"].readyAt=0
  assert(act(3) and d.stats.baked==1)
  assert(not act(3))
  if magic then
   assert(not act(4) and not next(d.showcase) and d.enchanted.CountryBread==1)
  end
  quiet=false
  if magic then
   assert(not act(4) and d.enchanted.CountryBread==1 and not next(d.showcase))
   assert(actions.DisplayOne(nil,d,loaf.id,{enchanted=true,key="1:1"}))
  else
   assert(act(4))
  end
  quiet=true
  assert(d.showcase["1:1"].recipeId==loaf.id)
  assert((d.showcase["1:1"].enchanted or false)==magic)
  assert(not act(4))
 end
end
`,'guided bake tests',true)()
console.log("Six guided bake scenarios, helper protection and manual gold display passed")

// Run the real tutorial and shared configuration with a simulated clock and inputs.
const shared = 'src/ReplicatedStorage/Shared/'
const ui = fs.readFileSync('src/StarterPlayer/StarterPlayerScripts/Client/UI/BakeryUI.luau','utf8')
let guide = fs.readFileSync('tests/guide.luau', 'utf8')
for (const name of ['Palette','Ingredients','Recipes','Upgrades','Constants']) {
  const path = shared + (name === 'Constants' ? '' : 'Config/') + name + '.luau'
  guide = guide.replace('--[[' + name + ']]', () => fs.readFileSync(path, 'utf8'))
}
const tutorial = fs.readFileSync('src/StarterPlayer/StarterPlayerScripts/Client/Tutorial.luau','utf8')
guide = guide.replace('--[[OvenPrompt]]', () => section(fs.readFileSync('src/ServerScriptService/Server/World/Equipment.luau','utf8'),'local function ovenLabel(', 'local function updateOvenPrompt('))
guide = guide.replace('--[[Tutorial]]', () => tutorial.replace(/return Tutorial\s*$/, ''))
const guidePrompts = fs.readFileSync('src/StarterPlayer/StarterPlayerScripts/Client/Prompts.luau','utf8')
guide = guide.replace('--[[GuidePrompts]]', () => section(guidePrompts,'local pictures:', 'local function watchCase(')
  + section(guidePrompts,'local visible:', 'local function actionLabel('))
guide = guide.replace('--[[GuideHeader]]', () => section(ui,'local compact: boolean? = nil','panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)'))
await vm.loadstring(guide, 'tutorial controls', true)()
console.log("Oven clock and arrow, early arrival, mid-bake rejoin, delayed Bake and Collect prompts and multi-tray pickup passed")
console.log("First loaf directions, matching live station bubbles, gold and plain tools, late identities and menu return passed")
console.log("Two-step Skip, safe focus, timeout and resumed starter hints across keyboard, phone and gamepad passed")
console.log("Walk-up guide, adaptive menu cues, restock after withdrawal, stale timers, pictures and skip passed")

const customers = fs.readFileSync('src/ServerScriptService/Server/Services/Customers.luau','utf8')
function section(source, from, to) {
  const start = source.indexOf(from)
  const end = source.indexOf(to, start)
  if (start < 0 || end <= start) throw new Error('Missing test section ' + from)
  return source.slice(start, end)
}
const phaseTest = fs.readFileSync('tests/day-night.luau','utf8')
  .replace('--[[Constants]]',()=>fs.readFileSync(shared+'Constants.luau','utf8'))
  .replace('--[[DayNight]]',()=>fs.readFileSync('src/ServerScriptService/Server/Services/DayNight.luau','utf8'))
await vm.loadstring(phaseTest,'phase clock',true)()
console.log("Sunrise and sunset deadlines, lighting changes, shop signs and phase-only clock updates passed")

const checkout = [
  section(customers, 'local VIP_BONUS', '-- Where customers wait'),
  section(customers, 'local PIP:', 'local states:'),
  section(customers, 'local function payFor', 'local function clearBubble('),
  section(customers, 'local function browseShowcases', 'local function orderStep('),
].join('\n')
const sales = fs.readFileSync('tests/sales.luau','utf8')
  .replace('--[[Customers]]', () => checkout)
  .replace('--[[Upgrades]]', () => fs.readFileSync(shared+'Config/Upgrades.luau','utf8'))
  .replace('--[[Card]]', () => section(ui,'local STAMP_GOAL','local saleDraft:'))
await vm.loadstring(sales, 'customer checkout', true)()
console.log("Eight plain and gold plate swaps during the walk and browsing pause, reservation cleanup and repeat visits passed")
console.log("First visitor, canceled pickup, enchanted sale, duplicate orders and stamps passed")

let basket = fs.readFileSync('tests/basket.luau','utf8')
for (const name of ['Ingredients','Recipes','Upgrades']) {
  basket = basket.replace('--[[' + name + ']]', () => fs.readFileSync(shared+'Config/'+name+'.luau','utf8'))
}
basket = basket.replace('--[[Station]]', () => section(server,'local AT_POT','-- True while a shop worker'))
  .replace('--[[Actions]]', () => code)
  .replace('--[[Dispatcher]]', () => section(server,'local lastRequest:',"-- Runs an action on a shop worker"))
  .replace('--[[Garden]]', () => fs.readFileSync('tests/garden.luau','utf8'))
  .replace('--[[Format]]', () => section(ui,'local function formatTime','local function ingredientList'))
  .replace('--[[GuideRow]]', () => section(ui,'local gardenFromHud =', 'function renderers.Garden()'))
  .replace('--[[Travel]]', () => section(ui,'travelForRecipe = function(', 'local hud: Frame'))
  .replace('--[[TripTests]]', () => fs.readFileSync('tests/garden-trip.luau','utf8'))
  .replace('--[[Offer]]', () => section(ui,'local function basketRow','local function firstFreeOven'))
const gardenServer='src/ServerScriptService/Server/'
const watering=fs.readFileSync('tests/water.luau','utf8')
  .replace('--[[Staff]]', () => fs.readFileSync(shared+'Config/Workers.luau','utf8'))
  .replace('--[[Prompt]]', () => section(fs.readFileSync(gardenServer+'Main.luau','utf8'),'local function hookPrompt','for _, descendant in Workspace:GetDescendants() do'))
  .replace('--[[OpenGarden]]', () => section(ui,'function BakeryUI.openGarden(', 'function BakeryUI.openPantry('))
  .replace('--[[ClientGarden]]', () => section(fs.readFileSync('src/StarterPlayer/StarterPlayerScripts/Client/Main.luau','utf8'),'openPanel.OnClientEvent','notify.OnClientEvent'))
  .replace('--[[Shower]]', () => section(fs.readFileSync('src/StarterPlayer/StarterPlayerScripts/Client/World.luau','utf8'),'local function sprinkle(', '-- Prompts on stations'))
  .replace('--[[Gardener]]', () => section(fs.readFileSync(gardenServer+'Services/Workers.luau','utf8'),'jobs.Gardener =','local function work('))
  .replace('--[[GardenMenu]]', () => section(ui,'function renderers.Garden()', '-- Time is read from'))
  .replace('--[[Stages]]', () => section(fs.readFileSync(gardenServer+'World/Crops.luau','utf8'),'function Crops.stageFor','return Crops'))
  .replace('--[[ShowGarden]]', () => section(fs.readFileSync(gardenServer+'Services/Plots.luau','utf8'),'local function clock(', '-- Shows the owner'))
await vm.loadstring(basket+'\n'+watering, 'basket checkout', true)()
console.log("Garden signs, adjacent dry and wet beds, natural ripening, model reuse, old saves and mid-growth upgrades passed")
console.log("Watering, 35 crop and upgrade combinations, older plants, helper replanting, bed visuals and tap guards passed")
console.log("Basket cost, range, stale quotes, partial pot, rescue loaf, worker, garden round trip and double-tap checks passed")

const profiles = fs.readFileSync('src/ServerScriptService/Server/Services/PlayerData.luau','utf8')
const saveChecks = fs.readFileSync('tests/save.luau','utf8')
  .replace('--[[Profiles]]', () => section(profiles,'local PlayerData = {}','function PlayerData.start()'))
await vm.loadstring(saveChecks,'save eligibility',true)()
console.log("New, returning, failed and invalid profile load tests passed")

const strip = source => source.slice(source.indexOf('type Data = PlayerData.Data'))
const purchases = fs.readFileSync('tests/purchases.luau','utf8')
  .replace('--[[Robux]]', () => fs.readFileSync(shared+'Config/Robux.luau','utf8'))
  .replace('--[[Upgrades]]', () => fs.readFileSync(shared+'Config/Upgrades.luau','utf8'))
  .replace('--[[Profiles]]', () => section(profiles,'local PlayerData = {}','function PlayerData.start()'))
  .replace('--[[Purchases]]', () => strip(fs.readFileSync('src/ServerScriptService/Server/Services/Purchases.luau','utf8')).replace(/return Purchases\s*$/, ''))
await vm.loadstring(purchases,'robux purchases',true)()
console.log("Robux receipts, repeat and early delivery, failed saves, upgrade levels, restricted players and odds passed")

let mail = fs.readFileSync('tests/wishes.luau','utf8')
for (const name of ['Constants','Customers','Recipes','Upgrades','Ingredients']) {
  const path = shared + (name === 'Constants' ? '' : 'Config/') + name + '.luau'
  mail = mail.replace('--[['+name+']]', () => fs.readFileSync(path,'utf8'))
}
const well = fs.readFileSync('src/ServerScriptService/Server/Services/Wishes.luau','utf8')
mail = mail.replace('--[[Trips]]',()=>tripCode).replace('--[[Wishes]]', () => well.slice(well.indexOf('local REWARD_MULTIPLIER')))
  .replace('--[[Actions]]', () => code)
  .replace('--[[Learn]]', () => section(server,'function actions.LearnRecipe','-- Quick actions:'))
  .replace('--[[Cooldown]]', () => section(ui,'local nextPurchase','-- A "buy more room"'))
  .replace('--[[Kitchen]]', () => section(ui,'local function wishStock','-- Pot-only helpers') + section(ui,'local function recipeTicket(', 'function renderers.Pot()'))
  .replace('--[[Letters]]', () => section(ui,'local function respondToLetter','local teamPreview:'))
const kitchenTouch=fs.readFileSync('tests/kitchen-touch.luau','utf8')
const kitchenChecks=fs.readFileSync('tests/kitchen.luau','utf8').replace('--[[KitchenTouch]]',()=>kitchenTouch)
const [kitchenWidgets, kitchenTests]=kitchenChecks.split('-- Tests below')
const worldClient=fs.readFileSync('src/StarterPlayer/StarterPlayerScripts/Client/World.luau','utf8')
const widgets=fs.readFileSync('src/StarterPlayer/StarterPlayerScripts/Client/UI/Widgets.luau','utf8')
mail = (mail+'\n'+kitchenTests+'\n'+fs.readFileSync('tests/tickets.luau','utf8'))
  .replace('--[[TicketWidget]]', () => section(widgets,'function Widgets.ticket','return Widgets'))
  .replace('--[[Tracking]]', () => section(ui,'type Ticket =','-- A free action can move'))
  .replace('--[[Trip]]', () => section(ui,'travelForRecipe = function(', 'local hud: Frame'))
  .replace('--[[Basket]]', () => section(ui,'local function basketRow','-- The pot\'s batter as one row'))
  .replace('--[[KitchenWidgets]]', () => kitchenWidgets)
  .replace('--[[Timers]]', () => section(ui,'local spoonMotion:', 'local function clearContent()') +
    section(ui,'local function kitchenTimer', '-- One big action at the top'))
  .replace('--[[Pot]]', () => section(ui,'local function potRow(', '-- The mixing pot\'s recipe screen'))
  .replace('--[[Focus]]', () => section(ui,'local function kitchenFocus(', 'local function render()'))
  .replace('--[[WorldSpoon]]', () => section(worldClient,'local stirring:', 'function World.start('))
const parcels = fs.readFileSync('tests/parcels.luau','utf8')
  .replace('--[[Checkout]]', () => checkout)
  .replace('--[[GiftBox]]', () => section(widgets,'function Widgets.giftBox','-- Order slip'))
await vm.loadstring(mail+'\n'+parcels,'first wish to tart',true)()
console.log("Changed wish slots, mixed bag and case gold sources and stale gift quotes passed")
console.log("768 wish stock combinations, helper restocks, visitor races and pastry box assembly passed")
console.log("Ticket waypoints, partial bowls, progress seals, identical letters and rapid taps passed")
console.log("Bowl and treat picture taps, scroll bounce, drag return, overlapping touches and listener cleanup passed")
console.log("Optional stirring, spoon cleanup, repeat batches, simultaneous timers and controller targets passed")
console.log("Wren, existing letters, stale actions, double taps, recipe unlock and tart budget passed")

const world = 'src/ServerScriptService/Server/'
const cases = fs.readFileSync(world+'Services/Plots.luau','utf8')
const models = fs.readFileSync(world+'World/TreatModels.luau','utf8')
const picnic = fs.readFileSync('tests/picnic.luau','utf8')
  .replace('--[[Profiles]]', () => section(profiles,'local PlayerData = {}','function PlayerData.start()'))
  .replace('--[[Cookie]]', () => section(models,'function builders.PawprintCookie','-- Cookies from'))
const [setup] = mail.split('-- End shared bakery setup')
const helpers=fs.readFileSync('tests/helpers.luau','utf8')
  .replace('--[[Kitchen]]', () => section(fs.readFileSync('tests/stations.luau','utf8'),'local Plots, plotOf','--[[Near]]')
    +section(cases,'function Plots.nearStation(', '-- Every claimed plot')
    +section(server,'local AT_POT','-- True while a shop worker'))
  .replace('--[[Staff]]', () => fs.readFileSync(shared+'Config/Workers.luau','utf8'))
  .replace('--[[Quick]]', () => section(server,'local function hasIngredients(', '-- Pot and oven menus belong'))
  .replace('--[[Run]]', () => section(server,'function Bakery.needsChoice(', '\nreturn Bakery'))
  .replace('--[[Jobs]]', () => section(fs.readFileSync(world+'Services/Workers.luau','utf8'),'local KITCHEN =','local function work('))
await vm.loadstring([setup,helpers].join('\n'),'helper teamwork',true)()
console.log("Maple waits, pours and resumes, Fern protects pantry money, seed money, garden space and the rescue loaf passed")
const manualBowl = fs.readFileSync('tests/manual-bowl.luau','utf8')
  .replace('--[[Cooldown]]', () => section(ui,'local nextPurchase','-- A "buy more room"'))
  .replace('--[[Cards]]', () => section(ui,'-- One card per ingredient:', '-- One line saying what happens next.'))
  .replace('--[[Render]]', () => section(ui,'local refreshWishDock =', '-- Construction'))
await vm.loadstring([setup,helpers.split('-- End shared helper setup')[0],manualBowl].join('\n'),'manual mixing',true)()
console.log("Manual scoops, undo, recipe swaps, stale taps, controller focus, garden directions and exact batches passed")
const firstTurn=fs.readFileSync('tests/first-turn.luau','utf8')
  .replace('--[[Hook]]', () => section(fs.readFileSync(world+'Main.luau','utf8'),'local function hookPrompt','for _, descendant in Workspace:GetDescendants()'))
await vm.loadstring(['local Gestures={play=function() end}',setup,helpers.split('-- End shared helper setup')[0],firstTurn].join('\n'),'first turn at the oven',true)()
console.log("Stale oven signs, Peek to Collect, batch counts and late tray finishes at the walk-up prompt passed")
console.log("Delayed oven taps, changed batches, old pots, new finishes and helper pickups passed")
console.log("Ten-second first turns, partial trays, both helper orders, station boundaries, repeat oven presses and automatic resumption passed")
const gardenTurn=fs.readFileSync('tests/garden-turn.luau','utf8')
  .replace('--[[Hook]]', () => section(fs.readFileSync(world+'Main.luau','utf8'),'local function hookPrompt','for _, descendant in Workspace:GetDescendants()'))
  .replace('--[[ShowGarden]]', () => section(cases,'local function clock(', '-- Shows the owner'))
  .replace('--[[Stages]]', () => section(fs.readFileSync(world+'World/Crops.luau','utf8'),'function Crops.stageFor','return Crops'))
await vm.loadstring(['local Gestures={play=function() end}',setup,helpers.split('-- End shared helper setup')[0],gardenTurn].join('\n'),'garden priority',true)()
console.log("Manual garden totals, mixed crops, unripe beds, late taps and quiet automatic picks passed")
console.log("Fern waits per bed, harvest and seed deadlines match, garden reach, pantry money, pick feedback and repeat taps passed")
const heldTool=section(fs.readFileSync(world+'Services/Carry.luau','utf8'),'function Carry.held(', 'function Carry.start(')
const shopTurn=fs.readFileSync('tests/shop-turn.luau','utf8')
  .replace('--[[Held]]', () => heldTool)
  .replace('--[[Hook]]', () => section(fs.readFileSync(world+'Main.luau','utf8'),'local function hookPrompt','for _, descendant in Workspace:GetDescendants()'))
await vm.loadstring(['local Workers={FirstTurnSeconds=10}',setup,helpers.split('-- End shared helper setup')[0],shopTurn].join('\n'),'shop priority',true)()
console.log("Case withdrawals, mixed plates, stale quotes, spare stock and ten-second restocking protection passed")
console.log("Empty bags, protected View taps, independent bakers, mixed stock and all three shelf sizes passed")
console.log("Held treats, spare copies, two cases, one reserved space, nine placements, repeat presses and unequipping passed")
const clearBowl=fs.readFileSync('tests/clear-bowl.luau','utf8')
  .replace('--[[Station]]', () => section(server,'local AT_POT','-- True while a shop worker'))
  .replace('--[[Dispatcher]]', () => section(server,'local lastRequest:',"-- Runs an action on a shop worker"))
  .replace('--[[Cooldown]]', () => section(ui,'local nextPurchase','-- A "buy more room"'))
  .replace('--[[Row]]', () => section(ui,'local function clearBowlRow(', 'function renderers.Pot()'))
  .replace('--[[Snapshot]]', () => section(ui,'-- Only a confirmed idle-to-empty','-- The guide is behind the window.'))
await vm.loadstring([setup,helpers.split('-- End shared helper setup')[0],clearBowl].join('\n'),'clear bowl',true)()
console.log("Clearing a bowl, keeping ingredients, stale taps, station distance, helper restart and reminder checks passed")
await vm.loadstring('local DayNight={isNight=function() return false end}\n'+setup+picnic,'picnic reward',true)()
console.log("Pawprint Cookie legacy credit, early unlock denial, bulk sales, baking, resale and shape passed")
const tarts = fs.readFileSync('tests/tarts.luau','utf8')
  .replace('--[[Recipes]]', () => fs.readFileSync(shared+'Config/Recipes.luau','utf8'))
  .replace('--[[Upgrades]]', () => fs.readFileSync(shared+'Config/Upgrades.luau','utf8'))
  .replace('--[[Style]]', () => section(server,'local lastPattern:', 'local function caseKey('))
  .replace('--[[Cases]]', () => section(cases,'local function showCases(', '-- Stands each hired'))
  .replace('--[[Model]]', () => section(models,'function builders.StrawberryTart','-- Melonpan:'))
  .replace('--[[Editor]]', () => section(ui,'local patternDraft:', '-- The stamp card'))
await vm.loadstring(tarts,'display tart styles',true)()
console.log("Bread scoring and tart patterns, preview controls, save eligibility, stock identity and case refresh passed")

const pipBadge=section(widgets,'function Widgets.pipBadge(', '-- A miniature enamel till')
const showcase = fs.readFileSync(world+'World/Showcase.luau','utf8')
const display = fs.readFileSync('tests/display.luau','utf8')
  .replace('--[[Trips]]',()=>tripCode)
  .replace('--[[Recipes]]', () => fs.readFileSync(shared+'Config/Recipes.luau','utf8'))
  .replace('--[[Upgrades]]', () => fs.readFileSync(shared+'Config/Upgrades.luau','utf8'))
  .replace('--[[Actions]]', () => code)
  .replace('--[[Cooldown]]', () => section(ui,'local nextPurchase','-- The recipe stays'))
  .replace('--[[CheckoutTests]]', () => fs.readFileSync('tests/register.luau','utf8'))
  .replace('--[[Display]]', () => pipBadge + section(ui,'local function treatPicture','-- Each oven remembers') +
    section(ui,'local displayView:', 'local function freshTray(') + section(ui,'local STAMP_GOAL','-- A second tap should'))
  .replace('--[[Plate]]', () => section(showcase,'local function plate(', 'local function stockSlot('))
await vm.loadstring(display,'single treat display',true)()
console.log("336 shelf layouts, mixed recipe order, ordinary stock only and sparse slots passed")
console.log("Single treats, wish hints, full cases, double taps, held tools, shelf limits and plate heights passed")

const firstCase=fs.readFileSync('tests/first-case.luau','utf8')
  .replace('--[[CaseClient]]',()=>section(fs.readFileSync('src/StarterPlayer/StarterPlayerScripts/Client/Main.luau','utf8'),'openPanel.OnClientEvent','notify.OnClientEvent'))
  .replace('--[[Render]]',()=>section(ui,'local refreshWishDock =','-- Waypoints help children'))
  .replace('--[[Open]]',()=>section(ui,'function BakeryUI.open(', 'function BakeryUI.openGarden('))
await vm.loadstring([
  'local function typeof(value) return if value=="surface" then "CFrame" else type(value) end',
  display.slice(0,display.indexOf('\nrenderers.Display()')),section(ui,'local KitchenCard =','function KitchenCard.bind('),firstCase
].join('\n'),'first case',true)()
console.log("Fresh plate arrival, plain and gold twins, helper pickup, safe focus and exact slot changes passed")
console.log("Fill pictures, stale offers, changed controller targets, identical counts and full shelves passed")
console.log("Full-case directions, stale taps, controller focus and safe shelf review passed")
console.log("Case-specific Show 1, counter visits, stale slots, controller refresh and gold protection passed")
console.log("First loaf plate, Pip awake through sunset, overnight waiting, sunrise and nested Show 1 focus passed")
console.log("First regular and gold loaves, 3D plate, fallback, controller selection, stale taps and case withdrawal passed")

const stamping = fs.readFileSync('tests/stamping.luau','utf8')
  .replace('--[[KitchenTouch]]',()=>kitchenTouch)
  .replace('--[[Cooldown]]', () => section(ui,'local nextPurchase','-- A "buy more room"'))
  .replace('--[[Timer]]', () => section(ui,'local function kitchenTimer','-- A top-down bowl'))
  .replace('--[[Stamp]]', () => section(ui,'local function wishStock','-- Pot-only helpers'))
  .replace('--[[Ovens]]', () => section(ui,'local manualOven =', '-- Drafts are local'))
  .replace('--[[Render]]', () => section(ui,'local function kitchenFocus(', '-- Construction'))
await vm.loadstring(setup+stamping,'stamp a cookie',true)()
console.log("Four stamps, replay, oven independence, redraw, focus, fallback, held inputs and collection tap guards passed")

const travel = fs.readFileSync('tests/kitchen-travel.luau','utf8')
  .replace('--[[Workers]]', () => fs.readFileSync(shared+'Config/Workers.luau','utf8'))
  .replace('--[[Shortcut]]', () => [
    section(ui,'local function formatTime','local function ingredientList'),
    section(ui,'local nextPurchase','-- A "buy more room"'),
    section(ui,'local function firstFreeOven','-- The mixing pot\'s recipe screen'),
    section(ui,'local function gardenCue','-- A 3D picture of an ingredient'),
    section(ui,'local function syncTicket(', '-- A free action can move'),
    section(ui,'local function wishStock','-- The oven games use'),
    section(ui,'local function ovenQueue','local function freshTray('),
    section(ui,'local function kitchenFocus','local function render()'),
    section(ui,'local returnGuide:', 'local function drawWaypoint('),
    pipBadge, section(ui,'travelForRecipe = function(', 'local function buildHud()'),
    section(ui,'local function firstOvenLesson(', 'local function firstOvenCard('),
    section(ui,'local welcomed = false','function BakeryUI.init('),
    section(ui,'local function updateGuidedCase(', 'function BakeryUI.open(')
  ].join('\n'))
const gardenLayout=fs.readFileSync('tests/garden-layout.luau','utf8')
  .replace('--[[Supplies]]',()=>section(ui,'function KitchenCard.fitSupplies(', '-- Use the same picture and full-width controls'))
  .replace('--[[Widgets]]',()=>section(widgets,'function Widgets.label(', '-- A miniature enamel till'))
await vm.loadstring(gardenLayout,'garden lesson rotation',true)()
console.log("First Wren letter and confirmation controls through portrait and landscape rotation passed")
console.log("First sale plate, Pip badge and Show 1 spacing through portrait and landscape rotation passed")
console.log("Oven lesson picture and action spacing through rotation, with timers, dough and ready plates passed")
console.log("Garden lesson row bounds, portrait and landscape rotation, late button sizing and normal rows passed")
const gardenTravel=fs.readFileSync('tests/garden-travel.luau','utf8')
  .replace('--[[RenderGarden]]',()=>section(ui,'local refreshWishDock = function()', 'function BakeryUI.refreshPlate()'))
  .replace('--[[Menu]]', () => section(ui,'-- A 3D picture of an ingredient','-- Time is read from'))
await vm.loadstring([setup,travel,gardenTravel].join('\n'),'passive garden and kitchen tiles',true)()
console.log("Guided seed offer, stale balance, changed pot, replanted beds, harvest and duplicate planting passed")
console.log("Berry lesson pictures, bowl stock, seed budget, late replies, focus changes and pantry costs passed")
console.log("Status layout, countdown, tutorial, two ovens, ownership, ticket, focus and tap guards passed")

await vm.loadstring([setup,travel,fs.readFileSync('tests/return-guide.luau','utf8')].join('\n'),'unfinished work',true)()
console.log("Returning bakers, first case, long garden and oven timers, recipe crops, delayed stations and guide cancellation passed")

const tray = fs.readFileSync('tests/tray.luau','utf8')
  .replace('--[[StationChoice]]',()=>section(ui,'local function myRoot()', 'local function inReach('))
  .replace('--[[Travel]]',()=>section(ui,'travelForRecipe = function(', 'local hud: Frame'))
const interactiveTray = stamping.slice(0,stamping.indexOf('local function check(parts,n)'))
// Keep held-input simulation in interactiveTray. Keep the larger
// picker and shopping harnesses under Luau's per-function register limit.
const traySetup = interactiveTray.replace(section(interactiveTray,'local Enum={UserInputType','local Widgets='),'')
const withBowl = harness => harness.replace('local function clearContent()', () => [
  fs.readFileSync('tests/oven-bowl.luau','utf8'),
  section(ui,'local spoonMotion:', 'local function clearContent()'),
  'local function clearContent() stopStirring()'
].join('\n'))
const withPotRow = harness => withBowl(harness).replace('local manualOven =', () =>
  section(ui,'local function potRow(', '-- The mixing pot\'s recipe screen')+'local manualOven =')
const ovenSetup = withPotRow(interactiveTray)
const ovenChecks = fs.readFileSync('tests/oven-queue.luau','utf8')
  .replace('--[[TrayClose]]',()=>section(ui,'local function waitingForTart()', '-- Closes a station panel'))
  .replace('--[[Open]]',()=>section(ui,'function BakeryUI.open(', 'function BakeryUI.openGarden('))
await vm.loadstring([setup,'local BakeryUI,ticket,Vector2={},nil,{zero=0}',ovenSetup,ovenChecks].join('\n'),'oven priority',true)()
console.log("All controls during mixing, bowl continuity, held touches, multi-batch Bake 1 and legacy pot deadlines passed")
console.log("Single and six-tray collection, duplicate pictures, timer changes, helper swaps, release ordering and controller focus passed")
console.log("Oven priorities, mixing countdown, multiple pours, controller focus, stale actions and empty kitchen passed")

const trayGlobals = `local BakeryUI,markedWish,clockOffset,STAMP_GOAL={},nil,0,5
local Workers=(function()
local Vector3={new=function() return {} end}
${fs.readFileSync(shared+'Config/Workers.luau','utf8')}
end)()
local function typeof() return "CFrame" end
local function refreshKitchen() end
local Vector2={zero=0}
local function welcome() end
`
const guestSetup = withPotRow(traySetup).replace('local function kitchenTimer', () =>
  section(ui,'local function syncTicket(', '-- A free action can move')+'local function kitchenTimer')
await vm.loadstring([setup,trayGlobals,'local ticket; local Prompts={liveCounter=function() return nil end,potOrder=function() return nil end}',guestSetup,
  section(ui,'local function updateGuidedCase(', 'function BakeryUI.open('),tray].join('\n'),'fresh tray',true)()
console.log("First loaf after Skip, plain and gold case directions, Pip orders, Wren tickets and gamepad focus passed")
console.log("Nine finished plates, icon fallback, skipped decoration, single collection and stale taps passed")
console.log("Tracked guest oven selection, duplicate treats, plate preview, wish priority and matching kitchen indicators passed")
console.log("Guest directions during a new mix, waiting batter, full ovens, manual Bake focus and stale taps passed")
console.log("Find guest above ready ovens, untouched spare batches, gold, helper focus and stale directions passed")
console.log("Mixed tray pictures, partial wish guest priority and single-treat case directions passed")
console.log("Fresh tray for all recipes, wish priority, double taps, full cases, helpers and controller focus passed")
console.log('Guest oven stars, mismatched batter, delayed pot directions, ready collection and wish priority passed')
console.log("Guest return during other bakes, multiple collections, enchanted stock, active wishes, expired orders and manual focus passed")

await vm.loadstring([setup,trayGlobals,'local ticket,patternDraft,saleDraft',ovenSetup,
  section(ui,'local function syncTicket(', '-- A free action can move'),
  section(ui,'local function updateGuidedCase(', 'function BakeryUI.open('),
  section(tray,'-- Reuse the timer harness','local function resetTray()'),
  fs.readFileSync('tests/first-oven.luau','utf8'),
  fs.readFileSync('tests/first-directions.luau','utf8')
    .replace('--[[PotEntry]]',()=>section(ui,'function renderers.Pot()', 'if firstMixCard() then return end'))].join('\n'),'first oven',true)()
console.log("First-loaf wrong station, idle kitchen, oven return, controller, stale taps, manual controls and enchanted cases passed")
console.log("First loaf and tart mixing bowls, dough at Bake, plate at Collect, animation cleanup and held transition passed")
console.log("Early oven arrival, controller focus, optional brushing, double taps, confirmed collection and first stocking passed")

const wrenTrip=fs.readFileSync('tests/wren-trip.luau','utf8')
  .replace('--[[Walk]]',()=>section(ui,'travelForRecipe = function(', 'local hud: Frame'))
await vm.loadstring([setup,trayGlobals,'local ticket,patternDraft,saleDraft',withBowl(traySetup),
  section(ui,'local function syncTicket(', '-- A free action can move'),
  section(ui,'local function pickAtPot','function renderers.Pot()'),
  'local function ingredientRowPicture() end',
  'local waypoint,Workspace=nil,{GetAttribute=function(self,key) return self[key] end}',
  section(ui,'local function respondToLetter','local teamPreview:'),
  section(ui,'local function updateGuidedCase(', 'function BakeryUI.open('),
  section(tray,'-- Reuse the timer harness','local function snapshot()'),
  section(fs.readFileSync('tests/first-oven.luau','utf8'),'-- Reach the oven','local bread='),
  wrenTrip,section(ui,'local function firstBerryPatch(', 'function renderers.Garden()'),
  'local quick={}',section(server,'quick.Oven =','quick.Garden ='),
  section(server,'quick.Bed =','function actions.Quick('),
  fs.readFileSync('tests/first-tart.luau','utf8')
    .replace('--[[Close]]',()=>section(ui,'local function waitingForTart()', '-- Closes a station panel') +
      fs.readFileSync('tests/first-letter.luau','utf8')
        .replace('--[[OpenWish]]',()=>section(ui,'function BakeryUI.open(', 'function BakeryUI.openGarden('))),
  fs.readFileSync('tests/bread-first.luau','utf8')
    .replace('--[[Payment]]',()=>section(customers,'local VIP_BONUS','-- Where customers wait')+
      section(customers,'local function payFor','-- Serving at the counter'))].join('\n'),'guided kitchen trips',true)()
console.log("Delayed first-letter hint, editor close, changed stock, Wren confirmation and controller default passed")
console.log("Low Glimmer, growing seeds, Pip, shelf stock, paid bread, stale taps, oven, case, sale and tart retry passed")
console.log("Tart pictures, changing berry readiness, late recipe replies, seed affordability and revised balances passed")
console.log("Guided mix wallet and ingredient checks, delayed reply, free fallback and compact tart controls passed")
console.log("First tart, quick harvest, price changes, decorating, exact ready letter, partial wishes, case directions and overnight display passed")
console.log("Wren's second loaf, free tart preview, delayed responses, exact letter, manual controls, quick pickup and deliberate Give passed")

// These panels do not render the oven. Save local registers in their test chunks.
const withoutOven = traySetup.replace('local Prompts=Prompts or {liveCounter=noop,potOrder=noop}', '').replace(section(traySetup,'local function firstOvenLesson','function renderers.Pot()'),'')
const picker = fs.readFileSync('tests/picker.luau','utf8')
  .replace('--[[OpenPot]]', () => section(ui,'function BakeryUI.open(', 'function BakeryUI.openGarden('))
  .replace('--[[Basket]]', () => section(ui,'local function basketRow','local function firstFreeOven'))
  .replace('--[[PotStart]]', () => section(ui,'function renderers.Pot()', 'local recipe = if pot.choice then Recipes.ById[pot.choice] else nil'))
  .replace('--[[Picker]]', () => section(ui,'local function pickAtPot','function renderers.Pot()'))
await vm.loadstring([setup,trayGlobals,withoutOven,
  section(ui,'type Ticket =','-- A free action can move'),
  'do',section(ui,'local function updateGuidedCase(', 'function BakeryUI.open('),'end',
  section(tray,'-- Reuse the timer harness','local function resetTray()'),picker].join('\n'),'picture picker',true)()
console.log("First loaf and Wren ingredient pictures, delayed selection, exact quantities and mixed-bowl exclusions passed")
console.log("First loaf, guest pictures and quick picks, ticket and partial bowl priority, nine recipes, focus, helpers and stale taps passed")
console.log("Delayed guest Pick, changing basket prices, neutral focus, expired orders, exact balance and paid stirring passed")
console.log("Rotating recipe card, long guest names, multiple crops, touch target sizes, shelf notice and picture fallback passed")

const book = fs.readFileSync('tests/recipe-book.luau','utf8')
  .replace('--[[Pictures]]', () => section(ui,'-- A 3D picture of an ingredient','local function waterAction'))
  .replace('--[[Book]]', () => section(ui,'-- The list never spends Glimmer','local function teamOffers('))
  .replace('--[[Open]]', () => section(ui,'function BakeryUI.open(', '-- Closes a station panel'))
await vm.loadstring([setup,trayGlobals,traySetup,
  section(tray,'-- Reuse the timer harness','local function snapshot()'),book].join('\n'),'recipe book',true)()
console.log("Delayed tart unlock, safe controller selection, one-time scroll reset and walk-only pot directions passed")
console.log("First tart budget, safe Back focus, unchanged refreshes, stale wallet, seed and pantry offers passed")
console.log("Nine free previews, ingredients, upgrade quotes, eligibility changes, focus, return scroll and single purchase passed")

const clientMain=fs.readFileSync('src/StarterPlayer/StarterPlayerScripts/Client/Main.luau','utf8')
const cart=fs.readFileSync('tests/cart.luau','utf8')
  .replace('--[[Request]]', () => section(clientMain,'local ANNOUNCE','BakeryUI.init('))
  .replace('--[[Directions]]', () => section(ui,'local function cartDirections(', 'local function clearBowlRow('))
  .replace('--[[LeaveCart]]', () => section(ui,'-- Closes a station panel', 'function BakeryUI.receipt('))
  .replace('--[[Cart]]', () => section(ui,'-- One stable shopping list','function renderers.Workers()'))
  .replace('--[[Window]]', () => section(ui,'function BakeryUI.open(', 'function BakeryUI.openMarket('))
  .replace('--[[Client]]', () => section(clientMain,'openPanel.OnClientEvent','notify.OnClientEvent'))
  .replace('--[[Hook]]', () => section(fs.readFileSync(world+'Main.luau','utf8'),'local function hookPrompt','for _, descendant in Workspace:GetDescendants()'))
await vm.loadstring(['local CollectionService,Workspace,MAX_BUY_AMOUNT={},{},99',setup,trayGlobals,
  withoutOven.replace(section(withoutOven,'local function firstLoafDirections','function renderers.Pot()'),'')
    .replace(section(ui,'local function updateTray(', 'local function freshTray('),''),
  section(tray,'-- Reuse the timer harness','local function snapshot()'),
  section(book,'-- Exercise the book','function BakeryUI.open('),cart].join('\n'),'peddler cart',true)()
console.log('Cart directions, nine recipe lists, seed budgets, shop all, rescue loaf, delayed purchases, stale quotes, controller focus and walk-away passed')

const equipment = fs.readFileSync(world+'World/Equipment.luau','utf8')
const counterGuard = 'local Customers,states={},{}\n' + section(customers,'function Customers.justServed(', 'function Customers.start(')
const hearth = fs.readFileSync('tests/hearth.luau','utf8')
  .replace('--[[Palette]]', () => fs.readFileSync(shared+'Config/Palette.luau','utf8'))
  .replace('--[[Build]]', () => section(fs.readFileSync(world+'World/Build.luau','utf8'),'function Build.part(', '-- A thin beam'))
  .replace('--[[Models]]', () => section(models,'local TreatModels = {}','-- A pink bakery tray'))
  .replace('--[[View]]', () => section(cases,'local function viewFor(', 'local function claim('))
  .replace('--[[Batter]]', () => section(equipment,'local function buildBatter(', 'local function buildPot('))
  .replace('--[[Peel]]', () => section(equipment,'local function buildPeel','local function buildOven('))
  .replace('--[[Clock]]', () => section(equipment,'local function formatTime','local function buildPlaque('))
  .replace('--[[Update]]', () => section(equipment,'local function ovenLabel(', 'return Equipment'))
  .replace('--[[Choice]]', () => section(server,'function Bakery.needsChoice(', '-- Stations whose E key'))
  .replace('--[[Quick]]', () => section(server,'quick.Oven =','quick.Garden ='))
  .replace('--[[Hook]]', () => counterGuard + section(fs.readFileSync(world+'Main.luau','utf8'),'local function hookPrompt','for _, descendant in Workspace:GetDescendants()'))
await vm.loadstring(setup+hearth,'physical oven',true)()
await vm.loadstring(setup+hearth+fs.readFileSync("tests/batter.luau","utf8"),"mixing pot",true)()
console.log("Oven prompt reuse, action swaps, delayed callbacks, different trays with the same count and fresh input passed")
console.log("Pot recipe pictures, ingredient and mixing progress, shared oven timers, card reuse and saved durations passed")
console.log("Selected and partial bowls, rising batter, oven cues, rejoining and partial pours across all nine recipes passed")
console.log("All 27 oven states, six-batch countdowns, prompt totals and partial collection passed")
console.log("Hearth stages, model reuse, nine treats at seven speeds, oven priority, ownership and collection passed")

const workerSigns=fs.readFileSync('tests/worker-signs.luau','utf8')
  .replace('--[[Geometry]]', () => section(hearth,'local function noop()', 'local Build={}'))
  .replace('--[[Character]]', () => section(fs.readFileSync(world+'World/Characters.luau','utf8'),'local Characters = {}','return Characters')+'return Characters')
  .replace('--[[Workers]]', () => fs.readFileSync(shared+'Config/Workers.luau','utf8'))
  .replace('--[[Signs]]', () => section(cases,'local function showWorkers(', '-- Stands the owner'))
await vm.loadstring(workerSigns,'helper signs and props',true)()
console.log('Six helper signs, overlapping timers, plot isolation, team changes, wire whisk and apron seams passed')

const pip=fs.readFileSync('tests/pip.luau','utf8')
  .replace('--[[Geometry]]', () => section(hearth,'local function noop()', 'local Build={}'))
  .replace('--[[Character]]', () => section(fs.readFileSync(world+'World/Characters.luau','utf8'),'local Characters = {}','return Characters')+'return Characters')
  .replace('--[[Visit]]', () => section(customers,'local function visit(', 'local function freeSpot('))
await vm.loadstring([setup,travel,pip].join('\n'),'watch for Pip',true)()
console.log('Pip sunrise, after-dark arrivals, streaming, own cub, apron details, cancellation and sale cleanup passed')

const loaves = fs.readFileSync('tests/loaves.luau','utf8')
  .replace('--[[SlotFrame]]', () => section(showcase,'local WIDTH, DEPTH', "-- The case's own frame") +
    section(showcase,'local function slotFrame(', 'local function glassPane('))
  .replace('--[[Showcase]]', () => section(showcase,'local function plate(', 'return Showcase\n'))
  .replace('--[[Publish]]', () => section(fs.readFileSync(world+'Main.luau','utf8'),'local patterns =', '-- A puff of sparkles'))
  .replace('--[[Carry]]', () => section(fs.readFileSync(world+'Services/Carry.luau','utf8'),'local Carry = {}', '-- The treat the player'))
const caseSpaces=fs.readFileSync('tests/case-spaces.luau','utf8')
  .replace('--[[RevealTest]]',()=>fs.readFileSync('tests/placed-plate.luau','utf8')
    .replace('--[[DisplayView]]',()=>section(ui,'local displayView:', 'local function freshTray('))
    .replace('--[[Reveal]]',()=>section(ui,'local function inReach(', '-- The return marker shares')))
  .replace('--[[CaseVisibility]]',()=>section(cases,'local function setShown(', 'local function showItems('))
  .replace('--[[Repaint]]',()=>section(cases,'local function showCases(', '-- Stands each hired'))
await vm.loadstring([setup,hearth,loaves,caseSpaces].join('\n'),'bread patterns',true)()
console.log("Two-sided shelf numbers, exact plate outlines, sales, refills and ownership guards passed")
console.log("Vacant cases, linen mats, first opening, sparse shelves, gold plate reuse and ownership changes passed")
console.log("Three loaf patterns, dough, crust contact, published previews, eight display slots, sale and restock isolation, case cleanup and equipped tool refresh passed")

const pickup=fs.readFileSync('tests/pickup.luau','utf8')
  .replace('--[[Staff]]', () => fs.readFileSync(shared+'Config/Workers.luau','utf8'))
  .replace('--[[Positions]]', () => [
    section(customers,'local SPOTS =', '-- The way in'),
    section(showcase,'Showcase.Cases =', '-- Slots:'),
    section(fs.readFileSync(world+'World/BuildBakery.luau','utf8'),'part(bakery, "Gingham", Vector3.new(16.2','for i = 1, 4 do'),
  ].join('\n'))
  .replace('--[[Orders]]', () => [
    section(customers,'local PATIENCE =','-- Where customers wait'),
    section(customers,'local PIP:', 'local states:'),
    section(customers,'local function say(', 'local function interval('),
    section(customers,'local function carry(', 'local function clearBubble('),
    section(customers,'-- The order and the walk-up', 'local function freeSpot('),
  ].join('\n'))
await vm.loadstring([setup,section(hearth,'local function noop()', 'local Equipment,Bakery,quick'),
  section(loaves,'local baseNew=', 'local marks='),pickup].join('\n'),'visitor purchases',true)()
console.log('72 visitor purchases, all nine tray models, styles, tips, first receipts, cashier, manual and stale prompts passed')

const cashierTurn=fs.readFileSync('tests/cashier-turn.luau','utf8').replace('--[[Held]]', () => heldTool)
await vm.loadstring([setup,section(hearth,'local function noop()', 'local Equipment,Bakery,quick'),
  section(loaves,'local baseNew=', 'local marks='),pickup.split('-- End shared checkout setup')[0],cashierTurn].join('\n'),'cashier priority',true)()
console.log("Tracked guest walk, ten-second limit, twins, spare stock, held overlap, owner changes and manual sale passed")
console.log("Bramble waits for returned bread, late stock, prompt boundaries, leaving, held gold and regular treats, extra copies and manual service passed")
const orders=fs.readFileSync('tests/orders.luau','utf8')
  .replace('--[[OrderCard]]',()=>section(customers,'local function bubble(', 'local function coinPop('))
await vm.loadstring([setup,section(hearth,'local function noop()', 'local Equipment,Bakery,quick'),
  section(loaves,'local baseNew=', 'local marks='),pickup.split('-- End shared checkout setup')[0],orders].join('\n'),'changing customer orders',true)()
console.log('Final-tick regular and VIP orders, plain and gold return time, patience bar, late confirmations and expiry passed')
console.log('First visitor farewell, late restock, single payment on return and all nine waiting treat pictures passed')
console.log('Nine order pictures, pot and oven directions, stale stock, Keep and Serve gold, stale offers, cashier, case, timeout and double taps across guests passed')

const firstReceipt=fs.readFileSync('tests/first-receipt.luau','utf8')
  .replace('--[[FirstReceipt]]', () => [
    section(widgets,'function Widgets.label(', '-- A label that grows'),
    section(ui,'local STAMP_GOAL','local saleDraft:'),
    pipBadge,
    section(ui,'local topRow = Instance.new("Frame")','clockLabel = pill("DayClock"'),
    section(customers,'local function bubble(', '-- A small wooden tray'),
    section(ui,'local notifyCount =','-- Public ---'),
    section(ui,'function BakeryUI.firstSale(', 'return BakeryUI\n'),
    section(clientMain,'notify.OnClientEvent:', '-- The first snapshot'),
    section(clientMain,'local ANNOUNCE','BakeryUI.init('),
  ].join('\n'))
await vm.loadstring(setup+firstReceipt,'first sale receipt',true)()
console.log("Show 1 confirmation, changed spots, delayed replies, retries and separate purchase locks passed")
console.log("Basket receipts for menu and prompt picks, matching yields, repeat rewards and failed actions passed")
console.log('Owner sale totals, burst merging, fixed counter width, VIP clearance, floating payment fade and cleanup passed')
console.log('First receipt, nine pictures, single picnic stamp, simultaneous mail and ordinary notification cleanup passed')

const brushing = fs.readFileSync('tests/brushing.luau','utf8')
await vm.loadstring([setup,'local breadSamples; do',hearth,loaves,'breadSamples=loaves end',
  interactiveTray,brushing].join('\n'),'brush fresh bread',true)()
console.log("Picture taps, partial cookie and bread models, fallback dots, canceled touch, replay and held collection guard passed")
console.log("Three brush strokes, bread patterns, pattern changes, oven independence, focus and safe collection passed")

const drops=fs.readFileSync('tests/topping-drops.luau','utf8')
await vm.loadstring([setup,'local tartSamples,makePose; do',hearth,loaves,
  'tartSamples,makePose=patterns,CFrame.new end',traySetup,drops].join('\n'),'paired tart toppings',true)()
console.log("Tart topping drops, three designs, rapid replay, mixed ovens, focus and unchanged collection passed")
const melonpan=fs.readFileSync('tests/melonpan.luau','utf8')
await vm.loadstring([setup,'local bunSample,makePose; do',hearth,loaves,
  'bunSample,makePose=previews.Melonpan,CFrame.new end',traySetup,melonpan].join('\n'),'press melonpan',true)()
console.log("Melonpan crust contact, crossed cuts, sugar drops, replay, oven switching and safe collection passed")


const mochi=fs.readFileSync('tests/mochi.luau','utf8')
await vm.loadstring([setup,'local mochiSample,makePose; do',hearth,loaves,
  'mochiSample,makePose=previews.RedBeanMochi,CFrame.new end',traySetup,mochi].join('\n'),'wrap three mochi',true)()
console.log("Mochi filling, board contact, flower, replay, two ovens, focus, loading and hands-free baking passed")

const toppingRounds=fs.readFileSync('tests/oven-toppings.luau','utf8')
const matcha=fs.readFileSync('tests/matcha.luau','utf8')
  .replace('--[[ToppingRounds]]', () => toppingRounds)
await vm.loadstring([setup,'local matchaSample,makePose; do',hearth,loaves,
  'matchaSample,makePose=previews.MatchaShortcake,CFrame.new end',traySetup,matcha].join('\n'),'shortcake berry pairs',true)()
console.log("Matcha clover, cream contact, berry drop framing, six ovens, replay and untouched shortcake passed")

const baklava=fs.readFileSync('tests/baklava.luau','utf8')
await vm.loadstring([setup,'local baklavaSample,makePose; do',hearth,loaves,
  'baklavaSample,makePose=previews.Baklava,CFrame.new end',traySetup,baklava,toppingRounds].join('\n'),'glaze baklava',true)()
console.log("Five baklava diamonds, layer contact, honey spread, pistachio drops, replay and idle collection passed")

const macarons=fs.readFileSync('tests/macarons.luau','utf8')
await vm.loadstring([setup,'local macaronSample,makePose; do',hearth,loaves,
  'macaronSample,makePose=previews.Macarons,CFrame.new end',traySetup,macarons,toppingRounds].join('\n'),'stack macarons',true)()
console.log("Macaron shells, filling, plate fit, replay, closed panels, two ovens and hands-free collection passed")

const conchas=fs.readFileSync('tests/conchas.luau','utf8')
await vm.loadstring([setup,'local shellSample,makePose; do',hearth,loaves,
  'shellSample,makePose=previews.Conchas,CFrame.new end',traySetup,conchas].join('\n'),'stamp conchas',true)()
console.log("Three shell stamps, curved sugar crusts, plate fit, two ovens, replay and hands-free collection passed")

const till = 'local Color3={}\n' + section(hearth,'local function noop()', 'local Build={}') + `
local Widgets={}
CFrame.lookAt=function(_,target) return target end
local UDim2={fromOffset=point}
${section(widgets,'function Widgets.register(', '-- A little pastry box')}
for _,paid in {false,true} do
 local root=Instance.new("Frame")
 Widgets.register(root,paid)
 local view=root.BakeryTill
 assert(view.CurrentCamera and view.Slip and view.Handle and view.Drawer)
 assert(view.CurrentCamera.FieldOfView==(if paid then 36 else 32))
 assert(view.CurrentCamera.CFrame.Y==(if paid then -0.12 else 0.15))
 local keys,coins=0,0
 for _,part in view.children do
  if part.class=="Part" then
   assert(part.Anchored and part.CanCollide==false and part.CanTouch==false and part.CanQuery==false)
   if part.Name=="Key" then keys+=1 elseif part.Name=="Coin" then coins+=1 end
  end
 end
 assert(keys==5 and coins==(if paid then 3 else 0))
 assert((view.Drawer.CFrame.Z>1)==paid)
end
`
await vm.loadstring(till,'cash drawer',true)()
console.log("216 extra sales, receipt previews, special treats, stale prices, night, replay, double taps and cash drawer passed")

const letters=fs.readFileSync('tests/letters.luau','utf8')
  .replace('--[[Reader]]', () => section(ui,'local function respondToLetter','function renderers.Recipes()'))
await vm.loadstring([setup,trayGlobals,traySetup,
  section(tray,'-- Reuse the timer harness','local function snapshot()'),letters].join('\n'),'letter reader',true)()
const dock=fs.readFileSync('tests/wish-dock.luau','utf8')
  .replace('--[[Dock]]', () => section(ui,'local function bindWishDock','local function buildHud()'))
await vm.loadstring([setup,trayGlobals,traySetup,
  section(tray,'-- Reuse the timer harness','local function snapshot()'),letters,dock].join('\n'),'wish dock',true)()
console.log("Wish dock, first sale, affordable batches, ready parcels, disappearing letters and safe taps passed")
const packing=fs.readFileSync('tests/packing.luau','utf8')
  .replace('--[[Box]]', () => section(widgets,'function Widgets.packingBox','-- Order slip'))
await vm.loadstring('local Color3={}\n'+section(hearth,'local function noop()', 'local Build={}')+packing,'packing play',true)()
console.log("Gold gift checks, Keep focus, stale taps, packing resets and missing previews passed")
console.log("Letter identity, Keep and Pass, nine previews, visitor pickup, stale buttons, controller focus and pastry boxes passed")

const crops = fs.readFileSync(world+'World/IngredientModels.luau','utf8')
const pictures = fs.readFileSync('tests/crop-pictures.luau','utf8')
  .replace('--[[Crops]]', () => section(crops,'local BURLAP','-- One small model of every ingredient'))
  .replace('--[[Ingredients]]', () => fs.readFileSync(shared+'Config/Ingredients.luau','utf8'))
  .replace('--[[Picture]]', () => section(ui,'-- A 3D picture of an ingredient','local function waterAction'))
await vm.loadstring('local Color3={}\n'+section(hearth,'local function noop()', 'local TreatModels = {}')+pictures,'crop pictures',true)()
console.log("First strawberry patch, stale seed taps, garden waypoints, dry and ripe priority, eight beds, mixed harvests, all twelve ingredient previews and two woven baskets passed")

const wagonWorld = name => fs.readFileSync('src/ServerScriptService/Server/World/'+name+'.luau','utf8')
const wagonTest = fs.readFileSync('tests/wagon.luau','utf8')
  .replace('--[[Constants]]',()=>fs.readFileSync(shared+'Constants.luau','utf8'))
  .replace('--[[Ingredients]]',()=>fs.readFileSync(shared+'Config/Ingredients.luau','utf8'))
  .replace('--[[Village]]', () => section(wagonWorld('Village'),'local STALLS =','-- The front yard')).replace('--[[PeddlerCart]]', () => wagonWorld('PeddlerCart').slice(wagonWorld('PeddlerCart').indexOf('local PeddlerCart = {}')))
await vm.loadstring(wagonTest,'park cart',true)()
console.log('Wagon clearance, wheel contact, station reach and inward-facing prices passed')
const cat=fs.readFileSync('tests/sleepy-cat.luau','utf8')
  .replace('--[[Build]]',()=>section(wagonWorld('Build'),'function Build.part(', 'function Build.log('))
  .replace('--[[Cat]]',()=>section(wagonWorld('Rooms'),'function furniture.SleepyCat(', 'function furniture.LemonTree('))
await vm.loadstring(wagonTest.slice(0,wagonTest.indexOf('local Palette, Ornaments'))+cat,'sleepy cat',true)()
console.log('Sleeping cat build, part budget, placement and nonblocking details passed')
const home = fs.readFileSync('tests/home.luau','utf8')
  .replace('--[[Fence]]',()=>section(wagonWorld('Village'),'function Village.yardFenceZ(', '-- How far the yard'))
  .replace('--[[Layout]]',()=>section(wagonWorld('BuildBakery'),'local function plotCFrames(', '-- Copies the cottage'))
  .replace('--[[Owner]]',()=>section(cases,'local function setOwner(', '-- Shows or hides a whole model'))
  .replace('--[[Claim]]',()=>section(cases,'local function claim(', '-- Repaint a player'))
  .replace('--[[Away]]',()=>section(ui,'local function awayFromHome(', 'local function homePointer('))
await vm.loadstring([wagonTest.slice(0,wagonTest.indexOf('local Palette, Ornaments')),home].join('\n'),'home gates',true)()
console.log('All six cottage gates, other plots, garden bounds, guest spawn, release and reassignment passed')
const marketConfig = "local Market=(function()\n" + fs.readFileSync(shared+'Config/Market.luau','utf8').replace(/^[\s\S]*?export type Offer/, 'export type Offer') + "\nend)()\n"
const hiring=fs.readFileSync('tests/hiring.luau','utf8')
  .replace('--[[Robux]]',()=>fs.readFileSync(shared+'Config/Robux.luau','utf8'))
  .replace('--[[Constants]]',()=>fs.readFileSync(shared+'Constants.luau','utf8'))
  .replace('--[[Workers]]',()=>fs.readFileSync(shared+'Config/Workers.luau','utf8'))
  .replace('--[[Upgrades]]',()=>fs.readFileSync(shared+'Config/Upgrades.luau','utf8'))
  .replace('--[[Decor]]',()=>fs.readFileSync(shared+'Config/Decor.luau','utf8'))
  .replace('--[[Shop]]',()=>fs.readFileSync(shared+'Config/Shop.luau','utf8').replace('local Decor = require(script.Parent:WaitForChild("Decor"))',''))
  .replace('--[[BuyUpgrade]]',()=>section(server,'local function samePricedOffer(', '-- Glass showcases') +
    section(server,'function actions.ToggleDecor(', 'function actions.LearnRecipe('))
  .replace('--[[HireWorker]]',()=>section(server,'function actions.HireWorker(', '-- The town market'))
  .replace('--[[Plans]]',()=>section(ui,'-- A "buy more room"', '-- Share one priority') + section(ui,'local teamPreview:', '-- One stable shopping list'))
  .replace('--[[Staff]]',()=>section(ui,'function renderers.Workers()', '-- The market tab.'))
  .replace('--[[MarketAndDesk]]',()=>fs.readFileSync('tests/market.luau','utf8')
    .replace('--[[Stock]]',()=>marketConfig)
    .replace('--[[Ingredients]]',()=>fs.readFileSync(shared+'Config/Ingredients.luau','utf8'))
    .replace('--[[BuyMarket]]',()=>section(server,'local function count(', 'local function isWholeNumber(') +
      section(server,'function actions.BuyMarket(', '-- Set a decoration out'))
    .replace('--[[Recipes]]',()=>fs.readFileSync(shared+'Config/Recipes.luau','utf8'))
    .replace('--[[MarketPanel]]',()=>section(ui,'function BakeryUI.shoppingReturn(', 'local function atCart(') +
      section(ui,'local marketStall:', 'local tabButtons:') +
      section(ui,'local refreshWishDock = function()', '-- Construction') +
      section(ui,'function BakeryUI.open(', 'function BakeryUI.openGarden(') +
      section(ui,'function BakeryUI.openMarket(', '-- A child can dismiss')))
  .replace('--[[DeskClose]]',()=>section(ui,'function BakeryUI.close(', '-- Closes a station panel'))
await vm.loadstring(hiring+'\n'+fs.readFileSync('tests/furnish.luau','utf8'),'hire a team',true)()
console.log('Shopping routes for timed trays, helper batches, planted crops, market berries and partially filled bowls passed')
console.log('Six walk-up stalls, changing stock, price previews, pack counts, duplicate taps, decoration space and gamepad focus passed')
console.log('Both room doors, permanent desk, all ten furnishings, stale payments, seat totals and decoration retries passed')
console.log('All non-staff upgrade tiers, preview cancellation, wallet changes and repeat charges passed')
console.log('Level 11 controller handoff, 256 staff recommendations, rejected unlock and stable rows after hiring passed')
console.log('Bakery levels, 768 hiring goals, free meetings, prior hires, all six hires, busy desk updates, price checks, focus and stale taps passed')
const stations=fs.readFileSync('tests/stations.luau','utf8')
  .replace('--[[Constants]]',()=>fs.readFileSync(shared+'Constants.luau','utf8'))
  .replace('--[[Near]]',()=>section(fs.readFileSync(world+'Services/Plots.luau','utf8'),'function Plots.nearStation(', '-- Every claimed plot'))
  .replace('--[[Rules]]',()=>section(server,'local AT_POT', '-- True while a shop worker'))
  .replace('--[[Dispatcher]]',()=>section(server,'function actions.FinishTutorial(', '-- Shop workers') + section(server,'local lastRequest:', 'function Bakery.forget('))
  .replace('--[[Invoke]]',()=>section(fs.readFileSync(world+'Main.luau','utf8'),'request.OnServerInvoke =', 'local function ensureLeaderstats'))
await vm.loadstring(stations,'walk to stations',true)()
console.log('Owned station checks, nearest machine, trusted prompts, remote restrictions and helper access passed')

const prompts = fs.readFileSync('tests/prompts.luau','utf8')
  .replace('--[[FindWorkers]]',()=>fs.readFileSync(shared+'Config/Workers.luau','utf8'))
  .replace('--[[Recipes]]',()=>fs.readFileSync(shared+'Config/Recipes.luau','utf8'))
  .replace('--[[Constants]]',()=>fs.readFileSync(shared+'Constants.luau','utf8'))
  .replace('--[[World]]',()=>worldClient)
  .replace('--[[OpenOrder]]',()=>section(clientMain,'openPanel.OnClientEvent:', 'notify.OnClientEvent:'))
  .replace("--[[Walk]]",()=>marketConfig+section(ui,"local stationNames =", "local hud: Frame"))
  .replace('--[[HomeSelector]]',()=>section(ui,'function BakeryUI.shoppingReturn(', 'local function atCart('))
  .replace('--[[Ingredients]]',()=>fs.readFileSync(shared+'Config/Ingredients.luau','utf8'))
  .replace('--[[Upgrades]]',()=>fs.readFileSync(shared+'Config/Upgrades.luau','utf8'))
  .replace("--[[Compass]]",()=>pipBadge + section(ui,"local visitingPip:", "local function bindFirstVisit(") + section(ui,"local function compassDirection(", "local welcomed = false"))
  .replace('--[[Prompts]]',()=>fs.readFileSync('src/StarterPlayer/StarterPlayerScripts/Client/Prompts.luau','utf8').split('local function restyle(')[0])
await vm.loadstring(prompts,'physical prompts',true)()
console.log("Owned berry bed, ripening while walking, sign fallback, stale plant and locked bed passed")
const gardenSigns = fs.readFileSync('tests/garden-signs.luau','utf8')
  .replace('--[[Setup]]',()=>section(prompts,'local function signal()', 'assert(pot.Enabled and not oven.Enabled'))
await vm.loadstring(gardenSigns,'garden signs',true)()
const kitchenSigns = fs.readFileSync('tests/kitchen-signs.luau','utf8')
  .replace('--[[Setup]]',()=>section(prompts,'local function signal()', 'assert(pot.Enabled and not oven.Enabled'))
await vm.loadstring(kitchenSigns,'kitchen signs',true)()
console.log("Oven touch, mouse and controller presses, changed actions, overlapping taps and cleanup passed")
console.log('Kitchen timer spacing, camera tilt, three screen sizes, ready tray priority, late loading and owner changes passed')
console.log('Garden prompt clearance, eight beds, two phone orientations, harvest priority, camera changes and streaming passed')
console.log('Guest picture stars, late cards, duplicate orders and regular and gold serving boundaries passed')
console.log('Home gate timers, helper changes, garden priority, synced pictures, scan bounds and nearby station stability passed')
console.log('Market and cart return trips, delayed station loading, gate changes, route priorities and bounded retries passed')
console.log('Six free Staff walks, job icons, late and replaced roots, neighboring cottages, arrival, cancellation and timeout passed')
console.log('Desk and book, menu shortcuts, compass, rotation, offscreen guests, gold choices, crowds, case retargeting, full shelves, Sell, cart, timers, respawn and touch spacing passed')

const mainSource=fs.readFileSync(world+'Main.luau','utf8')
const effects=fs.readFileSync('tests/station-effects.luau','utf8')
  .replace('--[[Constants]]',()=>fs.readFileSync(shared+'Constants.luau','utf8'))
  .replace('--[[Sparkle]]',()=>section(mainSource,'local SPARKLE_STATIONS =','local function ensureLeaderstats'))
  .replace('--[[Hook]]',()=>counterGuard + section(mainSource,'local function hookPrompt','for _, descendant in Workspace:GetDescendants()'))
  .replace('--[[ServerStall]]',()=>marketConfig)
  .replace('--[[ClientStall]]',()=>section(ui,'local function nearbyStall(', 'function renderers.Market()'))
  .replace('--[[Clock]]',()=>section(ui,'local function serverNow()', 'local function formatTime('))
await vm.loadstring(effects,'station effects',true)()
console.log('Station indexing, exact case effects, mixing effects, stall reach and shared kitchen clock passed')

const treatBar=fs.readFileSync('tests/treat-bar.luau','utf8')
  .replace('--[[Bar]]', () => section(fs.readFileSync('src/StarterPlayer/StarterPlayerScripts/Client/TreatBar.luau','utf8'),'local TreatBar = {}','return TreatBar'))
await vm.loadstring([setup,treatBar].join('\n'),'paged treat bar',true)()
console.log('18 stacks on six screens, gold badges, held page arrows, controller focus, late backpack, stale touches and listener cleanup passed')
