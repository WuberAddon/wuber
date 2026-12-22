-- Module: UI.Driver.State
-- Purpose: Drive tab kit and state: layout constants, helpers (D.kit), engine read-outs, D.Role/Mode,
--   going online and pausing (D.SetOnline, D.SetPaused), advert hooks for the secure overlays
--   (D.AdvertPlan/Target/Clicked/Why, D.PaintAdvert).
-- API: W.Drive, W.Driver, D.screens, D.kit, D.FOLD, D.wide, D.Wide, D.CrewCount, D.Fix, D.Today,
--   D.Stations, D.StationReady, D.PayeeName, D.Role, D.Mode, D.OPEN_WHY, D.ShiftEnded, D.SetOnline,
--   (D.SetOnline(false) asks "N riders are still with you. Close anyway?" when riders are listed),
--   D.CanPause, D.SetPaused, D.AdvertPlan, D.AdvertWhy, D.AdvertTarget, D.AdvertClicked, D.PaintAdvert,
--   D.CrewShards, D.ShiftMinutes, D.SetShiftMinutes, D.CycleShiftMinutes, D.ShiftTimerText, D.CheckShiftTimer,
--   D.RidersHelpedText, D.ShowWuberHourCard, D.CanShowWuberHourPop, D.WuberHourPopBlock, D.WuberHourPopCard, D.WuberHourPopShown, D.ShowWuberHourPop, D.HideWuberHourPop, D.CheckWuberHourPop
-- Internals: CARD_GAP, Char, Crew, Dest, FOOT_H, HERO_H, IsOpen, IsPaused, IsWarlock, List, MAX_ROWS, N, PAD,
--   PILL_H, Price, LivePrice, Provider, QROW_GAP, QROW_H, Queue, ROW_GAP, ROW_GAP_V, ROW_H, ROW_IN, RaidMode, RidersHere, S, SLOT_H, SLOT_W,
--   STRIP_H, TOP_FIXED, advertOn, call, dr, inCombat, money, now, safeScript, setShown, short, toast; the console's redraw counter
--   (drawEpoch, ensureDrawHooks) and its unchanged-write helpers (shownAt, paintAt, wordsAt, placeAt, showAt, vertexAt, textColourAt)
-- Uses: (none)
-- Later: UI.Kit (UI.MayOpen, UI.OtherCardUp, UI.ToastShowing, UI.InCinematic, rideActive), UI.WhatsNew (PlaceBeside)
-- Events: listens On PLAYER_REGEN_DISABLED, PLAYER_REGEN_ENABLED, PLAYER_CONTROL_LOST, ZONE_CHANGED_NEW_AREA, PLAYER_ENTERING_WORLD,
--   Listen DRIVE_MODE (2.3: fires PAGE), SETTINGS, DRIVE_LOG, DRIVE, RIDE, MAYOPEN_CLOSED, DRIVE_EARNINGS_RESET; fires SETTINGS, PAGE; the built tab `ui` (old line 52) is owned by UI.Driver.Console;
--   read here as D.ui
-- Standalone: no
-- Test: tests/ui/driver/state_test.lua
-- From: Driver.lua 1-437 (Wuber 2.2.1)
--
-- Wuber: the Drive tab, the driver console (2.0). The engine (W.Drive, Drive_*.lua) does the
-- work: it invites, whispers, summons, reads trades and thanks. This tab only shows it and
-- gives the driver a few clear controls, phone style:
--
--   status line        Open / Paused / Closed / In combat, "50s to Undercity" (tap: the price
--                      and place sheet), today's rides and gold
--   the big button     WuberDriveButton (Drive_Button.lua) docks over the slot here; its title
--                      always says what its next click does. A Skip pill sits beside it.
--   control row        Open / Close (the secure WuberGoButton lies over it when going online
--                      also posts the advert), Pause / Resume, Advertise (WuberAdvertButton)
--   Ready to drive     only while something needs fixing, each with one fix pill
--   the queue          rows of riders (click, ctrl, right, shift-right, hold or "..." menu)
--   the crew strip     one chip per crew member in the group
--   Your business      at the end of the scrolling page: Crew · Messages · Blocked (N) · Earnings · Customers
--
-- The other screens (wizard, crew, messages, blocked, earnings, the sheets, the row menu, the
-- mini console and the retire card) are UI_Drive.lua's; they register in D.screens.
-- Reads DR.* only from events, timers and clicks, always nil-guarded: any engine file may be
-- a stub. Nothing here is secure; nothing here scales text.
--
-- W.Driver.Build(parent), .Refresh(), .Toggle(), .SetOnline(on), and the advert hooks UI.lua's
-- secure overlays call: .AdvertPlan(), .AdvertTarget(which), .AdvertClicked(which, plan),
-- .AdvertWhy(why, wait), .PaintAdvert(v, online).

local _, W = ...
local Mod = W.Module("UI.Driver.State", {})
local T = W.Theme
local A = T.Animate
local Try = T.Try

W.Drive = W.Drive or {}
local DR = W.Drive

local D = W.Driver or {}
W.Driver = D
D.screens = D.screens or {}  -- UI_Drive.lua: name -> builder(parent) -> { frame, update, enter }
D.kit = D.kit or {}
-- (2.3) the driver pages that unfold: page -> { build = fn(holder), layout = fn(unfolded,
-- holder) }, filled by UI.Driver.Console (console), Raid (raid), Earnings (earnings) and Messages
-- (messages); UI.Driver.Console registers them with UI.Fold when the Drive tab is built
D.FOLD = D.FOLD or {}
D.wide = D.wide or {} -- page -> true while its layout is the unfolded one

local PAD = 10
-- (round 7, the author's pick "06 v2") one status strip, the hero card (the big button docks over its slot), three
-- quiet pills, calm one-line queue rows
local SLOT_W = 340
local STRIP_H = 34
-- (2.9.1, compact) the maintainer: "the big button area and the buttons underneath it take up far too much vertical
-- space". One card holds both: the big button's slot at its top (104: the docked button's two-line title and three
-- lines of words in the long languages and Chinese, clear of the row), then Open / Pause / Advertise as the card's bottom
-- row (34 tall, 6 apart, ROW_IN inside the card's sides). The card's old top band is gone: the Part-time clock and Skip are on the
-- status line above it (Build.lua). Was a 146 card (a 34 band, a 112 slot) and a 40 row 12 under it: 198, now 148.
-- The big button and the secure Go / Advert overlays take the size and place of the frame they lie over when they are
-- placed (out of a fight), as before.
local SLOT_H = 72 -- (2.9.5) slimmer again on the owner's repeated ask: one-line title, up to two lines of words
local PILL_H = 34 -- (34: a pill's word may still take two lines, Build.lua rowFits)
local ROW_IN = 6 -- the row's inset from the card's sides and bottom; 4 between the slot and the row
local HERO_H = SLOT_H + 4 + PILL_H + ROW_IN
local CARD_GAP, ROW_GAP_V = 6, 8 -- strip to card; the card to the page under it
local ROW_H, ROW_GAP = 44, 6 -- the mini console's rows
local QROW_H, QROW_GAP = 52, 8 -- the console's
local MAX_ROWS = 8
local TOP_FIXED = STRIP_H + CARD_GAP + HERO_H + ROW_GAP_V -- the strip and the hero card (its row inside it)
local FOOT_H = 42 -- the console has no footer bar any more (its list is at the page's end); the name stays exported


---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

local function S(v) return W.Str(v) end
local function N(v) return W.Num(v) end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c, d = pcall(fn, ...)
	if not ok then
		W.Error("drive ui", a)
		return nil
	end
	return a, b, c, d
end

-- DR[name](...) if the engine has it (any Drive file may still be a stub)
local function dr(name, ...) return call(DR[name], ...) end

local function now() return N(call(GetTime)) or 0 end
local function nowWall() return N(call(time)) or 0 end
local function inCombat() return call(W.InCombat) == true end
local function setShown(f, on) if on then f:Show() else f:Hide() end end
local function money(c) return W.Money(N(c) or 0) end
-- (2.7.1) every name drawn goes through W.ShowName ("Streaming: hide names"): a customer is a rider, a crew member a driver
local function short(n) return W.ShowName(S(n) or "?", "rider") end
local function crewName(n) return W.ShowName(S(n) or "?", "driver", "full") end -- crew characters often share a first name
local function safeScript(frame, script, fn)
	frame:SetScript(script, function(...)
		local ok, err = pcall(fn, ...)
		if not ok then W.Error("drive " .. script, err) end
	end)
end

local function toast(text, kind, onClick, direct, button)
	if W.UI and type(W.UI.Toast) == "function" then call(W.UI.Toast, text, kind, onClick, direct, button) end
end

local function Char()
	if not W.myKey or type(W.Char) ~= "function" then return nil end
	local ok, c = pcall(W.Char)
	if ok and type(c) == "table" then return c end
	return nil
end

local function IsWarlock()
	if type(W.IsWarlock) == "function" then return call(W.IsWarlock) == true end
	local ok, _, class = pcall(UnitClass, "player")
	return ok and S(class) == "WARLOCK"
end

-- an external provider's name (a third-party addon, or the old 1.x summoning addon), else nil
local function Provider()
	local p = W.provider
	if p == nil or p == false then return nil end
	if type(p) == "table" then return S(p.name) or W.L["another addon"] end
	return W.L["another addon"]
end

local function Price()
	local c = Char()
	local p = c and N(c.price)
	local floor = W.MIN_PRICE or 5000
	if not p or p < floor then return floor end
	return math.floor(p + 0.5)
end

-- Live fare shown on the Drive tab: caps at WUBER HOUR price while active, while Price() keeps the saved price for the editor.
local function LivePrice()
	if dr("WuberHourActive") == true then
		local eff = N(dr("EffectivePrice"))
		if eff and eff > 0 then return math.floor(eff + 0.5) end
	end
	return Price()
end

local function Dest()
	local d = S(dr("Dest"))
	if d and d ~= "" then return d end
	if type(W.DestHere) == "function" then
		local ok, name = pcall(W.DestHere)
		if ok then
			if type(name) == "table" then return S(name.name) or "here" end
			return S(name) or "here"
		end
	end
	return "here"
end

local function IsOpen() return dr("IsOpen") == true end
local function IsPaused() return dr("IsPaused") == true end
-- raid summon mode: free summons for your own raid; "sell" otherwise
local function RaidMode() return dr("Mode") == "raid" end

-- a list from the engine (nil or a stub: empty)
local function List(name, ...)
	local l = dr(name, ...)
	return type(l) == "table" and l or {}
end

-- the customers, as the engine sorts them
local function Queue()
	local list = dr("Sorted")
	if type(list) ~= "table" then return {} end
	return list
end

-- anything on the page about a rider: the queue, "Left after the summon", "Left before the summon", a scroll warning. Riders come
-- first: while there is, no line about something else takes a place above them.
local function RidersHere()
	if #Queue() > 0 or #List("LeftUnpaidList") > 0 or #List("LeftEarlyList") > 0 then return true end
	local abuse = W.Drive and W.Drive.scrollAbuse
	for _, a in pairs(type(abuse) == "table" and abuse or {}) do
		if type(a) == "table" and not a.dismissed then return true end
	end
	return false
end

local function Crew()
	local list = dr("Crew")
	if type(list) ~= "table" then return {} end
	return list
end

-- (round 13, I10) the crew header's count: the sum its chips show (Warlocks with Wuber and a known
-- count; DR.TeamShards counts every Warlock heard, here or not). nil when none is known.
function D.CrewShards(list)
	local total
	for _, m in ipairs(type(list) == "table" and list or {}) do
		local sh = type(m) == "table" and m.role == "lock" and m.app ~= false and N(m.shards) or nil
		if sh and sh >= 0 then total = (total or 0) + math.floor(sh) end
	end
	return total
end

-- the crew without me (DR.Crew() lists me first)
function D.CrewCount()
	local n = 0
	for _, m in ipairs(Crew()) do
		if type(m) == "table" and not m.me and m.key ~= W.myKey then n = n + 1 end
	end
	return n
end

-- a Readiness fix as { label, run } (named or listed)
function D.Fix(fix)
	if type(fix) ~= "table" then return nil end
	local label = S(fix.label) or S(fix[1])
	local run = fix.run or fix[2]
	if not label or type(run) ~= "function" then return nil end
	return { label = label, run = run, tip = S(fix.tip) }
end

-- seconds since local midnight -> the start of today (time()); nil if the clock can't say
local function TodayStart()
	local t = N(call(time))
	if not t then return nil end
	local ok, d = pcall(date, "*t", t)
	if not ok or type(d) ~= "table" then return t - (t % 86400) end
	return t - ((N(d.hour) or 0) * 3600 + (N(d.min) or 0) * 60 + (N(d.sec) or 0))
end

-- today's rides and gold (the log when Drive_Log has it, else this session's count)
function D.Today()
	local since = TodayStart()
	local tot = since and dr("LogTotals", since, "me")
	if type(tot) == "table" then return N(tot.rides) or 0, N(tot.copper) or 0 end
	local s = type(DR.session) == "table" and DR.session or {}
	return N(s.rides) or 0, N(s.copper) or 0
end

-- (2.3) is this page drawn unfolded now (its layout said so, and the window is wide)?
function D.Wide(page)
	if D.wide[page] ~= true then return false end
	local F = W.UI and W.UI.Fold
	return type(F) == "table" and type(F.IsUnfolded) == "function" and call(F.IsUnfolded) == true
end

-- (2.3) selling or raid summons: the console's page is "console" or "raid"
W.Listen("DRIVE_MODE", function() W.Fire("PAGE") end)

D.kit.call, D.kit.dr, D.kit.now, D.kit.money, D.kit.short, D.kit.toast = call, dr, now, money, short, toast
D.kit.Char, D.kit.IsWarlock, D.kit.Provider, D.kit.Price, D.kit.Dest = Char, IsWarlock, Provider, Price, Dest
D.kit.safeScript, D.kit.inCombat = safeScript, inCombat
D.kit.RaidMode, D.kit.List = RaidMode, List

-- (w4) A translated word wider than its pill: the label takes a smaller inset and the pill grows to maxW at most. On an English
-- client, or for a word that already fits, nothing moves (the English pill is exactly as it was).
function D.RoomyPill(p, maxW, inset)
	local loc = W.Locale
	local fs = type(p) == "table" and p.label
	if not (loc and loc.Active and loc.Active()) or not fs or not fs.wuberBase or T.poppins == false then return end
	local w, h = N(p:GetWidth()) or 0, N(p:GetHeight()) or 0
	local need = math.ceil(T.MeasureText(fs.wuberText or "", fs.wuberBase, fs.wuberWeight) * 1.06) + 1
	if need <= w - h then return end
	local nw = math.min(maxW or w, math.max(w, need + 2 * inset))
	if nw ~= w then p:SetWidth(nw) end
	fs:ClearAllPoints()
	fs:SetPoint("LEFT", p, "LEFT", inset, 0)
	fs:SetPoint("RIGHT", p, "RIGHT", -inset, 0)
	fs.wuberRoom = nw - 2 * inset
	T.Fit(fs)
end

-- The stations: places where a crew summoner stands. 2+ = several stations.
function D.Stations()
	local out = {}
	for _, st in ipairs(List("Stations")) do
		if type(st) == "table" and S(st.place) then out[#out + 1] = st end
	end
	return out
end

-- a station is ready with a summoner and two others there
function D.StationReady(st)
	if type(st) ~= "table" then return false end
	if st.ready ~= nil then return st.ready == true end
	local n1 = type(st.summoners) == "table" and #st.summoners or 0
	local n2 = type(st.helpers) == "table" and #st.helpers or 0
	return n1 >= 1 and n1 + n2 >= 3
end

-- the payee's short name for a rider when it isn't the one speaking, else nil
function D.PayeeName(c)
	if type(c) ~= "table" then return nil end
	local k = S(dr("Payee", c.name)) or S(c.payee)
	if not k or k == W.myKey then return nil end
	return crewName(S(dr("WhoIs", k)) or k)
end

---------------------------------------------------------------------------
-- Which view: the console, the welcome (any class: "Run a summoning service"), or another
-- addon driving
---------------------------------------------------------------------------

function D.Role()
	local r = S(dr("Role"))
	if r then return r end
	return IsWarlock() and "driver" or nil
end

function D.Mode()
	if dr("Lock") == "rr" or Provider() then return "provider" end
	local role = D.Role()
	if role == "helper" then return "console" end
	-- any class runs a service once set up; before that: the welcome
	if role ~= "driver" then return "welcome" end
	local c = Char()
	if c and not RaidMode() and not IsOpen() and #Queue() == 0 and D.CrewCount() == 0 then
		if not (W.Advanced and W.Advanced()) and IsWarlock() then return "welcome" end
		if c.wizard ~= true and c.welcomed ~= true then return "welcome" end
	end
	return "console"
end

---------------------------------------------------------------------------
-- Going online (GO ONLINE = Open), pausing
---------------------------------------------------------------------------

-- why DR.SetOpen said no, in plain words
D.OPEN_WHY = W.LWords(function() return {
	summoner = W.L["Choose who summons first: a Warlock has to cast"],
	lead = W.L["You need lead or assist in your raid"],
	class = W.L["Set up driving first"],
	rr = W.L["Your old summoning addon is still on"],
	provider = W.L["Another addon drives for you right now"],
	member = W.L["Your captain starts and stops the raid summons."],
	crew = W.L["Open needs 2 others in your group to click the portal: invite them from Crew."], -- (2.4.8) DR.CREW_LINE
} end)

-- The shift that ends when a seller closes (review #20): DR.ShiftSummary() taken just before
-- the close, shown as a card (UI_Drive.lua's "shift" sheet) when there was a ride.
-- (2.3) `cut` = the crew's casts, clicks and shares taken just before the close
-- ({ rows, rule, pct, text }; else read now): the card's "Fair split".
local function cutNow()
	if type(D.CutRows) ~= "function" then return nil end
	local rows, rule, pct = D.CutRows()
	if type(rows) ~= "table" or #rows == 0 then return nil end
	return { rows = rows, rule = rule, pct = pct, text = S(dr("CutText")) }
end

function D.HelperShiftEnded()
	if IsWarlock() or RaidMode() or D.Role() ~= "helper" then return nil end
	local row
	if type(D.CutRows) == "function" then
		local rows = D.CutRows()
		if type(rows) == "table" then
			for _, x in ipairs(rows) do
				if type(x) == "table" and x.key == W.myKey then row = x break end
			end
		end
	end
	local clicks = row and math.max(0, math.floor(N(row.clicks) or 0)) or 0
	local share = row and math.max(0, math.floor(N(row.share) or 0)) or 0
	if clicks < 1 and share < 1 then return nil end
	D.lastHelperShift = { clicks = clicks, share = share, at = now() }
	local onDrive = W.UI and W.UI.IsShown and W.UI.IsShown() and W.UI.state and W.UI.state.tab == "Drive"
	if onDrive and D.ShowSheet("helpershift") then return D.lastHelperShift end
	local shareText = share > 0 and money(share) or "0c"
	toast(W.Lf("Shift closed: %s. Click for your summary.", W.Lf("Suggested share: %s", shareText)), "found", function()
		if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("console") end
		D.ShowSheet("helpershift")
	end)
	return D.lastHelperShift
end

function D.ShiftEnded(sum, cut)
	if type(sum) ~= "table" then return nil end
	local rides, crewRides = N(sum.rides) or 0, N(sum.crewRides) or 0
	if rides + crewRides < 1 then return nil end
	if type(cut) ~= "table" or type(cut.rows) ~= "table" or #cut.rows == 0 then cut = cutNow() end
	D.lastShift = { rides = rides, copper = N(sum.copper) or 0, tips = N(sum.tips) or 0, open = N(sum.open),
		bestHour = N(sum.bestHour), bestCopper = N(sum.bestCopper), crewRides = crewRides,
		crewCopper = N(sum.crewCopper) or 0, at = now(), cut = cut }
	rides = rides + crewRides
	local onDrive = W.UI and W.UI.IsShown and W.UI.IsShown() and W.UI.state and W.UI.state.tab == "Drive"
	if onDrive and D.ShowSheet("shift") then return D.lastShift end
	-- (round 13, I11) the crew's whole takings, as the card's headline
	toast(W.Lf("Shift closed: %s · %s. Click for your summary.", W.Plural(rides, "%d ride", "%d rides"), money(D.lastShift.copper + D.lastShift.crewCopper)), "found", function()
		if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("console") end
		D.ShowSheet("shift")
	end)
	return D.lastShift
end

-- (decisions round, FAB-02) Close with riders still listed asks first: "2 riders are still with you.
-- Close anyway?" Yes closes as before, Cancel leaves it open. Grey lead rows and finished rides are not riders.
local CLOSE_ASK = "WUBER_CLOSE_RIDERS"
local function ridersListed()
	if type(DR.UnfinishedCount) == "function" then return DR.UnfinishedCount() end
	local n = 0
	for _, c in pairs(type(DR.customers) == "table" and DR.customers or {}) do
		if type(c) == "table" and c.state ~= "lead" and c.state ~= "done" and c.state ~= "paid" then n = n + 1 end
	end
	return n
end

local setOnline

-- true when the question is up (the close waits for the answer)
local function askClose(n)
	local dialogs, show = rawget(_G, "StaticPopupDialogs"), rawget(_G, "StaticPopup_Show")
	if type(dialogs) ~= "table" or type(show) ~= "function" then return false end
	dialogs[CLOSE_ASK] = {
		text = W.Plural(n, "%d rider is still with you. Close anyway?", "%d riders are still with you. Close anyway?"),
		button1 = W.L["Last ride"], button2 = W.L["Cancel"], button3 = W.L["Yes"],
		OnAccept = function()
			if type(DR.SetLastRide) == "function" then W.Safe("last ride", DR.SetLastRide, true) end
		end,
		OnCancel = function() end,
		OnAlt = function() W.Safe("close", setOnline, false) end,
		timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
	}
	local ok, dlg = pcall(show, CLOSE_ASK)
	return ok and dlg ~= nil
end

-- (2.5.3) waitCrew: open with a short crew, paused for it (only the Clickers tab's "I need clickers" click)
function D.SetOnline(on, waitCrew, noAsk)
	on = on and true or false
	-- (2.8.0) the first Open shows "You Drive, You Decide" (UI.Driver.Decide) first: driving starts when it ends
	if on and not IsOpen() and type(D.SetupDue) == "function" and D.SetupDue() and type(D.ShowSetup) == "function" then
		if D.ShowSetup("open", waitCrew) then return false end
	end
	if not on and not noAsk and IsOpen() and not RaidMode() and D.Role() == "driver" then
		local n = ridersListed()
		if n > 0 and askClose(n) then return false end
	end
	return setOnline(on, waitCrew)
end

function setOnline(on, waitCrew)
	on = on and true or false
	local c = Char()
	if not c then return false end
	if on and (Provider() or dr("Lock")) then return false end
	local shiftEnds = not on and IsOpen() and not RaidMode() and D.Role() == "driver"
	local cut = shiftEnds and cutNow() or nil
	if type(DR.SetOpen) == "function" then
		local ok, why, btns = call(DR.SetOpen, on, on and waitCrew or nil)
		if on and not ok then
			if why then toast(D.OPEN_WHY[why] or tostring(why), "warn", nil, true, btns) end
			if why == "crew" and not (W.Advanced and W.Advanced()) and IsWarlock() and D.CrewCount() == 0
				and W.UI and type(W.UI.ShowDrive) == "function" then
				call(W.UI.ShowDrive, "console")
			end
			return false
		end
		-- a crew member cannot stop the captain's raid summons: say so, no close sound
		if not on and ok == false and why == "member" then
			toast(D.OPEN_WHY.member, "warn")
			return false
		end
	else
		if on and not IsWarlock() then return false end
		c.drive = on
		if type(W.SetDriving) == "function" then call(W.SetDriving, on) else W.Fire("SETTINGS", "drive") end
	end
	if not (W.db and (W.db.driverSounds == "fares" or W.db.driverSounds == "off")) then W.Sound(on and "open" or "close") end
	if on and not RaidMode() and D.Role() == "driver" and IsOpen() and not c.advertTipShown then
		c.advertTipShown = true
		toast(W.L["Tip: put the word Wuber in any advert you type yourself. Wuber players' addons hear it and find you."], "info")
	end
	D.Refresh()
	if shiftEnds and not IsOpen() then
		if D.ClearTenMore then D.ClearTenMore() end
		D.ShiftEnded(dr("ShiftSummary"), cut)
	end
	return true
end

---------------------------------------------------------------------------
-- Part-time clock (2.6.3: 15, 30, 60 minutes, or until I close)
---------------------------------------------------------------------------

local SHIFT_CHOICES = { 0, 15, 30, 60 }
local SHIFT_VALID = { [0] = true, [15] = true, [30] = true, [60] = true }

function D.ShiftMinutes()
	local c = Char()
	local m = c and N(c.shiftMinutes)
	if m and SHIFT_VALID[m] then return m end
	return 0
end

function D.SetShiftMinutes(mins)
	local c = Char()
	if not c then return 0 end
	local m = N(mins)
	if not m or not SHIFT_VALID[m] then m = 0 end
	c.shiftMinutes = m
	if IsOpen() and not RaidMode() and D.Role() == "driver" and not (DR.LastRide and DR.LastRide()) then
		c.shiftEndsAt = m > 0 and (nowWall() + m * 60) or 0
	end
	W.Fire("SETTINGS", "shiftMinutes")
	D.Refresh()
	return m
end

function D.CycleShiftMinutes()
	local cur = D.ShiftMinutes()
	for i, m in ipairs(SHIFT_CHOICES) do
		if m == cur then
			local nxt = SHIFT_CHOICES[(i % #SHIFT_CHOICES) + 1]
			return D.SetShiftMinutes(nxt)
		end
	end
	return D.SetShiftMinutes(0)
end

function D.ShiftTimerText()
	if not IsOpen() or RaidMode() or D.Role() ~= "driver" then return nil end
	local c = Char()
	local ends = c and N(c.shiftEndsAt) or 0
	if ends <= 0 then return nil end
	local rem = ends - nowWall()
	if DR.LastRide and DR.LastRide() then
		if rem > 0 then return nil end
		local mins = D.ShiftMinutes()
		if mins <= 0 then mins = 30 end
		local shiftRow = W.Plural(mins, "Your %d minute is up: finishing the riders waiting.", "Your %d minutes are up: finishing the riders waiting.")
		return shiftRow, "amber"
	end
	if rem > 0 then
		local mins = math.max(1, math.ceil(rem / 60))
		local shiftRow = W.Plural(mins, "Open for %d more minute", "Open for %d more minutes")
		return shiftRow, "muted"
	end
	return nil
end

local wasOpen, wasSellOpen
local function syncShiftEndsAt()
	local c = Char()
	if not c then return end
	local openNow = IsOpen()
	local raidNow = RaidMode()
	local sellOpenNow = openNow and not raidNow
	if openNow then
		if wasOpen == false and not raidNow and D.Role() == "driver" then
			local mins = D.ShiftMinutes()
			c.shiftEndsAt = mins > 0 and (nowWall() + mins * 60) or 0
		end
		wasOpen = true
	else
		c.shiftEndsAt = 0
		wasOpen = false
	end
	if wasSellOpen == true and not sellOpenNow and not raidNow and not IsWarlock() and D.Role() == "helper" then
		D.HelperShiftEnded()
	end
	wasSellOpen = sellOpenNow
end

W.Listen("SETTINGS", function(key)
	if key == "drive" then
		syncShiftEndsAt()
		D.Refresh()
	end
end)

function D.CheckShiftTimer()
	if not IsOpen() or RaidMode() or D.Role() ~= "driver" then return false end
	local c = Char()
	local ends = c and N(c.shiftEndsAt) or 0
	if ends <= 0 or nowWall() < ends then return false end
	if DR.LastRide and DR.LastRide() then return false end
	if type(DR.SetLastRide) == "function" then
		call(DR.SetLastRide, true)
		D.Refresh()
		return true
	end
	return false
end

W.OnLogin(function()
	wasOpen = IsOpen()
	wasSellOpen = wasOpen and not RaidMode()
	W.Every(1, function() W.Safe("shift timer", D.CheckShiftTimer) end)
end)

---------------------------------------------------------------------------
-- Raid end card (2.6.3 09b: offer to open for 15 minutes after raid summons)
---------------------------------------------------------------------------

local function serverDay()
	local fn = rawget(_G, "GetServerTime")
	local ok, t = false, nil
	if type(fn) == "function" then ok, t = pcall(fn) end
	local sec = (ok and N(t)) or nowWall()
	return (type(date) == "function" and date("%Y%m%d", sec)) or "0"
end

function D.RaidCardDue()
	if IsOpen() then
		DR.raidEnded = false
		D.raidCardActive = false
		return false
	end
	if D.Role() ~= "driver" then D.raidCardActive = false return false end
	if not IsWarlock() and #List("Summoners") == 0 then D.raidCardActive = false return false end
	local here = dr("CrewHere")
	local need = DR.CREW_NEED or 3
	local crewShort = type(here) == "number" and here < need and dr("CrewParked") ~= true
	if dr("IsCaptain") == false or not W.InGroup() or dr("CrewStops") == true or crewShort then
		D.raidCardActive = false
		DR.raidEnded = false
		return false
	end
	if inCombat() or call(W.InInstance) == true then return false end
	if D.raidCardActive then return true end
	if not DR.raidEnded then return false end
	local c = Char()
	if c and c.raidCardDay == serverDay() then
		DR.raidEnded = false
		return false
	end
	return true
end

function D.ShowRaidCard()
	if not D.RaidCardDue() then return false end
	if not D.raidCardActive then
		local c = Char()
		if c then c.raidCardDay = serverDay() end
		DR.raidEnded = false
		D.raidCardActive = true
	end
	return true
end

function D.DismissRaidCard()
	D.raidCardActive = false
	DR.raidEnded = false
	D.Refresh()
end

function D.OpenFromRaidCard()
	if inCombat() and not IsOpen() then
		toast(W.L["Opening works after the fight"], "warn")
		return false
	end
	D.raidCardActive = false
	DR.raidEnded = false
	if RaidMode() and type(DR.SetMode) == "function" then
		call(DR.SetMode, "sell")
	end
	local prev = D.ShiftMinutes()
	D.SetShiftMinutes(15)
	if not D.SetOnline(true) then
		D.SetShiftMinutes(prev)
		return false
	end
	D.Refresh()
	return true
end

-- Only the people who summon pause the crew: a helper's pause would flip their own screen to
-- "Paused" while the Warlocks stay open (review #17), so helpers get no pause anywhere.
function D.CanPause() return D.Role() ~= "helper" end

function D.SetPaused(on)
	if type(DR.SetPaused) ~= "function" then return false end
	if not D.CanPause() then
		toast(W.L["Only your crew's Warlocks can pause"], "info")
		return false
	end
	call(DR.SetPaused, on and true or false)
	D.Refresh()
	return true
end

---------------------------------------------------------------------------
-- Adverts (the line, the channel and the 15 min wait are Net.lua's W.AdvertPlan; the secure
-- macro buttons are UI.lua's WuberGoButton and WuberAdvertButton)
---------------------------------------------------------------------------

local WHY_TEXT = W.LWords(function() return { combat = W.L["Not in combat"], channel = W.L["Join Trade or General first"], text = W.L["Couldn't make the advert"],
	crew = W.L["No adverts while your crew is not complete."] } end)

-- What a click would post now, or nil and why (see W.AdvertPlan). "crew": open but paused because the crew is not
-- complete (nothing is advertised by itself then, so the Advertise pill is greyed too; the maintainer's decision, 2 Dec).
function D.AdvertPlan()
	if type(W.AdvertPlan) ~= "function" then return nil, "text" end
	if IsOpen() and not RaidMode() and dr("IsCaptain") ~= false and dr("CrewStops") == true then return nil, "crew" end
	local opts
	local own = S(dr("AdvertText"))
	local nextAd = dr("NextAd")
	if (own and own ~= "") or type(nextAd) == "table" then
		opts = { text = own ~= "" and own or nil, channel = type(nextAd) == "table" and nextAd.index or nil }
	end
	local ok, plan, why, wait = pcall(W.AdvertPlan, Dest(), LivePrice(), opts)
	if not ok then return nil, "text" end
	return plan, why, wait
end

function D.AdvertWhy(why, wait)
	if why == "wait" then
		local m = math.max(1, math.ceil((tonumber(wait) or 60) / 60))
		return W.Lf("You can advertise again in %d min", m)
	end
	if why == "spam" or why == "word" or why == "link" or why == "digits" or why == "letters" then
		return W.L["Your advert line was refused by the spam check. Change it in Messages."]
	end
	return WHY_TEXT[why or ""] or W.L["Couldn't post the advert"]
end

local function advertOn()
	return not (W.db and W.db.advertOnline == false)
end

-- The frame a secure advert button lies over now, or nil: "go" (the Open pill while closed,
-- when opening would also post the advert) or "advert" (the Advertise pill, while open).
function D.AdvertTarget(which)
	local v = D.ui and D.ui.console
	if not (v and v:IsVisible()) or D.sub or D.SheetOpen() or Provider() or not Char() then return nil end
	-- any class may run (and advertise) a service; raid summons never advertise
	if D.Role() ~= "driver" or RaidMode() then return nil end
	local open = IsOpen()
	-- (speed, 2.7.0) each pill can post in one state only: the combat question is asked for that one only
	if which == "go" then
		if open or not advertOn() then return nil end
	elseif which ~= "advert" or not open then
		return nil
	end
	if inCombat() then return nil end
	if which == "go" then
		if not v.open:IsVisible() then return nil end
		-- (2.8.0) the first Open shows "You Drive, You Decide" instead: no advert goes with that click
		if type(D.SetupDue) == "function" and D.SetupDue() then return nil end
		-- (AUD-130) Open would be refused (a non-Warlock with nobody to summon): no advert goes out
		if not IsWarlock() then
			local s = dr("Summoners")
			if type(s) ~= "table" or #s == 0 then return nil end
		end
		-- (2.4.8) Open would be refused (the crew is not in the group): no advert either
		if dr("CrewStops") == true then return nil end
		if not D.AdvertPlan() then return nil end
		return v.open
	end
	if not v.advert:IsVisible() then return nil end
	if not D.AdvertPlan() then return nil end
	return v.advert
end

local function channelLabel(plan)
	local c = S(plan and plan.channel) or "chat"
	return (c:gsub("^%d+%.%s*", ""):match("^([^%-]+)") or c):gsub("%s+$", "")
end

-- After a click on a secure advert button (plan: the line it posted, or nil if none went).
function D.AdvertClicked(which, plan)
	if which == "go" then
		if not IsOpen() then D.SetOnline(true) end
		-- (AUD-131) a line that went out is always recorded (15-minute wait), open or refused
		if plan and type(W.AdvertPosted) == "function" then
			call(W.AdvertPosted, plan)
			if IsOpen() then toast(W.Lf("You're open · advert posted in %s", channelLabel(plan)), "info") end
		end
	elseif plan and type(W.AdvertPosted) == "function" then
		call(W.AdvertPosted, plan)
		toast(W.Lf("Advert posted in %s", channelLabel(plan)), "info")
	else
		local _, why, wait = D.AdvertPlan()
		toast(D.AdvertWhy(why, wait), "warn")
	end
	D.Refresh()
end

local function paintWuberHourAdvertFlash(b, show)
	if not b then return end
	if show then
		if not b.whFlash then
			local fl = CreateFrame("Frame", nil, b)
			fl:SetAllPoints(b)
			fl:EnableMouse(false)
			fl.bg = T.Rounded(fl, "gold", math.floor(PILL_H / 2), "OVERLAY", 0)
			fl:SetAlpha(0)
			fl:Hide()
			b.whFlash = fl
			local ag = fl:CreateAnimationGroup()
			local a = ag:CreateAnimation("Alpha")
			a:SetFromAlpha(0.06)
			a:SetToAlpha(0.32)
			a:SetDuration(0.75)
			Try(ag, "SetLooping", "BOUNCE")
			b.whFlashAg = ag
		end
		local reduced = T.ReduceMotion and T.ReduceMotion() == true
		if reduced then
			if b.whFlashAg then Try(b.whFlashAg, "Stop") end
			b.whFlash:SetAlpha(0.28)
			b.whFlash:Show()
		else
			b.whFlash:Show()
			if not (b.whFlashAg and Try(b.whFlashAg, "IsPlaying")) then Try(b.whFlashAg, "Play") end
		end
	else
		if b.whFlashAg then Try(b.whFlashAg, "Stop") end
		if b.whFlash then b.whFlash:Hide() end
	end
end

local function paintAdvertPill(b, label, style, active, mutedText)
	local ep = Mod.drawEpoch or 0
	if b.wuberAdvertLabelEpoch ~= ep or not b.label or b.label.wuberText ~= label then
		b.wuberAdvertLabelEpoch = ep
		b:SetLabel(label)
	end
	local own = mutedText and "muted" or nil
	if b.wuberAdvertLookEpoch ~= ep or b.style ~= style or (b.inactive == true) ~= (not active) or b.wuberAdvertOwn ~= own then
		b.wuberAdvertLookEpoch = ep
		b.wuberAdvertOwn = own
		b:SetStyle(style)
		b:SetActive(active)
		if mutedText and b.label then b.label:SetTextColor(T.RGB("muted")) end
	end
end

-- The Advertise pill: quiet when it may go (violet when a reminder says it's due), else muted
-- with a countdown ("Advert 12m") or why not.
function D.PaintAdvert(v, online)
	local b = v and v.advert
	if not b then return end
	if not online then
		b.wuberAdvertReady = false
		paintAdvertPill(b, W.L["Advertise"], "dark", false, false)
		paintWuberHourAdvertFlash(b, false)
		return
	end
	local plan, why, wait = D.AdvertPlan()
	local ready = plan ~= nil
	if ready then
		-- quiet like its neighbours (round 7: gold is the big button's); a due reminder glows violet
		local due = dr("AdvertDue") == true
		paintAdvertPill(b, due and W.L["Advertise!"] or W.L["Advertise"], due and "violet" or "dark", true, false)
	else
		local label
		if why == "wait" then
			local m = math.max(1, math.ceil((tonumber(wait) or 60) / 60))
			label = W.Lf("Advert %dm", m)
		elseif why == "combat" then
			label = W.L["In combat"]
		elseif why == "channel" then
			label = W.L["No channel"]
		else
			label = W.L["Advertise"]
		end
		-- paused for the crew: greyed (disabled), as Open is while closed with the crew short; its tip and a click say why
		paintAdvertPill(b, label, "dark", why ~= "crew", why ~= "crew")
	end
	paintWuberHourAdvertFlash(b, dr("WuberHourAdvertDue") == true)
	if b.wuberAdvertReady ~= ready then
		b.wuberAdvertReady = ready
		if not inCombat() and W.UI and type(W.UI.SyncSecure) == "function" then call(W.UI.SyncSecure) end
	end
end

-- (2.6.3, step 08a) [Just 10 more minutes] state (in-memory per open shift)
local TEN_MORE_SECS = 600
local stayState = {}

local function epochNow()
	if type(time) == "function" then
		local ok, t = pcall(time)
		if ok and type(t) == "number" then return t end
	end
	return math.floor(GetTime())
end

function D.ClearTenMore()
	stayState.tenStart, stayState.tenEnd, stayState.tenDone = nil, nil, nil
end

function D.StartTenMore()
	if not IsOpen() or RaidMode() or D.Role() ~= "driver" then return false end
	stayState.tenStart = epochNow()
	stayState.tenEnd = now() + TEN_MORE_SECS
	stayState.tenDone = nil
	if type(D.RefreshNow) == "function" then D.RefreshNow() elseif type(D.Refresh) == "function" then D.Refresh(true) end
	return true
end

function D.TenMoreInfo(t)
	if not IsOpen() or RaidMode() or D.Role() ~= "driver" then
		D.ClearTenMore()
		return nil
	end
	if stayState.tenDone then
		return { mode = "done", rides = stayState.tenDone.rides, copper = stayState.tenDone.copper }
	end
	if stayState.tenEnd then
		t = t or now() -- (speed, 2.7.0) the clock is read only while a timer runs
		if t < stayState.tenEnd then
			return { mode = "counting", left = math.max(0, math.ceil(stayState.tenEnd - t)) }
		end
		local tot = dr("LogTotals", stayState.tenStart or epochNow())
		stayState.tenDone = {
			rides = type(tot) == "table" and N(tot.rides) or 0,
			copper = type(tot) == "table" and N(tot.copper) or 0,
		}
		stayState.tenStart, stayState.tenEnd = nil, nil
		return { mode = "done", rides = stayState.tenDone.rides, copper = stayState.tenDone.copper }
	end
	local mins = N(dr("BusySoon"))
	if mins then return { mode = "offer", mins = mins } end
	return nil
end

-- Returns the waiting-room lines while open with an empty queue, or nil when closed, paused, in raid mode, or riders are present.
function D.StayLine(hasRiders)
	if not IsOpen() or IsPaused() or RaidMode() or D.Role() ~= "driver" then
		return nil
	end
	if hasRiders then
		return nil
	end

	local BZ = W.BusyZones
	local s = type(BZ) == "table" and call(BZ.Summary, "asking") or nil -- (the asking count is all this line shows)
	local asking = type(s) == "table" and N(s.asking) or 0
	local mins = N(dr("BusySoon"))
	local busyPara = mins and W.Plural(mins, "Don't leave now: it usually gets busy in %d minute.", "Don't leave now: it usually gets busy in %d minutes.") or nil
	local base = busyPara or W.L["It can take a while. That is normal."]
	local lines = { base }
	local v = D.ui and D.ui.console
	local busyShown = v and v.busy and type(v.busy.IsShown) == "function" and call(v.busy.IsShown, v.busy) == true
	if asking > 0 and not busyShown then
		local winMins = math.max(1, math.floor((type(BZ) == "table" and N(BZ.WINDOW) or 600) / 60))
		lines[#lines + 1] = W.Plural(asking, "%d rider looked in the last %d minutes", "%d riders looked in the last %d minutes", winMins)
	end
	if not inCombat() and D.AdvertPlan and D.AdvertPlan() then
		lines[#lines + 1] = W.L["Tap Advertise above to post in chat."]
	end
	return table.concat(lines, "\n\n")
end

---------------------------------------------------------------------------
-- Streaks and praise (2.6.3 step 08b, 263-D12)
---------------------------------------------------------------------------

local PRAISE_COOLDOWN = 600 -- at most one praise line per 10 minutes
local PRAISE_SHOW = 120 -- keep a praise line visible up to 2 minutes
local streakUi = { praised = {} }

local function praiseTextFor(n)
	-- drawn by drawConsoleNote with T.Lines(fs, 2) (wrapping 2-line paragraph)
	local praisePara
	if n == 10 then praisePara = W.L["That's your 10th rider tonight."]
	elseif n == 25 then praisePara = W.L["That's your 25th rider tonight."]
	elseif n == 50 then praisePara = W.L["That's your 50th rider tonight."] end
	return praisePara
end

function D.StreakLine()
	if RaidMode() or D.Role() ~= "driver" then
		streakUi.nudgeActive = false
		return nil
	end
	local days, hasToday = 0, false
	if type(DR.Streak) == "function" then
		days, hasToday = DR.Streak()
	end
	days = N(days) or 0
	if days < 2 then
		streakUi.nudgeActive = false
		return nil
	end
	if hasToday then
		streakUi.nudgeActive = false
		return W.Lf("Day %d of your streak.", days), "gold"
	end
	if not IsOpen() then
		streakUi.nudgeActive = false
		return nil
	end
	local today = type(DR.ServerDay) == "function" and DR.ServerDay() or 0
	if streakUi.nudgeActive and streakUi.nudgeDay == today then
		return W.Lf("One fare today keeps your %d-day streak.", days), "amber"
	end
	if streakUi.nudgeDay == today then
		return nil
	end
	streakUi.nudgeDay = today
	streakUi.nudgeActive = true
	return W.Lf("One fare today keeps your %d-day streak.", days), "amber"
end

function D.CheckPraise(t)
	if not IsOpen() or RaidMode() or D.Role() ~= "driver" then
		streakUi.praiseN = nil
		streakUi.praiseAt = nil
		return nil
	end
	local n = type(DR.TonightRides) == "function" and (N(DR.TonightRides()) or 0) or 0
	local text = praiseTextFor(n)
	if not text then return nil end
	local today = type(DR.ServerDay) == "function" and DR.ServerDay() or 0
	local mark = tostring(today) .. ":" .. tostring(n)
	if streakUi.praised[mark] then return nil end
	t = N(t) or now() -- (speed, 2.7.0) the clock is read only when there is praise to time
	if streakUi.lastPraiseAt and (t - streakUi.lastPraiseAt) < PRAISE_COOLDOWN then return nil end
	streakUi.praised[mark] = true
	streakUi.lastPraiseAt = t
	streakUi.praiseN = n
	streakUi.praiseAt = t
	return text
end

function D.PraiseLine(t)
	if not IsOpen() or RaidMode() or D.Role() ~= "driver" then
		streakUi.praiseN = nil
		streakUi.praiseAt = nil
		return nil
	end
	if streakUi.praiseN and streakUi.praiseAt then
		t = N(t) or now()
		if (t - streakUi.praiseAt) <= PRAISE_SHOW then
			return praiseTextFor(streakUi.praiseN)
		end
	end
	streakUi.praiseN = nil
	streakUi.praiseAt = nil
	return nil
end

function D.RidersHelpedText(total, tonight)
	if total == nil and type(DR.RidersHelped) == "function" then
		total, tonight = DR.RidersHelped()
	end
	total = math.max(0, math.floor(N(total) or 0))
	tonight = math.max(0, math.floor(N(tonight) or 0))
	if total <= 0 then return nil end
	if tonight > 0 then
		return W.Lf("Riders you've helped: %d (+%d tonight)", total, tonight)
	end
	return W.Lf("Riders you've helped: %d", total)
end

local function frameShown(f)
	return f ~= nil and type(f.IsShown) == "function" and call(f.IsShown, f) == true
end

---------------------------------------------------------------------------
-- WUBER HOUR 4:15 pop-up card & in-console eligibility (2.9.1)
---------------------------------------------------------------------------

do
	local WH_K = { W = 300, PAD = 16, GAP = 8, TOP = 56, BTN_H = 34, LINK_H = 26, MINH = 156, TOP_Y = -120 }
	local whPop
	local whPopLive = false
	local whPopForced = false
	local whFollowHooked = {}

	local function whPopVisible()
		return whPop ~= nil and frameShown(whPop)
	end

	local function frameVisible(f)
		if type(f) ~= "table" then return false end
		if type(f.IsVisible) == "function" then return W.Plain(call(f.IsVisible, f)) == true end
		return frameShown(f)
	end

	local function whConsoleCardVisible()
		local con = type(D.ui) == "table" and D.ui.console or nil
		return type(con) == "table" and frameVisible(con.wuberHourCard) or false
	end

	-- (2.9.1) the Drive console is on screen (it draws its own 4:15 card there, so the standalone pop-up waits)
	local function whConsoleOpen()
		local con = type(D.ui) == "table" and D.ui.console or nil
		if type(con) ~= "table" then return false end
		return frameVisible(con.wuberHourCard) or frameVisible(con.scroll)
	end

	local function whOnTaxi()
		if type(W.OnTaxi) == "function" and call(W.OnTaxi) == true then return true end
		local fn = rawget(_G, "UnitOnTaxi")
		return type(fn) == "function" and W.Plain(call(fn, "player")) == true
	end

	local function whRideActive()
		local okK, Kit = pcall(W.Mod, "UI.Kit")
		if okK and type(Kit) == "table" and type(Kit.rideActive) == "function" and call(Kit.rideActive) == true then
			return true
		end
		local B = W.Booking
		if type(B) == "table" and type(B.State) == "function" then
			local bs = call(B.State)
			if type(bs) == "table" and bs.active then return true end
		end
		return false
	end

	local function whSummonWaiting()
		local SI = rawget(_G, "C_SummonInfo")
		if type(SI) == "table" and (N(call(SI.GetSummonConfirmTimeLeft)) or 0) > 0 then return true end
		local fn = rawget(_G, "GetSummonConfirmTimeLeft")
		return (N(call(fn)) or 0) > 0
	end

	local function whSummoning()
		if type(DR.Busy) == "function" and call(DR.Busy) == true then return true end
		if type(W.incoming) == "table" and #W.incoming > 0 then return true end
		return whSummonWaiting()
	end

	local function whEligible()
		if RaidMode() or D.Role() == "helper" then return false end
		if type(DR.Lock) == "function" and call(DR.Lock) then return false end
		if type(DR.IsCaptain) == "function" and call(DR.IsCaptain) == false then return false end
		local win = type(W.WuberHourWindow) == "function" and W.WuberHourWindow() or nil
		if win ~= "pre" and win ~= "active" then return false end
		local ch = Char()
		if type(ch) ~= "table" or ch.wuberHourAuto == true then return false end
		local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
		if day == nil then return false end
		if ch.wuberHourJoinDay == day or ch.wuberHourSkipDay == day then return false end
		return true
	end

	function D.ShowWuberHourCard()
		if whPopVisible() then return false end
		return whEligible()
	end

	local function hideWhPop()
		whPopForced = false
		if not whPop then return end
		if whPop.sheet and type(whPop.sheet.Close) == "function" then whPop.sheet:Close(true) end
		whPop:Hide()
	end

	function D.WuberHourPopShown()
		return whPopVisible()
	end

	function D.HideWuberHourPop()
		whPopLive = false
		hideWhPop()
	end

	function D.CanShowWuberHourPop()
		if not IsWarlock() then return false end
		if not whEligible() then return false end
		local ch = Char()
		local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
		if type(ch) == "table" and day ~= nil and ch.wuberHourPopDay == day and not whPopLive then return false end
		return true
	end

	local function whInterrupt()
		if inCombat() or (type(W.InCombat) == "function" and call(W.InCombat) == true) then return "combat" end
		local UI = W.UI
		if type(UI) == "table" and type(UI.InCinematic) == "function" and call(UI.InCinematic) == true then return "cinematic" end
		if type(W.InBattleground) == "function" and call(W.InBattleground) == true then return "battleground" end
		if type(W.InInstance) == "function" and call(W.InInstance) == true then return "instance" end
		if whOnTaxi() then return "flight" end
		if whRideActive() then return "ride" end
		if whSummoning() then return "summoning" end
		if whConsoleCardVisible() then return "console" end
		return nil
	end

	function D.WuberHourPopBlock()
		if whConsoleOpen() then return "console" end
		local UI = W.UI
		if type(UI) == "table" and type(UI.MayOpen) == "function" then
			local okGate, gate = UI.MayOpen("wuberHour")
			if gate == "combat" or gate == "cinematic" then return gate end
			if not okGate then
				if type(W.InBattleground) == "function" and call(W.InBattleground) == true then return "battleground" end
				if type(W.InInstance) == "function" and call(W.InInstance) == true then return "instance" end
				return gate or "other"
			end
		elseif inCombat() or (type(W.InCombat) == "function" and call(W.InCombat) == true) then
			return "combat"
		end
		if type(W.InBattleground) == "function" and call(W.InBattleground) == true then return "battleground" end
		if type(W.InInstance) == "function" and call(W.InInstance) == true then return "instance" end
		if whOnTaxi() then return "flight" end
		if whRideActive() then return "ride" end
		if whSummoning() then return "summoning" end
		if type(UI) == "table" and type(UI.ToastShowing) == "function" and call(UI.ToastShowing) == true then
			return "toast"
		end
		if type(UI) == "table" and type(UI.OtherCardUp) == "function" and UI.OtherCardUp("WuberHourCard") then
			return "other"
		end
		return nil
	end

	local function layoutWhPop(c)
		if not c then return nil end
		local innerW = WH_K.W - 2 * WH_K.PAD
		local titleText = W.L["WUBER HOUR at 4:20"]
		local bodyText = W.L["67s summons for an hour, and riders see you first."]
		local joinText = W.L["Join today"]
		local skipText = W.L["Not today"]
		local everyText = W.L["Every day"]

		c.sheet:SetTitle(titleText)
		local titleRoom = WH_K.W - 48 - 56
		local nLines = math.max(1, tonumber((call(c.title.GetNumLines, c.title))) or 1)
		if type(T.ParaLines) == "function" then
			nLines = math.max(nLines, tonumber((call(T.ParaLines, titleText, "heading", "bold", titleRoom))) or 1)
		end
		local titleH = math.max(18, math.ceil(tonumber((call(c.title.GetStringHeight, c.title))) or 18))
		local top = math.max(WH_K.TOP, 17 + math.max(titleH, nLines * 22) + 12)

		c.text:SetPara(bodyText)
		local texth = tonumber(c.text.paraH) or tonumber((call(c.text.GetHeight, c.text))) or 18

		local jNeed = math.ceil((tonumber((call(T.TextWidth, c.joinBtn.label, joinText))) or 70) + WH_K.BTN_H + 8)
		local sNeed = math.ceil((tonumber((call(T.TextWidth, c.skipBtn.label, skipText))) or 70) + WH_K.BTN_H + 8)
		local sideBySide = (jNeed + WH_K.GAP + sNeed) <= innerW
		local btnBlockH
		if sideBySide then
			local halfW = math.floor((innerW - WH_K.GAP) / 2)
			local jw = math.max(halfW, jNeed)
			local sw = math.max(halfW, sNeed)
			if jw + WH_K.GAP + sw > innerW then
				jw = jNeed
				sw = innerW - WH_K.GAP - jw
			end
			c.joinBtn:SetSize(jw, WH_K.BTN_H)
			c.skipBtn:SetSize(sw, WH_K.BTN_H)
			btnBlockH = WH_K.BTN_H
		else
			c.joinBtn:SetSize(innerW, WH_K.BTN_H)
			c.skipBtn:SetSize(innerW, WH_K.BTN_H)
			btnBlockH = WH_K.BTN_H * 2 + WH_K.GAP
		end
		c.joinBtn:SetLabel(joinText)
		c.skipBtn:SetLabel(skipText)

		local eNeed = math.ceil((tonumber((call(T.TextWidth, c.everyDayBtn.label, everyText))) or 60) + WH_K.LINK_H + 16)
		local ew = math.max(110, math.min(innerW, eNeed))
		c.everyDayBtn:SetSize(ew, WH_K.LINK_H)
		c.everyDayBtn:SetLabel(everyText)

		local foot = 14 + btnBlockH + 8 + WH_K.LINK_H + 10
		local h = math.max(WH_K.MINH, top + texth + foot)
		c:SetSize(WH_K.W, h)
		c.sheet:SetSize(WH_K.W, h)
		c.sheet.card:SetSize(WH_K.W, h)
		c.sheet:ClearAllPoints()
		c.sheet:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
		c.sheet.card.topPad = top
		c.sheet.body:ClearAllPoints()
		c.sheet.body:SetPoint("TOPLEFT", c.sheet.card, "TOPLEFT", 0, -top)
		c.sheet.body:SetPoint("BOTTOMRIGHT", c.sheet.card, "BOTTOMRIGHT", 0, foot)
		c.text:ClearAllPoints()
		c.text:SetPoint("TOPLEFT", c.sheet.body, "TOPLEFT", WH_K.PAD, 0)
		c.everyDayBtn:ClearAllPoints()
		c.everyDayBtn:SetPoint("BOTTOM", c.sheet.card, "BOTTOM", 0, 10)
		if sideBySide then
			c.joinBtn:ClearAllPoints()
			c.joinBtn:SetPoint("BOTTOMLEFT", c.sheet.card, "BOTTOMLEFT", WH_K.PAD, 10 + WH_K.LINK_H + 8)
			c.skipBtn:ClearAllPoints()
			c.skipBtn:SetPoint("BOTTOMRIGHT", c.sheet.card, "BOTTOMRIGHT", -WH_K.PAD, 10 + WH_K.LINK_H + 8)
		else
			c.skipBtn:ClearAllPoints()
			c.skipBtn:SetPoint("BOTTOMLEFT", c.sheet.card, "BOTTOMLEFT", WH_K.PAD, 10 + WH_K.LINK_H + 8)
			c.joinBtn:ClearAllPoints()
			c.joinBtn:SetPoint("BOTTOMLEFT", c.skipBtn, "TOPLEFT", 0, WH_K.GAP)
		end
		return WH_K.W, h
	end

	local function placeWhPop(c)
		local w, h = layoutWhPop(c)
		local okWN, WN = pcall(W.Mod, "UI.WhatsNew")
		if okWN and type(WN) == "table" and type(WN.PlaceBeside) == "function" then
			return WN.PlaceBeside(c, w, h, WH_K.TOP_Y)
		end
		c:ClearAllPoints()
		c:SetPoint("TOP", UIParent, "TOP", 0, WH_K.TOP_Y)
		return true
	end

	local function hookWhFollow()
		local okK, Kit = pcall(W.Mod, "UI.Kit")
		local ui = okK and type(Kit) == "table" and Kit.ui or nil
		if type(ui) ~= "table" then return end
		local function again()
			if whPopVisible() then
				W.Safe("wuberHourPop", function()
					if not placeWhPop(whPop) and not whPopForced then hideWhPop() end
				end)
			end
		end
		local ph = type(ui.phone) == "table" and ui.phone or {}
		local list = { ui.top, ui.phone, ph.status, ph.island }
		for i = 1, 4 do
			local f = list[i]
			if type(f) == "table" and not whFollowHooked[f] and type(f.HookScript) == "function" then
				whFollowHooked[f] = true
				call(f.HookScript, f, "OnDragStop", again)
			end
		end
		local win = ui.win
		if type(win) == "table" and not whFollowHooked[win] and type(win.HookScript) == "function" then
			whFollowHooked[win] = true
			call(win.HookScript, win, "OnSizeChanged", again)
			call(win.HookScript, win, "OnShow", function()
				hookWhFollow()
				again()
			end)
		end
	end

	local function finishWhPop(fn)
		if not whPopVisible() then return end
		whPopLive = false
		hideWhPop()
		if type(fn) == "function" then call(fn) end
		if D.ui and type(D.Refresh) == "function" then D.Refresh(true) end
	end

	local function onWhJoin()
		finishWhPop(function() dr("WuberHourJoinToday") end)
	end

	local function onWhSkip()
		finishWhPop(function() dr("WuberHourSkipToday") end)
	end

	local function onWhEveryDay()
		finishWhPop(function() dr("WuberHourSetAuto", true) end)
	end

	local function buildWhPop()
		if whPop then return whPop end
		local c = CreateFrame("Frame", "WuberHourCard", UIParent)
		c:SetFrameStrata("FULLSCREEN_DIALOG")
		c:SetSize(WH_K.W, WH_K.MINH)
		c:SetClampedToScreen(true)
		local sc = T.SheetCard(c, WH_K.W, WH_K.MINH, "")
		sc:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
		c.sheet = sc
		-- Wuber-branded rounded gold edge (matches T.SheetCard radius 14) and untouched Wuber crest logo
		local edge = T.Rounded(sc.card, "gold", 14, "BACKGROUND", 1)
		for _, t in pairs(edge.parts) do t:SetTexture(T.MEDIA .. "rounded_edge") end
		sc.card.edge = edge
		c.edge = edge
		local topLayer = sc.card.top or sc.card
		local logo = type(T.Tex) == "function" and T.Tex(topLayer, "crest", "ARTWORK", 1) or topLayer:CreateTexture(nil, "ARTWORK", nil, 1)
		if logo then
			if type(T.Tex) ~= "function" and logo.SetTexture then
				pcall(logo.SetTexture, logo, (T.MEDIA or "Interface\\AddOns\\Wuber\\Media\\") .. "crest")
			end
			logo:SetSize(24, 24)
			logo:SetPoint("TOPLEFT", sc.card, "TOPLEFT", WH_K.PAD, -14)
		end
		c.logo = logo
		sc.title:ClearAllPoints()
		sc.title:SetPoint("TOPLEFT", sc.card, "TOPLEFT", 48, -17)
		sc.title:SetPoint("RIGHT", sc.card, "RIGHT", -56, 0)
		sc.title:SetWordWrap(true)
		c.title, c.close = sc.title, sc.close
		c.text = T.Para(sc.body, "sub", "white", WH_K.W - 2 * WH_K.PAD)
		c.joinBtn = T.Pill(topLayer, W.L["Join today"], "primary", 130, WH_K.BTN_H)
		c.skipBtn = T.Pill(topLayer, W.L["Not today"], "dark", 130, WH_K.BTN_H)
		c.everyDayBtn = T.Pill(topLayer, W.L["Every day"], "ghost", 140, WH_K.LINK_H)
		T.Tip(c.joinBtn, W.L["Join today"], W.L["67s summons for an hour, and riders see you first."])
		T.Tip(c.skipBtn, W.L["Not today"], W.L["Not today"])
		T.Tip(c.everyDayBtn, W.L["Every day"], W.L["Every day"])
		safeScript(c.joinBtn, "OnClick", onWhJoin)
		safeScript(c.skipBtn, "OnClick", onWhSkip)
		safeScript(c.everyDayBtn, "OnClick", onWhEveryDay)
		T.Press(c.close)
		safeScript(c.close, "OnClick", onWhSkip)
		T.Tip(c.close, W.L["Close"], W.L["Not today"])
		sc:HookScript("OnHide", function() c:Hide() end)
		c:HookScript("OnHide", function()
			if not inCombat() and W.UI and W.UI.SyncSecure then W.Safe("secure", W.UI.SyncSecure) end
		end)
		c:Hide()
		whPop = c
		return c
	end

	function D.WuberHourPopCard()
		return whPop or buildWhPop()
	end

	function D.ShowWuberHourPop(force)
		local c = buildWhPop()
		if not placeWhPop(c) then
			if not force then
				hideWhPop()
				return false
			end
			c:ClearAllPoints()
			c:SetPoint("TOP", UIParent, "TOP", 0, WH_K.TOP_Y)
		end
		whPopForced = force == true
		if not force then
			whPopLive = true
			local ch = Char()
			local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
			if type(ch) == "table" and day ~= nil then ch.wuberHourPopDay = day end
		end
		hookWhFollow()
		if not c:IsShown() then
			c.sheet:Open()
			c:Show()
		end
		if whConsoleCardVisible() and D.ui and type(D.Refresh) == "function" then D.Refresh(true) end
		if type(W.After) == "function" then
			W.After(0, function()
				if whPopVisible() then W.Safe("wuberHourPop", placeWhPop, whPop) end
			end)
		end
		return true
	end

	function D.CheckWuberHourPop()
		if not D.CanShowWuberHourPop() then
			whPopLive = false
			if whPopVisible() and not whPopForced then
				hideWhPop()
				if D.ui and type(D.Refresh) == "function" then D.Refresh(true) end
			end
			return false
		end
		if whPopVisible() then
			if not whPopForced and (whInterrupt() or not placeWhPop(whPop)) then
				hideWhPop()
				return false
			end
			return true
		end
		if D.WuberHourPopBlock() then
			return false
		end
		return D.ShowWuberHourPop(false)
	end

	local function whGameHid()
		if whPopVisible() and not whPopForced then
			hideWhPop()
		end
	end

	local function whWakeIfDue()
		if not whPopVisible() and type(D.CanShowWuberHourPop) == "function" and D.CanShowWuberHourPop()
			and type(D.CheckWuberHourPop) == "function" then
			D.CheckWuberHourPop()
		end
	end

	W.On("PLAYER_REGEN_DISABLED", whGameHid)
	W.On("PLAYER_REGEN_ENABLED", whWakeIfDue)
	W.Listen("MAYOPEN_CLOSED", function(reason)
		if reason == "cinematic" or reason == "combat" then whGameHid() end
	end)
	W.On("PLAYER_CONTROL_LOST", function()
		if whOnTaxi() then whGameHid() end
	end)
	W.On("ZONE_CHANGED_NEW_AREA", function()
		if (type(W.InInstance) == "function" and call(W.InInstance) == true)
			or (type(W.InBattleground) == "function" and call(W.InBattleground) == true) then
			whGameHid()
		else
			whWakeIfDue()
		end
	end)
	W.On("PLAYER_ENTERING_WORLD", function()
		if whPopVisible() and not whPopForced and (not D.CanShowWuberHourPop() or whInterrupt()) then
			whGameHid()
		else
			whWakeIfDue()
		end
	end)
	W.Listen("RIDE", function()
		if whPopVisible() and whRideActive() then
			whGameHid()
		elseif not whRideActive() then
			whWakeIfDue()
		end
	end)
	W.Listen("DRIVE", function()
		if whPopVisible() and not whPopForced then
			if not D.CanShowWuberHourPop() then
				whPopLive = false
				hideWhPop()
			elseif whSummoning() then
				whGameHid()
			end
		else
			whWakeIfDue()
		end
	end)
	W.Listen("DRIVE_MODE", function()
		if whPopVisible() and not whPopForced and not D.CanShowWuberHourPop() then
			whPopLive = false
			hideWhPop()
		else
			whWakeIfDue()
		end
	end)
	W.Listen("SETTINGS", function(key)
		if key == "wuberHourAuto" or key == "drive" then
			if whPopVisible() and not whPopForced and not D.CanShowWuberHourPop() then
				whPopLive = false
				hideWhPop()
			else
				whWakeIfDue()
			end
		end
	end)
end

function D.ConsoleHasCard(v, t)
	if frameShown(v.raidCard) or frameShown(v.wuberHourCard) or frameShown(v.tenMore) or frameShown(v.ready)
		or frameShown(v.owing) or frameShown(v.leftEarly) then
		return true
	end
	if type(v.scrollCards) == "table" then
		for _, sc in ipairs(v.scrollCards) do
			if frameShown(sc) then return true end
		end
	end
	return false
end

W.Listen("SETTINGS", function(key)
	if key == "drive" and not IsOpen() then
		streakUi.nudgeActive = false
		streakUi.praiseN = nil
		streakUi.praiseAt = nil
	end
end)
W.Listen("DRIVE_LOG", function()
	D.CheckPraise()
end)
W.Listen("DRIVE_EARNINGS_RESET", function()
	if type(D.lastShift) == "table" then
		D.lastShift.copper = 0
		D.lastShift.tips = 0
		D.lastShift.crewCopper = 0
		D.lastShift.bestCopper = 0
		D.lastShift.bestHour = nil
		D.lastShift.bestNight = false
		if type(D.lastShift.cut) == "table" then
			D.lastShift.cut.text = nil
			if type(D.lastShift.cut.rows) == "table" then
				for _, r in ipairs(D.lastShift.cut.rows) do
					if type(r) == "table" then r.share = 0 end
				end
			end
		end
	end
	if type(D.lastHelperShift) == "table" then
		D.lastHelperShift.share = 0
	end
	if type(stayState.tenDone) == "table" then
		stayState.tenDone.copper = 0
	end
	if type(D.RefreshNow) == "function" then D.RefreshNow() elseif type(D.Refresh) == "function" then D.Refresh(true) end
end)

---------------------------------------------------------------------------
-- The console's redraw counter, its hooks and the helpers that skip an unchanged write (UI.Driver.Build, Draw and Console use them)
---------------------------------------------------------------------------

local drawEpoch, themeHooked = 0, false
local function bumpDrawEpoch()
	drawEpoch = drawEpoch + 1
	Mod.drawEpoch = drawEpoch
end
W.Listen("FONT_READY", bumpDrawEpoch)
W.Listen("TEXT_SCALE", bumpDrawEpoch) -- (2.9.0, any size) a window drawn at another size: its words measure differently
W.Listen("THEME", bumpDrawEpoch)
W.Listen("THEME_CHANGED", bumpDrawEpoch)
local function ensureDrawHooks()
	if themeHooked then return end
	themeHooked = true
	if T and type(T.OnTheme) == "function" then T.OnTheme(Mod, bumpDrawEpoch) end
	if T and type(T.RefreshText) == "function" then
		local orig = T.RefreshText
		T.RefreshText = function(...)
			bumpDrawEpoch()
			return orig(...)
		end
	end
end

-- (speed, 2.7.2, safe subset of #915) What the console's drawing alone shows, paints and writes is remembered on the widget
-- and skipped when unchanged, invalidated when theme, font or text refreshes.
local function shownAt(f, key, on)
	on = on and true or false
	if f.wuberDrawn == nil or f.wuberDrawnEpoch ~= drawEpoch then
		f.wuberDrawn = {}
		f.wuberDrawnEpoch = drawEpoch
	end
	if f.wuberDrawn[key] ~= on then
		f.wuberDrawn[key] = on
		setShown(f[key], on)
	end
end

local function paintAt(slice, colour, alpha)
	if slice.wuberPaintEpoch ~= drawEpoch or slice.colour ~= colour or slice.alpha ~= alpha then
		slice.wuberPaintEpoch = drawEpoch
		slice:SetColor(colour, alpha)
	end
end

local function wordsAt(fs, text)
	if fs.wuberWordsEpoch ~= drawEpoch or fs.wuberText ~= text then
		fs.wuberWordsEpoch = drawEpoch
		fs:SetText(text)
	end
end

-- (2.8.2) A frame only the console's drawing places is anchored again only when its anchor, offsets or the theme / font epoch differ.
local function placeAt(f, point, rel, x, y)
	local at = f.wuberAt
	if not at then
		at = {} -- (a table, so a walk over the widget's fields does not wander off to the frame it is anchored to)
		f.wuberAt = at
	end
	if at.epoch == drawEpoch and at.point == point and at.rel == rel and at.x == x and at.y == y then return end
	at.epoch, at.point, at.rel, at.x, at.y = drawEpoch, point, rel, x, y
	f:ClearAllPoints()
	f:SetPoint(point, rel, point, x, y)
end

-- shown or hidden only when what the console's drawing last asked for differs (frames nothing else shows or hides)
local function showAt(f, on)
	on = on and true or false
	if f.wuberOn == on and f.wuberOnEpoch == drawEpoch then return end
	f.wuberOn, f.wuberOnEpoch = on, drawEpoch
	setShown(f, on)
end

-- a texture's tint (SetVertexColor) and a label's colour, set again only when the colour or the epoch differ
local function vertexAt(x, r, g, b, a)
	if x.wuberVertEpoch == drawEpoch and x.wuberVertR == r and x.wuberVertG == g and x.wuberVertB == b and x.wuberVertA == a then return end
	x.wuberVertEpoch, x.wuberVertR, x.wuberVertG, x.wuberVertB, x.wuberVertA = drawEpoch, r, g, b, a
	x:SetVertexColor(r, g, b, a)
end
local function textColourAt(x, r, g, b, a)
	if x.wuberTintEpoch == drawEpoch and x.wuberTintR == r and x.wuberTintG == g and x.wuberTintB == b and x.wuberTintA == a then return end
	x.wuberTintEpoch, x.wuberTintR, x.wuberTintG, x.wuberTintB, x.wuberTintA = drawEpoch, r, g, b, a
	x:SetTextColor(r, g, b, a)
end

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.CARD_GAP = CARD_GAP
Mod.Char = Char
Mod.Crew = Crew
Mod.Dest = Dest
Mod.FOOT_H = FOOT_H
Mod.HERO_H = HERO_H
Mod.IsOpen = IsOpen
Mod.IsPaused = IsPaused
Mod.IsWarlock = IsWarlock
Mod.List = List
Mod.MAX_ROWS = MAX_ROWS
Mod.N = N
Mod.PAD = PAD
Mod.PILL_H = PILL_H
Mod.Price = Price
Mod.LivePrice = LivePrice
Mod.Provider = Provider
Mod.QROW_GAP = QROW_GAP
Mod.QROW_H = QROW_H
Mod.Queue = Queue
Mod.ROW_GAP = ROW_GAP
Mod.ROW_GAP_V = ROW_GAP_V
Mod.ROW_H = ROW_H
Mod.ROW_IN = ROW_IN
Mod.RaidMode = RaidMode
Mod.RidersHere = RidersHere
Mod.S = S
Mod.SLOT_H = SLOT_H
Mod.SLOT_W = SLOT_W
Mod.STRIP_H = STRIP_H
Mod.TOP_FIXED = TOP_FIXED
Mod.advertOn = advertOn
Mod.call = call
Mod.dr = dr
Mod.drawEpoch = 0
Mod.ensureDrawHooks = ensureDrawHooks
Mod.shownAt, Mod.paintAt, Mod.wordsAt, Mod.placeAt = shownAt, paintAt, wordsAt, placeAt
Mod.showAt, Mod.vertexAt, Mod.textColourAt = showAt, vertexAt, textColourAt
Mod.inCombat = inCombat
Mod.money = money
Mod.now = now
Mod.safeScript = safeScript
Mod.setShown = setShown
Mod.short, Mod.crewName = short, crewName
Mod.toast = toast
