-- Issue #767 (Wuber/Drive/Queue.lua): a customer who recently left the group (or declined an invite)
-- before receiving their summon (DR.leftEarly, 30-minute window) is held as a lead requiring manual
-- invitation on subsequent automatic requests, without clearing DR.leftEarly when creating a lead.
-- (3.0.0) Their own whisper is forgiven the first time in that window: it may have been a slip. The second time holds as before.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ME = T.ANITA or "Anita Lift"
local SPOT = "Undercity"

local function normKey(n) return (n:lower():gsub("[%s%-]+", " ")) end

local function invitesTo(w, name)
	local n, k = 0, normKey(name)
	for _, inv in ipairs(w.invites) do
		if normKey(inv.to) == k then n = n + 1 end
	end
	return n
end

local function setupDriver(w)
	local d = w:addClient(ME, { spot = SPOT, class = "WARLOCK" })
	w:addBot("Bob Helper", { spot = SPOT })
	w:addBot("Bo Second", { spot = SPOT })
	w:group({ ME, "Bob Helper", "Bo Second" })
	w:advance(1)
	local DR = d.W.Drive
	DR.opts().autoInvite = true
	DR.opts().watchPublic = true
	DR.opts().autoPublic = true
	DR.opts().answerPortals = true
	DR.SetOpen(true)
	d.W.Driver.Toggle(true)
	w:advance(2)
	local faction = (d.player and d.player.faction) or "Horde"
	return d, d.W, DR, faction
end

local function sayInTrade(w, faction, name, text)
	if not w:player(name) then
		w:addBot(name, { spot = "Orgrimmar", acceptsInvites = true, acceptsSummon = false, faction = faction })
	end
	w:chatFrom(name, text, "CHANNEL", "Trade", faction)
	w:advance(3)
end

local function joinAndLeaveEarly(w, d, faction, name)
	w:addBot(name, { spot = "Orgrimmar", acceptsInvites = true, acceptsSummon = false, faction = faction })
	w:botWhisper(name, d, "summon pls")
	w:advance(4)
	local DR = d.W.Drive
	local k = d.W.Key(name)
	eq(DR.customers[k] and DR.customers[k].state, "joined", name .. " joined the group")
	eq(invitesTo(w, name), 1, "one initial invite sent")
	w:leave(name)
	w:advance(2)
	eq(DR.customers[k], nil, name .. " left the riders list")
	ok(DR.leftEarly[k] ~= nil, name .. " recorded in DR.leftEarly")
	return k
end

test("recent leaver: automatic portal and summon requests within 30 minutes are held as leads and keep leftEarly", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, W, DR, faction = setupDriver(w)
	local k = joinAndLeaveEarly(w, d, faction, "Dan Moss")

	-- Asks for a portal in Trade right after leaving: held as a lead, not auto-reinvited, leftEarly kept
	sayInTrade(w, faction, "Dan Moss", "WTB port to Undercity")
	eq(invitesTo(w, "Dan Moss"), 1, "not auto-reinvited when asking for a portal in Trade")
	local c = DR.customers[k]
	ok(c ~= nil and c.state == "lead", "held as a lead requiring manual invitation")
	eq(c and c.portalAsk, "Undercity", "portal destination kept on the lead")
	ok(DR.leftEarly[k] ~= nil, "creating the lead did not clear DR.leftEarly")

	-- Lead expires after its TTL: leftEarly is still preserved and the Left before the summon list still has Dan
	w:advance(200)
	eq(DR.customers[k], nil, "uninvited lead expired normally")
	ok(DR.leftEarly[k] ~= nil, "DR.leftEarly survives lead expiry")
	eq(#DR.LeftEarlyList(), 1, "Left before the summon row reappears after lead expiry")

	-- 23 minutes after leaving (still within 30m): a Trade summon request is still held as a lead
	w:advance(20 * 60)
	sayInTrade(w, faction, "Dan Moss", "WTB summon to Undercity")
	eq(invitesTo(w, "Dan Moss"), 1, "not auto-reinvited from Trade summon request at 23m")
	eq(DR.customers[k] and DR.customers[k].state, "lead", "Trade summon request held as lead")
	ok(DR.leftEarly[k] ~= nil, "DR.leftEarly still intact")

	-- (3.0.0) their own whisper is a rider again, once: leaving a second time holds the whispers too
	w:botWhisper("Dan Moss", d, "WTB summon to Undercity for 1g")
	w:advance(4)
	eq(invitesTo(w, "Dan Moss"), 2, "their own whisper: invited again")
	eq(DR.customers[k] and DR.customers[k].state, "joined", "a rider again")
	w:leave("Dan Moss")
	w:advance(2)
	ok(DR.leftEarly[k] ~= nil, "recorded again")
	w:botWhisper("Dan Moss", d, "WTB summon to Undercity for 1g")
	w:advance(4)
	eq(invitesTo(w, "Dan Moss"), 2, "not auto-reinvited from a whisper request after leaving twice within 30m")
	eq(DR.customers[k] and DR.customers[k].state, "lead", "whisper request still held as lead")
	ok(DR.leftEarly[k] ~= nil, "DR.leftEarly still intact after whisper")

	-- Also check an invite decliner: recorded in leftEarly and held as lead on subsequent request
	w:addBot("Cal Decliner", { spot = "Orgrimmar", declines = true, faction = faction })
	w:botWhisper("Cal Decliner", d, "summon pls")
	w:advance(4)
	local ck = W.Key("Cal Decliner")
	eq(invitesTo(w, "Cal Decliner"), 1, "initial invite sent to Cal")
	ok(DR.leftEarly[ck] ~= nil, "decliner recorded in DR.leftEarly")
	w:player("Cal Decliner").declines = false
	w:player("Cal Decliner").acceptsInvites = true
	w:botWhisper("Cal Decliner", d, "summon pls")
	w:advance(4)
	eq(invitesTo(w, "Cal Decliner"), 2, "decliner who whispers again is invited again, once")
	eq(DR.customers[ck] and DR.customers[ck].state, "joined", "decliner joined this time")
	w:leave("Cal Decliner")
	w:advance(2)
	w:botWhisper("Cal Decliner", d, "summon pls")
	w:advance(4)
	eq(invitesTo(w, "Cal Decliner"), 2, "decliner is not auto-reinvited a second time within 30m")
	eq(DR.customers[ck] and DR.customers[ck].state, "lead", "decliner held as lead")
	ok(DR.leftEarly[ck] ~= nil, "decliner leftEarly preserved")

	-- Also check a price whisper (DR.Lead directly) followed by a summon request: DR.Lead must not clear leftEarly
	local pk = joinAndLeaveEarly(w, d, faction, "Pat Price")
	w:botWhisper("Pat Price", d, "how much?")
	w:advance(2)
	eq(DR.customers[pk] and DR.customers[pk].state, "lead", "price question creates a lead")
	ok(DR.leftEarly[pk] ~= nil, "price-question lead did not clear DR.leftEarly")
	w:botWhisper("Pat Price", d, "summon pls")
	w:advance(4)
	eq(invitesTo(w, "Pat Price"), 2, "follow-up summon whisper: invited again, once")
	w:leave("Pat Price")
	w:advance(2)
	w:botWhisper("Pat Price", d, "how much?")
	w:advance(2)
	eq(DR.customers[pk] and DR.customers[pk].state, "lead", "price question creates a lead again")
	ok(DR.leftEarly[pk] ~= nil, "price-question lead did not clear DR.leftEarly the second time either")
	w:botWhisper("Pat Price", d, "summon pls")
	w:advance(4)
	eq(invitesTo(w, "Pat Price"), 2, "follow-up summon whisper not auto-invited after leaving twice")
	eq(DR.customers[pk] and DR.customers[pk].state, "lead", "still held as a lead")

	-- Direct DR.NextWaiting guard: a non-manual queued customer with active leftEarly is skipped, manual is picked
	local qAuto = DR.Create("Ian Queued", "queued", "whisper")
	DR.leftEarly[qAuto.key] = { key = qAuto.key, name = "Ian Queued", at = d.env.GetTime(), why = "left" }
	eq(DR.NextWaiting(), nil, "DR.NextWaiting skips non-manual queued customer with active leftEarly")
	qAuto.source = "manual"
	eq(DR.NextWaiting(), qAuto, "DR.NextWaiting picks manual queued customer even if leftEarly was set")
	DR.Remove(qAuto, "drop")
	DR.leftEarly[qAuto.key] = nil

	T.clean(w)
end)

test("recent leaver: driver manual invite invites normally and clears leftEarly", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, _, DR, faction = setupDriver(w)
	local k = joinAndLeaveEarly(w, d, faction, "Bea Lane")

	sayInTrade(w, faction, "Bea Lane", "WTB port to Undercity")
	eq(invitesTo(w, "Bea Lane"), 1, "held before manual click")
	local lead = DR.customers[k]
	eq(lead and lead.state, "lead", "Bea is a lead")
	ok(DR.leftEarly[k] ~= nil, "leftEarly present while a lead")

	-- Driver manually invites the lead
	DR.Invite(lead)
	w:advance(4)
	eq(invitesTo(w, "Bea Lane"), 2, "manual invite sent the group invitation")
	local joined = DR.customers[k]
	eq(joined and joined.state, "joined", "Bea joined after manual invite")
	eq(DR.leftEarly[k], nil, "manual invite cleared DR.leftEarly")

	-- Completing a paid ride does not re-add leftEarly, so a later request auto-invites normally
	DR.Apply("PAID", d.W.myKey, "Bea Lane", DR.Due(joined), "m")
	DR.Apply("THX", ME, "Bea Lane")
	w:advance(1)
	w:leave("Bea Lane")
	w:advance(3)
	eq(DR.customers[k], nil, "completed ride removed after leaving")
	eq(DR.leftEarly[k], nil, "paid departure is not leftEarly")
	eq(#DR.LeftEarlyList(), 0, "not listed in Left before the summon")

	w:botWhisper("Bea Lane", d, "summon pls")
	w:advance(4)
	eq(invitesTo(w, "Bea Lane"), 3, "subsequent request after completed manual ride auto-invites normally")
	T.clean(w)
end)

test("recent leaver: automatic requests auto-invite again once the 30-minute window expires", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, W, DR, faction = setupDriver(w)
	local k = joinAndLeaveEarly(w, d, faction, "Eve Late")

	-- Advance past DR.LEFT_EARLY_KEEP (30 minutes)
	w:advance(DR.LEFT_EARLY_KEEP + 5)
	eq(DR.leftEarly[k], nil, "leftEarly expired after 30 minutes")

	sayInTrade(w, faction, "Eve Late", "WTB port to Undercity")
	eq(invitesTo(w, "Eve Late"), 2, "auto-invited again from Trade after 30-minute window expired")
	eq(DR.customers[k] and DR.customers[k].state, "joined", "Eve joined normally")

	-- Direct DR.Request also checks expiration even before QueueTick prunes an expired entry
	w:addBot("Gus Clock", { spot = "Orgrimmar", acceptsInvites = true, acceptsSummon = false, faction = faction })
	local gk = W.Key("Gus Clock")
	DR.leftEarly[gk] = { key = gk, name = "Gus Clock", at = d.env.GetTime() - DR.LEFT_EARLY_KEEP - 1, why = "left" }
	local made = DR.Request("Gus Clock", "whisper", "summon pls")
	w:advance(3)
	ok(made ~= nil, "expired leftEarly entry does not hold DR.Request even before QueueTick")
	eq(DR.leftEarly[gk], nil, "expired leftEarly entry pruned on request")
	eq(invitesTo(w, "Gus Clock"), 1, "Gus invited normally")

	T.clean(w)
end)

test("recent leaver: customers who did not leave early auto-invite normally", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, W, DR, faction = setupDriver(w)

	sayInTrade(w, faction, "Fay Normal", "WTB port to Undercity")
	eq(invitesTo(w, "Fay Normal"), 1, "normal Trade portal customer auto-invited")
	eq(DR.customers[W.Key("Fay Normal")] and DR.customers[W.Key("Fay Normal")].state, "joined", "Fay joined")

	w:addBot("Hal Normal", { spot = "Orgrimmar", acceptsInvites = true, acceptsSummon = false, faction = faction })
	w:botWhisper("Hal Normal", d, "summon pls")
	w:advance(4)
	eq(invitesTo(w, "Hal Normal"), 1, "normal whisper customer auto-invited")
	eq(DR.customers[W.Key("Hal Normal")] and DR.customers[W.Key("Hal Normal")].state, "joined", "Hal joined")

	T.clean(w)
end)

test("recent leaver: auto-reply skips recent early leavers in Trade, allows manual reply, and resumes after 30m or for non-leavers", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, W, DR, faction = setupDriver(w)
	DR.opts().autoReply = true

	-- 1. Recent early leaver asking for a portal in Trade (autoPublic on): no auto-reply whisper
	local dk = joinAndLeaveEarly(w, d, faction, "Dan Portal")
	w:advance(10)
	sayInTrade(w, faction, "Dan Portal", "WTB port to Undercity")
	eq(invitesTo(w, "Dan Portal"), 1, "portal asker not auto-reinvited")
	eq(#w:whispersTo("Dan Portal", "reply"), 0, "recent early leaver gets no auto-reply whisper on Trade portal ask")
	local canP, whyP = DR.CanReply("Dan Portal", true, false)
	eq(canP, false, "DR.CanReply refuses recent early leaver for portal")
	eq(whyP, "not served again yet", "DR.CanReply reports hold reason")
	ok(DR.leftEarly[dk] ~= nil, "DR.leftEarly still intact after Trade portal ask")

	-- 2. Recent early leaver asking for a summon in Trade with autoPublic off: no auto-reply whisper
	DR.opts().autoPublic = false
	local sk = joinAndLeaveEarly(w, d, faction, "Sam Off")
	w:advance(10)
	sayInTrade(w, faction, "Sam Off", "WTB summon to Undercity")
	eq(invitesTo(w, "Sam Off"), 1, "not auto-reinvited with autoPublic off")
	eq(#w:whispersTo("Sam Off", "reply"), 0, "recent early leaver gets no auto-reply whisper with autoPublic off")
	local canS, whyS = DR.CanReply("Sam Off", false, false)
	eq(canS, false, "DR.CanReply refuses recent early leaver with autoPublic off")
	eq(whyS, "not served again yet", "DR.CanReply reports hold reason for summon ask")
	local leadS = DR.customers[sk]
	ok(leadS ~= nil and leadS.state == "lead", "Sam held as a lead")

	-- 3. Driver manual Reply on a held lead is still allowed
	local canMan = DR.CanManualReply(leadS)
	eq(canMan, true, "driver can still manually reply to a recent early leaver lead")
	local sentMan = DR.ManualReply(leadS)
	eq(sentMan, true, "manual reply sends when driver clicks it")
	eq(#w:whispersTo("Sam Off", "reply"), 1, "manual reply delivered one whisper")

	-- 4. Non-leaver asking in Trade with autoPublic off gets normal auto-reply whisper
	w:advance(10)
	sayInTrade(w, faction, "Nora Normal", "WTB summon to Undercity")
	eq(#w:whispersTo("Nora Normal", "reply"), 1, "non-leaver gets normal auto-reply whisper in Trade")

	-- 5. After 30-minute window expires, former early leaver gets normal auto-reply whisper again
	w:advance(DR.LEFT_EARLY_KEEP + 10)
	eq(DR.leftEarly[dk], nil, "Dan leftEarly expired after 30 minutes")
	sayInTrade(w, faction, "Dan Portal", "WTB port to Undercity")
	eq(#w:whispersTo("Dan Portal", "reply"), 1, "former early leaver gets auto-reply whisper after 30m expiry")

	-- 6. Direct DR.CanReply prunes an expired leftEarly entry even before QueueTick runs
	w:addBot("Otto Clock", { spot = "Orgrimmar", acceptsInvites = true, acceptsSummon = false, faction = faction })
	local okKey = W.Key("Otto Clock")
	DR.leftEarly[okKey] = { key = okKey, name = "Otto Clock", at = d.env.GetTime() - DR.LEFT_EARLY_KEEP - 1, why = "left" }
	w:advance(10)
	local canO = DR.CanReply("Otto Clock", false, false)
	eq(canO, true, "expired leftEarly entry does not block DR.CanReply even before QueueTick")
	eq(DR.leftEarly[okKey], nil, "expired leftEarly entry pruned by DR.CanReply")

	T.clean(w)
end)
