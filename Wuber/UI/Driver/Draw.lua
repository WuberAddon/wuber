-- Module: UI.Driver.Draw
-- Purpose: Drawing the console each refresh (status: UI.Driver.State; slot, controls and scroll warnings: UI.Driver.Console; fuel gauge and open header:
--   UI.Driver.Build): ready list, filter, queue, crew
--   names line ("You · Mia · Vex", "Taking turns") and chips, community strip, the "Your business" list at the page's end, drawConsole/drawProvider;
--   the unfolded console's side pane, built and drawn.
-- API: D.RaidTonight, D.ChipCount, D.WhisperWord, D.SideChip, D.PaintSideChip, D.LaySideChips, D.SidePane, D.DrawGlowChip (2.9.0, the
--   GLOW UP chip at the top of the console; UI.Driver.Console chains it onto D.DrawReach),
--   D.DrawConsoleSide (r18: unfolded, the riders stay on the left under the
--   buttons; the side pane has the crew, today's takings and the best hours; r46: a grey "Your summons: about 45 sec"
--   line under the takings figure from DR.SummonAvg, once 3 summons are counted, with its own tip; 2.4 p2: the
--   careful record line from DR.AutoRecordText right under it, with its own tip)
-- (2.6.0 look) the queue's card, the Group Finder card and the provider's request cards are flat (T.FlatCard with
--   UI.Driver.Build's FLAT: see-through on the window's art, a 1 px "line" edge); the gold-edged cards keep their look.
-- Internals: drawConsole, buildConsoleSide, drawLeftEarly, drawFilter, drawNames/takingTurns (the Crew names line and its turn rule), queueCard/layCards (the queue's one card and its dividers), drawProvider, layChips, adv, drawDanger, drawBusiness
-- Uses: UI.Driver.State, UI.Driver.Build
-- Later: UI.Driver.Console (D.Refresh, D.WrapLines, drawSlot, drawControls, drawScrollBanners), UI.Driver.Earnings (D.BuildHeatmap,
--   D.PaintHeatmap, D.TopWindow), UI.Driver.Mini (D.GlowChip, D.PaintGlowChip), UI.Driver.Raid (drawRaid, hideRaid), UI.Driver.Demand (drawLine, hideLine, List, D.DemandCard,
--   drawBusy, hideBusy)
-- Events: listens Listen SETTINGS, GROUPFINDER, FONT_READY, TEXT_SCALE, THEME, THEME_CHANGED (the side pane's epoch); fires -
-- Standalone: no
-- Test: tests/ui/driver/draw_test.lua
-- From: Driver.lua 1489-1979; Driver.lua 2266-2454 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Draw", { "UI.Driver.State", "UI.Driver.Build" })
local StateMod = W.Mod("UI.Driver.State")
local BuildMod = W.Mod("UI.Driver.Build")
local RaidMod = W.Mod("UI.Driver.Raid")
local DemandMod = W.Mod("UI.Driver.Demand")
local ConsoleMod = W.Mod("UI.Driver.Console")
local Char, Crew = StateMod.Char, StateMod.Crew
local IsOpen, IsPaused, IsWarlock, List = StateMod.IsOpen, StateMod.IsPaused, StateMod.IsWarlock, StateMod.List
local MAX_ROWS, N, PAD, PILL_H = StateMod.MAX_ROWS, StateMod.N, StateMod.PAD, StateMod.PILL_H
local Price, Provider, QROW_GAP, QROW_H = StateMod.Price, StateMod.Provider, StateMod.QROW_GAP, StateMod.QROW_H
local Queue, ROW_GAP, ROW_H, RaidMode = StateMod.Queue, StateMod.ROW_GAP, StateMod.ROW_H, StateMod.RaidMode
local S, SLOT_W, call = StateMod.S, StateMod.SLOT_W, StateMod.call
local dr, money, now = StateMod.dr, StateMod.money, StateMod.now
local safeScript, setShown, short = StateMod.safeScript, StateMod.setShown, StateMod.short
local wordsAt, placeAt, showAt = StateMod.wordsAt, StateMod.placeAt, StateMod.showAt
local crewChip, FLAT = BuildMod.crewChip, BuildMod.FLAT
local drawStatus = StateMod.drawStatus
local T = W.Theme
local A = T.Animate
local Try = T.Try

local DR = W.Drive

local D = W.Driver

local function adv()
	return type(W.Advanced) ~= "function" or W.Advanced() == true
end

---------------------------------------------------------------------------
-- Drawing the console
---------------------------------------------------------------------------

-- raiders summoned "tonight": the last six hours (Drive_Log's raid count)
function D.RaidTonight()
	local t = N(call(time))
	local n = N(dr("RaidCount", t and (t - 6 * 3600) or nil))
	return n and math.max(0, math.floor(n)) or 0
end

-- (round 9) the first whisper word riders can use ("summon" when none is set)
function D.WhisperWord()
	local kw = (dr("opts") or {}).keywords
	return type(kw) == "table" and S(kw[1]) or (S(kw) or ""):match("%S+") or "summon"
end

-- (round 9) a summoner chip's count, the same words folded and unfolded: "10 shards" (red at 0),
-- "no Wuber" for a Warlock without the app (nobody sees their shards), else "".
-- D.ChipCount(m) -> words, colour
function D.ChipCount(m)
	local sh = N(m.shards)
	if m.role == "lock" and m.app == false then return W.L["no Wuber"], "muted" end
	-- (design 1) a shard count is not a price: white, never gold (red at 0)
	if m.role == "lock" and sh and sh >= 0 then return W.Lf("%d shards", math.floor(sh)), sh == 0 and "red" or "white" end
	return "", "white"
end

---------------------------------------------------------------------------
-- Version 3: what the page says (Mod.Data) and what its buttons do (Mod.Acts). Mod.Data({ view = }, out) -> out filled again, or
-- nil: there is nothing to show now. Views:
--   "channel" "chosen"  text: Wuber is not on its channel; listed where the driver stands, not where they chose
--   "facts"    list { id, icon, tone, text, tip, tipTitle }: danger, streak, shift, praise (only with arg.calm), pioneer
--   "ready"    title, rows { id, text, fix1, fix2, fix3 (offers) }: what is missing before the driver can start
--   "owing" "left"  title, rows { id, title, sub, tone, block, dismiss (offers) }: who left after and before the summon
--   "raidcard" "hour"  text, yes, no (offers): open to everyone after the raid; WUBER HOUR today
--   "finder"   text, list or remove (an offer): the driver's place in the Group Finder
--   "riders"   title, count (words), queued, coach, places (the filter: { id, place, label, on, ready, closed, tip, tipTitle }),
--              filter, n (riders to list), empty { kind, title, sub, live, tip }, stay (the waiting room's words)
--   "crew"     title, team (words), turns, turnsTip, rows (members, see Mod.Member)
--   "join"     title, text, tip, join (an offer; nil after a refused try); "hint" text, tip, tipTitle
--   "business" which rows of "Your business" show, blockedText, placesText, placesTone
--   "today"    head, gold, avg, avgTip, record, helped; "rank" name, line, share, top, rung, founder, vig, tip; "best" text
--   "provider" title, sub, rows { id, title, sub, state }, head, empty: another addon drives
-- arg.at: the clock (none: now). arg.filter: the place picked. The riders' own rows are UI.Driver.Rows'.
---------------------------------------------------------------------------

-- (reads whose names sound like a change, and the pages a missing thing opens)
local function whisperWord() return D.WhisperWord() end
local function setUpCrew() D.ShowScreen("wizard") end
local function chooseCaster() D.ShowScreen("wizard", 3) end
local function pioneerNo()
	return T.PioneerLook(W.myKey) == "driver" and type(W.PioneerNo) == "function" and W.PioneerNo(W.myKey) or nil
end
local function raidCardDue() return D.ShowRaidCard() == true end
local function hourCardDue()
	return D.ShowWuberHourCard ~= nil and D.ShowWuberHourCard() == true and not (D.WuberHourPopShown and D.WuberHourPopShown())
end

-- [data]
local TONES = { muted = "quiet", white = "white", red = "warn", gold = "fare", amber = "waiting" }
local runs = {} -- [id of a fix] = what its button does: a click runs the one that was drawn
local refused -- the community whose invitation could not be taken

local function offer(o, act, arg, label, tip, tipTitle, style)
	o = o or {}
	o.act, o.arg, o.label, o.tip, o.tipTitle, o.style = act, arg, label, tip, tipTitle, style
	return o
end

local function item(list, n, id, icon, tone, text, tip, tipTitle)
	local it = W.UI.ItemAt(list, n, id)
	it.icon, it.tone, it.text, it.tip, it.tipTitle = icon, tone, text, tip, tipTitle
	return n
end

local function dangerTip(level, ago)
	if level < 2 then
		return W.L["An enemy player who can attack you showed near your summon spot."]
			.. " " .. W.L["Riders booking you see a warning. Wuber can't see players without nameplates, and never stops a booking for it."]
	end
	local mins = ago and math.max(1, math.floor(ago / 60 + 0.5))
	return (mins and W.Lf("Your crew fought enemy players %d min ago.", mins) or W.L["Your crew fought enemy players a few minutes ago."])
		.. " " .. W.L["Riders booking you see a warning that they may land in a fight. It clears after 5 quiet minutes."]
		.. " " .. W.L["Wuber only sees enemy players whose nameplates show."]
end

local function factsData(out, arg)
	local list, n = out.list or {}, 0
	out.list = list
	if not RaidMode() then
		local level, ago = dr("DangerLevel")
		level = N(level) or 0
		if level >= 1 then
			n = item(list, n + 1, "danger", "shield", level >= 2 and "danger2" or "danger1", W.L["Danger nearby · riders are warned"],
				dangerTip(level, N(ago)), W.L["Danger nearby"])
		end
		local streak, tone = D.StreakLine()
		if streak then n = item(list, n + 1, "streak", "ms_flame", TONES[tone] or "fare", streak) end
		local shift, shiftTone = D.ShiftTimerText()
		if shift then n = item(list, n + 1, "shift", "clock", TONES[shiftTone] or "quiet", shift) end
		local praise = arg.calm and D.PraiseLine(arg.at) or nil
		if praise then n = item(list, n + 1, "praise", "star", "fare", praise) end
	end
	local no = pioneerNo()
	if no then n = item(list, n + 1, "pioneer", "crown", "coupon", W.Lf("Pioneer Driver No. %d", no)) end
	W.UI.CutAfter(list, n)
	return n > 0 and out or nil
end

-- while Wuber cannot get on its own channel. While Open, "Can riders see you?" says it: never twice. Not over riders either (they
-- would move down), nor over raid summons, which do not use the channel.
local function channelData(out)
	local hush = (D.DrawReach and dr("IsOpen") == true) or RaidMode() or StateMod.RidersHere()
	out.text = not hush and W.ChannelNote and W.ChannelNote() or nil
	return out.text and out or nil
end

local function chosenData(out)
	local chosen = dr("IsOpen") == true and not RaidMode() and D.Role() ~= "helper" and dr("ChosenMismatch") or nil
	out.text = chosen and W.Lf("You're listed where you stand: go to %s to be listed there", W.PlaceLabel(chosen)) or nil
	return out.text and out or nil
end

-- DR.Readiness() lines that are not ok, each with its ways out, and what only this page knows. While raid summons run only the
-- missing lead is told.
local FIXES = { "fix1", "fix2", "fix3" }
local function readyData(out)
	local rows, n = out.rows or {}, 0
	out.rows = rows
	for id in pairs(runs) do runs[id] = nil end
	local function add(text, fix, fixes)
		for i = 1, n do if rows[i].text:lower() == text:lower() then return end end
		n = n + 1
		local it, k = W.UI.ItemAt(rows, n, text), 0
		it.text = text
		local function way(f)
			f = D.Fix(f)
			if not f or k >= #FIXES then return end
			k = k + 1
			local id = text .. "\n" .. tostring(f.label)
			runs[id] = f.run
			it[FIXES[k]] = offer(it[FIXES[k]], "fix", id, f.label, S(f.tip) or W.L["Puts this right in one click."], S(f.label), "primary")
		end
		if type(fixes) == "table" then for _, f in ipairs(fixes) do way(f) end end
		if k == 0 then way(fix) end
		for i = k + 1, #FIXES do it[FIXES[i]] = nil end
	end
	local runner, raid = D.Role() == "driver", RaidMode()
	local running = raid and IsOpen()
	local list = not running and dr("Readiness") or nil
	for _, l in ipairs(type(list) == "table" and list or {}) do
		if type(l) == "table" and l.ok == false then add(S(l.text) or "", l.fix, l.fixes) end
	end
	if runner and raid then
		local can, why = dr("CanRunRaid")
		if can == false then add(S(why) or W.L["You need lead or assist"]) end
		if not running and #List("Summoners") == 0 then add(W.L["Pick who summons: tap Warlocks"]) end
	elseif runner and not IsWarlock() and #List("Summoners") == 0 then
		add(W.L["Choose who summons"], { label = W.L["Choose"], run = chooseCaster, tip = W.L["Pick the Warlock (a friend or your own) who casts the summons."] })
	end
	local c = Char()
	if c and c.wizard ~= true and runner and not raid then
		local seen = false
		for i = 1, n do
			for _, k in ipairs(FIXES) do if rows[i][k] and rows[i][k].label == W.L["Set up my crew"] then seen = true end end
		end
		if not seen then
			add(W.L["Your crew isn't set up yet"], { label = W.L["Set up my crew"], run = setUpCrew })
		end
	end
	W.UI.CutAfter(rows, n)
	out.title = raid and W.L["Ready to summon?"] or W.L["Ready to drive?"]
	out.tipTitle = raid and W.L["Ready to summon"] or W.L["Ready to drive"]
	return n > 0 and out or nil
end

local function leaversInto(out, list, title, block, dismiss, each)
	if type(list) ~= "table" or #list == 0 then return nil end
	local rows = out.rows or {}
	out.rows, out.title = rows, title
	for i, e in ipairs(list) do
		local it = W.UI.ItemAt(rows, i, e.key)
		it.name = S(e.name)
		each(it, e)
		local arg = it.arg or {}
		it.arg, arg.key, arg.name = arg, e.key, it.name
		it.block = offer(it.block, block, arg, W.L["Block"], W.L["Won't be served again. Undo it in Blocked."], W.L["Block"])
		it.dismiss = offer(it.dismiss, dismiss, e.key, W.L["Dismiss"], W.L["Hide this card without blocking."], W.L["Dismiss"])
	end
	W.UI.CutAfter(rows, #list)
	return out
end
-- riders who left within 30 s after the summon without paying
local function owingData(out)
	return leaversInto(out, dr("LeftUnpaidList"), W.L["Left after the summon"], "blockUnpaid", "dismissUnpaid", function(it, e)
		it.title, it.sub, it.tone = short(e.name), W.Lf("owes %s", money(e.due or 0)), "fare"
	end)
end
-- riders who left the group or declined the invite before the summon, for 30 minutes. Nothing is sent to them.
local function leftData(out)
	return leaversInto(out, dr("LeftEarlyList"), W.L["Left before the summon"], "blockLeft", "dismissLeft", function(it, e)
		it.title = W.ShowName(dr("CleanName", e.name) or S(e.name) or "?", "rider", "as")
		it.sub, it.tone = e.why == "declined" and W.L["declined the invite before the summon"] or W.L["left the group before the summon"], "quiet"
	end)
end

local function raidCardData(out)
	if not raidCardDue() then return nil end
	out.text = W.L["Raid summons are done. Open to everyone for 15 minutes?"]
	out.yes = offer(out.yes, "openRaid", nil, W.L["Open for 15 minutes"])
	out.no = offer(out.no, "skipRaid", nil, W.L["Not now"])
	return out
end
local function hourData(out)
	if not hourCardDue() then return nil end
	out.text = W.L["WUBER HOUR at 4:20"]
	out.yes = offer(out.yes, "joinHour", nil, W.L["Join today"])
	out.no = offer(out.no, "skipHour", nil, W.L["Not today"])
	return out
end

-- (Group Finder, B1) nothing at all, and no C_LFGList call, with the setting off
local function finderData(out)
	local GF = W.GroupFinder
	if type(GF) ~= "table" or not GF.On() then return nil end
	local words, mine = GF.DRAFT_WORDS, GF.MyListing() == true
	out.text = GF.StillListed() == true and words.stillListed or mine and words.listed or words.notListed
	out.list = not mine and offer(out.listKept, "list", nil, words.listButton, words.steps, words.listButton) or nil
	out.remove = mine and offer(out.removeKept, "delist", nil, words.removeButton, words.removeButton, words.removeButton) or nil
	out.listKept, out.removeKept = out.list or out.listKept, out.remove or out.removeKept
	return out
end

-- (2.5.1) a hosting driver may close the window: the big button stays on screen and keeps hosting, unless "Big button on
-- screen" is "Only in Wuber": then the window is needed
local function closeWords()
	local db = W.db and W.db.drive
	local b = type(db) == "table" and type(db.button) == "table" and db.button or {}
	if b.shown == false then return W.L["Keep this window open to summon. The big button is set to show only in Wuber."] end
	return W.L["You can close this window. The big button stays on screen and keeps hosting."]
end

local function placesInto(out, stations, filter)
	local list = out.places or {}
	out.places, out.filter = list, nil
	if #stations < 2 then return W.UI.CutAfter(list, 0) end
	for i = 0, #stations do
		local st = stations[i]
		local place = st and S(st.place) or nil
		local it = W.UI.ItemAt(list, i + 1, place or "all")
		it.place, it.label = place, place and W.PlaceLabel(place) or W.L["All"]
		it.ready, it.closed = st and D.StationReady(st) and true or nil, st and st.open == false or nil
		it.tipTitle = place and W.PlaceLabel(place) or W.L["All places"]
		it.tip = not place and W.L["Show the riders for every place your crew summons to."]
			or it.ready and W.Lf("Show only riders summoned at %s.", W.PlaceLabel(place))
			or W.Lf("Show only riders summoned at %s (not enough people there to click the portal yet).", W.PlaceLabel(place))
		if place and place == filter then out.filter = place end
	end
	W.UI.CutAfter(list, #stations + 1)
	for _, it in ipairs(list) do it.on = it.place == out.filter end
end

local function emptyInto(e, all, filter, helper)
	local open = IsOpen() or helper
	e.sub, e.tip, e.live = nil, nil, nil
	if all > 0 then
		e.kind, e.title, e.sub = "place", W.Lf("Nobody at %s right now", W.PlaceLabel(filter)), W.L["Tap All to see every rider"]
		e.live = open and not IsPaused() or nil
	elseif not open then
		e.kind, e.title = "closed", W.L["You're closed"]
	elseif IsPaused() then
		e.kind, e.title, e.sub = "paused", W.L["Paused"], W.L["No new invites until you resume"]
	else
		e.kind, e.title, e.sub, e.live = "waiting", W.L["Waiting for riders"], W.Lf("Whisper word: %s · or the Wuber app", whisperWord()), true
		if not helper then e.tip = closeWords() end
	end
	return e
end

local function ridersData(out, arg)
	local all, helper = Queue(), D.Role() == "helper"
	local waiting, asking, queued, here = 0, 0, false, 0
	placesInto(out, D.Stations(), arg.filter)
	for _, c in ipairs(all) do
		if c.state == "lead" then asking = asking + 1 elseif c.state ~= "paid" and c.state ~= "done" then waiting = waiting + 1 end
		if c.state == "queued" or c.state == "invited" or c.state == "joined" then queued = true end
		if not out.filter or S(c.station) == out.filter then here = here + 1 end
	end
	out.title = W.L["Riders"]
	out.count = waiting > 0 and W.Lf("%d in progress", waiting) or asking > 0 and W.Plural(asking, "%d asking", "%d asking") or ""
	out.queued, out.n, out.stay, out.empty = queued, here, nil, nil
	out.coach = here > 0 and W.db and not W.db.holdTip and W.L["Tip: hold a name (or tap its Options button) for more."] or nil
	if here == 0 then
		out.emptyKept = emptyInto(out.emptyKept or {}, #all, out.filter, helper)
		if #all == 0 and not helper and not raidCardDue() then out.stay = D.StayLine(false, arg.at) end
		if out.stay then out.stayTip = closeWords() else out.empty = out.emptyKept end
	end
	return out
end

-- One of the crew as a row: Mod.Member(m, turn, out). m is the engine's own (DR.Crew), turn the key of who casts next.
-- id, name, lock (a Warlock), me, count, tone, silent, turn, done (this shift's casts and clicks), tip, tipTitle
function Mod.Member(m, turn, out)
	local it = out or {}
	local count, colour = D.ChipCount(m)
	it.id, it.lock, it.me = m.key or S(m.name), m.role == "lock", m.key == W.myKey
	it.name = it.me and W.L["You"] or StateMod.crewName(m.name)
	it.count, it.tone = count, TONES[colour] or "white"
	it.silent, it.turn = m.silent == true, turn ~= nil and m.key == turn
	local casts, clicks
	if D.CutFor then casts, clicks = D.CutFor(m.key) end
	it.done = casts and D.CutWords and D.CutWords(casts, clicks) or nil
	it.tipTitle = S(m.name) and W.ShowName(m.name, "driver", "as") or W.L["Crew"]
	it.app = m.app
	return it
end
function Mod.MemberTip(it)
	local tip = it.lock and W.L["Summons and clicks."] or W.L["Clicks the portal."]
	if it.lock and it.app == false then tip = tip .. W.L[" No Wuber: nobody sees their Soul Shards."] end
	if it.turn then tip = tip .. W.L[" Casts the next summon."] end
	if it.silent then tip = tip .. W.L[" Not heard from for a while."] end
	return tip .. W.Lf("\nThis shift: %s.\nClick: your crew.", it.done or W.L["no clicks yet"])
end

-- Whether the crew's summoners take turns (Drive.Service): with a main caster the next summon goes down DR.CastOrder to the first
-- summoner who can cast, so two or more in that order (at my station when there are several) take turns. "Whoever clicks" has none.
local function takingTurns()
	if not dr("MainCaster") then return false end
	local _, turn = dr("MayCast")
	if turn == nil then return false end
	local order = dr("CastOrder", dr("MultiStation") and dr("MyStation") or nil)
	return type(order) == "table" and #order >= 2
end

local mine = {} -- (scratch: me, as the engine would list me)
local function crewData(out, arg)
	local rows, n, all = out.rows or {}, 1, out.all or {}
	out.rows, out.all = rows, nil
	local _, turn = dr("MayCast")
	mine.name, mine.key, mine.role = W.Me and W.Me() or W.L["Me"], W.myKey, IsWarlock() and "lock" or "helper"
	mine.shards, mine.app = dr("Shards"), true
	for i = #all, 1, -1 do all[i] = nil end
	all[1] = mine
	for _, m in ipairs(Crew()) do
		if type(m) == "table" and m.here ~= false and not m.me and m.key ~= W.myKey then
			n = n + 1
			all[n] = m
		end
	end
	-- (alone: only the wide page's panel shows me, for my shards)
	if n == 1 and not (arg.wide and D.Role() ~= "helper") then return nil end
	for i, m in ipairs(all) do Mod.Member(m, turn, W.UI.ItemAt(rows, i, m.key or S(m.name))) end
	W.UI.CutAfter(rows, n)
	local total = D.CrewShards(all) -- (I10) the rows' own counts added up
	out.title, out.total = W.L["Crew"], total
	out.team = total and W.Plural(total, "%d shard in the team", "%d shards in the team") or nil
	out.turns = takingTurns() and W.L["Taking turns"] or nil
	out.turnsTip = W.L["Your summoners cast one after another: the star on a chip shows whose turn is next."]
	return out
end

local function invitation()
	local open = type(W.CommunityAvailable) == "function" and call(W.CommunityAvailable) == true
	if not open or (type(W.CommunityMember) == "function" and call(W.CommunityMember) == true) then return false end
	return true, type(W.CommunityInvite) == "function" and call(W.CommunityInvite) or nil
end
local function joinData(out)
	local open, club = invitation()
	if not open or club == nil then return nil end
	out.id, out.title = club, W.L["Join the Wuber community"]
	out.text = refused == club and W.L["Open Guild & Communities (J) to accept"] or W.L["Its member list helps riders find you across realms."]
	out.kept = offer(out.kept, "join", club, W.L["Join"], W.L["Accepts the invitation to the Wuber community. Its member list helps riders find you across realms."], W.L["Join"], "primary")
	out.join = refused ~= club and out.kept or nil
	out.tipTitle = W.L["Wuber community"]
	out.tip = W.L["The community's member list helps riders on other realm copies find you (Guild & Communities, J). No channel, nothing in your chat."]
	return out
end
-- (AUD-182) it talks of the founder's team: hidden off the founder ruleset
local function hintData(out)
	local open, club = invitation()
	if not (open and club == nil and adv() and call(W.OnFounderRuleset) == true) then return nil end
	out.text, out.tipTitle = W.L["Tip: join the Wuber community for more visibility"], W.L["Wuber community"]
	out.tip = W.L["The Wuber community's member list (Guild & Communities, J) helps riders on other realm copies find you. "]
		.. W.L["Ask the founder's team for an invitation. Wuber adds no channel and nothing shows in your chat."]
	return out
end

-- a helper has no Messages and no Blocked; Simple has one "My advert line" row instead of Messages
local function businessData(out, arg)
	local blocked, more, helper = dr("BlockedList"), adv(), D.Role() == "helper"
	local n = type(blocked) == "table" and #blocked or 0
	out.places = arg.places == true or arg.places == nil and DemandMod.IsEligible and DemandMod.IsEligible() == true or false
	out.crew = more or helper or (N(D.CrewCount()) or 0) >= 1
	out.messages, out.advert = more and not helper, not more and not helper
	out.blocked, out.customers, out.earnings = not helper and (more or n > 0), more, true
	out.count, out.blockedText = n, n > 0 and W.Lf("Blocked (%d)", n) or W.L["Blocked"]
	local text, tone
	if out.places and D.PlacesBusinessSub then text, tone = D.PlacesBusinessSub(true) end
	out.placesText, out.placesTone = S(text) or "", TONES[S(tone) or "muted"] or S(tone)
	return out
end

-- today's takings: the Earnings page's own numbers
local function todayData(out)
	if D.Role() == "helper" then return nil end
	local rides, copper = D.Today()
	copper = math.max(0, math.floor((N(copper) or 0) + 0.5))
	out.head = W.Lf("Today's takings · %s", W.Plural(N(rides) or 0, "%d ride", "%d rides"))
	out.gold = copper > 0 and money(copper) or "0g" -- (nothing taken is "0g", never "free")
	out.tipTitle, out.tip = W.L["Today's takings"], W.L["What this character was paid since midnight. Earnings has the rest."]
	-- the average summon, from the third counted ride, worded as the Fly or summon card words one
	local total, cast, n = dr("SummonAvg")
	total, cast, n = N(total), N(cast), N(n)
	out.avg = nil
	if total and cast and n then
		local function about(sec) return W.Lf("about %s", sec < 60 and W.Lf("%d sec", math.floor(sec + 0.5)) or W.UI.Duration(sec)) end
		out.avg, out.avgTitle = W.Lf("Your summons: %s", about(total)), W.L["Your summons"]
		out.avgTip = W.Lf("Request to arrival, averaged over your last %d counted summons. Counted: no queue, arrived, paid by trade. Cast to arrival: %s.", math.floor(n), about(cast))
	end
	out.record, out.recordTitle = S(dr("AutoRecordText")), W.L["Auto-invites"]
	out.recordTip = W.L["Invites Wuber sent by itself after a clear request, and how many of them you marked as wrong."]
	out.helped = S(D.RidersHelpedText())
	return out
end

-- the driver's own rank: title, verified summons and the way to the next one
local function rankData(out)
	local info = D.Role() ~= "helper" and dr("RankInfo") or nil
	if type(info) ~= "table" or not info.title then return nil end
	local ranks, n = type(W.RANKS) == "table" and W.RANKS or {}, math.max(0, math.floor(N(info.n) or 0))
	local here, nxt, nextAt = ranks[info.rung or 0], ranks[(info.rung or -1) + 1], N(info.nextAt)
	out.name, out.line = W.L[info.title], W.Plural(n, "%d summon", "%d summons") -- (rank titles are English ids: translated where shown)
	if nxt and nextAt then out.line = out.line .. " · " .. W.Lf("%d to %s", N(info.toNext) or 0, W.L[nxt.title]) end
	local from = here and N(here.at) or 0
	out.share = nextAt and nextAt > from and math.max(0, math.min(1, (n - from) / (nextAt - from))) or 1
	out.rung, out.top = info.rung, info.rung ~= nil and info.rung >= (W.TOP_RANK_RUNG or 9)
	local me = W.Me and W.Me()
	out.founder = type(W.IsCreator) == "function" and call(W.IsCreator, me) == true
	out.vig = type(W.VigGold) == "function" and call(W.VigGold, me) == true
	out.tipTitle = W.L["Your title"]
	out.tip = W.L["Verified summons count once a rider who asked through Wuber arrives by your summon: once per rider a day, never your crew."]
		.. (nextAt and W.Lf(" The next title comes at %s.", nextAt) or "")
	return out
end

local function bestData(out)
	if D.Role() == "helper" then return nil end
	local from = type(D.TopWindow) == "function" and D.TopWindow(dr("Hours", 7, "me")) or nil
	out.text = from and W.Lf("Top window: %02d:00–%02d:00", from, (from + 3) % 24) or nil
	return out
end

-- another addon drives: its requests, newest first. (Never the old addon's own name on screen.)
local requests = {}
local function providerData(out)
	if dr("Lock") == "rr" then
		out.title, out.sub = W.L["Your old addon is driving"], W.L["Your old addon answers Wuber requests until you switch it off."]
	else
		local name = Provider() or W.L["another addon"]
		out.title, out.sub = W.Lf("Driving with %s", name), W.Lf("%s answers your Wuber requests. Use its window to drive.", name)
	end
	for i = #requests, 1, -1 do requests[i] = nil end
	for _, r in pairs(type(W.incoming) == "table" and W.incoming or requests) do
		if type(r) == "table" and r.id then requests[#requests + 1] = r end
	end
	table.sort(requests, function(a, b) return (N(a.at) or 0) > (N(b.at) or 0) end)
	local rows, n = out.rows or {}, math.min(#requests, 6)
	out.rows = rows
	for i = 1, n do
		local r = requests[i]
		local it, state = W.UI.ItemAt(rows, i, r.id), S(r.stage) or S(r.state) or ""
		it.who = short(r.buyer)
		it.title, it.sub, it.state = it.who, W.Lf("to %s", W.PlaceLabel(S(r.dest)) or "?"), (state:gsub("^%l", string.upper))
		it.price = S(dr("GuildHouseLabel", r.buyer)) or money(r.price) -- (a ride on the house says so, never a fare)
	end
	W.UI.CutAfter(rows, n)
	return out
end

local VIEWS = {
	facts = factsData, channel = channelData, chosen = chosenData, ready = readyData, owing = owingData, left = leftData,
	raidcard = raidCardData, hour = hourData, finder = finderData, riders = ridersData, crew = crewData, join = joinData, hint = hintData,
	business = businessData, today = todayData, rank = rankData, best = bestData, provider = providerData,
}
function Mod.Data(arg, out)
	local view = VIEWS[arg.view]
	if not view then error("UI.Driver.Draw: no view " .. tostring(arg.view)) end
	return view(out or {}, arg)
end
-- the riders the page lists (the engine's own records, for UI.Driver.Rows): all of them, or those of one place
function Mod.Riders(filter, out)
	out = W.UI.CutAfter(out or {}, 0)
	for _, c in ipairs(Queue()) do if not filter or S(c.station) == filter then out[#out + 1] = c end end
	return out
end

-- [acts]
local function redraw(now2, ...)
	D.Refresh(now2)
	return ...
end
Mod.Acts = {
	-- what puts a missing thing right (the engine's own fix, or a page of the setup)
	fix = function(id)
		local run = runs[id]
		if type(run) ~= "function" then return redraw(nil, false, "gone") end
		local ok, err = pcall(run)
		if not ok then W.Error("ready fix", err) end
		return redraw(nil, ok, not ok and "error" or nil)
	end,
	blockUnpaid = function(who)
		dr("BlockLeftUnpaid", who.key)
		return redraw(nil, true)
	end,
	dismissUnpaid = function(key)
		dr("DismissLeftUnpaid", key)
		return redraw(nil, true)
	end,
	blockLeft = function(who)
		local done = dr("BlockLeftEarly", who.key) == true
		if done then StateMod.toast(W.Lf("%s won't be served again. Undo it in Blocked.", W.ShowName(who.name or "?", "rider", "full")), "info") end
		return redraw(nil, done, not done and "gone" or nil)
	end,
	dismissLeft = function(key)
		dr("DismissLeftEarly", key)
		return redraw(nil, true)
	end,
	openRaid = function()
		D.OpenFromRaidCard()
		return true
	end,
	skipRaid = function()
		D.DismissRaidCard()
		return true
	end,
	joinHour = function()
		dr("WuberHourJoinToday")
		if D.HideWuberHourPop then D.HideWuberHourPop() end
		return redraw(true, true)
	end,
	skipHour = function()
		dr("WuberHourSkipToday")
		if D.HideWuberHourPop then D.HideWuberHourPop() end
		return redraw(true, true)
	end,
	list = function()
		D.ShowSheet("gflist")
		return true
	end,
	-- the driver's own click: the only place (besides the offline clicks) the listing is removed
	delist = function()
		local GF = W.GroupFinder
		if type(GF.Delist) == "function" then GF.Delist() end
		return redraw(true, true)
	end,
	-- a real click on Join: the only place the invitation is accepted
	join = function(club)
		local done = type(W.CommunityAccept) == "function" and call(W.CommunityAccept, club) == true
		refused = not done and club or nil
		return redraw(nil, done, not done and "refused" or nil)
	end,
	-- only the riders of one place (nil: of all of them)
	filter = function(place)
		local page = D.ui and D.ui.console
		if page then page.stationFilter = place end
		return redraw(true, true)
	end,
	crew = function()
		D.ShowScreen("crew")
		return true
	end,
}
-- [end]

-- the Ready card: DR.Readiness() lines that are not ok, each with its fix pill. (Round 9, S7) In
-- raid mode it is "Ready to summon?"; while raid summons run it shows only "You need lead or
-- assist" (DR.CanRunRaid false), else it hides.
local function drawReady(v, y)
	local card = v.ready
	local runner, raid = D.Role() == "driver", RaidMode()
	local running = raid and IsOpen()
	local list = not running and dr("Readiness") or nil
	local bad = {}
	if type(list) == "table" then
		for _, l in ipairs(list) do
			if type(l) == "table" and l.ok == false then bad[#bad + 1] = l end
		end
	end
	-- lines only the UI knows to add (the engine's own come first; same words are not repeated)
	local function addBad(text, fix)
		for _, l in ipairs(bad) do if (S(l.text) or ""):lower() == text:lower() then return end end
		bad[#bad + 1] = { ok = false, text = text, fix = fix }
	end
	if runner and raid then
		local can, why = dr("CanRunRaid")
		if can == false then addBad(S(why) or W.L["You need lead or assist"], nil) end
		-- (round 9, S7/S10) one way to pick: the Warlocks pill beside Start (no second button here)
		if not running and #List("Summoners") == 0 then addBad(W.L["Pick who summons: tap Warlocks"], nil) end
	elseif runner and not IsWarlock() and #List("Summoners") == 0 then
		-- a runner who isn't a Warlock needs a Warlock to cast
		addBad(W.L["Choose who summons"], { label = W.L["Choose"], run = function() D.ShowScreen("wizard", 3) end, tip = W.L["Pick the Warlock (a friend or your own) who casts the summons."] })
	end
	local c = Char()
	if c and c.wizard ~= true and runner and not raid then
		local seen = false
		for _, l in ipairs(bad) do
			local f = D.Fix(l.fix)
			if f and f.label == W.L["Set up my crew"] then seen = true end
		end
		if not seen then
			bad[#bad + 1] = { ok = false, text = W.L["Your crew isn't set up yet"], fix = { label = W.L["Set up my crew"], run = function() D.ShowScreen("wizard") end } }
		end
	end
	local ticks = (runner and not raid and not running and not BuildMod.hasActiveAlertOrQueue()) and dr("FirstShiftTicks") or nil
	if #bad == 0 and not (type(ticks) == "table" and #ticks > 0) then
		BuildMod.hideFirstShift(card)
		card:Hide()
		return y
	end
	local ly = BuildMod.readyTitle(card, #bad > 0, raid)
	-- (2.9.1, compact) the maintainer: "it's still taking up half the screen". One short line per missing item, its
	-- button(s) on the same line, right: 22-high pills (min 56, growing via T.Box for longer words in every language), a
	-- line as tall as its words (never under 24), 2 apart. A line with two or more fixes keeps them on its line too while
	-- its words still fit two lines beside them; only when they don't do the pills go under the words, as before.
	local FIX_H, FIX_MIN, LINE_MIN, MAX_W = 22, 56, 24, SLOT_W - 28
	local function makeReadyFixPill(line)
		local pill = T.Pill(line, W.L["Fix"], "primary", FIX_MIN, FIX_H)
		T.Box(pill.label, pill, { min = FIX_MIN, pad = FIX_H, flow = true })
		safeScript(pill, "OnClick", function(self)
			local fix = self.fixData
			if type(fix) == "table" and type(fix.run) == "function" then
				local ok, err = pcall(fix.run)
				if not ok then W.Error("ready fix", err) end
			end
			D.Refresh()
		end)
		T.Tip(pill, function(self) return S(self.fixData and self.fixData.label) or W.L["Fix"] end,
			function(self) return S(self.fixData and self.fixData.tip) or W.L["Puts this right in one click."] end)
		return pill
	end
	for i, l in ipairs(bad) do
		local line = card.lines[i]
		if not line then
			line = CreateFrame("Frame", nil, card)
			line:SetSize(MAX_W, LINE_MIN)
			line.icon = T.Icon(line, "close", 11, "red", "OVERLAY")
			line.icon:SetPoint("LEFT", line, "LEFT", 0, 0)
			line.text = T.Text(line, "caption", "white", "LEFT", "medium")
			line.text:SetPoint("LEFT", line, "LEFT", 18, 0)
			line.text:SetPoint("RIGHT", line, "RIGHT", -(FIX_MIN + 8), 0)
			T.Lines(line.text, 2)
			line.fix = makeReadyFixPill(line)
			line.fix:SetPoint("RIGHT", line, "RIGHT", 0, 0)
			line.extraFixes = {}
			line:EnableMouse(true)
			T.Tip(line, function() return RaidMode() and W.L["Ready to summon"] or W.L["Ready to drive"] end, function(self) return self.tipText end)
			card.lines[i] = line
		end
		line.tipText = S(l.text) or ""
		line.text:SetText(S(l.text) or "")
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -ly)
		local fixes = {}
		if type(l.fixes) == "table" then
			for _, f in ipairs(l.fixes) do
				local df = D.Fix(f)
				if df then fixes[#fixes + 1] = df end
			end
		end
		if #fixes == 0 then
			local df = D.Fix(l.fix)
			if df then fixes[1] = df end
		end
		for _, p in ipairs(line.extraFixes or {}) do p:Hide() end
		-- the pills first (each as wide as its label needs, HUNT-134), then the room left for the words
		local pills, pillsW = {}, 0
		for j, fix in ipairs(fixes) do
			local pill = j == 1 and line.fix or line.extraFixes[j - 1]
			if not pill then
				pill = makeReadyFixPill(line)
				line.extraFixes[j - 1] = pill
			end
			-- (placed before its label is set: the kit grows a pill to its words only once it has a place)
			if (N(pill:GetNumPoints()) or 0) == 0 then pill:SetPoint("RIGHT", line, "RIGHT", 0, 0) end
			pill.fixData = fix
			pill:SetLabel(fix.label)
			pills[j] = pill
			pillsW = pillsW + (N(pill:GetWidth()) or FIX_MIN) + (j > 1 and 6 or 0)
		end
		if #fixes == 0 then line.fix.fixData = nil line.fix:Hide() end
		local room = MAX_W - 18 - (pillsW > 0 and (pillsW + 8) or 4)
		local words = S(l.text) or ""
		local need = T.MeasureText(words, "caption", "medium")
		-- every word must fit the room on its own (a line breaks only between words; words with no spaces, as in Chinese,
		-- break anywhere)
		local widest = 0
		if words:find(" ", 1, true) then
			for word in words:gmatch("%S+") do widest = math.max(widest, T.MeasureText(word, "caption", "medium")) end
		end
		local inline = #pills <= 1 or (room >= 48 and widest <= room - 2 and need <= room * 2 * 0.9)
		line.icon:ClearAllPoints()
		line.text:ClearAllPoints()
		if inline then
			line.icon:SetPoint("LEFT", line, "LEFT", 0, 0)
			line.text:SetPoint("LEFT", line, "LEFT", 18, 0)
			line.text:SetPoint("RIGHT", line, "RIGHT", -(MAX_W - 18 - room), 0)
			T.Fit(line.text)
			-- (2.8.2) the line is as tall as the lines the text took (two, in a longer language)
			local oneH = math.max(LINE_MIN, math.ceil(N(T.Try(line.text, "GetStringHeight")) or 0) + 6)
			line:SetHeight(oneH)
			local px = 0
			for j = #pills, 1, -1 do
				local pill = pills[j]
				pill:ClearAllPoints()
				pill:SetPoint("RIGHT", line, "RIGHT", -px, 0)
				pill:Show()
				px = px + (N(pill:GetWidth()) or FIX_MIN) + 6
			end
			line:Show()
			ly = ly + oneH + 2
		else
			line.icon:SetPoint("TOPLEFT", line, "TOPLEFT", 0, -4)
			line.text:SetPoint("TOPLEFT", line, "TOPLEFT", 18, -2)
			line.text:SetPoint("TOPRIGHT", line, "TOPRIGHT", -4, -2)
			T.Fit(line.text)
			local textH = math.max(16, N(T.Try(line.text, "GetStringHeight")) or 16)
			local bx, by = 18, textH + 4
			for _, pill in ipairs(pills) do
				local pw = N(pill:GetWidth()) or FIX_MIN
				if bx > 18 and bx + pw > MAX_W then
					bx = 18
					by = by + FIX_H + 4
				end
				pill:ClearAllPoints()
				pill:SetPoint("TOPLEFT", line, "TOPLEFT", bx, -by)
				pill:Show()
				bx = bx + pw + 6
			end
			local rowH = by + FIX_H
			line:SetHeight(rowH)
			line:Show()
			ly = ly + rowH + 4
		end
	end
	for i = #bad + 1, #card.lines do card.lines[i]:Hide() end
	ly = BuildMod.drawFirstShift(card, ticks, #bad > 0, ly)
	card:SetHeight(ly + 6)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	card:Show()
	return y + ly + 6 + 12
end

local OWING_ROW_H = 66
-- Draft card for riders who left within 30s after the summon cast finished without paying (unaccepted).
local function drawOwing(v, y)
	local list = dr("LeftUnpaidList")
	if type(list) ~= "table" or #list == 0 then
		if v.owing then v.owing:Hide() end
		return y
	end
	local card = v.owing
	if not card then
		card = T.Card(v.scroll.content, SLOT_W, 80, { colour = "card", radius = 14, border = "gold" })
		card.title = T.Text(card, "sub", "gold", "LEFT", "bold")
		card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12)
		card.title:SetWidth(SLOT_W - 28)
		card.title:SetText(W.L["Left after the summon"])
		card.rows = {}
		v.owing = card
	end
	local ly = 36
	for i, e in ipairs(list) do
		local row = card.rows[i]
		if not row then
			row = CreateFrame("Frame", nil, card)
			row:SetSize(SLOT_W - 28, OWING_ROW_H)
			row.title = T.Text(row, "body", "white", "LEFT", "bold")
			row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
			row.title:SetWidth(SLOT_W - 28)
			row.sub = T.Text(row, "caption", "gold", "LEFT", "medium")
			row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -20)
			row.sub:SetWidth(SLOT_W - 28)
			T.Lines(row.sub, 2) -- (2.8.2) a longer language wraps; the row grows by the line (below)
			row.block = T.Pill(row, W.L["Block"], "danger", 76, 26)
			row.block:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 2)
			-- (text fit group 6) a longer word grows the pill (what stands beside it follows its edge)
			T.Box(row.block.label, row.block, { min = 76, max = 130, pad = 26, flow = true })
			safeScript(row.block, "OnClick", function(self)
				local p = self:GetParent()
				if p and p.key then dr("BlockLeftUnpaid", p.key) end
				D.Refresh()
			end)
			T.Tip(row.block, W.L["Block"], W.L["Won't be served again. Undo it in Blocked."])
			row.dismiss = T.Pill(row, W.L["Dismiss"], "ghost", 82, 26)
			row.dismiss:SetPoint("LEFT", row.block, "RIGHT", 8, 0)
			safeScript(row.dismiss, "OnClick", function(self)
				local p = self:GetParent()
				if p and p.key then dr("DismissLeftUnpaid", p.key) end
				D.Refresh()
			end)
			T.Tip(row.dismiss, W.L["Dismiss"], W.L["Hide this card without blocking."])
			card.rows[i] = row
		end
		row.key = e.key
		row.title:SetText(short(e.name) .. " · " .. money(e.due or 0))
		row.sub:SetText(W.Lf("left after the summon, unpaid · owes %s", money(e.due or 0)))
		local rowH = OWING_ROW_H + (row.sub.wuberWrapped and (T.DrawnSize("caption") + T.Spacing("caption")) or 0)
		row:SetHeight(rowH)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -ly)
		row:Show()
		ly = ly + rowH + 6
	end
	for i = #list + 1, #card.rows do card.rows[i]:Hide() end
	card:SetHeight(ly + 6)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	card:Show()
	return y + ly + 6 + 12
end

-- (2.3) "Danger nearby · riders are warned": a chip while Drive.Danger's level is 1 or
-- 2 (made the first time it shows; no setting hides it)
local function drawDanger(v, y)
	local level, ago = dr("DangerLevel")
	level = N(level) or 0
	if level < 1 then
		if v.pvp then v.pvp:Hide() end
		return y
	end
	if not v.pvp then
		v.pvp = T.Chip(v.scroll.content, "", "amber")
		v.pvp:EnableMouse(true)
		T.Tip(v.pvp, W.L["Danger nearby"], function(self)
			local mins = self.ago and math.max(1, math.floor(self.ago / 60 + 0.5))
			if self.level >= 2 then
				return (mins and W.Lf("Your crew fought enemy players %d min ago.", mins) or W.L["Your crew fought enemy players a few minutes ago."])
					.. " " .. W.L["Riders booking you see a warning that they may land in a fight. It clears after 5 quiet minutes."]
					.. " " .. W.L["Wuber only sees enemy players whose nameplates show."]
			end
			return W.L["An enemy player who can attack you showed near your summon spot."]
				.. " " .. W.L["Riders booking you see a warning. Wuber can't see players without nameplates, and never stops a booking for it."]
		end)
	end
	v.pvp.level, v.pvp.ago = level, N(ago)
	v.pvp:SetChip(W.L["Danger nearby · riders are warned"], level >= 2 and "red" or "amber")
	v.pvp:ClearAllPoints()
	v.pvp:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	v.pvp:Show()
	return y + 20 + 10
end

-- 2+ stations: filter chips over the queue, "All · Undercity · Orgrimmar"
local function filterChip(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(60, 24)
	b:RegisterForClicks("LeftButtonUp")
	b.fill = T.PillFill(b, "card", 24, "BACKGROUND", 0)
	b.dot = T.Circle(b, 6, "glow", "ARTWORK")
	b.dot:SetPoint("LEFT", b, "LEFT", 10, 0)
	b.label = T.Text(b, "caption", "muted", "LEFT", "medium")
	b.label:SetPoint("LEFT", b, "LEFT", 21, 0)
	T.Press(b, { fill = b.fill })
	safeScript(b, "OnClick", function(self)
		local ui2 = D.ui and D.ui.console
		if ui2 then ui2.stationFilter = self.place end
		D.Refresh(true)
	end)
	T.Tip(b, function(self) return W.PlaceLabel(self.place) or W.L["All places"] end, function(self)
		if not self.place then return W.L["Show the riders for every place your crew summons to."] end
		return self.ready and W.Lf("Show only riders summoned at %s.", W.PlaceLabel(self.place)) or W.Lf("Show only riders summoned at %s (not enough people there to click the portal yet).", W.PlaceLabel(self.place))
	end)
	return b
end

local function drawFilter(v, y, stations)
	v.fchips = v.fchips or {}
	if #stations < 2 then
		for _, b in ipairs(v.fchips) do b:Hide() end
		v.stationFilter = nil
		return y
	end
	local items = { { label = W.L["All"] } }
	local seen = false
	for _, st in ipairs(stations) do
		items[#items + 1] = { label = W.Clean(W.PlaceLabel(S(st.place)), 16), place = S(st.place), ready = D.StationReady(st), off = st.open == false }
		if S(st.place) == v.stationFilter then seen = true end
	end
	if not seen then v.stationFilter = nil end
	local x, c = PAD, v.scroll.content
	for i, it in ipairs(items) do
		local b = v.fchips[i]
		if not b then
			b = filterChip(c)
			v.fchips[i] = b
		end
		b.place, b.ready = it.place, it.ready
		local on = v.stationFilter == it.place
		b.label:SetText(it.label)
		b.label:SetTextColor(T.RGB(on and "ink" or (it.off and "off" or "white")))
		b.fill:SetColor(on and "gold" or "card")
		setShown(b.dot, it.place ~= nil)
		b.dot:SetVertexColor(T.RGB(it.off and "off" or (it.ready and "glow" or "amber")))
		b.label:ClearAllPoints()
		b.label:SetPoint("LEFT", b, "LEFT", it.place and 21 or 12, 0)
		local wdt = math.floor(T.TextWidth(b.label, it.label) + (it.place and 33 or 24))
		b:SetWidth(wdt)
		if x + wdt > PAD + SLOT_W then
			x = PAD
			y = y + 30
		end
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y)
		b:Show()
		x = x + wdt + 6
	end
	for i = #items + 1, #v.fchips do v.fchips[i]:Hide() end
	return y + 32
end

-- (r18) the riders, their place filter and the empty state are always the left column's, folded or
-- unfolded, right under the buttons; the side pane has the crew, today's takings and the best hours
-- (D.DrawConsoleSide), so each rider is still listed once

-- (2.5.1) a hosting driver may close the window: the big button stays on screen (Drive.Button wanted()) and keeps
-- hosting, unless "Big button on screen" is "Only in Wuber" (W.db.drive.button.shown == false): then the window is needed
local function closeWords()
	local db = W.db and W.db.drive
	local b = type(db) == "table" and type(db.button) == "table" and db.button or {}
	if b.shown == false then return W.L["Keep this window open to summon. The big button is set to show only in Wuber."] end
	return W.L["You can close this window. The big button stays on screen and keeps hosting."]
end

-- (look 2.6) The queue's rows sit in one card (v.qcards[1], made in Build), with a 1 px "line" divider between
-- two rows and no gap. A row that jumps below the list's bottom (drawQueue) starts a new card: more are made here.
local function queueCard(v, k)
	local card = v.qcards[k]
	if not card then
		card = CreateFrame("Frame", nil, v.scroll.content)
		card.bg = T.Rounded(card, "card", 14, "BACKGROUND", 0)
		T.FlatCard(card, card.bg, FLAT)
		card.lines = {}
		v.qcards[k] = card
	end
	return card
end

-- (look 2.6) A line that would straddle the bottom of the page's view starts below it instead (the fade says there is
-- more, a scroll brings it in whole), as a rider row does (drawQueue): y where it starts, h its height.
local function belowEdge(v, y, h)
	local view = N(v.scroll:GetHeight()) or 0
	if view > 0 and y < view - 0.5 and y + h > view + 0.5 then return view end
	return y
end

local function hideCards(v, from)
	for k = from, #v.qcards do v.qcards[k]:Hide() end
end

-- segs: { { top, bottom, rows = { row, ... } }, ... } in content units; one card round each, dividers between its rows
-- (2.8.1) a card already laid as asked (same level, place, size, same rows under the same dividers) is left alone: the
-- card keeps what it was last given in card.laid, and a divider is placed again only when its row is not the one it follows.
local function layCards(v, segs)
	local c = v.scroll.content
	for k, sg in ipairs(segs) do
		local card = queueCard(v, k)
		local laid = card.laid
		if not laid then
			laid = { rows = {} }
			card.laid = laid
		end
		local lvl = math.max(0, (N(sg.rows[1]:GetFrameLevel()) or 1) - 1)
		if laid.lvl ~= lvl then
			laid.lvl = lvl
			card:SetFrameLevel(lvl) -- under the rows (they take the mouse; the card does not)
		end
		local h = math.max(1, sg.bottom - sg.top)
		if laid.c ~= c or laid.top ~= sg.top or laid.h ~= h then
			laid.c, laid.top, laid.h = c, sg.top, h
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -sg.top)
			card:SetSize(SLOT_W, h)
		end
		for j = 2, #sg.rows do
			local ln = card.lines[j - 1]
			if not ln then
				ln = T.Line(card, "line", nil, "ARTWORK")
				card.lines[j - 1] = ln
				laid.rows[j] = nil
			end
			if laid.rows[j] ~= sg.rows[j] or not laid.shown or laid.shown < j then
				laid.rows[j] = sg.rows[j]
				ln:ClearAllPoints()
				ln:SetPoint("TOPLEFT", sg.rows[j], "TOPLEFT", 12, 0)
				ln:SetPoint("TOPRIGHT", sg.rows[j], "TOPRIGHT", -12, 0)
				ln:SetHeight(1)
				ln:Show()
			end
		end
		if laid.shown ~= #sg.rows then
			for j = #sg.rows, #card.lines do card.lines[j]:Hide() end
			laid.shown = #sg.rows
			-- a divider hidden here is placed and shown again when its row comes back
			for j = #sg.rows + 1, #card.lines + 1 do laid.rows[j] = nil end
		end
		if not card:IsShown() then card:Show() end
	end
	hideCards(v, #segs + 1)
end

local function drawQueue(v, y, t)
	local c = v.scroll.content
	local all = Queue()
	local helper = D.Role() == "helper"
	placeAt(v.qhead, "TOPLEFT", c, PAD + 4, -y)
	wordsAt(v.qhead, W.L["Riders"])
	showAt(v.qhead, true)
	showAt(v.qcount, true)
	local waiting, asking = 0, 0
	for _, x in ipairs(all) do
		if x.state == "lead" then asking = asking + 1
		elseif x.state ~= "paid" and x.state ~= "done" then waiting = waiting + 1 end
	end
	wordsAt(v.qcount, #all == 0 and "" or (waiting > 0 and W.Lf("%d in progress", waiting) or (asking > 0 and W.Plural(asking, "%d asking", "%d asking") or "")))
	local countRoom, extraY = 200, 0
	if type(D.PlaceReplyChip) == "function" then countRoom, extraY = D.PlaceReplyChip(v, c, y, PAD, SLOT_W) end
	T.Fit(v.qcount)
	-- (arcane fx) the hourglass of stars after the count while a rider waits for their summon (queued, invited, in the
	-- group): a plain click-through frame, still on Light / Off / Reduce motion; made on first use
	local queued = false
	for _, x in ipairs(all) do
		if x.state == "queued" or x.state == "invited" or x.state == "joined" then queued = true break end
	end
	if queued and not v.qglass and W.FX and type(W.FX.Flipbook) == "function" then
		local okG, glass = pcall(W.FX.Flipbook, c, "hourglass", 22)
		if okG and glass then v.qglass = glass end
	end
	if v.qglass then
		local cw = N(T.Try(v.qcount, "GetStringWidth")) or 0
		local glassX = math.min(190, math.ceil(cw) + 6)
		local glassFits = not v.replyChip or not v.replyChip:IsShown() or (extraY or 0) > 0 or (glassX + 22 <= countRoom)
		if queued and glassFits then
			placeAt(v.qglass, "LEFT", v.qcount, glassX, 0)
		end
		setShown(v.qglass, queued and glassFits and not D.SheetOpen())
	end
	y = y + 24 + (extraY or 0)
	local stations = D.Stations()
	D.multiStation = #stations >= 2
	y = drawFilter(v, y, stations)
	local list = all
	if v.stationFilter then
		list = {}
		for _, x in ipairs(all) do if S(x.station) == v.stationFilter then list[#list + 1] = x end end
	end
	if #list == 0 then
		for _, r in ipairs(v.rows) do
			if r:IsShown() then r:Hide() end
			r.c, r.rowSig, r.placedY = nil, nil, nil
		end
		hideCards(v, 1)
		v.more:Hide() -- (2.8.2: written every time: Raid.lua shows, hides and places the same label)
		showAt(v.coach, false)
		local open = IsOpen() or helper
		if #all > 0 and D.StayLine then D.StayLine(true, t) end
		local raidUp = v.raidCard and type(v.raidCard.IsShown) == "function" and call(v.raidCard.IsShown, v.raidCard) == true
		local stayText = (not raidUp and #all == 0 and not helper and not RaidMode() and D.StayLine) and D.StayLine(false, t) or nil
		if stayText then
			local tip = #all == 0 and IsOpen() and not IsPaused() and closeWords() or nil
			return BuildMod.drawStayCard(v, y, stayText, tip)
		end
		if v.stayCard then v.stayCard:Hide() end
		v.empty:ClearAllPoints()
		v.empty:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		if #all > 0 then
			v.empty.text:SetText(W.Lf("Nobody at %s right now", W.PlaceLabel(tostring(v.stationFilter))))
			v.empty.sub:SetText(W.L["Tap All to see every rider"])
			v.empty.sub:Show()
		elseif not open then
			v.empty.text:SetText(W.L["You're closed"])
			v.empty.sub:SetText("")
			v.empty.sub:Hide()
		elseif IsPaused() then
			v.empty.text:SetText(W.L["Paused"])
			v.empty.sub:SetText(W.L["No new invites until you resume"])
			v.empty.sub:Show()
		else
			v.empty.text:SetText(W.L["Waiting for riders"])
			v.empty.sub:SetText(W.Lf("Whisper word: %s · or the Wuber app", D.WhisperWord()))
			v.empty.sub:Show()
		end
		v.empty.icon:SetVertexColor(T.RGB(open and "glow" or "off"))
		if open and not IsPaused() then
			if not v.empty.pulse.running then v.empty.pulse:Start() end
			if not v.empty.spinning then
				v.empty.spinning = A.Spin(v.empty.icon, 6) -- (20 Nov hotfix, the author: too fast) one slow turn every 6 s
			elseif not v.empty.spinOn then
				v.empty.spinning:Start()
			end
			v.empty.spinOn = true
			v.empty.icon:Show()
		else
			if v.empty.pulse.running then v.empty.pulse:Stop() end
			if v.empty.spinning and v.empty.spinOn then v.empty.spinning:Stop() end
			v.empty.spinOn = false
		end
		v.empty:Show()
		local tip = not helper and #all == 0 and IsOpen() and not IsPaused() and closeWords() or nil
		if not tip then
			if v.closeTip then v.closeTip:Hide() end
			return y + 64 + 14
		end
		if not v.closeTip then
			-- made on first use (up to three lines; D.WrapLines: also in the game's own font), so a console that never shows it builds nothing more
			v.closeTip = T.Text(c, "caption", "muted", "LEFT", "regular")
			D.WrapLines(v.closeTip, 3) -- (2.8.2) a third line for a longer language; the height below is measured
			v.closeTip:SetWidth(SLOT_W - 8)
		end
		v.closeTip:SetText(tip)
		v.closeTip:ClearAllPoints()
		v.closeTip:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -(y + 64 + 6))
		v.closeTip:Show()
		local th = math.max(14, math.ceil(N(T.Try(v.closeTip, "GetStringHeight")) or 14))
		return y + 64 + 6 + th + 14
	end
	if D.StayLine then D.StayLine(#all > 0, t) end
	if v.stayCard then v.stayCard:Hide() end
	v.empty:Hide()
	if v.closeTip then v.closeTip:Hide() end
	if v.empty.pulse.running then v.empty.pulse:Stop() end
	-- the one-time coach tip: hold a name for options
	local db = W.db
	if db and not db.holdTip then
		placeAt(v.coach, "TOPLEFT", c, PAD + 4, -y)
		showAt(v.coach, true)
		y = y + 18 + (v.coach.wuberWrapped and (T.DrawnSize("caption") + T.Spacing("caption")) or 0)
		v.coachShown = (v.coachShown or 0) + 1
		if v.coachShown > 40 then db.holdTip = true end
	else
		showAt(v.coach, false)
	end
	-- (decisions I, FAB-10) a row for every listed rider: rows past the first MAX_ROWS are made here, on demand
	-- (plain Buttons, nothing secure); the page's own scroll reaches them. "+N more" stays for a row that cannot be made.
	local n, made = #list, false
	for i = #v.rows + 1, n do
		local okMake, row = pcall(D.Row, c, SLOT_W)
		if not okMake or not row then n = i - 1 break end
		row:SetHeight(QROW_H)
		v.rows[i] = row
		made = true
	end
	if made and W.After then W.After(0.05, function() D.Refresh(true) end) end
	local segs, seg = {}, nil
	local view = N(v.scroll:GetHeight()) or 0 -- (2.8.1) read once: a row's paint does not change the list's view
	for i = 1, #v.rows do
		local r = v.rows[i]
		if i <= n then
			D.FlatRow(r) -- (look 2.6) the card below is the rows' fill
			r.paintH = nil
			D.PaintRow(r, list[i], t)
			-- (2.3.2, S6; r19 tour 43) a row that would straddle the bottom of the list (cut in half by the tab bar) starts below it
			-- instead: the fade says there is more, a scroll brings it in. (look 2.6) Always now, not only under the demand line or
			-- the PvP warning: the rows touch in one card, so a cut row cut the card, and a sheet over the console lay over half a row.
			-- (2.8.2) a row the paint left alone says its height (r.paintH, read once there); else it is read here
			local rh = r.paintH or N(r:GetHeight()) or QROW_H -- (design 3) a row with a third line of chips is taller
			if i > 1 and view > 0 and y < view - 2 and y + rh > view - 2 then
				y = view
				seg = nil -- (look 2.6) a new card from here
			end
			if r.placedY ~= y or r.placedPad ~= PAD or r.placedC ~= c then
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
				r.placedY, r.placedPad, r.placedC = y, PAD, c
			end
			if not seg then
				seg = { top = y, rows = {} }
				segs[#segs + 1] = seg
			end
			seg.rows[#seg.rows + 1] = r
			y = y + rh -- (look 2.6) rows touch: a divider, not a gap, between them
			seg.bottom = y
		else
			if r:IsShown() then r:Hide() end
			r.c, r.rowSig, r.placedY = nil, nil, nil
		end
	end
	layCards(v, segs)
	if n > 0 then y = y + QROW_GAP end -- the gap under the card, as under the last row before
	if #list > n then
		-- (2.8.2) v.more is written every time, not through placeAt/showAt: Raid.lua shows, hides and places the same label
		v.more:ClearAllPoints()
		v.more:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		wordsAt(v.more, W.Lf("+%d more", #list - n))
		v.more:Show()
		y = y + 20
	else
		v.more:Hide()
	end
	return y + 8
end

-- a row of crew chips from y (wrapping); returns the y under them.
local function layChips(pool, parent, list, y, turn)
	local x, rowY = PAD, y
	for i, m in ipairs(list) do
		local b = pool[i]
		if not b then
			b = crewChip(parent)
			pool[i] = b
		end
		b.m = m
		b.turn = turn ~= nil and m.key == turn
		T.SetIcon(b.glyph, m.role == "lock" and "summon" or "ride")
		local silent = m.silent == true
		b.glyph:SetVertexColor(T.RGB(silent and "off" or (m.role == "lock" and "glow" or "gold")))
		local nm = m.key == W.myKey and W.L["You"] or StateMod.crewName(m.name)
		b.name:SetText(nm)
		b.name:SetTextColor(T.RGB(silent and "off" or "white"))
		-- (round 9, S7) "You · 10 shards", never "You10"; "· no Wuber" (D.ChipCount)
		local words, colour = D.ChipCount(m)
		b.count:SetText(words ~= "" and ("· " .. words) or "")
		b.count:SetTextColor(T.RGB(colour))
		setShown(b.star, b.turn)
		local w = 10 + 14 + 6 + T.TextWidth(b.name, nm) + 5 + T.TextWidth(b.count, b.count.wuberText) + (b.turn and 24 or 12)
		w = math.floor(math.max(56, w))
		b:SetWidth(w)
		if x + w > PAD + SLOT_W then
			x = PAD
			rowY = rowY + 36
		end
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -rowY)
		b:Show()
		x = x + w + 6
	end
	for i = #list + 1, #pool do pool[i]:Hide() end
	return rowY + 36
end

-- (look 2.6) Whether the crew's summoners take turns, for the "Taking turns" words on the Crew names line. The rule
-- (Drive.Service): with a main caster (DR.MainCaster: me, a named Warlock or the first ticked summoner) the next
-- summon goes down DR.CastOrder to the first summoner who can cast (DR.MayCast names that turn, the star on the
-- chips), so two or more summoners in that order (at my station when there are several) take turns. "Whoever clicks"
-- (no main caster) has no turn, and one summoner alone has nobody to take turns with.
local function takingTurns()
	if not dr("MainCaster") then return false end
	local _, turn = dr("MayCast")
	if turn == nil then return false end
	local place = dr("MultiStation") and dr("MyStation") or nil
	local order = dr("CastOrder", place)
	return type(order) == "table" and #order >= 2
end

-- (look 2.6) One line under the Crew heading: the crew's names, me first ("You · Mia · Vex"), and "Taking turns" at
-- its right when takingTurns(). The names wrap (never cut); when they do not fit beside "Taking turns" it moves
-- under them. Made on first use. Returns the y under the line.
local function drawNames(v, crew, y)
	local c = v.scroll.content
	if not v.crewNames then
		v.crewNames = T.Text(c, "caption", "muted", "LEFT", "regular")
		D.WrapLines(v.crewNames, 4)
		local b = CreateFrame("Frame", nil, c)
		b:SetHeight(16)
		b.label = T.Text(b, "caption", "glow", "RIGHT", "medium")
		b.label:SetPoint("RIGHT", b, "RIGHT", 0, 0)
		b.label:SetText(W.L["Taking turns"])
		b:EnableMouse(true)
		T.Tip(b, W.L["Taking turns"], W.L["Your summoners cast one after another: the star on a chip shows whose turn is next."])
		v.crewTurns = b
	end
	local names = {}
	for _, m in ipairs(crew) do names[#names + 1] = m.key == W.myKey and W.L["You"] or StateMod.crewName(m.name) end
	local text = table.concat(names, " · ")
	local fs, b = v.crewNames, v.crewTurns
	local full = SLOT_W - 8
	local turns = takingTurns()
	local tw = turns and (math.ceil(type(T.FitWidth) == "function" and T.FitWidth(b.label, W.L["Taking turns"]) or (T.TextWidth(b.label, W.L["Taking turns"]) * 1.08)) + 4) or 0
	if turns then
		b:SetWidth(tw)
		b.label:SetWidth(tw)
	end
	fs:SetWidth(full)
	fs:SetText(text)
	local need = math.ceil(T.TextWidth(fs, text) * 1.07)
	local beside = turns and need <= full - tw - 12
	if beside then fs:SetWidth(full - tw - 12) end
	local h = math.max(14, math.ceil(N(T.Try(fs, "GetStringHeight")) or 14))
	-- never cut by the view's bottom edge: a line that would straddle it starts below it (belowEdge)
	y = belowEdge(v, y, h)
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -y)
	fs:Show()
	if turns then
		b:ClearAllPoints()
		b:SetPoint("TOPRIGHT", c, "TOPRIGHT", -(PAD + 4), -(beside and y or (y + h + 2)))
		b:Show()
		if not beside then
			local y2 = belowEdge(v, y + h + 2, 16) -- (under the names: the same rule for its own line)
			b:ClearAllPoints()
			b:SetPoint("TOPRIGHT", c, "TOPRIGHT", -(PAD + 4), -y2)
			h = y2 + 16 - y
		end
	else
		b:Hide()
	end
	return y + h + 6
end

local function hideNames(v)
	if v.crewNames then
		v.crewNames:Hide()
		v.crewTurns:Hide()
	end
end

local function drawCrew(v, y)
	local c = v.scroll.content
	local crew = {}
	for _, m in ipairs(Crew()) do
		if type(m) == "table" and (m.here ~= false) and not m.me and m.key ~= W.myKey then crew[#crew + 1] = m end
	end
	local _, turn = dr("MayCast")
	if #crew == 0 then
		v.crewHead:Hide()
		v.shards:Hide()
		hideNames(v)
		for _, b in ipairs(v.chips) do b:Hide() end
		return y
	end
	v.crewHead:ClearAllPoints()
	v.crewHead:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -y)
	v.crewHead:Show()
	v.shards:ClearAllPoints()
	v.shards:SetPoint("TOPRIGHT", c, "TOPRIGHT", -(PAD + 4), -y) -- (2.3.2, C8) it had no anchor and never showed
	-- me first, then the crew
	local me = { name = W.Me and W.Me() or W.L["Me"], key = W.myKey, role = IsWarlock() and "lock" or "helper", shards = dr("Shards"), app = true }
	table.insert(crew, 1, me)
	local total = D.CrewShards(crew) -- (round 13, I10) the chips' own counts added up
	v.shards:SetText(total and W.Plural(total, "%d shard in the team", "%d shards in the team") or "")
	v.shards:Show()
	y = drawNames(v, crew, y + 24)
	return layChips(v.chips, c, crew, y, turn) + 8
end

local function hideSell(v)
	for _, f in ipairs({ v.empty, v.crewHead, v.shards }) do f:Hide() end
	-- (2.8.2) the three drawQueue keeps shown or hidden by showAt are hidden through it, so what it remembers stays true
	showAt(v.qhead, false)
	showAt(v.qcount, false)
	showAt(v.coach, false)
	if v.replyChip then v.replyChip:Hide() end
	hideCards(v, 1)
	hideNames(v)
	if v.closeTip then v.closeTip:Hide() end
	if v.stayCard then v.stayCard:Hide() end
	if v.empty.pulse.running then v.empty.pulse:Stop() end
	for _, b in ipairs(v.chips) do b:Hide() end
	for _, b in ipairs(v.fchips or {}) do b:Hide() end
	if v.comm then v.comm:Hide() end
	if v.commHint then v.commHint:Hide() end
	if v.chosenNote then v.chosenNote:Hide() end
	if v.pvp then v.pvp:Hide() end
	if v.streakLine then v.streakLine:Hide() end if v.goalBar then v.goalBar:SetShown(false) end
	if v.praiseLine then v.praiseLine:Hide() end
	if v.shiftLine then v.shiftLine:Hide() end
	if v.pioneerRace then v.pioneerRace:Hide() end
	if v.wuberHourCard then v.wuberHourCard:Hide() end
	if DemandMod.hideLine then DemandMod.hideLine(v) end
	if DemandMod.hideBusy then DemandMod.hideBusy(v) end
	if D.HidePlacesPill then D.HidePlacesPill(v) end
	if v.wanted then v.wanted:Hide() end
	D.multiStation = false
end

-- the Wuber community card at the foot of the scroll (a Join card when invited, else nothing)
local function drawCommunity(v, y)
	local avail = type(W.CommunityAvailable) == "function" and call(W.CommunityAvailable) == true
	local member = avail and type(W.CommunityMember) == "function" and call(W.CommunityMember) == true
	local clubId = (avail and not member and type(W.CommunityInvite) == "function") and call(W.CommunityInvite) or nil
	local card = v.comm
	-- not in the community yet and no invitation: one quiet line with a tip
	if not v.commHint then
		local h = CreateFrame("Frame", nil, v.scroll.content)
		h:SetSize(SLOT_W, 20)
		h.text = T.Text(h, "caption", "muted", "CENTER", "regular")
		h.text:SetAllPoints(h)
		h.text:SetText(W.L["Tip: join the Wuber community for more visibility"])
		h:EnableMouse(true)
		T.Tip(h, W.L["Wuber community"], W.L["The Wuber community's member list (Guild & Communities, J) helps riders on other realm copies find you. "]
			.. W.L["Ask the founder's team for an invitation. Wuber adds no channel and nothing shows in your chat."])
		v.commHint = h
	end
	-- (AUD-182) the tip talks of the founder's team: off the founder ruleset it is hidden
	local hinted = adv() and avail and not member and clubId == nil and call(W.OnFounderRuleset) == true
	setShown(v.commHint, hinted)
	if hinted then
		v.commHint:ClearAllPoints()
		v.commHint:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -(y + 2))
		y = y + 26
	end
	if clubId == nil then
		if card then card:Hide() end
		return y
	end
	if not card then
		card = T.Card(v.scroll.content, SLOT_W, 70, { colour = "card", radius = 14, shadow = false, border = "goldDeep" })
		local crown = T.Icon(card, "crown", 20, "gold", "OVERLAY")
		crown:SetPoint("LEFT", card, "LEFT", 14, 0)
		-- (2.9.1) the Join pill first, wide enough for its word in every language: the title and the line end 8 before it
		card.join = T.Pill(card, W.L["Join"], "primary", 96, 30) -- (96: "Rejoindre", "Beitreten" with the fit margin)
		card.join:SetPoint("RIGHT", card, "RIGHT", -12, 0)
		card.title = T.Text(card, "body", "white", "LEFT", "bold")
		card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 44, -10)
		card.title:SetPoint("RIGHT", card.join, "LEFT", -8, 0)
		card.title:SetText(W.L["Join the Wuber community"])
		T.Lines(card.title, 2) -- (2.9.1) a long title (Russian) wraps beside the Join pill; the card grows to hold it
		card.text = T.Text(card, "caption", "muted", "LEFT", "regular")
		card.text:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)
		card.text:SetPoint("RIGHT", card.join, "LEFT", -8, 0)
		T.Lines(card.text, 3) -- (r47 AUD-163) wraps before it is cut (2.9.1: three lines beside the Join pill's words)
		safeScript(card.join, "OnClick", function()
			-- a hardware click on Join: the only place AcceptInvitation is called
			local fine = type(W.CommunityAccept) == "function" and call(W.CommunityAccept, card.clubId) == true
			card.failed = not fine
			D.Refresh()
		end)
		T.Tip(card.join, W.L["Join"], W.L["Accepts the invitation to the Wuber community. Its member list helps riders find you across realms."])
		card:EnableMouse(true)
		T.Tip(card, W.L["Wuber community"], W.L["The community's member list helps riders on other realm copies find you (Guild & Communities, J). No channel, nothing in your chat."])
		v.comm = card
	end
	if card.clubId ~= clubId then card.failed = nil end
	card.clubId = clubId
	setShown(card.join, not card.failed)
	card.text:SetText(card.failed and W.L["Open Guild & Communities (J) to accept"] or W.L["Its member list helps riders find you across realms."])
	-- (2.9.1) as tall as its lines: 70 for one title line and one or two text lines, more when the title wraps
	T.Fit(card.title) -- (fitted again at the width the Join pill's words left them)
	T.Fit(card.text)
	local cardH = math.max(70, math.ceil(10 + T.TextHeight(card.title) + 3 + T.TextHeight(card.text) + 10))
	card:SetHeight(cardH)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	card:Show()
	return y + cardH + 10
end

-- (Group Finder, B1) with the setting on: one card, the driver's status in the Group Finder, "List me" (a sheet with the steps and
-- the note) and "Remove my listing" (his click calls GF.Delist). Built the first time it is wanted: with the setting off nothing
-- is built, nothing is drawn and no C_LFGList call is made. Its words are W.GroupFinder.DRAFT_WORDS (drafts).
local GF_PAD, GF_PILL_H = 14, 36
local function drawGroupFinder(v, y)
	local GF = W.GroupFinder
	local card = v.gf
	if type(GF) ~= "table" or not GF.On() then
		if card then card:Hide() end
		return y
	end
	local WD = GF.DRAFT_WORDS
	if not card then
		local w = SLOT_W - 2 * GF_PAD
		card = T.Card(v.scroll.content, SLOT_W, 100, { colour = "card", radius = 14, shadow = false })
		T.FlatCard(card, card.bg, FLAT)
		card.status = T.Para(card, "body", "white", w, "medium")
		card.status:SetPoint("TOPLEFT", card, "TOPLEFT", GF_PAD, -GF_PAD)
		card.list = T.Pill(card, WD.listButton, "dark", w, GF_PILL_H)
		card.list.fill:SetColor("raised")
		card.list:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
		safeScript(card.list, "OnClick", function() D.ShowSheet("gflist") end)
		T.Tip(card.list, WD.listButton, WD.steps)
		card.remove = T.Pill(card, WD.removeButton, "dark", w, GF_PILL_H)
		card.remove.fill:SetColor("raised")
		card.remove:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
		-- the driver's own click: the only place (besides the offline clicks) the listing is removed
		safeScript(card.remove, "OnClick", function()
			if type(GF.Delist) == "function" then GF.Delist() end
			D.Refresh(true)
		end)
		T.Tip(card.remove, WD.removeButton, WD.removeButton)
		v.gf = card
	end
	local mine = GF.MyListing() == true
	local still = GF.StillListed() == true
	local text = still and WD.stillListed or (mine and WD.listed or WD.notListed)
	local h = card.status:SetPara(text)
	local yy = GF_PAD + h + 10
	card.list:ClearAllPoints()
	card.remove:ClearAllPoints()
	setShown(card.list, not mine)
	setShown(card.remove, mine)
	local btn = mine and card.remove or card.list
	btn:SetPoint("TOPLEFT", card, "TOPLEFT", GF_PAD, -yy)
	yy = yy + GF_PILL_H + GF_PAD
	card:SetHeight(yy)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	card:Show()
	return y + yy + 8
end

-- (design round 2, item 11) "Your business" at the end of the page, after the riders: the quiet heading, then the
-- one card of rows (built by UI.Driver.Build). "Blocked (2)" in the row's words; a helper has no Messages or Blocked.
local BUSINESS = { above = 16, head = 13, foot = 12, least = 8 } -- least: the smallest space above the heading (drawBusiness)
local function drawBusiness(v, y, eligPlaces)
	local g, links = v.business, v.links
	local n = 0
	local bl = dr("BlockedList")
	if type(bl) == "table" then n = #bl end
	local blocked = links.blocked
	blocked.count = n
	blocked.badge:SetText(n > 99 and "99" or tostring(n))
	blocked:SetLabel(n > 0 and W.Lf("Blocked (%d)", n) or W.L["Blocked"])
	local isAdv = adv()
	local helper = D.Role() == "helper"
	local inCrew = helper or (type(D.CrewCount) == "function" and (N(D.CrewCount()) or 0) >= 1)
	local showPlaces = eligPlaces ~= nil and eligPlaces or (type(DemandMod) == "table" and type(DemandMod.IsEligible) == "function" and DemandMod.IsEligible() == true)
	local showCrew = isAdv or inCrew
	local showMessages = isAdv and not helper
	local showBlocked = not helper and (isAdv or n > 0)
	local showCustomers = isAdv
	local showAdvert = not isAdv and not helper -- (playtest) Simple: one "My advert line" row instead of Messages
	local key = (showPlaces and "1" or "0") .. (showCrew and "1" or "0") .. (showMessages and "1" or "0") .. (showBlocked and "1" or "0") .. (showCustomers and "1" or "0") .. (showAdvert and "1" or "0")
	if v.linksFor ~= key then
		v.linksFor = key
		if links.places then links.places:SetShown(showPlaces) end
		links.crew:SetShown(showCrew)
		links.messages:SetShown(showMessages)
		links.advert:SetShown(showAdvert)
		links.blocked:SetShown(showBlocked)
		links.earnings:SetShown(true)
		links.customers:SetShown(showCustomers)
	end
	if showPlaces and links.places and type(links.places.SetValue) == "function" then
		local psub, ptone = "", "muted"
		if type(D.PlacesBusinessSub) == "function" then
			local txt, tone = D.PlacesBusinessSub(true)
			psub, ptone = S(txt) or "", S(tone) or "muted"
		end
		if links.places.valueText ~= psub then
			links.places.valueText = psub
			links.places:SetValue(psub)
		end
		if links.places.value and links.places.valueTone ~= ptone then
			links.places.valueTone = ptone
			links.places.value:SetTextColor(T.RGB(ptone))
		end
	end
	-- the page scrolls: what comes next simply follows, and the view's bottom edge may cut a row (the fade says more)
	local lead = BUSINESS.head + (N(v.businessHead.gap) or 8)
	local top = y + BUSINESS.above
	-- (look 2.6) the heading itself is never cut by the view's bottom edge (its rows may be, as before). It hangs from the
	-- list's top: its bottom at top + head, its own height above that (taller in some fonts). One that would straddle the
	-- edge is pulled up first, the space above it shrunk down to BUSINESS.least, so it sits whole inside the view; only when
	-- that is not enough does it start below the edge (belowEdge).
	local hh = math.max(BUSINESS.head, math.ceil(N(T.Try(v.businessHead, "GetStringHeight")) or 0), math.ceil(N(T.Try(v.businessHead, "GetHeight")) or 0))
	local hTop = top + BUSINESS.head - hh
	local moved = belowEdge(v, hTop, hh)
	if moved ~= hTop then
		local view = N(v.scroll:GetHeight()) or 0
		local need = hTop + hh - view + 1
		if need <= BUSINESS.above - BUSINESS.least then top = top - need else top = top + (moved - hTop) end
	end
	y = top + lead
	placeAt(g, "TOPLEFT", v.scroll.content, PAD, -y)
	return y + (N(g.height) or 0)
end

-- (left before the summon) Riders who left the group or declined the invite before the summon: a row with
-- Block (the same block as a rider row's, Drive.Queue DR.BlockLeftEarly) and Dismiss, for 30 minutes.
-- Nothing is sent to the rider.
local function pillW(text, min)
	local lw = N(T.MeasureText(S(text) or "", "sub", "medium")) or 0
	return math.max(min, math.ceil(lw * 1.15) + 26 + 4)
end

local function drawLeftEarly(v, y)
	local list = dr("LeftEarlyList")
	if type(list) ~= "table" or #list == 0 then
		if v.leftEarly then v.leftEarly:Hide() end
		return y
	end
	local card = v.leftEarly
	if not card then
		card = T.Card(v.scroll.content, SLOT_W, 80, { colour = "card", radius = 14, border = "gold" })
		card.title = T.Text(card, "sub", "gold", "LEFT", "bold")
		card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12)
		card.title:SetWidth(SLOT_W - 28)
		card.title:SetText(W.L["Left before the summon"])
		card.rows = {}
		v.leftEarly = card
	end
	local ly = 36
	for i, e in ipairs(list) do
		local row = card.rows[i]
		if not row then
			row = CreateFrame("Frame", nil, card)
			row:SetSize(SLOT_W - 28, OWING_ROW_H)
			row.title = T.Text(row, "body", "white", "LEFT", "bold")
			row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
			row.title:SetWidth(SLOT_W - 28)
			row.sub = T.Text(row, "caption", "gold", "LEFT", "medium")
			row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -20)
			row.sub:SetWidth(SLOT_W - 28)
			T.Lines(row.sub, 2) -- (2.8.2) as the unpaid card above: a longer language wraps, the row grows by the line
			-- (the two pills lean on each other, so the kit never grows them: each is as wide as its words need)
			row.block = T.Pill(row, W.L["Block"], "danger", pillW(W.L["Block"], 76), 26)
			row.block:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 2)
			T.Box(row.block.label, row.block, { min = 76, max = 130, pad = 26, flow = true })
			safeScript(row.block, "OnClick", function(self)
				local p = self:GetParent()
				if p and p.key and dr("BlockLeftEarly", p.key) == true then
					StateMod.toast(W.Lf("%s won't be served again. Undo it in Blocked.", W.ShowName(S(p.name) or "?", "rider", "full")), "info")
				end
				D.Refresh()
			end)
			T.Tip(row.block, W.L["Block"], W.L["Won't be served again. Undo it in Blocked."])
			row.dismiss = T.Pill(row, W.L["Dismiss"], "ghost", pillW(W.L["Dismiss"], 82), 26)
			row.dismiss:SetPoint("LEFT", row.block, "RIGHT", 8, 0)
			safeScript(row.dismiss, "OnClick", function(self)
				local p = self:GetParent()
				if p and p.key then dr("DismissLeftEarly", p.key) end
				D.Refresh()
			end)
			T.Tip(row.dismiss, W.L["Dismiss"], W.L["Hide this card without blocking."])
			card.rows[i] = row
		end
		row.key, row.name = e.key, e.name
		row.title:SetText(W.ShowName(dr("CleanName", e.name) or S(e.name) or "?", "rider", "as"))
		row.sub:SetText(e.why == "declined" and W.L["declined the invite before the summon"] or W.L["left the group before the summon"])
		local rowH = OWING_ROW_H + (row.sub.wuberWrapped and (T.DrawnSize("caption") + T.Spacing("caption")) or 0)
		row:SetHeight(rowH)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -ly)
		row:Show()
		ly = ly + rowH + 6
	end
	for i = #list + 1, #card.rows do card.rows[i]:Hide() end
	card:SetHeight(ly + 6)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	card:Show()
	return y + ly + 6 + 12
end

local function drawConsoleNote(v, field, y, text, tone, lines)
	if not text then
		if v[field] then v[field]:Hide() end
		return y
	end
	local fs = v[field]
	if not fs then
		fs = T.Text(v.scroll.content, "caption", tone or "gold", "LEFT", "bold")
		fs:SetWidth(SLOT_W)
		T.Lines(fs, lines or 2)
		v[field] = fs
	end
	fs:SetTextColor(T.RGB(tone or "gold"))
	fs:SetText(text)
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD + 2, -y)
	fs:Show()
	return y + math.max(16, math.ceil(N(fs:GetStringHeight()) or 16)) + 6
end

-- (2.8) the line while Wuber cannot get on its own channel (W.ChannelNote). While Open, "Can riders see you?" says it
-- where that row is in the build (D.DrawReach): never twice. Not over riders either (they would move down; the signal bars' tooltip
-- still says it), and not over raid summons, which do not use the channel.
local function drawChannelNote(v, y)
	local hush = (D.DrawReach and dr("IsOpen") == true) or RaidMode() or StateMod.RidersHere()
	local text = not hush and W.ChannelNote and W.ChannelNote() or nil
	return drawConsoleNote(v, "channelNote", y, text, "gold", 3)
end

local function drawShiftTimer(v, y)
	local text, tone = D.ShiftTimerText()
	if not text then
		if v.shiftLine then v.shiftLine:Hide() end
		return y
	end
	local fs = v.shiftLine
	if not fs then
		fs = T.Text(v.scroll.content, "caption", "muted", "LEFT", "regular")
		fs:SetWidth(SLOT_W)
		T.Lines(fs, 2)
		v.shiftLine = fs
	end
	fs:SetTextColor(T.RGB(tone or "muted"))
	fs:SetText(text)
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD + 2, -y)
	fs:Show()
	local h = math.max(16, math.ceil(N(fs:GetStringHeight()) or 16))
	return y + h + 6
end

local function drawRaidCard(v, y)
	if not D.ShowRaidCard() then
		if v.raidCard then setShown(v.raidCard, false) end
		return y
	end
	local card = v.raidCard
	if not card then
		card = T.Card(v.scroll.content, SLOT_W, 86, { colour = "card", radius = 14, border = "gold" })
		card.text = T.Text(card, "body", "white", "LEFT", "medium")
		card.text:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12)
		card.text:SetWidth(SLOT_W - 28)
		T.Lines(card.text, 3)
		card.text:SetText(W.L["Raid summons are done. Open to everyone for 15 minutes?"])
		card.openBtn = T.Pill(card, W.L["Open for 15 minutes"], "primary", 164, 26)
		card.openBtn.label:ClearAllPoints()
		card.openBtn.label:SetPoint("LEFT", card.openBtn, "LEFT", 10, 0)
		card.openBtn.label:SetPoint("RIGHT", card.openBtn, "RIGHT", -10, 0)
		T.Box(card.openBtn.label, card.openBtn, { min = 130, max = 188, pad = 20, flow = true })
		safeScript(card.openBtn, "OnClick", function() D.OpenFromRaidCard() end)
		card.skipBtn = T.Pill(card, W.L["Not now"], "ghost", 96, 26)
		card.skipBtn.label:ClearAllPoints()
		card.skipBtn.label:SetPoint("LEFT", card.skipBtn, "LEFT", 8, 0)
		card.skipBtn.label:SetPoint("RIGHT", card.skipBtn, "RIGHT", -8, 0)
		T.Box(card.skipBtn.label, card.skipBtn, { min = 76, max = 116, pad = 16, flow = true })
		safeScript(card.skipBtn, "OnClick", function() D.DismissRaidCard() end)
		card.openBtn:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 14, 12)
		card.skipBtn:SetPoint("LEFT", card.openBtn, "RIGHT", 8, 0)
		v.raidCard = card
	end
	card.text:SetText(W.L["Raid summons are done. Open to everyone for 15 minutes?"])
	local th = math.max(20, math.ceil(N(card.text:GetStringHeight()) or 20))
	local h = 12 + th + 10 + 26 + 12
	card:SetHeight(h)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	setShown(card, true)
	return y + h + 12
end

local function drawWuberHourCard(v, y)
	if not (D.ShowWuberHourCard and D.ShowWuberHourCard()) or (D.WuberHourPopShown and D.WuberHourPopShown()) then
		if v.wuberHourCard then setShown(v.wuberHourCard, false) end
		return y
	end
	local card = v.wuberHourCard
	if not card then
		card = T.Card(v.scroll.content, SLOT_W, 82, { colour = "card", radius = 14, border = "gold" })
		card.text = T.Text(card, "body", "gold", "LEFT", "bold")
		card.text:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12)
		card.text:SetWidth(SLOT_W - 28)
		T.Lines(card.text, 2)
		card.text:SetText(W.L["WUBER HOUR at 4:20"])
		local maxBtnW = math.floor((SLOT_W - 28 - 8) / 2)
		card.joinBtn = T.Pill(card, W.L["Join today"], "primary", 120, 26)
		T.Box(card.joinBtn.label, card.joinBtn, { min = 96, max = maxBtnW, pad = 26, flow = true })
		safeScript(card.joinBtn, "OnClick", function()
			dr("WuberHourJoinToday")
			if D.HideWuberHourPop then D.HideWuberHourPop() end
			D.Refresh(true)
		end)
		card.skipBtn = T.Pill(card, W.L["Not today"], "ghost", 104, 26)
		T.Box(card.skipBtn.label, card.skipBtn, { min = 84, max = maxBtnW, pad = 26, flow = true })
		safeScript(card.skipBtn, "OnClick", function()
			dr("WuberHourSkipToday")
			if D.HideWuberHourPop then D.HideWuberHourPop() end
			D.Refresh(true)
		end)
		card.joinBtn:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 14, 12)
		card.skipBtn:SetPoint("LEFT", card.joinBtn, "RIGHT", 8, 0)
		v.wuberHourCard = card
	end
	card.text:SetText(W.L["WUBER HOUR at 4:20"])
	local th = math.max(18, math.ceil(N(card.text:GetStringHeight()) or 18))
	local h = 12 + th + 10 + 26 + 12
	card:SetHeight(h)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	setShown(card, true)
	return y + h + 12
end

local function drawConsole(v)
	local t = now()
	drawStatus(v)
	ConsoleMod.drawSlot(v)
	ConsoleMod.drawControls(v)
	local y = drawChannelNote(v, 2)
	y = D.DrawReach and D.DrawReach(v, y) or y -- (Reach.lua, "Can riders see you?"; nothing after a /reload with the old file list)
	local pioNo = T.PioneerLook(W.myKey) == "driver" and type(W.PioneerNo) == "function" and W.PioneerNo(W.myKey) or nil
	y = drawConsoleNote(v, "pioneerLine", y, pioNo and W.Lf("Pioneer Driver No. %d", pioNo) or nil, "teal")
	y = BuildMod.drawOpenHeader(v, y)
	local chosen = (dr("IsOpen") == true and not RaidMode() and D.Role() ~= "helper") and dr("ChosenMismatch") or nil
	y = drawConsoleNote(v, "chosenNote", y, chosen and W.Lf("You're listed where you stand: go to %s to be listed there", W.PlaceLabel(chosen)) or nil, "amber", 3)
	y = BuildMod.drawTenMore(v, y, t)
	y = drawGroupFinder(v, y) -- (Group Finder, B1) nothing at all with the setting off
	y = drawReady(v, y)
	y = drawOwing(v, y)
	y = drawLeftEarly(v, y)
	y = ConsoleMod.drawScrollBanners(v, y)
	local eligPlaces = false
	if RaidMode() then
		hideSell(v)
		y = drawRaidCard(v, y)
		y = RaidMod.drawRaid(v, y, t)
	else
		RaidMod.hideRaid(v)
		eligPlaces = type(DemandMod) == "table" and type(DemandMod.IsEligible) == "function" and DemandMod.IsEligible() == true
		y = drawDanger(v, y)
		local sText, sTone = D.StreakLine()
		y = drawConsoleNote(v, "streakLine", y, sText, sTone)
		y = BuildMod.drawGoalBar(v, y)
		y = drawShiftTimer(v, y)
		y = drawRaidCard(v, y)
		y = drawWuberHourCard(v, y)
		local pText = (not D.ConsoleHasCard(v, t)) and D.PraiseLine(t) or nil
		y = drawConsoleNote(v, "praiseLine", y, pText, "gold")
		-- (2.3; r18) unfolded: the riders stay on the left under the buttons; the crew, today's takings
		-- and the best hours are in the side pane
		local wide = D.Wide("console")
		-- (round 13, I9) what riders want: folded, a line above the riders; unfolded, a card at the top of the side pane
		if wide then
			if DemandMod.hideLine then DemandMod.hideLine(v) end
		else
			if v.wanted then v.wanted:Hide() end
			if adv() then
				if DemandMod.drawLine then y = DemandMod.drawLine(v, y) end
			elseif DemandMod.hideLine then
				DemandMod.hideLine(v)
			end
		end
		-- (2.6.0) the busy-zone hint: riders heard asking in the last 10 minutes, folded or unfolded
		if DemandMod.drawBusy then y = DemandMod.drawBusy(v, y) end
		y = drawQueue(v, y, t)
		-- (2.9.2) compact "Places right now" pill strictly below active riders (Simple or Advanced, open or closed)
		if wide then
			if D.HidePlacesPill then D.HidePlacesPill(v) end
		elseif D.DrawPlacesPill then
			y = D.DrawPlacesPill(v, y, eligPlaces)
		end
		if wide then
			v.crewHead:Hide()
			v.shards:Hide()
			hideNames(v)
			for _, b in ipairs(v.chips) do b:Hide() end
			if D.DrawConsoleSide then call(D.DrawConsoleSide, v, t) end
		else
			y = drawCrew(v, y)
		end
		y = drawCommunity(v, y)
		y = BuildMod.drawPioneerRace(v, y)
	end
	y = BuildMod.drawFirstShiftCard(v, y, (not RaidMode() and D.Role() == "driver" and BuildMod.hasActiveAlertOrQueue()) and dr("FirstShiftTicks") or nil)
	y = drawBusiness(v, y, eligPlaces)
	v.scroll:SetContentHeight(y + BUSINESS.foot)
	-- (look 2.6, whole rows) the page ends on a whole row and rests at the top of one (the raid page too: its cue reads the clip's height)
	v.scroll:Snap()
end

local function drawProvider(v)
	-- (never the old addon's own name on screen: "your old summoning addon")
	if dr("Lock") == "rr" then
		v.title:SetText(W.L["Your old addon is driving"])
		v.sub:SetText(W.L["Your old addon answers Wuber requests until you switch it off."])
	else
		local name = Provider() or W.L["another addon"]
		v.title:SetText(W.Lf("Driving with %s", name))
		v.sub:SetText(W.Lf("%s answers your Wuber requests. Use its window to drive.", name))
	end
	local top = v.top
	-- the retire card (the old addon, once its data is copied in): UI_Drive.lua
	local retire = D.retire
	if not retire and type(D.screens.retire) == "function" then
		local ok, card = pcall(D.screens.retire, v)
		if ok and type(card) == "table" then
			retire = card
			D.retire = card
		end
	end
	if retire then
		local shown = false
		if type(retire.update) == "function" then shown = call(retire.update) == true end
		if shown then
			retire:ClearAllPoints()
			retire:SetPoint("TOPLEFT", v, "TOPLEFT", PAD, -top)
			top = top + (N(retire:GetHeight()) or 150) + 14
		end
	end
	v.head:ClearAllPoints()
	v.head:SetPoint("TOPLEFT", v, "TOPLEFT", PAD + 4, -top)
	top = top + 24
	local list = {}
	if type(W.incoming) == "table" then
		for _, r in pairs(W.incoming) do
			if type(r) == "table" and r.id then list[#list + 1] = r end
		end
	end
	table.sort(list, function(a, b) return (N(a.at) or 0) > (N(b.at) or 0) end)
	local n = math.min(#list, 6)
	-- (only as many cards as fit under the retire card and the heading: the rest stay out of the list, never below the window)
	local room = N(v:GetHeight()) or 0
	if room > 0 then n = math.min(n, math.max(1, math.floor((room - top) / (ROW_H + ROW_GAP)))) end
	for i = 1, n do
		local r = list[i]
		local card = v.cards[i]
		if not card then
			card = CreateFrame("Frame", nil, v)
			card:SetSize(SLOT_W, ROW_H)
			card.bg = T.Rounded(card, "card", 12, "BACKGROUND", 0)
			T.FlatCard(card, card.bg, FLAT)
			card.name = T.Text(card, "body", "white", "LEFT", "bold")
			card.name:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -7)
			card.name:SetWidth(200)
			card.info = T.Text(card, "caption", "muted", "LEFT", "regular")
			card.info:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -24)
			card.info:SetWidth(220)
			card.state = T.Text(card, "caption", "glow", "RIGHT", "bold")
			card.state:SetPoint("RIGHT", card, "RIGHT", -14, 0)
			card.state:SetWidth(90)
			v.cards[i] = card
		end
		card.name:SetText(short(r.buyer))
		-- (2.8.2) a rider from the driver's own guild with "Guild rides on the house" on: those words, never a fare
		local guildWords = dr("GuildHouseLabel", r.buyer)
		card.info:SetText(W.Lf("to %s", W.PlaceLabel(S(r.dest)) or "?") .. "  ·  " .. (S(guildWords) or money(r.price)))
		local st = S(r.stage) or S(r.state) or ""
		card.state:SetText((st:gsub("^%l", string.upper)))
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", v, "TOPLEFT", PAD, -top)
		card:Show()
		top = top + ROW_H + ROW_GAP
	end
	for i = n + 1, #v.cards do v.cards[i]:Hide() end
	v.empty:ClearAllPoints()
	v.empty:SetPoint("TOPLEFT", v, "TOPLEFT", PAD, -(top + 12))
	setShown(v.empty, #list == 0)
end

---------------------------------------------------------------------------
-- (2.3) The unfolded console: the left keeps the folded console (its slot and the
-- secure GO / ADVERT pills never move); r18: the riders are listed once, on the left right under the buttons,
-- and the side pane has the crew panel (one chip per member: role, name, shards, this shift's casts and
-- clicks), today's takings and the best hours (Earnings' heatmap). "Wanted nearby" is a card on the left
-- under the riders. Nothing secure is ever in the side pane.
---------------------------------------------------------------------------

-- (arcane fx) the title emblem of the driver's rank at the rank card's right, drawn alone (2.6.0: no ring behind it).
-- The founder's own character gets the founder's crest (W.IsCreator on the player). A plain click-through frame with
-- no text; the emblem turns on Full only (W.FX). Made on first use.
local RANK_EMBLEM_ROOM = 40 -- the rank line and bar stop this much short, clear of the emblem
local function rankEmblem(card, rung)
	local FXm = W.FX
	if not (FXm and type(FXm.Flipbook) == "function" and type(FXm.TitleForRung) == "function") then return end
	local founder = type(W.IsCreator) == "function" and type(W.Me) == "function" and call(W.IsCreator, W.Me()) == true
	local id = FXm.TitleForRung(rung, founder)
	if not id then
		if card.emblem then card.emblem:Hide() end
		return
	end
	local book = "title_" .. id
	if type(W.VigGold) == "function" and type(W.Me) == "function" and call(W.VigGold, W.Me()) == true
		and type(FXm.Has) == "function" and FXm.Has(book .. "_gold") then
		book = book .. "_gold"
	end
	if not card.emblem then
		local okE, emb = pcall(FXm.Flipbook, card, book, 30)
		if okE and emb then
			emb:SetPoint("CENTER", card, "RIGHT", -30, 0)
			card.emblem, card.emblemId = emb, book
		end
	elseif card.emblemId ~= book then
		card.emblem:SetBook(book)
		card.emblemId = book
	end
	if card.emblem then card.emblem:Show() end
end

-- (2.8.2) The side pane's parts are placed, sized, worded and shown only by this file, so each remembers what it was last given
-- and is written again only when that changes, or when the theme or a font refreshes (the epoch). Texts compare with what the
-- widget itself holds (wuberText), so a write from anywhere else is seen.
local sideEpoch, sideHooked = 0, false
local function bumpSideEpoch() sideEpoch = sideEpoch + 1 end
W.Listen("FONT_READY", bumpSideEpoch)
W.Listen("TEXT_SCALE", bumpSideEpoch) -- (2.9.0, any size) a window drawn at another size
W.Listen("THEME", bumpSideEpoch)
W.Listen("THEME_CHANGED", bumpSideEpoch)
local function sidePlace(f, rel, x, y)
	local at = f.wuberSideAt
	if not at then
		at = {} -- (a table, so a walk over the widget's fields does not wander off to the frame it is anchored to)
		f.wuberSideAt = at
	end
	if at.epoch == sideEpoch and at.rel == rel and at.x == x and at.y == y then return end
	at.epoch, at.rel, at.x, at.y = sideEpoch, rel, x, y
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", rel, "TOPLEFT", x, y)
end
local function sideSize(f, h)
	if f.wuberSideHEpoch == sideEpoch and f.wuberSideH == h then return end
	f.wuberSideHEpoch, f.wuberSideH = sideEpoch, h
	f:SetHeight(h)
end
local function sideWords(fs, text)
	if fs.wuberSideWordsEpoch ~= sideEpoch or fs.wuberText ~= text then
		fs.wuberSideWordsEpoch = sideEpoch
		fs:SetText(text)
	end
end
local function sideShow(f, on)
	on = on and true or false
	if f.wuberSideOn == on and f.wuberSideOnEpoch == sideEpoch then return end
	f.wuberSideOn, f.wuberSideOnEpoch = on, sideEpoch
	if on then f:Show() else f:Hide() end
end

-- the side pane's content: 324 wide at x 18 of the pane (the scroll is inset 8 each side, the
-- content 10 more), the rider's pages' 18 px padding
-- (round 9, S10) crew cards are the side pane's full width, one to a row
local SIDE_PAD, SIDE_W, CHIP_W = 10, 324, 324

-- a crew panel chip, 324 x 40: role glyph, name, shards (or "no Wuber"), casts and clicks
function D.SideChip(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(CHIP_W, 40)
	b:RegisterForClicks("LeftButtonUp")
	b.bg = T.Rounded(b, "card", 12, "BACKGROUND", 0)
	b.glyph = T.Icon(b, "summon", 14, "glow", "ARTWORK")
	b.glyph:SetPoint("TOPLEFT", b, "TOPLEFT", 10, -7)
	b.name = T.Text(b, "sub", "white", "LEFT", "bold")
	b.name:SetPoint("TOPLEFT", b, "TOPLEFT", 30, -6)
	b.name:SetWidth(CHIP_W - 30 - 110)
	b.count = T.Text(b, "caption", "gold", "RIGHT", "bold")
	b.count:SetPoint("TOPRIGHT", b, "TOPRIGHT", -10, -7)
	b.count:SetWidth(100)
	b.cut = T.Text(b, "caption", "muted", "LEFT", "regular")
	b.cut:SetPoint("TOPLEFT", b, "TOPLEFT", 30, -23)
	b.cut:SetWidth(CHIP_W - 40)
	b.star = T.Icon(b, "star", 10, "glow", "OVERLAY")
	b.star:SetPoint("CENTER", b.glyph, "BOTTOMRIGHT", 1, 1)
	safeScript(b, "OnEnter", function(self) self.bg:SetColor("hover") end)
	safeScript(b, "OnLeave", function(self) self.bg:SetColor("card") end)
	T.Press(b, { fill = b.bg })
	safeScript(b, "OnClick", function() D.ShowScreen("crew") end)
	T.Tip(b, function(self) local n = self.m and S(self.m.name) return n and W.ShowName(n, "driver", "as") or W.L["Crew"] end, function(self)
		local m = self.m or {}
		local t = m.role == "lock" and W.L["Summons and clicks."] or W.L["Clicks the portal."]
		if m.role == "lock" and m.app == false then t = t .. W.L[" No Wuber: nobody sees their Soul Shards."] end
		if self.turn then t = t .. W.L[" Casts the next summon."] end
		if m.silent then t = t .. W.L[" Not heard from for a while."] end
		return t .. W.Lf("\nThis shift: %s.\nClick: your crew.", self.cutWords or W.L["no clicks yet"])
	end)
	return b
end

-- (2.8.1) a chip is painted again only where a value differs from what it was last given: the words, colours and
-- widths are worked out each time (plain Lua) and compared with b.laid, so a change of anything repaints, and a
-- refresh of an unchanged crew makes no widget call. The count's width follows its words and the font the string wears now.
function D.PaintSideChip(b, m, turn)
	b.m, b.turn = m, turn ~= nil and m.key == turn
	local laid = b.laid
	if not laid then
		laid = {}
		b.laid = laid
	end
	local silent = m.silent == true
	local icon = m.role == "lock" and "summon" or "ride"
	local gr, gg, gb = T.RGB(silent and "off" or (m.role == "lock" and "glow" or "white"))
	if laid.icon ~= icon then
		laid.icon = icon
		T.SetIcon(b.glyph, icon)
	end
	if laid.gr ~= gr or laid.gg ~= gg or laid.gb ~= gb then
		laid.gr, laid.gg, laid.gb = gr, gg, gb
		b.glyph:SetVertexColor(gr, gg, gb)
	end
	local nameText = m.key == W.myKey and W.L["You"] or W.ShowName(S(m.name) or "?", "driver", "full")
	if laid.nameText ~= nameText then
		laid.nameText = nameText
		b.name:SetText(nameText)
	end
	local nr, ng, nb = T.RGB(silent and "off" or "white")
	if laid.nr ~= nr or laid.ng ~= ng or laid.nb ~= nb then
		laid.nr, laid.ng, laid.nb = nr, ng, nb
		b.name:SetTextColor(nr, ng, nb)
	end
	local words, colour = D.ChipCount(m) -- (round 9) the folded chips' words
	-- (text fit group 6) the count is as wide as its words (the game's measure, 100 at least) and the name takes the rest
	local c = b.count
	local wordsKey = S(words) or ""
	if laid.words ~= wordsKey or laid.px ~= c.wuberPx or laid.base ~= c.wuberBase or laid.weight ~= c.wuberWeight or laid.poppins ~= T.poppins then
		local cw = math.max(100, math.ceil(N((T.FitWidth(c, wordsKey))) or 0) + 2)
		local cwSet = math.min(cw, CHIP_W - 30 - 10 - 60)
		if laid.cw ~= cwSet then
			laid.cw = cwSet
			c:SetWidth(cwSet)
			b.name:SetWidth(CHIP_W - 30 - 10 - cwSet)
		end
		c:SetText(words)
		laid.words, laid.countRaw = wordsKey, words
		laid.px, laid.base, laid.weight, laid.poppins = c.wuberPx, c.wuberBase, c.wuberWeight, T.poppins
	elseif laid.countRaw ~= words then
		laid.countRaw = words
		c:SetText(words)
	end
	local cr, cg, cb = T.RGB(colour)
	if laid.cr ~= cr or laid.cg ~= cg or laid.cb ~= cb then
		laid.cr, laid.cg, laid.cb = cr, cg, cb
		c:SetTextColor(cr, cg, cb)
	end
	local casts, clicks
	if D.CutFor then casts, clicks = D.CutFor(m.key) end
	b.cutWords = D.CutWords and D.CutWords(casts, clicks) or nil
	local cutText = b.cutWords or ""
	if laid.cut ~= cutText then
		laid.cut = cutText
		b.cut:SetText(cutText)
	end
	if laid.star ~= b.turn then
		laid.star = b.turn
		setShown(b.star, b.turn)
	end
end

-- lays chips one to a row (the pane's full width) from y; returns the y under them. A chip already at its place is
-- left there (and shown if it was hidden).
function D.LaySideChips(pool, parent, list, y, turn)
	for i, m in ipairs(list) do
		local b = pool[i]
		if not b then
			b = D.SideChip(parent)
			pool[i] = b
		end
		D.PaintSideChip(b, m, turn)
		local at = -(y + (i - 1) * 46)
		if b.layParent ~= parent or b.layAt ~= at then
			b.layParent, b.layAt = parent, at
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", parent, "TOPLEFT", SIDE_PAD, at)
		end
		if not b:IsShown() then b:Show() end
	end
	for i = #list + 1, #pool do
		if pool[i]:IsShown() then pool[i]:Hide() end
	end
	return y + #list * 46
end

-- (2.9.0) GLOW UP: the chip at the top of the Drive tab's console (UI.Driver.Mini builds and paints it: D.GlowChip,
-- D.PaintGlowChip), under "Can riders see you?" and above everything else on the page. Nothing while the glow is off.
-- UI.Driver.Console chains it onto D.DrawReach (Reach.lua) because the console's draw (drawConsole) already calls that hook
-- with the page's running y; a /reload with the old file list (no Reach.lua) still draws the chip.
function D.DrawGlowChip(v, y)
	if type(v) ~= "table" or not (v.scroll and v.scroll.content) then return y end
	local info = type(D.GlowChipInfo) == "function" and D.GlowChipInfo() or nil
	if not info then
		if v.glowChip then v.glowChip:Hide() end
		return y
	end
	v.glowChip = v.glowChip or D.GlowChip(v.scroll.content)
	local _, h = D.PaintGlowChip(v.glowChip, info)
	v.glowChip:ClearAllPoints()
	v.glowChip:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", N(StateMod.PAD) or 10, -y)
	v.glowChip:Show()
	return y + (N(h) or 22) + 8
end

local sides = {} -- page -> the side pane's parts (made by the page's build)

local function sidePane(holder)
	local p = { holder = holder, rows = {}, chips = {}, fchips = {} }
	-- (round 9, S10) every driver page's two panes: a thin line down the side pane's left edge, so
	-- the left pane (its footer included) is a bounded column
	p.divider = T.Line(holder, "line", 0.8)
	p.divider:SetWidth(1)
	p.divider:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -6)
	p.divider:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, 6)
	p.scroll = T.Scroll(holder)
	p.scroll:SetPoint("TOPLEFT", holder, "TOPLEFT", 8, -2)
	p.scroll:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -8, 2)
	p.w = SIDE_W -- what fits in it at x SIDE_PAD
	p.content = p.scroll.content
	return p
end
D.SidePane = sidePane

local function buildConsoleSide(holder)
	if sides.console then return end
	local p = sidePane(holder)
	local c = p.content
	p.crewHead = T.Text(c, "body", "white", "LEFT", "bold")
	p.crewHead:SetText(W.L["Crew"])
	p.shards = T.Text(c, "caption", "muted", "LEFT", "medium")
	p.shards:SetPoint("LEFT", p.crewHead, "RIGHT", 8, 0)
	p.shards:SetWidth(220)
	-- (r18) today's takings: the Earnings page's own "Today" numbers (D.Today), one card
	p.today = T.Card(c, SIDE_W, 64, { colour = "card", radius = 18, shadow = false })
	p.today.head = T.Text(p.today, "sub", "muted", "LEFT", "medium")
	p.today.head:SetPoint("TOPLEFT", p.today, "TOPLEFT", 14, -12)
	p.today.head:SetWidth(SIDE_W - 28)
	p.today.head:SetText(W.L["Today's takings"])
	p.today.gold = T.Text(p.today, "title", "gold", "LEFT", "bold")
	p.today.gold:SetPoint("TOPLEFT", p.today, "TOPLEFT", 14, -30)
	p.today.gold:SetWidth(SIDE_W - 28)
	p.today:EnableMouse(true)
	T.Tip(p.today, W.L["Today's takings"], W.L["What this character was paid since midnight. Earnings has the rest."])
	-- (r46, FEAT-01) the average summon: one grey line under the gold figure (shown from the third counted ride), its own tip
	p.today.avgHit = CreateFrame("Frame", nil, p.today)
	p.today.avgHit:SetSize(SIDE_W - 28, 16)
	p.today.avgHit:SetPoint("TOPLEFT", p.today, "TOPLEFT", 14, -56)
	p.today.avgHit:EnableMouse(true)
	p.today.avg = T.Text(p.today.avgHit, "caption", "muted", "LEFT", "medium")
	p.today.avg:SetPoint("LEFT", p.today.avgHit, "LEFT", 0, 0)
	p.today.avg:SetWidth(SIDE_W - 28)
	p.today.avgHit:Hide()
	-- (2.4, p2) the careful record: one grey line under the summons line, hidden while DR.AutoRecordText() is nil
	p.today.recordHit = CreateFrame("Frame", nil, p.today)
	p.today.recordHit:SetSize(SIDE_W - 28, 16)
	p.today.recordHit:SetPoint("TOPLEFT", p.today, "TOPLEFT", 14, -56)
	p.today.recordHit:EnableMouse(true)
	T.Tip(p.today.recordHit, W.L["Auto-invites"], W.L["Invites Wuber sent by itself after a clear request, and how many of them you marked as wrong."])
	p.today.record = T.Text(p.today.recordHit, "caption", "muted", "LEFT", "medium")
	p.today.record:SetPoint("LEFT", p.today.recordHit, "LEFT", 0, 0)
	p.today.record:SetWidth(SIDE_W - 28)
	p.today.recordHit:Hide()
	-- (2.6.4, 06b) riders helped: all-time paid rides delivered and this shift
	p.today.helpedHit = CreateFrame("Frame", nil, p.today)
	p.today.helpedHit:SetSize(SIDE_W - 28, 16)
	p.today.helpedHit:SetPoint("TOPLEFT", p.today, "TOPLEFT", 14, -56)
	p.today.helped = T.Para(p.today.helpedHit, "caption", "muted", SIDE_W - 28, "medium")
	p.today.helped:SetPoint("TOPLEFT", p.today.helpedHit, "TOPLEFT", 0, 0)
	p.today.helpedHit:Hide()
	-- (2.4) the driver's own rank: title, verified summons and progress to the next title
	p.rank = T.Card(c, SIDE_W, 54, { colour = "card", radius = 18, shadow = false })
	p.rank.text = T.Text(p.rank, "sub", "white", "LEFT", "medium")
	p.rank.text:SetPoint("TOPLEFT", p.rank, "TOPLEFT", 14, -12)
	p.rank.text:SetWidth(SIDE_W - 28 - RANK_EMBLEM_ROOM)
	p.rank.bar = T.Bar(p.rank, SIDE_W - 28 - RANK_EMBLEM_ROOM, 6, "accent")
	p.rank.bar:SetPoint("TOPLEFT", p.rank.text, "BOTTOMLEFT", 0, -8)
	p.rank:EnableMouse(true)
	T.Tip(p.rank, W.L["Your title"], function(self)
		local body = W.L["Verified summons count once a rider who asked through Wuber arrives by your summon: once per rider a day, never your crew."]
		if self.nextAt then return body .. W.Lf(" The next title comes at %s.", self.nextAt) end
		return body
	end)
	p.rank:Hide()
	-- the best hours: the Earnings heatmap (D.BuildHeatmap, made on first use: Earnings loads later) and its top window
	p.top = T.Text(c, "caption", "muted", "LEFT", "medium")
	p.top:SetWidth(SIDE_W - 8)
	sides.console = p
end

-- the side pane while the console is unfolded (drawn with the console, once a second or sooner):
-- (r18) the crew, today's takings and the best hours; the riders are on the left, once
function D.DrawConsoleSide(v)
	local p = sides.console
	if not p then return end
	if not sideHooked then
		sideHooked = true
		if type(T.OnTheme) == "function" then T.OnTheme(Mod, bumpSideEpoch) end
	end
	local c = p.content
	local y = 2
	local helper = D.Role() == "helper"
	-- (round 13, I9; r18; 2.9.2) "Places right now": unified card at the top of the side pane whenever PlaceSummary has >= 1 entry
	-- (D.DemandCard, UI.Driver.Demand's, made on first use)
	local DemandMod = W.Mod("UI.Driver.Demand")
	local places = type(DemandMod) == "table" and type(DemandMod.PlaceList) == "function" and DemandMod.PlaceList() or {}
	if #places > 0 and type(D.DemandCard) == "function" then
		if not p.wanted then
			p.wanted = D.DemandCard(c, SIDE_W)
			v.wanted = p.wanted
		end
		local h = p.wanted:Update()
		if h > 0 then
			p.wanted:ClearAllPoints()
			p.wanted:SetPoint("TOPLEFT", c, "TOPLEFT", SIDE_PAD, -y)
			p.wanted:Show()
			y = y + h + 2
		else
			p.wanted:Hide()
		end
	elseif p.wanted then
		p.wanted:Hide()
	end
	-- the crew panel: me first, then everyone here (alone: my own chip, my shards and casts)
	local crew = {}
	for _, m in ipairs(StateMod.Crew()) do
		if type(m) == "table" and m.here ~= false and not m.me and m.key ~= W.myKey then crew[#crew + 1] = m end
	end
	local show = not helper or #crew > 0
	sideShow(p.crewHead, show)
	sideShow(p.shards, show)
	if show then
		table.insert(crew, 1, { name = W.Me and W.Me() or W.L["Me"], key = W.myKey, role = StateMod.IsWarlock() and "lock" or "helper",
			shards = StateMod.dr("Shards"), app = true })
		sidePlace(p.crewHead, c, SIDE_PAD + 4, -y)
		-- (round 13, I10) the team's total: the chips' own counts added up (UI.Driver.State)
		local total = D.CrewShards and D.CrewShards(crew) or nil
		sideWords(p.shards, total and ("· " .. W.Plural(total, "%d shard", "%d shards")) or "")
		y = y + 20
		local _, turn = StateMod.dr("MayCast")
		y = D.LaySideChips(p.chips, c, crew, y, turn) + 6
	else
		for _, b in ipairs(p.chips) do b:Hide() end
	end
	-- today's takings and the best hours: a driver's (a helper is not paid)
	sideShow(p.today, not helper)
	if p.rank and helper then sideShow(p.rank, false) end
	if p.heat then setShown(p.heat, not helper) end
	sideShow(p.top, not helper)
	if not helper then
		local rides, copper = D.Today()
		local c0 = math.max(0, math.floor((N(copper) or 0) + 0.5))
		sideWords(p.today.gold, c0 > 0 and W.Money(c0) or "0g") -- in letters, gold; nothing taken is "0g", never "free"
		sideWords(p.today.head, W.Lf("Today's takings · %s", W.Plural(N(rides) or 0, "%d ride", "%d rides")))
		-- (r46, FEAT-01) "Your summons: about 45 sec": DR.SummonAvg, worded as the Fly or summon card words a summon
		-- (seconds under a minute, else UI.Duration); nothing before the third counted ride, and the card keeps 64
		local total, cast, n = nil, nil, nil
		if type(DR.SummonAvg) == "function" then total, cast, n = DR.SummonAvg() end
		total, cast, n = N(total), N(cast), N(n)
		-- (2.9.0, any size) the lines under the gold figure start under its real line: the card gives it 26, and the Korean and
		-- Chinese fonts' line is taller than that (a caption stood across its foot at the larger window sizes)
		-- (the Latin fonts' line, 26.4, stays in the 26 as it always has: the card is 64 there, to the unit)
		local drop = math.max(0, math.ceil((N(Try(p.today.gold, "GetStringHeight")) or 0) - 26.5))
		local cardH = 64 + drop
		if total and cast and n then
			local function words(sec)
				return W.Lf("about %s", sec < 60 and W.Lf("%d sec", math.floor(sec + 0.5)) or W.UI.Duration(sec))
			end
			sideWords(p.today.avg, W.Lf("Your summons: %s", words(total)))
			local tipText = W.Lf("Request to arrival, averaged over your last %d counted summons. Counted: no queue, arrived, paid by trade. Cast to arrival: %s.", math.floor(n), words(cast))
			-- (2.8.2) the tip is registered again only when its words (or the epoch) differ
			local hit = p.today.avgHit
			if hit.wuberTipText ~= tipText or hit.wuberTipEpoch ~= sideEpoch then
				hit.wuberTipText, hit.wuberTipEpoch = tipText, sideEpoch
				T.Tip(hit, W.L["Your summons"], tipText)
			end
			sidePlace(hit, p.today, 14, -(56 + drop))
			sideShow(hit, true)
			cardH = 80 + drop
		else
			sideShow(p.today.avgHit, false)
		end
		local rec = type(DR.AutoRecordText) == "function" and S(DR.AutoRecordText()) or nil
		if rec then
			local lineW = SIDE_W - 28
			local rec1 = p.today.record
			if rec1.wuberMeasured ~= rec or rec1.wuberMeasuredEpoch ~= sideEpoch then -- measured once per words and font
				local lines = 1
				if type(T.MeasureText) == "function" then
					local tw = N(T.MeasureText(rec, "caption", "medium")) or 0
					-- (2.8.2) counted by whole words (T.ParaLines), so a wrap never needs a line the card has no room for
					if tw > lineW then lines = math.max(math.ceil(tw / lineW), N(T.ParaLines and T.ParaLines(rec, "caption", "medium", lineW)) or 0) end
				end
				rec1.wuberMeasured, rec1.wuberMeasuredEpoch, rec1.wuberRecLines = rec, sideEpoch, lines
				-- (2.8.2) the card grows by these lines, so the words take them (wrap whole), never one cut line in a tall card
				if lines > 1 then
					D.WrapLines(rec1, lines)
				elseif rec1.wuberLines then -- (the line is short again: one line as built)
					rec1.wuberLines = nil
					Try(rec1, "SetWordWrap", false)
					T.Fit(rec1)
				end
			end
			local rh = math.max(16, rec1.wuberRecLines * 14 + 2)
			sideSize(p.today.recordHit, rh)
			sidePlace(p.today.recordHit, p.today, 14, -(cardH - 8))
			sideWords(rec1, rec)
			sideShow(p.today.recordHit, true)
			cardH = cardH + rh
		else
			sideShow(p.today.recordHit, false)
		end
		local helped = type(D.RidersHelpedText) == "function" and S(D.RidersHelpedText()) or nil
		if helped then
			local para = p.today.helped
			if para.wuberParaText ~= helped or para.wuberParaEpoch ~= sideEpoch then -- the paragraph is laid once per words and font
				para.wuberParaText, para.wuberParaEpoch = helped, sideEpoch
				para.wuberParaH = para:SetPara(helped)
			end
			local hh = math.max(16, (N(para.wuberParaH) or 14) + 2)
			sideSize(p.today.helpedHit, hh)
			sidePlace(p.today.helpedHit, p.today, 14, -(cardH - 8))
			sideShow(p.today.helpedHit, true)
			cardH = cardH + hh
		else
			sideShow(p.today.helpedHit, false)
		end
		sideSize(p.today, cardH)
		sidePlace(p.today, c, SIDE_PAD, -y)
		y = y + cardH + 6
		local info = type(DR.RankInfo) == "function" and DR.RankInfo() or nil
		if p.rank and type(info) == "table" and info.title then
			local n = math.max(0, math.floor(N(info.n) or 0))
			local countWords = W.Plural(n, "%d summon", "%d summons")
			local nxt = info.rung and type(W.RANKS) == "table" and W.RANKS[info.rung + 1] or nil
			local line = W.L[info.title] .. " · " .. countWords -- (rank titles are English ids from W.RANKS: translated where drawn)
			if nxt and info.nextAt then
				line = line .. " · " .. W.Lf("%d to %s", N(info.toNext) or 0, W.L[nxt.title])
			end
			local lineW = SIDE_W - 28 - RANK_EMBLEM_ROOM
			local lines = p.rank.wuberLines
			if p.rank.wuberMeasured ~= line or p.rank.wuberMeasuredEpoch ~= sideEpoch then -- measured once per words and font
				lines = 1
				if type(T.MeasureText) == "function" then
					local tw = N(T.MeasureText(line, "sub", "medium")) or 0
					if tw > lineW then lines = math.ceil(tw / lineW) end
				end
				p.rank.wuberMeasured, p.rank.wuberMeasuredEpoch, p.rank.wuberLines = line, sideEpoch, lines
			end
			local textH = math.max(16, lines * 15)
			local rankH = 12 + textH + 8 + 6 + 12
			local topRank = info.rung ~= nil and info.rung >= (W.TOP_RANK_RUNG or 9)
			local rankTone = topRank and "gold" or "white"
			if p.rank.text.wuberRankTone ~= rankTone or p.rank.text.wuberRankToneEpoch ~= sideEpoch then
				p.rank.text.wuberRankTone, p.rank.text.wuberRankToneEpoch = rankTone, sideEpoch
				p.rank.text:SetTextColor(T.RGB(rankTone))
				if p.rank.bar and p.rank.bar.SetColor then p.rank.bar:SetColor(topRank and "gold" or "accent") end
			end
			sideWords(p.rank.text, line)
			-- (w4) a line the smaller size still cuts wraps (the card is already as tall as the lines)
			if lines > 1 and T.TextWidth(p.rank.text) > lineW then
				D.WrapLines(p.rank.text, lines)
			elseif p.rank.text.wuberLines then -- (the line is short again: one line as built)
				p.rank.text.wuberLines = nil
				Try(p.rank.text, "SetWordWrap", false)
				T.Fit(p.rank.text)
			end
			local curAt = info.rung and type(W.RANKS) == "table" and W.RANKS[info.rung] and N(W.RANKS[info.rung].at) or 0
			local nextAt = N(info.nextAt)
			local frac = (nextAt and nextAt > curAt) and ((n - curAt) / (nextAt - curAt)) or 1
			local bar = p.rank.bar
			if bar.wuberSideV ~= frac or bar.wuberSideVEpoch ~= sideEpoch then
				bar.wuberSideV, bar.wuberSideVEpoch = frac, sideEpoch
				bar:SetValue(frac)
			end
			p.rank.nextAt = nextAt
			sideSize(p.rank, rankH)
			sidePlace(p.rank, c, SIDE_PAD, -y)
			sideShow(p.rank, true)
			rankEmblem(p.rank, info.rung)
			y = y + rankH + 10
		elseif p.rank then
			sideShow(p.rank, false)
		end
		if not p.heat and type(D.BuildHeatmap) == "function" then
			p.heat = D.BuildHeatmap(c, SIDE_W)
		end
		if p.heat and type(D.PaintHeatmap) == "function" then
			D.PaintHeatmap(p.heat, 7, "me")
			sidePlace(p.heat, c, SIDE_PAD, -y)
			y = y + (N(p.heat:GetHeight()) or 196) + 8
			local hours = StateMod.dr("Hours", 7, "me")
			local th = type(D.TopWindow) == "function" and D.TopWindow(hours) or nil
			sideWords(p.top, th and W.Lf("Top window: %02d:00–%02d:00", th, (th + 3) % 24) or W.L["Open a few hours to find your best ones"])
			sidePlace(p.top, c, SIDE_PAD + 4, -y)
			y = y + 20
		end
	end
	if p.scroll.wuberSideH ~= y + 6 or p.scroll.wuberSideHEpoch ~= sideEpoch then
		p.scroll.wuberSideH, p.scroll.wuberSideHEpoch = y + 6, sideEpoch
		p.scroll:SetContentHeight(y + 6)
	end
end

W.Listen("SETTINGS", function(key)
	if (key == "advanced" or key == "groupFinder") and type(D.Refresh) == "function" then D.Refresh(true)
	elseif (key == "drive.autoReply" or key == "drive.autoInvite" or key == "drive.watchPublic" or key == "drive.whisperMode" or key == "drive.goal") and type(D.RefreshNow) == "function" then D.RefreshNow() end
end)
-- (Group Finder, B1) the driver's listing changed (a post, a removal, a search)
W.Listen("GROUPFINDER", function() if type(D.Refresh) == "function" then D.Refresh(true) end end)

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.buildConsoleSide = buildConsoleSide
Mod.drawConsole = drawConsole
Mod.drawFilter = drawFilter
Mod.drawProvider = drawProvider
Mod.layChips = layChips
Mod.adv = adv
