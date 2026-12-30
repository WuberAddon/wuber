-- Tests of the rider's side of the rings build, section B, second file (the first is rings_list_rider_test.lua): the review round
--   (a told row is for the rider's own list and nothing else), the watch, the rider with no place picked (real drivers at several
--   places, several places in one M), and the renewal time.
-- Helpers: tests/lib/rings.lua (R.onLists: both switches on); the scene helpers below are the same as in the first file.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local TESTCHAR = T.TESTCHAR

local SPOT = "Ratchet"

local function alpha(i)
	local s = ""
	repeat
		s = string.char(96 + (i - 1) % 26 + 1) .. s
		i = math.floor((i - 1) / 26)
	until i == 0
	return s
end
local function dname(i) return "Dr" .. alpha(i) .. " Test" end
local function sname(i) return "Se" .. alpha(i) .. " Seen" end

-- A lists-on driver (a full client, as a player would run) at Ratchet on the common channel; her ring takes her own version.
local function lhDriver(w, name, opts)
	opts = opts or {}
	local c = R.driver(w, name, { rewrite = opts.rewrite or R.onLists, spot = opts.spot or SPOT, netOnly = opts.netOnly })
	if c.W.RINGS_ON then c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION end
	return c
end

-- The rider: lists on, cut off from the channel (she hears nobody unless she asks), knowing the named drivers from earlier.
local function listRider(w, known, opts)
	opts = opts or {}
	local r = R.rider(w, opts.name or TESTCHAR, { rewrite = opts.rewrite or R.onLists })
	w:splitChannel(r, "lonely")
	if r.W.RINGS_ON then r.W.Mod("Net.Rings").K.MIN_VER = opts.minVer or r.W.VERSION end
	local stamp = r.env.time()
	for i, name in ipairs(known or {}) do
		r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = stamp - 10 - i, place = SPOT }
	end
	return r
end

local function qsFrom(w, from)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", from, "WHISPER")) do
		local _, _, f = w.clients[1].W.Decode(m.text)
		out[#out + 1] = { to = m.target, at = m.at, fields = f, ask = f and f[5] ~= "" and f[5] or nil }
	end
	return out
end

local function distinctTargets(list)
	local seen, n = {}, 0
	for _, q in ipairs(list) do
		local k = q.to:lower()
		if not seen[k] then seen[k] = true n = n + 1 end
	end
	return n
end

local function listed(r, name) return r.W.drivers[r.W.Key(name)] end

-- a driver (a bot) tells the rider her D by whisper: a full, current one (version, realm, map and place on it)
local function dFrom(w, r, name, price, state, dest, ver)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. (ver or r.W.VERSION) .. "~~~~Stormrage", "WHISPER", r)
end

-- an M from a bot to the rider: what is "f", "c", "s"; rows { name, state, price, age, mark }
local function mFrom(w, r, from, what, rows, place, unknown, invented)
	if not w:player(from) then w:addBot(from, { spot = SPOT }) end
	for _, x in ipairs(rows or {}) do
		if not invented and not w:player(x.name) then w:addBot(x.name, { spot = SPOT }) end
	end
	local fields = r.W.Mod("Net.RingList").buildM(what, place == nil and SPOT or place, rows, unknown)
	w:inject(from, r.W.Encode("M", unpack(fields)), "WHISPER", r)
end

local function row(name, price, state, age)
	return { name = name, state = state or "o", price = price or 6000, age = age or 5, mark = 1 }
end

-- A hand-driven home: the rider wants Ratchet, knows only the named bot, opens her window; the bot answers her first list
-- question with a D of the current version. Returns the world, the rider and the bot's name.
local function handHome(seed, lhName, opts)
	opts = opts or {}
	local w = T.newWorld({ seed = seed })
	local r = listRider(w, { lhName }, opts)
	w:addBot(lhName, { spot = SPOT })
	T.settle(w)
	r.W.Mod("Net.RingRider").want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(4)
	return w, r
end

-- Keeps a hand-driven lighthouse alive: whenever the rider has sent her a list question, she answers with her D.
local function tend(w, r, lh, seconds, withM)
	local seen = #qsFrom(w, r.player.name)
	for _ = 1, seconds do
		w:advance(1)
		local qs = qsFrom(w, r.player.name)
		for i = seen + 1, #qs do
			if qs[i].to:lower() == lh:lower() and qs[i].ask then
				dFrom(w, r, lh)
				if withM then mFrom(w, r, lh, "f", {}) end -- (a new home is a driver who sent an M: an empty f says "served, nothing to send")
			end
		end
		seen = #qs
	end
end

local LH = "Lig Housea"

---------------------------------------------------------------------------
-- Review round: a told row is for the rider's own list and nothing else
---------------------------------------------------------------------------

local function sentTexts(w, from)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == from and e.prefix == "WUBER" then out[#out + 1] = { kind = tostring(e.text):match("^([^~]*)"), text = tostring(e.text), to = e.target, chat = e.chatType } end
	end
	return out
end

test("rings list rider: a told row is tracked or dead: hide the driver, the home dies, unhide: the row is gone, not a day later", function()
	local w, r = handHome(51, LH)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(2)
	ok(listed(r, "Bea Told"), "told")
	r.W.HideDriver(r.W.Key("Bea Told"), true)
	w:advance(2)
	for _ = 1, 230 do w:advance(1) end -- the home never answers again: failure, loss, the 150 s keep time
	r.W.HideDriver(r.W.Key("Bea Told"), false)
	w:advance(2)
	eq(listed(r, "Bea Told"), nil, "unhidden: no told row comes back")
	eq(r.W.hiddenDrivers[r.W.Key("Bea Told")], nil, "and none is kept aside")
	eq(Mod.ttl({ told = true, key = "nobody tracked" }), 0, "a told row nobody tracks has no time to live")
	eq(Mod.ttl({ key = "a first-hand row" }), nil, "a first-hand row is not this module's business")
	T.clean(w)
end)

test("rings list rider: a rider who opens as a driver keeps the told rows for their own time, sends none of them in an M or a K and whispers none of them", function()
	local w = T.newWorld({ seed = 52 })
	local c = lhDriver(w, "Opn Driver")
	c.W.db.seenDrivers[c.W.Key(LH)] = { name = LH, addr = LH, at = c.env.time() - 10, place = SPOT }
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	local Mod = c.W.Mod("Net.RingRider")
	Mod.want(SPOT)
	c.W.UI.Toggle(true)
	w:advance(4)
	dFrom(w, c, LH)
	mFrom(w, c, LH, "f", { row("Bea Told", 6000), row("Cy Told", 7000) })
	w:advance(2)
	eq(#Mod.told(), 2, "two told rows while she is only a rider")
	local mark = #w.addonLog
	T.goOnline(c)
	c.W.UI.Toggle(false) -- (3.0.0: a driver who looks at the list asks as a rider does: tests/v300/driver_sees_list_test.lua)
	w:advance(3)
	eq(#Mod.told(), 2, "open: both are still on her list (3.0.0: nobody vanishes at the press of Open)")
	eq(Mod.home(), nil, "no home")
	mFrom(w, c, LH, "f", { row("Bea Told", 6000), row("Dee Told", 6500) })
	local q0 = Mod.stats().lists.questions.l
	-- a rider asks her for a list and for a second opinion; she is a driver now
	local asker = "Ask Rider"
	w:addBot(asker, { spot = SPOT })
	w:inject(asker, c.W.Encode("Q", "1", "", "", SPOT, "l", ""), "WHISPER", c)
	w:advance(12)
	w:inject(asker, c.W.Encode("Q", "1", "", "", SPOT, "s", ""), "WHISPER", c)
	w:advance(12)
	w:inject(asker, c.W.Encode("Q", "1", "", "", "Orgrimmar", "l", ""), "WHISPER", c)
	w:advance(60)
	for _, m in ipairs(sentTexts(w, c.player.name)) do
		ok(not m.text:find("Told", 1, true), "a message of hers names a told driver: " .. m.text)
		ok(not tostring(m.to):find("Told", 1, true), "a whisper to a told driver: " .. tostring(m.to))
	end
	eq(Mod.stats().lists.questions.l, q0, "no list question once she is a driver")
	eq(#Mod.told(), 2, "a minute and a half later too") eq(listed(c, "Dee Told"), nil, "and no list adds one while she drives")
	w:advance(70)
	eq(#Mod.told(), 0, "nobody has said them again: gone after K.TOLD_KEEP") eq(listed(c, "Bea Told"), nil)
	T.clean(w)
end)

test("rings list rider: the ring files skip a row marked told, whatever put it there", function()
	local w = T.newWorld({ seed = 53 })
	local c = lhDriver(w, "Opn Driver")
	w:splitChannel(c, "copy")
	T.settle(w)
	T.goOnline(c)
	for i = 1, 3 do T.goOnline(lhDriver(w, dname(i), { netOnly = true })) end
	w:advance(30)
	c.W.Mod("Net.RingRider").tick = function() end -- (nothing may clear the row for her: the ring files must not use it)
	local key = c.W.Key("Bea Told")
	w:addBot("Bea Told", { spot = SPOT })
	c.W.drivers[key] = { key = key, name = "Bea Told", addr = "Bea Told", state = "open", price = 6000, dest = SPOT, destWire = SPOT, destOk = true,
		heard = c.env.time(), ver = c.W.VERSION, proto = c.W.PROTO, via = "WHISPER", told = true, toldBy = "x", toldAt = c.env.time(), toldAge = 5 }
	c.W.Mod("Net.Beacons").ExpireDrivers = nil
	w:advance(1)
	for _, m in ipairs(c.W.Mod("Net.Rings").members()) do ok(m.name ~= "Bea Told", "a told row is a member of her ring") end
	local asker = "Ask Rider"
	w:addBot(asker, { spot = SPOT })
	for _, q in ipairs({ { SPOT, "l" }, { "Orgrimmar", "l" }, { SPOT, "s" } }) do
		w:inject(asker, c.W.Encode("Q", "1", "", "", q[1], q[2], ""), "WHISPER", c)
		w:advance(12)
	end
	w:advance(60)
	for _, m in ipairs(sentTexts(w, c.player.name)) do
		ok(not m.text:find("Bea Told", 1, true), "a message of hers names the told row: " .. m.text)
		ok(m.to ~= "Bea Told", "a whisper of hers goes to the told row")
	end
	T.clean(w)
end)

test("rings list rider: hearsay gives no toast: a favourite told is silent and her own D gives exactly one; so a watched place", function()
	local w, r = handHome(54, LH)
	dFrom(w, r, LH)
	r.favToasts, r.hits = 0, 0
	r.W.Listen("FAV_ONLINE", function() r.favToasts = r.favToasts + 1 end)
	r.W.Listen("WATCH_HIT", function() r.hits = r.hits + 1 end)
	r.W.ToggleFav(r.W.Key("Bea Told"))
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(10)
	ok(listed(r, "Bea Told") and listed(r, "Bea Told").told, "told")
	eq(r.favToasts, 0, "no favourite toast from hearsay")
	dFrom(w, r, "Bea Told", 6000)
	w:advance(10)
	eq(r.favToasts, 1, "her own D: exactly one")
	T.clean(w)
	-- a watched place (the home itself is elsewhere)
	local w2, r2 = handHome(55, LH)
	dFrom(w2, r2, LH, 6000, "open", "Orgrimmar")
	r2.hits = 0
	r2.W.Listen("WATCH_HIT", function() r2.hits = r2.hits + 1 end)
	r2.W.ToggleWatch(SPOT)
	mFrom(w2, r2, LH, "f", { row("Cy Told", 6000) })
	w2:advance(10)
	ok(listed(r2, "Cy Told") and listed(r2, "Cy Told").told, "told")
	eq(r2.hits, 0, "no watch toast from hearsay")
	dFrom(w2, r2, "Cy Told", 6000)
	w2:advance(10)
	eq(r2.hits, 1, "her own D: exactly one")
	T.clean(w2)
end)

test("rings list rider: hearsay does not look fresh: heard is the time told minus the age; a bare renewal does not refresh it; a newer row does; via is as for a whisper", function()
	local w, r = handHome(56, LH)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000, "o", 600) })
	w:advance(1)
	local d = listed(r, "Bea Told")
	local told = d.toldAt
	ok(math.abs(d.heard - (told - 600)) <= 1, "heard is told minus 600 s: " .. tostring(d.heard) .. " vs " .. tostring(told - 600))
	eq(d.via, "WHISPER", "via is what a driver heard by whisper has")
	local heard0 = d.heard
	tend(w, r, LH, 115) -- the home answers a renewal (about every 100 s) with her D and no news of Bea
	d = listed(r, "Bea Told")
	ok(d, "still told: the home keeps answering")
	eq(d.heard, heard0, "a bare renewal does not make her fresher")
	mFrom(w, r, LH, "c", { row("Bea Told", 6000, "o", 4) })
	w:advance(1)
	ok(listed(r, "Bea Told").heard >= w.time - 6, "a newer row for her does")
	T.clean(w)
end)

test("rings list rider: the second opinion is asked only of a driver held first-hand at the place; with none she waits for the next renewal and never whispers a told name", function()
	local w, r = handHome(57, LH)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Cy Told", 7000) })
	w:advance(1)
	tend(w, r, LH, 50)
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do ok(q.ask ~= "s", "no second opinion: nobody first-hand to ask") end
	dFrom(w, r, "Sec Opinion", 6200)
	local asked
	for _ = 1, 260 do -- (2.6.5: the renewal comes every 200 s)
		tend(w, r, LH, 1)
		for _, q in ipairs(qsFrom(w, TESTCHAR)) do
			if q.ask == "s" then asked = q.to end
		end
		if asked then break end
	end
	eq(asked, "Sec Opinion", "at the next renewal, the first-hand driver is asked")
	-- (2.6.5: with nobody to ask she checks some of the home's rows by her own plain question, at most four: that is the one whisper a
	-- told name gets; never a second-opinion question, never a list question)
	local checks = 0
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do
		if q.to:find("Told") then
			ok(not q.ask, "a told name got no list or second-opinion question: " .. q.to)
			checks = checks + 1
		end
	end
	ok(checks <= 4, "at most four checks of her own (" .. checks .. ")")
	T.clean(w)
end)

test("rings list rider: the audit can say rehome: the home is left, another is chosen, the old one is not chosen again meanwhile", function()
	local w, r = handHome(58, LH)
	local Mod = r.W.Mod("Net.RingRider")
	local B, C = "Home Beta", "Home Gamma"
	for _, n in ipairs({ B, C }) do
		w:addBot(n, { spot = SPOT })
		r.W.db.seenDrivers[r.W.Key(n)] = { name = n, addr = n, at = r.env.time() - 5, place = SPOT }
	end
	local audits = {}
	r.W.Mod("Net.RingTrust").audit = function(homeKey, secondKey, added, unknown) audits[#audits + 1] = { homeKey, secondKey } return "rehome" end
	dFrom(w, r, "Sec Opinion", 6200)
	-- every driver asked a list question answers with her D and a list
	local lastAsked, homes, firstHome = {}, {}, nil
	local seen = 0
	for _ = 1, 200 do
		w:advance(1)
		local qs = qsFrom(w, TESTCHAR)
		for i = seen + 1, #qs do
			local q = qs[i]
			if q.ask == "l" then
				lastAsked[#lastAsked + 1] = q.to
				dFrom(w, r, q.to)
				mFrom(w, r, q.to, "f", { row("Bea Told", 6000) })
			elseif q.ask == "s" then
				mFrom(w, r, q.to, "s", {}, SPOT, {})
			end
		end
		seen = #qs
		local h = Mod.home()
		if h and h ~= homes[#homes] then homes[#homes + 1] = h end
	end
	ok(#audits >= 1, "the audit was asked")
	ok(#homes >= 2, "after rehome another home was chosen (" .. #homes .. " homes)")
	eq(Mod.stats().lists.rehomed >= 1, true, "rehomed counted")
	-- a name listed twice in the order of questions is only allowed if 300 s passed: the run is 200 s
	local count = {}
	for _, n in ipairs(lastAsked) do count[n:lower()] = (count[n:lower()] or 0) + 1 end
	for n, c in pairs(count) do ok(c <= 1 or n == lastAsked[#lastAsked]:lower(), "a driver the audit sent away is asked again inside 300 s: " .. n .. " x" .. c) end
	T.clean(w)
end)

test("rings list rider: a told row is not 'a driver is listed': with only told rows in the list a silent round still counts as a failure", function()
	local w, r = handHome(59, LH)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(2)
	-- her own row goes (the driver was removed from the list); the told row stays
	r.W.drivers[r.W.Key(LH)] = nil
	w:advance(2)
	local d = listed(r, "Bea Told")
	ok(d and d.told, "only a told row is left")
	eq(listed(r, LH), nil, "no first-hand row")
	r.W.UI.Toggle(false) -- (a closed window: no home, the rounds ask as in section A)
	w:advance(3)
	Mod.reset()
	local fb = r.W.Mod("Net.Base").fb
	for k in pairs(fb.qSent) do fb.qSent[k] = nil end
	for k in pairs(fb.qAt) do fb.qAt[k] = nil end
	local went = r.W.WhisperRound("full", false)
	w:advance(20)
	ok(went > 0, "a round went (" .. tostring(went) .. ")")
	ok(listed(r, "Bea Told"), "the told row is still listed")
	eq(Mod.stats().fails, 1, "the silent round is a failure although a told row is listed")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The watch: hearsay is not "an open driver is already there"
---------------------------------------------------------------------------

test("rings list rider: a watched place with a told open row there: another driver's own D still rings the watch, once", function()
	local w, r = handHome(61, LH)
	dFrom(w, r, LH, 6000, "open", "Orgrimmar")
	r.hits = 0
	r.W.Listen("WATCH_HIT", function() r.hits = r.hits + 1 end)
	r.W.ToggleWatch(SPOT)
	mFrom(w, r, LH, "f", { row("Cy Told", 6000) })
	w:advance(10)
	ok(listed(r, "Cy Told") and listed(r, "Cy Told").told, "the open row at the watched place is told")
	eq(r.hits, 0, "hearsay rings nothing")
	dFrom(w, r, "Bea Real", 6000)
	w:advance(10)
	eq(r.hits, 1, "another driver's own D at the place: the watch rings once")
	T.clean(w)
end)

-- Drift guard: the watch toast for a driver's own D, with one other driver held first-hand beforehand, is the same with the
-- switch off (today's loop in Net.Favourites) and on (Net.RingRider.hasOpenAt), for each condition of that loop.
local WATCH_CASES = {
	{ name = "an open driver at the place within the cap", dest = SPOT, state = "open", price = 6000, hits = 0 },
	{ name = "a busy driver at the place", dest = SPOT, state = "busy", price = 6000, hits = 1 },
	{ name = "a paused driver at the place", dest = SPOT, state = "paused", price = 6000, hits = 1 },
	{ name = "an open driver somewhere else", dest = "Orgrimmar", state = "open", price = 6000, hits = 1 },
	{ name = "an open driver at the place above the cap", dest = SPOT, state = "open", price = 150000, hits = 1 },
	{ name = "an open driver at the place, hidden", dest = SPOT, state = "open", price = 6000, hidden = true, hits = 1 },
}

local function watchScene(case, rewrite)
	local w = T.newWorld({ seed = 62 })
	local r = R.rider(w, TESTCHAR, { rewrite = rewrite })
	T.settle(w)
	r.hits = 0
	r.W.Listen("WATCH_HIT", function() r.hits = r.hits + 1 end)
	r.W.ToggleWatch(SPOT)
	dFrom(w, r, "Other Driver", case.price, case.state, case.dest)
	if case.hidden then r.W.HideDriver(r.W.Key("Other Driver"), true) end
	w:advance(6)
	r.hits = 0
	dFrom(w, r, "Bea Real", 6000)
	w:advance(7)
	local hits = r.hits
	T.clean(w)
	return hits
end

test("rings list rider: the watch's 'open driver already there' is the same with the switch on as with it off, for each condition of today's loop", function()
	for _, case in ipairs(WATCH_CASES) do
		local off, on = watchScene(case, R.off), watchScene(case, R.on)
		eq(off, case.hits, "switch off, " .. case.name)
		eq(on, off, "switch on gives today's answer, " .. case.name)
	end
end)

---------------------------------------------------------------------------
-- No place picked: she still has a home, and asks for everything (field 4 empty)
---------------------------------------------------------------------------

-- Six real lists-on drivers at three places (two each), the rider with no place picked knows one of them.
local SIXSPOTS = { SPOT, SPOT, "Orgrimmar", "Orgrimmar", "Stormwind", "Stormwind" }
local function sixScene(seed)
	local w = T.newWorld({ seed = seed })
	local ds = {}
	for i = 1, 6 do ds[i] = lhDriver(w, dname(i), { netOnly = true, spot = SIXSPOTS[i] }) end
	T.settle(w)
	for i = 1, 6 do T.goOnline(ds[i], { price = 6000 + i * 100 }) end
	w:advance(20) -- the drivers hear each other: a ring
	local r = listRider(w, { dname(1) })
	r.W.UI.Toggle(true)
	return w, r, ds
end

test("rings list rider: no place picked, six lists-on drivers at three places, she knows one: within 90 s she lists all six with the right destination each, having whispered at most two drivers", function()
	local w, r, ds = sixScene(71)
	local Mod = r.W.Mod("Net.RingRider")
	w:advance(90)
	eq(Mod.home() ~= nil, true, "she has a home without a place")
	local qs = qsFrom(w, TESTCHAR)
	local lq
	for _, q in ipairs(qs) do if q.ask == "l" then lq = q end end
	ok(lq, "a list question went out")
	eq(lq.fields[4], "", "field 4 is empty: everything") eq(lq.fields[5], "l", "field 5 is l")
	local told = 0
	for i = 1, 6 do
		local d = listed(r, dname(i))
		ok(d, dname(i) .. " is listed")
		if d then
			eq(d.dest, SIXSPOTS[i], dname(i) .. " is listed at her destination")
			if d.told then told = told + 1 end
		end
	end
	-- (2.6.5: with no second driver she knows, she checks at most four of the home's rows herself by a plain question; those answer with
	-- their own D and are first-hand, the rest stay told)
	local asked, plain = {}, {}
	for _, q in ipairs(qs) do
		if q.ask then asked[#asked + 1] = q else plain[#plain + 1] = q end
	end
	ok(told >= 1, "some of the others came by lists and stay told (" .. told .. " told rows)")
	ok(distinctTargets(asked) <= 2, "at most two drivers were asked a list question (" .. distinctTargets(asked) .. ")")
	ok(distinctTargets(plain) <= 4, "and at most four names were checked by her own question (" .. distinctTargets(plain) .. ")")
	T.clean(w)
end)

test("rings list rider: picking a place while she has an everything home keeps the home and sends no new home search; going back to no place asks the same home again at once with field 4 empty", function()
	local w, r = sixScene(72)
	local Mod = r.W.Mod("Net.RingRider")
	w:advance(30)
	local home = Mod.home()
	ok(home, "home")
	local homes0, q0 = Mod.stats().lists.homes, Mod.stats().lists.questions.l
	r.W.UI.SetSearch("Orgrimmar")
	w:advance(40)
	eq(Mod.home(), home, "a picked place does not change the home")
	eq(Mod.stats().lists.homes, homes0, "no new home was found")
	ok(listed(r, dname(3)) and listed(r, dname(5)), "the rows of every place stay")
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do
		if q.ask == "l" then eq(q.fields[4], "", "every list question of hers asks for everything") end
	end
	-- from a place to none, with a home made for a place (hand-built)
	local w2, r2 = handHome(73, LH)
	local Mod2 = r2.W.Mod("Net.RingRider")
	dFrom(w2, r2, LH)
	mFrom(w2, r2, LH, "f", { row("Bea Told", 6000) })
	w2:advance(2)
	eq(Mod2.home(), r2.W.Key(LH), "a home for Ratchet")
	local before = #qsFrom(w2, TESTCHAR)
	Mod2.want(nil)
	w2:advance(3)
	local qs = qsFrom(w2, TESTCHAR)
	local again
	for i = before + 1, #qs do if qs[i].ask == "l" then again = qs[i] end end
	ok(again, "the same home was asked again at once")
	eq(again.to, LH, "the same driver") eq(again.fields[4], "", "with field 4 empty")
	eq(Mod2.home(), r2.W.Key(LH), "still her home")
	T.clean(w) T.clean(w2)
end)

-- (hand-built) a row from an M with an empty f3
test("rings list rider: a row from an M with an empty f3 is shown as an ordinary driver with no set destination", function()
	local w, r = handHome(74, LH)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) }, "")
	w:advance(2)
	local d = listed(r, "Bea Told")
	ok(d and d.told, "told")
	-- the control: a driver whose own D has no destination and no map
	local w2 = T.newWorld({ seed = 74 })
	local c = listRider(w2, {})
	T.settle(w2)
	w2:addBot("Bea Told", { spot = SPOT })
	w2:inject("Bea Told", "D~1~~~~~6000~~open~1~0~~" .. c.W.VERSION, "WHISPER", c)
	w2:advance(2)
	local f = listed(c, "Bea Told")
	ok(f, "the control driver is listed")
	eq(d.dest, f.dest, "same dest") eq(d.destWire, f.destWire, "same destWire") eq(d.destOk, f.destOk, "same destOk")
	ok(d.dest ~= SPOT, "not the place she asked for")
	T.clean(w) T.clean(w2)
end)

test("rings list rider: one hand-built M with three places and an empty one: every told row has its own place; the empty one has no set destination", function()
	local w, r = handHome(81, LH)
	dFrom(w, r, LH)
	if not w:player("Bea Told") then w:addBot("Bea Told", { spot = SPOT }) end
	for _, n in ipairs({ "Cy Told", "Di Told", "Ed Told", "Fay Told" }) do if not w:player(n) then w:addBot(n, { spot = SPOT }) end end
	local function prow(name, place) local x = row(name, 6000) x.place = place return x end
	local fields = r.W.Mod("Net.RingList").buildM("f", { prow("Bea Told", SPOT), prow("Cy Told", "Orgrimmar"), prow("Di Told", "Stormwind"),
		prow("Ed Told", ""), prow("Fay Told", "Orgrimmar") }, nil, nil)
	w:inject(LH, r.W.Encode("M", unpack(fields)), "WHISPER", r)
	w:advance(2)
	eq(listed(r, "Bea Told").dest, SPOT, "first place") eq(listed(r, "Cy Told").dest, "Orgrimmar", "second place")
	eq(listed(r, "Di Told").dest, "Stormwind", "third place") eq(listed(r, "Fay Told").dest, "Orgrimmar", "a second row at the second place")
	local e = listed(r, "Ed Told")
	ok(e and e.told, "the row with the empty place is told")
	ok(e.dest ~= SPOT and e.dest ~= "Orgrimmar" and e.dest ~= "Stormwind", "and has no set destination (" .. tostring(e.dest) .. ")")
	T.clean(w)
end)

test("rings list rider: the list question is renewed about every 200 s, not every 100 (2.6.5)", function()
	local w, r = handHome(82, LH)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	local function lq() local n = 0 for _, q in ipairs(qsFrom(w, TESTCHAR)) do if q.ask == "l" then n = n + 1 end end return n end
	local first = lq()
	tend(w, r, LH, 170)
	eq(lq(), first, "no renewal in the first 170 s")
	tend(w, r, LH, 60)
	eq(lq(), first + 1, "one renewal by 230 s")
	T.clean(w)
end)

test("rings list rider: a driver she holds moves from one place to another at the home: her row shows the new place after the next push or renewal", function()
	local w, r = handHome(83, LH)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Cy Told", 6100) }, SPOT)
	w:advance(2)
	eq(listed(r, "Bea Told").dest, SPOT, "told at Ratchet")
	local d0 = listed(r, "Bea Told")
	-- the home's push: Bea is now at Orgrimmar
	mFrom(w, r, LH, "c", { row("Bea Told", 6000) }, "Orgrimmar")
	w:advance(2)
	local d = listed(r, "Bea Told")
	ok(d and d.told, "still a told row")
	eq(d.dest, "Orgrimmar", "now at Orgrimmar")
	eq(d.destWire, "Orgrimmar", "and her wire place")
	eq(listed(r, "Cy Told").dest, SPOT, "the other row is where it was")
	-- a first-hand row is not moved by hearsay
	dFrom(w, r, "Dee Real", 6000, "open", SPOT)
	mFrom(w, r, LH, "c", { row("Dee Real", 6000) }, "Orgrimmar")
	w:advance(2)
	eq(listed(r, "Dee Real").dest, SPOT, "her own D stands")
	T.clean(w)
end)

-- She dropped a told row herself (the home was left and the row timed out) and comes back to the same home while the driver's
-- record still says she was told: she gets the row again, because the first question to a home never has a full field of
-- codes (a full field makes the driver trust its own record).
test("rings list rider: she returns to the same home after her told rows timed out: the rows come again", function()
	local w = T.newWorld({ seed = 91 })
	local ds = {}
	for i = 1, 9 do ds[i] = lhDriver(w, dname(i), { netOnly = true }) end -- (nine: her own checks take at most four rows, so some stay told)
	T.settle(w)
	for i = 1, 9 do T.goOnline(ds[i], { price = 6000 + i * 100 }) end
	w:advance(20)
	local r = listRider(w, { dname(1) })
	local Mod = r.W.Mod("Net.RingRider")
	Mod.want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(60) -- (her own checks of the home's rows are done by then: a checked row is first-hand and does not time out)
	local told = {}
	for i = 2, 9 do if listed(r, dname(i)) and listed(r, dname(i)).told then told[#told + 1] = dname(i) end end
	ok(#told >= 1, "some rows are told by the home, the rest she checked herself (" .. #told .. ")")
	local homes = Mod.stats().lists.homes
	r.W.UI.Toggle(false) -- she closes the window: no home, the rows are kept 150 s and then dropped
	w:advance(165)
	for _, n in ipairs(told) do eq(listed(r, n), nil, n .. " timed out") end
	r.W.UI.Toggle(true)
	w:advance(20)
	for _, n in ipairs(told) do ok(listed(r, n) and listed(r, n).told, n .. " is told again by the same home") end
	T.clean(w)
end)

test("rings list rider: the first question to a home never has a full field of codes (at most 29), so the driver sends what she dropped", function()
	local w, r = handHome(92, LH)
	for i = 1, 36 do dFrom(w, r, sname(i), 6000 + i, "open", SPOT) end
	local Mod = r.W.Mod("Net.RingRider")
	Mod.want(nil)
	Mod.want(SPOT)
	-- a new home: forget this one and ask again
	local lh2 = "Lig Houseb"
	w:addBot(lh2, { spot = SPOT })
	r.W.db.seenDrivers[r.W.Key(lh2)] = { name = lh2, addr = lh2, at = r.env.time() - 5, place = SPOT }
	Mod.want("Orgrimmar")
	w:advance(2)
	Mod.want(SPOT)
	w:advance(5)
	local lq
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do if q.ask == "l" then lq = q end end
	ok(lq, "a list question went out")
	ok(#lq.fields[6] > 0 and #lq.fields[6] <= 58, "at most 29 codes (" .. #lq.fields[6] / 2 .. ")")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A told row is for the rider's own list and nothing else: the readers of the driver table that act
---------------------------------------------------------------------------

test("rings list rider: a told open row at her bounty's place does not end the bounty; the driver's own beacon does, as today", function()
	local w, r = handHome(101, LH)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	local fired = {}
	r.W.Listen("BOUNTY", function(kind, b, why) fired[#fired + 1] = tostring(kind) .. ":" .. tostring(why) end)
	eq(r.W.Bounty.Pin("Orgrimmar", 6000), true, "pinned at Orgrimmar")
	w:advance(2)
	local function cancels()
		local n = 0
		for _, e in ipairs(T.msgs(w, "W", TESTCHAR, "CHANNEL")) do
			local _, _, f = r.W.Decode(e.text)
			if f and tostring(f[2]) == "0" then n = n + 1 end
		end
		return n
	end
	local before = cancels()
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) }, "Orgrimmar")
	w:advance(4)
	ok(listed(r, "Bea Told") and listed(r, "Bea Told").told, "a told open row at Orgrimmar")
	ok(r.W.Bounty.Mine() ~= nil, "the bounty stands")
	ok(r.W.db.bounty ~= nil, "and is still saved")
	eq(cancels(), before, "no cancel was sent")
	for _, f in ipairs(fired) do ok(not f:find("served", 1, true), "no 'served' event on hearsay: " .. f) end
	dFrom(w, r, "Dee Real", 6000, "open", "Orgrimmar")
	w:advance(4)
	eq(r.W.Bounty.Mine(), nil, "the driver's own beacon ends it")
	T.clean(w)
end)

test("rings list rider: the booking plan for a place never takes a told row", function()
	local w, r = handHome(102, LH)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) }, "Orgrimmar")
	w:advance(3)
	ok(listed(r, "Bea Told") and listed(r, "Bea Told").told, "told at Orgrimmar")
	eq(r.W.Booking.Plan("Orgrimmar").count, 0, "no plan from hearsay alone")
	dFrom(w, r, "Dee Real", 6000, "open", "Orgrimmar")
	w:advance(2)
	local plan = r.W.Booking.Plan("Orgrimmar")
	eq(plan.count, 1, "her own D makes one")
	eq(plan.drivers[1].name, "Dee Real", "and it is the driver who spoke")
	T.clean(w)
end)

test("rings list rider: the API for other addons does not give out a told row", function()
	local w, r = handHome(103, LH)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(3)
	ok(listed(r, "Bea Told").told, "told")
	local names = {}
	for _, d in ipairs(r.env.WuberAPI.Drivers()) do names[d.name] = true end
	ok(names[LH], "the driver who spoke is given out")
	ok(not names["Bea Told"], "the told one is not")
	T.clean(w)
end)

test("rings list rider: told rows do not count as 'by whisper' in the network health numbers", function()
	local w, r = handHome(104, LH)
	dFrom(w, r, LH)
	w:advance(2)
	local one = r.W.net.byWhisper
	ok(one >= 1, "the driver who whispered is counted (" .. tostring(one) .. ")")
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Cy Told", 6100) })
	w:advance(8)
	ok(listed(r, "Bea Told").told, "told")
	eq(r.W.net.byWhisper, one, "the same number with two told rows listed")
	T.clean(w)
end)

test("rings list rider: the whisper rounds never ask a told name that she has not seen herself; a favourite is still asked", function()
	local w, r = handHome(105, LH)
	dFrom(w, r, LH)
	w:addBot("Fav Told", { spot = SPOT })
	r.W.ToggleFav(r.W.Key("Fav Told"))
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Fav Told", 6100) })
	w:advance(3)
	r.W.UI.Toggle(false)
	w:advance(3)
	local before = #qsFrom(w, TESTCHAR)
	r.W.WhisperRound("full", true)
	w:advance(30)
	local qs = qsFrom(w, TESTCHAR)
	local askedBea, askedFav = false, false
	for i = before + 1, #qs do
		if qs[i].to == "Bea Told" then askedBea = true end
		if qs[i].to == "Fav Told" then askedFav = true end
	end
	ok(not askedBea, "a round did not whisper a told name")
	ok(askedFav, "but a favourite is asked, as today")
	T.clean(w)
end)

test("rings list rider: a place this client cannot validate is kept as received: the codes use it and a renewal does not send the row again", function()
	local w, r = handHome(106, LH)
	local Mod = r.W.Mod("Net.RingRider")
	local codec = r.W.Mod("Net.RingList")
	local ODD = "Zzyzx Roadhouse"
	Mod.want("") -- (everything: the rows come from any place)
	dFrom(w, r, LH)
	w:advance(2)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) }, ODD)
	local seen = #qsFrom(w, TESTCHAR) -- (she is home with this M: the question for everything goes at once)
	w:advance(2)
	local d = listed(r, "Bea Told")
	ok(d and d.told, "told")
	eq(d.toldPlace, ODD, "her place as received")
	-- the next question: her field 6 holds the code of the row with the place as the home wrote it
	local renew
	for _ = 1, 130 do
		tend(w, r, LH, 1)
		local qs = qsFrom(w, TESTCHAR)
		for i = seen + 1, #qs do if qs[i].ask == "l" then renew = qs[i] end end
		seen = #qs
		if renew then break end
	end
	ok(renew, "a renewal went out")
	local want = codec.code(r.W.Key("Bea Told"), "open", 6000, ODD)
	ok(renew.fields[6]:find(want, 1, true), "the code of the row with its own place is in the field (" .. want .. " in " .. tostring(renew.fields[6]) .. ")")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The window-opening burst of the 2.6.3 addon, with lists on; a told row's life; the driver's own advert
---------------------------------------------------------------------------

local function addSeen(w, r, n)
	local stamp = r.env.time()
	for i = 1, n do
		w:addBot(sname(i), { spot = SPOT })
		r.W.db.seenDrivers[r.W.Key(sname(i))] = { name = sname(i), addr = sname(i), at = stamp - 10 - i, place = SPOT }
	end
end

local function clearQs(r)
	local fb = r.W.Mod("Net.Base").fb
	for k in pairs(fb.qAt) do fb.qAt[k] = nil end
	for k in pairs(fb.qSent) do fb.qSent[k] = nil end
end

test("rings list rider: the window opening, lists on: closing the window ends the home; at the next opening her last home is asked first and, as she answers, the burst does not go", function()
	local w, r = handHome(111, LH)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(2)
	eq(Mod.home(), r.W.Key(LH), "she has a home with the window open")
	addSeen(w, r, 20)
	r.W.UI.Toggle(false)
	tend(w, r, LH, 130)
	eq(Mod.home(), nil, "a closed window ends the home: nothing is renewed")
	clearQs(r)
	local before = #qsFrom(w, TESTCHAR)
	r.W.UI.Toggle(true)
	tend(w, r, LH, 30, true)
	local asked = {}
	local qs = qsFrom(w, TESTCHAR)
	for i = before + 1, #qs do asked[qs[i].to] = true end
	-- (changed by the ring closure part: it was "every known driver is asked in the burst")
	ok(asked[LH], "her last home is asked")
	for i = 1, 20 do ok(not asked[sname(i)], sname(i) .. " is not asked: the home answered, so the burst never went") end
	eq(Mod.home(), r.W.Key(LH), "and the home is found again")
	T.clean(w)
end)

test("rings list rider: the window opening WITHOUT a home (nobody ring-capable): the burst asks every known driver, as the addon builds it", function()
	local w = T.newWorld({ seed = 112 })
	local r = listRider(w, {})
	addSeen(w, r, 20)
	T.settle(w, 40)
	clearQs(r)
	local before = #qsFrom(w, TESTCHAR)
	r.W.UI.Toggle(true)
	w:advance(30)
	local asked, n = {}, 0
	local qs = qsFrom(w, TESTCHAR)
	for i = before + 1, #qs do
		if not asked[qs[i].to] then asked[qs[i].to] = true n = n + 1 end
	end
	ok(n >= 20, "all twenty asked within 30 s of the window opening (" .. n .. ")")
	T.clean(w)
end)

test("rings list rider: with the lists switch off at run time a told row has a life of 0 (it cannot linger a day)", function()
	local w, r = handHome(113, LH)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(3)
	local d = listed(r, "Bea Told")
	ok(d and d.told, "told")
	ok(Mod.ttl(d) > 0, "tracked: it lives by the rider's rules")
	r.W.RINGS_LISTS_ON = false
	eq(Mod.ttl(d), 0, "lists off: no life")
	r.W.RINGS_LISTS_ON = true
	T.clean(w)
end)

test("rings list rider: a driver's own advert heard in chat replaces the told row: she is asked and answers with her own D", function()
	local w, r = handHome(114, LH)
	dFrom(w, r, LH)
	w:addBot("Bea Told", { spot = SPOT })
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(3)
	ok(listed(r, "Bea Told") and listed(r, "Bea Told").told, "told")
	local before = #qsFrom(w, TESTCHAR)
	r.W.HeardChatLine("[Wuber] Ratchet 60s", "Bea Told", "Trade - City", "Trade")
	ok(not listed(r, "Bea Told"), "the hearsay row is gone")
	w:advance(8)
	local asked = false
	local qs = qsFrom(w, TESTCHAR)
	for i = before + 1, #qs do if qs[i].to == "Bea Told" then asked = true end end
	ok(asked, "the name from the advert is asked (confirmed), as for any driver not listed")
	T.clean(w)
end)
