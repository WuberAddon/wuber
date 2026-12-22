-- Module: UI.Driver.Reach
-- Purpose: "Can riders see you?": ONE row under the Drive slot while Open (a coloured disc, a body line, a muted
--   caption, a "N more" chip, a chevron) and the check sheet it opens (six checks, a "Fix first" card, Check again, Close).
--   Riders come first: while anyone is on the page (a rider in the queue, or a card about one) the row is gone and a small still
--   mark before the words of the "YOU ARE OPEN" header takes its place: same colours, same sheet, its words in the tooltip. The
--   mark takes no height and no text width, whatever it says, so it never moves a rider. (No header, as while paused: no mark.)
--   The state is pure: D.ReachState(now, facts) decides from a facts table that D.ReachFacts reads from the game (nothing is
--   sent, nothing is joined, nothing is written down). First match wins: not listed, paused, Group full, busy, rest or 24 h
--   pause, the riders' channel, the driver's messages not coming back, riders elsewhere, then checking, then ok. GREEN ONLY WITH PROOF:
--   the driver's own echo on the driver's faction channel within 10 min AND (another Wuber heard on that channel within 5 min OR a rider
--   asked within 15 min). WuberNet's echoes and voices never count, the driver's own echo alone never counts; unsure is "check".
--   Net.Channels, Net.ChannelSlots and Net.Base are only read (type-checked, under pcall).
-- API: D.ReachState, D.ReachFacts, D.DrawReach, D.ReachSheetUp, D.ReachReset, D.ReachTicking, D.screens.reach,
--   Mod.Data (views "row" "mark" "sheet"), Mod.FIELDS, Mod.Acts
-- Internals: decide (the pure rule), readFacts, span, ensureRow/paintRow, ensureMark/paintMark, makeSheet/paintSheet, the 5 s ticker
-- Uses: UI.Driver.State, UI.Driver.Draw
-- Later: UI.Driver.Console (D.ShowSheet, D.SheetOpen, D.Refresh, D.WrapLines), UI.Driver.Screens (D.screens, UI.drive),
--   Net.Channels, Net.ChannelSlots, Net.Base (read at run time)
-- Events: listens -; fires - (a W.Every(5) ticker runs only while Open)
-- Standalone: no
-- Test: tests/drive/reach_test.lua, tests/ui/driver/reach_row_test.lua, tests/net/rider_ask_test.lua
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

local PROOF = { echo = 600, others = 300, rider = 900, joining = 90, pendingFor = 120 } -- s
local GREEN = { 0x38 / 255, 0xD9 / 255, 0x96 / 255, 1 }
local COL = { ok = GREEN, check = "accent", warn = "amber", bad = "red" }
local LINE_COL = { ok = GREEN, check = "white", warn = "amber", bad = "red" }
local ROWS = { "listed", "seats", "channel", "echo", "others", "rider" }

local open0, restSeen, ticker -- when Open was first seen; when a rest was first seen; the 5 s ticker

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
	if f.auto == "crew" or f.crew then return W.L["Your crew isn't complete. Invite your clickers to the group."] end
	if f.canInvite == false then return W.L["Nobody in your group can invite. Make yourself group leader."] end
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
	-- 3 the riders' channel
	if not f.live then row("channel", L["Riders' channel"], "-", "check")
	elseif f.joinedLive then row("channel", L["Riders' channel"], f.live, (f.resting or f.paused24) and "warn" or "ok")
	elseif f.paused24 or f.resting then row("channel", L["Riders' channel"], W.Lf("not on %s", f.live), "warn")
	elseif f.limit then row("channel", L["Riders' channel"], W.Lf("not on %s", f.live), "bad")
	elseif f.pending or f.combat then row("channel", L["Riders' channel"], W.Lf("not on %s", f.live), "check")
	else row("channel", L["Riders' channel"], W.Lf("not on %s", f.live), "bad") end
	-- 4 the driver's messages come back
	if f.echoLive and f.live then row("echo", L["Your messages come back"], W.Lf("on %s", f.live), "ok")
	elseif f.echoOn then row("echo", L["Your messages come back"], W.Lf("on %s only", f.echoOn), "ok")
	else row("echo", L["Your messages come back"], L["no answer"], f.doubt and "bad" or "check") end
	-- 5 another Wuber heard
	if f.othersLive then
		row("others", L["Other Wuber heard"], W.Lf("%s ago, on %s", span(f.othersLive), f.live or "?"), f.othersLive <= PROOF.others and "ok" or "check")
	elseif f.others then
		row("others", L["Other Wuber heard"], W.Lf("%s ago, on %s", span(f.others.age), f.others.name or "?"), "check")
	else row("others", L["Other Wuber heard"], L["not yet this shift"], "check") end
	-- 6 a rider asked
	if f.rider then row("rider", L["A rider asked you"], ago(f.rider), f.rider <= PROOF.rider and "ok" or "check")
	else row("rider", L["A rider asked you"], L["not yet this shift"], "check") end
	return rows
end

-- facts -> { level, key, line, todo, more, then_, rows } or nil (closed: no row)
local function decide(f)
	if type(f) ~= "table" or not f.open then return nil end
	local L = W.L
	local cands = {}
	local function add(key, level, line, todo) cands[#cands + 1] = { key = key, level = level, line = line, todo = todo } end
	local live = f.live
	local joining = L["Wuber is joining its channel. This takes about 30 s."]
	-- 1 not listed at all; 2 paused; 3 Group full; 4 busy
	if not f.listed then
		add("nolist", "bad", L["Riders can't see you"], f.crew and L["Your crew isn't complete. Invite your clickers to the group."] or nil)
	else
		if f.bstate == "paused" then add("paused", "warn", L["Riders see you as paused"], pausedWhy(f)) end
		if f.seats ~= nil and f.seats <= 0 then
			add("full", "bad", L['Riders see "Group full"'], W.Lf("Your group has %d of %d places taken. Remove finished riders, or raise Group size in Settings.", f.groupSize or 0, f.maxGroup or 0))
		end
		if f.bstate == "busy" and (f.parked or f.lastRide or (f.seats or 1) > 0) then
			add("busy", "warn", L["Riders see you as busy"], f.parked and L["Log in your clickers to take new riders."] or nil)
		end
	end
	-- 10 rest and the 24 h pause: channels are off on purpose, so no channel problem is added on top
	local off = false
	if f.paused24 then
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
		-- 12 most riders listen elsewhere
		if live and f.joinedLive and f.most and f.most.name then
			add("elsewhere", "warn", W.Lf("Most riders listen on %s", f.most.name), W.Lf("Wuber is checking %s. Riders there can't see you yet.", f.most.name))
		end
	end
	local out = { more = math.max(0, #cands - 1) }
	if #cands == 0 then
		-- 13/14 checking, then ok: green only with proof
		local age = f.age or 0
		local proof = f.echoLive and live and f.joinedLive
			and ((f.othersLive and f.othersLive <= PROOF.others) or (f.rider and f.rider <= PROOF.rider))
		if age < PROOF.joining then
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
	open0, restSeen = openedAt, nil
end

local function readFacts(t)
	local f = { open = false }
	if dr("IsOpen") ~= true or dr("Mode") == "raid" then
		open0, restSeen = nil, nil
		return f
	end
	f.open = true
	open0 = open0 or t
	f.age = t - open0
	local b = dr("NetBeacon")
	f.listed = type(b) == "table"
	if f.listed then f.bstate, f.seats, f.price = b.state, N(b.seats), N(b.price) end
	f.manual, f.auto, f.crew = dr("IsPaused") == true, dr("AutoPauseReason"), dr("CrewStops") == true
	f.canInvite, f.parked, f.lastRide = dr("CanInvite") ~= false, dr("CrewParked") == true, dr("LastRide") == true
	f.maxGroup, f.groupSize = N(dr("MaxGroup")), N(dr("GroupSize"))
	-- the channel
	local C, B, Sl = mod("Net.Channels"), mod("Net.Base"), mod("Net.ChannelSlots")
	local st = try(W.ChannelStatus)
	st = type(st) == "table" and st or {}
	local live = (W.CHANNEL_CYCLE_ON and S(st.live)) or nil
	if live and (lower(live) == "wubernet" or try(C.isName, live) ~= true) then live = nil end
	f.live, f.speaking = live, S(W.CHANNEL)
	f.joinedLive = live ~= nil and joined(live)
	f.joinedAny = joined(f.speaking) or joined("WuberNet")
	f.echoLive = live ~= nil and try(C.aliveFor, live) == true
	if f.echoLive then f.echoOn = live elseif try(C.aliveFor, "WuberNet") == true then f.echoOn = "WuberNet" end
	f.limit = try(C.atLimit) == true
	f.combat = try(W.InCombat) == true
	f.doubt = (N(st.inDoubt) or 0) > 0
	f.resting, f.paused24 = st.resting == true, st.paused == true
	if f.paused24 then
		local c = try(B.clock) or 0
		f.pauseHours = math.max(1, math.ceil(((N(st.pausedUntil) or c) - c) / 3600))
	end
	if f.resting then
		restSeen = restSeen or t
		local rest = type(C.CHK) == "table" and N(C.CHK.REST) or 300
		f.restLeft = math.max(5, rest - (t - restSeen)) -- (the doubling of a longer rest is not readable: this is the first wait)
	else
		restSeen = nil
	end
	local joinFails = type(W.net) == "table" and N(W.net.joinFails) or 0
	f.pending = live ~= nil and not f.joinedLive and not f.limit and try(B.barred) ~= true and joinFails < 2 and f.age < PROOF.pendingFor
	-- who else was heard, and where (the rows of the drivers' list know the name they were heard on)
	local liveL, bestLive, bestAny = lower(live), nil, nil
	for key, d in pairs(type(W.drivers) == "table" and W.drivers or {}) do
		if type(d) == "table" and key ~= W.myKey and not d.told and N(d.chanAt) and d.chanName then -- (a told row is hearsay, not a voice)
			local age = t - d.chanAt
			if age >= 0 then
				local nm = lower(d.chanName)
				if not bestAny or age < bestAny.age then bestAny = { age = age, name = shown(C, nm) } end
				if liveL and nm == liveL and (not bestLive or age < bestLive) then bestLive = age end
			end
		end
	end
	f.othersLive, f.others = bestLive, bestAny
	local ask = type(W.net) == "table" and N(W.net.riderAskAt) or nil
	f.rider = ask and math.max(0, t - ask) or nil
	-- most riders listen elsewhere: two voices or more name another place of the walk
	local counts, total, fresh = try(Sl.named)
	local mine = live and try(Sl.placeOf, live)
	if type(counts) == "table" and (N(total) or 0) >= 2 and mine then
		local best
		for place, n in pairs(counts) do
			if not best or n > counts[best] or (n == counts[best] and ((fresh and fresh[place] or 0) > (fresh and fresh[best] or 0))) then best = place end
		end
		if best and best ~= mine and counts[best] > (counts[mine] or 0) then
			f.most = { place = best, name = try(C.Name, best) }
		end
	end
	return f
end

function D.ReachFacts(t) return readFacts(t or now()) end

---------------------------------------------------------------------------
-- The row under the Drive slot
---------------------------------------------------------------------------

-- (calm: the mark in the header never turns)
local function paintDisc(r, level, calm)
	local col = COL[level] or COL.check
	if level == "check" then
		r.disc:SetVertexColor(T.RGB("line"))
		r.inner:SetVertexColor(T.RGB("panel"))
		r.inner:Show()
	else
		r.disc:SetVertexColor(T.RGB(col))
		r.inner:Hide()
	end
	setShown(r.tick, level == "ok")
	setShown(r.bang, level == "warn" or level == "bad")
	setShown(r.arc, level == "check")
	-- the arc turns unless effects are off (or Reduce motion: A.Spin itself stands still then)
	local still = W.FX and type(W.FX.Mode) == "function" and W.FX.Mode() == "off"
	r.spinning = level == "check" and not still and not calm
	local sp = r.arc.wuberSpin
	if r.spinning then A.Spin(r.arc, 1)
	elseif sp then
		sp:Stop()
		pcall(r.arc.SetRotation, r.arc, 0)
	end
end

local function ensureRow(v)
	if v.reach then return v.reach end
	local c = v.scroll.content
	local r = CreateFrame("Button", nil, c)
	r:SetSize(SLOT_W, 48)
	r.bg = T.Rounded(r, "panel", 12, "BACKGROUND", 0)
	T.FlatCard(r, r.bg, { surface = "panel", alpha = 0 })
	r.tint = T.Rounded(r, "panel", 12, "BACKGROUND", 1)
	r.disc = T.Circle(r, 26, "line", "ARTWORK", 1)
	r.disc:SetPoint("LEFT", r, "LEFT", 10, 0)
	r.inner = T.Circle(r, 22, "panel", "ARTWORK", 2)
	r.inner:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
	r.tick = T.Icon(r, "check", 16, "ink", "OVERLAY")
	r.tick:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
	r.bang = T.Text(r, "body", "ink", "CENTER", "bold")
	r.bang:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
	r.bang:SetText("!")
	r.arc = T.Icon(r, "arc", 14, "accent", "OVERLAY")
	r.arc:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
	r.title = T.Text(r, "body", "white", "LEFT", "bold")
	r.title:SetPoint("TOPLEFT", r, "TOPLEFT", 46, -8)
	r.cap = T.Text(r, "caption", "muted", "LEFT", "regular")
	-- (2.9.1) both from their top: a label allowed more lines than it draws (the title 2, the line under it 4) put its
	-- words in the middle of that room, so a one-line title sat low and the two-line line under it ran up over it
	-- ("Checking if riders can see you…"). paintRow makes the row as tall as the lines their words take.
	pcall(r.title.SetJustifyV, r.title, "TOP")
	pcall(r.cap.SetJustifyV, r.cap, "TOP")
	r.chev = T.Icon(r, "chevron", 12, "off", "OVERLAY") -- (an icon: the Korean and Chinese fonts have no "›")
	r.chev:SetPoint("RIGHT", r, "RIGHT", -10, 0)
	r.more = CreateFrame("Frame", nil, r)
	r.more.bg = T.Rounded(r.more, "red", 10, "BACKGROUND", 2)
	r.more.text = T.Text(r.more, "caption", "ink", "CENTER", "bold")
	r.more.text:SetPoint("CENTER", r.more, "CENTER", 0, 0)
	r.more:Hide()
	T.Tip(r, W.L["Can riders see you?"], W.L["Wuber only says yes when it has heard proof."])
	safeScript(r, "OnClick", function() D.ShowSheet("reach") end)
	T.Press(r, { fill = r.bg })
	v.reach = r
	return r
end

-- the text part of a row's width, and its height from what it drew
local TEXT_W = SLOT_W - 46 - 34

-- (2.9.1) the lines a label's words take at a width, by the kit's own measure (with its margin): words with their
-- space, each Chinese, Japanese or Korean character on its own. The row is made at least that tall, so a line the game
-- wraps where the label's own answer counted one never runs out of the row ("...about 30 / s.").
local function linesAt(fs, text, room, most)
	if type(T.FitWidth) ~= "function" or not text or text == "" then return 1 end
	local pieces, cur, i = {}, "", 1
	while i <= #text do
		local c = text:byte(i)
		local n = c >= 240 and 4 or (c >= 224 and 3 or (c >= 192 and 2 or 1))
		local ch = text:sub(i, i + n - 1)
		if n >= 3 then
			if cur ~= "" then pieces[#pieces + 1] = cur end
			pieces[#pieces + 1], cur = ch, ""
		else
			cur = cur .. ch
			if ch == " " then pieces[#pieces + 1], cur = cur, "" end
		end
		i = i + n
	end
	if cur ~= "" then pieces[#pieces + 1] = cur end
	local function wid(s) return N(T.FitWidth(fs, (s:gsub("%s+$", "")))) or 0 end
	local lines, line = 1, ""
	for _, p in ipairs(pieces) do
		if line ~= "" and wid(line .. p) > room then lines, line = lines + 1, p else line = line .. p end
	end
	return math.min(lines, most or lines)
end
local function linesHigh(fs, n)
	local px = fs.wuberPx or fs.wuberBase
	if not (px and T.DrawnSize and T.Spacing) then return 0 end
	return math.ceil(n * T.DrawnSize(px) + (n - 1) * T.Spacing(px))
end

local function paintRow(v, s)
	local r = ensureRow(v)
	r.level, r.key = s.level, s.key
	paintDisc(r, s.level)
	r.tint:SetColor(COL[s.level], s.level == "check" and 0 or 0.08)
	if r.edge then r.edge:SetColor(s.level == "check" and "line" or COL[s.level], s.level == "check" and 1 or 0.5) end
	local chip = s.more > 0
	r.title:SetTextColor(T.RGB(LINE_COL[s.level] or "white"))
	local chipW = 0
	if chip then
		-- (the kit's measure, not the label's own answer: that one is short on a first draw, before the font is in)
		local words = W.Lf("%d more", s.more)
		r.more.text:SetText(words)
		chipW = math.ceil(N(T.FitWidth(nil, words, "caption", "bold")) or 40) + 14
		r.more.text:SetWidth(chipW - 6)
	end
	-- the chip sits after the title's last word; a title too long for that (a language with no spaces) keeps its width and the chip goes under it
	r.title:SetWidth(TEXT_W)
	D.WrapLines(r.title, 2)
	r.title:SetText(s.line or "")
	local below, one = false, 0
	if chip then
		one = math.ceil(math.max(N(T.TextWidth(r.title)) or 0, N(T.FitWidth(r.title, s.line or "")) or 0))
		if one + chipW + 10 > TEXT_W then
			below = true
		else
			r.title:SetWidth(TEXT_W - chipW - 4)
			r.title:SetText(s.line or "")
		end
	end
	r.cap:SetWidth(TEXT_W)
	D.WrapLines(r.cap, 4)
	r.cap:SetText(s.todo or "")
	local th = math.max(16, math.ceil(N(r.title:GetStringHeight()) or 16),
		linesHigh(r.title, linesAt(r.title, s.line, N(r.title:GetWidth()) or TEXT_W, 2)))
	local top = th + (below and 20 or 0) -- (what the title and a chip under it take)
	local ch = (s.todo and s.todo ~= "") and math.max(14, math.ceil(N(r.cap:GetStringHeight()) or 14),
		linesHigh(r.cap, linesAt(r.cap, s.todo, TEXT_W, 4))) or 0
	r.cap:ClearAllPoints()
	r.cap:SetPoint("TOPLEFT", r, "TOPLEFT", 46, -(8 + top + 2))
	setShown(r.cap, ch > 0)
	local h = math.max(48, 8 + top + (ch > 0 and ch + 2 or 0) + 8)
	r:SetHeight(h)
	if chip then
		local tw = math.min(one, TEXT_W - chipW - 4)
		r.more:SetSize(chipW, 18)
		r.more:ClearAllPoints()
		if below then r.more:SetPoint("TOPLEFT", r, "TOPLEFT", 46, -(8 + th + 2))
		else r.more:SetPoint("TOPLEFT", r, "TOPLEFT", 46 + tw + 6, -8) end
		r.more:Show()
	else
		r.more:Hide()
	end
	return h
end

---------------------------------------------------------------------------
-- The mark in the "YOU ARE OPEN" header, while riders are on the page
---------------------------------------------------------------------------

-- The header's words start MARK_SHIFT further right and end as much further right (Build.lua D.PaintOpenHeader reads
-- card.markShift): the same width, so the same lines and the same height with the mark and without it. A warning also gives the
-- header's words its colour (card.markTone).
local MARK_SHIFT = 10

local function ensureMark(v)
	local card = v.openHeader
	if v.reachMark or not card then return v.reachMark end
	local m = CreateFrame("Button", nil, card)
	-- the whole line is the target (a 14 px disc is a small one); the header's own pills are below it
	m:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
	m:SetPoint("BOTTOMRIGHT", card.title, "BOTTOMRIGHT", 0, -2)
	m.disc = T.Circle(m, 14, "line", "ARTWORK", 1)
	m.disc:SetPoint("RIGHT", card.title, "LEFT", -3, 0)
	m.inner = T.Circle(m, 11, "panel", "ARTWORK", 2)
	m.inner:SetPoint("CENTER", m.disc, "CENTER", 0, 0)
	m.tick = T.Icon(m, "check", 10, "ink", "OVERLAY")
	m.tick:SetPoint("CENTER", m.disc, "CENTER", 0, 0)
	m.bang = T.Text(m, "caption", "ink", "CENTER", "bold")
	m.bang:SetPoint("CENTER", m.disc, "CENTER", 0, 0)
	m.bang:SetText("!")
	m.arc = T.Icon(m, "arc", 8, "accent", "OVERLAY")
	m.arc:SetPoint("CENTER", m.disc, "CENTER", 0, 0)
	T.Tip(m, function(self) return self.line or "" end, function(self) return self.todo or "" end)
	safeScript(m, "OnClick", function() D.ShowSheet("reach") end)
	T.Press(m, {})
	v.reachMark = m
	return m
end

-- s: the state to show, or nil (no mark: the header as it was)
local function paintMark(v, s)
	local card = v.openHeader
	if not card then return end
	local m = s and ensureMark(v) or v.reachMark
	card.markShift = s and MARK_SHIFT or nil
	card.markTone = s and (s.level == "bad" or s.level == "warn") and COL[s.level] or nil
	if not m then return end
	setShown(m, s ~= nil)
	if not s then return end
	m.level, m.key, m.line, m.todo = s.level, s.key, s.line, s.todo
	paintDisc(m, s.level, true)
end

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
		if dr("IsOpen") ~= true then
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

local makeSheet -- (below)

-- (drawConsole, one hook line) lays the row at y; returns the y under it. Nothing while closed, raid or a helper's window.
-- With riders on the page: no row, the mark in the header (drawn right after this), and y comes back as it was.
function D.DrawReach(v, y)
	if type(v) ~= "table" or not v.scroll then return y end
	if D.screens and not D.screens.reach then D.screens.reach = makeSheet end
	local s = D.Role() == "driver" and D.ReachState(now()) or nil
	if not s then
		if v.reach then v.reach:Hide() end
		paintMark(v, nil)
		D.ReachStop()
		return y
	end
	startTicker()
	if StateMod.RidersHere() then
		if v.reach then v.reach:Hide() end
		paintMark(v, s)
		return y
	end
	paintMark(v, nil)
	local h = paintRow(v, s)
	v.reach:ClearAllPoints()
	v.reach:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	v.reach:Show()
	return y + h + 8
end
Mod.DrawReach = D.DrawReach

---------------------------------------------------------------------------
-- The check sheet
---------------------------------------------------------------------------

local ROW_H = 34

local function paintSheet(s)
	local st = D.ReachState(now())
	if not st then return end
	local b = s.frame.body
	for i, r in ipairs(st.rows) do
		local w = s.rows[i]
		local colour = COL[r.level] or COL.check
		w.label:SetText(r.label)
		w.value:SetText(r.value)
		-- the two columns share the row: each gets the width its words need (a language with no spaces can't wrap), the label the rest
		do
			local total = SLOT_W - 46 - 24
			local want = math.ceil(w.label:GetStringWidth()) + 2
			local vneed = math.ceil(w.value:GetStringWidth()) + 2
			local lw = math.max(150, math.min(want, total - math.min(vneed, 120)))
			w.label:SetWidth(lw)
			w.value:SetWidth(total - lw)
		end
		w.value:SetTextColor(T.RGB(r.level == "check" and "muted" or LINE_COL[r.level]))
		if r.level == "check" then
			w.disc:SetVertexColor(T.RGB("line"))
			w.inner:Show()
		else
			w.disc:SetVertexColor(T.RGB(colour))
			w.inner:Hide()
		end
		setShown(w.tick, r.level == "ok")
		setShown(w.bang, r.level == "warn" or r.level == "bad")
		setShown(w.arc, r.level == "check")
		local still = W.FX and type(W.FX.Mode) == "function" and W.FX.Mode() == "off"
		if r.level == "check" and not still then A.Spin(w.arc, 1) elseif w.arc.wuberSpin then w.arc.wuberSpin:Stop() end
	end
	local y = 4 + #st.rows * ROW_H + 10
	local card = s.card
	card.title:SetText(W.L["Fix first"])
	if (st.level == "bad" or st.level == "warn") and st.todo and st.todo ~= "" then
		card.todo:SetText(st.todo)
		local th = math.ceil(N(card.todo:GetStringHeight()) or 14)
		local ch = 12 + 18 + th + 10
		if st.then_ and st.then_ ~= "" then
			card.next:SetText(W.Lf("Then: %s", st.then_))
			card.next:Show()
			ch = ch + 6 + math.ceil(N(card.next:GetStringHeight()) or 14)
		else
			card.next:Hide()
		end
		card.next:ClearAllPoints()
		card.next:SetPoint("TOPLEFT", card.todo, "BOTTOMLEFT", 0, -6)
		card:SetHeight(ch)
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", b, "TOPLEFT", 16, -y)
		card:Show()
		y = y + ch + 12
	else
		card:Hide()
	end
	s.again:ClearAllPoints()
	s.again:SetPoint("TOPLEFT", b, "TOPLEFT", 16, -y)
	s.closeBtn:ClearAllPoints()
	s.closeBtn:SetPoint("TOPLEFT", s.again, "TOPRIGHT", 8, 0) -- (from where "Check again" ends: it grows in a longer language)
	s.closeBtn:SetPoint("TOPRIGHT", b, "TOPRIGHT", -16, -y)
	local head = N(s.frame.card.topPad) or 66
	s.frame:SetSheetHeight(head + y + 34 + 18)
end

makeSheet = function(parent)
	local sh = T.Sheet(parent, 440, W.L["Can riders see you?"])
	sh:SetTitle(W.L["Can riders see you?"], W.L["Wuber only says yes when it has heard proof."])
	local s = { frame = sh, rows = {} }
	local st = W.UI and W.UI.drive
	if st then st.screens.reach = s end
	local b = sh.body
	local w = SLOT_W - 32
	for i = 1, #ROWS do
		local r = {}
		local y = 4 + (i - 1) * ROW_H
		r.disc = T.Circle(b, 18, "line", "ARTWORK", 1)
		r.disc:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(y + 8))
		r.inner = T.Circle(b, 14, "panel", "ARTWORK", 2)
		r.inner:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
		r.tick = T.Icon(b, "check", 12, "ink", "OVERLAY")
		r.tick:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
		r.bang = T.Text(b, "caption", "ink", "CENTER", "bold")
		r.bang:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
		r.bang:SetText("!")
		r.arc = T.Icon(b, "arc", 10, "accent", "OVERLAY")
		r.arc:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
		r.label = T.Text(b, "body", "white", "LEFT", "regular")
		r.label:SetPoint("LEFT", b, "TOPLEFT", 46, -(y + ROW_H / 2))
		r.label:SetWidth(150)
		D.WrapLines(r.label, 2)
		r.value = T.Text(b, "caption", "muted", "RIGHT", "regular")
		r.value:SetPoint("RIGHT", b, "TOPRIGHT", -20, -(y + ROW_H / 2))
		r.value:SetWidth(SLOT_W - 46 - 150 - 24)
		D.WrapLines(r.value, 2)
		r.line = T.Line(b, "line", 1)
		r.line:SetHeight(1)
		r.line:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(y + ROW_H))
		r.line:SetPoint("TOPRIGHT", b, "TOPRIGHT", -20, -(y + ROW_H))
		s.rows[i] = r
	end
	local card = T.Card(b, w, 90, { colour = "card", radius = 14, shadow = false })
	card.title = T.Text(card, "body", "white", "LEFT", "bold")
	card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12)
	card.title:SetWidth(w - 28)
	card.title:SetText(W.L["Fix first"])
	card.todo = T.Text(card, "caption", "muted", "LEFT", "regular")
	card.todo:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -34)
	card.todo:SetWidth(w - 28)
	D.WrapLines(card.todo, 5)
	card.next = T.Text(card, "caption", "muted", "LEFT", "regular")
	card.next:SetWidth(w - 28)
	D.WrapLines(card.next, 3)
	card:Hide()
	s.card = card
	local half = math.floor((w - 8) / 2)
	s.again = T.Pill(b, W.L["Check again"], "primary", half, 34)
	s.closeBtn = T.Pill(b, W.L["Close"], "dark", half, 34)
	safeScript(s.again, "OnClick", function() D.RefreshNow() s.update() end) -- (only a redraw: nothing is sent, nothing is joined)
	safeScript(s.closeBtn, "OnClick", function() sh:Close() end)
	s.update = function() paintSheet(s) end
	s.enter = function() paintSheet(s) end
	return s
end

---------------------------------------------------------------------------
-- Version 3: the same as plain data and named actions. One Data, picked by arg.view (nil: nothing to say, as while closed, in a
-- raid and in a helper's window):
--   "row"    the row under the big button; nil too while riders are on the page
--   "mark"   the mark in the "YOU ARE OPEN" header; only while riders are on the page
--   "sheet"  the check sheet: the same line, the six checks (rows) and what to fix first (fix, and then: next)
-- level is "ok" "check" "warn" or "bad", key the rule that decided; icon (a glyph) or sign ("!") and tone follow the level.
---------------------------------------------------------------------------

-- [data]
Mod.FIELDS = { "level", "key", "title", "sub", "icon", "sign", "tone", "more", "tipTitle", "tip" }
local LEVEL_ICON, LEVEL_SIGN = { ok = "check", check = "arc" }, { warn = "!", bad = "!" }
local LEVEL_TONE = { ok = "good", check = "quiet", warn = "vig", bad = "warn" }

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
	out.next = wrong and s.then_ and s.then_ ~= "" and W.Lf("Then: %s", s.then_) or nil
	local again, close = out.again or {}, out.close or {}
	out.again, out.close = again, close
	again.label, again.act = W.L["Check again"], "again"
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
	close = function()
		local s = W.UI and W.UI.drive and W.UI.drive.screens.reach
		if not (s and s.frame) then return false, "closed" end
		s.frame:Close()
		return true
	end,
}
-- [end]
