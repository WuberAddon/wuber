-- Tests for 2.6.3 fix step 06: lab/WuberLab/NetWatch.lua
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
H.ADDONS.WuberLab = LAB_DIR

local function setup(opts)
	opts = opts or {}
	local w = newWorld({})
	local addons = opts.addons or { "Wuber", "WuberLab" }
	local c = w:addClient(opts.name or "Anita Lift", {
		spot = opts.spot or "Orgrimmar",
		class = opts.class or "WARLOCK",
		level = 60,
		money = 100000,
		faction = opts.faction or "Horde",
		addons = addons,
		allowMissing = opts.allowMissing,
		prepare = opts.prepare,
	})
	settle(w)
	if not opts.noPassive then
		c.ns.WuberLab.GameFacts.StartPassive(true)
	end
	return w, c, function() clean(w) end
end

-- (17 Dec 2026, lab/WuberLab/ChanGuard.lua) a roster read or a join of the Lab is a channel test: on the live game it runs only after /lab chantests on
local function chanTestsOn(c) c.env.WuberLabChanGuard.setSwitch(true) end

local function lines(c, kind, part)
	local db = c.env.WuberLabDB
	local ch = db and db.chars and db.chars[c.player.name]
	local out = {}
	for _, l in ipairs(ch and ch.lines or {}) do
		local k, rest = l:match("^[%d%.]+|[^|]*|([^|]*)|(.*)$")
		if (not kind or k == kind) and (not part or rest:find(part, 1, true)) then
			out[#out + 1] = rest
		end
	end
	return out
end

local function facts(c, id)
	local f = c.env.WuberLabDB and c.env.WuberLabDB.facts or {}
	return f[id] or {}
end

local function findButtonIn(frame, label)
	if not frame or type(frame.GetChildren) ~= "function" then return nil end
	for _, child in ipairs({ frame:GetChildren() }) do
		if (not child.GetObjectType or child:GetObjectType() == "Button") and type(child.GetRegions) == "function" then
			for _, reg in ipairs({ child:GetRegions() }) do
				if reg.GetText and reg:GetText() == label then return child end
			end
		end
		local found = findButtonIn(child, label)
		if found then return found end
	end
	return nil
end

local function findPanelButton(c, label)
	c.ns.WuberLab.GameFacts.Open()
	local b = findButtonIn(c.env.WuberLabFactsPanel, label)
	if b then c:scrollIntoView(b) end -- the list is longer than its window: the player turns the wheel before the click
	return b
end

local function setChannelList(c, idx, name, off)
	c.env.GetChannelList = function()
		if not idx or idx == 0 then return end
		return idx, name, off
	end
	c.env.GetChannelName = function(q)
		if type(q) == "string" and name and q:lower() == name:lower() and idx and idx > 0 then
			return idx, name, 0, false
		end
		return 0, nil, 0, false
	end
end

test("lab 263fix netwatch: channel notice writes chan line with off flag and ignores other channels", function()
	local w, c, done = setup()
	setChannelList(c, 6, "WuberNet", true)
	c:fire("CHAT_MSG_CHANNEL_NOTICE", "NOT_ALLOWED_IN_CHANNEL", "", "", "6. WuberNet", "", "", 0, 6, "WuberNet")
	local l1 = lines(c, "chan", "WuberNet index=6 off=true notice=NOT_ALLOWED_IN_CHANNEL")
	eq(#l1, 1, "NOT_ALLOWED_IN_CHANNEL writes chan line with off=true")

	setChannelList(c, 6, "WuberNet", false)
	c:fire("CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "6. WuberNet", "", "", 0, 6, "WuberNet")
	local l2 = lines(c, "chan", "WuberNet index=6 off=false notice=YOU_CHANGED")
	eq(#l2, 1, "YOU_CHANGED writes chan line with off=false")

	local before = #lines(c, "chan", "off=")
	c:fire("CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "1. General", "", "", 0, 1, "General")
	eq(#lines(c, "chan", "off="), before, "notice for another channel writes no channel-state line")
	done()
end)

test("lab 263fix netwatch: 60s ticker logs only on flag change and LeaveChannelByName logs rejoin", function()
	local w, c, done = setup()
	c.ns.Wuber.net.rejoined = true
	setChannelList(c, 6, "WuberNet", true)
	c:fire("CHAT_MSG_CHANNEL_NOTICE", "NOT_ALLOWED_IN_CHANNEL", "", "", "6. WuberNet", "", "", 0, 6, "WuberNet")
	local atStart = #lines(c, "chan", "WuberNet index=")
	w:advance(185)
	eq(#lines(c, "chan", "WuberNet index="), atStart, "unchanged flag for 3 minutes writes no new line")

	setChannelList(c, 6, "WuberNet", false)
	w:advance(65)
	eq(#lines(c, "chan", "WuberNet index=6 off=false"), 1, "changed flag writes one line within a minute")

	-- (the NOT_ALLOWED_IN_CHANNEL above makes Wuber itself leave and join WuberNet again, Net.Base joinRefused: that
	-- leave of OUR channel is logged by the hook, so only the lines added from here on are the other channel's)
	eq(#lines(c, "chan", "WuberNet rejoin: left, off-before=true why=refused"), 1, "Wuber's own repair of the refused join is logged, once, with why")
	eq(#lines(c, "chan", "rejoin: left"), 1, "one rejoin line for that repair") -- (2.6.5: the refused-sends repair shares it, no second line)
	local leftBefore = #lines(c, "chan", "rejoin: left")
	c.env.LeaveChannelByName("General")
	eq(#lines(c, "chan", "rejoin: left"), leftBefore, "LeaveChannelByName of other channel writes nothing")

	c.env.LeaveChannelByName("WuberNet")
	eq(#lines(c, "chan", "WuberNet rejoin: left, off-before=false why=other"), 1, "LeaveChannelByName of WuberNet writes rejoin: left")
	w:advance(16)
	eq(#lines(c, "chan", "rejoin: off-before=false off-now=false"), 1, "15s later writes off-before/off-now line")
	done()
end)

test("lab 263fix netwatch: rejoin-watch logs joined, 80s false reasons, rule true, and FindLog", function()
	local cases = {
		{ name = "net.rejoined", prep = function(W) W.net.rejoined = true end, want = "net.rejoined" },
		{ name = "rejoinAt", prep = function(W, t) W.fallback.rejoinAt = t end, want = "rejoinAt" },
		{ name = "chanOthersAt within 300", prep = function(W, t) W.fallback.chanOthersAt = t - 10 end, want = "chanOthersAt" },
		{ name = "not a rider", prep = function(W) end, want = "not a rider" },
		{ name = "pingAt never", prep = function(W) W.fallback.pingAt = nil end, want = "pingAt never" },
		{ name = "pingAt before joinedAt", prep = function(W, t) W.fallback.pingAt = t - 5 end, want = "pingAt before joinedAt" },
		{ name = "chanOthersAt >= joinedAt", prep = function(W, t) W.fallback.chanOthersAt = t + 1 end, want = "chanOthersAt" },
		{ name = "InCombat", prep = function(W) W.InCombat = function() return true end end, want = "InCombat" },
	}
	for _, cs in ipairs(cases) do
		local w, c, done = setup()
		local W = c.ns.Wuber
		local t = c.env.GetTime()
		W.net.rejoined = false
		W.InCombat = function() return false end
		W.fallback.joinedAt = t
		W.fallback.pingAt = t + 1
		W.fallback.rejoinAt = nil
		W.fallback.chanOthersAt = nil
		if cs.name == "not a rider" then c.ns.Wuber.Drive.SetOpen(true) else cs.prep(W, t) end
		setChannelList(c, 6, "WuberNet", true)
		c:fire("CHAT_MSG_CHANNEL_NOTICE", "NOT_ALLOWED_IN_CHANNEL", "", "", "6. WuberNet", "", "", 0, 6, "WuberNet")
		eq(#lines(c, "chan", "rejoin-watch joined"), 1, cs.name .. ": joined line written")
		w:advance(85)
		local l80 = lines(c, "chan", "rejoin-watch 80s: rule (b) false because")
		eq(#l80, 1, cs.name .. ": 80s line written")
		ok(l80[1]:find(cs.want, 1, true) ~= nil, cs.name .. ": names " .. cs.want .. " in " .. l80[1])
		done()
	end

	-- All true -> rule (b) true
	do
		local w, c, done = setup()
		local W = c.ns.Wuber
		local t = c.env.GetTime()
		W.net.rejoined = false
		W.DriverBeacon = function() return nil end
		W.InCombat = function() return false end
		W.fallback.joinedAt = t
		W.fallback.pingAt = t + 1
		W.fallback.rejoinAt = nil
		W.fallback.chanOthersAt = nil
		setChannelList(c, 6, "WuberNet", true)
		c:fire("CHAT_MSG_CHANNEL_NOTICE", "NOT_ALLOWED_IN_CHANNEL", "", "", "6. WuberNet", "", "", 0, 6, "WuberNet")
		w:advance(85)
		local l80 = lines(c, "chan", "rejoin-watch 80s:")
		eq(#l80, 1, "all true: 80s line written")
		ok(l80[1]:find("rule (b) true", 1, true) ~= nil, "all true: says rule (b) true in " .. l80[1])
		W.FindLog.Channel("rejoin", "isolated")
		eq(#lines(c, "chan", "rejoin isolated index=6 off=true"), 1, "FindLog rejoin isolated copied with flag before")
		w:advance(16)
		eq(#lines(c, "chan", "rejoin isolated 15s index=6 off=true"), 1, "FindLog rejoin isolated copied 15s after")
		done()
	end

	-- No Wuber -> no line and no fault
	do
		local w, c, done = setup({ addons = { "WuberLab" }, allowMissing = true })
		w:advance(90)
		eq(#lines(c, "chan", "rejoin-watch"), 0, "no Wuber: no rejoin-watch line")
		eq(#lines(c, "laberr"), 0, "no Wuber: no lab fault")
		done()
	end
end)

test("lab 263fix netwatch: member count once a minute when off=false, skipped when off=true, once when no call", function()
	local w, c, done = setup()
	chanTestsOn(c)
	c.env.GetChannelRosterInfo = function(idx, i)
		if idx == 6 and i <= 42 then return "Player" .. i, false end
		return nil
	end
	setChannelList(c, 6, "WuberNet", true)
	w:advance(65)
	eq(#lines(c, "chan", "members="), 0, "off=true skips member count")

	setChannelList(c, 6, "WuberNet", false)
	w:advance(65)
	eq(#lines(c, "chan", "WuberNet members=42 via GetChannelRosterInfo"), 1, "off=false logs member count")
	done()

	local w2, c2, done2 = setup()
	chanTestsOn(c2)
	c2.env.GetChannelRosterInfo = nil
	if c2.env.C_ChatInfo then c2.env.C_ChatInfo.GetChannelRosterInfo = nil end
	c2.env.GetNumChannelMembers = nil
	setChannelList(c2, 6, "WuberNet", false)
	w2:advance(190)
	eq(#lines(c2, "chan", "WuberNet members: no such call"), 1, "missing member calls logs no such call exactly once in 3 minutes")
	done2()
end)

test("lab 263fix netwatch: counter lines every 5 min and at logout, with and without results and Wuber", function()
	local w, c, done = setup()
	local W = c.ns.Wuber
	W.net.sent = 17
	W.net.results = { WHISPER = { ["0"] = 12, ["3"] = 2 }, CHANNEL = { ["0"] = 5 } }
	w:advance(305)
	local ch0 = W.net.results and W.net.results.CHANNEL and W.net.results.CHANNEL["0"]
	ok(type(ch0) == "number" and ch0 >= 5, "CHANNEL 0 count >= 5: " .. tostring(ch0))
	local nl = lines(c, "net", "results CHANNEL 0=" .. tostring(ch0) .. " WHISPER 0=12 3=2")
	eq(#nl, 1, "5 min tick writes net line with sorted results")
	ok(nl[1]:find("sent=" .. tostring(W.net.sent) .. " ", 1, true) ~= nil, "net line has W.net.sent: " .. nl[1])

	W.net.results = nil
	c:fire("PLAYER_LOGOUT")
	local nl2 = lines(c, "net", "no result table")
	eq(#nl2, 1, "logout writes net line with no result table when results is nil")
	local f = facts(c, "NETWATCH")
	ok(#f >= 1, "NETWATCH fact recorded")
	done()

	local w2, c2, done2 = setup({ addons = { "WuberLab" }, allowMissing = true })
	w2:advance(305)
	eq(#lines(c2, "net", "no Wuber"), 1, "no Wuber logs no Wuber")
	eq(#lines(c2, "laberr"), 0, "no Wuber logs no lab fault")
	done2()
end)

test("lab 263fix netwatch: push line counts 330s riders and 60s D whispers, ignores community channel", function()
	local w, c, done = setup()
	local W = c.ns.Wuber
	local t = c.env.GetTime()
	setChannelList(c, 6, "WuberNet", false)
	W.fallback.riders = {
		["a"] = { at = t - 10 },
		["b"] = { at = t - 331 },
	}
	c.env.C_ChatInfo.SendAddonMessage(W.PREFIX, "D~1~2~3~4~5~6~7~open~9", "CHANNEL", 6)
	eq(#lines(c, "push", "open -> 1 riders asked in the last 330 s"), 1, "first open beacon writes rider count (331s ignored)")

	c.env.C_ChatInfo.SendAddonMessage(W.PREFIX, "D~1~2~3~4~5~6~7~open~9", "CHANNEL", 6)
	eq(#lines(c, "push", "->"), 1, "same state again writes nothing")

	c.env.C_ChatInfo.SendAddonMessage(W.PREFIX, "D~1~2~3~4~5~6~7~D~9", "WHISPER", "Bob")
	c.env.C_ChatInfo.SendAddonMessage(W.PREFIX, "D~1~2~3~4~5~6~7~D~9", "WHISPER", "Sue")
	w:advance(62)
	eq(#lines(c, "push", "open: 2 D W> went out in the 60 s since"), 1, "60s later logs D W> count")

	c.env.C_ChatInfo.SendAddonMessage(W.PREFIX, "D~1~2~3~4~5~6~7~busy~9", "CHANNEL", 9)
	eq(#lines(c, "push", "busy ->"), 0, "D to non-WuberNet channel index writes nothing")
	done()
end)

test("lab 263fix netwatch: nf attributes SendAddonMessage, GuildInvite, SendChatMessage, and 16s expiry", function()
	local w, c, done = setup()
	c.env.C_ChatInfo.SendAddonMessage("FGI", "hi", "WHISPER", "TargetOne-Realm")
	w:advance(3)
	c:fire("CHAT_MSG_SYSTEM", "No player named 'TargetOne' is currently playing.")
	eq(#lines(c, "nf", "TargetOne / after prefix FGI"), 1, "3s after FGI whisper names prefix FGI")

	c.env.C_ChatInfo.SendAddonMessage("EGI", "hi", "WHISPER", "TargetTwo")
	w:advance(16)
	c:fire("CHAT_MSG_SYSTEM", "No player named 'TargetTwo' is currently playing.")
	eq(#lines(c, "nf", "TargetTwo / nothing seen"), 1, "16s old whisper says nothing seen")

	if c.env.C_GuildInfo and c.env.C_GuildInfo.Invite then
		c.env.C_GuildInfo.Invite("TargetThree")
		w:advance(2)
		c:fire("CHAT_MSG_SYSTEM", "No player named 'TargetThree' is currently playing.")
		eq(#lines(c, "nf", "TargetThree / after a guild invite"), 1, "GuildInvite names a guild invite")
	end

	w.restricted = false
	c.env.SendChatMessage("hi", "WHISPER", nil, "TargetFour")
	w:advance(2)
	c:fire("CHAT_MSG_SYSTEM", "No player named 'TargetFour' is currently playing.")
	eq(#lines(c, "nf", "TargetFour / after chat"), 1, "SendChatMessage whisper names chat")

	c:fire("CHAT_MSG_SYSTEM", "No player named 'TargetFive' is currently playing.")
	eq(#lines(c, "nf", "TargetFive / nothing seen"), 1, "no whisper seen says nothing seen")

	c:fire("PLAYER_LOGOUT")
	local tot = lines(c, "nf", "nf totals:")
	eq(#tot, 1, "logout writes nf totals")
	ok(not tot[1]:find("Target", 1, true), "nf totals holds no player names")
	done()
end)

test("lab 263fix netwatch: hooks preserve arguments and return values", function()
	local seenArgs
	local w, c, done = setup({
		noPassive = true,
		prepare = function(env)
			env.C_ChatInfo.SendAddonMessage = function(p, t, ch, tgt)
				seenArgs = { p, t, ch, tgt }
				return 0, "ok"
			end
			env.C_GuildInfo = env.C_GuildInfo or {}
			env.C_GuildInfo.Invite = function(name)
				return "invited:" .. tostring(name)
			end
		end,
	})
	c.ns.WuberLab.GameFacts.StartPassive(true)
	local r1, r2 = c.env.C_ChatInfo.SendAddonMessage("FGI", "payload", "WHISPER", "Bob")
	eq(seenArgs[1], "FGI", "SendAddonMessage arg1 preserved")
	eq(seenArgs[4], "Bob", "SendAddonMessage arg4 preserved")
	eq(r1, 0, "SendAddonMessage return1 preserved")
	eq(r2, "ok", "SendAddonMessage return2 preserved")

	local g1 = c.env.C_GuildInfo.Invite("Sue")
	eq(g1, "invited:Sue", "C_GuildInfo.Invite return preserved")
	done()
end)

test("lab 263fix netwatch: realm, normalized realm, restricted flag, active flag, channel send result, and notice text", function()
	local w, c, done = setup({
		noPassive = true,
		prepare = function(env)
			env.GetRealmName = function() return "Test Realm" end
			env.GetNormalizedRealmName = function() return "TestRealm" end
			env.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted = function() return true end
			env.GetChannelDisplayInfo = function() return "WuberNet", false, false, 6, 10, false end
		end,
	})
	setChannelList(c, 6, "WuberNet", true)
	c.ns.WuberLab.GameFacts.StartPassive(true)
	eq(#lines(c, "chan", "realm=Test Realm normalized=TestRealm restricted=true"), 1, "logs realm, normalized realm, and restricted")

	c:fire("CHAT_MSG_CHANNEL_NOTICE", "NOT_ALLOWED_IN_CHANNEL", "", "", "6. WuberNet", "", "", 0, 6, "WuberNet")
	eq(#lines(c, "chan", "active=false"), 1, "logs GetChannelDisplayInfo active=false")
	eq(#lines(c, "chan", "notice NOT_ALLOWED_IN_CHANNEL chan=WuberNet"), 1, "logs raw channel notice text")

	c:fire("CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "1. General", "", "", 0, 1, "General")
	eq(#lines(c, "chan", "notice YOU_CHANGED chan=General"), 1, "logs notice text for other channels too")
	done()

	-- Missing AreOutgoingAddonChatMessagesRestricted and GetChannelDisplayInfo: nil-safe, no laberr
	local w2, c2, done2 = setup({
		noPassive = true,
		prepare = function(env)
			env.GetNormalizedRealmName = nil
			env.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted = nil
			env.GetChannelDisplayInfo = nil
		end,
	})
	c2.ns.WuberLab.GameFacts.StartPassive(true)
	eq(#lines(c2, "chan", "normalized=none restricted=none"), 1, "missing realm/restricted APIs handled nil-safely")
	eq(#lines(c2, "laberr"), 0, "no laberr when optional APIs are missing")
	done2()
end)

test("lab 263fix netwatch: probe button joins on 1st press, sends on 2nd, handles refused join, silent when unpressed", function()
	local w, c, done = setup()
	chanTestsOn(c)
	local btn = findPanelButton(c, "Channel probe")
	ok(btn ~= nil, "Channel probe button exists on panel")

	-- 10 minutes with no press: no join and no send of WLABN
	w:advance(600)
	local sentWlabn = 0
	for _, e in ipairs(w.addonLog or {}) do
		if e.prefix == "WLABN" then sentWlabn = sentWlabn + 1 end
	end
	eq(sentWlabn, 0, "no WLABN sent in 10 min without press")
	eq(c.env.GetChannelName("WuberLabNet"), 0, "WuberLabNet not joined without press")

	-- First press: joins WuberLabNet, sends nothing
	c:clickOn(btn)
	w:advance(3.5)
	local idx = c.env.GetChannelName("WuberLabNet")
	ok(idx > 0, "first press joined WuberLabNet")
	eq(#lines(c, "chan", "probe joined WuberLabNet"), 1, "probe joined line written")

	-- Second press: sends one WLABN message on CHANNEL at idx
	c:clickOn(btn)
	w:advance(1)
	local afterSend = 0
	for _, e in ipairs(w.addonLog or {}) do
		if e.prefix == "WLABN" and e.chatType == "CHANNEL" then afterSend = afterSend + 1 end
	end
	eq(afterSend, 1, "second press sends one WLABN CHANNEL message")
	eq(#lines(c, "chan", "probe sent"), 1, "probe sent line written")
	w:advance(15)
	eq(#lines(c, "chan", "probe echo="), 1, "15s later probe echo line written")
	done()

	-- Refused join (index 0): second press writes probe not in WuberLabNet and sends nothing
	local w2, c2, done2 = setup()
	chanTestsOn(c2)
	local btn2 = findPanelButton(c2, "Channel probe")
	c2.env.JoinTemporaryChannel = function() end
	c2.env.JoinChannelByName = function() end
	c2:clickOn(btn2)
	w2:advance(3.5)
	c2:clickOn(btn2)
	eq(#lines(c2, "chan", "probe not in WuberLabNet"), 1, "refused join second press writes probe not in WuberLabNet")
	local sent2 = 0
	for _, e in ipairs(w2.addonLog or {}) do
		if e.prefix == "WLABN" then sent2 = sent2 + 1 end
	end
	eq(sent2, 0, "refused join second press sends nothing")
	done2()
end)
