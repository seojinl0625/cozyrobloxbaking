-- Use the actual staff models and tags, keeping delayed jobs under test control.
local Color3={}
--[[Geometry]]
mt.__sub=function(a,b) return point(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
mt.__add=function(a,b) return point(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
CFrame.new=function(x,y,z) return if type(x)=="table" then x else point(x,y,z) end
CFrame.lookAt=function() return point() end
-- Preserve the pitch of the flat apron panel under the identity test root.
local multiply=mt.__mul
mt.__mul=function(a,b)
	local result=multiply(a,b)
	result.pitch=(a.pitch or 0)+(b.pitch or 0)
	return result
end
CFrame.Angles=function(pitch,yaw,roll)
	local cf=point(0,0,0,yaw,roll)
	cf.pitch=pitch
	return cf
end
Enum.Material.Metal,Enum.Material.Wood="metal","wood"
Enum.Font={SourceSans=1,FredokaOne=2}
UDim2.fromScale,UDim2.fromOffset=point,point
local UDim={new=point}
local new=Instance.new
Instance.new=function(kind)
	local o=new(kind)
	function o:IsA(c) return c==self.class end
	function o:FindFirstChild(name,deep)
		for _,child in self.children do
			if child.Name==name then return child end
			if deep then
				local match=child:FindFirstChild(name,true)
				if match then return match end
			end
		end
	end
	function o:Destroy()
		self.dead=true
		for _,child in self.children do child:Destroy() end
		self.Parent=nil
	end
	return o
end
local Characters=(function() --[[Character]] end)()
local Workers=(function() --[[Workers]] end)()
local player,other={},{}
local function cottage(owner)
	local model=Instance.new("Model")
	model:SetAttribute("Owner",owner)
	function model:GetPivot() return point() end
	return {model=model}
end
local plot,neighbor=cottage(7),cottage(8)
local Plots,plotOf={}, {[player]=plot,[other]=neighbor}
local pending={}
local task={delay=function(seconds,fn)
	assert(seconds==4)
	table.insert(pending,fn)
end}
--[[Signs]]
local hired={}
for _,w in Workers.List do hired[w.id]=true end
showWorkers(plot,hired)
showWorkers(neighbor,hired)
local folder=plot.workerFolder
showWorkers(plot,hired)
assert(plot.workerFolder==folder and #folder.children==6)
for _,w in Workers.List do
	local model=folder["Worker_"..w.id]
	assert(model.PrimaryPart:GetAttribute("HelperId")==w.id and model.PrimaryPart:GetAttribute("Owner")==7)
	assert(not model.PrimaryPart:GetAttribute("BakeryStation"))
	assert(neighbor.workerFolder["Worker_"..w.id].PrimaryPart:GetAttribute("Owner")==8)
	local tag=model.WorkerTag
	local board=tag.Sign
	assert(tag.Adornee==model.PrimaryPart and tag.MaxDistance==32 and not tag.AlwaysOnTop)
	assert(board.Job.Text==w.icon and board.Helper.Text==w.name and board.BackgroundColor3==Palette.Chalkboard)
	assert(board.Job.UITextSizeConstraint.MaxTextSize>=24)
	for _,line in {board.Job,board.Helper,board.Say} do
		assert(line.TextScaled and not line.TextWrapped)
		assert(line.Position.X+line.Size.X<=tag.Size.X and line.Position.Y+line.Size.Y<=tag.Size.Y)
	end
	local role=if w.id=="Apprentice" then "Apprentice" else w.role
	assert(board.Say.Text==role and board.Say.TextColor3==Palette.Chalk)
	local first=#pending+1
	Plots.workerSays(player,w.id,"One")
	Plots.workerSays(player,w.id,"Two")
	pending[first]()
	assert(board.Say.Text=="Two" and board.Say.TextColor3==Palette.Lantern)
	assert(board.Helper.Text==w.name and board.Job.Text==w.icon)
	assert(neighbor.workerFolder[model.Name].WorkerTag.Sign.Say.Text==role)
	pending[first+1]()
	assert(board.Say.Text==role and board.Say.TextColor3==Palette.Chalk)

	local wires,hearts=0,0
	local panel=model.ApronSkirt
	local angle=panel.CFrame.pitch
	if w.id=="Shopkeeper" then
		local skirt,tie=model.Skirt,model.ApronTie
		local topY=panel.CFrame.Y+panel.Size.Y/2*math.cos(angle)
		local topZ=panel.CFrame.Z+panel.Size.Y/2*math.sin(angle)
		assert(math.abs(topY-tie.CFrame.Y)<tie.Size.Y/2)
		assert(topZ+panel.Size.Z/2*math.cos(angle)>-tie.Size.Z/2)
		assert(model.ApronHem.CFrame.Z+model.ApronHem.Size.Z/2 < -skirt.Size.Z/2)
		-- Check the back of the fabric against the widest part of each
		-- horizontal slice of the skirt, not only its waist and hem.
		for i=0,100 do
			local y=skirt.CFrame.Y+skirt.Size.Y/2*i/100
			local back=panel.CFrame.Z+(y-panel.CFrame.Y)*math.tan(angle)+panel.Size.Z/2/math.cos(angle)
			assert(back < -skirt.Size.Z/2*math.sqrt(1-(i/100)^2))
		end
	else
		assert(angle==0)
	end
	for _,p in model.children do
		if p.Name=="WhiskWire" or p.Name=="WhiskCollar" or p.Name=="Whisk" then
			assert(not p.CanCollide and not p.CanTouch and not p.CanQuery and p.Massless)
			assert(p.WeldConstraint.Part0==model.PrimaryPart and p.WeldConstraint.Part1==p)
			if p.Name=="WhiskWire" then
				wires+=1
				assert(p.Material=="metal" and p.CFrame.Y-p.Size.X/2>0)
				assert(math.abs(p.CFrame.X-1.3)+p.Size.Y/2<0.3)
			end
		elseif p.Name=="HeartPocket" or p.Name=="HeartPocketTip" or p.Name=="ApronHem" then
			local delta=p.CFrame-model.ApronSkirt.CFrame
			local depth=delta.Y*math.sin(angle)-delta.Z*math.cos(angle)
			local hem=p.Name=="ApronHem"
			assert(math.abs(depth-(if hem then 0.02 else 0.06))<0.001)
			if not hem then hearts+=1 end
		end
	end
	assert(hearts==3 and wires==(if w.id=="Apprentice" then 12 else 0))
end
-- An old callback cannot reset a new hire on a reassigned plot.
Plots.workerSays(player,"Apprentice","Mixing")
local expire=pending[#pending]
showWorkers(plot,{})
assert(folder.dead and not plot.workerFolder)
Plots.workerSays(player,"Apprentice","Ignored")
showWorkers(plot,{Apprentice=true})
Plots.workerSays(player,"Apprentice","Poured 1")
expire()
assert(plot.workerFolder.Worker_Apprentice.WorkerTag.Sign.Say.Text=="Poured 1")
