-- tests/net/still_here_265_test.lua: 2.6.5, the still-here cadence (the never-worse grid on the 2.6.5 end state, 14 Dec 2026).
-- On a walk name a driver's "still here" goes every 5 minutes (Net.ChannelScale K.EVERY), so a rider who arrives after the
-- drivers' first D hears the rest of them by tables alone. With one packed list (12 rows) a table answer, a 12-row cap per
-- teller and 45 s between turns, the n=40 baseline cell listed 82% at 60 s and 97% at 5 min, and a reloaded rider who was
-- kicked off her name 45% at 60 s (2.6.4: 100% / 100%). The fix: a table carries up to 3 packed lists (Net.RingList
-- K.TABLE_Z); a row past one teller's cap waits for a second teller, who confirms it (Net.RingTurn); a table that left rows
-- waiting brings a confirm turn K.CONFIRM_WAIT s later (Net.RingRider K.CONFIRM_MAX, with that many questions of reserve).
local T = ...
local test, ok = T.test, T.ok
local TESTCHAR = T.TESTCHAR

local function listed(r, list)
	local n = 0
	for _, d in ipairs(list) do if r.W.drivers[r.W.Key(d.player.name)] then n = n + 1 end end
	return n
end
local function wuberNames(c)
	local out = {}
	for _, ch in ipairs(c.player.channels) do if ch.name:match("^Wuber") and not ch.pending then out[#out + 1] = ch.name end end
	return out
end
local function forty(w)
	local F = { "Bran", "Corv", "Dusk", "Ezra", "Fenn", "Garr", "Hask", "Iver", "Jarl", "Kord" }
	local S = { "Ashvale", "Blackmoor", "Cindervein", "Duskhollow" }
	local drivers = {}
	for i = 1, 40 do
		drivers[i] = T.driver(w, F[(i - 1) % 10 + 1] .. " " .. S[math.floor((i - 1) / 10) + 1])
		T.goOnline(drivers[i])
		w:advance(0.5)
	end
	w:advance(75) -- (their first D goes before she arrives, as in the grid: drivers log in 0-20 s, she opens at 95 s)
	return drivers
end
local function slotWorld(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

test("still here 265: a new rider lists all 40 open drivers within 60 s and keeps them at 5 min (2.6.4: 100% / 100%)", function()
	local w = slotWorld(1)
	local drivers = forty(w)
	local r = T.rider(w, TESTCHAR)
	r.W.UI.Show("home")
	local at60, most = 0, 0
	for _ = 1, 12 do
		w:advance(5)
		at60 = listed(r, drivers)
		most = math.max(most, #wuberNames(r))
	end
	local low = at60
	for _ = 1, 48 do
		w:advance(5)
		low = math.min(low, listed(r, drivers))
		most = math.max(most, #wuberNames(r))
	end
	ok(at60 == 40, "all 40 listed by 60 s (" .. at60 .. ")")
	ok(low == 40, "none lost between 60 s and 5 min (lowest " .. low .. ")")
	ok(most <= 2, "at most 2 Wuber channels (" .. most .. ")")
	T.clean(w)
end)

test("still here 265: a reloaded rider kicked off her name lists all 40 within 60 s, her question budget spent", function()
	local w = slotWorld(1)
	local drivers = forty(w)
	local r = T.rider(w, TESTCHAR)
	r.W.UI.Show("home")
	w:advance(50)
	r = w:reload(r)
	r.W.UI.Show("home")
	-- (as in the grid's reload cell: her rounds have used her whispered questions, NETK.Q_CAP in 70 s, by the time a table
	-- leaves rows waiting; only the confirm turn's reserve is left)
	local fb, now = r.W.Mod("Net.Base").fb, r.W.Mod("Net.Base").now()
	for _ = 1, r.W.Mod("Net.Base").NETK.Q_CAP do fb.qSent[#fb.qSent + 1] = now end
	local kicked
	w:after(20, function()
		local name = wuberNames(r)[1]
		kicked = name ~= nil and w:kickFromChannel(name, r, { notice = true, by = "Squat Troll" })
	end, nil, "kick")
	local at60 = 0
	for _ = 1, 12 do
		w:advance(5)
		at60 = listed(r, drivers)
	end
	ok(kicked, "she was kicked off her Wuber name")
	ok(at60 == 40, "all 40 listed by 60 s (" .. at60 .. ")")
	local tt = r.W.Mod("Net.RingTurn").TT.st
	ok((tt.confirm or 0) >= 1, "a confirm turn went (" .. tostring(tt.confirm) .. ")")
	T.clean(w)
end)
