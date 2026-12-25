-- 2.6.5, the one-slot swap (14 Dec 2026; the rider-bridge grid: 7 of the 10 cells still worse than 2.6.4 were riders with
-- one free channel slot and old or mixed drivers). A rider with room for one Wuber name only, who lists no open driver
-- 15 s after her faction name was joined while a 2.6.4 client was heard on her world in the last 7 days (or she never
-- looked), swaps that one slot to WuberNet. Back to her faction name when no 2.6.4 client was heard for 30 minutes and
-- the 2-minute tail, or she listed nobody on WuberNet for 60 s; then 10 minutes on her faction name before she tries
-- WuberNet again. Never two Wuber names in one slot's room.
-- 2.9.20, a new rule (the maintainer, 25 Dec 2026): 2.6.4 and older are not looked after any more, so no rider joins
-- WuberNet, for no reason. Until 2.9.19 these tests asked for the opposite. Same scenes: she stays in her faction names, finds
-- every driver from 2.6.5 on, and a driver on 2.6.4 only by a whisper to a name she knows.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local ANITA, TESTCHAR, BOB, ANA, BEA = T.ANITA, T.TESTCHAR, T.BOB, T.ANA, T.BEA

local function chan(c) return c.W.Mod("Net.Channels") end
local function slots(c) return c.W.Mod("Net.ChannelSlots") end

local function slotsWorld(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function inName(c, name)
	for _, ch in ipairs(c.player.channels) do
		if ch.name:lower() == name:lower() and not ch.pending then return true end
	end
	return false
end

local function ours(c)
	local n, names = 0, {}
	for _, ch in ipairs(c.player.channels) do
		if chan(c).isName(ch.name) then n, names[#names + 1] = n + 1, ch.name end
	end
	return n, table.concat(names, ",")
end

local function lists(r, name) return r.W.drivers[r.W.Key(name)] ~= nil end

-- (a failure's own words: her counters, her plan and the end of her channel log)
local function diag(r)
	local st = slots(r).status()
	local plan = {}
	for _, p in ipairs(st.plan or {}) do plan[#plan + 1] = p.role .. "=" .. p.name end
	local x = st.stats
	local log = r.W.channelLog or {}
	local tail = {}
	for i = math.max(1, #log - 14), #log do tail[#tail + 1] = log[i] end
	return string.format(" [role %s, room %s, plan %s, rb %d, looks %d, oldq %d, whispers %d, coldasks %d, usable %s; log: %s]",
		tostring(st.role), tostring(st.room), table.concat(plan, " "), x.riderBridges or -1, x.oldLooks or -1, x.riderOldQ or -1,
		x.coldWhispers or -1, x.coldAsks or -1, tostring(chan(r).usable("WuberNet")), table.concat(tail, " | "))
end

-- A 2.6.4 driver: no walk, no slots, WuberNet as her one name (as released), driving with Net's plain beacon.
local function oldDriver(w, name)
	local c = w:addClient(name, { spot = "Ratchet", class = "WARLOCK", channelCycle = false, channelSlots = false,
		version = "2.6.4", lockEngine = true })
	if c.W and c.W.Char then c.W.Char().frontDoor = true end
	T.netOnly(c)
	return c
end

-- Watches one rider: the most Wuber names at once, whether WuberNet was ever her LIVE or her place flag.
local function watch(r)
	local o = { most = 0, mostNames = "", oldLive = false, oldPlace = false }
	function o.look()
		local n, names = ours(r)
		if n > o.most then o.most, o.mostNames = n, names end
		if type(r.W.CHANNEL) == "string" and r.W.CHANNEL:lower() == "wubernet" then o.oldLive = true end
		if slots(r).placeOf("WuberNet") ~= nil then o.oldPlace = true end
		if inName(r, "WuberNet") then o.onOld = true end
	end
	return o
end


-- A rider with one free slot: 19 of the game's 20 are taken by channels that are not ours.
local function oneSlotRider(w, name)
	local r = T.rider(w, name, { channels = 19 })
	r.W.ChannelLogOn = true
	return r
end

-- (a 2.6.4 client heard on her world lately, as her saved world says after one was heard: a Q with no version)
local function heardOld(r)
	slots(r).noteVersion("Someone-Elsewhere", "Q", {})
end

test("one-slot swap: every driver on 2.6.4: a one-slot rider keeps her slot for her faction name, and lists who opens there", function()
	local w = slotsWorld(31)
	local d1, d2 = oldDriver(w, ANA), oldDriver(w, BEA)
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = oneSlotRider(w, TESTCHAR)
	T.settle(w, 40)
	d1.W.SetDriving(true)
	d2.W.SetDriving(true)
	w:advance(90)
	ok(inName(d1, "WuberNet"), "the 2.6.4 driver sits on WuberNet")
	local o = watch(r)
	r.W.UI.Show("home")
	for _ = 1, 120 do w:advance(0.5) o.look() end
	ok(not o.onOld, "never on WuberNet (" .. select(2, ours(r)) .. ")" .. diag(r))
	d.W.SetDriving(true)
	w:advance(10)
	ok(lists(r, ANITA), "a driver who opens is listed within 10 s" .. diag(r))
	ok(o.most <= 1, "never two Wuber names in one slot's room (" .. o.most .. ": " .. o.mostNames .. ")")
	ok(not o.oldPlace, "WuberNet never a place")
	eq(slots(r).status().stats.oneSlotSwaps or 0, 0, "no swap")
	T.clean(w)
end)

test("one-slot swap: only 2.6.5 drivers: a one-slot rider never leaves her faction name", function()
	local w = slotsWorld(33)
	local n1 = T.driver(w, ANITA, { netOnly = true })
	local n2 = T.driver(w, BOB, { netOnly = true, spot = "Crossroads" })
	local r = oneSlotRider(w, TESTCHAR)
	T.settle(w, 40)
	n1.W.SetDriving(true)
	n2.W.SetDriving(true)
	w:advance(90)
	local o = watch(r)
	local t0 = w.time
	r.W.UI.Show("home")
	local everOld, firstAt = false, nil
	while w.time - t0 <= 600 do
		w:advance(1)
		o.look()
		if inName(r, "WuberNet") then everOld = true end
		if not firstAt and (lists(r, ANITA) or lists(r, BOB)) then firstAt = w.time - t0 end
		if r.W.UI.IsShown and not r.W.UI.IsShown() then r.W.UI.Show("home") end
	end
	ok(firstAt ~= nil and firstAt <= 15, "she lists a 2.6.5 driver within 15 s (" .. tostring(firstAt) .. ")" .. diag(r))
	ok(not everOld, "never on WuberNet" .. diag(r))
	ok(inName(r, r.W.CHANNEL) and chan(r).isName(r.W.CHANNEL), "still in her faction name (" .. select(2, ours(r)) .. ")")
	eq(slots(r).status().stats.oneSlotSwaps or 0, 0, "no swap")
	T.clean(w)
end)

test("one-slot swap: a one-slot rider who lists nobody and heard 2.6.4 lately: no swap in 15 minutes, always in a faction name", function()
	local w = slotsWorld(35)
	local r = oneSlotRider(w, TESTCHAR)
	T.settle(w, 40)
	heardOld(r)
	local o = watch(r)
	r.W.UI.Show("home")
	w:advance(10)
	local out = 0
	for _ = 1, 890 do
		w:advance(1)
		o.look()
		if r.W.UI.IsShown and not r.W.UI.IsShown() then r.W.UI.Show("home") end
		if not (r.W.CHANNEL and inName(r, r.W.CHANNEL)) then out = out + 1 end
	end
	ok(not o.onOld, "never on WuberNet" .. diag(r))
	ok(out <= 15, "in her faction name all the time but for the moment of a walk (" .. out .. " s out)" .. diag(r))
	ok(o.most <= 1, "never two Wuber names (" .. o.most .. ": " .. o.mostNames .. ")")
	ok(not o.oldLive, "WuberNet never her LIVE")
	eq(slots(r).status().stats.oneSlotSwaps or 0, 0, "no swap")
	T.clean(w)
end)

test("one-slot swap: no 2.6.4 client heard and none anywhere: no try at WuberNet, nor in her next session", function()
	local w = slotsWorld(37)
	local r = oneSlotRider(w, TESTCHAR)
	T.settle(w, 40)
	local o = watch(r)
	r.W.UI.Show("home")
	local function run(s)
		for _ = 1, s do
			w:advance(1)
			o.look()
			if r.W.UI.IsShown and not r.W.UI.IsShown() then r.W.UI.Show("home") end
		end
	end
	run(1200)
	ok(not o.onOld, "no try (she never looked before)" .. diag(r))
	slots(r).reset()
	run(300)
	ok(not o.onOld, "no try in her next session")
	T.clean(w)
end)
