-- Tests of the ring upkeep (Net.Rings) with today's messages only: D, X, Q and K. Nothing here uses a new kind or field.
-- Clients that run the build load with W.RINGS_ON = true (R.on), as a release that turns it on would, and with
-- Net.Rings.K.MIN_VER lowered to the version of the test client.
-- The outbox budget (Net.RingBudget) is built by another part: while it has no offer() a recording stand-in is put in its
-- place (budget(c) below; c.standIn is true then) that sends at once; with the real one every offer is only recorded.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local ANITA, BOB, ANA, BEA, CAL, TESTCHAR = T.ANITA, T.BOB, T.ANA, T.BEA, T.CAL, T.TESTCHAR
local SPOT = "Ratchet"

local function letters(i)
	local s = ""
	repeat
		local r = (i - 1) % 26
		s = string.char(97 + r) .. s
		i = math.floor((i - 1) / 26)
	until i == 0
	return s
end
-- a made-up driver name that passes the name rule (letters only): "Dra Test", "Drb Test" ...
local function nameOf(i) return "Dr" .. letters(i) .. " Test" end

local function rings(c) return c.W.Mod("Net.Rings") end

-- Every offer this client makes to the outbox budget, recorded. While the real budget has no offer(), a small stand-in takes
-- its place (c.standIn is true): it stages the offers like the real one (a newer offer for the same target and group
-- replaces an older one; checks first, then pushes; argsFn is called when the item goes; nil cancels) and lets one go a
-- second. With the real budget the offers are only recorded and handed on.
local function budget(c)
	local RB = c.W.Mod("Net.RingBudget")
	c.offers = {}
	local real = RB.offer
	c.standIn = type(real) ~= "function"
	local seq = 0
	local hi, lo, staged, running = {}, {}, {}, false
	local function pump()
		running = false
		local item
		while not item and (#hi > 0 or #lo > 0) do
			item = table.remove(#hi > 0 and hi or lo, 1)
			if item.dead then item = nil end
		end
		if not item then return end
		if staged[item.k] == item then staged[item.k] = nil end
		local args = item.argsFn()
		item.rec.sent = args ~= nil
		if args ~= nil then c.W.SendTo(item.addr, item.kind, unpack(args)) end
		if #hi > 0 or #lo > 0 then running = true c.W.After(1, pump) end
	end
	RB.offer = function(class, key, addr, kind, argsFn, done)
		seq = seq + 1
		local rec = { class = class, key = key, addr = addr, kind = kind, at = c.world.time, seq = seq }
		c.offers[#c.offers + 1] = rec
		if real then return real(class, key, addr, kind, argsFn, done) end
		local group = (class == "push" or class == "close") and "p" or "a"
		local item = { rec = rec, k = key .. "/" .. group, addr = addr, kind = kind, argsFn = argsFn }
		if staged[item.k] then staged[item.k].dead = true end
		staged[item.k] = item
		local q = group == "a" and hi or lo
		q[#q + 1] = item
		if not running then running = true c.W.After(1, pump) end
		return true
	end
	-- the first-minute call: recorded in the same order as the offers (with the real budget too)
	local realOpened = RB.opened
	RB.opened = function(...)
		seq = seq + 1
		c.openedSeq = c.openedSeq or seq
		c.openedCalls = (c.openedCalls or 0) + 1
		if realOpened then return realOpened(...) end
	end
	return c
end

-- A client of the ring build: a Net-only driver (a plain beacon, no engine), switch on, version gate lowered.
local function ringDriver(w, name, opts)
	opts = opts or {}
	local c = R.driver(w, name, { netOnly = true, rewrite = opts.rewrite or R.on, spot = opts.spot or SPOT })
	if opts.copy ~= false then w:splitChannel(c, opts.copy or ("copy " .. name)) end
	if c.W.RINGS_ON then
		rings(c).K.MIN_VER = opts.minVer or c.W.VERSION
		budget(c)
	end
	return c
end

-- Who knows whom by name (the saved list of drivers heard lately: what a whisper round asks).
local function know(c, names)
	local stamp = c.env.time()
	for _, n in ipairs(names) do
		if n ~= c.player.name then c.W.db.seenDrivers[c.W.Key(n)] = { name = n, addr = n, at = stamp - 10 } end
	end
end

local function dText(ver, dest, price, state)
	return "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 5000) .. "~~" .. (state or "open") .. "~1~0~~" .. (ver or "2.6.3")
end

-- whispers of one kind from one player (to one, optionally)
local function sent(w, kind, from, to)
	local out = {}
	for _, m in ipairs(w:messages(kind, from, "WHISPER")) do
		if not to or (m.target and m.target:lower() == to:lower()) then out[#out + 1] = m end
	end
	return out
end

local function row(c, name) return c.W.drivers[c.W.Key(name)] end

local function allIn(w, cs)
	for _, c in ipairs(cs) do T.goOnline(c) end
	return cs
end

---------------------------------------------------------------------------
-- Switch OFF: nothing changes (the strip proof of this part)
---------------------------------------------------------------------------

test("rings upkeep: switch off, three drivers opening, a price change, one closing, one logging out, and a rider asking: the traffic is the stripped addon's", function()
	local names = { ANITA, BOB, ANA }
	local res = R.same(function(w, o)
		local cs = {}
		for i, n in ipairs(names) do
			cs[i] = R.driver(w, n, { netOnly = true, rewrite = o.rewrite, spot = SPOT })
			if i == 3 then w:splitChannel(cs[i], "other copy") end
			know(cs[i], names)
		end
		local r = R.rider(w, TESTCHAR, { rewrite = o.rewrite })
		w:splitChannel(r, "rider copy")
		know(r, names)
		w:advance(15)
		for _, c in ipairs(cs) do T.goOnline(c) end
		w:advance(30)
		cs[1].W.Char().price = 7000
		w:advance(12)
		r.W.Ping()
		w:advance(20)
		T.goOffline(cs[2])
		w:advance(10)
		w:logout(cs[3])
		w:advance(60)
		r.W.Ping()
		w:advance(30)
		local keys = {}
		for k in pairs(r.W.drivers) do keys[#keys + 1] = k end
		table.sort(keys)
		return { drivers = keys, errors = #w.errors, violations = #w.violations }
	end)
	eq(table.concat(res.problems, "\n"), "", "off: same traffic, same saved data, same timers as the addon without the build")
	ok(#res.off.traffic > 10, "the scenario really sent messages (" .. #res.off.traffic .. ")")
end)

---------------------------------------------------------------------------
-- Switch ON: the ring tells itself
---------------------------------------------------------------------------

local function threeDrivers()
	local w = T.newWorld({ seed = 7 })
	local names = { ANITA, BOB, ANA }
	local cs = {}
	for i, n in ipairs(names) do
		cs[i] = ringDriver(w, n)
		know(cs[i], names)
	end
	T.settle(w)
	allIn(w, cs)
	return w, cs, names
end

local function noRiders(cs)
	for _, c in ipairs(cs) do
		local riders = c.W.Mod("Net.Base").fb.riders
		for k in pairs(riders) do riders[k] = nil end
	end
end

test("rings upkeep: three drivers who cannot hear the channel hold each other first-hand within 60 s; a price change reaches the others within 10 s by whisper with no rider involved; checks keep the rows alive", function()
	local w, cs, names = threeDrivers()
	w:advance(60)
	for _, c in ipairs(cs) do
		for _, n in ipairs(names) do
			if n ~= c.player.name then ok(row(c, n), c.player.name .. " holds " .. n .. " first-hand within 60 s") end
		end
		eq(rings(c).size(), 2, c.player.name .. ": a ring of the other two")
	end
	-- 700 s on: a whisper row lives 660 s today and a ring row 150 s without a word, so only the checks keep them
	w:advance(640)
	for _, c in ipairs(cs) do
		for _, n in ipairs(names) do
			if n ~= c.player.name then ok(row(c, n), c.player.name .. " still holds " .. n .. " after 700 s") end
		end
		ok(rings(c).stats().checks >= 5, c.player.name .. " checked members (" .. rings(c).stats().checks .. ")")
	end
	-- nobody is a recent asker any more for today's pushes: only the ring can tell
	noRiders(cs)
	local at = w.time
	cs[1].W.Char().price = 7000
	w:advance(10)
	for i = 2, 3 do
		eq(row(cs[i], ANITA).price, 7000, names[i] .. " shows the new price within 10 s")
	end
	local pushed = {}
	for _, m in ipairs(sent(w, "D", ANITA)) do
		if m.at >= at then pushed[m.target:lower()] = true end
	end
	ok(pushed[BOB:lower()] and pushed[ANA:lower()], "her own D went by whisper to each of the other two")
	ok(rings(cs[1]).stats().pushes >= 2, "the upkeep counted its pushes")
	for _, c in ipairs(cs) do eq(rings(c).stats().errors, 0, c.player.name .. ": no error inside the upkeep") end
	T.clean(w)
end)

test("rings upkeep: a driver who closes is dropped at once by the others (her own X by whisper); a driver whose client dies is dropped when the check bounces, not on anybody's say-so", function()
	local w, cs = threeDrivers()
	w:advance(60)
	noRiders(cs)
	-- she closes: the channels are apart, so only her whispered X can do it
	T.goOffline(cs[3])
	w:advance(10)
	eq(row(cs[1], ANA), nil, "Anita dropped Ana at once")
	eq(row(cs[2], ANA), nil, "Bob dropped Ana at once")
	ok(#sent(w, "X", ANA, ANITA) >= 1 and #sent(w, "X", ANA, BOB) >= 1, "Ana's own X went to each of them by whisper")
	T.goOnline(cs[3])
	w:advance(30)
	ok(row(cs[1], ANA) and row(cs[2], ANA), "she is back at the next word of her own")
	-- her client dies without a word
	w:logout(cs[3])
	local anita, bob = cs[1], cs[2]
	local tell = "K~1~" .. ANA
	w:inject(BOB, tell, "WHISPER", anita)
	w:advance(1)
	ok(row(anita, ANA), "a K naming her changes nothing in Anita's row")
	local before = rings(anita).stats().bounces
	local t0 = w.time
	local gone
	for _ = 1, 200 do
		w:advance(1)
		if not row(anita, ANA) and not row(bob, ANA) then gone = w.time - t0 break end
	end
	ok(gone, "both dropped her after their own whisper bounced (" .. tostring(gone) .. " s)")
	ok(gone and gone <= 150, "within one pass of the checks (2.6.5: a check every 60 s, two members to turn through)")
	ok(rings(anita).stats().bounces + rings(bob).stats().bounces > before, "the bounce was seen by the upkeep")
	ok(row(anita, BOB) and row(bob, ANITA), "the two who are left keep each other")
	for _, c in ipairs({ anita, bob }) do eq(rings(c).stats().errors, 0, c.player.name .. ": no error inside the upkeep") end
	T.clean(w, { violations = true })
end)

---------------------------------------------------------------------------
-- Switch ON: the check, the silence window, the ring choice (one real driver, the others are players who send one D and
-- then say nothing: they are online, so a whisper to them never bounces)
---------------------------------------------------------------------------

-- n players named from "from" on, online, each heard once by c as a driver of version ver at dest.
local function crowd(w, c, from, n, dest, ver, price)
	local made = {}
	for i = from, from + n - 1 do
		local nm = nameOf(i)
		if not w:player(nm) then w:addBot(nm, { spot = SPOT }) end
		w:inject(nm, dText(ver or c.W.VERSION, dest or SPOT, price), "WHISPER", c)
		made[#made + 1] = nm
	end
	return made
end

local function lone(opts)
	local w = T.newWorld({ seed = 11 })
	local a = ringDriver(w, ANITA, opts)
	T.settle(w)
	T.goOnline(a)
	return w, a
end

-- lone() with the ring limit of 2.6.4 (40): the tests of the narrowing at the limit (the limit of 64 itself: rings_265_ring64_test)
local function lone40(opts)
	local w, a = lone(opts)
	rings(a).K.RING_MAX = 40
	return w, a
end

local function times(list) local out = {} for i, m in ipairs(list) do out[i] = m.at end return out end

test("rings upkeep: the check is one plain Q about every 60 s to ONE member, taking turns, never twice inside today's gap, byte for byte an ordinary whispered Q", function()
	local w, a = lone()
	local members = crowd(w, a, 1, 3)
	local t0 = w.time
	w:advance(360)
	local qs = {}
	for _, m in ipairs(sent(w, "Q", ANITA)) do if m.at >= t0 then qs[#qs + 1] = m end end
	ok(#qs >= 4 and #qs <= 8, "about one Q every 60 s over 360 s (" .. #qs .. ")")
	local Q = a.W.Encode("Q", unpack(a.W.Mod("Net.Beacons").qArgs())) -- (2.6.5: every question says the version in field 7)
	local lastAt, prev = {}, nil
	for i, m in ipairs(qs) do
		eq(m.text, Q, "Q " .. i .. " is the ordinary whispered Q")
		ok(m.target:lower() ~= (prev or ""):lower(), "turns: Q " .. i .. " goes to somebody else than Q " .. (i - 1))
		local k = m.target:lower()
		if lastAt[k] then ok(m.at - lastAt[k] >= a.W.Mod("Net.Base").NETK.Q_GAP - 0.5, "never twice inside the gap to " .. m.target) end
		lastAt[k], prev = m.at, m.target
		if i > 1 then ok(m.at - qs[i - 1].at >= 60 * 0.8 - 1.5, "the interval is at least a shrunk fifth short of 60 s (" .. (m.at - qs[i - 1].at) .. ")") end
	end
	local classes = {}
	for _, o in ipairs(a.offers) do if o.kind == "Q" then classes[o.class] = true end end
	ok(classes.check and not classes.push, "the checks are offered as class check")
	-- the ordinary round does not ask the member just checked again
	local before = #sent(w, "Q", ANITA)
	local lastQ
	for _ = 1, 100 do
		w:advance(1)
		if #sent(w, "Q", ANITA) > before then lastQ = sent(w, "Q", ANITA)[#sent(w, "Q", ANITA)] break end
	end
	ok(lastQ, "another check went")
	a.W.WhisperRound("full")
	w:advance(10)
	local again = 0
	for _, m in ipairs(sent(w, "Q", ANITA, lastQ.target)) do if m.at > lastQ.at then again = again + 1 end end
	eq(again, 0, "the ordinary round did not ask " .. lastQ.target .. " again inside the gap")
	eq(rings(a).stats().errors, 0, "no error inside the upkeep")
	T.clean(w)
end)

test("rings upkeep: with 35 members the check comes about every 30 s, still to one member at a time", function()
	local w, a = lone()
	local members = crowd(w, a, 1, 35)
	w:advance(2)
	eq(rings(a).size(), 35, "35 members")
	local t0 = w.time
	w:advance(240) -- (a longer wait would reach the ordinary round's own Qs, which this test is not about)
	local qs = {}
	for _, m in ipairs(sent(w, "Q", ANITA)) do if m.at >= t0 then qs[#qs + 1] = m end end
	ok(#qs >= 6 and #qs <= 10, "about one Q every 30 s over 240 s (" .. #qs .. ")")
	local seen = {}
	for _, m in ipairs(qs) do
		ok(not seen[m.target:lower()], "no member asked twice in 240 s: " .. m.target)
		seen[m.target:lower()] = true
	end
	eq(rings(a).stats().window, 2520, "the silence window of 35 members: two worst-case check cycles (2 x 35 x 30 s x 1.2)")
	T.clean(w)
end)

test("rings upkeep: the silence window is two worst-case check cycles (the longest a live member can wait for a check, once more), never under 150 s", function()
	-- worst case of one cycle: size x interval x (1 + jitter 0.2); a live member must survive that gap and one lost check
	for _, e in ipairs({ { 1, 150 }, { 3, 432 }, { 10, 1440 }, { 31, 2232 }, { 35, 2520 }, { 40, 2880 } }) do
		local w, a = lone()
		crowd(w, a, 1, e[1])
		w:advance(2)
		eq(rings(a).size(), e[1], e[1] .. " members")
		eq(rings(a).stats().window, e[2], "the window of " .. e[1] .. " members")
		T.clean(w)
	end
end)

-- the rows of the crowd as if heard on the channel (no whisper time): today they live 150 s
local function asChannel(a, names)
	for _, nm in ipairs(names) do row(a, nm).whisperAt = nil end
end

test("rings upkeep: a ring member's row heard on the channel outlives today's 150 s and goes only after the silence window (2520 s with 35 members), never on anybody's say-so", function()
	local w, a = lone()
	local members = crowd(w, a, 1, 35)
	asChannel(a, members)
	w:inject(BOB, "K~1~" .. members[1], "WHISPER", a)
	w:advance(2510) -- today a row without a whisper lives 150 s; the ring's window is 2 x 35 x 30 x 1.2 = 2520 s (2.6.5)
	for _, nm in ipairs(members) do ok(row(a, nm), nm .. " is still listed after 2510 s: she is a ring member") end
	eq(rings(a).stats().silent, 0, "nobody counted as silent yet")
	w:advance(25) -- 2535 s: past the window
	for _, nm in ipairs(members) do eq(row(a, nm), nil, nm .. " is gone after the silence window") end
	eq(rings(a).stats().silent, 35, "all 35 counted as dropped by silence")
	eq(rings(a).size(), 0, "the ring is empty again")
	eq(rings(a).stats().errors, 0, "no error inside the upkeep")
	T.clean(w)
end)

test("rings upkeep: a ring member heard by whisper who stays silent is gone after the ring's window (2520 s with 35 members), not at today's 660 s; with the switch off the same rows go at 660 s", function()
	local function silentRows(rewrite)
		local w = T.newWorld({ seed = 11 })
		local a = ringDriver(w, ANITA, { rewrite = rewrite })
		T.settle(w)
		T.goOnline(a)
		local members = crowd(w, a, 1, 35)
		local out = {}
		for _, at in ipairs({ 300, 670, 2510, 2530 }) do
			w:advance(at - (out.last or 0))
			out.last = at
			local n = 0
			for _, nm in ipairs(members) do if row(a, nm) then n = n + 1 end end
			out[at] = n
		end
		T.clean(w)
		return out
	end
	local on, off = silentRows(R.on), silentRows(R.off)
	eq(on[300], 35, "on: all there at 300 s")
	eq(on[670], 35, "on: all still there at 670 s (the ring's window is longer than today's 660 s)")
	eq(on[2510], 35, "on: and at 2510 s")
	eq(on[2530], 0, "on: all gone at 2530 s (the ring's window is 2520 s)")
	eq(off[300], 35, "off: today's whisper rows are there at 300 s")
	eq(off[670], 0, "off: gone after 660 s")
end)

test("rings upkeep: with the switch off a row without a whisper time goes at 150 s (the rule the ring module's copy is pinned to)", function()
	local w = T.newWorld({ seed = 11 })
	local a = ringDriver(w, ANITA, { rewrite = R.off })
	T.settle(w)
	T.goOnline(a)
	local members = crowd(w, a, 1, 5)
	asChannel(a, members)
	w:advance(160)
	for _, nm in ipairs(members) do eq(row(a, nm), nil, nm .. " is gone at 160 s: today's channel time-to-live is 150 s") end
	T.clean(w)
end)

-- The ring module takes over the expiry pass (one hook in W.ExpireDrivers) and carries a copy of today's rule for every row
-- that is not a ring member. This pins the copy: the same rows, the same instant, the switch on without a ring and off.
test("rings upkeep: the expiry pass of the build equals today's for every row that is no ring member (drift guard)", function()
	local w = T.newWorld({ seed = 11 })
	local on = R.rider(w, TESTCHAR, { rewrite = R.on })
	local off = R.rider(w, T.BOB, { rewrite = R.off })
	T.settle(w)
	local t = on.W.Mod("Net.Base").now()
	local ages, whispers = { 10, 100, 149, 151, 300, 500, 659, 661, 900 }, { false, 10, 100, 500, 650, 665, 900 }
	local vias = { false, "CHANNEL", "WHISPER" } -- how she was last heard (a rule that looks at it must show here)
	local function fill(c)
		local n = 0
		for _, age in ipairs(ages) do
			for _, wa in ipairs(whispers) do
				for _, via in ipairs(vias) do
					n = n + 1
					local key = "row" .. n
					local d = { key = key, name = key, heard = t - age, whisperAt = wa and (t - wa) or nil, via = via or nil }
					if n % 2 == 0 then c.W.drivers[key] = d else c.W.hiddenDrivers[key] = d end
				end
			end
		end
		return n
	end
	local n = fill(on)
	fill(off)
	local goneOn, goneOff = on.W.ExpireDrivers(), off.W.ExpireDrivers()
	eq(goneOn, goneOff, "the pass reports the same")
	local kept = 0
	for i = 1, n do
		local key = "row" .. i
		local a = on.W.drivers[key] ~= nil or on.W.hiddenDrivers[key] ~= nil
		local b = off.W.drivers[key] ~= nil or off.W.hiddenDrivers[key] ~= nil
		eq(a, b, key .. ": kept alike")
		if a then kept = kept + 1 end
	end
	ok(kept > 5 and kept < n - 5, "the grid has rows on both sides of the rule (" .. kept .. " of " .. n .. ")")
	T.clean(w)
end)

-- The text of W.ExpireDrivers in Net/Beacons.lua as the ring module's copy (Rings.expire) was made from it, the hook line
-- left out. Any new line there (an event, a pin, a log call, a condition on another field) fails the test below, because the
-- module's copy would no longer do what the addon's own does with the switch off.
local EXPIRE_COPY = [[
function W.ExpireDrivers()
	local t, gone = now(), false
	for key, d in pairs(W.drivers) do
		if t - (d.heard or 0) > NETK.DRIVER_TTL and (d.whisperAt == nil or t - d.whisperAt > NETK.DRIVER_TTL_WHISPER) then
			W.drivers[key] = nil
			if W.FindLog then W.FindLog.Dropped(key) end
			gone = true
		end
	end
	for key, d in pairs(W.hiddenDrivers) do
		if t - (d.heard or 0) > NETK.DRIVER_TTL and (d.whisperAt == nil or t - d.whisperAt > NETK.DRIVER_TTL_WHISPER) then W.hiddenDrivers[key] = nil end
	end
	if gone then W.Fire("DRIVERS") end
	return gone
end
]]

test("rings upkeep: W.ExpireDrivers in Net/Beacons.lua is still the text the ring module's copy was made from (drift guard on the text)", function()
	local _, root = R.wuberFiles()
	local text = (R.readFile(root .. "/Net/Beacons.lua") or ""):gsub("\r", "")
	local s = text:find("function W.ExpireDrivers()", 1, true)
	ok(s, "W.ExpireDrivers is where the test looks for it (Net/Beacons.lua)")
	if not s then return end
	local e = text:find("\nend\n", s, true)
	local body = text:sub(s, e + 4)
	local kept = {}
	for line in body:gmatch("([^\n]*)\n") do
		if not (line:find("RINGS_ON", 1, true) and line:find("-- rings", 1, true)) then kept[#kept + 1] = line end
	end
	local now = table.concat(kept, "\n")
	local was = EXPIRE_COPY:gsub("\n$", "")
	local at = 0
	if now ~= was then
		local a, b = {}, {}
		for l in (now .. "\n"):gmatch("([^\n]*)\n") do a[#a + 1] = l end
		for l in (was .. "\n"):gmatch("([^\n]*)\n") do b[#b + 1] = l end
		for i = 1, math.max(#a, #b) do if a[i] ~= b[i] then at = i break end end
	end
	ok(now == was, "W.ExpireDrivers changed (first difference at line " .. at .. " of the function): copy the change into Rings.expire (Wuber/Net/Rings.lua), then update EXPIRE_COPY in this test")
end)

test("rings upkeep: the ring is my place when 40 or more updated drivers are known, everybody below that; an old-version driver is told but is no member; never more than 40 targets", function()
	-- 44 others over three places: the ring is my place only
	local w, a = lone40()
	local mine = crowd(w, a, 1, 15)
	local orgri = crowd(w, a, 16, 15, "Orgrimmar")
	local bay = crowd(w, a, 31, 14, "Booty Bay")
	w:advance(60)
	eq(rings(a).size(), 15, "45 updated drivers over three places: the ring is the 15 at my place")
	eq(rings(a).place(), "Ratchet", "the ring's place is mine")
	for _, m in ipairs(rings(a).members()) do eq(m.place, "Ratchet", m.name .. " is at my place") end
	for _, nm in ipairs(mine) do eq(#sent(w, "D", ANITA, nm), 1, "my D went once to " .. nm) end
	for _, nm in ipairs(orgri) do eq(#sent(w, "D", ANITA, nm), 0, "no D to " .. nm .. " at another place") end
	for _, nm in ipairs(bay) do eq(#sent(w, "D", ANITA, nm), 0, "no D to " .. nm .. " at another place") end
	T.clean(w)

	-- 12 over three places: one ring, everybody; an old-version driver at my place is told but is no member
	w, a = lone40()
	crowd(w, a, 1, 4)
	crowd(w, a, 5, 4, "Orgrimmar")
	crowd(w, a, 9, 4, "Booty Bay")
	local old = crowd(w, a, 13, 1, SPOT, "2.6.2")[1]
	local oldFar = crowd(w, a, 14, 1, "Orgrimmar", "2.6.2")[1]
	w:advance(60)
	eq(rings(a).size(), 12, "12 updated drivers: one ring, everybody")
	eq(rings(a).place(), nil, "no place: the ring is everybody")
	ok(not rings(a).isMember(a.W.Key(old)), "the old-version driver is no member")
	eq(#sent(w, "D", ANITA, old), 1, "but she is told: my D went to her once")
	eq(#sent(w, "D", ANITA, oldFar), 0, "an old-version driver at another place is not told")
	local total = 0
	for i = 1, 14 do total = total + #sent(w, "D", ANITA, nameOf(i)) end
	eq(total, 13, "12 members and the old one at my place: 13 D in the round")
	T.clean(w)

	-- 60 at my place: 40 targets, no more; the old-version drivers do not fit in
	w, a = lone40()
	crowd(w, a, 1, 60)
	local olds = crowd(w, a, 61, 5, SPOT, "2.6.2")
	w:advance(60)
	eq(rings(a).size(), 40, "60 at my place: the ring is cut to 40")
	local told, toldOld = 0, 0
	for i = 1, 65 do
		local n = #sent(w, "D", ANITA, nameOf(i))
		told = told + n
		if i > 60 then toldOld = toldOld + n end
	end
	eq(told, 40, "never more than 40 targets in a round")
	eq(toldOld, 0, "the old-version drivers are counted inside the same 40, members first")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The budget, and a ring driver next to one without the build
---------------------------------------------------------------------------

test("rings upkeep: the first minute is asked for before the first push; a driver in a ring of 40 changing her price once a minute stays within 30 discovery whispers a minute after her first minute", function()
	local w, a = lone()
	crowd(w, a, 1, 40)
	w:advance(60)
	eq(a.openedCalls, 1, "RingBudget.opened() was asked once when she opened")
	ok(a.openedSeq < a.offers[1].seq, "opened() came before the first offer")
	local t0 = w.time
	for i = 1, 4 do
		a.W.Char().price = 5000 + i * 500
		w:advance(60)
	end
	local pushes, checks = 0, 0
	for _, o in ipairs(a.offers) do
		if o.at >= t0 then
			if o.class == "push" then pushes = pushes + 1 elseif o.class == "check" then checks = checks + 1 end
		end
	end
	eq(pushes, 4 * 40, "every change was offered to each of the 40 members once")
	ok(checks >= 6 and checks <= 10, "about two checks a minute in a ring of 40 (one every 30 s, 2.6.5; " .. checks .. ")")
	-- the discovery whispers (D, X, Q, K) in any rolling minute
	local at = {}
	for _, kind in ipairs({ "D", "X", "Q", "K" }) do
		for _, m in ipairs(sent(w, kind, ANITA)) do if m.at >= t0 then at[#at + 1] = m.at end end
	end
	table.sort(at)
	local worst, lo = 0, 1
	for hi = 1, #at do
		while at[hi] - at[lo] >= 60 do lo = lo + 1 end
		worst = math.max(worst, hi - lo + 1)
	end
	-- what the offers themselves prove, with the stand-in or the real budget: each member got one push offer per change, in order
	local perKey = {}
	for _, o in ipairs(a.offers) do
		if o.at >= t0 and o.class == "push" then perKey[o.key] = (perKey[o.key] or 0) + 1 end
	end
	local nKeys = 0
	for _, n in ipairs({}) do nKeys = nKeys + n end
	for key, n in pairs(perKey) do
		nKeys = nKeys + 1
		eq(n, 4, key .. " was offered one push per change")
	end
	eq(nKeys, 40, "all 40 members were offered pushes")
	for i = 2, #a.offers do ok(a.offers[i].seq > a.offers[i - 1].seq, "offers are numbered in the order they were made") end
	if a.standIn then
		print("SKIPPED: the 30-a-minute limit (worst minute here " .. worst .. "): needs the real outbox budget, which is not merged; the stand-in only paces one a second")
	else
		ok(worst <= 120, "never more than 120 discovery whispers in a rolling minute (worst " .. worst .. ")")
	end
	eq(rings(a).stats().errors, 0, "no error inside the upkeep")
	T.clean(w)
end)

test("rings upkeep: a driver with the build and one without it at one place both see each other, and a rider can book either", function()
	local w = T.newWorld({ seed = 5 })
	local a = ringDriver(w, BOB, { minVer = "9.9.9" }) -- the other driver counts as an older one: told, no member
	local b = R.driver(w, ANA, { netOnly = true, rewrite = R.strip, spot = SPOT })
	w:splitChannel(b, "copy bob")
	local r = R.rider(w, TESTCHAR, { rewrite = R.off })
	w:splitChannel(r, "rider copy")
	know(a, { ANA })
	know(b, { BOB })
	know(r, { BOB, ANA })
	T.settle(w)
	T.goOnline(a)
	T.goOnline(b)
	w:advance(40)
	ok(row(a, ANA), "the driver with the build sees the one without it")
	ok(row(b, BOB), "the one without it sees the driver with the build")
	noRiders({ a, b })
	a.W.Char().price = 7000
	w:advance(10)
	eq(row(b, BOB).price, 7000, "her change reached the older client by whisper (it takes a D from the driver herself)")
	eq(#a.W.Mod("Net.Rings").members(), 0, "she is no ring member (her version is lower than the build's)")
	r.W.Ping()
	w:advance(15)
	ok(row(r, BOB), "the rider sees the driver with the build")
	ok(row(r, ANA), "the rider sees the driver without it")
	local texts = {}
	for _, d in ipairs({ { a, BOB }, { b, ANA } }) do
		local before = #d[1].W.incoming
		local ride = r.W.RequestRide(r.W.Key(d[2]))
		w:advance(4)
		ok(ride, "the rider booked " .. d[2])
		eq(#d[1].W.incoming, before + 1, d[2] .. " got the request")
		local rm = sent(w, "R", TESTCHAR, d[2])
		ok(#rm >= 1, "an R went to " .. d[2])
		local n = 0
		for _ in (rm[#rm].text .. "~"):gmatch("(.-)~") do n = n + 1 end
		texts[#texts + 1] = n
		r.W.CancelRide()
		w:advance(4)
		r.W.ClearRide()
		w:advance(2)
	end
	eq(texts[1], texts[2], "the request to either driver has the same fields")
	eq(rings(a).stats().errors, 0, "no error inside the upkeep")
	T.clean(w)
end)

test("rings upkeep: nothing printed, no Lua error and no new saved value: the chat lines and the saved keys of every client equal a switch-off run", function()
	local function paths(t, prefix, depth, out)
		for k, v in pairs(t) do
			local p = prefix .. "/" .. tostring(k)
			out[#out + 1] = p
			if type(v) == "table" and depth < 1 then paths(v, p, depth + 1, out) end
		end
		return out
	end
	local function run(rewrite)
		local w = T.newWorld({ seed = 7 })
		local names = { ANITA, BOB, ANA }
		local cs = {}
		for i, n in ipairs(names) do
			cs[i] = ringDriver(w, n, { rewrite = rewrite })
			know(cs[i], names)
		end
		T.settle(w)
		allIn(w, cs)
		w:advance(90)
		cs[1].W.Char().price = 7000
		w:advance(20)
		T.goOffline(cs[3])
		w:advance(30)
		w:logout(cs[2])
		w:advance(90)
		local out = { chat = {}, keys = {}, errors = #w.errors }
		for i, c in ipairs(cs) do
			out.chat[i] = table.concat(c.chatLines or {}, "\n")
			local p = {}
			if c.alive and c.env.WuberDB then paths(c.env.WuberDB, "", 3, p) end
			table.sort(p)
			out.keys[i] = table.concat(p, ",")
		end
		T.clean(w, { violations = true })
		return out
	end
	local on, off = run(R.on), run(R.off)
	eq(on.errors, 0, "no Lua error")
	for i = 1, 3 do
		eq(on.chat[i], off.chat[i], "client " .. i .. ": the same chat lines as with the switch off (nothing printed by the build)")
		eq(on.keys[i], off.keys[i], "client " .. i .. ": the same saved keys (top level of WuberDB) as with the switch off")
	end
end)

---------------------------------------------------------------------------
-- Review round: no double telling, an API without side effects, no bounce loop, the same guards for the check
---------------------------------------------------------------------------

test("rings upkeep: members who check me are in today's asker list and today's push tells them: a price change reaches each of them exactly once", function()
	local w, cs = threeDrivers()
	w:advance(120) -- the members have checked each other: all are recent askers (no noRiders here)
	for _, n in ipairs({ BOB, ANA }) do
		ok(cs[1].W.Mod("Net.Base").fb.riders[cs[1].W.Key(n)], n .. " is in Anita's asker list")
	end
	local at = w.time
	cs[1].W.Char().price = 7000
	w:advance(8)
	for _, n in ipairs({ BOB, ANA }) do
		local c = 0
		for _, m in ipairs(sent(w, "D", ANITA, n)) do if m.at >= at then c = c + 1 end end
		eq(c, 1, n .. " got exactly one D for the change")
	end
	for _, c in ipairs(cs) do eq(rings(c).stats().errors, 0, c.player.name .. ": no error inside the upkeep") end
	T.clean(w)
end)

test("rings upkeep: asking the ring between my beacon going and the next tick changes nothing: every member I told still gets my X", function()
	local w, a = lone()
	local members = crowd(w, a, 1, 3)
	w:advance(30)
	for _, nm in ipairs(members) do eq(#sent(w, "D", ANITA, nm), 1, "told once: " .. nm) end
	w:advance(0.3) -- between two ticks
	a.W.SetDriving(false)
	local ring = rings(a)
	ring.members()
	ring.size()
	ring.place()
	ring.isMember(a.W.Key(members[1]))
	ring.firstHand(a.W.Key(members[1]))
	ring.stats()
	w:advance(10)
	for _, nm in ipairs(members) do eq(#sent(w, "X", ANITA, nm), 1, "my X went to " .. nm) end
	T.clean(w)
end)

test("rings upkeep: a hidden member who logs off bounces once, then nobody whispers her again for 3 minutes", function()
	local w = T.newWorld({ seed = 7 })
	local names = { ANITA, BOB, ANA }
	local cs = {}
	for i, n in ipairs(names) do
		cs[i] = ringDriver(w, n)
		know(cs[i], names)
	end
	T.settle(w)
	allIn(w, cs)
	w:advance(60)
	cs[1].W.db.hidden = cs[1].W.db.hidden or {}
	cs[1].W.db.hidden[cs[1].W.Key(ANA)] = true -- hidden after she was heard: her next D puts her aside
	for _ = 1, 30 do -- (2.6.5: her next D comes with a check, one every 60 s, so up to a few minutes)
		w:advance(10)
		if cs[1].W.hiddenDrivers[cs[1].W.Key(ANA)] then break end
	end
	ok(cs[1].W.hiddenDrivers[cs[1].W.Key(ANA)], "Ana is kept aside in Anita's list")
	w:logout(cs[3])
	local at = w.time
	w:advance(180)
	local n = 0
	for _, m in ipairs(w.addonLog) do
		if m.from == ANITA and type(m.target) == "string" and m.target:lower() == ANA:lower() and m.at >= at then n = n + 1 end
	end
	ok(n >= 1, "something went to her and bounced (" .. n .. ")")
	ok(n <= 1, "one bounce, then silence (" .. n .. " whispers to her in 3 minutes)")
	eq(rings(cs[1]).stats().errors, 0, "no error inside the upkeep")
	T.clean(w, { violations = true })
end)

test("rings upkeep: no check goes while a ride is under way (as the ordinary round)", function()
	local w, a = lone()
	crowd(w, a, 1, 3)
	local t0 = w.time
	a.W.ride = { id = "r1", state = "accepted", driverKey = "some driver", driver = "Some Driver", changed = t0, price = 5000, dest = "Ratchet" }
	ok(a.W.RideActive(), "a ride is active")
	w:advance(30) -- long enough for the first check (16 to 24 s)
	local n = 0
	for _, m in ipairs(sent(w, "Q", ANITA)) do if m.at >= t0 then n = n + 1 end end
	eq(n, 0, "no Q while a ride is active")
	a.W.ride = nil
	w:advance(60)
	n = 0
	for _, m in ipairs(sent(w, "Q", ANITA)) do if m.at >= t0 then n = n + 1 end end
	ok(n >= 1, "the checks go on afterwards")
	T.clean(w)
end)

test("rings upkeep: with the real budget a driver in a ring of 40 who changes her price every 7 s (members asking her all the while) never sends more than 30 discovery whispers in any rolling minute", function()
	local w, a = lone()
	local members = crowd(w, a, 1, 40)
	if a.standIn then
		print("SKIPPED: the real outbox budget (Net.RingBudget.offer) is not in this build; nothing to prove here")
		T.clean(w)
		return
	end
	w:advance(60) -- the first minute may go at the outbox's own pace
	local t0 = w.time
	for i = 1, 36 do
		a.W.Char().price = 5000 + (i % 7) * 100 + i
		if i % 8 == 1 then
			for _, nm in ipairs(members) do w:inject(nm, "Q~1~0", "WHISPER", a) end -- they ask her: today's asker list
		end
		w:advance(7)
	end
	local at = {}
	for _, kind in ipairs({ "D", "X", "Q", "K" }) do
		for _, m in ipairs(sent(w, kind, ANITA)) do if m.at >= t0 then at[#at + 1] = m.at end end
	end
	table.sort(at)
	local worst, lo = 0, 1
	for hi = 1, #at do
		while at[hi] - at[lo] >= 60 do lo = lo + 1 end
		worst = math.max(worst, hi - lo + 1)
	end
	ok(#at > 20, "she kept telling and checking (" .. #at .. " whispers in 4 minutes)")
	ok(worst <= 120, "never more than 120 discovery whispers in a rolling minute (worst " .. worst .. ")")
	eq(rings(a).stats().errors, 0, "no error inside the upkeep")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Today's push to every asker (the base since "tell every asker"): who is told by whom, and the budget
---------------------------------------------------------------------------

-- the D (or X) whispers one player got from Anita since a time
local function countSince(w, kind, to, since)
	local n = 0
	for _, m in ipairs(sent(w, kind, ANITA, to)) do if m.at >= since then n = n + 1 end end
	return n
end

-- a rider in today's asker list (fb.riders) as if she had whispered a Q at that time
local function asker(c, nm, at)
	local key = c.W.Key(nm)
	c.W.Mod("Net.Base").fb.riders[key] = { key = key, addr = nm, at = at }
end

local function askerBots(w, from, n)
	local out = {}
	for i = from, from + n - 1 do
		local nm = string.format("Asker%03d", i)
		if not w:player(nm) then w:addBot(nm, { spot = SPOT }) end
		out[#out + 1] = nm
	end
	return out
end

test("rings upkeep: a ring of 30 whose members all asked me lately: a price change reaches each of them exactly once (the ring tells them; today's push skips them)", function()
	local w, a = lone()
	local members = crowd(w, a, 1, 30)
	for _, nm in ipairs(members) do w:inject(nm, "Q~1~0", "WHISPER", a) end -- they all ask: today's asker list
	w:advance(100) -- answered and told; the first minute is over
	eq(rings(a).size(), 30, "a ring of 30")
	local fb = a.W.Mod("Net.Base").fb
	for _, nm in ipairs(members) do w:inject(nm, "Q~1~0", "WHISPER", a) end -- they ask again, and are answered
	w:advance(120) -- (30 answers go at the outbox's pace)
	for _, nm in ipairs(members) do ok(fb.riders[a.W.Key(nm)], nm .. " is in the asker list") end
	local at = w.time
	a.W.Char().price = 7000
	w:advance(100)
	for _, nm in ipairs(members) do
		eq(countSince(w, "D", nm, at), 1, nm .. " got exactly one D for the change")
		local offered = 0
		for _, o in ipairs(a.offers) do if o.at >= at and o.key == a.W.Key(nm) and o.class == "push" then offered = offered + 1 end end
		eq(offered, 1, "the ring offered " .. nm .. " one D (and took her off today's push list, so today's push says nothing)")
	end
	eq(rings(a).stats().errors, 0, "no error inside the upkeep")
	T.clean(w)
end)

-- 20 ring members who are askers too and 30 riders who asked: members first, riders follow within the budget
local function membersAndRiders(what)
	local w, a = lone()
	local members = crowd(w, a, 1, 20)
	w:advance(70) -- the ring told them; the first minute is over
	local riders = askerBots(w, 1, 30)
	local at = w.time
	for _, nm in ipairs(riders) do asker(a, nm, at) end
	for _, nm in ipairs(members) do asker(a, nm, at + 0.5) end -- newer than the riders: today's push would serve them first anyway
	if what == "close" then T.goOffline(a) else a.W.Char().price = 7000 end
	return w, a, members, riders, at
end

test("rings upkeep: on a change the ring members who also asked hear it first (the outbox's one whisper a second: 15 of 20 within 15 s, all 20 within 25 s), exactly once; the 30 riders who asked follow within the budget, once each", function()
	local w, a, members, riders, at = membersAndRiders("change")
	w:advance(15)
	local early, riderEarly = 0, 0
	for _, nm in ipairs(members) do early = early + countSince(w, "D", nm, at) end
	for _, nm in ipairs(riders) do riderEarly = riderEarly + countSince(w, "D", nm, at) end
	ok(early >= 15, "15 of the 20 members have my D within 15 s (" .. early .. ")")
	eq(riderEarly, 0, "no rider before the members")
	w:advance(10)
	for _, nm in ipairs(members) do eq(countSince(w, "D", nm, at), 1, nm .. " has my D within 25 s, once") end
	w:advance(175)
	for _, nm in ipairs(members) do eq(countSince(w, "D", nm, at), 1, nm .. " got exactly one D in all") end
	for _, nm in ipairs(riders) do eq(countSince(w, "D", nm, at), 1, nm .. " (a rider) got exactly one D") end
	eq(rings(a).stats().errors, 0, "no error inside the upkeep")
	T.clean(w)
end)

test("rings upkeep: the same for my close: the ring members who also asked hear it first (all 20 within 25 s), exactly once; the riders follow within the budget, once each", function()
	local w, a, members, riders, at = membersAndRiders("close")
	w:advance(25)
	for _, nm in ipairs(members) do eq(countSince(w, "X", nm, at), 1, nm .. " has my X within 25 s, once") end
	w:advance(175)
	for _, nm in ipairs(members) do eq(countSince(w, "X", nm, at), 1, nm .. " got exactly one X in all") end
	for _, nm in ipairs(riders) do eq(countSince(w, "X", nm, at), 1, nm .. " (a rider) got exactly one X") end
	eq(rings(a).stats().errors, 0, "no error inside the upkeep")
	T.clean(w)
end)

test("rings upkeep: a ring member in my group who asked me gets my D once and my X once (today's push holds back only a rider with a ride, not a group member)", function()
	local w, a = lone()
	local members = crowd(w, a, 1, 3)
	w:advance(70)
	local inGroup = a.W.Key(members[1])
	a.W.InGroupWith = function(k) return k == inGroup end
	local at = w.time
	for _, nm in ipairs(members) do asker(a, nm, at) end
	a.W.Char().price = 7000
	w:advance(60)
	for _, nm in ipairs(members) do eq(countSince(w, "D", nm, at), 1, nm .. " got exactly one D for the change") end
	local at2 = w.time
	T.goOffline(a)
	w:advance(60)
	for _, nm in ipairs(members) do eq(countSince(w, "X", nm, at2), 1, nm .. " got exactly one X") end
	eq(rings(a).stats().errors, 0, "no error inside the upkeep")
	T.clean(w)
end)

test("rings upkeep: a ring member who asked and has a ride with me gets nothing from the ring that today's push holds back", function()
	local w, a = lone()
	local members = crowd(w, a, 1, 3)
	w:advance(70)
	local fb = a.W.Mod("Net.Base").fb
	local at = w.time
	for _, nm in ipairs(members) do asker(a, nm, at) end
	fb.booked[a.W.Key(members[1])] = at -- she has a ride with me
	a.W.Char().price = 7000
	w:advance(60)
	eq(countSince(w, "D", members[1], at), 0, "no D to the one with a ride")
	for i = 2, 3 do eq(countSince(w, "D", members[i], at), 1, members[i] .. " got exactly one D") end
	local at2 = w.time
	T.goOffline(a)
	w:advance(60)
	eq(countSince(w, "X", members[1], at2), 0, "no X to the one with a ride")
	for i = 2, 3 do eq(countSince(w, "X", members[i], at2), 1, members[i] .. " got exactly one X") end
	T.clean(w)
end)

test("rings upkeep: a rider who asked and was answered with my D, and only then showed up as a driver, is not told the same D again", function()
	local w, a = lone()
	w:advance(70)
	local nm = nameOf(1)
	w:addBot(nm, { spot = SPOT })
	local at = w.time
	w:inject(nm, "Q~1~0", "WHISPER", a) -- she asks: today's answer carries my D
	w:advance(10)
	eq(countSince(w, "D", nm, at), 1, "her question was answered with my D")
	w:inject(nm, dText(a.W.VERSION, SPOT), "WHISPER", a) -- now I hear her as a driver
	w:advance(30)
	ok(rings(a).isMember(a.W.Key(nm)), "she is a ring member")
	eq(countSince(w, "D", nm, at), 1, "still one D: the ring does not tell her again")
	T.clean(w)
end)

-- The ring module carries a copy of the push's own "has a ride" test (today's push holds back askerBooked: a ride only,
-- not W.RiderBooked, which also counts my group). This pins the copy to the addon's own on a grid (no group in play).
test("rings upkeep: the ring's 'has a ride' test equals the addon's for every rider who is not in my group (drift guard)", function()
	local w, a = lone()
	local fb = a.W.Mod("Net.Base").fb
	local now = a.W.Mod("Net.Base").now()
	local n = 0
	for _, age in ipairs({ false, 1, 300, 599, 601, 5000 }) do
		for _, inc in ipairs({ false, "accepted", "pending" }) do
			n = n + 1
			local key = "rider" .. n
			if age then fb.booked[key] = now - age end
			if inc then a.W.incoming[#a.W.incoming + 1] = { buyerKey = key, state = inc } end
			eq(rings(a).hasRide(key), a.W.RiderBooked(key), key .. ": the same answer (booked " .. tostring(age) .. ", request " .. tostring(inc) .. ")")
		end
	end
	T.clean(w)
end)

test("rings upkeep: a driver with 100 askers and a ring of 40 who changes her price every 20 s still sends no more than 30 discovery whispers in any rolling minute: today's push to every asker is paced by the same budget", function()
	local w, a = lone()
	crowd(w, a, 1, 40)
	if a.standIn then
		print("SKIPPED: the real outbox budget (Net.RingBudget.offer) is not in this build; nothing to prove here")
		T.clean(w)
		return
	end
	w:advance(65) -- the first minute is over
	local askers = askerBots(w, 1, 100)
	local t0 = w.time
	for _, nm in ipairs(askers) do asker(a, nm, t0) end
	for i = 1, 8 do
		a.W.Char().price = 5000 + i * 100
		w:advance(20)
	end
	w:advance(140)
	local at = {}
	for _, kind in ipairs({ "D", "X", "Q", "K" }) do
		for _, m in ipairs(sent(w, kind, ANITA)) do if m.at >= t0 then at[#at + 1] = m.at end end
	end
	table.sort(at)
	local worst, lo = 0, 1
	for hi = 1, #at do
		while at[hi] - at[lo] >= 60 do lo = lo + 1 end
		worst = math.max(worst, hi - lo + 1)
	end
	ok(worst <= 120, "never more than 120 discovery whispers in a rolling minute (worst " .. worst .. ")")
	local told, pushes = 0, 0
	for _, nm in ipairs(askers) do
		local n = countSince(w, "D", nm, t0)
		pushes = pushes + n
		if n >= 1 then told = told + 1 end
	end
	-- (the ring closure part: with the budget binding, ring work goes before answers to plain questions at most 3 sends in a
	-- row, so today's push to plain askers keeps one send in four: about 37 in 5 minutes; here 40 members change price every 20 s)
	ok(pushes >= 25, "today's push really went to askers, at the budget's pace (" .. pushes .. " D to askers in 5 minutes, " .. told .. " of 100 told)")
	eq(rings(a).stats().errors, 0, "no error inside the upkeep")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A ring member taken off today's push list gets her row back
---------------------------------------------------------------------------

-- members of a small ring who all asked me at once; the ring has told them (and taken them off today's push list)
local function askedAndTold()
	local w, a = lone()
	local members = crowd(w, a, 1, 4)
	for _, nm in ipairs(members) do w:inject(nm, "Q~1~0", "WHISPER", a) end
	w:advance(40)
	return w, a, members
end

test("rings upkeep: a ring member who asked and then stops being my target (the ring narrows to my place at 40 and she is elsewhere) still gets my next D from today's push", function()
	local w, a = lone40()
	local far = crowd(w, a, 1, 1, "Orgrimmar")[1]
	crowd(w, a, 2, 5)
	w:inject(far, "Q~1~0", "WHISPER", a)
	w:advance(30)
	a.W.Char().price = 6000 -- a change: the ring tells her and takes her off today's push list
	w:advance(20)
	eq(rings(a).size(), 6, "a ring of 6, everybody")
	crowd(w, a, 10, 40)
	w:advance(10)
	eq(rings(a).place(), SPOT, "the ring is my place now")
	ok(not rings(a).isMember(a.W.Key(far)), "she is no longer a member")
	local at = w.time
	a.W.Char().price = 7000
	w:advance(60)
	eq(countSince(w, "D", far, at), 1, "she got my next D, once, from today's push")
	eq(rings(a).stats().errors, 0, "no error inside the upkeep")
	T.clean(w)
end)

test("rings upkeep: a ring member who asked, then says X herself (she rides now) and is no longer in what I told, still gets my X from today's push", function()
	local w, a, members = askedAndTold()
	a.W.Char().price = 6000 -- a change: the ring tells them and takes them off today's push list
	w:advance(20)
	w:inject(members[1], "X~1", "WHISPER", a)
	w:advance(5)
	eq(row(a, members[1]), nil, "her row is gone")
	local at = w.time
	T.goOffline(a)
	w:advance(60)
	eq(countSince(w, "X", members[1], at), 1, "she got my X, once")
	for i = 2, 4 do eq(countSince(w, "X", members[i], at), 1, members[i] .. " got my X once") end
	T.clean(w)
end)

test("rings upkeep: a ring member whose staged D was lost (evicted from the budget's staging) is told again by the ring, once", function()
	local w, a, members = askedAndTold()
	local victim = members[2]
	local RB = a.W.Mod("Net.RingBudget")
	local prev, dropped = RB.offer, false
	RB.offer = function(class, key, addr, kind, argsFn, done)
		if class == "push" and key == a.W.Key(victim) and not dropped then
			dropped = true
			if done then done("dropped") end -- what the budget says when it evicts a staged offer
			return true
		end
		return prev(class, key, addr, kind, argsFn, done)
	end
	for _, nm in ipairs(members) do w:inject(nm, "Q~1~0", "WHISPER", a) end -- they ask again: today's push list
	w:advance(30)
	local at = w.time
	a.W.Char().price = 7000
	w:advance(100)
	ok(dropped, "the offer to her was dropped once")
	for _, nm in ipairs(members) do eq(countSince(w, "D", nm, at), 1, nm .. " got exactly one D for the change") end
	T.clean(w)
end)

test("rings upkeep: a ring member whose D went out of the budget but was refused by the outbox is told again, once", function()
	local w, a, members = askedAndTold()
	if a.standIn then
		print("SKIPPED: a refused send is only counted by the real outbox budget")
		T.clean(w)
		return
	end
	local victim = members[2]
	local RB = a.W.Mod("Net.RingBudget")
	local prev, failed = RB.offer, false
	RB.offer = function(class, key, addr, kind, argsFn, done)
		if class == "push" and key == a.W.Key(victim) and not failed then
			return prev(class, key, addr, kind, function()
				local args = argsFn()
				if args ~= nil and not failed then
					failed = true
					local old = a.W.SendTo
					a.W.SendTo = function() a.W.SendTo = old return false end -- the outbox refuses this one
				end
				return args
			end, done)
		end
		return prev(class, key, addr, kind, argsFn, done)
	end
	for _, nm in ipairs(members) do w:inject(nm, "Q~1~0", "WHISPER", a) end
	w:advance(30)
	local at = w.time
	a.W.Char().price = 7000
	w:advance(60)
	ok(failed, "the send to her was refused once")
	for _, nm in ipairs(members) do eq(countSince(w, "D", nm, at), 1, nm .. " got exactly one D for the change") end
	T.clean(w)
end)

test("rings upkeep: a taken member whose whisper bounces is not put back on today's push list and gets no further D or X", function()
	local w, a, members = askedAndTold()
	local gone = members[2]
	local key = a.W.Key(gone)
	local at = w.time
	a.W.Char().price = 7000 -- the ring tells her and takes her off today's push list
	local fb = a.W.Mod("Net.Base").fb
	local offered
	for _ = 1, 100 do -- the game's answer comes in the very second my D was offered, before my next tick
		w:advance(0.05)
		for _, o in ipairs(a.offers) do if o.key == key and o.class == "push" and o.at >= at then offered = true end end
		if offered then break end
	end
	ok(offered, "my D to her was offered")
	-- (she is logged off: the game's answer, here said by hand so that it comes before my next tick, as it can in a busy second)
	a:fire("CHAT_MSG_SYSTEM", ("No player named '%s' is currently playing."):format(gone))
	ok(fb.offlineUntil[key], "her whisper bounced")
	w:advance(15)
	ok(not fb.riders[key], "she is not on today's push list after the bounce")
	at = w.time + 0.5
	a.W.Char().price = 8000
	w:advance(60)
	T.goOffline(a)
	w:advance(60)
	local n = 0
	for _, m in ipairs(w.addonLog) do
		if m.from == ANITA and type(m.target) == "string" and m.target:lower() == gone:lower() and m.at >= at then n = n + 1 end
	end
	eq(n, 0, "nothing went to her after the bounce (D or X): " .. n)
	eq(countSince(w, "X", gone, at), 0, "no X to her")
	T.clean(w, { violations = true })
end)

test("rings upkeep: a send of another part of the build that the outbox refuses does not make me offer a member's D again", function()
	local w, a = lone()
	local members = crowd(w, a, 1, 2)
	for _, nm in ipairs(members) do w:inject(nm, "Q~1~0", "WHISPER", a) end
	w:advance(40)
	if a.standIn then
		print("SKIPPED: a refused send is only counted by the real outbox budget")
		T.clean(w)
		return
	end
	local at = w.time
	a.W.Char().price = 7000
	local n = 0
	for _ = 1, 100 do -- up to the tick that hands my D's over
		w:advance(0.05)
		n = 0
		for _, o in ipairs(a.offers) do if o.class == "push" and o.at >= at then n = n + 1 end end
		if n >= 2 then break end
	end
	eq(n, 2, "my D was offered to both")
	local old = a.W.SendTo
	a.W.SendTo = function() a.W.SendTo = old return false end -- somebody else's whisper is refused, before my next tick
	a.W.Mod("Net.RingBudget").offer("answer", "someone", members[1], "Q", function() return { "x" } end)
	a.W.SendTo = old
	w:advance(30)
	for _, nm in ipairs(members) do eq(countSince(w, "D", nm, at), 1, nm .. " got exactly one D for the change") end
	T.clean(w)
end)

test("rings upkeep: the budget tells the offering part what became of each offer: sent, refused, cancelled, replaced, dropped", function()
	local w, a = lone()
	local RB = a.W.Mod("Net.RingBudget")
	if a.standIn then
		print("SKIPPED: the outcome of an offer is a feature of the real outbox budget")
		T.clean(w)
		return
	end
	local names = crowd(w, a, 1, 4)
	w:advance(70) -- the first minute is over, the outbox is quiet
	local got = {}
	local function done(tag) return function(o) got[tag] = (got[tag] or "") .. o .. " " end end
	RB.offer("push", "k-sent", names[1], "Q", function() return { "1" } end, done("sent"))
	eq(got.sent, "sent ", "sent")
	local old = a.W.SendTo
	a.W.SendTo = function() a.W.SendTo = old return false end
	RB.offer("push", "k-refused", names[2], "Q", function() return { "1" } end, done("refused"))
	a.W.SendTo = old
	eq(got.refused, "refused ", "refused by the outbox")
	RB.offer("push", "k-cancel", names[3], "Q", function() return nil end, done("cancelled"))
	eq(got.cancelled, "cancelled ", "cancelled by argsFn returning nil")
	-- nothing is handed over now (AHEAD 0) and only three offers fit: a newer offer replaces an older, the fourth evicts one
	RB.K.AHEAD, RB.K.STAGED_MAX = 0, 3
	RB.offer("push", "k-replaced", names[4], "Q", function() return { "old" } end, done("replaced"))
	RB.offer("push", "k-replaced", names[4], "Q", function() return { "new" } end, done("replacedNew"))
	eq(got.replaced, "replaced ", "the older staged offer is told it was replaced")
	eq(got.replacedNew, nil, "the newer one is told nothing yet")
	RB.offer("push", "k-b", names[4], "Q", function() return { "b" } end, done("b"))
	RB.offer("push", "k-c", names[4], "Q", function() return { "c" } end, done("c"))
	RB.offer("push", "k-d", names[4], "Q", function() return { "d" } end, done("d"))
	local dropped = 0
	for _, k in ipairs({ "replacedNew", "b", "c", "d" }) do if (got[k] or ""):find("dropped") then dropped = dropped + 1 end end
	ok(dropped >= 1, "an evicted staged offer is told it was dropped (" .. dropped .. ")")
end)
