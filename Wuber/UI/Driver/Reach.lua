-- Module: UI.Driver.Reach
-- Purpose: "Can riders see you?": ONE row under the Drive slot while Open (a sign, what riders see, what to
--   do about it, a "N more" chip) and the check sheet it opens (six checks, a "Fix first" card, Check again, Close).
--   Riders come first: while anyone is on the page (a rider in the queue, or a card about one) the row is gone and a small still
--   mark before the words of the "YOU ARE OPEN" header takes its place: same colours, same sheet, its words in the tooltip. The
--   mark takes no height and no text width, whatever it says, so it never moves a rider. (No header, as while paused: no mark.)
--   The state is pure: D.ReachState(now, facts) decides from a facts table that D.ReachFacts reads from the game (nothing is
--   sent, nothing is joined, nothing is written down). A crew mate has none while riders see the crew through another window of it
--   (DR.SeenThrough); else the first match wins: not listed, paused, Group full, busy, rest or 24 h
--   pause, the riders' channel, the driver's messages not coming back, a realm type others doubt, then
--   checking, then ok. GREEN ONLY WITH PROOF:
--   the driver's own echo on the driver's faction channel within 10 min AND (another Wuber heard on that channel within 5 min OR a rider
--   asked within 15 min). 2.9.11: a second name where the driver's own copies come back (Net.ChannelScale heardThere) counts as
--   that channel for the others heard. WuberNet's echoes and voices never count, the
--   driver's own echo alone never counts; unsure is "check".
--   (4.2.1) A driver whom the game refuses Wuber's names (Net.Slots refused) is told nothing red, and nothing to do. The old warning told them to log
--   out. That was wrong: they still hold other channels, and are found by whispers and passed-on lists, and logging out cost them every place they held.
--   Now it says "Riders can still find you" with proof (a rider asked within 15 min, an own message came back on one of the driver's other channels,
--   Net.ChannelSpread, or another driver whispered within 5 min), else the line of a driver nobody has heard yet. The bug report has the whole truth.
--   The Net modules are only read (type-checked, under pcall).
-- API: UI.Block drive/reach (the row), D.ReachState, D.ReachFacts, D.DrawReach, D.ReachSheetUp, D.ReachReset, D.ReachTicking, D.screens.reach,
--   Mod.Data (views "row" "mark" "sheet"), Mod.FIELDS, Mod.Acts, Mod.NewRow, Mod.PaintRow, Mod.SignRGB
-- Internals: decide (the pure rule), readFacts, span, paintLine, paintMark, sign, makeSheet/paintSheet, the 5 s ticker
-- Uses: UI.Driver.State, UI.Driver.Draw
-- Later: UI.Driver.Console (D.ShowSheet, D.SheetOpen, D.Refresh, D.WrapLines), UI.Driver.Screens (D.screens, UI.drive),
--   Net.Channels, Net.ChannelSlots, Net.ChannelScale, Net.ChannelSpread, Net.Slots, Net.Base (read at run time)
-- Events: listens -; fires - (a W.Every(5) ticker runs only while Open)
-- Standalone: no
-- Test: tests/v300/crew_seen_test.lua, tests/drive/reach_test.lua, tests/ui/driver/reach_row_test.lua, tests/net/rider_ask_test.lua,
--   tests/v304/no_red_box_test.lua
-- From: new (the 17 Dec 2026 case: Open, but riders could not see the driver)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Reach", { "UI.Driver.State", "UI.Driver.Draw" })
local StateMod = W.Mod("UI.Driver.State")
local N, S, SLOT_W, PAD = StateMod.N, StateMod.S, StateMod.SLOT_W, StateMod.PAD
local dr, now, safeScript, setShown = StateMod.dr, StateMod.now, StateMod.safeScript, StateMod.setShown
local T = W.Theme
local A = T.Animate
local DR = W.Drive
local D = W.Driver

local PROOF = { echo = 600, others = 300, rider = 900, joining = 90, pendingFor = 120, stop = 720 } -- s (4.2.1, stop: an own message came back on one of the driver's other channels; there they are asked again every 10 to 11 min)

local open0, ticker -- when Open was first seen; the 5 s ticker

---------------------------------------------------------------------------
-- The pure rule
---------------------------------------------------------------------------

-- "3 min", "40 sec", "2 h": a span in seconds
local function span(sec)
	sec = math.max(0, math.floor(tonumber(sec) or 0))
	if sec < 60 then return W.Lf("%d sec", math.max(1, sec)) end
	if sec < 3600 then return W.Lf("%d min", math.floor(sec / 60)) end
	return W.Lf("%d h", math.floor(sec / 3600))
end
local function ago(sec) return W.Lf("%s ago", span(sec)) end

-- the words of a pause reason (the beacon says "paused")
local function pausedWhy(f)
	if f.auto == "away" then return W.L["You're away. Move or type, and riders see you open again."] end
	if f.auto == "flight" then return W.L["You're on a flight. Riders see you open again when you land."] end
	if f.auto == "instance" then return W.L["You're in an instance. Leave it so riders can book you."] end
	if f.auto == "shards" then return not DR.IsWarlock() and W.L["Paused: not enough Soul Shards"] or W.L["You don't have enough Soul Shards. Riders see you open again when you get more."] end
	if f.auto == "crew" or f.crew then return f.guests or W.L["Your crew isn't complete. Invite your clickers to the group."] end
	if f.auto == "dead" then return dr("AutoPauseLine") end
	if f.canInvite == false then return f.leads or W.L["Nobody in your group can invite. Make yourself group leader."] end
	return nil
end

-- (3.0.0) the words for a driver who is not listed for one of the other reasons
local function whyOff(f)
	if f.alone == "crew" then return W.Lf("You're in %s's crew", f.captain or "?") .. " · " .. W.L["Leave this crew"] end
	if f.off == "no-place-to-summon-to" or f.off == "nobody-to-summon" then
		return StateMod.IsWarlock() and W.L["Riders are summoned to the place you're standing in (it follows you)."] or W.L["Invite a Warlock to your group."]
	end
	return nil
end

-- the six rows of the sheet: { key, label, value, level }
local function rowsOf(f, s)
	local L = W.L
	local rows = {}
	local function row(key, label, value, level) rows[#rows + 1] = { key = key, label = label, value = value, level = level } end
	-- 1 listed
	if not f.listed then row("listed", L["Listed for riders"], L["Not listed"], "bad")
	elseif f.bstate == "paused" then row("listed", L["Listed for riders"], L["Paused"], "warn")
	elseif f.bstate == "busy" then row("listed", L["Listed for riders"], L["Busy"], "warn")
	else row("listed", L["Listed for riders"], L["Open"], "ok") end
	-- 2 seats
	if not f.listed or f.seats == nil then row("seats", L["Seats riders see"], "-", "check")
	elseif f.seats <= 0 then row("seats", L["Seats riders see"], W.Lf("%d (%s)", 0, L["Group full"]), "bad")
	else row("seats", L["Seats riders see"], tostring(f.seats), "ok") end
	-- 3 the riders' channel (4.2.1: where the game refuses it, a plain mark and nothing red: the driver can't mend that)
	if not f.live then row("channel", L["Riders' channel"], "-", "check")
	elseif f.joinedLive then row("channel", L["Riders' channel"], f.live, (f.resting or f.paused24) and (f.refused and "check" or "warn") or "ok")
	elseif f.refused and not f.limit then row("channel", L["Riders' channel"], "-", "check")
	elseif f.paused24 or f.resting then row("channel", L["Riders' channel"], W.Lf("not on %s", f.live), "warn")
	elseif f.limit then row("channel", L["Riders' channel"], W.Lf("not on %s", f.live), "bad")
	elseif f.pending or f.combat then row("channel", L["Riders' channel"], W.Lf("not on %s", f.live), "check")
	else row("channel", L["Riders' channel"], W.Lf("not on %s", f.live), "bad") end
	-- 4 the driver's messages come back (4.2.1: where the game refuses that channel, those on the driver's other channels count)
	if f.echoLive and f.live then row("echo", L["Your messages come back"], W.Lf("on %s", f.live), "ok")
	elseif f.echoOn then row("echo", L["Your messages come back"], W.Lf("on %s only", f.echoOn), "ok")
	elseif f.refused and f.stop and f.stop <= PROOF.stop then row("echo", L["Your messages come back"], ago(f.stop), "ok")
	else row("echo", L["Your messages come back"], L["no answer"], f.doubt and not f.refused and "bad" or "check") end
	-- 5 another Wuber heard (4.2.1: where the game refuses the channel, a whisper of another driver counts)
	if f.othersLive then
		row("others", L["Other Wuber heard"], W.Lf("%s ago, on %s", span(f.othersLive), f.othersOn or f.live or "?"), f.othersLive <= PROOF.others and "ok" or "check")
	elseif f.refused and f.whisper then
		row("others", L["Other Wuber heard"], ago(f.whisper), f.whisper <= PROOF.others and "ok" or "check")
	elseif f.others then
		row("others", L["Other Wuber heard"], W.Lf("%s ago, on %s", span(f.others.age), f.others.name or "?"), "check")
	else row("others", L["Other Wuber heard"], L["not yet this shift"], "check") end
	-- 6 a rider asked
	if f.rider then row("rider", L["A rider asked you"], ago(f.rider), f.rider <= PROOF.rider and "ok" or "check")
	else row("rider", L["A rider asked you"], L["not yet this shift"], "check") end
	return rows
end

-- facts -> { level, key, line, todo, more, then_, rows } or nil (closed, or riders see the crew through another window: no row)
local function decide(f)
	if type(f) ~= "table" or not f.open then return nil end
	local L = W.L
	local cands = {}
	local function add(key, level, line, todo) cands[#cands + 1] = { key = key, level = level, line = line, todo = todo } end
	local live = f.live
	local joining = L["Wuber is joining its channel. This takes about 30 s."]
	-- 0 (3.0.0) a crew is one driver on the riders' lists: through another window of it riders do see the crew, and that window says how
	-- it stands. Here only what is wrong for all of us: too few clickers, nobody who can invite. After a /reload I wait for its first word
	if not f.listed and f.through and not f.crew then
		if f.throughHeard then
			if f.canInvite ~= false then return nil end
		elseif (f.age or 0) < PROOF.joining then return nil end
	end
	-- 1 not listed at all; 2 paused; 3 Group full; 4 busy
	if not f.listed and f.alone == "asking" then
		add("nolist", "check", L["Checking if riders can see you…"])
	elseif not f.listed then
		add("nolist", "bad", L["Riders can't see you"], f.crew and (f.guests or L["Your crew isn't complete. Invite your clickers to the group."])
			or f.canInvite == false and (f.leads or L["Nobody in your group can invite. Make yourself group leader."]) or whyOff(f))
	else
		if f.bstate == "paused" then add("paused", "warn", L["Riders see you as paused"], pausedWhy(f)) end
		if f.seats ~= nil and f.seats <= 0 then
			add("full", "bad", L['Riders see "Group full"'], W.Lf("Your group has %d of %d places taken. Remove finished riders, or raise Group size in Settings.", f.groupSize or 0, f.maxGroup or 0))
		end
		if f.bstate == "busy" and (f.parked or f.lastRide or (f.seats or 1) > 0) then
			add("busy", "warn", L["Riders see you as busy"], f.parked and L["Log in your clickers to take new riders."] or nil)
		end
	end
	-- 10 rest and the 24 h pause: channels are off on purpose, so no channel problem is added on top. (4.2.1) Nor is one for a driver whom the
	-- game refuses Wuber's names: the driver can mend nothing there, holds other channels, and is found by whispers and passed-on lists
	local off = f.refused and not (f.limit and not f.joinedLive) and not (live and f.joinedLive and (f.echoLive or not f.doubt)) or false
	local refused = off
	if refused then -- (said below, when nothing else is wrong)
	elseif f.paused24 then
		off = true
		add("pause", "warn", W.Lf("Wuber's channel is resting here for %d h", math.max(1, f.pauseHours or 1)), L["Riders who already know you can still book you by whisper."])
	elseif f.resting then
		off = true
		add("rest", "warn", L["Wuber's channel isn't answering"], W.Lf("Trying again in %d s. Riders who already know you can still book you.", math.max(1, math.floor(f.restLeft or 1))))
	end
	if not off then
		-- 5-8 the riders' channel
		if not live then
			add("nolive", "check", L["Checking if riders can see you…"], joining)
		elseif not f.joinedLive then
			if f.limit then
				add("limit", "bad", L["You're not on the riders' channel"], W.Lf("Your chat has too many channels. Leave one, and Wuber joins %s by itself.", live))
			elseif f.combat then
				add("fight", "check", L["You're not on the riders' channel yet"], W.Lf("Wuber joins %s when this fight ends.", live))
			elseif f.pending then
				add("pending", "check", L["You're not on the riders' channel yet"], W.Lf("Wuber is rejoining %s: wait 30 s.", live))
			else
				add("notjoined", "bad", L["You're not on the riders' channel"], W.Lf("Type %s", "/join " .. live))
			end
		elseif not f.echoLive and f.doubt then
			-- 9 the driver's own message does not come back
			add("echo", "bad", L["Your messages aren't getting through"], L["Wuber is trying the next channel name: wait about 1 min."])
		end
	end
	-- 13 (2.9.8) others on this server say another realm type than the driver picked: the last one, riders do see the driver (the
	-- beacon leaves the pick out, Net.Beacons)
	if f.saidType then
		add("type", "warn", W.Lf("Server type: %s", f.myType or "?"), W.Lf("Other players here say %s. If that's right, change Server type in Settings.", f.saidType))
	end
	local out = { more = math.max(0, #cands - 1) }
	if #cands == 0 then
		-- 14/15 checking, then ok: green only with proof
		local age = f.age or 0
		local proof = f.echoLive and live and f.joinedLive
			and ((f.othersLive and f.othersLive <= PROOF.others) or (f.rider and f.rider <= PROOF.rider))
		-- (4.2.1) refused by the game: "Riders can still find you" only with proof, else the same words as for a driver nobody has heard yet
		if refused and (f.rider and f.rider <= PROOF.rider or f.stop and f.stop <= PROOF.stop or f.whisper and f.whisper <= PROOF.others) then
			add("found", "ok", L["Riders can still find you"], W.Lf("Riders see: %s · %d seats · %s", L["Open"], f.seats or 0, W.Money(f.price or 0)))
		elseif refused then
			add("refused", "check", L["Checking if riders can see you…"], L["Riders who already know you can still book you by whisper."])
		elseif age < PROOF.joining then
			add("joining", "check", L["Checking if riders can see you…"], joining)
		elseif proof then
			add("ok", "ok", L["Riders can see you"], W.Lf("Riders see: %s · %d seats · %s", L["Open"], f.seats or 0, W.Money(f.price or 0)))
		elseif f.echoLive and live and f.joinedLive then
			local mins = math.max(1, math.floor((f.othersLive or age) / 60))
			add("noproof", "check", W.Lf("Can't tell yet: no other Wuber heard for %d min", mins), L["Your channel works. Quiet times are normal: riders who come online will see you."])
		else
			add("noecho", "check", L["Checking if riders can see you…"], joining)
		end
	end
	local first = cands[1]
	out.level, out.key, out.line, out.todo = first.level, first.key, first.line, first.todo
	out.then_ = cands[2] and cands[2].todo or nil
	out.rows = rowsOf(f, out)
	return out
end

-- D.ReachState(t, facts): the state at time t (facts: given, else read from the game)
function D.ReachState(t, facts)
	local f = facts
	if type(f) ~= "table" then
		if type(D.ReachFacts) ~= "function" then return nil end
		f = D.ReachFacts(t or now())
	end
	return decide(f)
end

---------------------------------------------------------------------------
-- Reading the game (only reads)
---------------------------------------------------------------------------

local function mod(name)
	if type(W.modules) ~= "table" or not W.modules[name] then return {} end
	local ok, m = pcall(W.Mod, name)
	return (ok and type(m) == "table") and m or {}
end
local function try(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if ok then return a, b, c end
	return nil
end
local function lower(s) return type(s) == "string" and s:lower() or nil end

-- a realm type as Settings words it ("US PvP")
local TYPE_WORD = { RPPvP = "RP-PvP", HC = "Hardcore" }
local function typeWords(rs)
	local region, rule = (S(rs) or ""):match("^(%u%u)%-(%a+)$")
	return region and W.Lf("%s %s", W.L[region], W.L[TYPE_WORD[rule] or rule]) or nil
end

local function joined(name)
	if type(name) ~= "string" or type(GetChannelName) ~= "function" then return false end
	local ok, id = pcall(GetChannelName, name)
	id = ok and tonumber(W.Plain(id)) or 0
	return id > 0
end

-- a channel name as players know it: WuberNet, or the walk's own spelling
local function shown(C, name)
	local n = lower(name)
	if not n then return nil end
	if n == "wubernet" then return "WuberNet" end
	local i = try(C.indexOf, n)
	return (i and try(C.Name, i)) or name
end

function D.ReachReset(openedAt)
	open0 = openedAt
end

-- (4.2.1) s since an own message last came back on one of the other channels a driver holds (nil: none that works now). It proves that riders can hear
-- a driver whom the game refuses Wuber's first names.
local function stopHeard(t)
	local st, last = try(mod("Net.ChannelSpread").status), nil
	for _, e in pairs(type(st) == "table" and type(st.held) == "table" and st.held or {}) do
		if e.good and not e.leaveAt and N(e.echoAt) and (not last or e.echoAt > last) then last = e.echoAt end
	end
	return last and math.max(0, t - last) or nil
end

local function readFacts(t)
	local f = { open = false }
	if dr("IsOpen") ~= true or dr("Mode") == "raid" then
		open0 = nil
		return f
	end
	f.open = true
	open0 = open0 or t
	f.age = t - open0
	local b = dr("NetBeacon")
	f.listed = type(b) == "table"
	if f.listed then f.bstate, f.seats, f.price = b.state, N(b.seats), N(b.price) else f.through, f.throughHeard = dr("SeenThrough") end
	f.manual, f.auto, f.crew = dr("IsPaused") == true, dr("AutoPauseReason"), dr("CrewStops") == true
	if not f.listed then
		f.alone = dr("AloneWhy")
		f.captain = f.alone and W.ShowName(W.Char().captain, "driver", "full")
		local _, off = dr("RidersSee")
		f.off = off
	end
	local g = f.crew and dr("CrewGuests") or nil -- (people here who are not in the crew yet)
	f.guests = g and g.line or nil
	local lead = dr("LeaderOf") -- (3.0.0: a leader who is offline invites nobody)
	lead = lead and type(DR.units) == "table" and DR.units[lead]
	f.canInvite, f.parked, f.lastRide = dr("CanInvite") ~= false and not (lead and dr("Online", lead) == false), dr("CrewParked") == true, dr("LastRide") == true
	f.leads = f.canInvite == false and D.LeadLine() or nil
	f.maxGroup, f.groupSize = N(dr("MaxGroup")), N(dr("GroupSize"))
	f.saidType = typeWords(try(W.RulesetDoubt))
	f.myType = f.saidType and typeWords(try(W.Ruleset))
	-- the channel
	local C, B, Sl = mod("Net.Channels"), mod("Net.Base"), mod("Net.ChannelSlots")
	local st = try(W.ChannelStatus, true)
	st = type(st) == "table" and st or {}
	local live = (W.CHANNEL_CYCLE_ON and S(st.live)) or nil
	if live and (lower(live) == "wubernet" or try(C.isName, live) ~= true) then live = nil end
	f.live, f.speaking = live, S(W.CHANNEL)
	f.joinedLive = live ~= nil and joined(live) and try(B.turnedAway, live) ~= true -- (4.2.1: a name that refused the driver stays in the game's list, and is not joined)
	f.joinedAny = joined(f.speaking) or joined("WuberNet")
	f.echoLive = live ~= nil and try(C.aliveFor, live) == true
	-- (WuberNet: only while Wuber still speaks there. What came back there before the update is no answer of today's)
	if f.echoLive then f.echoOn = live elseif W.CHANNEL_OLD_ON and try(C.aliveFor, "WuberNet") == true then f.echoOn = "WuberNet" end
	f.limit = try(C.atLimit) == true
	-- (4.2.1) refused: the game does not let the driver into Wuber's names. stop is only looked for then, as nothing else on the page goes by it: this
	-- runs every five seconds, and a look for nothing is memory thrown away
	f.refused = try(mod("Net.Slots").refused) == true
	f.stop = f.refused and stopHeard(t) or nil
	f.combat = try(W.InCombat) == true
	f.doubt = (N(st.inDoubt) or 0) > 0
	f.resting, f.paused24 = st.resting == true, st.paused == true
	if f.paused24 then
		local c = try(B.clock) or 0
		f.pauseHours = math.max(1, math.ceil(((N(st.pausedUntil) or c) - c) / 3600))
	end
	f.lookIn = N(st.lookIn)
	if f.resting then f.restLeft = N(st.restLeft) end -- (the true time left of a rest of two to three minutes)
	local joinFails = type(W.net) == "table" and N(W.net.joinFails) or 0
	f.pending = live ~= nil and not f.joinedLive and not f.limit and try(B.barred) ~= true and joinFails < 2 and f.age < PROOF.pendingFor
	-- who else was heard, and where (the rows of the drivers' list know the name they were heard on). also: another name of the
	-- walk where the riders hear this driver as well (2.9.11): whoever is there counts as here
	local liveL, bestLive, bestAny = lower(live), nil, nil
	local also = live and try(mod("Net.ChannelScale").heardThere) or nil
	local function hear(rows)
		for key, d in pairs(type(rows) == "table" and rows or {}) do
			-- (4.2.1) another driver whispered with this window: whispers get through, also where the channel does not
			if type(d) == "table" and key ~= W.myKey and not d.told and N(d.whisperAt) and t >= d.whisperAt then
				f.whisper = math.min(f.whisper or 1e9, t - d.whisperAt)
			end
			if type(d) == "table" and key ~= W.myKey and not d.told and N(d.chanAt) and d.chanName then -- (a told row is hearsay, not a voice)
				local age = t - d.chanAt
				if age >= 0 then
					local nm = lower(d.chanName)
					if not bestAny or age < bestAny.age then bestAny = { age = age, name = shown(C, nm) } end
					if liveL and (nm == liveL or nm == also) and (not bestLive or age < bestLive) then bestLive, f.othersOn = age, shown(C, nm) end
				end
			end
		end
	end
	hear(W.drivers)
	hear(W.hiddenDrivers) -- (2.9.6: one not offered to me is still another Wuber on the channel)
	f.othersLive, f.others = bestLive, bestAny
	local ask = type(W.net) == "table" and N(W.net.riderAskAt) or nil
	f.rider = ask and math.max(0, t - ask) or nil
	-- two voices or more name another place of the walk (a fact only, like lookIn: since 2.9.16 the page draws nothing from them)
	local counts, total, fresh = try(Sl.named)
	local mine = live and try(Sl.placeOf, live)
	if type(counts) == "table" and (N(total) or 0) >= 2 and mine then
		local best
		for place, n in pairs(counts) do
			if not best or n > counts[best] or (n == counts[best] and ((fresh and fresh[place] or 0) > (fresh and fresh[best] or 0))) then best = place end
		end
		if best and best ~= mine and counts[best] > (counts[mine] or 0) and (not also or lower(try(C.Name, best)) ~= also) then
			f.most = { place = best, name = try(C.Name, best) }
		end
	end
	return f
end

function D.ReachFacts(t) return readFacts(t or now()) end

---------------------------------------------------------------------------
-- Version 3: the same as plain data and named actions. One Data, picked by arg.view (nil: nothing to say, as while closed, in a
-- raid and in a helper's window):
--   "row"    the row under the big button; nil too while riders are on the page
--   "mark"   the mark in the "YOU ARE OPEN" header; only while riders are on the page
--   "sheet"  the check sheet: the same line, the six checks (rows) and what to fix first (fix, a button for it: mend, and then: next)
-- level is "ok" "check" "warn" or "bad", key the rule that decided; icon (a glyph) or sign ("!") and tone follow the level.
---------------------------------------------------------------------------

Mod.FIELDS = { "level", "key", "title", "sub", "icon", "sign", "tone", "more", "tipTitle", "tip" }

-- [data]
local LEVEL_ICON, LEVEL_SIGN = { ok = "check", check = "arc" }, { warn = "!", bad = "!" }
local LEVEL_TONE = { ok = "good", check = "quiet", warn = "caution", bad = "warn" }

local function checksInto(out, s)
	local rows = out.rows or {}
	out.rows = rows
	for i, r in ipairs(s.rows) do
		local it = rows[i] or {}
		rows[i] = it
		it.id, it.title, it.value, it.level, it.icon, it.sign, it.tone = r.key, r.label, r.value, r.level,
			LEVEL_ICON[r.level], LEVEL_SIGN[r.level], LEVEL_TONE[r.level]
	end
	for i = #rows, #s.rows + 1, -1 do rows[i] = nil end
	local wrong = (s.level == "bad" or s.level == "warn") and s.todo and s.todo ~= ""
	out.fixTitle, out.fix = wrong and W.L["Fix first"] or nil, wrong and s.todo or nil
	-- the fix in one click: who is in the group but not in the crew yet
	local g = out.fix and dr("CrewGuests") or nil
	out.mend = nil
	if g and g.label and g.line == out.fix then
		local o = out.mendKept or { act = "addCrew", style = "primary" }
		out.mendKept, out.mend = o, o
		o.label, o.tip, o.off, o.arg = g.label, g.tip, g.off, g.sig
	end
	out.next = wrong and s.then_ and s.then_ ~= "" and W.Lf("Then: %s", s.then_) or nil
	local again, close = out.again or {}, out.close or {}
	out.again, out.close = again, close
	again.label, again.act = W.L["Check again"], "again"
	again.style = out.mend and "dark" or "primary" -- (what puts it right is the page's gold button)
	close.label, close.act = W.L["Close"], "close"
end

function Mod.Data(arg, out)
	arg, out = arg or {}, out or {}
	local view = arg.view or "row"
	if view ~= "row" and view ~= "mark" and view ~= "sheet" then error("UI.Driver.Reach: no view " .. tostring(view)) end
	if view ~= "sheet" and (view == "mark") ~= StateMod.RidersHere() then return nil end
	local s = D.Role() == "driver" and D.ReachState(now()) or nil
	if not s then return nil end
	out.id, out.level, out.key, out.title = "reach", s.level, s.key, s.line
	out.sub = s.todo ~= "" and s.todo or nil
	out.icon, out.sign, out.tone = LEVEL_ICON[s.level], LEVEL_SIGN[s.level], LEVEL_TONE[s.level]
	out.more = s.more > 0 and W.Lf("%d more", s.more) or nil
	if view == "mark" then
		out.tipTitle, out.tip = s.line, out.sub
	else
		local headTip, proofTip = W.L["Can riders see you?"], W.L["Wuber only says yes when it has heard proof."]
		out.tipTitle, out.tip = headTip, proofTip
	end
	if view == "sheet" then checksInto(out, s) end
	return out
end

-- [acts]
Mod.Acts = {
	open = function() return D.ShowSheet("reach") end,
	-- only a redraw: nothing is sent and nothing is joined
	again = function()
		D.RefreshNow()
		return true
	end,
	-- sig: DR.CrewGuests, as the button was drawn
	addCrew = function(sig)
		local ok, why = dr("AddCrewGuests", sig)
		D.RefreshNow()
		return ok == true, why
	end,
	close = function()
		local s = W.UI and W.UI.drive and W.UI.drive.screens.reach
		if not (s and s.frame) then return false, "closed" end
		s.frame:Close()
		return true
	end,
}
-- [draw]
-- A level's picture is the same everywhere: a tick, an arc that turns while Wuber checks, or "!".
local KIND = { ok = "plain", check = "plain", warn = "gold", bad = "warn" }

-- The "!" and what is wrong, in a red and an amber that are seen: as word colours "warn" and "caution" are nearly white on dark glass.
local function signRGB(tone, alpha)
	if tone == "warn" then return T.RGB(T.Look("danger.text"), alpha) end
	return T.RGB(tone == "caution" and "amber" or tone, alpha)
end
Mod.SignRGB = signRGB
local DISC = { warn = "red", caution = "amber" } -- (a disc of T.ItemRow takes a colour by its name)

local function turning(level) return level == "check" and not (W.FX and type(W.FX.Mode) == "function" and W.FX.Mode() == "off") end
local function turn(tex, on)
	if on then
		A.Spin(tex, 1)
	elseif tex.wuberSpin then
		tex.wuberSpin:Stop()
		pcall(tex.SetRotation, tex, 0)
	end
end

-- a small round sign for a line of the sheet and for the header
local function sign(parent, size)
	local s = { disc = T.Circle(parent, size, "quiet", "ARTWORK", 1) }
	s.glyph = T.Icon(parent, "check", math.floor(size * 0.62), "quiet", "OVERLAY")
	s.glyph:SetPoint("CENTER", s.disc, "CENTER", 0, 0)
	s.bang = T.Text(parent, "caption", "quiet", "CENTER", "bold")
	s.bang:SetPoint("CENTER", s.disc, "CENTER", 0, 0)
	s.bang:SetText("!")
	return s
end
local function paintSign(s, d, still)
	s.disc:SetVertexColor(signRGB(d.tone, 0.22))
	setShown(s.glyph, d.icon ~= nil)
	setShown(s.bang, d.sign ~= nil)
	if d.icon then
		T.SetIcon(s.glyph, d.icon)
		s.glyph:SetVertexColor(signRGB(d.tone))
	end
	s.bang:SetTextColor(signRGB(d.tone))
	turn(s.glyph, not still and turning(d.level))
end

---------------------------------------------------------------------------
-- The row
---------------------------------------------------------------------------

local LINE = { "level", "title", "sub", "icon", "sign", "tone", "more", "tip", "turning" }
-- the row and the sheet's own first line: what it says now, at a glance
local function paintLine(r, d, sub)
	r.level, r.key = d.level, d.key
	r.seen = r.seen or {}
	d.turning = turning(d.level)
	if not T.Changed(r.seen, d, LINE) then return end
	r:Set({ kind = KIND[d.level], title = d.title, sub = sub, icon = d.icon, num = d.sign, iconTone = DISC[d.tone] or d.tone, tip = r.onClick and d.tip or nil,
		value = d.more })
	r.lead.letter:SetTextColor(signRGB(d.tone))
	r.spinning = d.turning
	turn(r.lead.icon, d.turning)
end

local AIR = 10 -- over and under the words of a row with three lines, as much as a row with two has
function Mod.NewRow(parent)
	local r = T.ItemRow(parent, { left = "icon", right = { "value", "chevron" }, mod = Mod, air = AIR })
	r.onClick = function() return Mod.Acts.open() end
	r.card = true -- (UI.Driver.Build's header asks: a card, that says it in full, or the mark)
	return r
end
function Mod.PaintRow(r, d) paintLine(r, d, d.sub) end

---------------------------------------------------------------------------
-- The mark in the "YOU ARE OPEN" header, while riders are on the page
---------------------------------------------------------------------------

-- The header's words start MARK_SHIFT further right and end as much further right (Build.lua D.PaintOpenHeader reads
-- card.markShift): the same width, so the same lines and the same height with the mark and without it. A warning also gives the
-- header's words its colour (card.markTone).
local MARK_SHIFT = 10

local function newMark(card)
	local m = CreateFrame("Button", nil, card)
	-- the whole line is the target (a 14 px disc is a small one); the header's own pills are below it
	m:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
	m:SetPoint("BOTTOMRIGHT", card.title, "BOTTOMRIGHT", 0, -2)
	m.sign = sign(m, 14)
	m.disc = m.sign.disc
	m.disc:SetPoint("RIGHT", card.title, "LEFT", -3, 0)
	T.Tip(m, function(self) return self.line or "" end, function(self) return self.todo or "" end)
	safeScript(m, "OnClick", function() Mod.Acts.open() end)
	T.Press(m, {})
	return m
end

-- d: Mod.Data's "mark", or nil (no mark: the header as it was)
local function paintMark(v, d)
	local card = v.openHeader
	if not card then return end
	if d and not v.reachMark then v.reachMark = newMark(card) end
	local m = v.reachMark
	card.markShift = d and MARK_SHIFT or nil
	card.markTone = d and (d.level == "bad" or d.level == "warn") and d.tone or nil
	if not m then return end
	setShown(m, d ~= nil)
	if not d then return end
	m.level, m.key, m.line, m.todo = d.level, d.key, d.tipTitle, d.tip
	if T.Changed(m, d, Mod.FIELDS) then paintSign(m.sign, d, true) end
end

---------------------------------------------------------------------------
-- The check sheet
---------------------------------------------------------------------------

local CHECK = { disc = 18, text = 28, high = 30, pad = 14 }

-- one of the six checks: its sign, its name and what was found, beside it or under it
local function fitCheck(r, width)
	local room = width - CHECK.text
	local label, value = T.FitWidth(r.label, r.label.wuberText), T.FitWidth(r.value, r.value.wuberText)
	local beside = label + 12 + value <= room
	r.value:SetJustifyH(beside and "RIGHT" or "LEFT")
	local lh = T.FitPart(r.label, beside and math.ceil(label) or room)
	local vh = T.FitPart(r.value, beside and math.ceil(value) or room)
	local h = math.max(CHECK.high, beside and 0 or lh + vh + 2 + 8)
	T.PlaceOnce(r.disc, "LEFT", r, "LEFT", 0, 0)
	if beside then
		T.PlaceOnce(r.label, "LEFT", r, "LEFT", CHECK.text, 0)
		T.PlaceOnce(r.value, "RIGHT", r, "RIGHT", 0, 0)
	else
		local top = (h - lh - vh - 2) / 2
		T.PlaceOnce(r.label, "TOPLEFT", r, "TOPLEFT", CHECK.text, -top)
		T.PlaceOnce(r.value, "TOPLEFT", r, "TOPLEFT", CHECK.text, -(top + lh + 2))
	end
	r:SetSize(width, h)
	return h
end
local function newCheck(card)
	local r = CreateFrame("Frame", nil, card)
	r.sign = sign(r, CHECK.disc)
	r.disc = r.sign.disc
	r.label = T.Text(r, "body", "white", "LEFT", "regular")
	r.value = T.Text(r, "sub", "quiet", "RIGHT", "medium")
	r.line = T.Line(r, "line", 1)
	r.line:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", CHECK.text, 0)
	r.line:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0)
	r.line:SetHeight(1)
	return r
end
local CHECKED = { "id", "title", "value", "level", "turning" }
local function paintCheck(r, it, last)
	it.turning = turning(it.level)
	setShown(r.line, not last)
	if not T.Changed(r, it, CHECKED) then return end
	r.label:SetText(it.title)
	r.value:SetText(it.value)
	r.value:SetTextColor(signRGB(it.tone))
	paintSign(r.sign, it)
end

local function paintSheet(s)
	local d = Mod.Data({ view = "sheet" }, s.data)
	if not d then -- (the driver closed, or runs raid summons: nothing here is true any more)
		if s.frame.open then s.frame:Close() end
		return
	end
	paintLine(s.now, d, not d.fix and d.sub or nil)
	for i, it in ipairs(d.rows) do
		if not s.rows[i] then s.rows[i] = newCheck(s.checks) end
		paintCheck(s.rows[i], it, i == #d.rows)
	end
	setShown(s.card, d.fix ~= nil)
	if d.fix then
		s.card.surface:SetKind(KIND[d.level])
		s.card.title:SetText(d.fixTitle)
		s.card.todo:SetText(d.fix)
		s.card.mend:Offer(d.mend, Mod)
		s.card.next:SetText(d.next or "")
		setShown(s.card.next, d.next ~= nil)
	end
	s.again:Offer(d.again, Mod)
	s.closeBtn:Offer(d.close, Mod)
	s.frame.FitColumn()
end

local makeSheet = function(parent)
	local sh = T.Sheet(parent, nil, W.L["Can riders see you?"])
	sh:SetTitle(W.L["Can riders see you?"], W.L["Wuber only says yes when it has heard proof."])
	local c = sh.column
	c.cue = true -- (a problem's own card can push the last check under the edge)
	local s = { frame = sh, rows = {}, data = {} }
	local st = W.UI and W.UI.drive
	if st then st.screens.reach = s end
	s.now = c:Add(T.ItemRow(c.body, { left = "icon", right = { "value" } }))
	-- what to do about it, right under the answer
	s.card = T.Card(c.body, 1, 1, { kind = "warn" })
	s.card.title = T.Text(s.card, "body", "white", "LEFT", "bold")
	s.card.todo = T.Text(s.card, "sub", "white", "LEFT", "regular")
	s.card.mend = T.Pill(s.card, "", "primary")
	s.card.next = T.Text(s.card, "sub", "quiet", "LEFT", "regular")
	local inner = T.Column(s.card, { gap = "gap.small" })
	inner:Add(s.card.title)
	inner:Add(s.card.todo)
	inner:Add(s.card.mend, { gap = "gap.usual" })
	inner:Add(s.card.next)
	c:Add(s.card)
	s.checks = T.Card(c.body, 1, 1, { kind = "plain" })
	function s.checks.Fit(self, width)
		local y = 4
		for _, r in ipairs(s.rows) do
			local h = fitCheck(r, width - 2 * CHECK.pad)
			T.PlaceOnce(r, "TOPLEFT", self, "TOPLEFT", CHECK.pad, -y)
			y = y + h
		end
		self:SetSize(width, y + 4)
		return y + 4
	end
	c:Add(s.checks)
	s.again = T.Pill(c.body, W.L["Check again"], "primary")
	s.closeBtn = T.Pill(c.body, W.L["Close"], "dark")
	c:Foot(c:Grid({ s.again, s.closeBtn }))
	s.update = function() paintSheet(s) end
	s.enter = s.update
	return s
end
-- [end]

---------------------------------------------------------------------------
-- When it is drawn
---------------------------------------------------------------------------

-- the check sheet is open (Build.lua keeps the header's place then, so the riders stay where they are under it)
function D.ReachSheetUp()
	local s = W.UI and W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.reach
	return type(s) == "table" and type(s.frame) == "table" and s.frame.open == true
end

local lastSig = nil
local function reachSig()
	local r = D.Role() == "driver" and D.ReachState(now()) or nil
	return r and table.concat({ r.level, r.key, r.line, r.todo or "", r.more }, ":") or nil
end

local function startTicker()
	if ticker then return end
	lastSig = reachSig()
	ticker = W.Every(5, function()
		if dr("IsOpen") ~= true or dr("Mode") == "raid" then
			D.ReachStop()
			return
		end
		local s = W.UI and W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.reach
		local open = s and s.frame and s.frame.open == true
		if open and s.update then s.update() end
		local sig = reachSig()
		if open or sig ~= lastSig then
			lastSig = sig
			D.Refresh()
		end
	end)
end

function D.ReachStop()
	if ticker then
		pcall(ticker.Cancel, ticker)
		ticker = nil
	end
end
function D.ReachTicking() return ticker ~= nil end

local function ready()
	if D.screens and not D.screens.reach then D.screens.reach = makeSheet end
end

-- (drawConsole, one hook line) lays the row at y; returns the y under it. Nothing while closed, raid or a helper's window.
-- With riders on the page: no row, the mark in the header (drawn right after this), and y comes back as it was.
local rowData, markData = {}, {}
function D.DrawReach(v, y)
	if type(v) ~= "table" or not v.scroll then return y end
	ready()
	local d, m = Mod.Data({ view = "row" }, rowData), Mod.Data({ view = "mark" }, markData)
	if d or m then startTicker() else D.ReachStop() end
	paintMark(v, m)
	if not d then
		if v.reach then v.reach:Hide() end
		return y
	end
	v.reach = v.reach or Mod.NewRow(v.scroll.content)
	Mod.PaintRow(v.reach, d)
	local h = v.reach:Fit(SLOT_W)
	T.PlaceOnce(v.reach, "TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	setShown(v.reach, true)
	return y + h + 8
end
Mod.DrawReach = D.DrawReach

-- the same row as a block of the Drive page
if W.UI and type(W.UI.Block) == "function" then
	W.UI.Block("drive", "reach", {
		Data = function(_, out)
			ready()
			return Mod.Data({ view = "row" }, out)
		end,
		Build = Mod.NewRow,
		Paint = function(part, d)
			startTicker()
			Mod.PaintRow(part, d)
		end,
	})
end
