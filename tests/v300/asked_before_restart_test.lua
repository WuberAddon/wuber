-- 3.0.0: whoever asked for a ride while the driver was closed is not offered as a clicker for an hour. The hour goes by the time of day:
-- after a restart of the PC, when the game's own clock starts again, it was counted from a time far ahead and lasted for days.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAN = P.RIDER2

local function maybe(c) return c.W.Drive.IsRider(P.key(DAN)) end

test("v300 asked before a restart: held for an hour by the time of day, whatever the game's own clock says", function()
	local w = T.newWorld()
	local d = T.driver(w, P.DRIVER)
	T.settle(w)
	w:addBot(DAN, { spot = "Orgrimmar", class = "WARRIOR" })
	-- the PC has been on for days
	local clock = d.env.GetTime
	d.env.GetTime = function() return clock() + 500000 end
	w:botWhisper(DAN, d, "can i get a summon to Undercity pls")
	w:advance(1)
	eq(maybe(d), "maybe", "they asked")
	-- (a new window has a clock of its own: the PC was started again)
	d = w:reload(d)
	w:advance(5)
	eq(maybe(d), "maybe", "still within the hour")
	P.idle(w, 3700)
	eq(maybe(d), nil, "an hour later they are nobody's rider")
	w:botWhisper("Eve Moss", d, "hi, summon to Undercity?")
	w:advance(1)
	local n = 0
	for _ in pairs(d.W.Char().askedClosed or {}) do n = n + 1 end
	eq(n, 1, "and nothing old is kept")
	T.clean(w)
end)
