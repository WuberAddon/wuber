-- Tests of the rider's side of the rings build, section B (Net.RingRider with both switches on): one lighthouse for the
-- wanted place, the list kept by a renewal each minute, a second opinion from another driver, and the rows she is told.
--   Scenes with real clients: five lists-on drivers at one place of whom the rider knows one; booking a told row with full
--   clients (the real rider window); nothing new on screen.
--   Scenes driven by hand (a bot is the lighthouse, world:inject gives her D and M): a told row looks like any other row, is
--   replaced by the driver's own D, goes with the home's g; the home dies; a lying home and the second opinion; an older
--   version as home; no ring-capable driver; a closed window; favourites still asked; the whisper count with 40 seen names.
-- Helpers: tests/lib/rings.lua (R.onLists: both switches on).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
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

-- a driver (a bot) tells the rider her D by whisper: a full, current one (version, realm, map and place on it; seats 0
-- unless given)
local function dFrom(w, r, name, price, state, dest, ver, seats)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~" .. (seats or 0) .. "~~" .. (ver or r.W.VERSION) .. "~~~~Stormrage", "WHISPER", r)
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
local function tend(w, r, lh, seconds)
	local seen = #qsFrom(w, r.player.name)
	for _ = 1, seconds do
		w:advance(1)
		local qs = qsFrom(w, r.player.name)
		for i = seen + 1, #qs do
			if qs[i].to:lower() == lh:lower() and qs[i].ask then dFrom(w, r, lh) end
		end
		seen = #qs
	end
end

---------------------------------------------------------------------------
-- The scene: five drivers at one place, the rider knows ONE
---------------------------------------------------------------------------

test("rings list rider: five lists-on drivers at one place, she knows one: within 60 s she lists all five, having asked at most two", function()
	local w = T.newWorld({ seed = 5 })
	local ds = {}
	for i = 1, 5 do ds[i] = lhDriver(w, dname(i), { netOnly = true }) end
	T.settle(w)
	for i = 1, 5 do T.goOnline(ds[i], { price = 6000 + i * 100 }) end
	w:advance(20) -- the drivers hear each other: a ring
	local r = listRider(w, { dname(1) })
	local Mod = r.W.Mod("Net.RingRider")
	Mod.want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(60)
	for i = 1, 5 do ok(listed(r, dname(i)), dname(i) .. " is listed") end
	local qs = qsFrom(w, TESTCHAR)
	-- (2.6.5: with no second driver she knows, she checks a few of the home's rows by her own plain question: at most four, once)
	local asked, plain = {}, {}
	for _, q in ipairs(qs) do
		if q.ask then asked[#asked + 1] = q else plain[#plain + 1] = q end
	end
	ok(distinctTargets(asked) <= 2, "list questions went to at most two drivers (home and second opinion), not five: " .. distinctTargets(asked))
	ok(distinctTargets(plain) <= 4, "her own checks went to at most four names: " .. distinctTargets(plain))
	eq(Mod.home(), r.W.Key(dname(1)), "her home is the one she knew")
	local told = Mod.told()
	-- (2.6.5: a row she checked herself answers with the driver's own D and is first-hand now; every other row is still told)
	local viaList = #told
	for i = 2, 5 do
		local d = listed(r, dname(i))
		local checked = false
		for _, q in ipairs(plain) do
			if q.to:lower() == dname(i):lower() then checked = true end
		end
		if d and not d.told then ok(checked, dname(i) .. " is first-hand only because she checked her herself") end
	end
	ok(viaList + #plain >= 3, "the rows of the others came by the list: told or checked (" .. #told .. " told, " .. #plain .. " checks)")
	local st = Mod.stats().lists
	ok(st.questions.l >= 1 and st.lists.f >= 1, "one list question, one first list")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Told rows, by hand
---------------------------------------------------------------------------

local LH = "Lig Housea"

test("rings list rider: a told row has the fields of a first-hand row, and every sort of the driver list puts it below the open ones heard first-hand", function()
	local w, r = handHome(11, LH)
	dFrom(w, r, LH)
	w:advance(1)
	dFrom(w, r, "Ann Firsthand", 6500, "open", SPOT)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Cy Told", 7000, "b"), row("Di Told", 8000, "p") })
	w:advance(3)
	local told, first = listed(r, "Bea Told"), listed(r, "Ann Firsthand")
	ok(told and first, "both rows are listed")
	ok(told.told == true and told.toldBy == r.W.Key(LH) and told.toldAt and told.toldAge == 5, "the internal marks")
	ok(not first.told, "a first-hand row has none")
	local internal = { told = true, toldBy = true, toldAt = true, toldAge = true, toldPlace = true, whisperAt = true, via = true }
	local lacks = {}
	for k, v in pairs(first) do
		if not internal[k] then
			if told[k] == nil then lacks[#lacks + 1] = k else eq(type(told[k]), type(v), "and of the same type: " .. k) end
		end
	end
	table.sort(lacks)
	-- what a told row truly lacks (a map pin, a flight, a version, a realm; 4.2.1, says: the number of the server, which only the driver's own message
	-- names): nothing else
	eq(table.concat(lacks, ","), "mapID,realm,says,seats,team,ver,x,y", "the fields a told row lacks next to a full, current driver (seats and crew: unknown, never 0 or 1)")
	for k in pairs(told) do
		if not internal[k] then ok(first[k] ~= nil, "no field only a told row has: " .. k) end
	end
	eq(told.dest, SPOT, "its place is the M's place") eq(told.state, "open", "state") eq(told.price, 6000, "price")
	eq(listed(r, "Cy Told").state, "busy", "busy") eq(listed(r, "Di Told").state, "paused", "paused")
	-- the same drivers all first-hand, in a control rider: the told ones among them keep that order, and (2.9.6) stand below the
	-- open drivers heard first-hand
	local w2 = T.newWorld({ seed = 11 })
	local c = listRider(w2, {})
	T.settle(w2)
	for _, e in ipairs({ { LH, 6000 }, { "Ann Firsthand", 6500 }, { "Bea Told", 6000 }, { "Cy Told", 7000, "busy" }, { "Di Told", 8000, "paused" } }) do
		dFrom(w2, c, e[1], e[2], e[3], SPOT)
	end
	w2:advance(2)
	local function names(rider, order, which)
		local out = {}
		for _, d in ipairs(rider.W.DriverList.Sorted(order)) do
			if which == nil or (d.name:find("Told$") ~= nil) == (which == "told") then out[#out + 1] = d.name end
		end
		return table.concat(out, ",")
	end
	for _, order in ipairs({ "price", "ready", "best" }) do
		eq(names(r, order, "told"), names(c, order, "told"), "the told rows' order '" .. order .. "' among themselves is as with every driver first-hand")
		eq(names(r, order, "own"), names(c, order, "own"), "and so is that of the ones heard first-hand")
		eq(names(r, order), names(c, order, "own") .. "," .. names(c, order, "told"), "'" .. order .. "': the open drivers heard first-hand, then the told ones")
	end
	T.clean(w) T.clean(w2)
end)

-- (2.7.2, seen live) a told row does not know the driver's seats: it must never read as "Group full", nor be left out of
-- "Open now" (DriverList.FreeOnly); her own D, when it comes, gives the real seats.
local function shownWith(f, word, out)
	out = out or {}
	for _, rg in ipairs({ f:GetRegions() }) do
		local s = rg.GetText and rg:GetText()
		if type(s) == "string" and s:find(word, 1, true) and (not rg.IsVisible or rg:IsVisible()) then out[#out + 1] = s end
	end
	for _, ch in ipairs({ f:GetChildren() }) do shownWith(ch, word, out) end
	return out
end

test("rings list rider: a told row's seats are unknown: no Group full, it passes FreeOnly, and her own D gives the real seats", function()
	local w, r = handHome(13, LH)
	dFrom(w, r, LH, nil, nil, nil, nil, 4) -- (the home has room: only a told row could say Group full)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(2)
	local d = listed(r, "Bea Told")
	ok(d and d.told, "a told row")
	eq(d and d.seats, nil, "its seats are unknown, not 0")
	ok(r.W.DriverList.FreeOnly(d), "an open told row with nobody waiting is free to take a rider")
	r.W.UI.Show("home")
	if r.W.UI.RefreshNow then r.W.UI.RefreshNow() end
	w:advance(2)
	ok(#shownWith(r.env.UIParent, "Bea Told") > 0, "control: her row is on screen")
	eq(table.concat(shownWith(r.env.UIParent, "roup full"), " | "), "", "nothing on screen says Group full")
	-- her own D with 4 seats, then one with none: the real seats
	dFrom(w, r, "Bea Told", 6000, "open", SPOT, nil, 4)
	w:advance(1)
	d = listed(r, "Bea Told")
	ok(d and not d.told, "first-hand now") eq(d and d.seats, 4, "her own seats")
	dFrom(w, r, "Bea Told", 6000, "open", SPOT, nil, 0)
	w:advance(1)
	d = listed(r, "Bea Told")
	eq(d and d.seats, 0, "a full group, said by the driver herself")
	ok(not r.W.DriverList.FreeOnly(d), "and that one is not free")
	T.clean(w)
end)

-- (2.7.3 hunt) a told row does not know the driver's crew either: no "Bring 2 clickers" (or "Crew ready") from hearsay;
-- her own D gives the real crew.
test("rings list rider: a told row's crew is unknown: no helpers line on her row or in About, and her own D gives the crew", function()
	local w, r = handHome(14, LH)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(2)
	local key = r.W.Key("Bea Told")
	local d = listed(r, "Bea Told")
	ok(d and d.told, "a told row")
	eq(d and d.team, nil, "its crew is unknown, not 1 (a Warlock alone)")
	local v = r.W.UI.Driver(key)
	eq(v and v.team, nil, "the screens' view keeps it unknown")
	local about = table.concat(r.W.Mod("UI.Rider.Confirm").aboutLines(v), " | ")
	ok(not about:find("click the portal", 1, true), "About says nothing of who clicks the portal: " .. about)
	r.W.UI.Show("home")
	if r.W.UI.RefreshNow then r.W.UI.RefreshNow() end
	w:advance(2)
	local subs = {}
	local function walk(f)
		if f.key == key and type(f.subText) == "string" then subs[#subs + 1] = f.subText end
		for _, ch in ipairs({ f:GetChildren() }) do walk(ch) end
	end
	walk(r.env.UIParent)
	ok(#subs > 0, "control: her row is on screen")
	for _, s in ipairs(subs) do ok(not s:find("helper", 1, true), "her row says nothing of clickers: " .. s) end
	-- her own D (crew of 1): the real crew
	dFrom(w, r, "Bea Told", 6000, "open", SPOT, nil, 4)
	w:advance(1)
	d = listed(r, "Bea Told")
	ok(d and not d.told, "first-hand now") eq(d and d.team, 1, "her own crew")
	T.clean(w)
end)

test("rings list rider: a driver's own D replaces a told row at once and for good; a told row never changes a first-hand row that is alive", function()
	local w, r = handHome(12, LH)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Cy Told", 7000) })
	w:advance(2)
	local Mod = r.W.Mod("Net.RingRider")
	ok(listed(r, "Bea Told").told, "told first")
	dFrom(w, r, "Bea Told", 6600)
	w:advance(1)
	local d = listed(r, "Bea Told")
	ok(d and not d.told and not d.toldBy and not d.toldAt and not d.toldAge, "her own D: the marks are gone")
	eq(d.price, 6600, "her own price") eq(d.ver, r.W.VERSION, "and her version") eq(#Mod.told(), 1, "one told row is left")
	-- the home now tells a different price for her: first-hand stays
	tend(w, r, LH, 1)
	mFrom(w, r, LH, "c", { row("Bea Told", 5100), row("Cy Told", 7100) })
	w:advance(1)
	eq(listed(r, "Bea Told").price, 6600, "a told row does not change a first-hand row")
	eq(listed(r, "Cy Told").price, 7100, "a told row is updated by the one who told it")
	T.clean(w)
end)

test("rings list rider: the home's g row removes a row she told, once nobody else vouches for it; a g from another driver does not", function()
	local w, r = handHome(13, LH)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Cy Told", 7000) })
	w:advance(2)
	mFrom(w, r, LH, "c", { row("Bea Told", 0, "g") })
	w:advance(1)
	eq(listed(r, "Bea Told"), nil, "the home said she is gone: the row is gone")
	ok(listed(r, "Cy Told"), "the other row stays")
	-- somebody who did not tell the row cannot take it away (and an M nobody asked for is ignored anyway)
	dFrom(w, r, "Dee Second")
	mFrom(w, r, "Dee Second", "c", { row("Cy Told", 0, "g") })
	w:advance(1)
	ok(listed(r, "Cy Told"), "an M from a driver she did not ask changes nothing")
	T.clean(w)
end)

-- Answers every list question the rider sends to a hand-driven lighthouse: her D, and (when rows is given) a first list.
local function serve(w, r, lh, seconds, rows)
	local seen = #qsFrom(w, r.player.name)
	for _ = 1, seconds do
		w:advance(1)
		local qs = qsFrom(w, r.player.name)
		for i = seen + 1, #qs do
			if qs[i].to:lower() == lh:lower() and qs[i].ask then
				dFrom(w, r, lh)
				if rows then mFrom(w, r, lh, "f", rows) end
			end
		end
		seen = #qs
	end
end

test("rings list rider: the home dies: a failure, a new home, and the rows she told live at most 150 s unless the new home lists them", function()
	local w, r = handHome(14, LH)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Cy Told", 7000) })
	w:advance(2)
	eq(Mod.home(), r.W.Key(LH), "home")
	local LH2 = "Lig Houseb"
	w:addBot(LH2, { spot = SPOT })
	r.W.db.seenDrivers[r.W.Key(LH2)] = { name = LH2, addr = LH2, at = r.env.time() - 5, place = SPOT }
	-- she is gone: no more answers; the renewal (about 200 s later, judged 20 s after it went) fails
	local lostAt
	for _ = 1, 300 do
		w:advance(1)
		if Mod.stats().lists.failures >= 1 then lostAt = w.time break end
	end
	ok(lostAt, "a renewal nobody answered is a failure")
	eq(Mod.home(), nil, "she is no longer home")
	ok(listed(r, "Bea Told") and listed(r, "Cy Told"), "the rows she told stay for now")
	-- the new home lists Cy only
	serve(w, r, LH2, 3, { row("Cy Told", 7000) })
	eq(Mod.home(), r.W.Key(LH2), "a new home was chosen at once (one failure is not three)")
	serve(w, r, LH2, 100, nil)
	ok(listed(r, "Bea Told"), "100 s after the loss the row only the old home told is still there")
	ok(listed(r, "Cy Told"), "the row the new home lists is hers")
	serve(w, r, LH2, 60, nil)
	eq(listed(r, "Bea Told"), nil, "more than 150 s after the loss the old home's row is gone")
	ok(listed(r, "Cy Told"), "the new home's row stays")
	ok(Mod.stats().lists.dropped.keep >= 1, "dropped by the keep rule, counted")
	T.clean(w)
end)

test("rings list rider: a lying home: the second opinion flags the invented names, they are gone 20 s later, and she never whispered them", function()
	local w, r = handHome(15, LH)
	local Mod = r.W.Mod("Net.RingRider")
	local SO = "Sec Opinion"
	local trustCalls = {}
	r.W.Mod("Net.RingTrust").audit = function(...) trustCalls[#trustCalls + 1] = { ... } return nil end
	dFrom(w, r, SO, 6200) -- a driver she holds first-hand
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Fake Onea", 5500), row("Fake Twob", 5600), row("Fake Threec", 5700) }, nil, nil, true)
	w:advance(2)
	eq(Mod.home(), r.W.Key(LH), "home") eq(#Mod.told(), 3, "three told rows")
	-- keep the home alive and wait for the second opinion (20 to 30 s after the first list)
	local codec = r.W.Mod("Net.RingList")
	local gotQ
	for _ = 1, 40 do
		tend(w, r, LH, 1)
		for _, q in ipairs(qsFrom(w, TESTCHAR)) do
			if q.to:lower() == SO:lower() and q.ask == "s" then gotQ = q end
		end
		if gotQ then break end
	end
	ok(gotQ, "she asked a second driver for an opinion")
	eq(gotQ.fields[4], SPOT, "for the place") ok(#gotQ.fields[6] > 0, "with the codes she holds")
	-- the second driver knows none of the three: she reports their codes as not known to her
	local unknown = {}
	for _, n in ipairs({ "Fake Onea", "Fake Twob", "Fake Threec" }) do
		local k = r.W.Key(n)
		local d = listed(r, n)
		unknown[#unknown + 1] = codec.code(k, d.state, d.price, d.dest)
	end
	mFrom(w, r, SO, "s", {}, SPOT, unknown)
	w:advance(5)
	eq(#trustCalls, 1, "the trust part was told: home, second, rows added, rows not known")
	eq(trustCalls[1][3], 0, "no rows added") eq(trustCalls[1][4], 3, "three rows not known to her")
	ok(listed(r, "Fake Onea"), "the three live on for now")
	local t0 = w.time
	for _ = 1, 10 do tend(w, r, LH, 1) end
	ok(listed(r, "Fake Onea"), "still there before 20 s (2.6.5: sole rows live 20 s, were 150)")
	for _ = 1, 20 do tend(w, r, LH, 1) end
	for _, n in ipairs({ "Fake Onea", "Fake Twob", "Fake Threec" }) do eq(listed(r, n), nil, n .. " is gone 20 s after the second opinion") end
	ok(Mod.stats().lists.dropped.sole >= 3, "dropped by the sole-voucher rule")
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do ok(not q.to:find("Fake"), "no question ever went to an invented name: " .. q.to) end
	ok(listed(r, SO) and listed(r, LH), "the real drivers are still listed")
	T.clean(w)
end)

test("rings list rider: the wanted place is the place filter of the rider list (none: everything); typing a place keeps the home", function()
	local w = T.newWorld({ seed = 16 })
	local r = listRider(w, { LH })
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	local Mod = r.W.Mod("Net.RingRider")
	r.W.UI.Toggle(true)
	w:advance(5)
	eq(Mod.stats().lists.questions.l, 1, "no place wanted: one list question for everything")
	eq(qsFrom(w, TESTCHAR)[#qsFrom(w, TESTCHAR)].fields[4], "", "with field 4 empty")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", {}) -- (her M: a driver is home once she has sent one; an empty f is "you are served, nothing to send")
	w:advance(2)
	eq(Mod.home(), r.W.Key(LH), "she is home, for everything")
	r.W.UI.SetSearch(SPOT)
	w:advance(4)
	eq(Mod.home(), r.W.Key(LH), "a place typed: the same home")
	eq(Mod.stats().lists.questions.l, 1, "and no new question")
	T.clean(w)
end)

test("rings list rider: an older-version driver who answers stays listed but is not home, and the search moves on at once", function()
	local w, r = handHome(17, LH)
	local Mod = r.W.Mod("Net.RingRider")
	local LH2 = "Lig Houseb"
	w:addBot(LH2, { spot = SPOT })
	r.W.db.seenDrivers[r.W.Key(LH2)] = { name = LH2, addr = LH2, at = r.env.time() - 5, place = SPOT }
	dFrom(w, r, LH, 6000, "open", SPOT, "2.0.0")
	w:advance(3)
	ok(listed(r, LH), "the older driver is listed like any first-hand driver")
	ok(Mod.home() == nil, "she is not home")
	eq(Mod.stats().lists.failures, 0, "no failure: she answered")
	local asked2 = false
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do if q.to == LH2 and q.ask == "l" then asked2 = true end end
	ok(asked2, "the next candidate was asked")
	dFrom(w, r, LH2)
	mFrom(w, r, LH2, "f", {})
	w:advance(2)
	eq(Mod.home(), r.W.Key(LH2), "the next candidate is home")
	T.clean(w)
end)

test("rings list rider: with no ring-capable driver she behaves as without lists: no home, no told row, each driver asked once for a list in five minutes, the rounds ask everybody", function()
	local w = T.newWorld({ seed = 18 })
	local ds = {}
	for i = 1, 3 do ds[i] = R.driver(w, dname(i), { netOnly = true, rewrite = R.off, spot = SPOT }) end
	local known = { dname(1), dname(2), dname(3) }
	local r = listRider(w, known, { minVer = "99.0.0" })
	T.settle(w)
	for i = 1, 3 do T.goOnline(ds[i], { price = 6000 + i * 100 }) end
	local Mod = r.W.Mod("Net.RingRider")
	Mod.want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(300)
	for i = 1, 3 do ok(listed(r, dname(i)), dname(i) .. " is found by today's rounds") end
	eq(Mod.home(), nil, "no home") eq(#Mod.told(), 0, "no told row")
	ok(Mod.stats().lists.questions.l <= 3, "at most one list question per driver (" .. Mod.stats().lists.questions.l .. ")")
	local plain = 0
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do if not q.ask then plain = plain + 1 end end
	ok(plain >= 3, "the ordinary rounds ask as before (" .. plain .. " plain questions)")
	T.clean(w)
end)

test("rings list rider: with the window closed no list question is ever sent; closing the window forgets the home and its rows go after 150 s", function()
	local w = T.newWorld({ seed = 19 })
	local r = listRider(w, { LH })
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	local Mod = r.W.Mod("Net.RingRider")
	Mod.want(SPOT)
	w:advance(700)
	for _, q in ipairs(qsFrom(w, TESTCHAR)) do ok(not q.ask, "no list question with the window closed") end
	-- opened: a home; closed again: forgotten
	r.W.UI.Toggle(true)
	w:advance(4)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(3)
	eq(Mod.home(), r.W.Key(LH), "home with the window open")
	r.W.UI.Toggle(false)
	local closedAt = w.time
	w:advance(5)
	eq(Mod.home(), nil, "the window is closed: no home")
	ok(listed(r, "Bea Told"), "the told row waits")
	local before = Mod.stats().lists.questions.l
	w:advance(160)
	eq(listed(r, "Bea Told"), nil, "gone 150 s after the home was forgotten")
	eq(Mod.stats().lists.questions.l, before, "and no list question was sent meanwhile")
	T.clean(w)
end)

test("rings list rider: with a home she asks favourites directly and nobody else; 40 seen names and a home: a handful of whispers a minute; a told row outlives today's time-to-live while the home answers", function()
	local w = T.newWorld({ seed = 20 })
	local names = {}
	for i = 1, 40 do names[i] = sname(i) end
	local r = listRider(w, { LH })
	local stamp = r.env.time()
	for i, n in ipairs(names) do
		w:addBot(n, { spot = SPOT })
		r.W.db.seenDrivers[r.W.Key(n)] = { name = n, addr = n, at = stamp - 20 - i, place = "Orgrimmar" }
	end
	local FAV = "Fav Driver"
	w:addBot(FAV, { spot = SPOT })
	r.W.db.seenDrivers[r.W.Key(FAV)] = { name = FAV, addr = FAV, at = stamp - 15, place = "Orgrimmar" }
	r.W.ToggleFav(r.W.Key(FAV))
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	local Mod = r.W.Mod("Net.RingRider")
	Mod.want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(3)
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) })
	w:advance(2)
	eq(Mod.home(), r.W.Key(LH), "home")
	tend(w, r, LH, 90) -- (the window-opening burst, up to 40 questions a second apart, and a round that began before the home was found are still going out)
	local mark = #qsFrom(w, TESTCHAR)
	local t0 = w.time
	local alive = 0
	for _ = 1, 420 do
		tend(w, r, LH, 1)
		if listed(r, "Bea Told") then alive = alive + 1 end
	end
	local plainFav, plainOthers = 0, 0
	local qs = qsFrom(w, TESTCHAR)
	for i = mark + 1, #qs do
		local q = qs[i]
		if not q.ask then
			if q.to == FAV then plainFav = plainFav + 1 else plainOthers = plainOthers + 1 end
		end
	end
	local favAt = {}
	for i = mark + 1, #qs do if not qs[i].ask and qs[i].to == FAV then favAt[#favAt + 1] = string.format("%.1f", qs[i].at - t0) end end
	ok(plainFav >= 1, "the favourite is asked directly (" .. plainFav .. " times in 7 minutes: at " .. table.concat(favAt, ",") .. ")")
	eq(plainOthers, 0, "nobody else is asked by the open-window rounds")
	eq(alive, 420, "the told row lived the whole time (today's 150 s would have dropped it)")
	-- whispers of every kind from the rider in any 60 s after the first list
	local times = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == TESTCHAR and e.chatType == "WHISPER" and e.at >= t0 then times[#times + 1] = e.at end
	end
	local worst = 0
	for i = 1, #times do
		local n = 0
		for j = i, #times do if times[j] - times[i] < 60 then n = n + 1 end end
		worst = math.max(worst, n)
	end
	ok(worst <= 5, "at most five whispers in any minute with a home and 40 seen names (" .. worst .. "), not today's up to 16")
	T.clean(w)
end)

test("rings list rider: the trust part can end the second opinion's home (rehome), refuse a row, and switch lists off for the session", function()
	local w, r = handHome(21, LH)
	local Mod = r.W.Mod("Net.RingRider")
	local Trust = r.W.Mod("Net.RingTrust")
	local refused = {}
	Trust.toldRow = function(from, rw) if rw.name == "Bad Rowa" then refused[#refused + 1] = rw.name return false end end
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000), row("Bad Rowa", 6100) })
	w:advance(2)
	ok(listed(r, "Bea Told"), "an ordinary row is taken")
	eq(listed(r, "Bad Rowa"), nil, "a row the trust part refuses is not listed")
	eq(#refused, 1, "it was asked once") eq(Mod.stats().lists.refused, 1, "and counted")
	Trust.listsOk = function() return false end
	w:advance(3)
	eq(Mod.home(), nil, "listsOk() false: no home, as in section A")
	local questions = Mod.stats().lists.questions.l
	w:advance(120)
	eq(Mod.stats().lists.questions.l, questions, "no list question for the rest of the session")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Full clients: booking a told row, and the screen
---------------------------------------------------------------------------

local RIDE_KINDS = { R = true, A = true, N = true, C = true, S = true, T = true, P = true, B = true, G = true, V = true, L = true, Y = true, J = true }

-- The ride messages of a world as "kind from to", in order (everything that is not a ride message is left out).
local function rideLog(w)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		local kind = e.prefix == "WUBER" and tostring(e.text):match("^([^~]*)") or nil
		if kind and RIDE_KINDS[kind] and e.chatType == "WHISPER" and e.result == 0 then
			out[#out + 1] = kind .. " " .. tostring(e.from) .. " > " .. tostring(e.target)
		end
	end
	return out
end

-- One ride with full clients. told: the rider is cut off from the channel and only knows a lighthouse, so the driver is a told
-- row; otherwise she hears the driver on the channel as today. The same ride either way.
local function bookScene(told)
	local w = T.newWorld({ seed = 31 })
	local x = lhDriver(w, T.ANITA)
	local lh = lhDriver(w, "Lig Housea")
	-- (the control rider whispers the lighthouse too, so the ride's notice to her is in both runs)
	local r = told and listRider(w, { "Lig Housea" }) or listRider(w, { "Lig Housea", T.ANITA }, { rewrite = R.on })
	T.settle(w)
	T.goOnline(x)
	T.goOnline(lh)
	w:advance(20)
	if told then
		r.W.Mod("Net.RingRider").want(SPOT)
		r.W.UI.Toggle(true)
		w:advance(14) -- (before the second opinion: it would ask the told driver herself)
		local d = r.W.drivers[r.W.Key(T.ANITA)]
		ok(d and d.told, "the driver is known to the rider only as a told row")
	else
		r.W.UI.Toggle(true)
		w:advance(14)
		-- (she is cut off from the channel: the driver's own D reaches her by whisper, as it would if she had asked)
		local dText
		for _, e in ipairs(w.addonLog) do
			if e.from == T.ANITA and e.prefix == "WUBER" and tostring(e.text):match("^D~") then dText = e.text end
		end
		ok(dText, "the driver has sent a D")
		w:inject(T.ANITA, dText, "WHISPER", r)
		w:advance(2)
		ok(r.W.drivers[r.W.Key(T.ANITA)] and not r.W.drivers[r.W.Key(T.ANITA)].told, "the control rider hears the driver herself")
	end
	local before = #rideLog(w)
	T.requestVia(r, "anita lift")
	w:advance(1)
	T.take(x)
	w:advance(3)
	local states = { r.W.ride and r.W.ride.state }
	w:group({ T.ANITA, TESTCHAR })
	w:move(TESTCHAR, SPOT)
	w:advance(3)
	states[#states + 1] = r.W.ride and r.W.ride.state
	if w:openTrade(r, x) then
		w:tradeMoney(r, 10000)
		w:tradeAccept(r)
		w:tradeAccept(x)
	end
	w:advance(3)
	states[#states + 1] = r.W.ride and r.W.ride.state
	r.W.Rate(5)
	w:advance(3)
	local log = rideLog(w)
	local mine = {}
	for i = before + 1, #log do mine[#mine + 1] = log[i] end
	T.clean(w)
	return mine, states, #(r.env.WuberDB.rides or {})
end

test("rings list rider: she books a driver she only knows as a told row, with full clients, and the ride sends exactly today's ride messages", function()
	local told, tStates, tTrips = bookScene(true)
	local plain, pStates, pTrips = bookScene(false)
	ok(#plain >= 5, "the ride sends ride messages (" .. #plain .. ")")
	eq(table.concat(told, "\n"), table.concat(plain, "\n"), "the same ride messages in the same order")
	eq(table.concat(tStates, ","), table.concat(pStates, ","), "the same stages")
	eq(tTrips, pTrips, "the same number of trips saved")
	ok(tTrips >= 1, "the ride completed and was saved")
end)

test("rings list rider: nothing new on screen: the window with told rows shows no text that the same drivers first-hand would not show", function()
	local function texts(client)
		local set = {}
		for _, t in ipairs(H.drawnTexts(client)) do
			-- (the clock differs between two worlds; a told row does not know the crew, so the crew words a first-hand row
			-- adds, " · Bring 2 clickers" and the like, are taken out of both: told text must still be first-hand text)
			-- (3.0.0: each piece of a row's words has its own colour, and the crew words may stand on a line of their own)
			local s = t.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub(" · Bring %d+ clickers?", "")
			if not s:match("^%d+:%d+$") and not s:match("^Bring %d+ clickers?$") then set[s] = true end
		end
		return set
	end
	local w, r = handHome(41, LH)
	dFrom(w, r, LH, 6000, "open", SPOT)
	mFrom(w, r, LH, "f", { row("Bea Told", 6100), row("Cy Told", 7000, "b"), row("Di Told", 8000, "p") })
	w:advance(3)
	ok(listed(r, "Bea Told") and listed(r, "Bea Told").told, "the rows are told")
	local w2 = T.newWorld({ seed = 41 })
	local c = listRider(w2, {})
	T.settle(w2)
	c.W.UI.Toggle(true)
	-- (a told row's seats are unknown, which shows as a group with room: the same drivers first-hand say they have seats)
	for _, e in ipairs({ { LH, 6000, nil, 0 }, { "Bea Told", 6100, nil, 4 }, { "Cy Told", 7000, "busy", 4 }, { "Di Told", 8000, "paused", 4 } }) do
		dFrom(w2, c, e[1], e[2], e[3], SPOT, nil, e[4])
	end
	w2:advance(3)
	-- (3.0.0: the row about a Stowaway where she stands is there only while the page has room for it, and the crew words make the
	-- first-hand rows a line taller: it is no driver's text, so it is taken out of both)
	for world, client in pairs({ [w] = r, [w2] = c }) do
		client.W.UI.FlightMap.State = function() return nil end
		client.W.UI.Refresh()
		world:advance(1)
	end
	local told, first = texts(r), texts(c)
	local n = 0
	for s in pairs(first) do n = n + 1 end
	ok(n > 5, "the window shows text (" .. n .. " strings)")
	for s in pairs(told) do ok(first[s], "the told screen shows a string the first-hand screen lacks: " .. s) end
	for s in pairs(first) do ok(told[s], "the first-hand screen shows a string the told screen lacks: " .. s) end
	T.clean(w) T.clean(w2)
end)

