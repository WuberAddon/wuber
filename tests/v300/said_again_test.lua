-- 3.0.0: two seconds after a summon the Warlock's window says once more that it is over, for a window that missed it. When that word comes
-- while another Warlock is summoning the rider already, the new summon goes on: nobody is told that the rider is next again.
local T = ...
local test, eq = T.test, T.eq
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local BEA, CAL = P.THIRD, P.SECOND

test("a summon's end said again by the first Warlock does not end the second Warlock's summon of that rider", function()
	local w = T.newWorld()
	local cs = P.crew(w, { P.DRIVER, BEA, CAL }, {})
	local r = P.rider(w)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(3)
	P.cast(w, cs[2], P.RIDER)
	eq(P.row(cs[1], P.RIDER).caster, P.key(BEA), "control: Bea summons")
	cs[3].W.Drive.Send("END", P.RIDER, 0, "", "r")
	w:advance(2)
	for _, c in ipairs(cs) do eq(P.rowState(c, P.RIDER), "summoning", c.player.name .. ": still being summoned") end
	cs[3].W.Drive.Send("END", P.RIDER, 0, "", "y") -- (the same from one who gave way)
	w:advance(2)
	eq(P.rowState(cs[1], P.RIDER), "summoning", "still being summoned")
	T.clean(w)
end)
