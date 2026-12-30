-- Simulate the travel controls and a UI clock independent of server rate limits.
local uiTime, owner, moved, errors = 1, 11, nil, 0
local os = {clock=function() return uiTime end}
local function serverNow() return epoch end
local function live(_, fn) caption=fn() end
local function flipsAt(at) assert(at>epoch) end
local Players = {LocalPlayer={UserId=11,Character={
	FindFirstChild=function() return {IsA=function() return true end} end,
	PivotTo=function(_,cf) moved=cf end,
}}}
local BakeryUI = {
	toast=function() errors+=1 end,
	pointTo=function(id)
		assert(not moved)
		waypoint=id
	end,
}
local function myStation() return {GetAttribute=function() return owner end} end
local function inFrontOf(_, offset) return offset end
--[[Format]]
local ReplicatedStorage={FindFirstChild=function() return nil end}
local Enum={Font={},TextXAlignment={}}
Widgets.label=function(_,text) return {Text=text} end
local content,GuiService=nil,{}
--[[GuideRow]]
--[[Travel]]
local function garden(free, ripe)
	state.data=data
	caption,label,activate=nil,nil,nil
	recipeGardenRow(free,ripe)
end
