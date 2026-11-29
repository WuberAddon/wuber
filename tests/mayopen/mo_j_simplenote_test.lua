-- May-I-open, phase B, group j: the "simpler now" note waits for the same things every self-opening thing waits for (P17), not only
-- for a fight. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)

local function login(saved)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = saved })
	w:advance(15)
	return w, c
end

test("mayopen j: P17 the simpler-now note waits for the world map and is not used up", function()
	local w, c = login({ Wuber = { coach = true, advanced = false, newsSeen = "99.0.0", simpleNote = true } })
	local UI = c.W.UI
	L.playerMap(w, c, true)
	UI.Toggle(true)
	w:advance(2)
	ok(not UI.ToastShowing(), "no note over the map")
	eq(c.W.db.simpleNote, true, "still waiting")
	L.playerMap(w, c, false)
	w:advance(1)
	-- (the login tip card also waits for the map, and the note waits for any card of ours: put that one away, as the player would)
	local tip = rawget(c.env, "WuberTipCard")
	if tip and tip:IsShown() then tip:Hide() end
	w:advance(3)
	ok(UI.ToastShowing(), "the note shows once the map is shut")
	eq(c.W.db.simpleNote, nil, "used up when shown")
	T.clean(w)
end)

-- guard: a free moment shows it on the first open (passes before the change)
test("mayopen j: P17 guard: the simpler-now note shows on the first open", function()
	local w, c = login({ Wuber = { coach = true, advanced = false, newsSeen = "99.0.0", simpleNote = true } })
	c.W.UI.Toggle(true)
	w:advance(2)
	ok(c.W.UI.ToastShowing(), "the note shows")
	T.clean(w)
end)
