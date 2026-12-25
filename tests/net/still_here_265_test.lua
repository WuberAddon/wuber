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
	-- (2.9.9: a stop, on which she asks once and goes, is no name she listens on; tests/v297/spread_test.lua counts those)
	for _, ch in ipairs(c.player.channels) do if ch.name:match("^Wuber") and not ch.name:match("^WuberStop") and not ch.pending then out[#out + 1] = ch.name end end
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

test("still here 265: a new rider and a reloaded kicked rider (question budget spent) both list nearly all of 40 open drivers within 60 s, all of them soon after, and keep them at 5 min", function()
	-- (2.9.18: until then "all 40 within 60 s", which held for this seed and not for every second other one, 2.9.17 included: the last
	-- one to three are past what one teller may tell, and the second teller comes with the next turn, about 70 s after the opening)
	local w = slotWorld(tonumber(os.getenv("WUBER_STILL_SEED")) or 1)
	local drivers = forty(w)
	local r = T.rider(w, TESTCHAR)
	r.W.UI.Show("home")
	local at60, most = 0, 0
	for _ = 1, 12 do
		w:advance(5)
		at60 = listed(r, drivers)
		most = math.max(most, #wuberNames(r))
	end
	local low = 40
	for i = 1, 48 do
		w:advance(5)
		if i >= 18 then low = math.min(low, listed(r, drivers)) end
		most = math.max(most, #wuberNames(r))
	end
	ok(at60 >= 36, "at least 36 of 40 listed by 60 s (" .. at60 .. ")")
	ok(low == 40, "all 40 from 150 s to 5 min (lowest " .. low .. ")")
	ok(most <= 2, "at most 2 Wuber channels (" .. most .. ")")

	-- Reload the rider in the same 40-driver world, spend her question budget, kick her off her name at +20 s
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
	local reloadedAt60 = 0
	for _ = 1, 12 do
		w:advance(5)
		reloadedAt60 = listed(r, drivers)
	end
	ok(kicked, "she was kicked off her Wuber name")
	ok(reloadedAt60 >= 32, "reloaded: at least 32 of 40 listed by 60 s (" .. reloadedAt60 .. ")")
	w:advance(90)
	ok(listed(r, drivers) == 40, "reloaded: all 40 listed by 150 s (" .. listed(r, drivers) .. ")")
	local tt = r.W.Mod("Net.RingTurn").TT.st
	ok((tt.confirm or 0) >= 1, "a confirm turn went (" .. tostring(tt.confirm) .. ")")
	T.clean(w)
end)

-- The confirm turn against the other two things due at that moment (the second PC's review of #866). Three drivers listed,
-- then one table from one of them with 13 rows: 12 are taken on her word, the 13th waits for a second teller.
local function tableWorld()
	local w = slotWorld(1)
	local drivers = {}
	for i, name in ipairs({ "Bran Ashvale", "Corv Ashvale", "Dusk Ashvale" }) do
		drivers[i] = T.driver(w, name)
		T.goOnline(drivers[i])
		w:advance(0.5)
	end
	w:advance(30)
	local r = T.rider(w, TESTCHAR)
	r.W.UI.Show("home")
	w:advance(90)
	local mod = r.W.Mod("Net.RingTurn")
	local function overTable()
		local teller, rows = r.W.Key(drivers[1].player.name), {}
		for i = 1, 13 do
			local name = "Told " .. string.char(64 + i) .. "row"
			rows[i] = { key = r.W.Key(name), name = name, state = "o", age = 1, place = "", price = 0, mark = 1 }
		end
		mod.TT.asked[teller] = { at = r.W.Mod("Net.Base").now(), rec = {}, why = "poll" }
		local waitN = mod.TT.waitN
		mod.heard(teller, { what = "f", form = "Z", place = "", rows = rows })
		ok(mod.TT.waitN > waitN, "a row waits for a second teller (" .. (mod.TT.waitN - waitN) .. ")")
	end
	return w, r, mod.TT, overTable
end

test("still here 265: a confirm turn is not given to a name of unknown version on a K.UNKNOWN_EVERY-th turn", function()
	local w, r, TT, overTable = tableWorld()
	local base = r.W.Mod("Net.Base")
	TT.nextAt = base.now() + 40
	TT.turns = r.W.Mod("Net.RingRider").K.UNKNOWN_EVERY - 1
	local ghost = "Ghost Ashvale"
	base.fb.unconfirmed[r.W.Key(ghost)] = { name = ghost, addr = ghost, at = base.now() }
	local confirm, unknown = TT.st.confirm or 0, TT.st.unknown
	overTable()
	w:advance(4)
	ok((TT.st.confirm or 0) == confirm + 1, "the confirm turn went (" .. tostring(TT.st.confirm) .. ")")
	ok(TT.st.unknown == unknown, "no plain question took its place (" .. (TT.st.unknown - unknown) .. ")")
	T.clean(w)
end)

test("still here 265: a poll due within K.CONFIRM_WAIT is the confirm turn, with its reserve when the question budget is spent", function()
	local w, r, TT, overTable = tableWorld()
	local base = r.W.Mod("Net.Base")
	TT.nextAt = base.now() + 1
	TT.turns = 0
	local spent = 0 -- (topped up to exactly NETK.Q_CAP in the last 70 s: the reserve above it is still free)
	for _, at in ipairs(base.fb.qSent) do if base.now() - at < 70 then spent = spent + 1 end end
	for _ = spent + 1, base.NETK.Q_CAP do base.fb.qSent[#base.fb.qSent + 1] = base.now() end
	local confirm = TT.st.confirm or 0
	overTable()
	w:advance(4)
	ok((TT.st.confirm or 0) == confirm + 1, "the turn went as the confirm turn (" .. tostring(TT.st.confirm) .. ")")
	T.clean(w)
end)
