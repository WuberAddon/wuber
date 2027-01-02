local D = dofile("tests/gallery/screens/setrows_check.lua")
local s
for _, x in ipairs(D.states) do if x.id == "passed" then s = x end end
local set = D.data
D.data = function(g)
	local real = g.W.SelfTest
	set(g)
	g.W.SelfTest = function()
		local out = {}
		for _, l in ipairs(real()) do out[#out + 1] = { name = l.name, ok = true } end
		return out
	end
	g.W.Ruleset = function() return "Normal" end
end
local after = s.after
s.after = function(g)
	after(g)
	g.UI.settings.scrollTarget = g.UI.settings.scrollMax - 132
	g.wait(2)
end
D.id, D.allow, D.states, D.words = "web_settings", nil, { s }, nil
return D
