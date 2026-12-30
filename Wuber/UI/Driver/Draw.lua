-- Module: UI.Driver.Draw
-- Purpose: The Drive tab's page under the big button, and what stands beside it in the wide window. What it says is plain data
--   (Mod.Data, Mod.Riders), what its buttons do is in Mod.Acts, and the drawing between [draw] and [end] only paints that data.
--   The page: notes, danger and streaks, what is missing before driving, who left, the cards that ask something, the riders on
--   one card (their rows: UI.Driver.Rows), the crew and "Your business". Beside it: today's takings, the driver's
--   title, the crew, the places riders ask for and the best hours. Also the page while another addon drives.
-- API: D.RaidTonight, D.ChipCount, D.WhisperWord, D.SideChip, D.PaintSideChip, D.LaySideChips (crew rows, one to a line),
--   D.SidePane (the empty pane of the other driver pages), D.DrawGlowChip (the GLOW UP chip at the top of the page;
--   UI.Driver.Console chains it onto D.DrawReach), D.DrawConsoleSide, Mod.Data, Mod.Riders, Mod.Member, Mod.MemberTip, Mod.Acts,
--   Mod.settled, Mod.Shows (the half second without a click after something moved, or a button came to mean something else),
--   Mod.drawConsole, Mod.drawProvider, Mod.buildConsoleSide, Mod.side, Mod.layChips (crew rows, two to a line), Mod.adv
-- Internals: parts (each part of the page: build, paint, off), show, put, layMembers, layCard, drawQueue, drawCrew, drawBusiness
-- Uses: UI.Driver.State, UI.Driver.Build
-- Later: UI.Driver.Console (D.Refresh, D.WrapLines, drawSlot, drawControls, drawScrollBanners), UI.Driver.Earnings (D.BuildHeatmap,
--   D.PaintHeatmap, D.TopWindow), UI.Driver.Mini (D.GlowChip, D.PaintGlowChip), UI.Driver.Raid (drawRaid, hideRaid), UI.Driver.Demand (drawLine, hideLine, List, D.DemandCard,
--   drawBusy, hideBusy)
-- Events: listens Listen SETTINGS, GROUPFINDER; fires -
-- Standalone: no
-- Test: tests/v3_consolebody/, tests/ui/driver/draw_test.lua
-- From: Driver.lua 1489-1979; Driver.lua 2266-2454 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Draw", { "UI.Driver.State", "UI.Driver.Build" })
local StateMod = W.Mod("UI.Driver.State")
local BuildMod = W.Mod("UI.Driver.Build")
local RaidMod = W.Mod("UI.Driver.Raid")
local DemandMod = W.Mod("UI.Driver.Demand")
local ConsoleMod = W.Mod("UI.Driver.Console")
local FlowMod = W.Mod("Theme.Flow")
local Char, Crew = StateMod.Char, StateMod.Crew
local IsOpen, IsPaused, IsWarlock, List = StateMod.IsOpen, StateMod.IsPaused, StateMod.IsWarlock, StateMod.List
local N, PAD, SLOT_W, QROW_H = StateMod.N, StateMod.PAD, StateMod.SLOT_W, StateMod.QROW_H
local Provider, Queue, RaidMode = StateMod.Provider, StateMod.Queue, StateMod.RaidMode
local S, call, dr, money, now = StateMod.S, StateMod.call, StateMod.dr, StateMod.money, StateMod.now
local short, drawStatus = StateMod.short, StateMod.drawStatus
local T, UI = W.Theme, W.UI
local Try = T.Try

local DR = W.Drive

local D = W.Driver

-- (asked first: a page redrawn with nothing changed sets nothing)
local function setShown(f, on)
	on = on and true or false
	if f:IsShown() ~= on then f:SetShown(on) end
end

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
	if m.role == "lock" and sh and sh >= 0 then return W.Plural(math.floor(sh), "%d shard", "%d shards"), sh == 0 and "red" or "white" end
	return "", "white"
end

---------------------------------------------------------------------------
-- Version 3: what the page says (Mod.Data) and what its buttons do (Mod.Acts). Mod.Data({ view = }, out) -> out filled again, or
-- nil: there is nothing to show now. Views:
--   "channel" "chosen"  text: Wuber is not on its channel; listed where the driver stands, not where they chose
--   "asked"    text, tip, tipTitle: where the riders who asked want to go, and how many only looked (under the header that counts them)
--   "facts"    list { id, icon, tone, text, tip, tipTitle }: danger, streak, shift, praise (only with arg.calm), pioneer
--   "ready"    title, rows { id, text, fix1, fix2, fix3 (offers) }: what is missing before the driver can start
--   "owing" "left"  title, rows { id, title, sub, tone, block, dismiss (offers) }: who left after and before the summon
--   "setupcard" (yes), "setuprow" (sub)  title, text, icon: the way to the setup, for a driver who is closed
--   "raidcard" "hour" "finder"  title, text, icon, tip, tipTitle, yes, no, also (offers): open to everyone after the raid; WUBER
--              HOUR today; the driver's place in the Group Finder
--   "riders"   title, count (words), queued, coach, places (the filter: { id, place, label, on, ready, closed, tip, tipTitle }),
--              filter, n (riders to list), empty { kind, title, sub, live, tip }, stay (the waiting room's words)
--   "crew"     title, team (words), turns, turnsTip, rows (members, see Mod.Member)
--   "business" which rows of "Your business" show, blockedText, placesText, placesTone
--   "today"    head, gold, avg, avgTip, record, helped; "rank" name, line, share, top, rung, founder, vig, tip; "best" text, less
--   "provider" title, sub, rows { id, who, title, sub, price }: another addon drives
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
local function hourCardDue() return D.ShowWuberHourCard ~= nil and D.ShowWuberHourCard() == true end

-- The header of an open driver counts the riders who asked in the last minutes. While it does, no other line of the page counts them:
-- "asked" stands under it with what it leaves out, and the waiting room (once) says neither them nor the busy hour a card counts down to.
local SAYS = {}
local function counted()
	local says = D.OpenHeaderState and D.OpenHeaderState(SAYS) or nil
	return says ~= nil and says.sub ~= nil
end

-- A click that takes a card or a row away moves up what stood under it, and the second click of a double click would meet somebody else.
-- So for PAUSE seconds after that click nothing takes one from the highest thing that moved, came or went down to the end of the list: a clear
-- frame lies there. What still stands where it stood (above it, the big button, the tabs) takes its click at once, and a click that moved
-- nothing stops nothing. stands: each part and row on the page -> its top, and who or what it is about.
local PAUSE = 0.6
local function stands(v)
	local list = {}
	local function add(f, what)
		local top = f:IsShown() and N(f:GetTop())
		if top then list[f] = { top, what or "" } end
	end
	for _, f in ipairs({ v.scroll.content:GetChildren() }) do add(f, f.key or type(f.c) == "table" and f.c.key) end
	for _, f in ipairs({ v.scroll.content:GetChildren() }) do
		if f:IsShown() and type(f.rows) == "table" then for _, row in ipairs(f.rows) do add(row, row.key) end end
	end
	return list
end
local function highest(was, is)
	local top
	for f, a in pairs(was) do
		local b = is[f]
		if not b or b[2] ~= a[2] or math.abs(b[1] - a[1]) > 0.5 then top = math.max(top or a[1], a[1], b and b[1] or a[1]) end
	end
	for f, b in pairs(is) do if not was[f] then top = math.max(top or b[1], b[1]) end end
	return top
end
local function restTill(f, till)
	f:Show()
	if f.till == till then return end
	f.till = till
	W.After(math.max(0, till - now()), function() if now() >= f.till - 0.02 then f:Hide() end end) -- (another change since then has a time of its own)
end
-- the clear frame from top (on the screen) down to the end of the list
local function cover(v, top, till)
	local high = N(v.scroll:GetTop())
	if not top or not high then return end
	local f = v.still
	if not f then
		f = CreateFrame("Frame", nil, v)
		f:SetFrameLevel(v:GetFrameLevel() + 19) -- (over the list; what opens over the page starts at 20)
		f:EnableMouse(true) -- (clicks only: the wheel goes on to the list)
		f:Hide()
		v.still = f
	end
	if f:IsShown() then top = math.max(top, N(f:GetTop()) or top) end -- (a pause that still runs keeps what it covers)
	local down = math.max(0, high - top)
	if down >= (N(v.scroll:GetHeight()) or 0) then return end -- (it all lies below what can be seen)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", v.scroll, "TOPLEFT", 0, -down)
	f:SetPoint("BOTTOMRIGHT", v.scroll, "BOTTOMRIGHT", 0, 0)
	restTill(f, till)
end
-- What comes or goes by itself (a warning, a rider who left, a card over the riders) moves the page under the mouse as well: the same
-- pause. begins: in each redraw, where a part that has buttons begins (y) and whom it is about; the highest one that is not as it was
-- in the redraw before is where the pause starts. A place where nobody stood takes its first click at once (live: somebody did).
local function begins(v, name, y, who, live)
	local b = v.begin
	if not b then
		b = {}
		v.begin = b
		v:HookScript("OnHide", function() b.seen = nil end) -- (a page that was just opened takes its first click at once)
	end
	local was = b[name]
	if not was then
		was = {}
		b[name] = was
	elseif b.seen and (was.y ~= y or was.who ~= who) and (live or was.who ~= "") then
		b.top = math.min(b.top or y, was.y, y)
	end
	was.y, was.who = y, who
end
-- (asked by every redraw until the time is over: what the click set off may change the page a moment later)
local function settle(v, t)
	local held, b = v.held, v.begin
	local moved = b.top
	b.top, b.seen = nil, v:IsVisible() or nil
	if held and held.at + PAUSE - t <= 0 then held, v.held = nil, nil end
	if held then
		if moved then held.at = t end
		cover(v, highest(held.was, stands(v)), held.at + PAUSE)
	elseif moved then
		local top = N(v.scroll.content:GetTop())
		cover(v, top and top - moved, t + PAUSE)
	end
end
local function settled(act)
	return function(arg)
		local v = D.ui and D.ui.console
		if not (v and v:IsVisible()) then return act(arg) end
		v.held = { was = stands(v), at = now() }
		local ok, why = act(arg)
		D.RefreshNow() -- (at once, not at the next frame: until then a second click could still meet the old page)
		return ok, why
	end
end
-- another page made room for this one by a click (the setup's Start): what lies under that mouse now takes no second click
function Mod.Rests()
	local v = D.ui and D.ui.console
	if v and v:IsVisible() then cover(v, N(v.scroll:GetTop()), now() + PAUSE) end
end
Mod.settled = settled -- (for the cards of other files on this page: a card or row says whom it is about in .key)

-- The same pause for a small button outside the list, that stays where it is and comes to mean something else (Skip: the next rider), or
-- makes room for another one (Close where Open stood).
-- Mod.Shows(place, button, what) -> true while the button waits. Said in the redraw that sets the button's words. place: a name for the spot,
-- the same for every button that stands there. what: the act, and whom it is about ("skip dan hill"); nil: nothing stands there.
-- Only a change waits: a place that was empty, or a page that was just opened, takes its first click at once. A button that casts is
-- refused: nothing ever holds a summon back.
local places = {}
function Mod.Shows(place, button, what)
	local v = D.ui and D.ui.console
	local _, casts = Try(button, "IsProtected")
	if casts or not v or button == nil or W.Drive and button == W.Drive.button then return false end
	if not v.placesForget then
		v.placesForget = true
		v:HookScript("OnHide", function() for k in pairs(places) do places[k] = nil end end)
	end
	local p, t = places[place], now()
	if not p then
		p = {}
		places[place] = p
	end
	if p.what ~= what then
		if p.what ~= nil then p.till = t + PAUSE end
		p.what = what
	end
	local waits = what ~= nil and p.till ~= nil and p.till > t
	local f = button.wuberRest
	if waits then
		if not f then
			f = CreateFrame("Frame", nil, button)
			f:SetAllPoints(button)
			f:SetFrameLevel(button:GetFrameLevel() + 10)
			f:EnableMouse(true)
			button.wuberRest = f
		end
		restTill(f, p.till)
	elseif f then
		f:Hide()
	end
	return waits
end
-- is a button still under that pause? (the invisible button that belongs to it stays away as long)
function Mod.Rest(button) return button.wuberRest ~= nil and button.wuberRest:IsShown() end

-- [data]
local TONES = { muted = "quiet", white = "white", red = "warn", gold = "fare", amber = "waiting" }
local runs = {} -- [id of a fix] = what its button does: a click runs the one that was drawn

local function offer(o, act, arg, label, tip, tipTitle, style)
	o = o or {}
	o.act, o.arg, o.label, o.tip, o.tipTitle, o.style = act, arg, label, tip, tipTitle, style
	return o
end

-- a sentence of a text for another one
local function swap(text, old, new)
	local a, b = text:find(old, 1, true)
	return a and text:sub(1, a - 1) .. new .. text:sub(b + 1) or text
end

local function setTip(out, title, tip) out.tipTitle, out.tip = title, tip end

local function item(list, n, id, icon, tone, text, tip, tipTitle)
	local it = UI.ItemAt(list, n, id)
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
		level = UI.DangerOn() and N(level) or 0
		if level >= 1 then
			n = item(list, n + 1, "danger", "shield", level >= 2 and "danger2" or "danger1", W.L["Danger nearby · riders are warned"],
				dangerTip(level, N(ago)), W.L["Danger nearby"])
			list[n].iconTone = level >= 2 and "red" or "amber"
		end
		local streak, tone = D.StreakLine()
		if streak then n = item(list, n + 1, "streak", "star", TONES[tone] or "fare", streak) end
		local shift, shiftTone = D.ShiftTimerText()
		if shift then n = item(list, n + 1, "shift", "clock", TONES[shiftTone] or "quiet", shift) end
		local praise = arg.calm and D.PraiseLine(arg.at) or nil
		if praise then n = item(list, n + 1, "praise", "trophy", "fare", praise) end
	end
	local no = pioneerNo()
	if no then n = item(list, n + 1, "pioneer", "crown", "coupon", W.Lf("Pioneer Driver No. %d", no)) end
	UI.CutAfter(list, n)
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

local function askedData(out)
	local BZ = W.BusyZones
	if #Queue() > 0 or not counted() then return nil end
	local s = call(BZ.Summary)
	if type(s) ~= "table" then return nil end
	local top, looked = type(s.zones) == "table" and s.zones[1] or nil, N(s.checking) or 0
	out.text = type(top) == "table" and S(top.zone) and N(top.riders) and W.Lf("%d of them to %s", top.riders, W.PlaceLabel(top.zone)) or nil
	if looked > 0 then
		local most = s.capped == true and N(BZ.MAX) and looked >= BZ.MAX
		local line = most and W.Plural(looked, "%d+ Wuber players checked for drivers", "%d+ Wuber players checked for drivers")
			or W.Plural(looked, "%d Wuber player checked for drivers", "%d Wuber players checked for drivers")
		out.text = out.text and out.text .. " · " .. line or line
	end
	setTip(out, W.L["Riders looking"], W.L["Wuber players who asked for a driver in the last 10 minutes, each counted once. Wuber does not know where riders stand: a zone shows only when a rider asked you for a summon to a place in it."])
	return out.text and out or nil
end
-- (at: the clock the page is drawn with; the ten-minute card, drawn before this with the same one, has settled its timer by then)
local function once(stay, at)
	if not stay then return nil end
	local ten, BZ = D.TenMoreInfo and D.TenMoreInfo(at) or nil, W.BusyZones
	if ten and ten.mode == "offer" then
		stay = swap(stay, W.Plural(ten.mins, "Don't leave now: it usually gets busy in %d minute.", "Don't leave now: it usually gets busy in %d minutes."),
			W.L["It can take a while. That is normal."])
	end
	if counted() then
		local s = call(BZ.Summary, "asking")
		stay = swap(stay, "\n\n" .. W.Plural(N(s.asking), "%d rider looked in the last %d minutes", "%d riders looked in the last %d minutes",
			math.max(1, math.floor((N(BZ.WINDOW) or 600) / 60))), "")
	end
	return stay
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
		local it, k = UI.ItemAt(rows, n, text), 0
		it.text = text
		local function way(f)
			f = D.Fix(f)
			if not f or k >= #FIXES then return end
			k = k + 1
			local id = text .. "\n" .. tostring(f.label) .. (f.sig and "\n" .. f.sig or "") -- (sig: whom it is about, when the words name only two)
			runs[id] = f.run
			it[FIXES[k]] = offer(it[FIXES[k]], "fix", id, f.label, S(f.tip) or W.L["Puts this right in one click."], S(f.label), n == 1 and k == 1 and "primary" or "dark")
			it[FIXES[k]].off = f.off
		end
		if type(fixes) == "table" then for _, f in ipairs(fixes) do way(f) end end
		if k == 0 then way(fix) end
		for i = k + 1, #FIXES do it[FIXES[i]] = nil end
	end
	local runner, raid = D.Role() == "driver", RaidMode()
	local running = raid and IsOpen()
	local list = not running and dr("Readiness") or nil
	-- (held up by the crew, the page's red card says so and has the buttons for it: not once more here)
	local told = runner and not raid and IsOpen() and dr("AutoPauseReason") == "crew"
	local leads = runner and not raid and IsOpen() and D.LeadLine() or nil -- (the same)
	for _, l in ipairs(type(list) == "table" and list or {}) do
		if type(l) == "table" and l.ok == false and not (told and l.about == "crew" or leads and l.text == leads) then add(S(l.text) or "", l.fix, l.fixes) end
	end
	if runner and raid then
		local can, why = dr("CanRunRaid")
		if can == false then add(S(why) or W.L["You need lead or assist"]) end
		if not running and #List("Summoners") == 0 then add(W.L["Pick who summons: click Warlocks"]) end
	elseif runner and not IsWarlock() and #List("Summoners") == 0 and dr("ChoosesCaster") ~= true then
		add(W.L["You need a Warlock"], { label = W.L["Add"], run = setUpCrew })
	elseif runner and not IsWarlock() and #List("Summoners") == 0 then
		add(W.L["Choose who summons"], { label = W.L["Choose"], run = chooseCaster, tip = W.L["Pick the Warlock who summons."] })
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
	UI.CutAfter(rows, n)
	out.title = raid and W.L["Ready to summon?"] or W.L["Ready to drive?"]
	setTip(out, raid and W.L["Ready to summon"] or W.L["Ready to drive"], out.tip)
	return n > 0 and out or nil
end

local function leaversInto(out, list, title, block, dismiss, each)
	if type(list) ~= "table" or #list == 0 then return nil end
	local rows = out.rows or {}
	local blockTip, dismissTip = W.L["Won't be served again. Undo it in Blocked."], W.L["Hide this card without blocking."]
	out.rows, out.title = rows, title
	for i, e in ipairs(list) do
		local it = UI.ItemAt(rows, i, e.key)
		it.who = S(e.name)
		each(it, e)
		local arg = it.arg or {}
		it.arg, arg.key, arg.name = arg, e.key, it.who
		it.block = offer(it.block, block, arg, W.L["Block"], blockTip, W.L["Block"], "danger")
		it.dismiss = offer(it.dismiss, dismiss, e.key, W.L["Dismiss"], dismissTip, W.L["Dismiss"], "ghost")
	end
	UI.CutAfter(rows, #list)
	return out
end
-- riders who left within 30 s after the summon without paying
local function owingData(out)
	return leaversInto(out, dr("LeftUnpaidList"), W.L["Left after the summon"], "blockUnpaid", "dismissUnpaid", function(it, e)
		it.title, it.sub, it.subTone = short(e.name), W.Lf("owes %s", money(e.due or 0)), "fare"
	end)
end
-- riders who left the group or declined the invite before the summon, for 30 minutes. Nothing is sent to them.
local function leftData(out)
	return leaversInto(out, dr("LeftEarlyList"), W.L["Left before the summon"], "blockLeft", "dismissLeft", function(it, e)
		it.title = W.ShowName(dr("CleanName", e.name) or S(e.name) or "?", "rider", "as")
		it.sub, it.subTone = e.why == "declined" and W.L["declined"] or nil, "quiet" -- (who left: the heading says it)
	end)
end

local function raidCardData(out)
	if not raidCardDue() then return nil end
	out.title, out.icon = W.L["Raid summons are done. Open to everyone for 15 minutes?"], "summon"
	out.yes = offer(out.yes, "openRaid", nil, W.L["Open for 15 minutes"])
	out.no = offer(out.no, "skipRaid", nil, W.L["Not now"])
	return out
end
local function hourData(out)
	if not hourCardDue() then return nil end
	out.title, out.icon, out.text = W.L["WUBER HOUR at 4:20"], "clock", W.L["67s summons for an hour, and riders see you first."]
	out.yes = offer(out.yes, "joinHour", nil, W.L["Join today"])
	out.no = offer(out.no, "skipHour", nil, W.L["Not today"], W.L["Your own price today. Wuber asks again tomorrow."])
	out.also = offer(out.also, "everyHour", nil, W.L["Every day"], W.L["On: join WUBER HOUR every day from 16:20 to 17:19 realm time. Your fare caps at 67s during the hour and returns to your normal price at 17:20. Off: stay at your normal price unless you join for today."])
	return out
end

-- (3.0.0) The way to the setup (UI.Driver.Decide), for a driver who is closed: a card with a big button until the setup was seen once,
-- from then on one quiet row. Nothing in raid mode, for a clicker, or while another addon drives.
local SETUP = {} -- (one table: a file's top level holds 200 names at most)
function SETUP.stands() return not IsOpen() and not RaidMode() and D.Role() == "driver" and not dr("Lock") and type(D.ShowSetup) == "function" end
function SETUP.words(out)
	out.title, out.icon = W.L["You Drive, You Decide"], "wheel"
	return W.L["Five quick choices for how you drive."]
end
function SETUP.card(out)
	if not (SETUP.stands() and D.SetupDue()) then return nil end
	out.text = SETUP.words(out)
	out.yes = offer(out.yes, "setup", nil, W.L["Choose"])
	return out
end
function SETUP.row(out)
	if not SETUP.stands() or D.SetupDue() then return nil end
	out.sub = SETUP.words(out)
	return out
end

-- (Group Finder, B1) nothing at all, and no C_LFGList call, with the setting off
local function finderData(out)
	local GF = W.GroupFinder
	if type(GF) ~= "table" or not GF.On() then return nil end
	local draft, mine = GF.DRAFT_WORDS, GF.MyListing() == true
	out.title, out.icon = GF.StillListed() == true and draft.stillListed or mine and draft.listed or draft.notListed, "search"
	out.list, out.remove = out.list or {}, out.remove or {}
	out.yes = not mine and offer(out.list, "list", nil, draft.listButton, draft.steps, draft.listButton, "dark") or nil
	out.no = mine and offer(out.remove, "delist", nil, draft.removeButton, draft.removeButton, draft.removeButton, "dark") or nil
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
	if #stations < 2 then return UI.CutAfter(list, 0) end
	for i = 0, #stations do
		local st = stations[i]
		local place = st and S(st.place) or nil
		local it = UI.ItemAt(list, i + 1, place or "all")
		it.place, it.arg, it.act, it.label = place, place, "filter", place and W.PlaceLabel(place) or W.L["All"]
		it.ready, it.closed = st and D.StationReady(st) and true or nil, st and st.open == false or nil
		setTip(it, place and W.PlaceLabel(place) or W.L["All places"], not place and W.L["Show the riders for every place your crew summons to."]
			or it.closed and W.Lf("Show only riders summoned at %s (closed: nobody summons there now).", W.PlaceLabel(place))
			or it.ready and W.Lf("Show only riders summoned at %s.", W.PlaceLabel(place))
			or W.Lf("Show only riders summoned at %s (not enough people there to click the portal yet).", W.PlaceLabel(place)))
		if place and place == filter then out.filter = place end
	end
	UI.CutAfter(list, #stations + 1)
	for _, it in ipairs(list) do
		it.on = it.place == out.filter
		it.style = it.on and "violet" or "dark"
		-- (each state has a sign of its own shape: nobody has to tell colours apart)
		it.icon = it.place and (it.closed and "lock" or it.ready and "check" or "clock") or nil
		it.tone = it.closed and "muted" or it.ready and "glow" or "amber"
	end
end

local function emptyInto(e, all, filter, helper)
	local open = IsOpen() or helper
	e.sub, e.tip, e.live = nil, nil, nil
	if all > 0 then
		e.kind, e.title, e.sub = "place", W.Lf("Nobody at %s right now", W.PlaceLabel(filter)), W.L["Click All to see every rider"]
		e.live = open and not IsPaused() or nil
	elseif not open then
		e.kind, e.title = "closed", nil -- (the big button over it says so already, and what to do about it)
	elseif IsPaused() or not helper and (dr("AutoPauseReason") or dr("LedByOther")) then
		e.kind, e.title = "paused", nil -- (as well: no rider can come, so nobody is told to wait for one)
	else
		e.kind, e.title, e.live = "waiting", W.L["Waiting for riders"], true
		e.sub = helper and W.L["click the portal when it opens"] or W.Lf("Whisper word: %s · or the Wuber app", whisperWord())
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
	out.coach = here > 0 and W.db and not W.db.holdTip and W.L["Tip: hold a name (or click its Options button) for more."] or nil
	if here == 0 then
		out.emptyKept = emptyInto(out.emptyKept or {}, #all, out.filter, helper)
		if #all == 0 and not helper and not raidCardDue() then out.stay = once(D.StayLine(false, arg.at), arg.at) end
		if out.stay then out.stayTip = closeWords() else out.empty = out.emptyKept end
	end
	return out
end

-- One of the crew as a row: Mod.Member(m, turn, out, wide). m is the engine's own (DR.Crew), turn the key of who casts next.
-- A row of T.ItemRow (id, title, tone, sub, subTone, icon, iconTone, kind, tip), and turn, silent (not heard from for 45 seconds: a grey
-- name), low (no shard left: red), lock, app, done (this shift's casts and clicks: wide says them beside the shards).
local function memberTip(row) return Mod.MemberTip(row.item) end
function Mod.Member(m, turn, out, wide)
	local it = out or {}
	local count, colour = D.ChipCount(m)
	it.id, it.lock, it.app, it.silent, it.turn = m.key or S(m.name), m.role == "lock", m.app, m.silent == true, turn ~= nil and m.key == turn
	it.title = m.key == W.myKey and W.L["You"] or wide and W.ShowName(S(m.name) or "?", "driver", "full") or StateMod.crewName(m.name)
	it.who, it.icon, it.iconTone = S(m.name), it.lock and "summon" or "click", it.silent and "quiet" or it.lock and "link" or "white"
	local casts, clicks
	if D.CutFor then casts, clicks = D.CutFor(m.key) end
	it.done = casts and D.CutWords and D.CutWords(casts, clicks) or nil
	local first = count ~= "" and count or it.lock and W.L["Warlock"] or W.L["clicker"] -- (the role: "Helper" is the name of the app, in every language)
	it.sub = wide and it.done and first .. " · " .. it.done or first
	it.tone, it.subTone, it.low = it.silent and "quiet" or nil, colour == "red" and "warn" or "quiet", colour == "red"
	it.kind, it.tip = it.turn and "picked" or "plain", memberTip
	return it
end
function Mod.MemberTip(it)
	local tip = it.lock and W.L["Summons and clicks."] or W.L["Clicks the portal."]
	if it.lock and it.app == false then tip = tip .. W.L[" Your Wuber can't hear theirs: nobody sees their Soul Shards."] end
	if it.turn then tip = tip .. W.L[" Summons next."] end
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
	for i, m in ipairs(all) do Mod.Member(m, turn, UI.ItemAt(rows, i, m.key or S(m.name)), arg.wide) end
	UI.CutAfter(rows, n)
	local total = D.CrewShards(all) -- (I10) the rows' own counts added up
	out.title, out.total = W.L["Crew"], total
	out.team = total and W.Plural(total, "%d shard in the team", "%d shards in the team") or nil
	out.turns = takingTurns() and W.L["Taking turns"] or nil
	out.turnsTip = W.L["Your summoners cast one after another: the star on a chip shows whose turn is next."]
	return out
end

-- a helper has no Messages and no Blocked
local function businessData(out, arg)
	local blocked, more, helper = dr("BlockedList"), adv(), D.Role() == "helper"
	local n = type(blocked) == "table" and #blocked or 0
	out.places = arg.places == true or arg.places == nil and DemandMod.IsEligible and DemandMod.IsEligible() == true or false
	out.crew = more or helper or (N(D.CrewCount()) or 0) >= 1
	out.messages = not helper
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
	setTip(out, W.L["Today's takings"], W.L["What this character was paid since midnight. Earnings has the rest."])
	-- the average summon, from the third counted ride, worded as the Fly or summon card words one
	local total, cast, n = dr("SummonAvg")
	total, cast, n = N(total), N(cast), N(n)
	out.avg = nil
	if total and cast and n then
		local function about(sec) return W.Lf("about %s", sec < 60 and W.Lf("%d sec", math.floor(sec + 0.5)) or UI.Duration(sec)) end
		out.avg, out.avgTitle = W.Lf("Your summons: %s", about(total)), W.L["Your summons"]
		out.avgTip = W.Lf("Request to arrival, averaged over your last %d counted summons. Counted: no queue, arrived, paid by trade. Cast to arrival: %s.", math.floor(n), about(cast))
	end
	local recordTipTitle = W.L["Auto-invites"]
	out.record, out.recordTitle = S(dr("AutoRecordText")), recordTipTitle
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
	setTip(out, W.L["Your title"], W.L["Verified summons count once a rider who asked through Wuber arrives by your summon: once per rider a day, never your crew."]
		.. (nextAt and W.Lf(" The next title comes at %s.", nextAt) or ""))
	return out
end

local function bestData(out)
	if D.Role() == "helper" then return nil end
	local from = type(D.TopWindow) == "function" and D.TopWindow(dr("Hours", 7, "me")) or nil
	out.text = from and W.Lf("Top window: %02d:00–%02d:00", from, (from + 3) % 24) or nil
	out.less = W.L["Open a few hours to find your best ones"] -- (rides, but no best hours yet; with none the chart says so)
	return out
end

-- another addon drives: its requests, newest first. (Never the old addon's own name on screen.)
local requests = {}
local function stepWord(state)
	if state == "accepted" then return W.L["Accepted"] elseif state == "invited" then return W.L["Invited"] end
	if state == "summoning" then return W.L["Summoning"] elseif state == "arrived" then return W.L["Arrived"] end
	return state == "new" and W.L["New"] or (state:gsub("^%l", string.upper))
end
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
		local it, state = UI.ItemAt(rows, i, r.id), S(r.stage) or S(r.state) or ""
		it.who = short(r.buyer)
		it.title, it.sub = it.who, W.Lf("to %s", W.PlaceLabel(S(r.dest)) or "?") .. (state ~= "" and " · " .. stepWord(state) or "")
		it.price = S(dr("GuildHouseLabel", r.buyer)) or money(r.price) -- (a ride on the house says so, never a fare)
	end
	UI.CutAfter(rows, n)
	return out
end

local VIEWS = {
	-- somebody asks this player into their crew, or to summon for their raid: the offer card's question, as long as it waits
	ask = function(out) return W.Mod("UI.Driver.Mini").Data({ view = "waiting", listed = true }, out) end,
	facts = factsData, asked = askedData, channel = channelData, chosen = chosenData, ready = readyData, owing = owingData, left = leftData,
	setupcard = SETUP.card, setuprow = SETUP.row,
	raidcard = raidCardData, hour = hourData, finder = finderData, riders = ridersData, crew = crewData,
	business = businessData, today = todayData, rank = rankData, best = bestData, provider = providerData,
}
function Mod.Data(arg, out)
	local view = VIEWS[arg.view]
	if not view then error("UI.Driver.Draw: no view " .. tostring(arg.view)) end
	return view(out or {}, arg)
end
-- the riders the page lists (the engine's own records, for UI.Driver.Rows): all of them, or those of one place
function Mod.Riders(filter, out)
	out = UI.CutAfter(out or {}, 0)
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
	fix = settled(function(id)
		local run = runs[id]
		if type(run) ~= "function" then return redraw(nil, false, "gone") end
		local ok, err = pcall(run)
		if not ok then W.Error("ready fix", err) end
		return redraw(nil, ok, not ok and "error" or nil)
	end),
	blockUnpaid = settled(function(who)
		dr("BlockLeftUnpaid", who.key)
		return redraw(nil, true)
	end),
	dismissUnpaid = settled(function(key)
		dr("DismissLeftUnpaid", key)
		return redraw(nil, true)
	end),
	blockLeft = settled(function(who)
		local done = dr("BlockLeftEarly", who.key) == true
		if done then StateMod.toast(W.Lf("%s won't be served again. Undo it in Blocked.", W.ShowName(who.name or "?", "rider", "full")), "info") end
		return redraw(nil, done, not done and "gone" or nil)
	end),
	dismissLeft = settled(function(key)
		dr("DismissLeftEarly", key)
		return redraw(nil, true)
	end),
	answer = settled(function(arg) return W.Mod("UI.Driver.Mini").Acts.answer(arg) end),
	openRaid = settled(function()
		D.OpenFromRaidCard()
		return true
	end),
	skipRaid = settled(function()
		D.DismissRaidCard()
		return true
	end),
	setup = settled(function() return D.ShowSetup("again") ~= false end),
	joinHour = settled(function()
		dr("WuberHourJoinToday")
		return redraw(true, true)
	end),
	skipHour = settled(function()
		dr("WuberHourSkipToday")
		return redraw(true, true)
	end),
	everyHour = settled(function()
		dr("WuberHourSetAuto", true)
		return redraw(true, true)
	end),
	list = function()
		D.ShowSheet("gflist")
		return true
	end,
	-- the driver's own click: the only place (besides the offline clicks) the listing is removed
	delist = settled(function()
		local GF = W.GroupFinder
		if type(GF.Delist) == "function" then GF.Delist() end
		return redraw(true, true)
	end),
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

-- [draw]
-- Every part of the page is a frame of its own: built when it first has something to say, painted from its view, hidden (and
-- asleep) when Mod.Data gives none. show(v, name, d) does all three -> the part, or nil.
-- GAP: under every part (card), what a heading has over it besides (above), from a heading's top to what it is about (head), between the
-- rows of one list (side), and the page's own end (foot).
local GAP = { card = 12, above = 8, head = 28, side = 6, foot = 12 }
local ICON, DISC, CHIP_H, FIX_H, PORTAL, DOT = 14, 34, 30, 24, 92, 11
local FACT = { "icon", "iconTone", "tone", "text", "tip", "tipTitle" }
local LINE = { "text", "fix1", "fix2", "fix3" }
local ROW = { "id", "who", "title", "tone", "sub", "subTone", "icon", "iconTone", "kind", "turn", "low", "price" }
local LEAVER = { "id", "who", "title", "sub", "subTone", "block", "dismiss" }
local ASK = { "id", "title", "text", "icon", "tip", "tipTitle", "yes", "no", "also" }
local PLACE = { "label", "on", "icon", "tone", "tip", "tipTitle", "place" }
local EMPTY = { "title", "sub", "tip", "live", "kind" }

-- words: written, coloured and shown only when they are others
local function words(fs, text, tone)
	if fs.wuberText ~= (text or "") then fs:SetText(text or "") end
	if tone then StateMod.textColourAt(fs, T.RGB(tone)) end
	setShown(fs, text ~= nil)
end
-- the tooltip of a part that takes the mouse for nothing else (no title: none, and the mouse goes through)
local function tips(f, title, text)
	if title then T.Tip(f, title, text) end
	f:EnableMouse(title ~= nil)
end
-- the parts of pool from n + 1 on: off the screen
local function rest(pool, n)
	for i = n + 1, #pool do setShown(pool[i], false) end
end

-- One fact: a glyph and its words. solid: on a card of that kind.
local function fact(parent, solid)
	local f = CreateFrame("Frame", nil, parent)
	local pad = solid and 10 or 0
	f:SetSize(SLOT_W, 18)
	if solid then T.Surface(f, solid) end
	f.icon = T.Icon(f, "star", ICON, "quiet", "ARTWORK")
	f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -pad - 1)
	f.text = T.Text(f, "sub", "quiet", "LEFT", "medium")
	local side = 2 * pad + ICON + 6
	function f.Fit(self, width)
		-- (the first line and the glyph stand at one height, in the middle of a fact of one line)
		local h, line = T.FitPart(self.text, math.max(1, width - side)), T.TextHeight(self.text, 1)
		local over = math.max(0, (ICON + 2 - line) / 2)
		T.PlaceOnce(self.text, "TOPLEFT", self, "TOPLEFT", pad + ICON + 6, -pad - over)
		h = math.max(ICON + 2, h + 2 * over) + 2 * pad
		self:SetSize(width, h)
		return h
	end
	function f.flowNeed(self) return (FlowMod.Need(self.text)) + side end
	function f.flowMin(self) return select(2, FlowMod.Need(self.text)) + side end
	return f
end
local function paintFact(f, it)
	setShown(f, it ~= nil)
	setShown(f.text, it ~= nil)
	if not it or not T.Changed(f, it, FACT) then return false end
	T.SetIcon(f.icon, it.icon)
	f.icon:SetVertexColor(T.RGB(it.iconTone or it.tone))
	words(f.text, it.text, it.tone)
	tips(f, it.tipTitle, it.tip)
	return true
end

-- a card, or bare parts under a heading: f.column holds what is in it
local function stack(parent, kind, gap)
	local f = kind and T.Card(parent, SLOT_W, 60, { kind = kind }) or CreateFrame("Frame", nil, parent)
	if not kind then f:SetSize(SLOT_W, 1) end
	f.column = T.Column(f, { gap = gap or "gap.usual", pad = kind and "pad.card" or 0 })
	return f, f.column
end

-- A row of T.ItemRow for one item; row.item is the item itself (its tooltip asks it).
local function itemRow(parent, right)
	local row = T.ItemRow(parent, { left = "avatar", right = right, mod = Mod })
	row.seen = {}
	return row
end
local function paintRow(row, it)
	row.item = it
	setShown(row, true)
	if not T.Changed(row.seen, it, ROW) then return false end
	row:Set(it)
	return true
end

local parts = {} -- [name of a view] = { build(v, parent) -> the part, paint(part, d, v) -> anything changed }

-- The two lines that stand by themselves over the page.
local function note(icon, tone, field)
	return {
		build = function(v, parent)
			local f = fact(parent)
			f.note = { icon = icon, tone = tone }
			v[field] = f.text
			return f
		end,
		paint = function(f, d)
			f.note.text, f.note.tip, f.note.tipTitle = d.text, d.tip, d.tipTitle
			return paintFact(f, f.note)
		end,
		off = function(f) setShown(f.text, false) end,
	}
end
parts.channel, parts.chosen = note("speaker", "waiting", "channelNote"), note("pin", "waiting", "chosenNote")
parts.asked = note("pin", "quiet", "askedNote")

local FACTS = { "danger", "streak", "shift", "praise", "pioneer" }
local FACT_NAME = { streak = "streakLine", shift = "shiftLine", praise = "praiseLine", pioneer = "pioneerLine" }
parts.facts = {
	build = function(v, parent)
		local f, c = stack(parent, nil, "gap.small")
		f.by, f.now = {}, {}
		for i, id in ipairs(FACTS) do
			f.by[id] = c:Add(fact(c.body, i == 1 and "warn" or nil), { gap = i == 2 and "gap.usual" or nil })
			if FACT_NAME[id] then v[FACT_NAME[id]] = f.by[id].text end
		end
		v.pvp = f.by.danger
		return f
	end,
	paint = function(f, d)
		for id in pairs(f.now) do f.now[id] = nil end
		for _, it in ipairs(d.list) do f.now[it.id] = it end
		local moved, on = false, 0
		for i, id in ipairs(FACTS) do
			if f.now[id] then on = on + 2 ^ i end
			moved = paintFact(f.by[id], f.now[id]) or moved
		end
		moved, f.on = moved or f.on ~= on, on
		return moved
	end,
	off = function(f) for _, id in ipairs(FACTS) do paintFact(f.by[id], nil) end end,
}

local READY_GAP = "gap.usual" -- between two missing things: more than between the lines of one
-- What is missing: the words, and what puts them right at the end of the line (under it where they do not fit).
local function readyLine(card)
	local line = CreateFrame("Frame", nil, card.column.body)
	line:SetSize(SLOT_W, 1)
	line.column = T.Column(line, { pad = 0 })
	local body = line.column.body
	-- the words, and a dot at the middle of their first line
	local said = CreateFrame("Frame", nil, body)
	said:SetSize(100, 1)
	line.dot = T.Circle(said, 7, "red", "ARTWORK")
	line.text = T.Text(said, "sub", "white", "LEFT", "medium")
	line.text:SetPoint("TOPLEFT", said, "TOPLEFT", DOT, 0)
	function said.Fit(self, width)
		local h = T.FitPart(line.text, math.max(1, width - DOT))
		T.PlaceOnce(line.dot, "CENTER", self, "TOPLEFT", 3.5, -T.TextHeight(line.text, 1) / 2)
		self:SetSize(width, h)
		return h
	end
	-- (it takes what the buttons leave; narrower than this they go under the words)
	function said.flowNeed() return math.min(FlowMod.Need(line.text), 80) + DOT end
	function said.flowMin()
		local need, word = FlowMod.Need(line.text)
		-- (a long sentence beside two buttons would stand in five short lines: they go under it)
		return (line.pills[2] and line.pills[2]:IsShown() and need > 240 and math.max(word, 150) or word) + DOT
	end
	line.extraFixes, line.pills = {}, {}
	-- its buttons: one, and more when the line first needs them. They are one part: all beside the words, or all under them
	local group = CreateFrame("Frame", nil, body)
	group:SetSize(48, 1)
	local gc = T.Column(group, { pad = 0 })
	function group.flowMin(self) return self:flowNeed() end
	function line.Offers(it)
		local n = #line.pills
		while n == 0 or it[LINE[n + 2]] do n = n + 1 line.Pill(n) end
		if line.laid ~= n then
			line.laid = n
			gc:Clear()
			gc:Row(line.pills, { gap = "gap.small" })
			line.column:Row({ said, group }, { fill = said, gap = "gap.small", align = "RIGHT" })
		end
		for i, pill in ipairs(line.pills) do pill:Offer(it[LINE[i + 1]], Mod) end
	end
	function line.Pill(i)
		local pill = T.Pill(gc.body, "", "dark", 48, FIX_H)
		T.SetFont(pill.label, "caption", "medium")
		local stands = pill.Stands
		function pill.Stands(b) -- (its words stay on one line: it goes under the others first)
			stands(b)
			b.flowMin = b.flowNeed
		end
		line.pills[i] = pill
		if i == 1 then line.fix = pill else line.extraFixes[i - 1] = pill end
	end
	card.column:Add(line)
	return line
end
parts.ready = {
	build = function(v, parent)
		local f, c = stack(parent, "warn", READY_GAP)
		if v.ready then v.ready:Hide() end -- (the one UI.Driver.Build still makes)
		v.ready = f
		f.title = c:Add(T.Text(c.body, "body", "white", "LEFT", "bold"))
		f.lines = {}
		f.rows = f.lines
		return f
	end,
	paint = function(f, d)
		local moved = f.title.wuberText ~= d.title or f.n ~= #d.rows
		f.n = #d.rows
		words(f.title, d.title)
		for i, it in ipairs(d.rows) do
			local line = f.lines[i] or readyLine(f)
			f.lines[i] = line
			setShown(line, true)
			if T.Changed(line, it, LINE) then
				moved = true
				line.key = it.text
				for k = 2, #LINE do line.key = line.key .. "|" .. tostring(it[LINE[k]] and it[LINE[k]].arg) end -- (and what its buttons do)
				words(line.text, it.text)
				line.Offers(it)
			end
		end
		rest(f.lines, f.n)
		return moved
	end,
}

-- Who left: a quiet heading and a card for each, with Block and Dismiss. The two buttons are one part: they stand beside the words, or
-- both go under them.
local function leaverRow(parent)
	local row = T.Card(parent, SLOT_W, 60, { kind = "plain" })
	local c = T.Column(row, { pad = "pad.card" })
	local lead = CreateFrame("Frame", nil, c.body)
	lead:SetSize(T.ROW.disc, T.ROW.disc)
	local disc = T.Circle(lead, T.ROW.disc, "accent", "ARTWORK")
	disc:SetPoint("CENTER", lead, "CENTER")
	row.disc = disc
	disc.wuberLetter = true
	T.AfterFade(lead, disc, T.SoftDisc) -- (made while its page fades in it would stay solid)
	row.letter = T.Text(lead, "body", "white", "CENTER", "bold")
	row.letter:SetPoint("CENTER", lead, "CENTER")
	local said = CreateFrame("Frame", nil, c.body)
	said:SetSize(100, 1)
	local sc = T.Column(said, { pad = 0, gap = 2 })
	row.title = sc:Add(T.Text(sc.body, "body", "white", "LEFT", "bold"))
	row.sub = sc:Add(T.Text(sc.body, "caption", "quiet", "LEFT", "regular"))
	local need = said.flowNeed
	function said.flowNeed(self) return math.min(need(self), 90) end -- (they rather take a second line than send the buttons under them)
	local pair = CreateFrame("Frame", nil, c.body)
	pair:SetSize(100, 1)
	local pc = T.Column(pair, { pad = 0 })
	row.block, row.dismiss = T.Pill(pc.body, "", "danger", nil, CHIP_H), T.Pill(pc.body, "", "ghost", nil, CHIP_H)
	pc:Row({ row.block, row.dismiss }, { gap = "gap.small" }) -- (Dismiss has no edge of its own: with more between them a short German name lost its line)
	function pair.flowMin(self) return self:flowNeed() end
	c:Row({ lead, said, pair }, { fill = said, gap = "gap.big", align = "RIGHT" })
	return row
end
local function paintLeaver(row, it)
	setShown(row, true)
	row.key, row.name = it.id, it.who
	if not T.Changed(row, it, LEAVER) then return false end
	T.SoftDisc(row.disc)
	row.letter:SetText(tostring(it.who or ""):match("^[%z\1-\127\194-\244][\128-\191]*") or "")
	words(row.title, it.title)
	words(row.sub, it.sub, it.subTone)
	row.block:Offer(it.block, Mod)
	row.dismiss:Offer(it.dismiss, Mod)
	return true
end
local function leavers(field)
	return {
		build = function(v, parent)
			local f, c = stack(parent, nil, GAP.side)
			f.title = c:Add(T.Text(c.body, "sub", "quiet", "LEFT", "medium"))
			f.rows = {}
			v[field] = f
			return f
		end,
		paint = function(f, d)
			local moved = f.title.wuberText ~= d.title or f.n ~= #d.rows
			f.n = #d.rows
			words(f.title, d.title)
			for i, it in ipairs(d.rows) do
				local row = f.rows[i]
				if not row then
					row = f.column:Add(leaverRow(f.column.body))
					f.rows[i] = row
				end
				moved = paintLeaver(row, it) or moved
			end
			rest(f.rows, f.n)
			return moved
		end,
	}
end
parts.owing, parts.left = leavers("owing"), leavers("leftEarly")

-- One question with one or two buttons: open after the raid, WUBER HOUR, the Group Finder. names: what the parts are
-- called; one that names "also" has a third, quieter button under the two.
local function question(field, kind, names)
	return {
		build = function(v, parent)
			local f, c = stack(parent, kind, "gap.big")
			f.lead = CreateFrame("Frame", nil, c.body)
			f.lead:SetSize(DISC, DISC)
			f.disc = T.Circle(f.lead, DISC, "accent", "BACKGROUND")
			f.disc:SetPoint("CENTER", f.lead, "CENTER")
			f.disc:SetAlpha(0.22)
			f.icon = T.Icon(f.lead, "star", 18, kind == "gold" and "fare" or "link", "ARTWORK")
			f.icon:SetPoint("CENTER", f.lead, "CENTER")
			local w = CreateFrame("Frame", nil, c.body)
			w:SetSize(100, 1)
			local wc = T.Column(w, { pad = 0, gap = 2 })
			f.head = wc:Add(T.Text(wc.body, "body", "white", "LEFT", "bold"))
			f.line = wc:Add(T.Text(wc.body, "sub", "quiet", "LEFT", "regular"))
			c:Row({ f.lead, w }, { fill = w, gap = "gap.big" })
			f.yes, f.no = T.Pill(c.body, "", "primary", 96, CHIP_H + 4), T.Pill(c.body, "", "ghost", 76, CHIP_H + 4)
			f.fills = f.yes
			c:Row({ f.yes, f.no }, { fill = f.yes })
			f.yes.ownStyle, f.no.ownStyle = "primary", "ghost"
			for name, from in pairs(names) do
				if from == "also" then f.also = c:Add(T.Pill(c.body, "", "ghost", 96, CHIP_H), { gap = "gap.small" }) end
				f[name] = f[from]
			end
			v[field] = f
			return f
		end,
		paint = function(f, d)
			f.key = (d.yes and d.yes.act or "") .. "|" .. (d.no and d.no.act or "") .. "|" .. (d.also and d.also.act or "") -- (what its buttons do now)
			if not T.Changed(f, d, ASK) then return false end
			T.SetIcon(f.icon, d.icon)
			f.icon:SetVertexColor(T.RGB(kind == "gold" and "fare" or "link"))
			words(f.head, d.title)
			words(f.line, d.text)
			local fills = d.yes and f.yes or f.no -- (one button alone is as wide as the card)
			if f.fills ~= fills then
				f.fills = fills
				f.column:Before(f.also)
				f.column:Row({ f.yes, f.no }, { fill = fills })
				f.column:Before()
			end
			f.yes:Offer(d.yes, Mod)
			f.no:Offer(d.no, Mod)
			if f.also then f.also:Offer(d.also, Mod) end
			tips(f, d.tipTitle, d.tip)
			return true
		end,
	}
end
parts.ask = question("crewAsk", "raised", {})
Mod.Ask = parts.ask -- (3.0.0) UI.Driver.Wizard and UI.Rider.Home show it too: Ask.build({}, parent), Ask.paint(part, Mini's Data "waiting")
parts.setupcard = question("setupCard", "raised", {})
SETUP.build = parts.setupcard.build
function parts.setupcard.build(v, parent) -- (a big button: nobody finds the settings without it)
	local f = SETUP.build(v, parent)
	f.yes:SetHeight(CHIP_H + 18)
	return f
end
parts.setuprow = {
	build = function(v, parent)
		local r = T.ItemRow(parent, { left = "icon", right = { "chevron" }, mod = Mod })
		r.onClick = function() return Mod.Acts.setup() end
		r.seen = {}
		v.setupRow = r
		return r
	end,
	paint = function(r, d)
		if not T.Changed(r.seen, d, { "title", "sub", "icon" }) then return false end
		r:Set({ title = d.title, sub = d.sub, icon = d.icon })
		return true
	end,
}
parts.raidcard = question("raidCard", "raised", { text = "head", openBtn = "yes", skipBtn = "no" })
parts.hour = question("wuberHourCard", "raised", { text = "head", joinBtn = "yes", skipBtn = "no", everyBtn = "also" })
parts.finder = question("gf", "plain", { status = "head", list = "yes", remove = "no" })

-- the small picture before a pill's words keeps this colour, whatever the pill does (it paints it in its words')
local function signTone(sign, tone)
	if not sign.wuberTone then
		local paint = sign.SetVertexColor
		function sign.SetVertexColor(self) return paint(self, T.RGB(self.wuberTone)) end
	end
	sign.wuberTone = tone
	sign:SetVertexColor()
end
-- The places of a crew that summons to several: only the riders of one. A sign says how it stands there: ready, not enough people, closed.
parts.filter = {
	build = function(v, parent)
		local f = stack(parent)
		v.fchips = {}
		return f
	end,
	paint = function(f, d, v)
		local moved = f.n ~= #d.places
		if #v.fchips < #d.places then
			for i = #v.fchips + 1, #d.places do v.fchips[i] = T.Pill(f.column.body, "", "dark", 44, CHIP_H) end
			f.column:Clear()
			f.column:Row(v.fchips, { breaks = true, gap = GAP.side })
		end
		f.n = #d.places
		for i, it in ipairs(d.places) do
			local b = v.fchips[i]
			if T.Changed(b, it, PLACE) then
				moved = true
				b.place = it.place
				b:Offer(it, Mod)
				-- (a closed place has quiet words too, unless it is the one picked)
				b.ownColour, b.ownToken = nil, nil
				if it.closed and not it.on then b.label:SetTextColor(T.RGB("quiet")) else b:Repaint() end
				if it.icon then signTone(b.sign, it.tone) end
			end
			setShown(b, true)
		end
		rest(v.fchips, f.n)
		return moved
	end,
}

-- Nobody there: the portal, shut or waiting, and why.
parts.empty = {
	build = function(v, parent)
		local f, c = stack(parent, nil, 3)
		if v.empty then v.empty:Hide() end -- (the one UI.Driver.Build still makes)
		v.empty = f
		-- (the portal is most of what the page is made of: it comes a frame later, in the place kept for it)
		f.spot = CreateFrame("Frame", nil, c.body)
		f.spot:SetSize(PORTAL, PORTAL)
		c:Row({ f.spot }, { align = "CENTER" })
		W.After(0, function()
			f.portal = W.FX and W.FX.Portal and W.FX.Portal(f.spot, PORTAL, { ring = true }) or nil
			if not f.portal then return end
			f.portal:SetPoint("CENTER", f.spot, "CENTER")
			f.portal:Set({ open = f.pulse.running and 0.6 or 0 })
			if f.pulse.running then f.portal:Play() else f.portal:Stop() end
		end)
		f.text = c:Add(T.Text(c.body, "heading", "white", "CENTER", "bold"), { gap = "gap.usual" })
		f.sub = c:Add(T.Text(c.body, "sub", "quiet", "CENTER", "regular"))
		-- (f.pulse: what UI.Driver.Build asks whether it moves)
		local pulse = { running = false }
		function pulse.Start() pulse.running = true if f.portal then f.portal:Play() end end
		function pulse.Stop() pulse.running = false if f.portal then f.portal:Stop() end end
		f.pulse = pulse
		return f
	end,
	paint = function(f, d)
		if f.pulse.running ~= (d.live == true) then
			if d.live then f.pulse.Start() else f.pulse.Stop() end
			if f.portal then f.portal:Set({ open = d.live and 0.6 or 0 }) end
		end
		if not T.Changed(f, d, EMPTY) then return false end
		words(f.text, d.title)
		words(f.sub, d.sub)
		if d.tip and not f.tip then f.tip = f.column:Add(T.Text(f.column.body, "caption", "quiet", "CENTER", "regular"), { gap = "gap.usual" }) end
		if f.tip then words(f.tip, d.tip) end
		return true
	end,
	off = function(f) if f.pulse.running then f.pulse.Stop() end end,
}

-- 'Crew', whose turn it is and the team's shards, on one line
parts.crew = {
	build = function(v, parent)
		local f, c = stack(parent)
		f.head = T.Text(c.body, "heading", "white", "LEFT", "bold")
		f.turns = fact(c.body)
		f.team = T.Text(c.body, "sub", "quiet", "RIGHT", "medium")
		f.item = { icon = "star", tone = "link" }
		c:Row({ f.head, f.turns, f.team }, { fill = f.head })
		return f
	end,
	paint = function(f, d)
		local moved = f.head.wuberText ~= d.title or (f.team.wuberText or "") ~= (d.team or "") or f.was ~= d.turns
		f.was = d.turns
		words(f.head, d.title)
		words(f.team, d.team)
		f.item.text, f.item.tip, f.item.tipTitle = d.turns, d.turnsTip, d.turns
		return paintFact(f.turns, d.turns and f.item or nil) or moved
	end,
}

-- shows one part of the page from its view (d: nil, nothing to say) -> the part, as tall as its words need; nil: hidden
local function show(v, name, d, parent, width)
	local own = v.parts or {}
	v.parts = own
	local part, how = own[name], parts[name]
	if not d then
		if part and part:IsShown() then
			part:Hide()
			if how.off then how.off(part) end
		end
		return nil
	end
	local new = not part
	if new then
		part = how.build(v, parent or v.scroll.content)
		own[name] = part
	end
	setShown(part, true)
	if how.paint(part, d, v) or new then T.FitPart(part, width or SLOT_W) end
	return part
end
local TOP = 2 -- where the page begins
-- the room over a heading (none for one that begins the page)
local function air(y) return y > TOP and y + GAP.above or y end
-- a part that another file draws brings its own room under it (own): on this page every part has the same
local function other(y, under, own) return under > y and under + GAP.card - own or y end
-- a part of show() stands at y of the page -> the y under it
local function put(v, part, y, gap)
	if not part then return y end
	StateMod.placeAt(part, "TOPLEFT", v.scroll.content, PAD, -y)
	return y + part:GetHeight() + (gap or GAP.card)
end

-- Crew members as rows, cols side by side, from y of parent -> the y under them. A pool keeps its rows.
local function openCrew() return UI.Act(Mod, "crew") end
local function memberRow(parent)
	local b = T.ItemRow(parent, { left = "icon", mod = Mod })
	b.seen, b.name, b.count = {}, b.title, b.sub
	b.star = T.Icon(b, "star", 12, "link", "OVERLAY")
	b.star:SetPoint("TOPRIGHT", b, "TOPRIGHT", -9, -9)
	b.onClick = openCrew
	return b
end
local function paintMember(b, it)
	b.item, b.turn = it, it.turn
	if not T.Changed(b.seen, it, ROW) then return false end
	b:Set(it)
	if it.low then b.sub:SetTextColor(T.RGB(T.Look("danger.text"))) end -- (the red of the words on Block: a row's own is nearly white)
	b.star:SetVertexColor(T.RGB("link"))
	setShown(b.star, it.turn)
	return true
end
local function layMembers(pool, parent, list, y, x, width, cols)
	local wide, tall, n = math.floor((width - (cols - 1) * GAP.side) / cols), 0, #list
	for i, it in ipairs(list) do
		local b = pool[i]
		if not b then
			b = memberRow(parent)
			pool[i] = b
		end
		setShown(b, true)
		if paintMember(b, it) or b.wide ~= wide then b.wide, b.tall, b.high = wide, T.FitPart(b, wide), nil end
		tall = math.max(tall, b.tall)
	end
	for i = 1, n do
		local b = pool[i]
		if b.high ~= tall then
			b.high = tall
			b:SetHeight(tall)
		end
		T.PlaceOnce(b, "TOPLEFT", parent, "TOPLEFT", x + (i - 1) % cols * (wide + GAP.side), -(y + math.floor((i - 1) / cols) * (tall + GAP.side)))
	end
	rest(pool, n)
	return y + math.ceil(n / cols) * (tall + GAP.side)
end

-- The riders' rows (UI.Driver.Rows paints them) lie on one card, touching, a hair line between two.
local function layCard(v, rows, n, top, height)
	local card = v.qcards.glass
	if n == 0 then
		if card then setShown(card, false) end
		return
	end
	if not card then
		card = CreateFrame("Frame", nil, v.scroll.content)
		local s = T.Surface(card, "plain")
		card.lines, card.surface, card.bg, card.edge = {}, s, s.fill, s.edge
		for _, old in ipairs(v.qcards) do old:Hide() end -- (the one UI.Driver.Build still makes)
		v.qcards.glass, v.qcards[1] = card, card
		card:SetFrameLevel(math.max(0, rows[1]:GetFrameLevel() - 1)) -- under the rows: they take the mouse
	end
	setShown(card, true)
	T.PlaceOnce(card, "TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -top)
	if card.laid ~= height then
		card.laid = height
		card:SetSize(SLOT_W, height)
	end
	if card.n == n then return end
	card.n = n
	for i = 2, n do
		local line = card.lines[i - 1]
		if not line then
			line = T.Line(card, "hair", nil, "ARTWORK")
			line:SetPoint("TOPLEFT", rows[i], "TOPLEFT", 12, 0)
			line:SetPoint("TOPRIGHT", rows[i], "TOPRIGHT", -12, 0)
			card.lines[i - 1] = line
		end
		setShown(line, true)
	end
	rest(card.lines, n - 1)
end

---------------------------------------------------------------------------
-- The side pane of the unfolded page: today's takings with the driver's own title, the crew, the places and the best hours
---------------------------------------------------------------------------
local sides = {} -- page -> the side pane's parts (made by the page's build)
local SIDE_PAD, SIDE_W = 10, 324

-- the pane the other driver pages draw into (Earnings, Customers, Messages, Raid): 324 wide at x 10 of a scrolling content
local function sidePane(holder)
	local p = { holder = holder, rows = {}, chips = {}, fchips = {} }
	p.divider = T.Line(holder, "line", 0.8)
	p.divider:SetWidth(1)
	p.divider:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -6)
	p.divider:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, 6)
	p.scroll = T.Scroll(holder)
	p.scroll:SetPoint("TOPLEFT", holder, "TOPLEFT", 8, -2)
	p.scroll:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -8, 2)
	p.w = SIDE_W
	p.content = p.scroll.content
	return p
end

-- a quiet line of the takings card with a tooltip of its own
local function takingLine(c)
	local f = fact(c.body)
	f.item = { tone = "quiet" }
	return c:Add(f)
end
local TODAY = { { "avg", "clock" }, { "record", "check" }, { "helped", "heart" } }
local TAKINGS, RANK = { "head", "gold", "tip", "tipTitle" }, { "name", "line", "share", "top", "rung", "founder", "vig", "tip", "tipTitle" }
local function buildSide(holder)
	if sides.console then return end
	local p = { holder = holder, chips = {}, parts = {} }
	local c = W.Mod("UI.Rider.Trips").Scrolling(holder, { scroll = true, pad = "pad.page", gap = "gap.big" })
	p.column, p.scroll, p.content = c, c.scroll, c.body
	p.today = T.Card(c.body, SIDE_W, 64, { kind = "raised" })
	local tc = T.Column(p.today, { gap = "gap.small", pad = 16 })
	p.today.head = tc:Add(T.Text(tc.body, "sub", "quiet", "LEFT", "medium"))
	p.today.gold = tc:Add(T.Text(tc.body, "hero", "fare", "LEFT", "bold"))
	local under, uc = stack(tc.body, nil, "gap.small")
	p.today.under = tc:Add(under, { gap = "gap.usual" })
	for _, l in ipairs(TODAY) do
		local f = takingLine(uc)
		f.item.icon, p.today[l[1] .. "Hit"], p.today[l[1]] = l[2], f, f.text
	end
	c:Add(p.today)
	-- the driver's own title: its emblem, its name, the summons so far and the way to the next one
	p.rank = T.Card(c.body, SIDE_W, 64, { kind = "plain" })
	local rc = T.Column(p.rank, { gap = "gap.usual" })
	p.rank.emblemRoom = CreateFrame("Frame", nil, rc.body)
	p.rank.emblemRoom:SetSize(40, 40)
	local w = CreateFrame("Frame", nil, rc.body)
	w:SetSize(100, 1)
	local wc = T.Column(w, { pad = 0, gap = 2 })
	p.rank.text = wc:Add(T.Text(wc.body, "body", "white", "LEFT", "bold"))
	p.rank.sub = wc:Add(T.Text(wc.body, "sub", "quiet", "LEFT", "regular"))
	rc:Row({ p.rank.emblemRoom, w }, { fill = w, gap = "gap.big" })
	p.rank.bar = T.Bar(rc.body, SIDE_W - 24, 6, "accent")
	rc:Add(p.rank.bar)
	p.rank:Hide()
	c:Add(p.rank)
	p.crewAt = CreateFrame("Frame", nil, c.body)
	p.crewAt:SetSize(SIDE_W, 1)
	c:Add(p.crewAt)
	p.top = T.Text(c.body, "sub", "quiet", "LEFT", "regular")
	c:Add(p.top)
	sides.console = p
end

-- the title's emblem alone (the founder's crest on the founder's own character). It turns on Full only.
local function paintEmblem(card, d)
	local fx = W.FX
	if not (fx and fx.Flipbook and fx.TitleForRung) then return end
	local id = fx.TitleForRung(d.rung, d.founder)
	local book = id and "title_" .. id or nil
	if book and d.vig and fx.Has and fx.Has(book .. "_gold") then book = book .. "_gold" end
	if book and not card.emblem then
		local ok, emblem = pcall(fx.Flipbook, card.emblemRoom, book, 40)
		if ok and emblem then
			emblem:SetPoint("CENTER", card.emblemRoom, "CENTER", 0, 0)
			card.emblem = emblem
		end
	elseif book and card.emblemId ~= book then
		card.emblem:SetBook(book)
	end
	card.emblemId = book
	setShown(card.emblemRoom, book ~= nil)
	if card.emblem then setShown(card.emblem, book ~= nil) end
end

local function paintToday(p, d)
	local f = p.today
	setShown(f, d ~= nil)
	if not d then return end
	if T.Changed(f, d, TAKINGS) then
		words(f.head, d.head)
		words(f.gold, d.gold, "fare")
		tips(f, d.tipTitle, d.tip)
	end
	setShown(f.under, (d.avg or d.record or d.helped) ~= nil)
	for _, l in ipairs(TODAY) do
		local line, item = f[l[1] .. "Hit"], f[l[1] .. "Hit"].item
		item.text, item.tip, item.tipTitle = d[l[1]], d[l[1] .. "Tip"], d[l[1] .. "Title"]
		paintFact(line, item.text and item or nil)
	end
end
local function paintRank(p, d)
	local f = p.rank
	setShown(f, d ~= nil)
	if not d or not T.Changed(f, d, RANK) then return end
	words(f.text, d.name, d.top and "fare" or "white")
	words(f.sub, (d.line:gsub(" · ", "\n"))) -- (the way to the next title on a line of its own, never parted in the middle of its name)
	f.bar:SetColor(d.top and "gold" or "accent")
	f.bar:SetValue(d.share)
	tips(f, d.tipTitle, d.tip)
	paintEmblem(f, d)
end

---------------------------------------------------------------------------
-- Another addon drives: what it was asked, read only
---------------------------------------------------------------------------
local HEAD_Y, HEAD_W = 54, SLOT_W - 34 -- (under the window's own buttons: the title has the whole line)
local function paintProvider(v, d)
	words(v.title, d.title)
	words(v.sub, d.sub)
	if not v.fonts then
		v.fonts = true
		T.SetFont(v.sub, "sub", "regular")
		T.SetFont(v.head, "heading", "bold")
		T.SetFont(v.title, "title", "bold")
		local _, glyph = v.title:GetPoint(1) -- (UI.Driver.Build stands the title beside its picture)
		if glyph and glyph ~= v then
			glyph:ClearAllPoints()
			glyph:SetPoint("TOPLEFT", v, "TOPLEFT", PAD, -HEAD_Y)
		end
		v.title:ClearAllPoints()
		v.title:SetPoint("TOPLEFT", v, "TOPLEFT", PAD + 34, -HEAD_Y)
	end
	local y = HEAD_Y + T.FitPart(v.title, HEAD_W) + 6
	T.PlaceOnce(v.sub, "TOPLEFT", v, "TOPLEFT", PAD, -y)
	return y + T.FitPart(v.sub, SLOT_W) + GAP.card + GAP.above
end
local function paintRequests(v, d, top)
	T.PlaceOnce(v.head, "TOPLEFT", v, "TOPLEFT", PAD, -top)
	top = top + GAP.head
	-- (only as many as fit: the rest stay out of the list, never below the window)
	local room, n = N(v:GetHeight()) or 0, 0
	for i, it in ipairs(d.rows) do
		local row = v.cards[i]
		if not row then
			row = itemRow(v, { "price" })
			row.name, row.info = row.title, row.sub
			v.cards[i] = row
		end
		if paintRow(row, it) or not row.tall then row.tall = T.FitPart(row, SLOT_W) end
		if i > 1 and room > 0 and top + row.tall > room then break end
		T.PlaceOnce(row, "TOPLEFT", v, "TOPLEFT", PAD, -top)
		n, top = i, top + row.tall + GAP.side
	end
	rest(v.cards, n)
	-- nobody asked yet: the portal, shut and still, over the words
	if n == 0 and not v.portal and W.FX and W.FX.Portal then
		v.portal = W.FX.Portal(v, PORTAL, { ring = true })
		if v.portal then
			v.portal:Stop()
			v.portal:Set({ open = 0 })
		end
	end
	if v.portal then
		-- (long words under the old addon's card: the air over the portal gives way, then the portal itself; the words never lie under
		-- the window's edge)
		local over = n == 0 and room > 0 and top + 16 + PORTAL + 12 + T.FitPart(v.empty, SLOT_W) + 2 - room or 0
		local air = 16 - math.max(0, over)
		local shown = n == 0 and air >= 4
		setShown(v.portal, shown)
		if shown then
			T.PlaceOnce(v.portal, "TOP", v, "TOP", 0, -(top + air))
			top = top + air + PORTAL
		end
	end
	T.PlaceOnce(v.empty, "TOP", v, "TOP", 0, -(top + 12))
	setShown(v.empty, n == 0)
end
-- [end]

---------------------------------------------------------------------------
-- The page, top to bottom. The parts of other files (UI.Driver.Build, Reach, Demand, Rows, Raid) take the page's running y and
-- give it back; so do the parts above. Nothing here is protected and nothing lies over the big button: all of it stands in v.scroll.
---------------------------------------------------------------------------

D.SidePane = sidePane

-- the data of one view, its table kept with the page (or the side pane) it is drawn on
local ARG = {}
local function look(v, view, t)
	local kept = v.kept or {}
	v.kept = kept
	ARG.view, ARG.at = view, t
	kept[view] = kept[view] or {}
	return Mod.Data(ARG, kept[view])
end
-- (headed: it begins with a heading)
local function part(v, name, y, t, headed)
	local f = show(v, name, look(v, name, t))
	return put(v, f, f and headed and air(y) or y)
end

-- raiders and others hand over the engine's own members: they are read into rows here
local function membersOf(pool, list, turn, wide)
	local items = pool.items or {}
	pool.items = items
	for i, m in ipairs(list) do Mod.Member(m, turn, UI.ItemAt(items, i, m.key or S(m.name)), wide) end
	return UI.CutAfter(items, #list)
end
-- crew members two to a line, over the page's width (the raid page's summoners too)
local function layChips(pool, parent, list, y, turn)
	return layMembers(pool, parent, membersOf(pool, list, turn), y, PAD, SLOT_W, 2) + 2
end
-- one to a line, with this shift's casts and clicks (a side pane)
D.SideChip = memberRow
function D.PaintSideChip(b, m, turn)
	b.own = Mod.Member(m, turn, b.own, true)
	paintMember(b, b.own)
end
function D.LaySideChips(pool, parent, list, y, turn)
	return layMembers(pool, parent, membersOf(pool, list, turn, true), y, SIDE_PAD, SIDE_W, 1)
end

-- (2.9.0) GLOW UP: the chip at the top of the page (UI.Driver.Mini builds and paints it). UI.Driver.Console chains it onto
-- D.DrawReach because the page already calls that hook with its running y; an older file list without Reach.lua still draws it.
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
	v.glowChip:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	v.glowChip:Show()
	return y + (N(h) or 22) + 8
end

-- (arcane fx) the hourglass of stars after the count, while a rider waits for their summon
local function drawGlass(v, queued, room, below)
	if queued and not v.qglass and W.FX and W.FX.Flipbook then
		local ok, glass = pcall(W.FX.Flipbook, v.scroll.content, "hourglass", 22)
		if ok and glass then v.qglass = glass end
	end
	if not v.qglass then return end
	local x = math.min(190, math.ceil(N(Try(v.qcount, "GetStringWidth")) or 0) + 6)
	local fits = queued and (not v.replyChip or not v.replyChip:IsShown() or below > 0 or x + 22 <= room)
	if fits then StateMod.placeAt(v.qglass, "LEFT", v.qcount, x, 0) end
	setShown(v.qglass, fits and not D.SheetOpen())
end

local hosting = {} -- (scratch) the riders the page lists
local function drawRows(v, d, y, t)
	local c, list = v.scroll.content, Mod.Riders(d.filter, hosting)
	-- (decisions I, FAB-10) a row for every listed rider, made on demand; "+N more" stays for a row that cannot be made
	local n, made = #list, false
	for i = #v.rows + 1, n do
		local ok, row = pcall(D.Row, c, SLOT_W)
		if not ok or not row then n = i - 1 break end
		row:SetHeight(QROW_H)
		v.rows[i], made = row, true
	end
	if made then W.After(0.05, function() D.Refresh(true) end) end
	local top = y
	for i, r in ipairs(v.rows) do
		if i <= n then
			D.FlatRow(r) -- (the card is the rows' fill)
			r.paintH = nil
			D.PaintRow(r, list[i], t)
			if r.placedY ~= y or r.placedPad ~= PAD or r.placedC ~= c then
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
				r.placedY, r.placedPad, r.placedC = y, PAD, c
			end
			y = y + (r.paintH or N(r:GetHeight()) or QROW_H)
		else
			if r:IsShown() then r:Hide() end
			r.c, r.rowSig, r.placedY = nil, nil, nil
		end
	end
	layCard(v, v.rows, n, top, y - top)
	if n > 0 then y = y + GAP.card end
	-- (written every time: UI.Driver.Raid shows, hides and places the same label)
	setShown(v.more, #list > n)
	if #list > n then
		v.more:ClearAllPoints()
		v.more:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		words(v.more, W.Lf("+%d more", #list - n))
		y = y + 20
	end
	return y
end

local function drawQueue(v, y, t)
	local c = v.scroll.content
	y = air(y)
	ARG.filter = v.stationFilter
	local d = look(v, "riders", t)
	ARG.filter = nil
	v.stationFilter, D.multiStation = d.filter, #d.places > 0
	if not v.headed then
		v.headed = true
		T.SetFont(v.qhead, "heading", "bold")
		T.SetFont(v.qcount, "sub", "regular")
		T.SetFont(v.coach, "sub", "regular")
		for _, old in ipairs({ v.crewHead, v.shards }) do old:Hide() end -- (Build still makes them; never placed, they kept the list reading its rows)
	end
	words(v.qhead, d.title, "white")
	words(v.qcount, d.count, "quiet")
	StateMod.placeAt(v.qhead, "TOPLEFT", c, PAD, -y)
	local room, below = 200, 0
	if D.PlaceReplyChip then room, below = D.PlaceReplyChip(v, c, y, PAD, SLOT_W) end
	if (below or 0) > 0 then -- (under the heading, which is a size larger than that function reckons with)
		T.PlaceOnce(v.replyChip, "TOPLEFT", c, "TOPLEFT", PAD, -(y + GAP.head - 2))
		below = below + 4
	elseif v.replyChip and v.replyChip:IsShown() then -- (beside it: at the middle of its letters)
		T.PlaceOnce(v.replyChip, "RIGHT", c, "TOPRIGHT", -PAD, -(y + (N(v.qhead:GetHeight()) or T.TextHeight(v.qhead, 1)) / 2))
	end
	T.Fit(v.qcount)
	drawGlass(v, d.queued, room, below or 0)
	y = y + GAP.head + (below or 0)
	y = put(v, show(v, "filter", #d.places > 0 and d or nil), y)
	-- the one-time tip: hold a name for options
	words(v.coach, d.coach, "quiet")
	if d.coach then
		StateMod.placeAt(v.coach, "TOPLEFT", c, PAD, -y)
		y = y + T.FitPart(v.coach, SLOT_W) + GAP.side
		v.coachShown = (v.coachShown or 0) + 1
		if v.coachShown > 40 then W.db.holdTip = true end
	end
	y = drawRows(v, d, y, t)
	if d.n > 0 or not d.empty then D.StayLine(d.n > 0, t) end
	local empty = show(v, "empty", d.empty)
	if v.closeTip and not d.stay then v.closeTip:Hide() end
	if d.stay then return other(y, BuildMod.drawStayCard(v, y, d.stay, d.stayTip), 14) end
	if v.stayCard then v.stayCard:Hide() end
	return put(v, empty, y)
end

local function drawCrew(v, y, t)
	local d = look(v, "crew", t)
	local own = show(v, "crew", d)
	if d then
		y = air(y)
		y = math.max(y + GAP.head, put(v, own, y, GAP.side)) -- (its heading may take two lines)
		v.crewTurns, v.crewHead, v.shards = own.turns, own.head, own.team
		return layMembers(v.chips, v.scroll.content, d.rows, y, PAD, SLOT_W, 2) + GAP.card - GAP.side
	end
	rest(v.chips, 0)
	return y
end

-- the rows of "Your business" (UI.Driver.Build builds them), at the end of the page
local LINKS = { "places", "crew", "messages", "blocked", "earnings", "customers" }
local function drawBusiness(v, y, places)
	ARG.places = places
	local d = look(v, "business")
	ARG.places = nil
	local links, key = v.links, ""
	links.blocked.count = d.count
	if links.blocked.label == nil or links.blocked.saidNow ~= d.blockedText then
		links.blocked.saidNow = d.blockedText
		links.blocked:SetLabel(d.blockedText)
	end
	for _, name in ipairs(LINKS) do key = key .. (d[name] and "1" or "0") end
	if v.linksFor ~= key then
		v.linksFor = key
		-- (a row that comes or goes lays the whole card out: once for all of them)
		local g = v.business
		local lay = g.Layout
		g.Layout = function(self) return self.height or 0 end
		for _, name in ipairs(LINKS) do if links[name] then links[name]:SetShown(d[name]) end end
		g.Layout = lay
		g:Layout()
	end
	local p = links.places
	if d.places and p and p.SetValue then
		if p.valueText ~= d.placesText then
			p.valueText = d.placesText
			p:SetValue(d.placesText)
		end
		if p.value and p.valueTone ~= d.placesTone then
			p.valueTone = d.placesTone
			p.value:SetTextColor(T.RGB(d.placesTone))
		end
	end
	if not v.businessLook then
		v.businessLook = true
		local g = v.business -- (glass, as the riders' card, in the place of the see-through one)
		if g.edge then g.edge:SetShown(false) end
		g.bg:SetShown(false)
		g.surface = T.Surface(g, "plain")
		g.bg, g.edge = g.surface.fill, g.surface.edge
		local pin = links.places and links.places.icon
		if pin then pin:SetSize(26, 26) end -- (the pin fills half of its picture: as large as the others now)
		T.SetFont(v.businessHead, "heading", "bold")
		words(v.businessHead, W.L["Your business"], "white")
		v.businessHead:ClearAllPoints()
		v.businessHead:SetPoint("TOPLEFT", g, "TOPLEFT", 0, GAP.head)
	end
	y = air(y) + GAP.head
	StateMod.placeAt(v.business, "TOPLEFT", v.scroll.content, PAD, -y)
	return y + (N(v.business.height) or 0)
end

-- raid summons run: the parts of the normal page are put away (asleep: a hidden portal draws nothing)
local function hideSell(v)
	for _, f in ipairs({ v.qhead, v.qcount, v.coach, v.stayCard or v.qhead, v.closeTip or v.qhead, v.replyChip or v.qhead, v.qglass or v.qhead,
		v.pioneerRace or v.qhead, v.wanted or v.qhead }) do setShown(f, false) end
	for _, name in ipairs({ "filter", "empty", "crew", "hour" }) do show(v, name, nil) end
	layCard(v, v.rows, 0)
	rest(v.chips, 0)
	if v.goalBar then v.goalBar:SetShown(false) end
	if DemandMod.hideLine then DemandMod.hideLine(v) end
	if DemandMod.hideBusy then DemandMod.hideBusy(v) end
	if D.HidePlacesPill then D.HidePlacesPill(v) end
	D.multiStation = false
end

-- whom a card's rows are about, in one text
local WHOM = {}
local function about(card)
	local n = 0
	for _, row in ipairs(card and card.rows or {}) do
		if row.key and (row.IsShown == nil or row:IsShown()) then
			n = n + 1
			WHOM[n] = row.key .. (row.kind or "")
		end
	end
	return table.concat(WHOM, " ", 1, n)
end
-- One gold button on the page: Open while it can be clicked, else the first question from the top. The other ones wait in the quiet colour.
local function gold(b, taken)
	if not (b and b:IsVisible()) then return taken end
	local style = taken and "dark" or "primary"
	if b.style ~= style then b:SetStyle(style) end
	return taken or not b.inactive
end
local function oneGold(v)
	local o, own = v.open, v.parts or {}
	local taken = o ~= nil and o:IsVisible() and o.style == "primary" and not o.inactive
	taken = gold(own.ask and own.ask.yes, taken)
	taken = gold(v.tenMore and v.tenMore.again, taken)
	local first = own.ready and own.ready.lines[1]
	taken = gold(first and first.pills[1], taken)
	taken = gold(own.setupcard and own.setupcard.yes, taken)
	taken = gold(own.raidcard and own.raidcard.yes, taken)
	taken = gold(own.hour and own.hour.yes, taken)
	gold(v.pioneerRace and v.pioneerRace.claim, taken)
end

local function drawConsole(v)
	local t = now()
	ConsoleMod.drawSlot(v)
	drawStatus(v) -- (after the big button's place: what stands there is not said twice)
	ConsoleMod.drawControls(v)
	local raid = RaidMode()
	local y = part(v, "ask", TOP, t)
	begins(v, "ask", TOP, v.crewAsk and v.crewAsk:IsShown() and v.crewAsk.key or "", true)
	y = part(v, "channel", y, t)
	y = other(y, D.DrawReach and D.DrawReach(v, y) or y, 8) -- (UI.Driver.Reach, "Can riders see you?"; nothing after a /reload with the old file list)
	y = BuildMod.drawOpenHeader(v, y) -- (a line of words in a taller frame: it has air of its own)
	y = part(v, "asked", y, t)
	y = part(v, "chosen", y, t)
	y = other(y, BuildMod.drawTenMore(v, y, t), 8)
	y = part(v, "finder", y, t)
	y = part(v, "ready", y, t)
	y = part(v, "setupcard", y, t)
	y = part(v, "setuprow", y, t)
	for _, name in ipairs({ "owing", "left" }) do
		local from = y
		y = part(v, name, y, t, true)
		begins(v, name, from, about(v.parts[name]))
	end
	begins(v, "warned", y, about({ rows = v.warned and v.warned.list }))
	y = other(y, ConsoleMod.drawScrollBanners(v, y), 10)
	local places = false
	if raid then
		hideSell(v)
		ARG.calm = false
		y = part(v, "facts", y, t)
		y = part(v, "raidcard", y, t)
		begins(v, "raid", y, "", true)
		y = RaidMod.drawRaid(v, y, t)
	else
		RaidMod.hideRaid(v)
		places = DemandMod.IsEligible ~= nil and DemandMod.IsEligible() == true
		-- (the praise waits while a card asks something: the two cards under it are drawn first, then stood in their place)
		local raidCard, hour = show(v, "raidcard", look(v, "raidcard", t)), show(v, "hour", look(v, "hour", t))
		ARG.calm = not D.ConsoleHasCard(v, t)
		y = part(v, "facts", y, t)
		y = other(y, BuildMod.drawGoalBar(v, y), 6)
		y = put(v, hour, put(v, raidCard, y))
		-- (2.3; r18) unfolded, the riders stay here under the buttons; the crew, the takings, the places and the best hours are in
		-- the side pane
		local wide = D.Wide("console")
		if wide or not adv() then
			if DemandMod.hideLine then DemandMod.hideLine(v) end
		elseif DemandMod.drawLine then
			y = other(y, DemandMod.drawLine(v, y), 10)
		end
		if counted() then -- ("asked" says the rest)
			if DemandMod.hideBusy then DemandMod.hideBusy(v) end
		elseif DemandMod.drawBusy then y = other(y, DemandMod.drawBusy(v, y), 8) end
		begins(v, "riders", y, "", v.rows[1] ~= nil and v.rows[1]:IsShown())
		y = drawQueue(v, y, t)
		if wide then
			if D.HidePlacesPill then D.HidePlacesPill(v) end
			show(v, "crew", nil)
			rest(v.chips, 0)
			if D.DrawConsoleSide then call(D.DrawConsoleSide, v, t) end
		else
			if v.wanted then v.wanted:Hide() end
			if D.DrawPlacesPill then y = other(y, D.DrawPlacesPill(v, y, places), 10) end
			y = drawCrew(v, y, t)
		end
		y = other(y, BuildMod.drawPioneerRace(v, y), 8)
	end
	y = drawBusiness(v, y, places)
	v.scroll:SetContentHeight(y + GAP.foot)
	oneGold(v)
	-- (look 2.6, whole rows) the page ends on a whole row and rests at the top of one
	v.scroll:Snap()
	settle(v, t) -- (a click took something away a moment ago, or something came by itself)
end

-- the side pane while the page is unfolded: the riders are on the left, once
function D.DrawConsoleSide(v, t)
	local p = sides.console
	if not p then return end
	local c = p.column
	paintToday(p, look(p, "today", t))
	paintRank(p, look(p, "rank", t))
	ARG.wide = true
	local d = look(p, "crew", t)
	ARG.wide = nil
	setShown(p.crewAt, d ~= nil)
	if d then
		local head = show(p, "crew", d, p.crewAt, SIDE_W)
		p.crewHead, p.shards = head.head, head.team
		StateMod.placeAt(head, "TOPLEFT", p.crewAt, 0, 0)
		local tall = layMembers(p.chips, p.crewAt, d.rows, head:GetHeight() + 8, 0, SIDE_W, 1) - GAP.side
		if p.crewTall ~= tall then
			p.crewTall = tall
			p.crewAt:SetHeight(tall)
		end
	end
	-- the places riders ask for (UI.Driver.Demand's card) and the best hours (UI.Driver.Earnings'), made when they are first wanted
	local list = DemandMod.PlaceList and DemandMod.PlaceList() or {}
	if #list > 0 and D.DemandCard and not p.wanted then
		p.wanted = D.DemandCard(c.body, SIDE_W)
		v.wanted = p.wanted
	end
	if p.wanted then setShown(p.wanted, #list > 0 and p.wanted:Update() > 0) end
	local best = look(p, "best", t)
	if best and D.BuildHeatmap and not p.heat then p.heat = D.BuildHeatmap(c.body, SIDE_W) end
	local some = false
	if p.heat then
		setShown(p.heat, best ~= nil)
		some = best ~= nil and D.PaintHeatmap(p.heat, 7, "me") == true
	end
	words(p.top, best and (best.text or some and best.less) or nil)
	if p.joined ~= (p.wanted and 1 or 0) + (p.heat and 2 or 0) then
		p.joined = (p.wanted and 1 or 0) + (p.heat and 2 or 0)
		c:Clear()
		for _, f in ipairs({ p.today, p.rank, p.crewAt, p.wanted or false, p.heat or false, p.top }) do if f then c:Add(f) end end
		p.softFor = nil
	end
	if p.softFor ~= #p.chips then -- (each row goes soft at the edge by itself)
		p.softFor, c.soft = #p.chips, { p.today, p.rank }
		for _, list in ipairs({ { p.parts.crew }, p.chips, { p.wanted }, { p.heat }, { p.top } }) do for _, f in ipairs(list) do c.soft[#c.soft + 1] = f end end
	end
	c:Layout()
	c:Soften()
end

local function drawProvider(v)
	local d = look(v, "provider")
	local top = paintProvider(v, d)
	-- the retire card (the old addon, once its data is copied in): UI.Driver.Console
	local retire = D.retire
	if not retire and type(D.screens.retire) == "function" then
		local ok, card = pcall(D.screens.retire, v)
		if ok and type(card) == "table" then retire, D.retire = card, card end
	end
	if retire and type(retire.update) == "function" and call(retire.update) == true then
		T.PlaceOnce(retire, "TOPLEFT", v, "TOPLEFT", PAD, -top)
		top = top + (N(retire:GetHeight()) or 150) + 14
	end
	paintRequests(v, d, top)
end

W.Listen("SETTINGS", function(key)
	if (key == "advanced" or key == "groupFinder") and type(D.Refresh) == "function" then D.Refresh(true)
	elseif (key == "drive.autoReply" or key == "drive.autoInvite" or key == "drive.watchPublic" or key == "drive.whisperMode" or key == "drive.goal") and type(D.RefreshNow) == "function" then D.RefreshNow() end
end)
-- (Group Finder, B1) the driver's listing changed (a post, a removal, a search)
W.Listen("GROUPFINDER", function() if type(D.Refresh) == "function" then D.Refresh(true) end end)

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.buildConsoleSide = buildSide
function Mod.side() return sides.console end
Mod.drawConsole = drawConsole
Mod.drawProvider = drawProvider
Mod.layChips = layChips
Mod.adv = adv
