-- Twelve invites a minute for everybody (Wuber/Drive/Core.lua, inviteCap; Drive/Queue.lua, inviteRoom), and the button does not blame the
-- room in the group when the minute's invites are what a rider waits for (Drive/Plan.lua).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_mend_queue/setup.lua")(T)

local NAMES = { "Abe One", "Bix Two", "Cal Three", "Dee Four", "Eli Five", "Fin Six", "Gil Seven", "Hob Eight", "Ina Nine", "Jon Ten", "Kit Eleven", "Leo Twelve", "Mia Thirteen" }

-- one rider after the other asks, joins and is gone again; returns how long each waited for the invite, up to the last
local function run(w, d, n)
	d.W.Drive.opts().autoInvite = true
	for i = 1, n do
		w:botWhisper(NAMES[i], d, "summon pls")
		w:advance(3)
		eq(S.state(d, NAMES[i]), "joined", NAMES[i] .. " (number " .. i .. " in this minute) is invited at once")
		if i < n then w:leave(NAMES[i]) w:advance(1) end
	end
end

test("invites: the ninth to the twelfth rider in a minute are invited at once", function()
	local w, d = S.start({ riders = NAMES })
	local t0 = w.time
	run(w, d, 12)
	ok(w.time - t0 < 60, "control: all within one minute")
	T.clean(w)
end)

test("invites: a driver whose settings hold the old default of 8 has 12 too, one with a number of their own keeps it", function()
	local w, d, DR = S.start({ riders = NAMES, opts = { inviteCap = 8 } })
	eq(DR.opts().inviteCap, 12, "the old default")
	run(w, d, 9)
	T.clean(w)
	w, d, DR = S.start({ riders = NAMES, opts = { inviteCap = 5 } })
	eq(DR.opts().inviteCap, 5, "their own number")
	T.clean(w)
end)

test("invites: the minute's invites are used: the button does not speak of room", function()
	local w, d, DR = S.start({ riders = NAMES, opts = { inviteCap = 3 } })
	run(w, d, 3)
	w:leave(NAMES[3]) w:advance(2)
	w:botWhisper(NAMES[4], d, "summon pls")
	w:advance(2)
	eq(S.state(d, NAMES[4]), "queued", "control: they wait")
	eq(DR.WhyNoInvite(), "my-invites-for-this-minute-are-used", "control: for this")
	local title, sub = S.says(d)
	eq(title, "Dee is in the queue", "who")
	eq(sub, "any moment now", "when")
	w:advance(60)
	eq(S.state(d, NAMES[4]), "joined", "and the invite goes out by itself")
	T.clean(w)
end)
