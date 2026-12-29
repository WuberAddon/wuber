-- Module: Drive.Plan
-- Purpose: What the big button's next click does: DR.Plan and its steps.
-- API: DR.Plan, DR.PortalWhyLine, DR.WHY_IDS (the words for DR.PortalWhy, Drive.Cast)
-- Internals: hook
-- Uses: Drive.Cast
-- Later: Drive.AutoLines (DR.LineTakes at run time: a greeting that goes by itself is not offered by the click)
-- Events: (none)
-- Standalone: no
-- Test: tests/drive/plan_test.lua
-- From: Drive_Button.lua 526-1018 (Wuber 2.2.1)
--
local ADDON, W = ...
local Mod = W.Module("Drive.Plan", { "Drive.Cast" })
local CastMod = W.Mod("Drive.Cast")
local CALL_AGAIN, SAY, VERB, call = CastMod.CALL_AGAIN, CastMod.SAY, CastMod.VERB, CastMod.call
local calls, due, isLeader, mode = CastMod.calls, CastMod.due, CastMod.isLeader, CastMod.mode
local money, myStation, now, opts = CastMod.money, CastMod.myStation, CastMod.now, CastMod.opts
local raidTold, ritualName, settled, short = CastMod.raidTold, CastMod.ritualName, CastMod.settled, CastMod.short
local sorted, str1, units, watching = CastMod.sorted, CastMod.str1, CastMod.units, CastMod.watching
local DR = W.Drive

local plain = W.Plain

---------------------------------------------------------------------------
-- What the next click does
---------------------------------------------------------------------------

local function macroLength(lines)
	local n = 0
	for i = 1, #lines do n = n + #lines[i] end
	return n + math.max(0, #lines - 1)
end

local function count(s) return tonumber(call("Count", s)) or 0 end

-- (2.9.13) What the button says of a rider whose summon is under way already.
local function heldWords(plan, c)
	local way, by = call("SummonUnderWay", c)
	plan.color = "wait"
	if by then
		plan.title = W.Lf("%s summons %s", tostring(call("WhoShown", by) or W.L["Your crew"]), short(c.name))
		plan.sub = W.L["click the portal here when it opens"]
	elseif way == "closed" or way == "accepted" or way == "gone" then
		plan.title = W.Lf("Summon sent to %s", short(c.name))
		plan.sub = way == "closed" and W.L["waiting for them to accept it"] or W.L["no summon to send right now"]
	else
		plan.title = W.Lf("%s has a summon waiting", short(c.name))
		plan.sub = W.L["no second summon while it is up: it would waste a Soul Shard"]
	end
end

local function idlePlan(plan)
	local waiting, arrived, invited, queued, joined
	for _, c in ipairs(sorted()) do
		if c.state == "joined" and units()[c.key] and not (plan.station and c.station and c.station ~= plan.station) then joined = joined or c end
		if c.state == "waiting" then waiting = waiting or c
		elseif c.state == "arrived" and not c.walked and due(c) > 0 then arrived = arrived or c
		elseif c.state == "invited" then invited = invited or c
		elseif c.state == "queued" then queued = queued or c end
	end
	local paused = call("IsPaused") == true
	local autoLine = call("AutoPauseLine") -- (driver auto pause) "Paused: away" and the like, or nil
	-- (2.4.8) paused for the crew: what to do instead of "until you are back"
	local crewLine = autoLine and call("AutoPauseReason") == "crew" and (call("CrewWaitLine") or DR.CREW_LINE) or nil
	if autoLine and call("AutoPauseReason") == "shards" and call("IsWarlock") then crewLine = W.L["Drain Soul a mob as it dies to make more."] end
	-- (2.4) a rider DR.NextSummon passed over because the game says they have a summon waiting already (DR.SummonHeld)
	local held = call("SummonHeld", plan.station)
	local closed = not joined and call("LeadClosed") or nil -- (2.9.6) the Warlock who leads is closed: no rider comes
	if waiting then
		plan.color = "wait"
		plan.title = W.Lf("Summon sent to %s", short(waiting.name))
		plan.sub = W.L["waiting for them to accept it"]
	elseif type(held) == "table" then
		heldWords(plan, held)
	elseif arrived then
		plan.color = "wait"
		plan.title = W.Lf("Waiting for %s's %s", short(arrived.name), money(due(arrived)))
		plan.sub = W.L["they open a trade with any of you and type the gold"]
	elseif invited then
		plan.title = W.Lf("Invited %s", short(invited.name))
		plan.sub = W.L["waiting for them to join the group"]
	elseif closed then
		local who = W.ShowName(DR.WhoShown(closed), "driver")
		plan.color = "wait"
		plan.title = call("NetDriver") == true and W.L["Riders see you as paused"] or W.L["Riders can't see you"]
		plan.sub = W.Lf("%s leads the group: only the leader can invite. Ask %s to make you leader.", who, who)
	elseif autoLine and queued then
		plan.color = "wait"
		plan.title = autoLine
		plan.titleSize = "heading"
		plan.sub = crewLine or W.Lf("%s waiting: nobody new is invited until you are back", count("queued"))
	elseif queued and paused then
		plan.color = "wait"
		plan.title = W.Lf("Paused · %s waiting", count("queued"))
		plan.sub = W.L["nobody new is invited: tap Resume"]
	elseif queued then
		-- (2.9.6) not the leader's window, and the leader's has not said that they are in its queue
		plan.title = (isLeader() or queued.listed) and W.Lf("%s is in the queue", short(queued.name)) or W.Lf("%s asked for a summon", short(queued.name))
		-- (r30 HUNT-12) "Invite riders who whisper me" off: nothing invites them by itself, a click on the name does
		local byHand = call("ClickInvites", queued) == true
		plan.sub = (byHand and W.L["click a name in the list to invite"])
			or (isLeader() and W.L["the invite goes out as soon as there is room"] or W.L["the group leader invites"])
	elseif autoLine and not paused then
		plan.color = "wait"
		plan.title = autoLine
		plan.titleSize = "heading"
		plan.sub = crewLine or W.L["nobody new is invited until you are back"]
	elseif paused then
		plan.color = "wait"
		plan.title = W.L["Paused"]
		plan.sub = W.L["nobody new is invited: tap Resume"]
	elseif joined then
		-- (run 1 item 8) a rider is in the group but DR.NextSummon passed over them: say why, not "waiting for riders"
		local u = units()[joined.key]
		plan.color = "wait"
		plan.title = W.Lf("%s is in the group", short(joined.name))
		if call("Online", u) == false then plan.sub = W.L["they are offline"]
		elseif call("Here", u) then plan.sub = W.L["they are already here - no summon needed"]
		elseif call("Dead", u) == true then plan.sub = W.L["they are dead: no summon can reach them"]
		elseif call("PlaceStale", joined) == true then plan.sub = W.L["they asked for another place"]
		else plan.sub = W.L["no summon to send right now"] end
	else
		local stray = DR.StrayIgnored and DR.StrayIgnored()
		if stray then
			plan.color = "wait"
			plan.title = W.Lf("%s is in the group", short(stray.name))
			plan.sub = W.L["taken off the list: right-click their portrait to remove them"]
			return plan
		end
		local dest = call("Dest") or ""
		plan.title = W.L["Open · waiting for riders"]
		plan.sub = W.Lf("%s to %s · whisper word: %s", money(tonumber(W.Char().price) or W.MIN_PRICE), W.PlaceLabel(tostring(dest)), DR.Keyword and DR.Keyword() or "summon")
		-- (2.5.1) "Keep driving with clickers offline": whom to log in before a rider can be summoned
		plan.sub = call("CrewParkedLine") or plan.sub
	end
	return plan
end

-- (run 1 item 6) A rider taken off the list ("Take off the list" keeps DR.ignored[key]) who is still in the group
-- has no customer row, so the kick loop never saw them. A stub per key keeps kickedAt/kicks between plans.
local strays = {}
function DR.StrayIgnored(needKick)
	local t = now()
	for key in pairs(DR.ignored or {}) do
		local u = units()[key]
		if u then
			local name = W.UnitName and W.UnitName(u)
			if name and not (DR.customers and DR.customers[key]) and not (DR.NeverRider and DR.NeverRider(key)) then
				local s = strays[key] or { key = key }
				strays[key] = s
				s.name = name
				if not needKick or ((s.kicks or 0) < 3 and t - (s.kickedAt or -100) >= 8) then return s end
			end
		end
	end
	return nil
end

local function whisper(c, kind)
	local text = DR.Text and DR.Text(kind, c) or ""
	return "/w " .. W.Tell(c.name) .. " " .. text
end

-- Minimum copper for the trade-ready chime when a customer has no quoted balance owed:
-- 10s (1000c) ignores single-digit silver keystrokes (1s-9s) while typing a two-digit amount.
local TRADE_SOUND_FLOOR = 1000

-- "Take the next rider while one is on the way" (DR.Crewed): a summon that can go right now goes before the trade of a
-- rider who landed, so the queue never stands still for it. Only a trade Wuber opened by itself waits, and never past
-- LANDED_WAIT seconds after the landing: who opens the window themselves is served at once. Once the driver has accepted,
-- the rest is the rider's, and the button goes on. As soon as the cast runs, the trade is what the button offers.
local LANDED_WAIT = 30
local function tradeYields()
	local t = DR.trade
	local c = t and t.key and DR.customers and DR.customers[t.key]
	if not c or not t.ready or call("Crewed") ~= true then return false end
	if t.mine == 1 then return true end
	local at = c.state == "arrived" and tonumber(c.arrivedAt)
	return t.ours == true and at and now() - at < LANDED_WAIT or false
end

-- The trade step: returns true when the plan is complete (accept, or waiting on them).
-- yields: a summon goes first (tradeYields); the button's small line keeps the money in sight.
local function tradeStep(plan, yields)
	local t = DR.trade
	local tc = t and t.key and DR.customers and DR.customers[t.key]
	if not tc then return false end
	local who = short(tc.name)
	if t.ready and yields then
		plan.tradeNext = t.mine == 1 and W.Lf("Waiting for %s to accept", who) or W.Lf("%s offers %s", who, money(t.money))
	elseif t.ready and t.mine ~= 1 then
		local owed = due(tc)
		plan.acceptTrade = t
		if owed > 0 then
			plan.acceptMin = owed
		else
			plan.acceptMin = TRADE_SOUND_FLOOR
		end
		plan.color = "go"
		plan.title = W.Lf("Accept %s from %s", money(t.money), who)
		plan.say = W.Lf("accepts the trade: %s from %s", money(t.money), tc.name)
		local tb = TradeFrameTradeButton
		-- the game refused the forwarded click once (cap "trade"): the player clicks Trade
		-- in the trade window, until "Retry blocked actions"
		if tb and not W.IsBlocked("trade") then
			plan.type, plan.clickbutton = "click", tb
			plan.sub = W.L["click: accepts the trade"]
		else
			plan.sub = W.L["click Trade in the trade window"]
		end
		return true
	elseif t.ready then
		plan.color = "wait"
		plan.title, plan.sub = W.Lf("Waiting for %s to accept", who), W.Lf("%s is in the trade window", money(t.money))
		return true
	elseif t.giving then
		plan.tradeTitle, plan.tradeSub = W.Lf("%s is trading", who), W.L["you put something in - accept by hand"]
	else
		-- the amount due only when something is: money(0) is "free", and Wuber never makes a free claim
		local owed = (tonumber(t.due) or 0) > 0
		if (t.money or 0) > 0 then
			plan.tradeTitle = W.Lf("%s offers %s", who, money(t.money))
			plan.tradeSub = owed and W.Lf("%s is due - accept by hand if that is fine", money(t.due)) or W.L["accept by hand if that is fine"]
		else
			plan.tradeTitle, plan.tradeSub = W.Lf("%s is trading", who), owed and W.Lf("waiting for %s", money(t.due)) or nil
		end
	end
	return false
end

-- The two lines of a summon: "/target ..." and "/cast Ritual of Summoning". the test addon's test
-- mode (never shipped) may stand in for the cast (DR.SimHooks, nil in Wuber): castLine gives
-- another line ("/stopmacro"), or cast set = no cast line at all and the hook is called after
-- the click. /target always stays.
local function hook(name, ...)
	local h = DR.SimHooks
	local fn = type(h) == "table" and h[name]
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if not ok then
		W.Error("drive sim " .. name, v)
		return nil
	end
	return v
end

local function summonLines(targetLine, name)
	local lines = { targetLine }
	local h = DR.SimHooks
	if type(h) == "table" and type(h.cast) == "function" then return lines, true, true end
	local line = "/cast " .. ritualName()
	local l = hook("castLine", line, name)
	local faked = type(l) == "string" and l ~= line
	if type(l) == "string" then line = l end
	if line ~= "" then lines[2] = line end
	-- (#394) on a mount: the same click gets off it first (the game's own /dismount)
	if not faked and type(IsMounted) == "function" and plain(IsMounted()) == true then table.insert(lines, 1, "/dismount") end
	return lines, false, faked -- (faked: no real cast in these lines)
end

-- Is the greeting still this click's to send? Not once it went, and not for a rider whose greeting goes by itself
-- when their summon starts (Drive.AutoLines, its switch on): that click goes straight to the cast.
local function owesGreet(c)
	return not c.greeted and call("LineTakes", "greet", c) ~= true
end

-- The cast step (Warlocks only): adds greet + target + cast, or the greeting alone.
local function castStep(plan, add, whisperOf, mode)
	local o = opts()
	local marks, doing, says = plan.marks, plan.doing, plan.says
	local up = (not plan.busyName and not plan.asideWait) and DR.NextSummon(plan.station) or nil
	plan.up = up
	if not up then return end
	-- my summon just ended: a moment for the other Warlock's message, who may have taken this rider (DR.TurnHold)
	if W.IsWarlock() then
		local hold, left = call("TurnHold", up)
		if hold == true then
			plan.turnHold = up
			if not DR.turnTimer then
				DR.turnTimer = true
				W.After((tonumber(left) or 0) + 0.05, function() DR.turnTimer = nil call("Changed") end)
			end
			return
		end
	end
	-- (2.5.1) "Keep driving with clickers offline": no summon until enough of the crew can click the portal
	if call("CrewHold") == true then plan.crewHold = true return end
	if not W.IsWarlock() then
		-- any class runs the service (2.1): a chosen Warlock casts, this button never does
		local nc = str1(call("NextCaster", up.name))
		if not nc then
			local _, turn = call("MayCast")
			nc = str1(turn)
		end
		plan.turn = nc
		return
	end
	-- (for this rider: the test addon's test mode stands in only for riders who run it too)
	local shards = call("Shards", up.name)
	plan.shards = shards
	plan.dry = o.needShards ~= false and shards == 0
	local mayCast, turn = call("MayCast")
	if mayCast == nil and type(DR.MayCast) ~= "function" then mayCast = true end
	plan.mayCast, plan.turn = mayCast, turn
	if plan.dry or not mayCast then return end
	local unit = units()[up.key]
	if not unit then return end
	local cast, sim, faked = summonLines("/target [@" .. unit .. "]", up.name)
	local callout, brief
	if not faked or hook("groupChat") == true then callout, brief = call("SummonCalloutLine", up.name) end
	local function withCast(extra)
		local l = {}
		for i = 1, #extra do l[#l + 1] = extra[i] end
		for i = 1, #cast do l[#l + 1] = cast[i] end
		return l
	end
	local summon, greets, calledOut
	-- (2.9.13) again: another Warlock's greeting named them, their summon broke off, and now it is mine
	local owes, again = owesGreet(up), call("GreetAgain", up) == true
	if mode == "macro" and (owes or again) then
		local greet = whisperOf(DR.GreetRow(up), "greet")
		-- (2.9.12) a long greeting leaves no room for the whole callout: its few words go instead. Neither fits: only the
		-- callout stays out; the greeting and the summon go as ever
		if callout and (add(withCast({ greet, callout }), true) or brief and add(withCast({ greet, brief }), true)) then
			summon, greets, calledOut = up, true, true
		elseif add(withCast({ greet }), not owes) then -- (a second greeting never takes the room of "/dismount")
			summon, greets = up, true
		elseif owes and plan.lines == 0 and add({ whisperOf(DR.GreetRow(up, true), "greet") }) then
			-- too long for one macro: the greeting now, the cast on the next click
			marks[#marks + 1] = { kind = "greet", c = up }
			doing[#doing + 1] = W.Lf("Greet %s", short(up.name))
			says[#says + 1] = W.Lf("whispers %s the greeting (the summon is the next click)", short(up.name))
		end
		-- otherwise this click is full: the summon, with its greeting, is the next one
	end
	-- (a second greeting never costs a click: no room for it, and the summon goes without)
	if not summon and not (mode == "macro" and owes) then
		if callout and add(withCast({ callout }), true) then summon, calledOut = up, true
		elseif add(cast) then summon = up end
		if summon and mode == "box" and (owes or again) and not plan.box then plan.box = { c = up, kind = "greet", mine = true } end
	end
	if summon then
		if greets then marks[#marks + 1] = { kind = "greet", c = up } end
		if calledOut then marks[#marks + 1] = { kind = "callout", c = up } end
		marks[#marks + 1] = { kind = "cast", c = up, sim = sim or nil }
		plan.summon, plan.greets, plan.callout = summon, greets, calledOut
		-- (round 13, I8: the spell's name only in the /cast line)
			if greets then says[#says + 1] = W.Lf("whispers %s the greeting, targets %s and casts the summon", short(up.name), short(up.name))
			else says[#says + 1] = W.Lf("targets %s and casts the summon", short(up.name)) end
	end
end

local function groupSlash()
	local r = call("InRaid")
	if r == nil and type(IsInRaid) == "function" then
		local ok, v = pcall(IsInRaid)
		r = ok and plain(v) == true
	end
	return r and "/ra " or "/p "
end

-- The summoner call (2.1): a crew Warlock without Wuber is asked in party/raid chat
-- ("Bea: please summon Dan"), with the rider's greeting when it is still owed. Only the
-- runner's window calls; a summoner is asked again after CALL_AGAIN when nothing happened.
local function addCall(plan, add, whisperOf, chatMode, c, key)
	local line = groupSlash() .. DR.Text("callsum", { name = c.name, summoner = key })
	local greets = chatMode == "macro" and owesGreet(c) and c.state ~= "raid"
	local ok = greets and add({ whisperOf(c, "greet"), line })
	if not ok then
		greets = false
		ok = add({ line })
	end
	if not ok then return false end
	local who, marks = DR.ShortShown and DR.ShortShown(key) or key, plan.marks
	if greets then marks[#marks + 1] = { kind = "greet", c = c } end
	marks[#marks + 1] = { kind = "callsum", c = c, summoner = key }
	plan.doing[#plan.doing + 1] = W.Lf("Ask %s to summon %s", who, short(c.name))
	local inRaid = line:sub(1, 3) == "/ra"
	if greets then
		plan.says[#plan.says + 1] = inRaid and W.Lf("whispers %s the greeting, asks %s in raid chat to summon %s", short(c.name), who, short(c.name))
			or W.Lf("whispers %s the greeting, asks %s in party chat to summon %s", short(c.name), who, short(c.name))
	else
		plan.says[#plan.says + 1] = inRaid and W.Lf("asks %s in raid chat to summon %s", who, short(c.name))
			or W.Lf("asks %s in party chat to summon %s", who, short(c.name))
	end
	plan.called = plan.called or c
	-- (r33 AUD-101) whispers by chat box: the greeting this call line left out goes into the chat box
	if chatMode == "box" and owesGreet(c) and c.state ~= "raid" and not plan.box then
		plan.box = { c = c, kind = "greet" }
		plan.doing[#plan.doing + 1] = W.Lf("%s %s (chat box)", VERB.greet or W.L["Tell"], short(c.name))
		plan.says[#plan.says + 1] = W.Lf("puts %s for %s into the chat box", SAY.greet or "greet", short(c.name))
	end
	return true
end

local function summonerBusy(key, t)
	for _, c in pairs(DR.customers or {}) do
		if type(c) == "table" and c.caster == key and c.state == "summoning" then return true end
	end
	if watching[key] then return true end
	local cl = calls[key]
	return cl ~= nil and t - cl.at < CALL_AGAIN
end

local function callStep(plan, add, whisperOf, chatMode)
	if not (DR.RunnerWindow and DR.RunnerWindow()) or plan.busyName or plan.aside or call("CrewHold") == true then return end
	local t, asked = now(), {}
	for _, c in ipairs(sorted()) do
		local unit = c.state == "joined" and units()[c.key]
		-- (AUD-91) the same guards as DR.NextSummon: an offline rider, one already here or a place we left takes no call slot
		local key = unit and call("Online", unit) ~= false and not call("Here", unit) and call("Dead", unit) ~= true and call("PlaceStale", c) ~= true
			and not call("SummonUnderWay", c) -- (2.4) nobody is asked to summon a rider who has a summon waiting
			and str1(call("NextCaster", c.name))
		if key and not asked[key] and DR.IsPlainSummoner(key) and not summonerBusy(key, t)
			and t - (c.calledAt or -100) >= CALL_AGAIN and addCall(plan, add, whisperOf, chatMode, c, key) then
			asked[key] = true
		end
	end
end

-- Raid summons (2.1): this Warlock summons the raider it takes (target by name, the raid's
-- click line and the raider's whisper when they fit); the runner calls summoners without
-- Wuber. No price, no trade, no whispers but raidsum.
local function raidPlan(plan, add, whisperOf)
	local o, t = opts(), now()
	local marks, doing, says = plan.marks, plan.doing, plan.says
	local assign, rows = DR.RaidAssign()
	plan.raid, plan.queued = true, 0
	for _, r in ipairs(rows) do
		if type(r) == "table" and not settled(r.state) then plan.queued = plan.queued + 1 end
		-- a raider with the summon window is still on the console's rows
		if type(r) == "table" and r.state == "waiting" and not plan.accepting then plan.accepting = r end
	end
	if call("IsPaused") == true then return end
	-- the whisper owed to a raider I am summoning (it did not fit beside the cast)
	for _, r in ipairs(rows) do
		local k = type(r) == "table" and r.name and W.Key(r.name)
		if k and o.raidsum ~= false and r.claimedBy == W.myKey and r.state == "summoning" and t - (raidTold[k] or -100) > 60 then
			local who = { name = r.name, key = k, caster = W.myKey }
			if add({ "/w " .. W.Tell(r.name) .. " " .. DR.Text("raidsum", who) }) then
				marks[#marks + 1] = { kind = "raidsum", c = who }
				doing[#doing + 1] = W.Lf("Tell %s", short(r.name))
				says[#says + 1] = W.Lf("whispers %s that the summon is coming", short(r.name))
			end
		end
	end
	for _, a in ipairs(assign) do
		local row = a.row
		-- (the test addon's test mode: a raider who doesn't run it needs a real cast, so real shards)
		local dry = DR.SimHooks and a.key == W.myKey and o.needShards ~= false and call("Shards", row.name) == 0
		if dry then plan.simDry = row end
		-- (2.4) the game says this raider has a summon waiting already (DR.SummonPending): no cast and no call for
		-- them. The assignment stays as every window works it out, so no other summoner takes them either.
		-- (2.9.13) or another Warlock is seen to summon them, with or without a word of theirs (DR.SummonUnderWay)
		local held = call("SummonUnderWay", row) ~= nil
		if held and a.key == W.myKey and not dry then
			dry = true
			plan.held = row
		end
		-- (review 2.2 #8) with other summoners planning too, a raider just planned for me waits
		-- 0.3 s x my place among the free summoners before the cast goes on the button: a window
		-- that still sees an older state (an END on its way) hears it and moves on, so two
		-- clicks at once (keys sent to every window) never cast at the same raider
		if a.key == W.myKey and not dry and #assign >= 2 then
			local mine = DR.raidMine or {}
			DR.raidMine = mine
			local rk = W.Key(row.name)
			if mine.key ~= rk then mine.key, mine.at = rk, t end
			local hold = 0.3 * (tonumber(a.index) or 1)
			if t - mine.at < hold then
				dry = true
				plan.raidHold = row
				if not mine.timer then
					mine.timer = true
					W.After(hold + 0.05, function() mine.timer = nil call("Changed") end)
				end
			end
		end
		if a.key == W.myKey and W.IsWarlock() and not DR.cast and not dry then
			local k = W.Key(row.name)
			local cast, sim, faked = summonLines("/target " .. row.name, row.name)
			local sum = o.raidsum ~= false and ("/w " .. W.Tell(row.name) .. " " .. DR.Text("raidsum", { name = row.name, caster = W.myKey })) or nil
			local useCallout = call("Opt", "summonCallout") == true
			local click, isCallout
			if useCallout then
				click = (not faked or hook("groupChat") == true) and call("SummonCalloutLine", row.name) or nil
				isCallout = click ~= nil
			else
				click = o.raidclick ~= false and (groupSlash() .. DR.Text("raidclick", { name = row.name })) or nil
				-- a pretend cast: no raid line unless everyone in the group runs the test mode too
				if faked and hook("groupChat") ~= true then click = nil end
			end
			local function with(...)
				local l = {}
				for _, x in ipairs({ ... }) do if x then l[#l + 1] = x end end
				for i = 1, #cast do l[#l + 1] = cast[i] end
				return l
			end
			local told = sum and add(with(sum, click), click ~= nil)
			local clicked = told and click ~= nil
			if not told then clicked = click ~= nil and add(with(click), true) end
			if not told and not clicked and sum then told = add(with(sum)) end
			if told or clicked or add(cast) then
				if told then marks[#marks + 1] = { kind = "raidsum", c = { name = row.name, key = k, caster = W.myKey } } end
				if clicked and isCallout then marks[#marks + 1] = { kind = "callout", c = row } end
				marks[#marks + 1] = { kind = "cast", c = row, sim = sim or nil }
				plan.summon, plan.clickLine, plan.callout = row, clicked, (clicked and isCallout) or nil
				if told and clicked then says[#says + 1] = W.Lf("whispers %s the summon is coming, asks the raid to click, targets %s and casts the summon", short(row.name), short(row.name))
					elseif told then says[#says + 1] = W.Lf("whispers %s the summon is coming, targets %s and casts the summon", short(row.name), short(row.name))
					elseif clicked then says[#says + 1] = W.Lf("asks the raid to click, targets %s and casts the summon", short(row.name))
					else says[#says + 1] = W.Lf("targets %s and casts the summon", short(row.name)) end
			end
		elseif a.key ~= W.myKey and not held and DR.IsPlainSummoner(a.key) and DR.RunnerWindow() and not summonerBusy(a.key, t) then
			addCall(plan, add, whisperOf, "raid", row, a.key)
		end
	end
	plan.shards = W.IsWarlock() and call("Shards") or nil
end

-- (#394) What stands in the way of the summon this click casts: the words that take the place of "click: ...", and the
-- amber accent when waiting for it is the better choice (the shard count steps aside: it is on the console above). nil: nothing known, the button reads as always.
local function troubleWords(plan)
	local kind, near = call("SummonTrouble", plan.summon.key or W.Key(plan.summon.name))
	if kind == "cooldown" then return W.L["summon on cooldown"], "wait"
	elseif kind == "mana" then return W.L["not enough mana for the summon"], "wait"
	elseif kind == "clickers" then return W.Lf("clickers near: %d of the 2 you need", near or 0), "wait"
	elseif kind == "moving" then return W.L["stand still to cast"]
	elseif kind == "mounted" and plan.dismounts then return W.L["click: dismounts, targets and casts"] end
end

-- The raid button's words.
local function raidTitle(plan)
	local also = #plan.doing > 0 and table.concat(plan.doing, ", ") or nil
	local busyName, busyCaster = DR.RitualBusy()
	local n = plan.queued or 0
	if plan.summon then
		plan.color = "go"
		plan.title = W.Lf("Summon %s", short(plan.summon.name))
		local trouble, color = troubleWords(plan)
		plan.color = color or plan.color
		plan.sub = (trouble or (plan.clickLine and W.L["click: calls the clickers, targets and casts"]) or W.L["click: targets and casts"])
			.. (also and ("; " .. also) or "") .. (not trouble and plan.shards and (" · " .. W.Lf("%s shards", plan.shards)) or "")
	elseif also then
		plan.color, plan.title, plan.sub = "go", also, "click"
	elseif plan.raidHold then
		plan.color, plan.title, plan.sub = "wait", W.Lf("Summon %s", short(plan.raidHold.name)), W.L["a moment - making sure no other summoner takes them"]
	elseif DR.cast then
		plan.color = "wait"
		plan.title = W.Lf("Summoning %s", short(DR.cast.name or "?"))
		plan.sub = W.L["the raid clicks the portal"]
	elseif busyName and busyCaster ~= W.myKey then
		plan.color = "alert"
		plan.title = W.L["CLICK THE PORTAL"]
		plan.sub = W.Lf("right-click the portal (%s summons %s)", tostring((DR.ShortShown and DR.ShortShown(busyCaster)) or W.L["a Warlock"]), short(busyName))
	elseif call("IsPaused") == true then
		plan.color, plan.title, plan.sub = "wait", W.Lf("Paused · %s waiting", n), W.L["nobody is summoned: tap Resume"]
	elseif W.IsWarlock() and opts().needShards ~= false and (call("Shards") == 0 or plan.simDry) then
		plan.color, plan.title, plan.sub = "wait", W.L["No Soul Shards on this Warlock"], W.L["the other summoners take the raiders"]
		if plan.simDry then plan.sub = W.Lf("%s isn't in test mode: a real summon needs Soul Shards", short(plan.simDry.name)) end
	elseif plan.held then
		-- (2.4) the raider this Warlock would summon has a summon waiting already
		heldWords(plan, plan.held)
	elseif n > 0 then
		plan.color = "wait"
		plan.title = W.Plural(n, "%d raider wants a summon", "%d raiders want a summon")
		plan.sub = W.L["your summoners take them in turn"]
	elseif plan.accepting then
		-- never "nobody waiting" while their row says "has the summon window"
		plan.color = "wait"
		plan.title = W.Lf("Summon sent to %s", short(plan.accepting.name or "?"))
		plan.sub = W.L["waiting for them to accept it"]
	else
		plan.title = W.L["Raid summons - nobody waiting"]
		plan.sub = W.L["raiders say 123 in raid chat to ask"]
	end
end

-- The lead handover (A's DR.LeadFix: { name, short, title, run }): a step of its own.
local function leadStep(plan)
	if call("Mode") == "raid" then return false end -- (review 2.2 #6: raid summons need no invites)
	local fix = call("LeadFix")
	if type(fix) ~= "table" or type(fix.run) ~= "function" then return false end
	local who = fix.short or short(fix.name or "?")
	plan.lead = fix
	plan.color = "go"
	plan.title = fix.title or W.Lf("Give lead to %s", who)
	plan.sub = W.Lf("click: makes %s the group leader, so riders get their invites", who)
	plan.say = W.Lf("makes %s the group leader (only the leader can invite riders)", who)
	return true
end

-- Why this Warlock clicks and is not offered the next rider (DR.PortalWhy), in one short reason; nil for an id without words.
-- `who`: the crew leader's name as it may be shown. (W.Lf: they end the button's small line, which wraps and lifts the words.)
DR.WHY_IDS = { "clicker", "nobody", "old", "leader", "ticked", "shards", "cooldown" }
function DR.PortalWhyLine(id, who)
	if id == "clicker" then return W.Lf("only 1 clicker from your crew is here, two are needed") end
	if id == "nobody" then return W.Lf("no clicker from your crew is here, two are needed") end
	if id == "old" then return W.Lf("%s's Wuber is older than 2.7.5", tostring(who or W.L["a Warlock"])) end
	if id == "leader" then return W.Lf("your crew leader has the setting off") end
	if id == "ticked" then return W.Lf("you are not ticked under %s", '"' .. W.L["Who summons?"] .. '"') end
	if id == "shards" then return W.Lf("no Soul Shards on this Warlock") end
	if id == "cooldown" then return W.Lf("your summon is on cooldown") end
	return nil
end

-- A crew member's name as a drawn line shows it (W.ShowName, through Drive.Cast's short): what its own window said, else the crew list's.
local function crewName(key)
	local p = key and DR.peers and DR.peers[key]
	return (p and p.name and short(p.name)) or (key and call("WhoShown", key)) or nil
end

-- The words on the button once the steps are chosen.
-- "Bea summons Kim": only while Bea can. The line is noted for DR.QueueTick, which asks Bea's window when no cast comes (2.9.13).
local function turnLine(plan)
	local can, why = call("CanCast", plan.turn)
	if plan.turn and can == false and why then
		plan.title = W.Lf("%s is in the group", short(plan.up.name))
		plan.sub = W.Lf("Nobody can summon now (%s %s).", tostring(call("WhoShown", plan.turn)), why)
		return
	end
	local l = DR.turnLine
	if not l or l.c ~= plan.up or l.who ~= plan.turn then l = { c = plan.up, who = plan.turn, at = now(), wait = DR.TURN_ASK or 10 } end
	plan.turnLine = l
end

local function title(plan)
	local also = #plan.doing > 0 and table.concat(plan.doing, ", ") or nil
	local busyName, busyCaster = plan.busyName, plan.busyCaster
	if busyName then
		if busyCaster == W.myKey then
			plan.color = "wait"
			plan.title = W.Lf("Summoning %s", short(busyName))
			plan.sub = W.L["your crew clicks the portal"]
		else
			plan.color = "alert"
			plan.title = W.L["CLICK THE PORTAL"]
			local who = crewName(busyCaster) or W.L["your crew"]
			plan.sub = W.Lf("right-click the portal (%s is casting)", tostring(who))
			-- (a line that also names another job has no room left: /wuber debug has the reason)
			local id, whose = call("PortalWhy", busyCaster)
			local why = not also and id and DR.PortalWhyLine(id, crewName(whose))
			if why then plan.sub, plan.subMin = plan.sub .. " · " .. why, "caption" end
		end
		if also then plan.sub = W.Lf("%s · also %s", plan.sub, also) end
	elseif plan.summon then
		plan.color = "go"
		plan.title = W.Lf("Summon %s", short(plan.summon.name))
		local enter = plan.box and plan.box.kind == "greet"
		local head
		if plan.greets and enter then head = W.L["click: tells the price, targets and casts, then Enter sends the price"]
		elseif plan.greets then head = W.L["click: tells the price, targets and casts"]
		elseif enter then head = W.L["click: targets and casts, then Enter sends the price"]
		else head = W.L["click: targets and casts"] end
		local trouble, color = troubleWords(plan)
		head, plan.color = trouble or head, color or plan.color
		local last = plan.tradeNext or (not trouble and plan.shards and W.Lf("%s shards", plan.shards)) -- (the gold on offer matters more than the count)
		plan.sub = head .. (also and ("; " .. also) or "") .. (last and (" · " .. last) or "")
	elseif also then
		plan.color = "go"
		plan.title = also
		plan.sub = plan.box and W.L["click, then press Enter to send it"] or "click"
	elseif plan.tradeTitle then
		plan.color, plan.title, plan.sub = "wait", plan.tradeTitle, plan.tradeSub
	elseif plan.turnHold then
		plan.color, plan.title, plan.sub = "wait", W.Lf("Summon %s", short(plan.turnHold.name)), W.L["a moment - making sure no other summoner takes them"]
	elseif plan.up and plan.crewHold then
		plan.color = "wait"
		plan.title = W.Lf("%s is in the group", short(plan.up.name))
		plan.sub = call("CrewParkedLine") or call("CrewWaitLine") or DR.CREW_LINE
	elseif plan.up and W.IsWarlock() and not plan.mayCast then
		plan.color = "wait"
		plan.title = W.Lf("%s summons %s", tostring(call("WhoShown", plan.turn) or W.L["Your crew"]), short(plan.up.name))
		plan.sub = W.L["click the portal here when it opens"]
		turnLine(plan)
	elseif plan.up and plan.dry then
		plan.color = "wait"
		plan.title = W.L["No Soul Shards on this Warlock"]
		plan.sub = W.Lf("summon %s from another window", short(plan.up.name))
		if DR.SimHooks then plan.sub = W.Lf("%s isn't in test mode: a real summon needs Soul Shards", short(plan.up.name)) end
	elseif plan.up and not W.IsWarlock() then
		plan.color = "wait"
		local who = plan.turn and DR.ShortShown and DR.ShortShown(plan.turn)
		plan.title = W.Lf("%s summons %s", who or W.L["Your Warlock"], short(plan.up.name))
		plan.sub = (now() - (plan.up.calledAt or -100) < CALL_AGAIN) and W.L["asked in chat - click the portal when it opens"]
			or W.L["click the portal when it opens"]
		if plan.turn then turnLine(plan) end
	elseif plan.aside then
		-- another Warlock's portal is up, others click it, and nobody is next
		plan.color, plan.title, plan.sub = "wait", W.Lf("Summoning %s", short(plan.aside)), W.L["your crew clicks the portal"]
	else
		idlePlan(plan)
	end
end

-- { type, macrotext | clickbutton, marks, box, title, sub, color, say, here, below }
-- (here, round 9: the words under the title while the button sits in Wuber's Drive tab, when they
-- differ from sub, which is for the button floating on screen; below: floating with its
-- console under it, when that differs from sub, which is then for the button alone)
local AFTER_CAST = { thanks = true, tip = true, pay = true, short = true }
local function build(yields)
	local plan = { marks = {}, color = "idle", title = "", sub = "", doing = {}, says = {}, lines = 0 }
	if call("Lock") ~= nil then
		plan.color, plan.title = "off", W.L["Closed"]
		plan.sub = W.Lf("%s is driving", W.Provider and W.Provider() or W.L["another addon"])
		return plan
	end
	local raid = mode() == "raid"
	if not call("IsOpen") then
		plan.color, plan.title = "off", raid and W.L["Raid summons stopped"] or W.L["Closed"]
		plan.sub = raid and W.L["click Start in Wuber's Drive tab"] or W.L["click Open in Wuber's Drive tab"]
		plan.here = raid and W.L["Click Start below to begin raid summons"] or W.L["Click Open below to start taking riders"]
		-- floating with its console right under it: the pill is below
		plan.below = raid and W.L["click Start below"] or W.L["click Open below"]
		-- (2.4.8) Open is refused until the crew is in the group: say why and what to do
		if not raid and call("IsCaptain") ~= false and call("CrewStops") == true then
			plan.sub, plan.here, plan.below = DR.CREW_LINE, DR.CREW_LINE, DR.CREW_LINE
		end
		return plan
	end

	-- 1. a rider's trade is open: with the right amount in it the click accepts it and does
	-- nothing else; otherwise the trade is only mentioned and the button goes on (raids are free).
	-- yields (DR.Plan): a summon goes before it
	if not raid and tradeStep(plan, yields) then return plan, true end

	-- 1b. this window leads the group but can't invite (a helper): the click hands the lead to
	-- a crew Warlock. PromoteToLeader runs only from this click (2.2, review #29), never a timer.
	if leadStep(plan) then return plan end

	local chat = DR.ChatMode and DR.ChatMode() or "macro"
	local lines, marks, doing, says = {}, plan.marks, plan.doing, plan.says
	-- needAll: fits whole or not at all (the group callout goes before "/dismount" does)
	local function add(more, needAll)
		local all, off = {}, nil
		for i = 1, #lines do all[i] = lines[i] end
		for i = 1, #more do
			all[#all + 1] = more[i]
			if more[i] == "/dismount" then off = #all end
		end
		-- (#394) a long greeting leaves no room for "/dismount": the click greets and casts as it did before, never one click more
		if off and not needAll and macroLength(all) > DR.MACRO_MAX then
			table.remove(all, off)
			off = nil
		end
		if macroLength(all) > DR.MACRO_MAX then return false end
		plan.dismounts = plan.dismounts or off ~= nil
		lines = all
		plan.lines = #lines
		return true
	end

	if raid then
		raidPlan(plan, add, whisper)
		if #lines > 0 then plan.type, plan.macrotext = "macro", table.concat(lines, "\n") end
		raidTitle(plan)
		if #says > 0 then plan.say = table.concat(says, "; ") end
		return plan
	end

	-- 1c. oops: undo a wrong automatic invite (sorry whisper + /uninvite), before any other step
	for _, c in ipairs(sorted()) do
		if c.oops then
			local uline = "/uninvite " .. c.name
			local added
			if chat == "macro" then
				local wline = whisper(c, "oops")
				added = add({ wline, uline })
				if not added then
					added = add({ wline:sub(1, math.max(1, DR.MACRO_MAX - #uline - 1)), uline })
				end
			elseif chat == "box" then
				added = add({ uline })
				if added then plan.box = { c = c, kind = "oops" } end
			else
				added = add({ uline })
			end
			if added then
				marks[#marks + 1] = { kind = "oops", c = c }
				doing[#doing + 1] = W.Lf("Oops: remove %s", short(c.name))
				says[#says + 1] = W.Lf("says sorry to %s and takes them out of the group", short(c.name))
				plan.type, plan.macrotext = "macro", table.concat(lines, "\n")
				title(plan)
				plan.say = table.concat(says, "; ")
				return plan
			end
		end
	end

	-- 4. the ritual (Warlocks only; with a main caster only the one whose turn it is), for riders of this window's station
	local function ritual()
		plan.station = myStation()
		plan.busyName, plan.busyCaster = DR.RitualBusy(plan.station)
		-- another Warlock's portal, and the others here click it: this Warlock goes on with the next rider
		local spare = plan.busyName and plan.busyCaster ~= W.myKey and call("PortalSpare", plan.station)
		if spare then
			plan.aside, plan.busyName, plan.busyCaster = plan.busyName, nil, nil
			plan.asideWait = spare == "wait" -- (the game takes one portal at a time: nothing is cast beside it)
		end
		castStep(plan, add, whisper, chat)
	end
	-- 2. the whispers this window owes
	local thanking = {}
	local pending = DR.Pending and DR.Pending() or {}
	-- "Take the next rider while one is on the way": a whisper to a rider who is here already (AFTER_CAST) takes the room the
	-- summon leaves. A long thank-you that does not fit is offered while the portal is up, not on a click of its own before it.
	local castFirst = chat == "macro" and call("Crewed") == true
	local function owed(late)
		for _, w in ipairs(pending) do
			if (castFirst and AFTER_CAST[w.kind] == true) == late and add({ whisper(w.c, w.kind) }) then
				marks[#marks + 1] = { kind = w.kind, c = w.c }
				doing[#doing + 1] = W.Lf("%s %s", VERB[w.kind] or W.L["Tell"], short(w.c.name)) -- ("Thank Ann": a language may put the name first)
				says[#says + 1] = W.Lf("whispers %s %s", short(w.c.name), SAY[w.kind] or w.kind)
				if w.kind == "thanks" or w.kind == "tip" then thanking[w.c.key] = true end
			end
		end
	end
	if chat == "macro" then
		owed(false)
		if castFirst then
			ritual()
			owed(true)
		end
	elseif chat == "box" and pending[1] then
		plan.box = pending[1]
		doing[#doing + 1] = W.Lf("%s %s (chat box)", VERB[pending[1].kind] or W.L["Tell"], short(pending[1].c.name))
		says[#says + 1] = W.Lf("puts %s for %s into the chat box", SAY[pending[1].kind] or pending[1].kind, short(pending[1].c.name))
	end

	-- 3. riders who are done leave the group: at once (2.6.1 loop) or only when full and another rider is waiting
	if opts().kickNow == true then
		local t = now()
		if opts().kickAfter ~= false and W.InGroup() and isLeader() then
			local kicks = 0
			for _, c in ipairs(sorted()) do
				local over = c.state == "done" or (c.state == "paid" and (thanking[c.key] or t - (c.paidAt or c.at or t) > 60))
					or (c.state == "arrived" and c.gifted and not c.walked)
				if over and kicks < 2 and units()[c.key] and not call("IsCrewKey", c.key) and not c.crewRide and (c.kicks or 0) < 3 and t - (c.kickedAt or -100) >= 8 then
					if add({ "/uninvite " .. c.name }) then
						marks[#marks + 1] = { kind = "kick", c = c }
						doing[#doing + 1] = W.Lf("Remove %s", short(c.name))
						says[#says + 1] = W.Lf("takes %s out of the group", short(c.name))
						kicks = kicks + 1
					end
				end
			end
			local expired = call("ExpiredStayCrew")
			if type(expired) == "table" then
				for _, m in ipairs(expired) do
					if kicks < 2 and units()[m.key] and (m.kicks or 0) < 3 and t - (m.kickedAt or -100) >= 8 then
						if add({ "/uninvite " .. m.name }) then
							marks[#marks + 1] = { kind = "kick", c = m, crew = true }
							doing[#doing + 1] = W.Lf("Remove %s", short(m.name))
							says[#says + 1] = W.Lf("takes %s out of the group", short(m.name))
							kicks = kicks + 1
						end
					end
				end
			end
		end
	else
		local finish = call("FinishedInGroup")
		local kickTarget = type(finish) == "table" and finish[1] or nil
		local isCrewKick = false
		if not kickTarget then
			local expired = call("ExpiredStayCrew")
			if type(expired) == "table" and expired[1] then
				kickTarget = expired[1]
				isCrewKick = true
			end
		end
		if kickTarget and (tonumber(call("GroupSize")) or 0) + count("invited") >= (tonumber(call("MaxGroup")) or 5) and call("NextWaiting") then
			if add({ "/uninvite " .. kickTarget.name }) then
				marks[#marks + 1] = { kind = "kick", c = kickTarget, crew = isCrewKick }
				doing[#doing + 1] = W.Lf("Make room: %s", short(kickTarget.name))
				says[#says + 1] = W.Lf("takes %s out of the group to make room", short(kickTarget.name))
			end
		end
	end

	-- (4.) then the call for a summoner without Wuber
	if not castFirst then ritual() end
	callStep(plan, add, whisper, chat)

	-- 3b. (run 1 item 6) a rider taken off the list who is still in the group: offered at once, never automatic
	if opts().kickAfter ~= false and W.InGroup() and isLeader() and #lines == 0 and not plan.box then
		local s = DR.StrayIgnored(true)
		if s and add({ "/uninvite " .. s.name }) then
			marks[#marks + 1] = { kind = "kick", c = s }
			doing[#doing + 1] = W.Lf("Remove %s", short(s.name))
			says[#says + 1] = W.Lf("takes %s out of the group", short(s.name))
		end
	end

	if #lines > 0 then plan.type, plan.macrotext = "macro", table.concat(lines, "\n") end
	title(plan)
	if #says > 0 then plan.say = table.concat(says, "; ") end
	return plan
end

-- Nothing the game says would stop this summon now (on a mount the same click gets off it).
local function goesNow(plan)
	local kind = plan.summon and call("SummonTrouble", plan.summon.key)
	return plan.summon ~= nil and (kind == nil or kind == "mounted")
end

function DR.Plan()
	local plan, trade = build(false)
	if trade and tradeYields() then
		local first = build(true)
		if goesNow(first) then
			first.acceptTrade, first.acceptMin = plan.acceptTrade, plan.acceptMin -- (the sound of a right amount still plays)
			DR.turnLine = nil
			return first
		end
	end
	DR.turnLine = plan.turnLine
	return plan
end

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.hook = hook
