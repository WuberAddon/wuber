-- Module: UI.Driver.State
-- Purpose: Drive tab kit and state: layout constants, helpers (D.kit), engine read-outs, D.Role/Mode,
--   going online and pausing (D.SetOnline, D.SetPaused), advert hooks for the secure overlays
--   (D.AdvertPlan/Target/Clicked/Why, D.PaintAdvert), the console's status line (built, planned, placed, drawn) and its Sell / Raid switch.
-- API: W.Drive, W.Driver, D.screens, D.kit, D.FOLD, D.wide, D.Wide, D.CrewCount, D.Fix, D.Today,
--   D.Stations, D.StationReady, D.PayeeName, D.Role, D.Mode, D.OPEN_WHY, D.ShiftEnded, D.SetOnline,
--   (D.SetOnline(false) asks "N riders are still with you. Close anyway?" when riders are listed),
--   D.CanPause, D.SetPaused, D.AdvertPlan, D.AdvertWhy, D.AdvertTarget, D.AdvertClicked, D.PaintAdvert,
--   D.CrewShards, D.ShiftMinutes, D.SetShiftMinutes, D.CycleShiftMinutes, D.ShiftTimerText, D.CheckShiftTimer,
--   D.RidersHelpedText, D.ShowWuberHourCard, D.CanShowWuberHourPop, D.WuberHourPopBlock, D.WuberHourPopCard, D.WuberHourPopShown, D.ShowWuberHourPop, D.HideWuberHourPop, D.CheckWuberHourPop,
--   D.SetMode, D.CalmSegmented, D.PlaceModeBar
-- Internals: CARD_GAP, Char, Crew, Dest, FOOT_H, HERO_H, IsOpen, IsPaused, IsWarlock, List, MAX_ROWS, N, PAD,
--   PILL_H, Price, LivePrice, Provider, QROW_GAP, QROW_H, Queue, ROW_GAP, ROW_GAP_V, ROW_H, ROW_IN, RaidMode, RidersHere, S, SLOT_H, SLOT_W,
--   STRIP_H, TOP_FIXED, advertOn, call, dr, inCombat, money, now, safeScript, setShown, short, toast; the console's redraw counter
--   (drawEpoch, ensureDrawHooks) and its unchanged-write helpers (shownAt, paintAt, wordsAt, placeAt, showAt, vertexAt, textColourAt);
--   buildStatus, planStatus, layStatus, drawStatus, buildModeBar
-- Uses: (none)
-- Later: UI.Kit (UI.MayOpen, UI.OtherCardUp, UI.ToastShowing, UI.InCinematic, rideActive), UI.WhatsNew (PlaceBeside), UI.Driver.Rows (textW),
--   UI.Driver.Build (D.FuelGauge), UI.Driver.Draw (D.PaintFuel, D.RaidTonight), UI.Driver.Console (D.PillKind, D.PillWord, D.ShowSheet,
--   D.ShowScreen, D.Refresh)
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
-- status line above it (placeStatus). Was a 146 card (a 34 band, a 112 slot) and a 40 row 12 under it: 198, now 148.
-- The big button and the secure Go / Advert overlays take the size and place of the frame they lie over when they are
-- placed (out of a fight), as before.
local SLOT_H = 72 -- (2.9.5) slimmer again on the owner's repeated ask: one-line title, up to two lines of words
local PILL_H = 34 -- (34: a pill's word may still take two lines, Console.lua rowFits)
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

---------------------------------------------------------------------------
-- The status line and the Sell / Raid switch (UI.Driver.Build's buildConsole builds them, the console's draw lays them out)
---------------------------------------------------------------------------

local noGlow = T.NoGlow -- (design round 1) the shared no-op glow, Theme.Widgets
local RowsMod = W.Mod("UI.Driver.Rows")
local function textW(fs) return RowsMod.textW(fs) end -- the words' own width: UI.Driver.Rows loads after this file, so it is asked when it is needed
local GOLD_STEPS = { "heading", "body", "sub", "caption" } -- the take gives up size down the scale (round 30)

-- the status strip, one line: the dot and word, "· 50s to Undercity" (a button: the sheet),
-- and today's take on the right, "8g today (16)" (a click: Earnings)
local function buildStatus(v)
	local s = CreateFrame("Frame", nil, v)
	s:SetPoint("TOPLEFT", v.up, "TOPLEFT", PAD, -2)
	s:SetPoint("TOPRIGHT", v.up, "TOPRIGHT", -PAD, -2)
	s:SetHeight(STRIP_H)
	v.statusBox = s
	s.dot = T.Circle(s, 10, "off", "ARTWORK")
	s.dot:SetPoint("LEFT", s, "LEFT", 4, 0)
	s.halo = noGlow() -- (design 1) no halo round the status dot; drawStatus still colours and shows it
	s.word = T.Text(s, "body", "white", "LEFT", "bold")
	s.word:SetPoint("LEFT", s.dot, "RIGHT", 8, 0)
	s.word:SetWidth(60)
	-- (2.3) the Soul Shard gauge right of the words, the number on it
	s.fuel = D.FuelGauge(s, 34, 16, "caption")
	s.fuel:SetPoint("LEFT", s.word, "RIGHT", 6, 0)
	-- "· 50s to Undercity  ›": opens the price and place sheet
	local fare = CreateFrame("Button", nil, s)
	fare:SetPoint("LEFT", s.fuel, "RIGHT", 2, 0)
	fare:SetSize(160, 26)
	fare:RegisterForClicks("LeftButtonUp")
	fare.fill = T.PillFill(fare, "card", 26, "BACKGROUND", 0)
	fare.fill:SetColor("card") -- (design 1 J) a row with its chevron at the end, not a lone ">"
	fare.text = T.Text(fare, "body", "white", "LEFT", "regular")
	fare.text:SetPoint("LEFT", fare, "LEFT", 5, 0)
	fare.text:SetPoint("RIGHT", fare, "RIGHT", -16, 0)
	fare.text.wuberMin = T.SIZE.caption -- (round 9) a long place name fits by size (down to 11), not "..."
	fare.chev = T.Icon(fare, "back", 9, "muted", "OVERLAY")
	fare.chev:SetPoint("RIGHT", fare, "RIGHT", -5, 0)
	Try(fare.chev, "SetRotation", math.pi)
	safeScript(fare, "OnEnter", function(self) self.fill:SetColor("hover") end)
	safeScript(fare, "OnLeave", function(self) self.fill:SetColor("card") end)
	T.Press(fare, { fill = fare.fill })
	safeScript(fare, "OnClick", function() D.ShowSheet(RaidMode() and "raidpick" or "sheet") end)
	T.Tip(fare, function() return RaidMode() and W.L["No charge for your raid"] or W.L["Price and place"] end, function()
		if RaidMode() then return W.L["Raid summons cost nothing and are only for your own raid. Click to pick which Warlocks summon."] end
		return W.L["Your fare and where you summon riders to. Click to change them, or the name riders see."]
	end)
	v.fare = fare
	s.rides = T.Text(s, "body", "muted", "RIGHT", "regular")
	s.rides:SetPoint("RIGHT", s, "RIGHT", -2, 0)
	s.rides:SetWidth(90)
	s.gold = T.Text(s, "heading", "gold", "RIGHT", "bold")
	s.gold:SetPoint("RIGHT", s.rides, "LEFT", -3, 0)
	s.gold:SetWidth(60)
	local today = CreateFrame("Frame", nil, s)
	today:SetPoint("RIGHT", s, "RIGHT", 0, 0)
	today:SetSize(124, STRIP_H)
	today:EnableMouse(true)
	safeScript(today, "OnMouseUp", function() D.ShowScreen("earnings") end)
	T.Press(today)
	T.Tip(today, function() return RaidMode() and W.L["Summoned tonight"] or W.L["Today"] end, function()
		if RaidMode() then return W.L["Raiders your Warlocks summoned in the last six hours. Click for your earnings from selling."] end
		return W.L["Gold and (rides) since midnight. Click for your earnings: which hours pay best."]
	end)
	v.today = today
	-- (round 9) the fare's room reaches under the take's frame: the fare is on top there, so a click
	-- by its arrow opens the price sheet
	fare:SetFrameLevel(today:GetFrameLevel() + 2)
	local line = T.Line(v.up, "line", 0.7)
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", v.up, "TOPLEFT", PAD, -(STRIP_H + 4))
	line:SetPoint("TOPRIGHT", v.up, "TOPRIGHT", -PAD, -(STRIP_H + 4))
	v.status = s
end

-- The status strip is planned, then placed (text fit group 6), once a paint:
--   statusMeasures(v)           every width the strip may need, each at the size it would be drawn at; nothing is moved
--   planStatus(m, was, combat)  numbers in, the layout out; nothing is measured or moved
--   placeStatus(v, m, plan)     sets what the plan says, whatever stood there before
-- The ladder: what row one gives up, in this order, to keep the fare whole beside it. Nothing; the fare narrows to its
-- smallest size, then the take a size smaller three times, then the fare on two lines, all while "today (16)" stays whole;
-- only then "(16)" for "today (16)" (its tooltip says Today); the take on two lines beside it. (The soul shard picture is the
-- shard count's label: it never gives way.)
-- The first rung with room for the fare is the layout.
-- The fare's row is one rule: the fare has a row of its own under the strip exactly when no rung holds it. A fight never
-- moves it (the rows under the strip, the big button's slot with them, move by that row): it keeps the row of the last paint
-- until the fight ends.
-- Every width is measured from the words alone (never from the size, the form or the row the last paint left), so the same
-- words give the same plan however often it is asked and whatever stood before: nothing can flip, and nothing needs a
-- second look.
local FARE_ROW = 30 -- the fare pill (26) and a gap of 4

-- the room two lines need at the smallest size: the wider line of the best split. A line may break at a space, and either
-- side of a Chinese, Japanese or Korean character (no spaces there). (2.4 fix round, HUNT-130: "Booty Bay" was cut)
local function splitNeed(text, need)
	local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	local chars = {}
	for ch in plain:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
	local function wide(ch) return ch and ch:find("^[\227-\237]") ~= nil end
	local best = need(plain, "caption")
	for i = 1, #chars - 1 do
		if chars[i] == " " or wide(chars[i]) or wide(chars[i + 1]) then
			local left = table.concat(chars, "", 1, i):gsub("%s+$", "")
			local right = table.concat(chars, "", i + 1):gsub("^%s+", "")
			if left ~= "" and right ~= "" then best = math.min(best, math.max(need(left, "caption"), need(right, "caption"))) end
		end
	end
	return math.ceil(best) + 22
end

-- statusMeasures(v) -> m: the widths as the game draws them, with the kit's margin (T.FitWidth: the game's own measure, in the
-- client's font too for Russian, Korean and Chinese).
--   m.room   the strip less the dot and the word
--   m.fuel   the shard count as it stands, with its picture
--   m.rides  full; short ("(16)", nil when the words have no short form); small (the form in use at the smallest size, for
--            the take on two lines)
--   m.gold   the take at each of GOLD_STEPS
--   m.fare   nil while the pill is hidden (a crew helper's strip), else w (its own size), own (w with the spare the first rung
--            asks), min (its smallest size), two (two lines)
-- The probe is the kit's own label (fs nil), never the strip's labels: a label fitted to a smaller size or to two lines by the
-- last paint measures the same as a fresh one.
local function statusMeasures(v)
	local s, fs = v.status, v.fare.text
	local function words(text, size, weight) return math.ceil(T.FitWidth(nil, text, size, weight)) + 1 end
	-- (round 13, I18) the word with a little spare: the game draws it a touch wider than measured
	local m = { strip = SLOT_W, wordW = math.ceil(textW(s.word) * 1.06) + 1 }
	-- (2.9.1) the Part-time clock after the word, while it shows (not a raid, not a crew helper)
	local wantClock = v.clock ~= nil and (v.clock:IsShown() or (s.clockHid == true and (not v.wuberDrawn or v.wuberDrawn.clock ~= false)))
	m.clock = wantClock and ((N(v.clock:GetWidth()) or 40) + 4) or 0
	m.room = SLOT_W - 22 - m.wordW - (s.pioneerShift or 0) - m.clock -- (a Pioneer's badge before the dot takes room too)
	-- (2.9.1) Skip (or Gift ride) at the line's end, in the take's place while it shows: its width, its word measured
	if v.skip and v.skip:IsShown() then
		local word = v.skip.label.wuberText or S(v.skip.label:GetText()) or ""
		m.skip = math.max(58, N(v.skip:GetWidth()) or 58, math.ceil(N(T.FitWidth(nil, word, "sub", "medium")) or 0) + 20)
	end
	m.fuel = s.fuel and N(s.fuel.w) or 34 -- (design 1 J) the shard words' width
	-- (2.9.1) a long Skip word (German, Russian) and the clock do not both fit the line: the clock steps aside
	-- while Skip shows (Skip is the ride's own button; the clock comes back when it goes)
	if m.skip and m.clock > 0 and m.room - (m.fuel + 8) - (m.skip + 4) < 2 then
		m.room = m.room + m.clock
		m.clock, m.clockOff = 0, true
	end
	-- (2.9.1) still no room (the Russian word after a long status word): the shard gauge steps aside as well, and a shown fare
	-- takes its own row; both come back when Skip goes
	if m.skip and m.room - (m.fuel + 8) - (m.skip + 4) < 2 and s.fuel and (s.fuel:IsShown() or s.fuelHid) then
		m.fuel, m.fuelOff = -8, true
	end
	-- (round 13, I18) "today (16)" may say only "(16)"; both forms come from the day's count (s.todayRides, drawStatus), so the
	-- form shown last paint decides nothing
	local n = s.todayRides
	m.ridesFull = n and W.Lf("today (%s)", n) or s.rides.wuberText or S(s.rides:GetText()) or ""
	m.ridesShort = n and ("(" .. n .. ")") or nil
	m.rides = { full = words(m.ridesFull, "body", "regular"), short = m.ridesShort and words(m.ridesShort, "body", "regular") or nil,
		small = words(m.ridesShort or m.ridesFull, "caption", "regular") }
	-- (round 47, AUD-160) the take is measured at every size it may take: its size from the last paint decides nothing
	local take = s.gold.wuberText or S(s.gold:GetText()) or ""
	m.gold = {}
	for i, size in ipairs(GOLD_STEPS) do m.gold[i] = words(take, size, "bold") end
	-- (round 47, AUD-161) a hidden fare pill needs no room
	if v.fare:IsShown() then
		-- (round 9) plus 5 left, 16 for the chevron and a spare 3
		local text = fs.wuberText or ""
		local function need(t, size) return T.FitWidth(nil, t, size, fs.wuberWeight) end
		local w = math.ceil(need(text, "body")) + 24
		m.fare = { w = w, own = math.ceil(w * 1.06), min = math.ceil(need(text, "caption")) + 24, two = splitNeed(text, need) }
		if m.fuelOff then m.fare.cut = true end -- (2.9.1) with the gauge aside the fare takes its own row (it is anchored to the gauge)
	end
	return m
end

-- planStatus(m, was, combat) -> plan. was: the plan of the last paint (only its fareRow is read, and only in a fight).
-- plan: fareRow (the fare has the row under the strip), rides ("full" or "short"), gold (an index
-- of GOLD_STEPS), stacked (the take on two lines), ridesW, goldW, take (the take's room), and for a shown fare fareLines, fareW.
local function planStatus(m, was, combat)
	local fare, rides, gold = m.fare, m.rides, m.gold
	local form = rides.short and "short" or "full"
	local rungs = {}
	local function rung(ridesForm, step, need, stacked)
		local take = stacked and (math.max(rides.small, gold[step]) + 3) or (rides[ridesForm] + gold[step] + 6)
		if m.skip then take = m.skip + 4 end -- (2.9.1) Skip stands in the take's place
		rungs[#rungs + 1] = { rides = ridesForm, gold = step, need = need, stacked = stacked == true, take = take,
			room = m.room - (m.fuel + 8) - take }
	end
	rung("full", 1, "own")
	for step = 1, #gold do rung("full", step, "min") end
	rung("full", #gold, "two")
	if form ~= "full" then
		rung(form, #gold, "two")
	end
	rung(form, #gold, "two", true)
	-- the first rung with room for the fare beside the take (inRow), or for row one's own parts alone
	local function first(inRow)
		for i, r in ipairs(rungs) do
			if r.room >= (inRow and fare[r.need] or 0) then return i end
		end
	end
	-- (fare.cut: the game drew these words cut in row one, whatever was measured: no rung holds them)
	local fits = fare and not fare.cut and first(true) or nil
	-- its own row exactly when no rung holds it (a hidden fare has none); a fight moves nothing under the strip
	local row = fare ~= nil and fits == nil
	if combat then row = was ~= nil and was.fareRow == true end
	local r
	if not fare then
		r = rungs[1] -- (round 47, AUD-161) a hidden fare asks nothing of row one: no short word, no smaller take
	elseif row then
		r = rungs[first(false) or #rungs] -- its own row: row one gives way only as far as its own parts need
	else
		r = rungs[fits or #rungs] -- (in a fight no rung may hold it: the last one, squeezed, until the fight ends)
	end
	local plan = { fareRow = row, rides = r.rides, gold = r.gold, stacked = r.stacked, take = r.take,
		ridesW = r.stacked and rides.small or rides[r.rides], goldW = gold[r.gold] }
	if fare and row then
		-- one line at its own size, as wide as its words, the strip's width at most
		plan.fareLines, plan.fareW = 1, math.min(m.strip, fare.w)
	elseif fare then
		local two = r.need == "two"
		local w = two and math.min(fare.min, math.max(60, r.room)) or fare.w
		plan.fareLines = two and 2 or 1
		plan.fareW = math.max(math.min(60, math.max(r.room, 20)), math.min(r.room, w)) -- (design 1 J) never wider than the room the take leaves
		if two then plan.fareW = math.max(plan.fareW, math.min(r.room, fare.two)) end -- two lines hold their longer line
	end
	return plan
end

-- placeStatus(v, m, plan): every size, word, width and anchor the plan names, set whatever the last paint left
local function placeStatus(v, m, plan)
	local s, fs = v.status, v.fare.text
	local function size(label, name, weight)
		if label.wuberBase ~= T.SIZE[name] or label.wuberPx ~= T.SIZE[name] then pcall(T.SetFont, label, name, weight) end
	end
	s.word:SetWidth(m.wordW)
	-- (2.9.1) the shard gauge follows the Part-time clock when it shows, else the word; Skip hides today's take
	local clockOff = m.clockOff == true
	if clockOff ~= (s.clockHid == true) then
		s.clockHid = clockOff or nil
		if v.clock then
			v.clock:SetShown(not clockOff and (not v.wuberDrawn or v.wuberDrawn.clock ~= false))
		end
	end
	local fuelOff = m.fuelOff == true
	if fuelOff ~= (s.fuelHid == true) then
		s.fuelHid = fuelOff or nil
		s.fuel:SetShown(not fuelOff)
	end
	local after = m.clock > 0 and "clock" or "word"
	if s.fuelAfter ~= after then
		s.fuelAfter = after
		s.fuel:ClearAllPoints()
		s.fuel:SetPoint("LEFT", after == "clock" and v.clock or s.word, "RIGHT", 6, 0)
	end
	local skipOn = m.skip ~= nil
	if s.skipOn ~= skipOn then
		s.skipOn = skipOn
		for _, x in ipairs({ s.gold, s.rides, v.today }) do if skipOn then x:Hide() else x:Show() end end
	end
	if skipOn and math.abs((N(v.skip:GetWidth()) or 0) - m.skip) > 0.5 then v.skip:SetWidth(m.skip) end
	local rides = plan.rides == "short" and m.ridesShort or m.ridesFull
	if (s.rides.wuberText or S(s.rides:GetText()) or "") ~= rides then s.rides:SetText(rides) end
	size(s.gold, GOLD_STEPS[plan.gold], "bold")
	size(s.rides, plan.stacked and "caption" or "body", "regular")
	if (s.stacked == true) ~= plan.stacked then
		s.stacked = plan.stacked
		s.gold:ClearAllPoints()
		s.rides:ClearAllPoints()
		if plan.stacked then
			s.gold:SetPoint("TOPRIGHT", s, "TOPRIGHT", -2, -3)
			s.rides:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -2, 3)
		else
			s.rides:SetPoint("RIGHT", s, "RIGHT", -2, 0)
			s.gold:SetPoint("RIGHT", s.rides, "LEFT", -3, 0)
		end
	end
	s.rides:SetWidth(plan.ridesW)
	s.gold:SetWidth(plan.goldW)
	v.today:SetWidth(plan.take + (plan.stacked and 1 or 4))
	-- the fare's row: the strip stays where it is and the console under it (v.up, the scroll) starts lower by the row.
	-- v.stripExtra is read by Console.lua's drawControls later in the same paint, and the paint ends by docking the big button
	-- over its slot (D.SyncDock), so nothing is asked to draw again
	local extra = plan.fareRow and FARE_ROW or 0
	if v.stripExtra ~= extra then
		v.stripExtra = extra
		s:ClearAllPoints()
		s:SetPoint("TOPLEFT", v.up, "TOPLEFT", PAD, extra - 2)
		s:SetPoint("TOPRIGHT", v.up, "TOPRIGHT", -PAD, extra - 2)
		v.fare:ClearAllPoints()
		if plan.fareRow then v.fare:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -2) else v.fare:SetPoint("LEFT", s.fuel, "RIGHT", 2, 0) end
	end
	if not m.fare then return end
	-- two lines at the smallest size (the strip is tall enough), or one line fitted by size (T.Fit), never "..."
	local two = plan.fareLines == 2
	if two and not fs.wuberLines then
		fs.wuberMin = nil
		pcall(T.SetFont, fs, "caption", fs.wuberWeight)
		fs.wuberLines = 2
		fs:SetHeight(STRIP_H)
	elseif not two and fs.wuberLines then
		fs.wuberLines = nil
		fs.wuberMin = T.SIZE.caption
		pcall(T.SetFont, fs, "body", fs.wuberWeight)
		pcall(fs.SetWordWrap, fs, false)
	end
	v.fare:SetWidth(plan.fareW)
	fs.wuberRoom = plan.fareW - 21 -- (the room before the strip is laid out)
	T.Fit(fs)
end

-- The strip's widths follow its words: the word, the take on the right, the fare between.
local function layStatus(v)
	local s, fs = v.status, v.fare.text
	local ep, combat = Mod.drawEpoch or 0, inCombat()
	local wordText = s.word.wuberText or S(s.word:GetText()) or ""
	local pio = s.pioneerShift or 0
	local clockOn = v.clock ~= nil and (v.clock:IsShown() or (s.clockHid == true and (not v.wuberDrawn or v.wuberDrawn.clock ~= false)))
	local clockW = clockOn and (N(v.clock:GetWidth()) or 40) or 0
	local skipOn = v.skip ~= nil and v.skip:IsShown()
	local skipText = skipOn and (v.skip.label.wuberText or S(v.skip.label:GetText()) or "") or ""
	local fuelW = s.fuel and N(s.fuel.w) or 34
	local ridesN = s.todayRides
	local ridesText = s.rides.wuberText or S(s.rides:GetText()) or ""
	local goldText = s.gold.wuberText or S(s.gold:GetText()) or ""
	local fareOn = v.fare:IsShown()
	local fareText = fareOn and (fs.wuberText or "") or ""
	local k = v.statusCache
	if v.statusPlan ~= nil and k and k.ep == ep and k.combat == combat and k.poppins == T.poppins
		and k.wordText == wordText and k.pio == pio and k.clockOn == clockOn and k.clockW == clockW
		and k.skipOn == skipOn and k.skipText == skipText and k.fuelW == fuelW
		and k.ridesN == ridesN and k.ridesText == ridesText and k.goldText == goldText
		and k.fareOn == fareOn and k.fareText == fareText then
		return
	end
	local m = statusMeasures(v)
	local plan = planStatus(m, v.statusPlan, combat)
	placeStatus(v, m, plan)
	-- the game's own answer: placed in row one and still cut at its smallest size (a client font drawn larger than measured, a
	-- word that will not break): planned once more with that known, which gives it its own row out of a fight
	if m.fare and not plan.fareRow and not combat and T.poppins == false and (fs.wuberText or ""):find("[\128-\255]") and Try(fs, "IsTruncated") == true then
		m.fare.cut = true
		plan = planStatus(m, v.statusPlan, combat)
		placeStatus(v, m, plan)
	end
	v.statusPlan = plan
	if not k then
		k = {}
		v.statusCache = k
	end
	k.ep, k.combat, k.poppins, k.wordText, k.pio = ep, combat, T.poppins, wordText, pio
	k.clockOn, k.clockW, k.skipOn, k.skipText, k.fuelW = clockOn, clockW, skipOn, skipText, fuelW
	k.ridesN, k.ridesText, k.goldText = ridesN, s.rides.wuberText or S(s.rides:GetText()) or "", goldText
	k.fareOn, k.fareText = fareOn, fareText
end

local STATUS = W.LWords(function() return {
	open = { W.L["Open"], "glow" }, paused = { W.L["Paused"], "amber" }, closed = { W.L["Closed"], "off" }, combat = { W.L["In combat"], "red" },
	-- raid summons
	ropen = { W.L["Running"], "glow" }, rpaused = { W.L["Paused"], "amber" }, rclosed = { W.L["Stopped"], "off" },
} end)

local function drawStatus(v)
	ensureDrawHooks()
	local s = v.status
	D.PaintFuel(s.fuel)
	local key = inCombat() and "combat" or (IsOpen() and ((IsPaused() or dr("AutoPauseReason") ~= nil) and "paused" or "open") or "closed") -- (2.4.9) the automatic pause counts as a pause, as on the fuel
	local helper = D.Role() == "helper"
	if helper and key == "closed" then key = "open" end
	local raid = RaidMode()
	if raid and key ~= "combat" then key = "r" .. key end
	-- (2.9.1) the Part-time clock and Skip are on this line now: shown (and Skip's word set) before it is laid out
	local skipOn = D.PillKind() ~= nil
	shownAt(v, "clock", not helper and not raid)
	shownAt(v, "skip", skipOn)
	if skipOn then wordsAt(v.skip.label, D.PillWord()) end
	local st = STATUS[key]
	local pb = T.ShowPioneer(s, "pioneer", T.PioneerLook(W.myKey), 16, nil, true, W.myKey) -- mine, left of the dot
	if pb then pb:ClearAllPoints() pb:SetPoint("LEFT", s, "LEFT", 0, 0) end
	if (s.pioneerShift or 0) ~= (pb and 20 or 0) then
		s.pioneerShift = pb and 20 or 0
		s.dot:ClearAllPoints()
		s.dot:SetPoint("LEFT", s, "LEFT", 4 + s.pioneerShift, 0)
	end
	vertexAt(s.dot, T.RGB(st[2]))
	vertexAt(s.halo, T.RGB(st[2], 0.45))
	showAt(s.halo, key ~= "closed" and key ~= "rclosed") -- hidden when closed, never an alpha change
	-- (arcane fx) the wisp swarm circling the status dot while the service is open: a light accent drawn on Full only
	-- (W.FX hides it on Light / Off / Reduce motion), a plain click-through frame with no text; made on first use
	local wantWisps = key == "open" or key == "ropen"
	if wantWisps and not s.wisps and W.FX and type(W.FX.Flipbook) == "function" then
		-- inside a box that clips it round the dot (4 either side, the strip's height), so it never hangs past the strip
		-- or over a Pioneer's badge or the status word; placed below, with the dot
		local box = type(W.FX.Clip) == "function" and W.FX.Clip(s) or s
		if box ~= s then
			box:SetWidth(18)
			s.wispBox = box
		end
		local okW, wisps = pcall(W.FX.Flipbook, box, "wisp_swarm", 28)
		if okW and wisps then
			wisps:SetPoint("CENTER", s.dot, "CENTER", 0, 0)
			wisps:SetAlpha(0.7)
			s.wisps = wisps
		end
	end
	if s.wispBox and (s.wispPlaced ~= (s.pioneerShift or 0) or s.wispPlacedEpoch ~= drawEpoch) then
		s.wispPlaced, s.wispPlacedEpoch = s.pioneerShift or 0, drawEpoch
		s.wispBox:ClearAllPoints()
		s.wispBox:SetPoint("TOPLEFT", s, "TOPLEFT", s.pioneerShift or 0, 0)
		s.wispBox:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", s.pioneerShift or 0, 0)
	end
	if s.wisps then showAt(s.wisps, wantWisps) end
	local c = Char()
	local cap = c and S(c.captain) or nil
	local lastRide = not helper and not raid and key ~= "combat" and dr("LastRide") == true
	local word
	if helper then
		word = W.Lf("%s's crew", cap and cap ~= "" and crewName(cap) or W.L["Your captain"])
	elseif lastRide then
		local left = N(dr("UnfinishedCount")) or 0
		if left == 0 then left = N(dr("LastRideOwed")) or 0 end -- (#920) only the thank-you or uninvite is left
		word = W.Plural(left, "Last ride: %d rider to go", "Last ride: %d riders to go")
	else
		word = st[1]
	end
	wordsAt(s.word, word)
	textColourAt(s.word, T.RGB((key == "closed" or key == "rclosed") and "muted" or "white"))
	-- (round 9) no "· " before the fare: the pill and its chevron set it apart (and the room is tight)
	if raid then
		-- (2.8.2) the state words are already set above (a raid has no last ride, so a driver's word is st[1] there too)
		wordsAt(v.fare.text, T.Code("glow") .. W.L["No charge"] .. "|r")
		showAt(v.fare, not helper)
		wordsAt(s.gold, tostring(D.RaidTonight()))
		wordsAt(s.rides, W.L["summoned tonight"])
		s.todayRides = nil
		layStatus(v)
		return
	end
	-- 2+ stations: one price, each Warlock summons where they stand
	local nst = #D.Stations()
	local whOn = dr("WuberHourActive") == true
	local liveP = LivePrice()
	local fareTxt = nst >= 2 and W.Plural(nst, "%2$s to %1$d place", "%2$s to %1$d places", T.Code("gold") .. money(liveP) .. "|r") or W.Lf("%s to %s", T.Code("gold") .. money(liveP) .. "|r", W.PlaceLabel(Dest()))
	if whOn then fareTxt = fareTxt .. " · " .. T.Code("gold") .. W.L["WUBER HOUR"] .. "|r" end
	wordsAt(v.fare.text, fareTxt)
	showAt(v.fare, not helper)
	local rides, copper = D.Today()
	wordsAt(s.gold, copper > 0 and money(copper) or "0g")
	wordsAt(s.rides, W.Lf("today (%s)", rides))
	s.todayRides = rides
	layStatus(v)
end

-- Sell summons / Raid summons: only for characters that set up driving
function D.SetMode(m)
	if type(DR.SetMode) ~= "function" then
		toast(W.L["Raid summons aren't ready in this Wuber yet"], "warn")
		return false
	end
	if m == dr("Mode") then return true end
	local ok, why = call(DR.SetMode, m)
	if ok == false then toast(S(why) or W.L["Couldn't switch"], "warn") end
	D.Refresh(true)
	return ok ~= false
end

-- A segmented choice made calm (round 7): gold is for the big button; the chosen part is a
-- violet pill with ink words (item 2 of the design audit), the others muted (UI_Drive.lua's Earnings uses it too).
-- T.Segmented lights the chosen part with its own opaque pill (shown or hidden, never an
-- alpha change); this only sets its look: no gold glow (ghost), the lighter pill, white words.
function D.CalmSegmented(seg)
	seg.bg:SetColor("panel")
	seg.onStyle, seg.onText = "ghost", "ink"
	seg.litFor = function() return "glow" end
	seg:SetValue(seg.value)
	return seg
end

-- (design 2, P2) The switch sits IN the window's header zone, at the left: 16 from the edge, on the line of the
-- header's buttons, ending 8 before the leftmost of them (UI.HeadRoom(): folded they are over this pane; unfolded
-- they are over the side pane and the switch is as wide as the pane less its margins). Its words keep their size
-- and are never cut: the space at each side of a word shrinks (12 down to 3: beside all three buttons the switch
-- is 191 wide, a half 93.5, and "Raid summons" measures 86), and when even that is too little the
-- switch goes back under the buttons, full width, as (design 2, C) had it. Called on every draw of the controls
-- (the fold button comes and goes, the window folds); lays out only on a change.
-- Returns inZone, the switch's width, the widest word.
-- (r54 E) the game draws regular and medium text 6 to 8 per cent wider than the width table says (the game's own check, 24 Nov: "Raid summons"
-- cut on every folded console), so a word is measured with 8 per cent over (the table is at most 7.7 under) and may touch the switch's halves' edges before the switch leaves the zone, and with the game's own width when it gives one.
local MODE = { h = 28, left = 16, gap = 8, pad = 12, minPad = 0, safety = 1.08 }
local function wordWidth(label)
	local w = (N(T.MeasureText(label:GetText(), "sub", "medium")) or 0) * MODE.safety
	local real = type(label.GetUnboundedStringWidth) == "function" and N(label:GetUnboundedStringWidth())
		or (type(label.GetStringWidth) == "function" and N(label:GetStringWidth())) or 0
	return math.max(w, real)
end
function D.PlaceModeBar(v)
	local seg = v and v.modeBar
	if not seg then return false end
	local UI = W.UI
	local room = type(UI.HeadRoom) == "function" and N(UI.HeadRoom()) or 0
	local w = SLOT_W + PAD * 2 - MODE.left - (room > 0 and (room + MODE.gap) or MODE.left)
	local need = 0
	for _, b in ipairs(seg.buttons) do
		need = math.max(need, wordWidth(b.label))
	end
	local zone = need + MODE.minPad * 2 <= (w - 4) / 2
	local x, y = MODE.left, -((N(UI.HEAD_H) or 56) - MODE.h) / 2
	if not zone then w, x, y = SLOT_W, PAD, -((N(UI.HEAD_ROW) or 44) + 4) end
	seg.room, seg.zone = room, zone
	local key = w .. (zone and " zone" or " row")
	if seg.placed ~= key then
		seg.placed = key
		seg:ClearAllPoints()
		seg:SetPoint("TOPLEFT", v, "TOPLEFT", x, y)
		seg:SetWidth(w)
		if W.UI and W.UI.HeadHit then pcall(W.UI.HeadHit) end
		local bw = (w - 4) / 2
		local pad = math.max(MODE.minPad, math.min(MODE.pad, math.floor((bw - need) / 2)))
		for i, b in ipairs(seg.buttons) do
			b:SetWidth(bw)
			b:ClearAllPoints()
			b:SetPoint("LEFT", seg, "LEFT", 2 + (i - 1) * bw, 0)
			b.label:ClearAllPoints()
			b.label:SetPoint("LEFT", b, "LEFT", pad, 0)
			b.label:SetPoint("RIGHT", b, "RIGHT", -pad, 0)
			b.label.wuberRoom = bw - pad * 2
			T.Fit(b.label)
		end
	end
	return zone, w, need
end

local function buildModeBar(v)
	local seg = T.Segmented(v, {
		{ value = "sell", label = W.L["Sell summons"], tip = W.L["Paying riders from anywhere: they find you on the map and in chat, and pay the Warlock who summons them."] },
		{ value = "raid", label = W.L["Raid summons"], tip = W.L["Summons at no charge for your own raid: raiders type 123 in raid chat and your Warlocks bring them to where they stand."] },
	}, "sell", function(m) D.SetMode(m) end, SLOT_W, MODE.h)
	D.CalmSegmented(seg)
	seg:SetValue("sell")
	seg:Hide()
	v.modeBar = seg
	D.PlaceModeBar(v)
	-- (#36) the switch lies in the header zone, under the window's drag strip: the strip leaves it free (UI.HeadHit)
	if W.UI and W.UI.HeadControl then
		W.UI.HeadControl(seg)
		seg:HookScript("OnShow", function() pcall(W.UI.HeadHit) end)
		seg:HookScript("OnHide", function() pcall(W.UI.HeadHit) end)
	end
	-- the fold button comes and goes between two draws (UI.HeadLayout): the switch follows on the next frame, and
	-- the console is drawn again only when the switch changed between the zone and its own row (the rows under it move)
	safeScript(seg, "OnUpdate", function(self)
		local room = type(W.UI.HeadRoom) == "function" and N(W.UI.HeadRoom()) or 0
		if room == self.room then return end
		local was = self.zone
		if D.PlaceModeBar(v) ~= was and type(D.Refresh) == "function" then D.Refresh(true) end
	end)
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
Mod.buildStatus, Mod.buildModeBar = buildStatus, buildModeBar
Mod.planStatus, Mod.layStatus, Mod.drawStatus = planStatus, layStatus, drawStatus
Mod.money = money
Mod.now = now
Mod.safeScript = safeScript
Mod.setShown = setShown
Mod.short, Mod.crewName = short, crewName
Mod.toast = toast
