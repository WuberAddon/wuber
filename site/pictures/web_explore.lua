local D = dofile("tests/gallery/screens/explore.lua")
local keep, set = {}, D.data
for _, s in ipairs(D.states) do if s.id == "out" or s.id == "map" then keep[#keep + 1] = s end end
local M = dofile("tests/v3_explore/made_up.lua")
M.PRICES = nil
for _, s in ipairs(keep) do s.data.drivers = { { "Gadgetzan", 20000, "Ola Reed" }, { "Orgrimmar", 15000, "Mia Runner" }, { "Booty Bay", 25000, "Vex Hollow" }, { "Light's Hope Chapel", 25000, "Ada Finch" }, { "Ratchet", 12500, "Nia Walker" } } end
keep[2].after = function(g)
	local p = g.UI.state.screens.flightmap
	p.column.scroll:ScrollTo(p.column.body:GetTop() - p.headRow:GetTop() - 44, true)
	g.wait(2)
end
D.id, D.states = "web_explore", keep
return D
