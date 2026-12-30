-- 3.0.0: two Warlocks began on the same rider and one gave way: that is no failed summon, so the rider reads nothing about it, and the
-- next summon for them is told as every first one is.
local T = ...
local test, eq = T.test, T.eq
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

test("v300 next summon: after a cast that gave way the rider is told when the next one starts", function()
	local w = T.newWorld()
	w.helperEvents = false
	local crew = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1, P.CLICK2 }, { extra = { caster = "-" } })
	local cap = crew[1]
	local r = P.rider(w, P.RIDER)
	T.settle(w)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	local function told(what)
		local n = 0
		for _, e in ipairs(w:messages("S", P.DRIVER)) do if e.text:find("~" .. what, 1, true) then n = n + 1 end end
		return n
	end
	local DR = cap.W.Drive
	P.cast(w, cap, P.RIDER)
	w:advance(1)
	eq(P.rowState(cap, P.RIDER), "summoning")
	eq(told("summoning"), 1, "the first cast")
	DR.Do("END", P.RIDER, 0, "", "y")
	w:advance(2)
	eq(P.rowState(cap, P.RIDER), "joined", "gave way")
	eq(told("failed"), 0, "no failure is told")
	DR.Do("CAST", P.RIDER)
	w:advance(0.2)
	eq(told("failed"), 0, "still none")
	eq(told("summoning"), 2, "the next cast")
	T.clean(w)
end)
