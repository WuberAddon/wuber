-- Module: Drive.Plan
-- Purpose: What the big button's next click does: DR.Plan and its steps.
-- API: DR.Plan, DR.ClosedClick, DR.CLOSED_REST (3.0.3), DR.OnlyClicks (3.0.0: this window clicks portals for its captain and does nothing else), DR.PortalWhyLine, DR.WHY_IDS (the words for DR.PortalWhy, Drive.Cast)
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
local function more(n) return n > 0 and (" (+%d)"):format(n) or "" end -- (as many again behind the one who is named)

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

-- "asked for Orgrimmar": a rider on the list who named a place we do not go to since (DR.WantsElsewhere)
local function askedElsewhere(c)
	local place = call("WantsElsewhere", c)
	return place and W.Lf("asked for %s", W.PlaceLabel(place)) or nil
end

-- (3.0.0) Can another Warlock of mine summon now: in the group, with a shard, and standing where I stand (at that place)? Without one
-- there is no other window to go to.
local function otherLock(place)
	place = place or call("PlaceOf", W.myKey)
	for _, k in ipairs(call("CastOrder", place) or {}) do
		if k ~= W.myKey and call("CanCast", k) == true then return true end
	end
	return false
end

-- (3.0.0) The card itself opens or resumes (plan.turnOn: "open" or "resume"; Drive.Button, a mouse click only). There is no secure
-- action in such a plan, so the click that opens casts, invites and whispers nothing. words: the ones that ask for that click.
-- Not in the first moments after a rider's trade window has closed: the second click of a double click on the trade lands here.
local function turnsOn(plan, what, words, resting)
	local t = DR.lastTrade
	local rest = resting or t and t.rider and now() - (t.closedAt or -100) < DR.TRADE_REST
	plan.sub = words and (rest and "" or words) or plan.sub
	if call("Role") == "driver" and not rest then plan.turnOn = what end
end

-- (3.0.0) Somebody who said Yes to clicking and cannot summon (any other class, or a Warlock without the spell): the driver's words and buttons (Close, Skip, "whisper word") mean nothing
-- in their window. Raid summons have pages of their own. (Such a Warlock's Role stays "driver": leading the group, their window invites.)
function DR.OnlyClicks()
	return call("IsCaptain") == false and mode() ~= "raid" and (call("Role") == "helper" or call("CantSummon", W.myKey) == true)
end
local function waitHere(plan)
	plan.title, plan.sub = W.L["Wait here"], W.L["click the portal when it opens"]
end

-- (3.0.0) Somebody the driver invited by hand while a rider waited, far away: with nothing else to do the click makes them a rider, as "Add
-- rider" on their row does (UI.Driver.Rows). Never without the click, for they may only have come along. A click counts once the words
-- have stood ADD_REST seconds: it may have been meant for the words before.
local ADD_REST = 0.6
local offered -- { c, at }: whom the plan before this one offered (nil: nobody), since when
local function addStep(plan, c, was)
	offered = was and was.c == c and was or { c = c, at = now() }
	local since = offered.at
	plan.color, plan.whom = "go", c.key
	plan.title = W.L["Add rider"] .. " · " .. short(c.name)
	plan.sub = W.Lf("came with %s?", short(c.cameWith))
	plan.say = W.Lf("puts %s in your queue", short(c.name))
	plan.lead = { name = c.name, run = function() -- (Drive.Button: a step that is no secure action)
		if now() - since < ADD_REST or DR.customers[c.key] ~= c or c.state ~= "lead" or not units()[c.key] then return end
		call("Invite", c)
		call("Changed")
	end }
end

-- (3.0.3) Closed, and the riders who are there still get their ride (Stop's own words): plan.rest. The button then does for them what it does
-- while open, and nothing for anybody new. A row it is about: in the group; paid and kept by the Stop (c.stayed) and still outside; or paid
-- and out of the group a moment ago, with the thank-you still to come (as long as an open driver keeps that row: DR.QueueTick).
local function restRow(c)
	if type(c) ~= "table" or c.state == "lead" then return false end
	return units()[c.key] ~= nil or c.stayed == true and (c.state == "queued" or c.state == "invited")
		or c.gone == true and c.state == "paid" and not c.thanked and now() - (c.at or 0) <= 120
end
local function restHere()
	for _, c in pairs(DR.customers or {}) do if restRow(c) then return true end end
	return false
end
-- Those of them who are not served yet. Not one in the group whom no summon of mine is for as things are: here already, wants another
-- place, called it off, or offline for longer than an open driver waits. (Dead, or offline a moment: they are waited for.)
local function restLeft(plan)
	local out = {}
	for _, c in ipairs(sorted()) do
		local u, s = units()[c.key], c.state
		local left = restRow(c) and s ~= "paid" and s ~= "done"
		if left and s == "arrived" then left = not c.walked and due(c) > 0
		elseif left and s == "joined" then
			left = not (plan.station and c.station and c.station ~= plan.station) and c.cancelled ~= "app" and not call("HereFor", c, u)
				and call("PlaceStale", c) ~= true and not call("WantsElsewhere", c)
				and not (c.offlineAt and call("Online", u) == false and now() - c.offlineAt >= (DR.OFFLINE_GRACE or 60))
		end
		if left then out[#out + 1] = c end
	end
	return out
end

-- Why Open (raid: Start) would be refused now, in the words of its grey button; nil: it would open.
local function refusedWhy(raid)
	local words = W.Driver and W.Driver.OPEN_WHY or {}
	if raid then
		if call("IsCaptain") == false then return words.member end
		local can, why = call("CanRunRaid")
		return can == false and (why or W.L["You need lead or assist"]) or nil
	end
	-- (2.4.8) Open is refused until the crew is in the group: say why and what to do
	if call("IsCaptain") ~= false and call("CrewStops") == true then return DR.CREW_LINE end
	return not W.IsWarlock() and #(call("Summoners") or {}) == 0 and words.summoner or nil
end

-- (3.0.3) Closed, and the button has just served the last rider: whoever clicks on through a ride must not open with the click after it. For
-- CLOSED_REST s, counted anew from every click on it, "Closed" offers nothing; the Open buttons work at once. serving: the plan before this
-- one had somebody to serve (kept through a fight, in which the button is empty: the rest begins after it).
DR.CLOSED_REST = 3
local serving, restTill
local function restAnew()
	restTill = now() + DR.CLOSED_REST
	W.After(DR.CLOSED_REST + 0.05, function() if restTill and now() >= restTill then restTill = nil call("Changed") end end)
end
local function restsNow()
	if serving and W.InCombat() then return true end
	if serving then
		serving = nil
		restAnew()
	end
	return restTill ~= nil and now() < restTill
end
function DR.ClosedClick() -- (Drive.Button: a click on the big button, before its plan is made afresh)
	if restTill and now() < restTill then restAnew() end
end

-- "Closed": the click opens (raid: starts), when Open would not be refused.
local function closedPlan(plan, raid)
	plan.nobody = true
	plan.color, plan.title = "off", raid and W.L["Raid summons stopped"] or W.L["Closed"]
	plan.sub = refusedWhy(raid)
	turnsOn(plan, "open", not plan.sub and (raid and W.L["Click here to start raid summons"] or W.L["Click here to start taking riders"]) or nil, not raid and restsNow())
	if DR.OnlyClicks() then plan.title, plan.sub = W.L["Wait here"], W.L["your driver is closed right now"] end
	local _, driver = DR.WantedBy()
	if driver then -- (their Yes stands right under it, UI.Driver.Mini: nothing here opens anything)
		plan.title, plan.sub, plan.turnOn = W.Lf("%s's crew", W.ShowName(driver, "driver", "full")), W.L["click the portal when it opens"], nil
		plan.titleSize = "heading"
	end
	return plan
end

local function idlePlan(plan, was)
	local clicks = DR.OnlyClicks()
	local rest = plan.rest and restLeft(plan) or nil -- (closed: only they count here, and with none left it says so)
	if rest and not rest[1] then return closedPlan(plan) end
	plan.why = "waiting-for-riders" -- (for the log: why there is nothing to click)
	if clicks and not (W.Advanced and W.Advanced()) then return waitHere(plan) end
	local waiting, arrived, invited, queued, joined
	local owing = 0
	for _, c in ipairs(rest or sorted()) do
		if c.state == "joined" and units()[c.key] and not (plan.station and c.station and c.station ~= plan.station) then joined = joined or c end
		if c.state == "waiting" or rest and c.state == "summoning" then waiting = waiting or c
		elseif c.state == "arrived" and not c.walked and due(c) > 0 then arrived, owing = arrived or c, owing + 1
		elseif c.state == "invited" then invited = invited or c
		elseif c.state == "queued" then queued = queued or c end
	end
	local paused = not rest and call("IsPaused") == true
	local autoLine = call("AutoPauseLine") -- (driver auto pause) "Paused: away" and the like, or nil
	-- (2.4.8) paused for the crew: what to do instead of "until you are back"
	local crewLine = autoLine and call("AutoPauseReason") == "crew" and (call("CrewWaitLine") or DR.CREW_LINE) or nil
	if autoLine and call("AutoPauseReason") == "shards" and call("IsWarlock") then crewLine = W.L["Drain Soul a mob as it dies to make more."] end
	-- (2.4) a rider DR.NextSummon passed over because the game says they have a summon waiting already (DR.SummonHeld)
	local held = call("SummonHeld", plan.station)
	local closed = not rest and not joined and call("LeadClosed") or nil -- (2.9.6) the Warlock who leads is closed: no rider comes
	local friend = not (rest or closed or clicks or autoLine or paused) and isLeader() and call("FriendAway") or nil
	if waiting then
		plan.color = "wait"
		plan.title = W.Lf("Summon sent to %s", short(waiting.name))
		plan.sub = W.L["waiting for them to accept it"]
		plan.why, plan.whom = "summon-sent-not-accepted-yet", waiting.key
	elseif type(held) == "table" then
		heldWords(plan, held)
		plan.why, plan.whom = "they-have-a-summon-waiting", held.key
	elseif arrived then
		plan.color = "wait"
		plan.why, plan.whom = "waiting-for-their-gold", arrived.key
		plan.title = W.Lf("Waiting for %s's %s", short(arrived.name), money(due(arrived))) .. more(owing - 1)
		plan.sub = W.L["they open a trade with any of you and type the gold"]
	elseif friend then
		addStep(plan, friend, was)
	elseif invited then
		plan.title = W.Lf("Invited %s", short(invited.name))
		plan.why, plan.whom = "waiting-for-them-to-join", invited.key
		plan.sub = askedElsewhere(invited) or W.L["waiting for them to join the group"]
	elseif closed then
		local who = W.ShowName(DR.WhoShown(closed), "driver")
		plan.color = "wait"
		plan.why, plan.whom = "group-leader-is-closed", closed
		plan.title = call("NetDriver") == true and W.L["Riders see you as paused"] or W.L["Riders can't see you"]
		plan.sub = W.Lf("%s leads the group: only the leader can invite. Ask %s to make you leader.", who, who)
	elseif clicks and (autoLine or paused or not queued and not joined) then
		waitHere(plan)
	elseif autoLine and queued then
		plan.color = "wait"
		plan.why, plan.whom = "auto-pause-" .. tostring(call("AutoPauseReason")), queued.key
		plan.title = autoLine
		plan.titleSize = "heading"
		plan.sub = crewLine or W.Lf("%s waiting: nobody new is invited until you are back", count("queued"))
	elseif queued and paused then
		plan.color = "wait"
		plan.title = W.Lf("Paused · %s waiting", count("queued"))
		turnsOn(plan, "resume", W.L["Click here to take riders again"])
	elseif queued then
		-- (2.9.6) not the leader's window, and the leader's has not said that they are in its queue
		plan.title = (isLeader() or queued.listed) and W.Lf("%s is in the queue", short(queued.name)) or W.Lf("%s asked for a summon", short(queued.name))
		-- (r30 HUNT-12) "Invite riders who whisper me" off: nothing invites them by itself, a click on the name does
		local byHand = call("ClickInvites", queued) == true
		-- (3.0.0) the pump's own reason: while the game refuses addon invites, or they asked for another place, there is no room to wait for
		local why = byHand and "invites-only-by-my-click" or isLeader() and call("WhyNoInvite") or "group-leader-has-to-invite"
		plan.why, plan.whom = why, queued.key
		local off = rest and call("AutoPauseReason") -- (closed: no pause of its own is said, and it still holds their invite)
		plan.sub = off and (off == "crew" and DR.CREW_LINE or W.L["nobody new is invited until you are back"])
			or (byHand and W.L["click a name in the list to invite"])
			or not isLeader() and W.L["the group leader invites"]
			or why == "switched-off-after-a-refusal" and W.L["the game refuses addon invites"] .. " · " .. W.L["you invite riders yourself"]
			or askedElsewhere(queued) or why == "my-invites-for-this-minute-are-used" and W.L["any moment now"]
			or W.L["the invite goes out as soon as there is room"]
	elseif autoLine then -- (3.0.0: also while paused by hand, for Resume would not bring riders)
		plan.color = "wait"
		plan.why = "auto-pause-" .. tostring(call("AutoPauseReason"))
		plan.title = autoLine
		plan.titleSize = "heading"
		plan.sub = crewLine or W.L["nobody new is invited until you are back"]
	elseif paused then
		plan.color = "wait"
		plan.title = W.L["Paused"]
		turnsOn(plan, "resume", W.L["Click here to take riders again"])
	elseif joined then
		-- (run 1 item 8) a rider is in the group but DR.NextSummon passed over them: say why, not "waiting for riders"
		local u = units()[joined.key]
		plan.color = "wait"
		plan.title = W.Lf("%s is in the group", short(joined.name))
		plan.whom = joined.key
		if call("Online", u) == false then plan.sub, plan.why = W.L["they are offline"], "rider-is-offline"
		elseif call("HereFor", joined, u) then plan.sub, plan.why = W.L["they are already here - no summon needed"], "rider-is-already-here"
		elseif call("Dead", u) == true then plan.sub, plan.why = W.L["they are dead: no summon can reach them"], "rider-is-dead"
		elseif askedElsewhere(joined) then plan.sub, plan.why = askedElsewhere(joined), "rider-asked-for-another-place"
		elseif call("PlaceStale", joined) == true then plan.sub, plan.why = W.L["they asked for another place"], "rider-asked-for-another-place"
		else plan.sub, plan.why = W.L["no summon to send right now"], "no-summon-possible-now" end
	else
		local stray = DR.StrayIgnored and DR.StrayIgnored()
		if stray then
			plan.color = "wait"
			plan.title = W.Lf("%s is in the group", short(stray.name))
			plan.sub = W.L["taken off the list: right-click their portrait to remove them"]
			plan.why, plan.whom = "taken-off-the-list-but-in-the-group", stray.key
			return plan
		end
		local leads = call("LedByOther") -- (3.0.0) a clicker, a friend or a rider leads: nobody can invite, so no rider comes
		if leads then
			local who = W.ShowName(DR.WhoShown(leads), "driver")
			plan.color = "wait"
			plan.why, plan.whom = "group-leader-has-to-invite", leads
			plan.title = call("NetDriver") == true and W.L["Riders see you as paused"] or W.L["Riders can't see you"]
			plan.sub = W.Lf("%s leads the group: only the leader can invite. Ask %s to make you leader.", who, who)
			return plan
		end
		local dest = call("Dest") or ""
		plan.title = W.L["Open · waiting for riders"]
		local fare = money(tonumber(W.Char().price) or W.MIN_PRICE)
		if W.Advanced and W.Advanced() then
			plan.sub = W.Lf("%s to %s · whisper word: %s", fare, W.PlaceLabel(tostring(dest)), DR.Keyword and DR.Keyword() or "summon")
		else
			plan.sub = W.Lf("%s to %s", fare, W.PlaceLabel(tostring(dest)))
		end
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

-- (3.0.0) The rule of this button: who can be summoned right now is summoned, whatever the settings say. A trade, the whispers
-- and the removals share that click where they fit, go while the own portal is up, or come when nobody can be summoned. So a
-- trade with the right gold waits for the cast to run, and is then what the button offers. One exception, for the gold: the
-- driver's click on it during a cast was not taken by the game (t.castClick, Drive.Button): then it goes first, once.
local function tradeYields()
	local t = DR.trade
	local c = t and t.key and DR.customers and DR.customers[t.key]
	if not c or not t.ready then return false end
	return t.mine == 1 or not t.castClick or now() - t.castClick < 1
end

-- Who has landed and still owes, in few words for the small line: "Dan owes 1g (+2)" (two more owe as well); nil: nobody.
local function owedLine()
	local first, others = nil, 0
	for _, c in ipairs(sorted()) do
		if c.state == "arrived" and not c.walked and due(c) > 0 then
			if first then others = others + 1 else first = c end
		end
	end
	if not first then return nil end
	return short(first.name) .. " " .. W.Lf("owes %s", money(due(first))) .. more(others)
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
		plan.say = W.Lf("accepts the trade: %s from %s", money(t.money), who)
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

-- The rider of my own running summon whose greeting had no room beside the cast: it goes now. nil: nobody.
local function lateGreet()
	local c = DR.cast and DR.cast.name and call("Find", DR.cast.name)
	local unit = type(c) == "table" and c.state == "summoning" and owesGreet(c) and units()[c.key]
	if not unit then return nil end
	return macroLength({ whisper(c, "greet"), "/target [@" .. unit .. "]", "/cast " .. ritualName() }) > DR.MACRO_MAX and c or nil
end

-- The cast step (Warlocks only): adds greet + target + cast; a greeting that has no room there comes after it (lateGreet).
local function castStep(plan, add, whisperOf, mode, ask)
	local o = opts()
	local marks, says = plan.marks, plan.says
	-- (3.0.0) two pressed at once and mine was the cast too many: the click lets go of it first
	if call("StrayCast") == true then add({ "/stopcasting" }) end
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
	if ask then ask(up) end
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
	-- (3.0.0) again: another Warlock's greeting named them, their summon broke off, and now it is mine
	local owes, again = owesGreet(up), call("GreetAgain", up) == true
	if mode == "macro" and (owes or again) then
		local greet = whisperOf(up, "greet")
		-- (2.9.12) a long greeting leaves no room for the whole callout: its few words go instead. Neither fits: only the
		-- callout stays out; the greeting and the summon go as ever
		if callout and (add(withCast({ greet, callout }), true) or brief and add(withCast({ greet, brief }), true)) then
			summon, greets, calledOut = up, true, true
		elseif add(withCast({ greet }), not owes) then -- (a second greeting never takes the room of "/dismount")
			summon, greets = up, true
		end
	end
	-- (behind other lines with no room for its greeting: the whole summon is the next click's; a second greeting never costs a click)
	if not summon and (not marks[1] or mode ~= "macro" or not owes) then
		if callout and add(withCast({ callout }), true) then summon, calledOut = up, true elseif add(cast) then summon = up end
		if summon and mode == "box" and (owes or again) and not plan.box then plan.box = { c = up, kind = "greet" } end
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
		local key = unit and call("Online", unit) ~= false and not call("HereFor", c, unit) and call("Dead", unit) ~= true and call("PlaceStale", c) ~= true and not call("WantsElsewhere", c)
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
			local who = { name = r.name, key = k, caster = W.myKey, state = r.state }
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
	if kind == "dead" then return W.L["you are dead"], "wait"
	elseif kind == "flight" then return W.L["you are on a flight"], "wait"
	elseif kind == "cooldown" then return W.L["summon on cooldown"], "wait"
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
		plan.color, plan.title, plan.sub = "wait", W.Lf("Paused · %s waiting", n), ""
		turnsOn(plan, "resume", W.L["Click here to summon again"])
	elseif W.IsWarlock() and opts().needShards ~= false and (call("Shards") == 0 or plan.simDry) then
		plan.color = "wait"
		if otherLock() then
			plan.title, plan.sub = W.L["No Soul Shards on this Warlock"], W.L["the other summoners take the raiders"]
		else
			plan.title, plan.sub = W.L["You need a Soul Shard"], W.L["Drain Soul a mob as it dies to make more."]
		end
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
-- (W.Lf: they end the button's small line, which wraps and lifts the words.)
DR.WHY_IDS = { "clicker", "nobody", "ticked", "shards", "cooldown" }
function DR.PortalWhyLine(id)
	if id == "clicker" then return W.Lf("only 1 clicker from your crew is here, two are needed") end
	if id == "nobody" then return W.Lf("no clicker from your crew is here, two are needed") end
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

local function title(plan, was)
	local also = #plan.doing > 0 and table.concat(plan.doing, ", ") or nil
	local busyName, busyCaster = plan.busyName, plan.busyCaster
	if busyName then
		if busyCaster == W.myKey then
			plan.color = "wait"
			plan.title = W.Lf("Summoning %s", short(busyName))
			plan.sub = W.L["your crew clicks the portal"]
			local owes = not also and owedLine()
			if owes then plan.sub = plan.sub .. " · " .. owes end
		else
			plan.color = "alert"
			plan.title = W.L["CLICK THE PORTAL"]
			local who = crewName(busyCaster) or W.L["your crew"]
			plan.sub = W.Lf("right-click the portal (%s is casting)", tostring(who))
			-- (a line that also names another job has no room left: /wuber debug has the reason)
			local id = call("PortalWhy", busyCaster)
			local why = not also and id and DR.PortalWhyLine(id)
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
		-- (the gold on offer, then the gold owed, matter more than the count)
		local last = plan.tradeNext or owedLine() or (not trouble and plan.shards and W.Lf("%s shards", plan.shards))
		plan.sub = head .. (also and ("; " .. also) or "") .. (last and (" · " .. last) or "")
	elseif also then
		plan.color = "go"
		plan.title = also
		plan.sub = plan.box and W.L["click, then press Enter to send it"] or "click"
	elseif plan.tradeTitle then
		plan.color, plan.title, plan.sub, plan.why = "wait", plan.tradeTitle, plan.tradeSub, "a-trade-is-open"
	elseif plan.turnHold then
		plan.color, plan.title, plan.sub = "wait", W.Lf("Summon %s", short(plan.turnHold.name)), W.L["a moment - making sure no other summoner takes them"]
		plan.why, plan.whom = "looks-whether-another-summoner-takes-them", plan.turnHold.key
	elseif plan.up and plan.crewHold then
		plan.color = "wait"
		plan.why, plan.whom = "not-enough-of-my-crew-is-here", plan.up.key
		plan.title = W.Lf("%s is in the group", short(plan.up.name))
		plan.sub = call("CrewParkedLine") or call("CrewWaitLine") or DR.CREW_LINE
	elseif plan.up and plan.dry then
		plan.color = "wait"
		plan.why, plan.whom = "no-soul-shards", plan.up.key
		if otherLock(plan.station) then
			plan.title = W.L["No Soul Shards on this Warlock"]
			plan.sub = W.Lf("summon %s from another window", short(plan.up.name))
		else
			plan.title = W.L["You need a Soul Shard"]
			plan.sub = W.L["Drain Soul a mob as it dies to make more."]
		end
		if DR.SimHooks then plan.sub = W.Lf("%s isn't in test mode: a real summon needs Soul Shards", short(plan.up.name)) end
	elseif plan.up and W.IsWarlock() and call("CantSummon", W.myKey) == true then
		plan.color, plan.title, plan.sub = "wait", W.L["No summoning spell on this Warlock"], W.L["click the portal when it opens"]
		plan.why, plan.whom = "no-summoning-spell", plan.up.key
	elseif plan.up and W.IsWarlock() and not plan.mayCast then
		-- (3.0.0) only with "Choose who summons" on. Nobody casts yet: it is their turn, not their summon
		plan.color = "wait"
		plan.title = W.Lf("%s's turn: %s", tostring(call("WhoShown", plan.turn) or W.L["Your crew"]), short(plan.up.name))
		plan.sub = W.L["click the portal here when it opens"]
		turnLine(plan)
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
		idlePlan(plan, was)
	end
end

-- { type, macrotext | clickbutton, marks, box, title, sub, color, say, here, below, turnOn }
-- (here, round 9: the words under the title while the button sits in Wuber's Drive tab, when they
-- differ from sub, which is for the button floating on screen; below: floating with its
-- console under it, when that differs from sub, which is then for the button alone)
-- restFirst (DR.Plan): the whispers and removals before the summon, which cannot go right now; plan.left: some had no room.
local function build(yields, restFirst)
	local plan = { marks = {}, color = "idle", title = "", sub = "", doing = {}, says = {}, lines = 0 }
	local was = offered
	offered = nil
	if call("Lock") ~= nil then
		plan.color, plan.title = "off", W.L["Closed"]
		plan.sub = W.Lf("%s is driving", W.Provider and W.Provider() or W.L["another addon"])
		return plan
	end
	local raid = mode() == "raid"
	local shut = not call("IsOpen")
	if not shut or raid then serving, restTill = nil, nil end
	plan.rest = shut and not raid and restHere() or nil
	if shut and not plan.rest then
		-- (3.0.0) closed with a rider's trade open: the trade, as while open, and nothing that opens
		if not raid then
			if tradeStep(plan, false) then return plan end
			if plan.tradeTitle then
				plan.color, plan.title, plan.sub, plan.why = "wait", plan.tradeTitle, plan.tradeSub, "a-trade-is-open"
				return plan
			end
		end
		return closedPlan(plan, raid)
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

	local thanking, asked = {}, nil
	local pending = DR.Pending and DR.Pending() or {}
	if plan.rest then -- (closed: no word to anybody else, as who asked for a price, was refused or has left)
		for i = #pending, 1, -1 do
			local c = pending[i].c
			if DR.customers[c.key or ""] ~= c or not restRow(c) then table.remove(pending, i) end
		end
	end
	local function tell(c, kind)
		if not add({ whisper(c, kind) }) then plan.left = true return end
		marks[#marks + 1] = { kind = kind, c = c }
		doing[#doing + 1] = W.Lf("%s %s", VERB[kind] or W.L["Tell"], short(c.name)) -- ("Thank Ann": a language may put the name first)
		says[#says + 1] = W.Lf("whispers %s %s", short(c.name), SAY[kind] or kind)
		if kind == "thanks" or kind == "tip" then thanking[c.key] = true end
	end
	local function box(w)
		plan.box = w
		if w.kind == "thanks" or w.kind == "tip" then thanking[w.c.key] = true end -- (the same click takes them out here too)
		doing[#doing + 1] = W.Lf("%s %s (chat box)", VERB[w.kind] or W.L["Tell"], short(w.c.name))
		says[#says + 1] = W.Lf("puts %s for %s into the chat box", SAY[w.kind] or w.kind, short(w.c.name))
	end
	-- (several stations) who is summoned next named no place: they are asked "Where to?" before their summon, not while it runs
	local function ask(c)
		for _, w in ipairs(pending) do
			if w.c == c and w.kind == "where" then
				asked = w
				if chat == "macro" then tell(c, "where") elseif chat == "box" then box(w) end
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
		castStep(plan, add, whisper, chat, not restFirst and ask)
	end
	if not restFirst then ritual() end
	-- 2. the whispers this window owes take the room the summon leaves. What does not fit is offered while the portal is up, not
	-- on a click of its own before the cast.
	if chat == "macro" then
		local greet = lateGreet()
		if greet then tell(greet, "greet") end
		for _, w in ipairs(pending) do
			if w ~= asked then tell(w.c, w.kind) end
		end
	elseif chat == "box" and pending[1] and not plan.box then
		box(pending[1])
	end

	-- 3. riders who are done leave the group: at once (2.6.1 loop) or only when full and another rider is waiting
	-- (seat: somebody waits for a seat and there is none)
	local seat = (tonumber(call("GroupSize")) or 0) + count("invited") >= (tonumber(call("MaxGroup")) or 5) and call(plan.rest and "StayedNext" or "NextWaiting")
	if opts().kickNow == true then
		local t = now()
		if opts().kickAfter ~= false and W.InGroup() and isLeader() then
			local kicks = 0
			for _, c in ipairs(sorted()) do
				-- (paid, and the thanks are another window's, or still to come: a minute, unless their seat is needed now)
				local over = c.state == "done" and not DR.JustRefused(c) or (c.state == "paid" and (thanking[c.key] or seat or t - (c.paidAt or c.at or t) > 60))
					or (c.state == "arrived" and c.gifted and not c.giftHeld and not c.walked) -- (a gift: once it can no longer be taken back)
				if over and kicks < 2 and units()[c.key] and not call("IsCrewKey", c.key) and not c.crewRide and (c.kicks or 0) < 3 and t - (c.kickedAt or -100) >= 8 then
					if add({ "/uninvite " .. c.name }) then
						marks[#marks + 1] = { kind = "kick", c = c }
						doing[#doing + 1] = W.Lf("Remove %s", short(c.name))
						says[#says + 1] = W.Lf("takes %s out of the group", short(c.name))
						kicks = kicks + 1
					else
						plan.left = true -- (no room beside a summon that can't go now: the removal goes first)
					end
				end
			end
			-- (3.0.0) a clicker who stayed on for a while leaves only when their seat is needed: the crew clicks the next portal
			local expired = seat and kicks == 0 and call("ExpiredStayCrew")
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
		if kickTarget and seat then
			if add({ "/uninvite " .. kickTarget.name }) then
				marks[#marks + 1] = { kind = "kick", c = kickTarget, crew = isCrewKick }
				doing[#doing + 1] = W.Lf("Make room: %s", short(kickTarget.name))
				says[#says + 1] = W.Lf("takes %s out of the group to make room", short(kickTarget.name))
			end
		end
	end

	-- (4.) then the call for a summoner without Wuber
	if restFirst then ritual() end
	callStep(plan, add, whisper, chat)

	-- 3b. (run 1 item 6) a rider taken off the list who is still in the group: offered at once, never automatic
	if not plan.rest and opts().kickAfter ~= false and W.InGroup() and isLeader() and #lines == 0 and not plan.box then
		local s = DR.StrayIgnored(true)
		if s and add({ "/uninvite " .. s.name }) then
			marks[#marks + 1] = { kind = "kick", c = s }
			doing[#doing + 1] = W.Lf("Remove %s", short(s.name))
			says[#says + 1] = W.Lf("takes %s out of the group", short(s.name))
		end
	end

	if #lines > 0 then plan.type, plan.macrotext = "macro", table.concat(lines, "\n") end
	title(plan, was)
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
	if plan.rest and not plan.nobody then serving = true end
	if plan.left and plan.summon and not goesNow(plan) then plan = build(false, true) DR.turnLine = nil return plan end
	if trade and tradeYields() then
		local first = build(true)
		if goesNow(first) then
			first.acceptTrade, first.acceptMin = plan.acceptTrade, plan.acceptMin -- (the sound of a right amount still plays)
			DR.turnLine = nil -- (this button summons: it says of nobody that they do)
			return first
		end
	end
	DR.turnLine = plan.turnLine
	return plan
end

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.hook = hook
