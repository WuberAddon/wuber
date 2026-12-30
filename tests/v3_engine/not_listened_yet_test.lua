-- (3.0.0) W.NotListenedYet: "no driver is open right now" is only true once Wuber has listened. The pages ask it when they list nobody. It says
-- yes while the channel is still to come and for the first seconds on it, and never for ever.
-- On the network as the game runs it (the channel walk and slots on). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a rider with the window open from the login; o.channels: how many of the game's own channels they have
local function start(o)
	local w = T.newWorld({ seed = 51 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local r = T.rider(w, T.TESTCHAR, o)
	w:advance(1)
	r.W.UI.Show("home")
	return w, r
end
-- every second for secs: how long it said yes, when Wuber was on its channel first, and whether it said no in between
local function follow(w, r, secs)
	local s, from = { gap = false }, w.time
	for _ = 1, secs do
		w:advance(1)
		local yet = r.W.NotListenedYet()
		if r.W.OnNetwork() then s.on = s.on or w.time - from end
		if yet and s.no then s.gap = true end
		if not yet then s.no = s.no or w.time - from end
	end
	return s
end

test("not listened yet: an ordinary login: yes until some seconds after the channel is there, then no", function()
	local w, r = start({})
	eq(r.W.NotListenedYet(), true, "at the login")
	local s = follow(w, r, 60)
	ok(s.on, "control: on the channel")
	ok(s.no and s.no >= s.on + 9 and s.no <= s.on + 12, ("no after %s s, the channel after %s s"):format(tostring(s.no), tostring(s.on)))
	eq(s.gap, false, "once no, it stays no")
	T.clean(w)
end)

test("not listened yet: without Trade the channel takes over a minute, and it says yes all that time", function()
	local w, r = start({ channels = 1 })
	local s = follow(w, r, 120)
	ok(s.on and s.on > 60, "control: the wait for Trade: " .. tostring(s.on))
	ok(s.no and s.no >= s.on + 9 and s.no <= s.on + 12, ("no after %s s, the channel after %s s"):format(tostring(s.no), tostring(s.on)))
	eq(s.gap, false)
	T.clean(w)
end)

test("not listened yet: a channel that never comes: no after a minute and a half at the latest", function()
	local w, r = start({ channels = 20 })
	local s = follow(w, r, 120)
	eq(s.on, nil, "control: no room for the channel")
	ok(s.no and s.no <= 91, "ends by itself: " .. tostring(s.no))
	eq(s.gap, false)
	T.clean(w)
end)

test("not listened yet: the window opened again after a long time: yes for a moment, then no", function()
	local w, r = start({})
	w:advance(40)
	eq(r.W.NotListenedYet(), false, "control")
	r.W.UI.Toggle(false)
	w:advance(400)
	eq(r.W.OnNetwork(), false, "control: the channel went")
	r.W.UI.Show("home")
	eq(r.W.NotListenedYet(), true)
	local s = follow(w, r, 40)
	ok(s.on and s.no and s.no <= s.on + 12, "over soon: " .. tostring(s.no))
	T.clean(w)
end)
