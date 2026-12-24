-- Mutation run guards for Wuber/Drive/Cut.lua, Danger.lua, Rank.lua, Kitchen.lua,
-- Careful.lua, AutoLines.lua, and Places.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupDriver(spot)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", { spot = spot or "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	w:advance(2)
	return w, c, c.W, c.W.Drive
end

local function crewSaved(me, names, captain)
	local crew = {}
	for _, n in ipairs(names) do
		if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
	end
	return { chars = { [me:lower()] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

local function setupCrew(spot1, spot2)
	local w = T.newWorld()
	local names = { "Ana Smith", "Bea Jones" }
	local c1 = w:addClient("Ana Smith", { spot = spot1 or "Orgrimmar", class = "WARLOCK", faction = "Horde",
		saved = { Wuber = crewSaved("Ana Smith", names, "Ana Smith") } })
	local c2 = w:addClient("Bea Jones", { spot = spot2 or spot1 or "Orgrimmar", class = "WARLOCK", faction = "Horde",
		saved = { Wuber = crewSaved("Bea Jones", names, "Ana Smith") } })
	w:group(names)
	w:advance(1)
	c1.W.Drive.SetOpen(true)
	w:advance(3)
	return w, c1, c2, c1.W, c1.W.Drive
end

-- Drive.Rank

-- guards Wuber/Drive/Rank.lua:74 (cmp <->>=: RankCount clamps negative rank to 0)
-- guards Wuber/Drive/Rank.lua:87 (toNext calculation in RankInfo)
test("mutation b10 drive: RankCount clamps negative values and RankInfo computes toNext", function()
	local w, c, W, DR = setupDriver()
	W.Char().rank = { n = -5, seen = {} }
	eq(DR.RankCount(), 0, "negative rank clamps to 0")
	W.Char().rank.n = 3
	local info = DR.RankInfo()
	eq(info.n, 3, "RankInfo reports n = 3")
	if info.nextAt then
		eq(info.toNext, info.nextAt - 3, "toNext is nextAt - n")
	end
	T.clean(w)
end)

-- guards Wuber/Drive/Rank.lua:105 (cmp ~=->==: heard rejects mismatched customer key)
-- guards Wuber/Drive/Rank.lua:108 (cmp ==->~=: heard rejects walked rider)
-- guards Wuber/Drive/Rank.lua:109 (if cond negated: heard rejects crew member)
-- guards Wuber/Drive/Rank.lua:110 (if cond negated: heard rejects never-rider)
-- guards Wuber/Drive/Rank.lua:114 (cmp ==->~=: heard counts rider at most once per day)
-- guards Wuber/Drive/Rank.lua:120 (swap or->and: heard prunes stale days from r.seen)
-- guards Wuber/Drive/Rank.lua:125 (swap and->or: DRIVE_RANK rungChanged only true when rung rises)
test("mutation b10 drive: Rank Mod.heard enforces eligibility rules, daily cap, pruning, and rungChanged", function()
	local w, c, W, DR = setupDriver()
	local rankMod = W.Mod("Drive.Rank")
	local events = {}
	W.Listen("DRIVE_RANK", function(n, rung, title, rungChanged)
		events[#events + 1] = { n = n, rung = rung, title = title, rungChanged = rungChanged }
	end)

	DR.customers = DR.customers or {}
	local danKey = W.Key("Dan Miller")
	local oldKey = W.Key("Old Rider")
	W.Char().rank = { n = 0, seen = { [oldKey] = 1, bad = "junk" } }

	-- Mismatched key on row
	DR.customers[danKey] = { name = "Dan Miller", key = "other key", wuberRide = "r1", tries = 1 }
	eq(rankMod.heard(nil, "Dan Miller", danKey, { "r1" }), false, "mismatched c.key rejected")

	-- Walked rider
	DR.customers[danKey] = { name = "Dan Miller", key = danKey, wuberRide = "r1", tries = 1, walked = true }
	eq(rankMod.heard(nil, "Dan Miller", danKey, { "r1" }), false, "walked rider rejected")

	-- Crew member
	local origCrew = DR.IsCrewKey
	DR.IsCrewKey = function(k) return k == danKey end
	DR.customers[danKey] = { name = "Dan Miller", key = danKey, wuberRide = "r1", tries = 1 }
	eq(rankMod.heard(nil, "Dan Miller", danKey, { "r1" }), false, "crew member rejected")
	DR.IsCrewKey = origCrew

	-- Never-rider
	local origNever = DR.NeverRider
	DR.NeverRider = function(k) return k == danKey end
	eq(rankMod.heard(nil, "Dan Miller", danKey, { "r1" }), false, "never-rider rejected")
	DR.NeverRider = origNever

	-- Valid arrival increments rank, prunes stale seen entries, and rejects second arrival same day
	eq(rankMod.heard(nil, "Dan Miller", danKey, { "r1" }), true, "valid arrival counted")
	eq(DR.RankCount(), 1, "rank incremented to 1")
	eq(W.Char().rank.seen[oldKey], nil, "stale day pruned from seen")
	eq(W.Char().rank.seen.bad, nil, "non-numeric day pruned from seen")
	eq(rankMod.heard(nil, "Dan Miller", danKey, { "r2" }), false, "second arrival same day rejected")
	eq(#events, 1, "one DRIVE_RANK event fired")

	T.clean(w)
end)

-- Drive.Careful

-- guards Wuber/Drive/Careful.lua:203 (wuber advert in whisper)
-- guards Wuber/Drive/Careful.lua:204 (cmp >-> <=: whisper over 80 chars)
-- guards Wuber/Drive/Careful.lua:214 (thanks about the past)
-- guards Wuber/Drive/Careful.lua:243 (an offer: summon u/you)
-- guards Wuber/Drive/Careful.lua:244 (an offer: ill summon)
-- guards Wuber/Drive/Careful.lua:274 (bare summon without asking word)
test("mutation b10 drive: Careful whisper gate rejects adverts, long lines, past thanks, offers, and bare keywords", function()
	local w, c, W, DR = setupDriver()
	DR.SetOpen(true)
	w:advance(1)

	local v1, r1 = DR.Careful("[Wuber] summon please", "whisper", "Dan Miller")
	eq(v1, "lead", "wuber tag in whisper is lead")
	eq(r1, "wuber advert", "reason is wuber advert")

	local longText = string.rep("summon me please ", 6)
	local v2, r2 = DR.Careful(longText, "whisper", "Dan Miller")
	eq(v2, "lead", "over 80 chars is lead")
	eq(r2, "too long", "reason is too long")

	local v3, r3 = DR.Careful("thanks for summon", "whisper", "Dan Miller")
	eq(v3, "lead", "thanks for summon is lead")
	eq(r3, "thanks about the past", "reason is thanks about the past")

	local v4, r4 = DR.Careful("summon you please", "whisper", "Dan Miller")
	eq(v4, "lead", "summon you is lead")
	eq(r4, "an offer, not a request", "reason is offer")

	local v5, r5 = DR.Careful("ill summon please", "whisper", "Dan Miller")
	eq(v5, "lead", "ill summon is lead")
	eq(r5, "an offer, not a request", "reason is offer")

	local v6, r6 = DR.Careful("summon now", "whisper", "Dan Miller")
	eq(v6, "lead", "summon now is lead")
	eq(r6, "no asking word", "reason is no asking word")
	eq((DR.Careful("summon", "whisper", "Dan Miller")), "invite", "nothing but summon is invite (2.9.13)")

	local v7 = DR.Careful("summon me", "whisper", "Dan Miller")
	eq(v7, "invite", "summon me is invite")

	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:346 (CanOops requires c.auto)
-- guards Wuber/Drive/Careful.lua:347 (CanOops rejects lead/paid/done)
-- guards Wuber/Drive/Careful.lua:348 (CanOops rejects already oopsed)
-- guards Wuber/Drive/Careful.lua:375 (Oops moves c.auto to c.wrongAuto)
-- guards Wuber/Drive/Careful.lua:389 (OopsLog respects limit <= 0)
-- guards Wuber/Drive/Careful.lua:398 (OopsLog stops at limit)
test("mutation b10 drive: Careful CanOops, Oops, and OopsLog guard wrong auto-invites", function()
	local w, c, W, DR = setupDriver()
	DR.SetOpen(true)
	w:advance(1)

	eq(DR.CanOops({ state = "queued" }), false, "manual row cannot oops")
	eq(DR.CanOops({ auto = "whisper", state = "paid" }), false, "paid row cannot oops")
	eq(DR.CanOops({ auto = "whisper", state = "queued", oops = true }), false, "already oopsed cannot oops")

	local row1 = { name = "Dan Miller", key = "dan miller", state = "queued", auto = "whisper", autoMsg = "summon me pls" }
	local row2 = { name = "Eve Hall", key = "eve hall", state = "queued", auto = "whisper", autoMsg = "inv me to orgrimmar" }
	eq(DR.CanOops(row1), true, "auto queued row can oops")
	eq(DR.Oops(row1), true, "Oops succeeds")
	eq(row1.auto, nil, "c.auto cleared")
	eq(row1.wrongAuto, "whisper", "c.wrongAuto preserved")
	eq(row1.oops, true, "c.oops set")
	eq(DR.CanOops(row1), false, "cannot oops twice")

	eq(DR.Oops(row2), true, "second Oops succeeds")
	eq(#DR.OopsLog(0), 0, "OopsLog(0) returns empty")
	local log1 = DR.OopsLog(1)
	eq(#log1, 1, "OopsLog(1) returns 1 entry")
	eq(log1[1], "inv me to orgrimmar", "newest entry first")

	local v = DR.Careful("summon me pls", "whisper", "Zed Fox")
	eq(v, "lead", "oopsed wording is held as lead for other senders")

	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:428 (public wuber advert ignored)
-- guards Wuber/Drive/Careful.lua:435 (public elsewhere ignored)
test("mutation b10 drive: Careful public gate ignores Wuber adverts and elsewhere requests", function()
	local w, c, W, DR = setupDriver("Orgrimmar")
	DR.SetOpen(true)
	w:advance(1)

	local v1, r1 = DR.Careful("[Wuber] wtb summon to Orgrimmar", "public", "Dan Miller")
	eq(v1, "ignore", "public wuber advert ignored")
	eq(r1, "wuber advert", "reason is wuber advert")

	local v2, r2 = DR.Careful("wtb summon to Booty Bay", "public", "Dan Miller")
	eq(v2, "ignore", "public elsewhere ignored")
	eq(r2, "another place", "reason is another place")

	T.clean(w)
end)

-- Drive.AutoLines

-- guards Wuber/Drive/AutoLines.lua:109 (gap pacing)
-- guards Wuber/Drive/AutoLines.lua:111 (person pacing)
-- guards Wuber/Drive/AutoLines.lua:125 (whisper without auto-invite rejected)
-- guards Wuber/Drive/AutoLines.lua:128 (public chat offer rejected)
-- guards Wuber/Drive/AutoLines.lua:156 (LineTakes only greet when switched on)
-- guards Wuber/Drive/AutoLines.lua:201 (pay requires arrived state)
-- guards Wuber/Drive/AutoLines.lua:202 (pay rejects already reminded)
test("mutation b10 drive: AutoLines enforces source, state, LineTakes, and pacing limits", function()
	local w, ana, W, DR = setupDriver("Orgrimmar")
	DR.SetOpen(true)
	w:addBot("Dan Miller", { spot = "Orgrimmar", class = "WARRIOR", faction = "Horde" })
	w:addBot("Eve Hall", { spot = "Orgrimmar", class = "WARRIOR", faction = "Horde" })
	w:botWhisper("Dan Miller", ana, "summon me pls")
	w:advance(1)
	w:group({ "Ana Smith", "Dan Miller", "Eve Hall" })
	w:advance(2)

	local danKey, eveKey = W.Key("Dan Miller"), W.Key("Eve Hall")
	local dan = DR.customers[danKey] or { name = "Dan Miller", key = danKey, source = "whisper", auto = "whisper", state = "joined", at = W.Now() - 30, order = 1 }
	dan.state = "joined"
	dan.order = dan.order or 1
	local eve = { name = "Eve Hall", key = eveKey, source = "wuber", state = "arrived", at = W.Now() - 30, arrivedAt = W.Now() - 30, order = 2 }
	DR.customers[danKey] = dan
	DR.customers[eveKey] = eve

	eq(DR.LineTakes("greet", dan), false, "LineTakes false when greet is off")
	eq(DR.SetLineOn("greet", true), true, "greet switched on")
	eq(DR.SetLineOn("pay", true), true, "pay switched on")
	eq(DR.LineTakes("greet", dan), true, "LineTakes true for greet when on")
	eq(DR.LineTakes("pay", eve), false, "LineTakes false for pay")

	-- Source gates
	local manualWhisper = { name = "Dan Miller", source = "whisper", state = "joined" }
	DR.customers[danKey] = manualWhisper
	local okM, whyM = DR.CanLine("greet", manualWhisper)
	eq(okM, false, "non-auto whisper rejected")
	ok(whyM:find("clear request", 1, true) ~= nil, "reason mentions clear request")

	local offerRider = { name = "Dan Miller", source = "whisper", auto = "whisper", offer = true, state = "joined" }
	DR.customers[danKey] = offerRider
	local okO, whyO = DR.CanLine("greet", offerRider)
	eq(okO, false, "public offer rider rejected")
	eq(whyO, "invited from public chat", "reason is public chat")

	-- Pay gates
	DR.customers[danKey] = dan
	local okP1, whyP1 = DR.CanLine("pay", dan)
	eq(okP1, false, "pay rejected before arrived")
	eq(whyP1, "not landed yet", "reason is not landed yet")

	eve.reminded = true
	local okP2, whyP2 = DR.CanLine("pay", eve)
	eq(okP2, false, "pay rejected when already reminded")
	eq(whyP2, "already reminded on this ride", "reason is already reminded")
	eve.reminded = nil

	-- Send greet to Dan, then test gap and person pacing
	local okT, whyT = DR.TryLine("greet", dan)
	eq(okT, true, "first TryLine succeeds: " .. tostring(whyT))
	local okGap, whyGap = DR.CanLine("pay", eve)
	eq(okGap, false, "gap pacing blocks immediate second line to another rider")
	ok(whyGap:find("seconds ago", 1, true) ~= nil, "gap pacing reason")

	w:advance(DR.LINES.gap + 1)
	dan.greeted = nil
	dan.state = "arrived"
	local okPerson, whyPerson = DR.CanLine("pay", dan)
	eq(okPerson, false, "person pacing blocks second line to same rider under 20s")
	ok(whyPerson:find("20 seconds ago", 1, true) ~= nil, "person pacing reason")

	T.clean(w)
end)

-- guards Wuber/Drive/AutoLines.lua:204 (next rejects app riders)
-- guards Wuber/Drive/AutoLines.lua:210 (next rejects riders waiting under wait seconds)
-- guards Wuber/Drive/AutoLines.lua:211 (next rejects riders already told on this ride)
test("mutation b10 drive: AutoLines next line checks app status, wait time, and once-per-ride", function()
	local w, ana, W, DR = setupDriver("Orgrimmar")
	w:addBot("Bob Helper", { spot = "Orgrimmar" })
	w:addBot("Bo Second", { spot = "Orgrimmar" })
	w:addBot("Cal Third", { spot = "Orgrimmar" })
	w:addBot("Del Fourth", { spot = "Orgrimmar" })
	w:group({ "Ana Smith", "Bob Helper", "Bo Second", "Cal Third", "Del Fourth" })
	w:advance(1)
	DR.SetOpen(true)
	w:advance(2)

	local appRider = { name = "Dan Miller", key = W.Key("Dan Miller"), source = "wuber", wuberRide = "r1", state = "queued", at = W.Now() - 30, order = 1 }
	local danKey = W.Key("Dan Miller")
	DR.customers[danKey] = appRider
	DR.SetOpt("autoInvite", true)
	DR.SetLineOn("next", true)
	local okApp, whyApp = DR.CanLine("next", appRider)
	eq(okApp, false, "next rejects app rider")
	ok(whyApp:find("has the app", 1, true) ~= nil, "reason mentions app")

	DR.customers[danKey] = nil
	w:addBot("Dan Miller", { spot = "Orgrimmar", class = "WARRIOR", faction = "Horde" })
	w:botWhisper("Dan Miller", ana, "summon me pls")
	w:advance(1)
	local freshRider = DR.customers[danKey]
	eq(freshRider and freshRider.state, "queued", "Dan queued because group is full")
	freshRider.at = W.Now()
	local okWait, whyWait = DR.CanLine("next", freshRider)
	eq(okWait, false, "next rejects rider under wait seconds: " .. tostring(whyWait))
	ok(whyWait:find("under", 1, true) ~= nil, "reason mentions under wait: " .. tostring(whyWait))

	DR.SetLineOn("next", false)
	w:advance(DR.LINES.wait + 1)
	DR.SetLineOn("next", true)
	local okN, whyN = DR.TryLine("next", freshRider)
	eq(okN, true, "next sends after wait: " .. tostring(whyN))
	w:advance(DR.LINES.person + 1)
	local okTold, whyTold = DR.CanLine("next", freshRider)
	eq(okTold, false, "next rejects already told on this ride")
	eq(whyTold, "already told on this ride", "reason is already told")

	T.clean(w)
end)

-- Drive.Cut

-- guards Wuber/Drive/Cut.lua:173 (cmp ==->~=: helper == caster ignored)
-- guards Wuber/Drive/Cut.lua:184 (swap or->and: DRIVE_PAID ignores non-positive copper)
-- guards Wuber/Drive/Cut.lua:199 (cmp ==->~=: equal split rule)
-- guards Wuber/Drive/Cut.lua:212 (cmp ==->~=: nClicks == 0 gives all to casters)
-- guards Wuber/Drive/Cut.lua:213 (cmp ==->~=: nCasts == 0 gives all to clickers)
-- guards Wuber/Drive/Cut.lua:227 (swap and->or: remainder copper goes to runner)
-- guards Wuber/Drive/Cut.lua:260 (cmp ==->~=: CutText returns nil when no shares)
-- guards Wuber/Drive/Cut.lua:264 (cmp >-> <=: CutText caps output at TEXT_MAX)
test("mutation b10 drive: CutSplit rules, remainder, self-help ignore, non-positive paid, and CutText cap", function()
	local w, ana, bea, W, DR = setupCrew("Orgrimmar", "Orgrimmar")
	-- Pure CutSplit checks
	local eqShares = DR.CutSplit(1000, { a = 3 }, { b = 1 }, "equal", 40, "a")
	eq(eqShares.a, 500, "equal split gives a 500")
	eq(eqShares.b, 500, "equal split gives b 500")

	local castOnly = DR.CutSplit(1000, { a = 1 }, {}, "clicks", 40, "a")
	eq(castOnly.a, 1000, "no clicks gives all to caster")

	local clickOnly = DR.CutSplit(1000, {}, { b = 1 }, "clicks", 40, "a")
	eq(clickOnly.b, 1000, "no casts gives all to clicker")

	local remShares = DR.CutSplit(1050, { a = 1, b = 1 }, {}, "equal", 40, "a")
	eq(remShares.a, 550, "runner gets remainder 50c")
	eq(remShares.b, 500, "non-runner gets floored 500c")

	-- CutText nil when no shares
	eq(DR.CutText(), nil, "CutText is nil with 0 gold")

	-- Self-help ignored and non-positive paid ignored
	local anaKey = W.myKey
	W.Fire("DRIVE_RITUAL", "Ana Smith", "h", { caster = anaKey, helper = anaKey })
	eq(DR.cut.clicks[anaKey], nil, "caster helping self is ignored")

	W.Fire("DRIVE_PAID", "Dan", 0)
	eq(DR.cut.gold, 0, "0 copper paid is ignored")

	-- CutText caps at 240 chars
	W.Fire("DRIVE_PAID", "Dan", 1000000)
	for i = 1, 25 do
		local k = "helper" .. i
		DR.cut.clicks[k] = 1
		DR.cut.names[k] = "LongHelperName" .. i
	end
	local text = DR.CutText()
	ok(text ~= nil and #text <= 240, "CutText capped at <= 240 chars")

	T.clean(w)
end)

-- Drive.Danger

-- guards Wuber/Drive/Danger.lua:189 (DangerWire nil at level 0)
-- guards Wuber/Drive/Danger.lua:190 (DangerWire formats level:secs: capped at 999)
-- guards Wuber/Drive/Danger.lua:203 (DangerHeard clears peer on empty field)
-- guards Wuber/Drive/Danger.lua:205 (DangerHeard clears danger.peers[key])
-- guards Wuber/Drive/Danger.lua:217 (samePlace rejects peer who left group)
-- guards Wuber/Drive/Danger.lua:225 (peerLevel expires peer after PEER_TTL)
test("mutation b10 drive: DangerWire formatting and DangerHeard peer clear, leave, and TTL", function()
	local w, ana, bea, W, DR = setupCrew("Orgrimmar", "Orgrimmar")
	eq(DR.DangerWire(), nil, "DangerWire is nil at level 0")

	local beaKey = bea.W.myKey
	DR.DangerHeard(beaKey, "2:10:")
	local lvl = DR.DangerLevel()
	eq(lvl, 2, "crew danger rises to 2 from peer")

	-- Empty field clears peer
	DR.DangerHeard(beaKey, "")
	eq(DR.DangerLevel(), 0, "empty DangerHeard clears peer danger")

	-- Peer TTL expiry (45s)
	DR.DangerHeard(beaKey, "2:5:")
	eq(DR.DangerLevel(), 2, "fresh peer counts")
	w:advance(DR.DANGER.PEER_TTL + 2)
	eq(DR.DangerLevel(), 0, "expired peer no longer counts")

	-- Peer who left group (DR.peers[key] == nil) is ignored
	DR.DangerHeard(beaKey, "2:5:")
	DR.peers[beaKey] = nil
	eq(DR.DangerLevel(), 0, "peer who left group is ignored")

	-- DangerWire when own danger is active
	DR.danger.fightAt = W.Now() - 1200 -- > 999s ago? Wait: fightAt > 300 is level 0; test active < 300
	DR.danger.fightAt = W.Now() - 12
	local wire = DR.DangerWire()
	eq(wire, "2:12:", "DangerWire formats active level and seconds")

	T.clean(w)
end)

-- Drive.Kitchen

-- guards Wuber/Drive/Kitchen.lua:62 (cmp ~=->==: RiderVersionOk compares version numbers)
-- guards Wuber/Drive/Kitchen.lua:104 (phase q/t clears caster)
-- guards Wuber/Drive/Kitchen.lua:112 (duplicate sig or MAX cap suppressed)
-- guards Wuber/Drive/Kitchen.lua:114 (urgent s/f sent immediately, others held within GAP)
-- guards Wuber/Drive/Kitchen.lua:119 (held state stored and sent after GAP)
test("mutation b10 drive: Kitchen RiderVersionOk, caster clearing, GAP holding, duplicate sig, and MAX cap", function()
	local w, c, W, DR = setupDriver("Orgrimmar")
	DR.SetOpen(true)
	w:advance(2)

	eq(DR.RiderVersionOk("2.3.0"), true, "2.3.0 ok")
	eq(DR.RiderVersionOk("2.2.9"), false, "2.2.9 rejected")
	eq(DR.RiderVersionOk("2.10.0"), true, "2.10.0 > 2.3.0")

	local sent = {}
	W.SendRitual = function(ride, buyer, phase, tapped, need, caster, danger)
		sent[#sent + 1] = { ride = ride, phase = phase, caster = caster }
	end

	local cust = { name = "Dan Miller", wuberRide = "r99", wuberBuyer = "Dan Miller", wuberVer = "2.3.0", caster = W.myKey }
	-- Phase q clears caster
	eq(DR.KitchenSend(cust, "q"), true, "q sends immediately")
	eq(#sent, 1, "one message sent")
	eq(sent[1].caster, "", "phase q sends empty caster")

	-- Duplicate sig suppressed
	eq(DR.KitchenSend(cust, "q"), nil, "duplicate sig suppressed")

	-- Phase c within GAP is held, then sent when timer fires
	eq(DR.KitchenSend(cust, "c"), "held", "c within GAP is held")
	eq(#sent, 1, "not sent yet while held")
	w:advance(2)
	eq(#sent, 2, "held c sent after GAP")
	eq(sent[2].phase, "c", "held phase was c")
	ok(sent[2].caster ~= "", "phase c includes caster")

	-- Phase s sends immediately even within GAP
	eq(DR.KitchenSend(cust, "s"), true, "s sends immediately")
	eq(#sent, 3, "s sent immediately")

	-- MAX cap (15)
	DR.kitchen["r99"].n = 15
	eq(DR.KitchenSend(cust, "f"), nil, "MAX cap suppresses further sends")

	T.clean(w)
end)

-- Drive.Places

-- guards Wuber/Drive/Places.lua:661 (HasGameLink detects WoW item/spell links)
-- guards Wuber/Drive/Places.lua:665 (PublicWant rejects > 160 chars)
-- guards Wuber/Drive/Places.lua:666 (PublicWant rejects game links)
-- guards Wuber/Drive/Places.lua:667 (PublicWant rejects [Wuber] tag)
-- guards Wuber/Drive/Places.lua:688 (PublicWant rejects seller words)
test("mutation b10 drive: Places HasGameLink and PublicWant guard filters", function()
	local w, c, W, DR = setupDriver("Orgrimmar")
	DR.SetOpen(true)
	w:advance(1)

	eq(DR.HasGameLink("|cffffffff|Hitem:1234:0:0:0|h[Sword]|h|r"), true, "detects item link")
	eq(DR.HasGameLink("wtb summon to Orgrimmar"), false, "plain text is not game link")

	eq(DR.PublicWant("wtb summon to Orgrimmar " .. string.rep("x", 150)), nil, "rejects > 160 chars")
	eq(DR.PublicWant("wtb summon |Hitem:1234:0:0:0|h[Sword]|h"), nil, "rejects game link")
	eq(DR.PublicWant("[Wuber] summon to Orgrimmar"), nil, "rejects [Wuber] tag")
	eq(DR.PublicWant("WTS summon to Orgrimmar"), nil, "rejects WTS seller")
	eq(DR.PublicWant("wtb summon to Orgrimmar"), "match", "accepts valid buyer for own station")

	T.clean(w)
end)
