-- 2.6.5, the rider's bridge (14 Dec 2026; the faction-first grid: with every driver still on 2.6.4 a 2.6.5 rider found
-- nobody, with mixed drivers only the 2.6.5 half). A 2.6.5 rider holds WuberNet as her second Wuber name while she heard
-- a 2.6.4 client in the last 30 minutes or lists no driver 15 s after her faction name was joined (and two minutes more),
-- plus one short look a session while her saved world says a 2.6.4 client was heard in the last week (or she never
-- looked). Never three Wuber names; WuberNet is never her LIVE and never her place.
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
	end
	return o
end

test("rider bridge: every driver on 2.6.4: a 2.6.5 rider lists one within 45 s (WuberNet her second name only)", function()
	local w = slotsWorld(21)
	local d1, d2 = oldDriver(w, ANA), oldDriver(w, BEA)
	local r = T.rider(w, TESTCHAR)
	r.W.ChannelLogOn = true
	T.settle(w, 40)
	d1.W.SetDriving(true)
	d2.W.SetDriving(true)
	w:advance(90) -- (their D on WuberNet is under way, minutely, before she opens)
	ok(inName(d1, "WuberNet"), "the 2.6.4 driver sits on WuberNet")
	local o = watch(r)
	local t0 = w.time
	r.W.UI.Show("home")
	local firstAt
	while w.time - t0 <= 60 do
		w:advance(0.5)
		o.look()
		if not firstAt and (lists(r, ANA) or lists(r, BEA)) then firstAt = w.time - t0 end
	end
	ok(firstAt ~= nil and firstAt <= 45, "she lists a 2.6.4 driver within 45 s (" .. tostring(firstAt) .. " s; "
		.. select(2, ours(r)) .. ")" .. diag(r))
	ok(inName(r, "WuberNet"), "WuberNet held as her bridge" .. diag(r))
	eq(r.W.CHANNEL, chan(r).Name(1), "her LIVE is her faction's first name")
	ok(o.most <= 2, "never three Wuber names (" .. o.most .. ": " .. o.mostNames .. ")")
	ok(not o.oldLive, "WuberNet never her LIVE")
	ok(not o.oldPlace, "WuberNet never a place")
	T.clean(w)
end)

test("rider bridge: mixed drivers: a 2.6.5 rider lists the 2.6.4 and the 2.6.5 ones within 60 s", function()
	local w = slotsWorld(23)
	local o1, o2 = oldDriver(w, ANA), oldDriver(w, BEA)
	local n1 = T.driver(w, ANITA, { netOnly = true })
	local n2 = T.driver(w, BOB, { netOnly = true, spot = "Crossroads" })
	local r = T.rider(w, TESTCHAR)
	r.W.ChannelLogOn = true
	T.settle(w, 40)
	for _, d in ipairs({ o1, o2, n1, n2 }) do d.W.SetDriving(true) end
	w:advance(90)
	local o = watch(r)
	local t0 = w.time
	r.W.UI.Show("home")
	local allAt
	while w.time - t0 <= 90 do
		w:advance(0.5)
		o.look()
		if not allAt and lists(r, ANA) and lists(r, BEA) and lists(r, ANITA) and lists(r, BOB) then allAt = w.time - t0 end
	end
	ok(allAt ~= nil and allAt <= 60, "she lists all four within 60 s (" .. tostring(allAt) .. " s; ana "
		.. tostring(lists(r, ANA)) .. ", bea " .. tostring(lists(r, BEA)) .. ", anita " .. tostring(lists(r, ANITA))
		.. ", bob " .. tostring(lists(r, BOB)) .. "; " .. select(2, ours(r)) .. ")" .. diag(r))
	ok(o.most <= 2, "never three Wuber names (" .. o.most .. ": " .. o.mostNames .. ")")
	ok(not o.oldLive, "WuberNet never her LIVE")
	T.clean(w)
end)

test("rider bridge: no 2.6.4 client heard for 30 minutes and drivers listed: she leaves WuberNet and stays off", function()
	local w = slotsWorld(25)
	local old = oldDriver(w, ANA)
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = T.rider(w, TESTCHAR)
	r.W.ChannelLogOn = true
	T.settle(w, 40)
	old.W.SetDriving(true)
	d.W.SetDriving(true)
	w:advance(90)
	r.W.UI.Show("home")
	w:advance(90)
	ok(inName(r, "WuberNet") and lists(r, ANA), "bridging and listing the 2.6.4 driver (" .. select(2, ours(r)) .. ")" .. diag(r))
	w:logout(old)
	local o = watch(r)
	local t0 = w.time
	local at25
	while w.time - t0 <= 34 * 60 do
		w:advance(5)
		o.look()
		if r.W.UI.IsShown and not r.W.UI.IsShown() then r.W.UI.Show("home") end
		if at25 == nil and w.time - t0 >= 25 * 60 then at25 = inName(r, "WuberNet") end
	end
	ok(at25 == true, "still on WuberNet 25 minutes after the last 2.6.4 word")
	ok(not inName(r, "WuberNet"), "off WuberNet after 30 minutes and the 2-minute tail (" .. select(2, ours(r)) .. ")")
	ok(lists(r, ANITA), "she still lists the 2.6.5 driver")
	local backAt
	local t1 = w.time
	while w.time - t1 <= 10 * 60 do
		w:advance(5)
		o.look()
		if not backAt and inName(r, "WuberNet") then backAt = w.time - t1 end
	end
	eq(backAt, nil, "never back on WuberNet in the next ten minutes")
	ok(o.most <= 2, "never three Wuber names (" .. o.most .. ": " .. o.mostNames .. ")")
	T.clean(w)
end)

test("rider bridge: no 2.6.4 client anywhere: one short look, then never WuberNet again (also in her next session)", function()
	local w = slotsWorld(27)
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = T.rider(w, TESTCHAR)
	r.W.ChannelLogOn = true
	T.settle(w, 40)
	d.W.SetDriving(true)
	w:advance(30)
	r.W.UI.Show("home")
	local t0, onAt, offAt = w.time, nil, nil
	while w.time - t0 <= 300 do
		w:advance(1)
		local on = inName(r, "WuberNet")
		if on and not onAt then onAt = w.time - t0 end
		if onAt and not on and not offAt then offAt = w.time - t0 end
	end
	ok(lists(r, ANITA), "she lists the 2.6.5 driver")
	ok(onAt ~= nil, "one look at WuberNet in her first session" .. diag(r))
	ok(offAt ~= nil and offAt - onAt <= 75, "the look ends within 75 s (" .. tostring(onAt) .. " -> " .. tostring(offAt) .. ")")
	local SL = slots(r)
	ok(SL.status().stats.oldLooks == 1, "one look")
	-- her next session: the saved world says she looked and heard no 2.6.4 client: no look
	SL.reset()
	local t1, back = w.time, false
	while w.time - t1 <= 300 do
		w:advance(1)
		if inName(r, "WuberNet") then back = true end
	end
	ok(not back, "no look in her next session")
	eq(SL.status().stats.oldLooks, 0, "no look counted")
	T.clean(w)
end)

-- (the second PC's review of PR #865) The walk off a name where nobody answered her cold ask (coldNod) waits for her
-- WuberNet Q: one not yet sent is pending, as one not yet answered is. Without that a returning rider walked off place 1
-- at about 9 s, before her Q went, and every step started the K.RIDER_OLD_WAIT wait again.
local function returningRider(seed, heard, joinDelay)
	local w = slotsWorld(seed)
	local d1, d2 = oldDriver(w, ANA), oldDriver(w, BEA)
	local r = T.rider(w, TESTCHAR)
	r.W.ChannelLogOn = true
	T.settle(w, 40)
	d1.W.SetDriving(true)
	d2.W.SetDriving(true)
	w:advance(90)
	local state = chan(r).state()
	state.oldLookAt = 1 -- (she looked in an earlier session)
	if heard then state.oldHeardAt = r.env.GetServerTime() end
	if joinDelay then
		local join = w.joinChannel
		w.joinChannel = function(self, client, name)
			if client ~= r or name:lower() ~= "wubernet" then return join(self, client, name) end
			local usual = self.joinDelay
			self.joinDelay = joinDelay
			join(self, client, name)
			self.joinDelay = usual
		end
	end
	local first = chan(r).Name(1)
	r.W.UI.Show("home")
	local t0, firstAt, leftAt = w.time, nil, nil
	while w.time - t0 <= 45 and not firstAt do
		w:advance(0.5)
		if lists(r, ANA) or lists(r, BEA) then firstAt = w.time - t0
		elseif not leftAt and r.W.CHANNEL ~= first then leftAt = w.time - t0 end
	end
	ok(leftAt == nil, "not stepped off place 1 before her WuberNet Q was answered (left at " .. tostring(leftAt) .. " s)" .. diag(r))
	ok(firstAt ~= nil, "a 2.6.4 driver listed within 45 s" .. diag(r))
	T.clean(w)
end

test("rider bridge: returning rider, 2.6.4 heard, WuberNet join 12 s late: not stepped off place 1 before her Q there", function()
	returningRider(31, true, 12)
end)

test("rider bridge: returning rider, no 2.6.4 heard: not stepped off place 1 in the 15 s before WuberNet", function()
	returningRider(33, false)
end)

test("rider bridge: returning rider whose WuberNet join never finishes: she still looks ahead, and stays on place 1", function()
	local w = slotsWorld(35)
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = T.rider(w, TESTCHAR)
	r.W.ChannelLogOn = true
	T.settle(w, 40)
	chan(r).state().oldLookAt = 1
	local join = w.joinChannel
	w.joinChannel = function(self, client, name)
		if client == r and name:lower() == "wubernet" then return end
		return join(self, client, name)
	end
	local first = chan(r).Name(1)
	r.W.UI.Show("home")
	local t0, leftAt = w.time, nil
	while w.time - t0 <= 90 do
		w:advance(0.5)
		if not leftAt and r.W.CHANNEL ~= first then leftAt = w.time - t0 end
	end
	local x = r.W.Mod("Net.ChannelSlots").status().stats
	ok(leftAt == nil, "left place 1 at " .. tostring(leftAt) .. " s" .. diag(r))
	ok((x.lookAsks or 0) == 3, "asked on 3 names ahead within 90 s: " .. tostring(x.lookAsks) .. diag(r))
	T.clean(w)
end)
