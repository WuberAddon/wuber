-- Tests of Drive summon callout in group chat (party/raid). Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local DAN, EVA = "Dan Miller", "Eva West"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function crewSaved(me, names, captain)
	local crew = {}
	for _, n in ipairs(names) do
		if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
	end
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

local function press(c)
	local b = c.env.WuberDriveButton
	ok(b and H.visible(b), c.player.name .. ": the big button")
	return c:clickOn(b)
end

local function setupSellParty()
	local w = H.NewWorld({ restricted = true })
	local names = { ANA, BEA, CAL }
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(ANA, names, ANA) } })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(BEA, names, ANA) } })
	local cal = w:addClient(CAL, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(CAL, names, ANA) } })
	w:group(names)
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	w:advance(2)
	return w, ana, bea, cal
end

local function setupSellRaid()
	local w = H.NewWorld({ restricted = true })
	local names = { ANA, BEA, CAL }
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(ANA, names, ANA) } })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(BEA, names, ANA) } })
	local cal = w:addClient(CAL, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(CAL, names, ANA) } })
	local members = { ANA, BEA, CAL }
	for i = 1, 3 do
		local n = "Guard G" .. i
		w:addBot(n, { spot = SPOT, class = "WARRIOR" })
		members[#members + 1] = n
	end
	w:group(members) -- 6 members -> raid
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	w:advance(2)
	return w, ana, bea, cal
end

local function calloutPosts(w, from)
	local out = {}
	for _, p in ipairs(w.groupPosts or {}) do
		if not from or p.from == from then out[#out + 1] = p end
	end
	return out
end

local function badChannelPosts(w, from)
	local out = {}
	for _, e in ipairs(w.chatPosts or {}) do
		local k = e.kind or e.chatType
		if (k == "SAY" or k == "YELL" or k == "CHANNEL") and (not from or e.from == from) then
			out[#out + 1] = e
		end
	end
	return out
end

test("drive.callout: setting is OFF by default and sends nothing in party or raid", function()
	local w, ana = setupSellParty()
	local DR = ana.W.Drive
	eq(DR.Opt("summonCallout"), false, "default OFF")
	eq(DR.CleanOpt("summonCallout", "yes"), false, "non-boolean cleans to default false")
	eq(DR.CleanOpt("summonCallout", true), true, "boolean true accepted")
	eq(DR.SummonCalloutLine(DAN), nil, "helper returns nil when OFF")
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local p = DR.Plan()
	ok(p.macrotext and not p.macrotext:find("/p ", 1, true) and not p.macrotext:find("/ra ", 1, true), "no group line in macro when OFF")
	press(ana)
	w:advance(1.5)
	eq(#calloutPosts(w, ANA), 0, "no party/raid chat posted when OFF")
	T.clean(w)
end)

test("drive.callout: normal ride flow in PARTY sends /p Summoning <name>, please click the portal!", function()
	local w, ana = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonCallout", true)
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local p = DR.Plan()
	ok(p.callout == true, "plan flags callout")
	ok(p.macrotext and p.macrotext:find("/p Summoning Dan, please click the portal!", 1, true), "macro has /p callout: " .. tostring(p.macrotext))
	press(ana)
	w:advance(1.5)
	local posts = calloutPosts(w, ANA)
	eq(#posts, 1, "exactly one party chat line posted")
	eq(posts[1].kind, "PARTY", "sent to PARTY channel")
	eq(posts[1].text, "Summoning Dan, please click the portal!", "exact party callout wording")
	eq(#badChannelPosts(w, ANA), 0, "never posts to SAY/YELL/CHANNEL")
	T.clean(w)
end)

test("drive.callout: normal ride flow in RAID sends /ra Summoning <name>, please click the portal!", function()
	local w, ana = setupSellRaid()
	local DR = ana.W.Drive
	DR.SetOpt("summonCallout", true)
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local p = DR.Plan()
	ok(p.callout == true, "plan flags callout in raid")
	ok(p.macrotext and p.macrotext:find("/ra Summoning Dan, please click the portal!", 1, true), "macro has /ra callout: " .. tostring(p.macrotext))
	ok(not p.macrotext:find("/p ", 1, true), "never /p when in a raid")
	press(ana)
	w:advance(1.5)
	local posts = calloutPosts(w, ANA)
	eq(#posts, 1, "exactly one raid chat line posted")
	eq(posts[1].kind, "RAID", "sent to RAID channel")
	eq(posts[1].text, "Summoning Dan, please click the portal!", "exact raid callout wording")
	T.clean(w)
end)

test("drive.callout: raid mode sends callout once without duplicating raidclick", function()
	local w = H.NewWorld({})
	local LEA, DRU = "Lea Dorn", "Dru Oak"
	w:addBot(LEA, { spot = SPOT, class = "WARRIOR" })
	local dru = w:addClient(DRU, { spot = SPOT, class = "DRUID" })
	local cal = w:addClient(CAL, { spot = SPOT, class = "WARLOCK" })
	local names = { LEA, DRU, CAL }
	for i = 1, 5 do
		local n = "Raider R" .. i
		w:addBot(n, { spot = "Orgrimmar", class = "WARRIOR" })
		names[#names + 1] = n
	end
	w:group(names)
	w:setAssist(DRU, true)
	T.settle(w)
	ok(dru.W.Drive.SetMode("raid"))
	ok(dru.W.Drive.RaidPick(CAL, true))
	w:advance(1)
	cal.W.Drive.AnswerOffer(DRU, true)
	w:advance(3)
	ok(dru.W.Drive.SetOpen(true), "Start raid summons")
	w:advance(2)
	-- Enable summonCallout while raidclick is also ON (default)
	cal.W.Drive.SetOpt("summonCallout", true)
	eq(cal.W.Drive.Opt("raidclick"), true, "raidclick is still ON")
	ok(dru.W.Drive.RaidAdd("Raider R1"), "R1 queued")
	w:advance(3)
	local p = cal.W.Drive.Plan()
	ok(p.callout == true, "raid plan uses summonCallout")
	ok(p.macrotext and p.macrotext:find("/ra Summoning Raider, please click the portal!", 1, true), "macro has callout: " .. tostring(p.macrotext))
	ok(not p.macrotext:find("click the portal please", 1, true), "does not duplicate raidclick line")
	press(cal)
	w:advance(1.5)
	local posts = calloutPosts(w, CAL)
	eq(#posts, 1, "only ONE raid chat line posted on click (no double-post with raidclick)")
	eq(posts[1].kind, "RAID", "sent to RAID")
	eq(posts[1].text, "Summoning Raider, please click the portal!", "exact callout text")
	-- Retry within 20s in raid mode must NOT post callout OR fall back to raidclick
	cal.W.Drive.CastFinish(false)
	w:advance(1)
	local rk = key("Raider R1")
	if cal.W.Drive.raidRows and cal.W.Drive.raidRows[rk] then
		cal.W.Drive.raidRows[rk].state = "queued"
		cal.W.Drive.raidRows[rk].claimedBy = nil
	end
	w:advance(1)
	eq(cal.W.Drive.SummonCalloutLine("Raider R1"), nil, "raid mode suppresses repeat within 20s")
	local pRetry = cal.W.Drive.Plan()
	ok(not (pRetry.macrotext or ""):find("/ra ", 1, true), "retry within 20s in raid mode does not fall back to raidclick")
	T.clean(w)
end)

test("drive.callout: a mounted raid summoner with long lines still gets off the mount", function()
	local w = H.NewWorld({})
	local LEA, DRU = "Lea Dorn", "Dru Oak"
	w:addBot(LEA, { spot = SPOT, class = "WARRIOR" })
	local dru = w:addClient(DRU, { spot = SPOT, class = "DRUID" })
	local cal = w:addClient(CAL, { spot = SPOT, class = "WARLOCK" })
	local names = { LEA, DRU, CAL }
	for i = 1, 5 do
		local n = "Raider R" .. i
		w:addBot(n, { spot = "Orgrimmar", class = "WARRIOR" })
		names[#names + 1] = n
	end
	w:group(names)
	w:setAssist(DRU, true)
	T.settle(w)
	ok(dru.W.Drive.SetMode("raid"))
	ok(dru.W.Drive.RaidPick(CAL, true))
	w:advance(1)
	cal.W.Drive.AnswerOffer(DRU, true)
	w:advance(3)
	ok(dru.W.Drive.SetOpen(true), "Start raid summons")
	w:advance(2)
	-- (both kinds of group line: the callout, and the older "click the portal" line)
	for i, callout in ipairs({ true, false }) do
		local rider = "Raider R" .. i
		cal.W.Drive.SetOpt("summonCallout", callout)
		cal.W.Drive.SetTemplate("raidsum", string.rep("x", 145))
		cal.mounted = true
		ok(dru.W.Drive.RaidAdd(rider), rider .. " queued")
		w:advance(3)
		local p = cal.W.Drive.Plan()
		ok(p.summon ~= nil and p.macrotext:find("/cast ", 1, true), "casts")
		ok(p.macrotext:find("/dismount", 1, true), "gets off the mount: " .. p.macrotext)
		ok(#p.macrotext <= 255, "fits one macro")
		press(cal)
		w:advance(1.5)
		eq(cal.mounted, false, "off the mount")
		cal.W.Drive.CastFinish(true)
		w:advance(2)
	end
	T.clean(w)
end)

test("drive.callout: 20s per-rider cooldown, no retry spam, different rider allowed immediately", function()
	local w, ana = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonCallout", true)
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	press(ana)
	w:advance(0.5)
	-- While already casting, helper suppresses
	eq(DR.SummonCalloutLine(DAN), nil, "suppressed while already casting")
	-- Simulate cast interrupted/retried 5s later (within 20s)
	DR.cast = nil
	w:advance(5)
	eq(DR.SummonCalloutLine(DAN), nil, "suppressed for same rider within 20s (5.5s elapsed)")
	-- Different rider is allowed immediately!
	eq(DR.SummonCalloutLine(EVA), "/p Summoning Eva, please click the portal!", "different rider allowed immediately")
	-- Still suppressed at 19s
	w:advance(13)
	eq(DR.SummonCalloutLine(DAN), nil, "still suppressed at 18.5s")
	-- Allowed again after >= 20s
	w:advance(2)
	eq(DR.SummonCalloutLine(DAN), "/p Summoning Dan, please click the portal!", "allowed again after >= 20s")
	T.clean(w)
end)

test("drive.callout: suppressed in battleground, dungeon, raid instance, arena, and instance group chat", function()
	local w, ana = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonCallout", true)
	-- Open world works
	eq(DR.SummonCalloutLine(DAN), "/p Summoning Dan, please click the portal!", "open world party allowed")
	-- Battleground (pvp), dungeon (party), raid instance (raid), arena (arena)
	for _, kind in ipairs({ "pvp", "party", "raid", "arena" }) do
		ana.player.instance = kind
		eq(DR.SummonCalloutLine(DAN), nil, "suppressed in instance type: " .. kind)
	end
	ana.player.instance = nil
	eq(DR.SummonCalloutLine(DAN), "/p Summoning Dan, please click the portal!", "works again outside instance")
	-- Edge case: inInst == false but instType ~= "none" (e.g. scenario)
	local origInst = ana.env.IsInInstance
	ana.env.IsInInstance = function() return false, "scenario" end
	eq(DR.SummonCalloutLine(DAN), nil, "suppressed when instType ~= 'none' even if inInst is false")
	ana.env.IsInInstance = origInst
	-- Instance group chat (LE_PARTY_CATEGORY_INSTANCE = 2) even when IsInInstance is false
	local origIsInGroup = ana.env.IsInGroup
	ana.env.LE_PARTY_CATEGORY_INSTANCE = 2
	ana.env.IsInGroup = function(cat)
		if cat == 2 then return true end
		return origIsInGroup()
	end
	eq(DR.SummonCalloutLine(DAN), nil, "suppressed when IsInGroup(LE_PARTY_CATEGORY_INSTANCE) is true")
	-- Home group only (cat == 2 returns false)
	ana.env.IsInGroup = function(cat)
		if cat == 2 then return false end
		return origIsInGroup()
	end
	eq(DR.SummonCalloutLine(DAN), "/p Summoning Dan, please click the portal!", "allowed when not in instance group")
	-- Fallback category 2 when LE_PARTY_CATEGORY_INSTANCE is nil
	ana.env.LE_PARTY_CATEGORY_INSTANCE = nil
	ana.env.IsInGroup = function(cat) return cat == nil or cat == 2 end
	eq(DR.SummonCalloutLine(DAN), nil, "suppressed via fallback category 2 when LE_PARTY_CATEGORY_INSTANCE is nil")
	ana.env.IsInGroup = origIsInGroup
	ana.env.LE_PARTY_CATEGORY_INSTANCE = nil
	T.clean(w)
end)

test("drive.callout: Streaming hide names sends generic line with zero player name leak", function()
	local w, ana = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonCallout", true)
	ana.W.db.streamHide = true
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local p = DR.Plan()
	ok(p.callout == true, "plan flags callout with streamHide")
	ok(p.macrotext and p.macrotext:find("/p Summoning the next rider, please click the portal!", 1, true), "generic stream-safe line in macro")
	press(ana)
	w:advance(1.5)
	local posts = calloutPosts(w, ANA)
	eq(#posts, 1, "one party post")
	eq(posts[1].text, "Summoning the next rider, please click the portal!", "exact generic line")
	ok(not posts[1].text:find("Dan", 1, true), "zero player name leak")
	T.clean(w)
end)

test("drive.callout: solo sends nothing; never SAY, YELL, WHISPER, or public channels", function()
	local w = H.NewWorld({ restricted = true })
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK" })
	w:advance(1)
	local DR = ana.W.Drive
	DR.SetOpt("summonCallout", true)
	eq(DR.SummonCalloutLine(DAN), nil, "solo returns nil (never SAY/YELL/WHISPER/channel)")
	-- Even in a party, line starts strictly with /p or /ra
	w:addBot(BEA, { spot = SPOT, class = "WARRIOR" })
	w:group({ ANA, BEA })
	w:advance(1)
	local line = DR.SummonCalloutLine(DAN)
	ok(type(line) == "string" and line:sub(1, 3) == "/p ", "party uses /p only")
	T.clean(w)
end)

test("drive.callout: on a mount with a long greeting the callout goes, not the dismount", function()
	local function mounted(greeting)
		local w, ana = setupSellParty()
		local DR = ana.W.Drive
		DR.SetOpt("summonCallout", true)
		if greeting then DR.SetTemplate("greet", greeting) end
		w:addBot(DAN)
		w:botWhisper(DAN, ana, "summon pls")
		w:advance(3.5)
		ana.mounted = true
		w:advance(1.2)
		local p = DR.Plan()
		ok(p.summon ~= nil and p.greets == true, "greets and summons")
		ok(p.macrotext:find("/dismount", 1, true), "gets off the mount: " .. p.macrotext)
		ok(p.macrotext:find("/cast ", 1, true), "casts")
		press(ana)
		w:advance(1.5)
		eq(ana.mounted, false, "off the mount")
		local posts = #calloutPosts(w, ANA)
		T.clean(w)
		return posts
	end
	eq(mounted("Hi!"), 1, "a short greeting leaves room for the callout")
	eq(mounted(string.rep("x", 150)), 1, "a long one leaves room for the short callout")
	eq(mounted(string.rep("x", 172)), 0, "a longer one does not: the callout is left out")
end)

test("drive.callout: no room for the whole callout: a short one still names the rider, in the same click", function()
	local w, ana = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonCallout", true)
	local greeting = string.rep("x", 170)
	DR.SetTemplate("greet", greeting)
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local p = DR.Plan()
	ok(p.summon and p.greets and p.callout, "greeting, callout and summon in one click: " .. tostring(p.macrotext))
	ok(#p.macrotext <= 255, "in one macro: " .. #p.macrotext)
	press(ana)
	w:advance(1.5)
	local posts = calloutPosts(w, ANA)
	eq(#posts, 1, "one party line")
	eq(posts[1].text, "Summoning Dan", "in few words")
	ok(DR.cast ~= nil, "the summon is under way after this one click")
	local whispered = false
	for _, e in ipairs(w.whispers or {}) do
		if e.to == DAN and tostring(e.text):find(greeting, 1, true) then whispered = true end
	end
	ok(whispered, "and Dan has the whole greeting")
	-- names hidden for a stream: no name in the short one either
	DR.cast = nil
	ana.W.db.streamHide = true
	local long, short = DR.SummonCalloutLine(EVA)
	eq(long, "/p Summoning the next rider, please click the portal!", "the long one")
	eq(short, "/p Summoning", "the short one names nobody")
	T.clean(w)
end)

test("drive.callout: whatever the greeting's length, the callout never costs the greeting or the summon", function()
	local w, ana = setupSellParty()
	local DR = ana.W.Drive
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local kinds = { whole = 0, brief = 0, none = 0 }
	for _, mounted in ipairs({ false, true }) do
		ana.mounted = mounted
		for n = 90, DR.TEXT_MAX, 4 do
			DR.SetTemplate("greet", string.rep("x", n))
			DR.SetOpt("summonCallout", false)
			local off = DR.Plan()
			DR.SetOpt("summonCallout", true)
			local on = DR.Plan()
			local what = n .. " letters" .. (mounted and ", mounted" or "")
			ok(off.summon and off.greets, what .. ": greets and summons without the callout")
			ok(on.summon and on.greets, what .. ": and with it")
			ok(#on.macrotext <= 255, what .. ": one macro")
			-- the callout is one line more, and nothing else changes
			local rest, said = {}, nil
			for line in on.macrotext:gmatch("[^\n]+") do
				if line:find("^/p ") then said = line else rest[#rest + 1] = line end
			end
			eq(table.concat(rest, "\n"), off.macrotext, what .. ": the same lines")
			eq(on.callout == true, said ~= nil, what .. ": noted as called out only when it goes")
			local room = 255 - #off.macrotext - 1
			local whole, brief = "/p Summoning Dan, please click the portal!", "/p Summoning Dan"
			eq(said, room >= #whole and whole or room >= #brief and brief or nil, what .. ": the longest that fits in " .. room)
			local kind = said == whole and "whole" or said and "brief" or "none"
			kinds[kind] = kinds[kind] + 1
		end
	end
	for k, n in pairs(kinds) do ok(n > 0, "seen: " .. k) end
	ana.mounted = false
	T.clean(w)
end)

test("drive.callout: 255-char macro budget drops callout gracefully without breaking cast", function()
	local w, ana = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonCallout", true)
	-- The longest greeting (190 chars): not even the short callout fits, but greet + target + cast <= 255
	DR.SetTemplate("greet", string.rep("x", 190))
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local p = DR.Plan()
	ok(p.summon ~= nil, "summon still planned even when callout doesn't fit 255 chars")
	ok(p.macrotext and #p.macrotext <= 255, "macrotext within 255-char budget: " .. tostring(p.macrotext and #p.macrotext))
	ok(p.macrotext:find("/cast ", 1, true), "cast line preserved")
	ok(not p.callout, "callout dropped gracefully when over budget")
	T.clean(w)
end)

test("drive.callout: faked sim cast suppresses callout unless groupChat hook allows it", function()
	local w, ana = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonCallout", true)
	DR.SimHooks = { castLine = function() return "/stopmacro" end }
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local p1 = DR.Plan()
	ok(not p1.callout, "faked sim cast suppresses callout by default")
	DR.SimHooks.groupChat = function() return true end -- stub: real SimHooks.groupChat returns bool; fake game cannot toggle external sim hook
	local p2 = DR.Plan()
	ok(p2.callout == true, "faked sim cast allows callout when groupChat hook returns true")
	DR.SimHooks = nil
	T.clean(w)
end)

test("drive.callout: Settings UI row exists, defaults OFF, and toggles summonCallout", function()
	local w = H.NewWorld({ restricted = true })
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK" })
	w:advance(1)
	ana.W.UI.Show("settings")
	ana.W.UI.OpenSettings("drive")
	local ctl = ana.W.UI.settings and ana.W.UI.settings.controls and ana.W.UI.settings.controls["drive.summonCallout"]
	ok(ctl ~= nil, "drive.summonCallout toggle exists in Settings > Driving")
	eq(ctl.get(), false, "toggle starts OFF")
	ctl.put(true)
	eq(ana.W.Drive.Opt("summonCallout"), true, "toggle turns summonCallout ON")
	ctl.put(false)
	eq(ana.W.Drive.Opt("summonCallout"), false, "toggle turns summonCallout OFF")
	-- SetOpt syncs toggle state via sync8
	ana.W.Drive.SetOpt("summonCallout", true)
	eq(ctl.on, true, "SetOpt(true) syncs switch ON")
	ana.W.Drive.SetOpt("summonCallout", false)
	eq(ctl.on, false, "SetOpt(false) syncs switch OFF")
	T.clean(w)
end)

test("drive.callout: dry / 0 shards sends no callout", function()
	local w, ana = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonCallout", true)
	local origShards = DR.Shards
	DR.Shards = function() return 0 end -- stub: real DR.Shards returns bag shard count; override to test dry/0-shard path directly
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	local p = DR.Plan()
	eq(p.dry, true, "plan is dry with 0 shards")
	eq(p.callout, nil, "no callout when dry")
	ok(not (p.macrotext or ""):find("/p ", 1, true), "no /p line when dry")
	DR.Shards = origShards
	T.clean(w)
end)

test("drive.callout: callout mark is not watched as a whisper echo in preClick", function()
	local w, ana = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonCallout", true)
	local watched = {}
	local origWatch = DR.WatchEcho
	DR.WatchEcho = function(list) -- stub: real DR.WatchEcho records whispered customers; spy to verify callout is excluded
		for _, c in ipairs(list or {}) do watched[#watched + 1] = c end
	end
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	-- Skip greet so ONLY callout + cast are on the button.
	DR.customers[key(DAN)].greeted = true
	DR.Button.Refresh()
	eq(DR.button.plan.callout, true, "callout + cast planned")
	press(ana)
	eq(#watched, 0, "callout mark must not be passed to DR.WatchEcho")
	DR.WatchEcho = origWatch
	T.clean(w)
end)

test("drive.callout: WritesEnglish switches non-English locale callout to English (normal & streamHide)", function()
	local w = H.NewWorld({ restricted = true })
	local names = { ANA, BEA, CAL }
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", locale = "deDE", saved = { Wuber = crewSaved(ANA, names, ANA) } })
	w:addBot(BEA, { spot = SPOT, class = "WARLOCK" })
	w:addBot(CAL, { spot = SPOT, class = "WARLOCK" })
	w:group(names)
	w:advance(1)
	local DR = ana.W.Drive
	DR.SetOpt("summonCallout", true)
	DR.SetOpt("writeEnglish", false)
	eq(DR.SummonCalloutLine(DAN), "/p Beschwöre Dan, bitte auf das Portal klicken!", "deDE localized callout when writeEnglish is OFF")
	ana.W.db.streamHide = true
	eq(DR.SummonCalloutLine(DAN), "/p Beschwöre den nächsten Fahrgast, bitte auf das Portal klicken!", "deDE stream-hidden callout when writeEnglish is OFF")
	DR.SetOpt("writeEnglish", true)
	eq(DR.SummonCalloutLine(DAN), "/p Summoning the next rider, please click the portal!", "English stream-hidden callout when writeEnglish is ON")
	ana.W.db.streamHide = false
	eq(DR.SummonCalloutLine(DAN), "/p Summoning Dan, please click the portal!", "English callout when writeEnglish is ON")
	T.clean(w)
end)

test("drive.callout: Settings search finds row by keyword and /reload persists summonCallout", function()
	local w = H.NewWorld({ restricted = true })
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK" })
	w:advance(1)
	ana.W.UI.Toggle(true)
	ana.W.UI.OpenSettings()
	w:advance(1)
	local st = ana.W.UI.settings
	ok(st and st.find and st.find.box and st.find.box.edit, "Settings search box exists")
	ana:type(st.find.box.edit, "callout", false)
	w:advance(0.5)
	local Find = ana.W.Mod("UI.Settings.Find")
	local hits = Find and Find.match("callout") or {}
	local found = false
	for _, m in ipairs(hits) do
		if m.label == "Call out summons in group chat" then
			found = true
			break
		end
	end
	ok(found, "Settings search for 'callout' finds 'Call out summons in group chat'")
	-- Toggle ON and /reload to verify SavedVariables persistence
	ana.W.Drive.SetOpt("summonCallout", true)
	eq(ana.W.Drive.Opt("summonCallout"), true, "enabled before /reload")
	w:reload(ana)
	w:advance(1)
	eq(ana.W.Drive.Opt("summonCallout"), true, "summonCallout persists ON across /reload")
	ana.W.Drive.SetOpt("summonCallout", false)
	w:reload(ana)
	w:advance(1)
	eq(ana.W.Drive.Opt("summonCallout"), false, "summonCallout persists OFF across /reload")
	eq(#w.errors, 0, "no Lua errors across search and /reload")
	T.clean(w)
end)

test("drive.callout: combat safety (pure helper, no Lua errors during combat)", function()
	local w, ana = setupSellParty()
	local DR = ana.W.Drive
	DR.SetOpt("summonCallout", true)
	w:addBot(DAN)
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3.5)
	ana.player.combat = true
	eq(DR.SummonCalloutLine(DAN), "/p Summoning Dan, please click the portal!", "SummonCalloutLine stays pure and error-free in combat")
	local p = DR.Plan()
	ok(p ~= nil, "Plan runs cleanly in combat")
	ana.player.combat = false
	eq(#w.errors, 0, "no Lua errors in combat")
	T.clean(w)
end)
