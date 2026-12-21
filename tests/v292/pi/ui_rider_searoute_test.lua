local T = ...
local test, eq = T.test, T.eq

test("v292 pi sea route split skips legs before the crossing that are not on cont", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local M = c.W.Mod("UI.Rider.SeaRoute")
	local onCont = { cont = 1, to = 1, kind = "flight", pts = { 30, 30, 40, 40 } }
	local cross = { cont = 1, to = 0, kind = "zeppelin", pts = { 40, 40, 50, 50 } }
	local legs = {
		{ cont = 0, to = 0, kind = "flight", pts = { 10, 10, 20, 20 } },
		{ cont = 0, to = 1, kind = "boat", pts = { 20, 20, 30, 30 } },
		onCont,
		cross,
	}
	local s = M.Split(legs, 1)
	eq(#s.mine, 1, "only legs on cont belong in mine")
	eq(s.mine[1], onCont, "mine holds the leg on cont")
	eq(s.cross, cross, "crossing is the first sea leg leaving cont")
	eq(#s.other, 2, "pre-crossing off-continent legs go to other")
	eq(s.word, "zeppelin", "word matches the crossing")
	T.clean(w)
end)
