-- Module: UI.Driver.State
-- Purpose: Drive tab kit and state: layout constants, helpers (D.kit), engine read-outs, D.Role/Mode,
--   going online and pausing (D.SetOnline, D.SetPaused), advert hooks for the secure overlays
--   (D.AdvertPlan/Target/Clicked/Why, D.PaintAdvert), the console's status line (built, planned, placed, drawn) and its Sell / Raid switch.
-- API: W.Drive, W.Driver, D.screens, D.kit, D.FOLD, D.wide, D.Wide, D.CrewCount, D.Fix, D.Today,
--   D.Stations, D.StationReady, D.PayeeName, D.Role, D.Mode, D.OPEN_WHY, D.ShiftEnded, D.SetOnline,
--   (D.SetOnline(false) asks "N riders are still with you. Stop anyway?" when riders are listed: D.RidersListed() -> how many),
--   D.CanPause, D.SetPaused, D.AdvertPlan([which]), D.AdvertWhy, D.AdvertTarget, D.AdvertClicked, D.PaintAdvert,
--   D.CrewShards, D.ShiftMinutes, D.SetShiftMinutes, D.CycleShiftMinutes, D.ShiftTimerText, D.CheckShiftTimer,
--   D.RidersHelpedText, D.ConsoleHasCard, D.SetMode, D.CalmSegmented, D.PlaceModeBar,
--   Mod.Data({ view = "row" | "state" | "fare" | "take" }, out), Mod.Offers() (the buttons round the big one as they are now), Mod.Acts
-- Internals: CARD_GAP, Char, Crew, Dest, FOOT_H, HERO_H, IsOpen, IsPaused, IsWarlock, List, MAX_ROWS, N, PAD,
--   PILL_H, Price, LivePrice, Provider, QROW_GAP, QROW_H, Queue, ROW_GAP, ROW_GAP_V, ROW_H, ROW_IN, RaidMode, RidersHere, S, SLOT_H, SLOT_W,
--   STRIP_H, TOP_FIXED, advertOn, call, dr, inCombat, money, now, safeScript, setShown, short, toast; the console's redraw counter
--   (drawEpoch, ensureDrawHooks) and its unchanged-write helpers (shownAt, paintAt, wordsAt, placeAt, showAt, vertexAt, textColourAt);
--   buildStatus, planStatus, layStatus, drawStatus, paintAdvert, buildModeBar
-- Uses: (none)
-- Later: UI.Driver.Rows (textW),
--   UI.Driver.Build (buildGauge, paintGauge), UI.Driver.Draw (Mod.Shows, D.RaidTonight), UI.Driver.Console (D.PillKind, D.ActionTip, D.ShowSheet,
--   D.ShowScreen, D.Refresh)
-- Events: listens On PLAYER_REGEN_DISABLED, PLAYER_REGEN_ENABLED, PLAYER_CONTROL_LOST, ZONE_CHANGED_NEW_AREA, PLAYER_ENTERING_WORLD,
--   Listen DRIVE_STATE, DRIVE_REMOVED, DRIVE_MODE (2.3: fires PAGE), SETTINGS, DRIVE_LOG, DRIVE, RIDE, MAYOPEN_CLOSED, DRIVE_EARNINGS_RESET; fires SETTINGS, PAGE; the built tab `ui` (old line 52) is owned by UI.Driver.Console;
--   read here as D.ui
-- Standalone: no
-- Test: tests/v3_slots_console/, tests/ui/driver/state_test.lua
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
-- (3.0.0) Two riders at once with one first name ("Dan Hill" and "Dan Hale") would look the same: those two are shown by their
-- whole names. Counted once a moment, from the queue and the raid's list, and only while there are two people to mix up.
local twins = { who = {}, two = {} } -- a first name -> whose it is; the same -> true when it is two people's
local function countNames(list)
	for _, c in pairs(type(list) == "table" and list or {}) do
		local name = type(c) == "table" and S(c.name)
		if name then
			local first, key = W.Short(name), W.Key(name) or name
			if (twins.who[first] or key) ~= key then twins.two[first] = true end
			twins.who[first] = key
		end
	end
end
local function formOf(name)
	local queue, raid = DR.customers, DR.raidRows
	local a, b = type(queue) == "table" and next(queue), type(raid) == "table" and next(raid)
	if not ((a and (b or next(queue, a))) or (b and next(raid, b))) then return nil end
	local t = now()
	if twins.at ~= t then
		twins.at, twins.who, twins.two = t, {}, {}
		countNames(queue)
		countNames(raid)
	end
	return next(twins.two) and twins.two[W.Short(name)] and "full" or nil
end
local function recount() twins.at = nil end
W.Listen("DRIVE_STATE", recount)
W.Listen("DRIVE_REMOVED", recount)
local function short(n)
	n = S(n) or "?"
	return W.ShowName(n, "rider", formOf(n))
end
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
	-- (3.0.0) in a crew it is the captain's fare as heard (DR.char): an older Wuber lets them ask less than one may set here
	local floor = c and (S(c.captain) or "") ~= "" and W.MIN_PRICE_HEARD or W.MIN_PRICE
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
	return { label = label, run = run, tip = S(fix.tip), off = S(fix.off), sig = S(fix.sig) }
end

-- today's rides and gold (the log when Drive_Log has it, else this session's count)
function D.Today()
	local t = N(call(time))
	local since = t and N(dr("DayStart", t))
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
	local k = S(dr("PayeeKey", c)) -- (nil while it is open who summons them)
	if not k or k == W.myKey then return nil end
	return crewName(S(dr("WhoIs", k)) or k)
end

-- (3.0.0) somebody else leads the group and nobody of us can invite: the sentence about it, else nil
function D.LeadLine()
	if not dr("LedByOther") then return nil end
	local _, name = dr("LeaderOf")
	if not S(name) then return nil end
	local who = W.ShowName(name, "driver", "full")
	return W.Lf("%s leads the group: only the leader can invite. Ask %s to make you leader.", who, who)
end

---------------------------------------------------------------------------
-- Which view: the console, the setup (any class, until there is a crew), or another addon driving
---------------------------------------------------------------------------

-- (3.0.0) Who stands in a driver's group as their clicker sees a clicker's page before the Yes too (DR.WantedBy): nothing to open there.
function D.Role()
	local r = (dr("OnlyClicks") or dr("WantedBy")) and "helper" or S(dr("Role"))
	if r then return r end
	return IsWarlock() and "driver" or nil
end

function D.Mode()
	if dr("Lock") == "rr" or Provider() then return "provider" end
	local role = D.Role()
	if role == "helper" then return "console" end
	-- (3.0.0) without a crew the setup itself stands there, for any class (UI.Driver.Wizard), until the first Open; D.settingUp: the
	-- crew is being filled on it
	if role ~= "driver" then return "setup" end
	local c = Char()
	if c and not RaidMode() and not IsOpen() and #Queue() == 0 and (D.settingUp or D.CrewCount() == 0) then
		if D.settingUp or not (W.Advanced and W.Advanced()) then return "setup" end
		if c.wizard ~= true and c.welcomed ~= true then return "setup" end
	end
	return "console"
end

---------------------------------------------------------------------------
-- Going online (GO ONLINE = Open), pausing
---------------------------------------------------------------------------

-- why DR.SetOpen said no, in plain words
D.OPEN_WHY = W.LWords(function() return {
	summoner = W.L["You need a Warlock"],
	lead = W.L["You need lead or assist in your raid"],
	class = W.L["Set up driving first"],
	rr = W.L["Your old summoning addon is still on"],
	provider = W.L["Another addon drives for you right now"],
	member = W.L["Your driver starts and stops the raid summons."],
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
	if RaidMode() or dr("WantedBy") or D.Role() ~= "helper" then return nil end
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
		and not (W.UI.Closing and W.UI.Closing()) -- (a window on its way out: the toast)
	if onDrive and D.ShowSheet("shift") then return D.lastShift end
	-- (round 13, I11) the crew's whole takings, as the card's headline
	toast(W.Lf("Shift closed: %s · %s. Click for your summary.", W.Plural(rides, "%d ride", "%d rides"), D.lastShift.copper + D.lastShift.crewCopper > 0 and money(D.lastShift.copper + D.lastShift.crewCopper) or "0g"), "found", function()
		if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("console") end
		D.ShowSheet("shift")
	end)
	return D.lastShift
end

-- (decisions round, FAB-02) Close with riders still listed asks first: "2 riders are still with you.
-- Stop anyway?" Yes closes as before, Cancel leaves it open. Grey lead rows and finished rides are not riders.
local CLOSE_ASK = "WUBER_CLOSE_RIDERS"
function D.RidersListed()
	if type(DR.UnfinishedCount) == "function" then return DR.UnfinishedCount() end
	local n = 0
	for _, c in pairs(type(DR.customers) == "table" and DR.customers or {}) do
		if type(c) == "table" and c.state ~= "lead" and c.state ~= "done" and c.state ~= "paid" then n = n + 1 end
	end
	return n
end

local setOnline

-- true when the question is up (the close waits for the answer). yes: what Yes does instead of closing
local function askClose(n, yes)
	local dialogs, show = rawget(_G, "StaticPopupDialogs"), rawget(_G, "StaticPopup_Show")
	if type(dialogs) ~= "table" or type(show) ~= "function" then return false end
	dialogs[CLOSE_ASK] = {
		text = W.Plural(n, "%d rider is still with you. Stop anyway?", "%d riders are still with you. Stop anyway?"),
		button1 = W.L["Last ride"], button2 = W.L["Cancel"], button3 = W.L["Yes"],
		OnAccept = function()
			if type(DR.SetLastRide) == "function" then W.Safe("last ride", DR.SetLastRide, true) end
		end,
		OnCancel = function() end,
		OnAlt = function() W.Safe("close", yes or setOnline, false) end,
		OnShow = function(self) W.Safe("close", DR.QuestionFront, self) end,
		OnHide = function(self) W.Safe("close", DR.QuestionBack, self) end,
		timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
	}
	local ok, dlg = pcall(show, CLOSE_ASK)
	return ok and dlg ~= nil
end

-- (2.5.3) waitCrew: open with a short crew, paused for it (3.0.0: no button asks for this)
function D.SetOnline(on, waitCrew, noAsk)
	on = on and true or false
	if not on and not noAsk and IsOpen() and not RaidMode() and D.Role() == "driver" then
		local n = D.RidersListed()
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
			if why then toast(why == "crew" and dr("CrewLine") or D.OPEN_WHY[why] or tostring(why), "warn", nil, true, btns) end
			if (why == "crew" or why == "class" or why == "summoner") and not (W.Advanced and W.Advanced()) and D.CrewCount() == 0
				and D.Role() ~= "helper" and W.UI and type(W.UI.ShowDrive) == "function" then -- (the setup stands there)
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
	-- (3.0.0: Advanced mode only: a new driver types no adverts of their own)
	if on and not RaidMode() and D.Role() == "driver" and IsOpen() and not c.advertTipShown and (not W.Advanced or W.Advanced()) then
		c.advertTipShown = true
		toast(W.L["Tip: put the word Wuber in any advert you type yourself. Wuber players' addons hear it and find you."], "info")
	end
	if on then D.settingUp = nil end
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
		c.shiftEndsAt, c.shiftOnce = m > 0 and (nowWall() + m * 60) or 0, nil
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
		local mins = N(c.shiftOnce) or D.ShiftMinutes() -- (this once: the raid card's fifteen)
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
		c.shiftEndsAt, c.shiftOnce = 0, nil
		wasOpen = false
	end
	if wasSellOpen == true and not sellOpenNow and not raidNow and not dr("WantedBy") and D.Role() == "helper" then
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
	if not D.SetOnline(true) then return false end
	-- (3.0.0) for this once: the part-time clock the driver chose stays for the next Open
	syncShiftEndsAt()
	local c = Char()
	if c then c.shiftEndsAt, c.shiftOnce = nowWall() + 15 * 60, 15 end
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
-- which: "go" when the click is the one on Open, asked in the click itself: it posts only when Open would open and the driver still wants the
-- line with it ("off" else; Open opens all the same), whatever was true when the invisible button was laid over the drawn one.
local openPosts
function D.AdvertPlan(which)
	if type(W.AdvertPlan) ~= "function" then return nil, "text" end
	if which == "go" and not openPosts() then return nil, "off" end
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
		if not v.open:IsVisible() or W.Mod("UI.Driver.Draw").Rest(v.open) then return nil end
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
	if not v.advert:IsVisible() or W.Mod("UI.Driver.Draw").Rest(v.advert) then return nil end
	if not D.AdvertPlan() then return nil end
	return v.advert
end

local function channelLabel(plan)
	local c = S(plan and plan.channel) or "chat"
	return (c:gsub("^%d+%.%s*", ""):match("^([^%-]+)") or c):gsub("%s+$", "")
end

-- (3.0.0) A mouse click on the big card while it says "Closed" ("open") or "Paused" ("resume"): that button's own act.
function D.CardClicked(what)
	if what == "open" or what == "resume" then return W.UI.Act(Mod, what) end
end

-- After a click on a secure advert button (plan: the line it posted, or nil if none went).
function D.AdvertClicked(which, plan)
	if which == "go" then
		if not IsOpen() then Mod.Acts.open() end -- (in a fight it says when it works)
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

-- the ten minutes run: their clock is on the page
function D.TenMoreCounting() return stayState.tenEnd ~= nil end
local function mayStay() return IsOpen() and not RaidMode() and D.Role() == "driver" end
local function tenBrought()
	local tot = dr("LogTotals", stayState.tenStart or epochNow())
	return type(tot) == "table" and N(tot.rides) or 0, type(tot) == "table" and N(tot.copper) or 0
end
-- D.TenMoreInfo([t]) -> where the ten minutes stand at t (now), or nil. It only reads: D.TenMoreTick ends them.
function D.TenMoreInfo(t)
	if not mayStay() then return nil end
	local done = stayState.tenDone
	if done then return { mode = "done", rides = done.rides, copper = done.copper } end
	if stayState.tenEnd then
		t = t or now() -- (speed, 2.7.0) the clock is read only while a timer runs
		if t < stayState.tenEnd then
			return { mode = "counting", left = math.max(0, math.ceil(stayState.tenEnd - t)) }
		end
		local rides, copper = tenBrought()
		return { mode = "done", rides = rides, copper = copper }
	end
	local mins = N(dr("BusySoon"))
	if mins then return { mode = "offer", mins = mins } end
	return nil
end
-- The console calls it at every redraw: once their time is up it keeps what they brought, and a driver who closed has none left
function D.TenMoreTick(t)
	if not mayStay() then return D.ClearTenMore() end
	if not stayState.tenEnd or (t or now()) < stayState.tenEnd then return end
	local rides, copper = tenBrought()
	stayState.tenDone = { rides = rides, copper = copper }
	stayState.tenStart, stayState.tenEnd = nil, nil
end

-- Returns the waiting-room lines while open with an empty queue, or nil when closed, paused, in raid mode, or riders are present.
-- They leave out how many riders looked while the console's own line above says it; all: with that too, whatever the window shows.
function D.StayLine(hasRiders, _, all)
	if not IsOpen() or IsPaused() or RaidMode() or D.Role() ~= "driver" then
		return nil
	end
	-- (paused by itself, or somebody else leads the group: no rider can come, and the page says what to do about it)
	if hasRiders or dr("AutoPauseReason") or dr("CanInvite") == false then
		return nil
	end

	local BZ = W.BusyZones
	local s = type(BZ) == "table" and call(BZ.Summary, "asking") or nil -- (the asking count is all this line shows)
	local asking = type(s) == "table" and N(s.asking) or 0
	local mins = N(dr("BusySoon"))
	local busyPara = mins and W.Plural(mins, "Don't leave now: it usually gets busy in %d minute.", "Don't leave now: it usually gets busy in %d minutes.") or nil
	local base = busyPara or W.L["It can take a while. That is normal."]
	local lines = { base }
	local v = not all and D.ui and D.ui.console
	local busyShown = v and v.busy and type(v.busy.IsShown) == "function" and call(v.busy.IsShown, v.busy) == true
	if asking > 0 and not busyShown then
		local winMins = math.max(1, math.floor((type(BZ) == "table" and N(BZ.WINDOW) or 600) / 60))
		lines[#lines + 1] = W.Plural(asking, "%d rider looked in the last %d minutes", "%d riders looked in the last %d minutes", winMins)
	end
	if not inCombat() and D.AdvertPlan and D.AdvertPlan() then
		lines[#lines + 1] = W.L["Click Advertise above to post in chat."]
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
-- Version 3: what the rows round the big button say (Mod.Data) and what their buttons do (Mod.Acts).
-- Mod.Data({ view = }, out) -> out filled again, or nil: there is nothing to show now. Views:
--   "row"    the buttons, each an offer or nil: go (Open or Start; posts: that click also posts the advert), close, pause, advert,
--            pick (Warlocks), skip, gift (both carry the rider they are about, arg.key), clock (the part-time clock)
--   "state"  word, tone, dim (closed), me (my key, for a Pioneer's badge), key ("open" "paused" "closed" "combat", with an r before it: raid summons), live (riders can come),
--            twice (the big button beside it says the same: the word is left out; arg.button: that button's title now)
--   "fare"   text, price, hour (WUBER HOUR's name while it runs), act, tip, tipTitle: nil for a crew helper
--   "take"   gold ("123g 45s"), brief ("123g"), full ("today (16)"), short ("(16)"), tip, tipTitle
-- A button that is off says why (offer.off): a click does what its words say, or nothing.
---------------------------------------------------------------------------

-- [data]
local function runs() return D.Role() ~= "helper" end
local function crewMissing() return dr("IsCaptain") ~= false and dr("CrewStops") == true end

-- an offer in out[name], filled again: its table is the one of the last time
local function offerIn(out, name, label, act, off, tip, tipTitle, style)
	local all = out.kept
	if not all then
		all = {}
		out.kept = all
	end
	local o = all[name] or {}
	all[name], out[name] = o, o
	o.label, o.act, o.off, o.tip, o.tipTitle, o.style, o.arg = label, act, off, tip, tipTitle, style, nil
	return o
end

-- why Open or Start would be refused, or nil
local function openOff(raid)
	if raid then
		local can, why = dr("CanRunRaid")
		return can == false and (S(why) or W.L["You need lead or assist"]) or nil
	end
	if crewMissing() then return dr("CrewLine") or D.OPEN_WHY.crew end
	if not IsWarlock() and #List("Summoners") == 0 then return D.OPEN_WHY.summoner end
	return nil
end
-- Whether the click on Open posts the advert too: the driver wants that, Open will open, and a line may go. (In a fight none may, but the
-- button's words are the same, and it says why when it is clicked.)
function openPosts()
	if not advertOn() or openOff(false) or D.Role() ~= "driver" or Provider() then return false end
	local plan, why = D.AdvertPlan()
	return plan ~= nil or why == "combat"
end

local function goTip()
	if RaidMode() then
		return W.L["Start raid summons: raiders who type 123 (or summ) in raid chat, or ask in Wuber, are queued and your Warlocks summon them one by one. No charge, no adverts, no invites."]
	end
	local t = W.L["Start taking riders: Wuber shows you on riders' maps, answers whispers and invites people who ask."]
	if advertOn() then t = t .. " " .. W.L["This click also posts one advert line in public chat (Settings: Post an advert when I go online)."] end
	return t
end
local function closeTip()
	if RaidMode() then return W.L["Stop raid summons. Nobody new is queued; your Warlocks' buttons go quiet."] end
	local busyMins = D.Role() == "driver" and N(dr("BusySoon")) or nil
	local t = W.L["Stop taking riders. If riders are still with you, Wuber asks first. You vanish from the map."]
	local by = S(dr("OpenedBy")) -- (2.9.6)
	if by then t = W.Lf("%s pressed Open, so you are open too.", by) .. " " .. t end
	return busyMins and W.Lf("Busy hour in %d min", busyMins) .. ". " .. t or t
end
local function pauseTip()
	local raid = RaidMode()
	if IsPaused() then return raid and W.L["Summon raiders again."] or W.L["Start inviting new riders again."] end
	if raid then return W.L["A short break: raiders can still ask and stay in the queue, but nobody is summoned until you resume."] end
	return W.L["A short break: no new invites. Riders already in your group are still summoned and paid."]
end
local function advertTip()
	local plan, why = D.AdvertPlan()
	if why == "crew" then return nil end -- (the reason alone)
	local line = type(plan) == "table" and S(plan.text)
	return W.L["Posts one line in public chat, always starting [Wuber], so riders find you and get the addon."]
		.. (line and ("\n\n" .. line) or "")
		.. "\n\n" .. W.L["Typing your own adverts in Trade? Put Wuber in them: other Wuber players' addons hear it and add you."]
		.. "\n\n" .. W.L["At most once every 15 minutes, never in combat, only when you click. Change the line in Messages."]
end
local function clockTip()
	local m = D.ShiftMinutes()
	return (m == 0 and W.L["Open until I close"] or W.Plural(m, "Open for %d minute", "Open for %d minutes"))
		.. "\n\n" .. W.L["Click to cycle 15, 30, 60 minutes, or until you close. When time is up, Wuber turns on Last ride so waiting riders are still summoned."]
end
local function skipTip() return D.ActionTip("skip") end
local function giftTip() return D.ActionTip("gift") end

-- the advert's words while none may go: how long it takes, or why
local function advertWord(why, wait)
	if why == "wait" then return W.Lf("Advert %dm", math.max(1, math.ceil((tonumber(wait) or 60) / 60))) end
	if why == "combat" then return W.L["In combat"] end
	if why == "channel" then return W.L["No channel"] end
	return W.L["Advertise"]
end

-- why Skip can't be used now, or nil (the engine keeps a ride whose portal is up, or that is owed)
local function skipOff(c)
	if dr("CanSkip") == true then return nil end
	if c.state == "summoning" then return W.L["Skip works again when this ride is done."] end
	if c.state == "waiting" then return short(c.name) .. " · " .. W.L["has the summon window"] end
	return short(c.name) .. " · " .. W.L["not now"]
end

local function rowData(out)
	for _, k in ipairs({ "go", "close", "pause", "advert", "pick", "skip", "gift", "clock" }) do out[k] = nil end
	local open, paused, raid = IsOpen(), IsPaused(), RaidMode()
	if runs() then
		if open then
			local word = raid and W.L["Stop"] or W.L["Stop driving"] -- (3.0.0: the words of the small driver window; "Close" read as "close this window")
			offerIn(out, "close", word, "close", nil, closeTip, word, "dark")
			offerIn(out, "pause", paused and W.L["Resume"] or W.L["Pause"], paused and "resume" or "pause", nil, pauseTip,
				paused and W.L["Resume"] or W.L["Pause"], paused and "violet" or "dark")
		else
			local word = raid and W.L["Start"] or W.LC("button", "Open")
			offerIn(out, "go", word, "open", openOff(raid), goTip, word, "primary")
			offerIn(out, "pause", W.L["Pause"], "pause", raid and W.L["Raid summons are stopped"] or W.L["Open first."], pauseTip, W.L["Pause"], "dark")
		end
		if raid then
			offerIn(out, "pick", W.L["Warlocks"], "warlocks", nil,
				W.L["Pick which Warlocks in your raid summon, and in what order. Each one with Wuber gets a card to say yes."], W.L["Warlocks"],
				#List("Summoners") > 0 and "dark" or "violet")
		else
			if open then
				local plan, why, wait = D.AdvertPlan()
				local due = plan ~= nil and dr("AdvertDue") == true
				offerIn(out, "advert", plan and (due and W.L["Advertise!"] or W.L["Advertise"]) or advertWord(why, wait), "advert",
					not plan and D.AdvertWhy(why, wait) or nil, advertTip, W.L["Advertise"], due and "violet" or "dark")
			else
				offerIn(out, "advert", W.L["Advertise"], "advert", W.L["Open first, then advertise"], advertTip, W.L["Advertise"], "dark")
			end
			local m = D.ShiftMinutes()
			-- (Simple: only while a time is set, to switch it off)
			if m > 0 or W.Advanced and W.Advanced() then offerIn(out, "clock", m == 0 and "--" or W.Lf("%dm", m), "clock", nil, clockTip, W.L["Part-time clock"], m > 0 and "violet" or "dark") end
		end
	end
	out.posts = out.go ~= nil and not raid and openPosts()
	out.flash = out.advert ~= nil and open and dr("WuberHourAdvertDue") == true
	-- Skip, or Gift ride once the ride it is about is under way (D.PillKind)
	local kind = D.PillKind()
	local all = kind and D.Whom(kind)
	local c = all and (all[1] or dr("SkipTarget"))
	if type(c) == "table" then
		local several = all[2] ~= nil -- (3.0.0) then the click shows their names
		local o = offerIn(out, kind, kind == "gift" and W.L["Gift ride"] or W.L["Skip"], several and "names" or kind,
			kind == "skip" and not several and skipOff(c) or nil, kind == "gift" and giftTip or skipTip, D.ActionTipTitle(kind), "dark")
		out.who = out.who or {}
		o.arg, out.who.kind, out.who.key = out.who, kind, not several and c.key or nil
	end
	return out
end

local STATUS = W.LWords(function() return {
	open = { W.L["Open"], "glow" }, paused = { W.L["Paused"], "amber" }, closed = { W.L["Closed"], "off" }, combat = { W.L["In combat"], "red" },
	-- raid summons
	ropen = { W.L["Running"], "glow" }, rpaused = { W.L["Paused"], "amber" }, rclosed = { W.L["Stopped"], "off" },
} end)

-- whether the big button's title says the state itself ("Closed", "Open · waiting for riders", "Paused: away"), not what the next click does
local function saysState(key, title)
	if not title then return nil end
	if key == "closed" then return title == W.L["Closed"] or nil end
	if key == "open" then return title == W.L["Open · waiting for riders"] or nil end
	if key ~= "paused" then return nil end
	if title == W.L["Paused"] or title == dr("AutoPauseLine") then return true end
	local start = W.L["Paused · %s waiting"]:match("^(.-)%%s") or "" -- (the same in every language: the state first)
	return start ~= "" and title:sub(1, #start) == start or nil
end
local function stateData(out, arg)
	local open, helper, raid = IsOpen(), not runs(), RaidMode()
	-- (2.4.9) the automatic pause counts as a pause, as on the fuel
	local key = inCombat() and "combat" or open and ((IsPaused() or dr("AutoPauseReason") ~= nil or dr("LedByOther") ~= nil or dr("AloneWhy") == "crew") and "paused" or "open") or "closed"
	if helper and key == "closed" then key = "open" end
	if raid and key ~= "combat" then key = "r" .. key end
	local st = STATUS[key]
	out.me = W.myKey
	out.key, out.word, out.tone, out.dim, out.live = key, st[1], st[2], key == "closed" or key == "rclosed", key == "open" or key == "ropen"
	out.twice = not helper and saysState(key, arg.button) or nil
	if helper then
		local c = Char()
		local _, wants = dr("WantedBy")
		local cap = S(wants) or c and S(c.captain) or ""
		out.word = W.Lf("%s's crew", cap ~= "" and crewName(cap) or W.L["Your driver"])
	elseif not raid and key ~= "combat" and dr("LastRide") == true then
		local left = N(dr("UnfinishedCount")) or 0
		if left == 0 then left = N(dr("LastRideOwed")) or 0 end -- (#920) only the thank-you or uninvite is left
		out.word, out.twice = W.Plural(left, "Last ride: %d rider to go", "Last ride: %d riders to go"), nil
	end
	return out
end

local function fareData(out)
	if not runs() then return nil end
	out.price, out.hour = nil, nil
	if RaidMode() then
		out.text, out.act, out.tipTitle = W.L["No charge"], "warlocks", W.L["No charge for your raid"]
		out.tip = W.L["Raid summons cost nothing and are only for your own raid. Click to pick which Warlocks summon."]
		return out
	end
	-- 2+ stations: one price, each Warlock summons where they stand
	local n = #D.Stations()
	out.price = money(LivePrice())
	out.text = n >= 2 and W.Plural(n, "%2$s to %1$d place", "%2$s to %1$d places", out.price) or W.Lf("%s to %s", out.price, W.PlaceLabel(Dest()))
	if dr("WuberHourActive") == true then out.hour = W.L["WUBER HOUR"] end
	out.act, out.tipTitle = "sheet", W.L["Price and place"]
	out.tip = out.text .. "\n\n" .. W.L["Your fare and where you summon riders to. Click to change them, or the name riders see."]
	return out
end

local function takeData(out)
	if RaidMode() then
		out.gold, out.full, out.short = tostring(D.RaidTonight()), W.L["summoned tonight"], W.L["today"]
		out.brief = out.gold
		out.tipTitle = W.L["Summoned tonight"]
		out.tip = W.L["Raiders your Warlocks summoned in the last six hours. Click for your earnings from selling."]
		return out
	end
	local rides, copper = D.Today()
	out.gold, out.full, out.short = copper > 0 and money(copper) or "0g", W.Lf("today (%s)", rides), "(" .. rides .. ")"
	out.brief = copper >= 100000 and money(copper - copper % 10000) or out.gold -- (from 10g on nobody misses the silver)
	out.tipTitle, out.tip = W.L["Today"], W.L["Gold and (rides) since midnight. Click for your earnings: which hours pay best."]
	return out
end

local VIEWS = { row = rowData, state = stateData, fare = fareData, take = takeData }
function Mod.Data(arg, out)
	local view = VIEWS[arg and arg.view]
	if not view then error("UI.Driver.State: no view " .. tostring(arg and arg.view)) end
	return view(out or {}, arg)
end

-- [acts]
local function lateFight() toast(RaidMode() and W.L["Starting works after the fight"] or W.L["Opening works after the fight"], "warn") end

Mod.Acts = {
	open = function()
		if IsOpen() then return false, "changed" end
		if inCombat() then
			lateFight()
			return false, "fight"
		end
		return D.SetOnline(true)
	end,
	close = function()
		if not IsOpen() then return false, "changed" end
		D.SetOnline(false)
		if IsOpen() then return false, "asked" end -- (riders are still there: the question is up)
		D.DelistOnOffline()
		return true
	end,
	pause = function()
		if not IsOpen() or IsPaused() then return false, "changed" end
		return D.SetPaused(true)
	end,
	resume = function()
		if not IsOpen() or not IsPaused() then return false, "changed" end
		return D.SetPaused(false)
	end,
	-- (the line itself needs the invisible button that lies on it: a click that comes here says why none went)
	advert = function()
		local _, why, wait = D.AdvertPlan()
		toast(D.AdvertWhy(why, wait), "warn")
		return false, why
	end,
	clock = function() return D.CycleShiftMinutes() end,
	warlocks = function() return D.ShowSheet("raidpick") end,
	sheet = function() return D.ShowSheet("sheet") end,
	earnings = function() return D.ShowScreen("earnings") end,
	skip = function(who) return not D.NamesTook("skip", "page") and D.SkipClick(who.key) ~= nil end,
	gift = function(who) return not D.NamesTook("gift", "page") and D.GiftClick(who.key) end,
	names = function(who) return D.ShowNames(who.kind, "page") end,
	mode = function(m) return D.SetMode(m) end,
}

-- [draw]
local noGlow = T.NoGlow -- (design round 1) the shared no-op glow, Theme.Widgets

-- the WUBER HOUR light over Advertise
local function flashAdvert(b, show)
	if show then
		if not b.whFlash then
			local fl = CreateFrame("Frame", nil, b)
			fl:SetAllPoints(b)
			fl:EnableMouse(false)
			fl.bg = T.Rounded(fl, "gold", nil, "OVERLAY", 0) -- (the pill's own corner, in every look)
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

-- A button of these rows painted with its offer, or put away. bare: another file's click is on it now (a slot's), so it carries no act.
local GIVEN = { "offer", "bare" }
local given = {} -- (filled again for each button)
local function offerTo(b, o, bare)
	given.offer, given.bare = o, o ~= nil and bare == true
	if not T.Changed(b, given, GIVEN) then return end
	if not o then return b:Offer(nil) end
	local act = o.act
	if bare then o.act = nil end
	b:Offer(o, Mod)
	o.act = act
end

-- Advertise (raid summons: nothing of it), with the slot of the invisible button that posts the line. waits: it has only just come here.
local function paintAdvert(v, row, waits)
	local b, o = v.advert, row.advert
	local can = o ~= nil and not o.off
	offerTo(b, o, can)
	if can and not waits then W.UI.Slot("advert", b, {}) else W.UI.Slot("advert", b, nil, o and o.off or "off") end
	flashAdvert(b, row.flash)
end

-- the status strip, always one line: the dot and the word, the part-time clock, the shards, the fare ("50s to Undercity": a button, the
-- sheet) and at the right today's take ("8g today (16)": a click, Earnings), or Skip in its place
local STRIP = { dot = 10, left = 4, gap = 8, step = 5, h = 26, fare = 21, clock = 30, skip = 58 } -- fare: the pill's air and its chevron
local function buildStatus(v)
	local s = CreateFrame("Frame", nil, v)
	s:SetPoint("TOPLEFT", v.up, "TOPLEFT", PAD, -2)
	s:SetPoint("TOPRIGHT", v.up, "TOPRIGHT", -PAD, -2)
	s:SetHeight(STRIP_H)
	v.statusBox = s
	s.dot = T.Circle(s, STRIP.dot, "off", "ARTWORK")
	s.dot:SetPoint("LEFT", s, "LEFT", STRIP.left, 0)
	s.halo = noGlow() -- (design 1) no halo round the status dot; drawStatus still colours and shows it
	s.word = T.Text(s, "body", "white", "LEFT", "bold")
	s.word:SetPoint("LEFT", s.dot, "RIGHT", STRIP.gap, 0)
	s.word:SetWidth(60)
	-- (2.3) the Soul Shard gauge right of the words, the number on it
	s.fuel = W.Mod("UI.Driver.Build").buildGauge(s, 34, 16, "caption")
	-- "50s to Undercity  ›": opens the price and place sheet
	local fare = CreateFrame("Button", nil, s)
	fare:SetPoint("LEFT", s.fuel, "RIGHT", 2, 0)
	fare:SetSize(160, STRIP.h)
	fare:RegisterForClicks("LeftButtonUp")
	fare.fill = T.PillFill(fare, "card", STRIP.h, "BACKGROUND", 0)
	fare.fill:SetColor("card") -- (design 1 J) a row with its chevron at the end, not a lone ">"
	fare.text = T.Text(fare, "body", "white", "LEFT", "regular")
	fare.text:SetPoint("LEFT", fare, "LEFT", 7, 0)
	fare.text:SetPoint("RIGHT", fare, "RIGHT", STRIP.fare > 7 and 7 - STRIP.fare or 0, 0)
	fare.chev = T.Icon(fare, "back", 9, "muted", "OVERLAY")
	fare.chev:SetPoint("RIGHT", fare, "RIGHT", -5, 0)
	Try(fare.chev, "SetRotation", math.pi)
	safeScript(fare, "OnEnter", function(self) self.fill:SetColor("hover") end)
	safeScript(fare, "OnLeave", function(self) self.fill:SetColor("card") end)
	T.Press(fare, { fill = fare.fill })
	safeScript(fare, "OnClick", function(self) W.UI.Act(Mod, self.act) end)
	T.Tip(fare, function() return fare.tipTitle end, function() return fare.tip end)
	v.fare = fare
	s.rides = T.Text(s, "caption", "quiet", "RIGHT", "regular")
	s.rides:SetPoint("RIGHT", s, "RIGHT", -2, 0)
	s.gold = T.Text(s, "sub", "fare", "RIGHT", "bold")
	s.gold:SetPoint("RIGHT", s.rides, "LEFT", -3, 0)
	local today = CreateFrame("Frame", nil, s)
	today:SetPoint("RIGHT", s, "RIGHT", 0, 0)
	today:SetSize(124, STRIP_H)
	today:EnableMouse(true)
	safeScript(today, "OnMouseUp", function() W.UI.Act(Mod, "earnings") end)
	T.Press(today)
	T.Tip(today, function() return today.tipTitle end, function() return today.tip end)
	v.today = today
	-- (round 9) the fare's room reaches under the take's frame: the fare is on top there, so a click
	-- by its arrow opens the price sheet
	fare:SetFrameLevel(today:GetFrameLevel() + 2)
	-- the part-time clock right after the word it times, and Skip (or Gift ride) at the line's end, over the take
	v.clock = T.Pill(s, "--", "dark", STRIP.clock, STRIP.h)
	v.skip = T.Pill(s, "", "dark", STRIP.skip, STRIP.h)
	for b, air in pairs({ [v.clock] = 7, [v.skip] = 7 }) do -- (this line has no room to give away: less air at a pill's ends than elsewhere)
		b.label:ClearAllPoints()
		b.label:SetPoint("LEFT", b, "LEFT", air, 0)
		b.label:SetPoint("RIGHT", b, "RIGHT", -air, 0)
	end
	T.Box(v.clock.label, v.clock, { min = STRIP.clock, pad = 14 }) -- (it grows to the right with its word: the mouse stays on it)
	T.Box(v.skip.label, v.skip, { min = STRIP.skip, pad = 14 }) -- (text fit) it grows to the left with its word
	v.skip.label:SetText(W.L["Skip"])
	v.skip:SetPoint("RIGHT", s, "RIGHT", 0, 0)
	for _, b in ipairs({ v.clock, v.skip }) do
		b:SetFrameLevel(today:GetFrameLevel() + 3)
		b:Hide()
	end
	v.status = s
end

-- How the strip shares its line, once for each set of words: measured, planned, placed. It never takes a second line, so what stands under
-- it never moves for it. What it gives up, in this order, until all that is left stands whole in one line (LADDER): "today" of the take
-- and its silver; the fare a size smaller, twice; the take; the fare's place ("50s" alone: the tip says where to); the clock; the shards.
-- While WUBER HOUR runs its name outlasts the place's, at last under the price in two small lines. The take is never larger than the fare.
-- Every width is measured from the words alone, so the same words give the same plan however often it is asked and whatever stood before.
local SIZES = { "body", "sub", "caption" } -- the fare's
local TAKE = { "sub", "sub", "caption" } -- the take's gold beside it
-- one rung: which fare (1 whole, 2 the price with WUBER HOUR, 3 the price alone, 4 as 2 in two small lines), its size, the take ("full", "short", nil), what else goes
local LADDER = {
	{ 1, 1, "full" }, { 1, 1, "short" }, { 1, 2, "short" }, { 1, 3, "short" }, { 1, 1 }, { 1, 2 }, { 1, 3 },
	{ 2, 1, "short" }, { 2, 2, "short" }, { 2, 3, "short" }, { 2, 1 }, { 2, 2 }, { 2, 3 }, { 4, 3, "short" }, { 4, 3 }, { 3, 1, "short" }, { 3, 1 }, { 3, 3 },
	{ 1, 3, noClock = true }, { 3, 1, noClock = true }, { 3, 3, noClock = true }, { 3, 3, noClock = true, noFuel = true },
}

-- m: room (the strip less the dot and the word), clock, fuel, skip (nil without) and fare[which][size], take.full and take.short [size],
-- all with the air beside them -> the rung, and the room that is left over
local function planStatus(m)
	for i, r in ipairs(LADDER) do
		local fare = m.fare and m.fare[r[1]]
		if (fare or not m.fare) and not (m.skip and r[3]) then
			local need = (r.noClock and 0 or m.clock) + (r.noFuel and 0 or m.fuel) + (fare and fare[r[2]] or 0)
				+ (m.skip or r[3] and m.take[r[3]][r[2]] or 0)
			if need <= m.room or i == #LADDER then return r, m.room - need end
		end
	end
end

local function tinted(text, part)
	local a, b = text:find(part, 1, true)
	if not a then return text end
	return text:sub(1, a - 1) .. T.Code("fare") .. part .. "|r" .. text:sub(b + 1)
end

-- the words the strip's fare can say: whole, without the place, the price alone, WUBER HOUR under the price
local function fareWords(d)
	if not d.price then
		local text = T.Code("link") .. d.text .. "|r"
		return { text, false, text, false }
	end
	local price, name = T.Code("fare") .. d.price .. "|r", d.hour and T.Code("fare") .. d.hour .. "|r"
	local hour = name and " · " .. name or ""
	return { tinted(d.text, d.price) .. hour, name and price .. hour or false, price, name and price .. "\n" .. name or false }
end

local function wide(text, size, weight)
	local a, b = text:match("^(.-)\n(.*)$")
	if a then return math.max(wide(a, size, weight), wide(b, size, weight)) end
	return math.ceil(T.FitWidth(nil, text, size, weight)) + 1
end
-- the least width at which these small words stand on two lines
local function twoLines(text)
	local best = wide(text, "caption", "bold")
	for at in text:gmatch("() ") do
		best = math.min(best, math.max(wide(text:sub(1, at - 1), "caption", "bold"), wide(text:sub(at + 1), "caption", "bold")))
	end
	return best
end
local function sized(fs, size, weight)
	if fs.wuberBase ~= T.SIZE[size] or fs.wuberPx ~= T.SIZE[size] then T.SetFont(fs, size, weight) end
end

local LINE = { "word", "badge", "fare", "gold", "brief", "full", "short", "clock", "skip", "fuel", "epoch" }
local function layStatus(v, d)
	if not T.Changed(v.statusBox, d, LINE) then return end
	local s, L = v.status, d.words
	local full = SLOT_W - d.badge - STRIP.left - STRIP.dot - STRIP.gap
	local m = v.statusMeasures or { take = { full = {}, short = {} } }
	v.statusMeasures = m
	m.clock = d.clock and math.max(STRIP.clock, wide(d.clock, "sub", "medium") + 14) + STRIP.step or 0
	m.fuel = d.fuel + STRIP.step + 2
	m.skip = d.skip and math.max(STRIP.skip, wide(d.skip, "sub", "medium") + 14) + STRIP.step or nil
	m.fare = L and {} or nil
	for i, text in ipairs(L or {}) do
		m.fare[i] = {}
		for k, size in ipairs(SIZES) do m.fare[i][k] = text and wide(text, size, "regular") + STRIP.fare + #SIZES - k or nil end -- (a little more before the arrow beside large words)
		if not text then m.fare[i] = nil end
	end
	for k, size in ipairs(TAKE) do
		m.take.full[k] = wide(d.gold, size, "bold") + STRIP.step + 5 + wide(d.full, "caption", "regular")
		m.take.short[k] = wide(d.brief, size, "bold") + STRIP.step + 5 + wide(d.short, "caption", "regular")
	end
	local word = wide(d.word, "body", "bold")
	m.room = full - word
	local r, left = planStatus(m)
	-- a long state, "Last ride: 5 riders to go", stands in two small lines before the clock or the shards go
	local small = r.noClock == true or r.noFuel == true or left < 0
	if small then
		word = twoLines(d.word)
		m.room = full - word
		r, left = planStatus(m)
		if left < 0 then word = math.max(40, word + left) end
	end
	v.statusPlan = r
	s.word:SetWidth(word)
	s.word:SetWordWrap(small)
	T.Lines(s.word, small and 2 or 1)
	sized(s.word, small and "caption" or "body", "bold")
	s.word:SetText(d.word)
	s.word:SetShown(d.word ~= "")
	local clockOn, fuelOn = d.clock and not r.noClock, not r.noFuel
	v.clock:SetShown(clockOn)
	if clockOn then v.clock:SetWidth(m.clock - STRIP.step) end
	if m.skip then v.skip:SetWidth(m.skip - STRIP.step) end
	s.fuel:SetShown(fuelOn)
	local at = s.word
	for _, part in ipairs({ clockOn and v.clock or false, fuelOn and s.fuel or false }) do
		if part then
			T.PlaceOnce(part, "LEFT", at, "RIGHT", STRIP.step, 0)
			at = part
		end
	end
	if L then
		v.fare:SetWidth(m.fare[r[1]] and m.fare[r[1]][r[2]] or 60) -- (the room before the words: they are fitted to it as they are set)
		v.fare.text:SetWordWrap(r[1] == 4)
		T.Lines(v.fare.text, r[1] == 4 and 2 or 1)
		sized(v.fare.text, SIZES[r[2]], "regular")
		v.fare.text:SetText(L[r[1]] or L[3] or L[1])
		T.PlaceOnce(v.fare, "LEFT", at, "RIGHT", at == s.fuel and 2 or STRIP.step, 0)
	end
	local take = not d.skip and r[3] or nil
	for _, part in ipairs({ s.gold, s.rides, v.today }) do part:SetShown(take ~= nil) end
	if take then
		sized(s.gold, TAKE[r[2]], "bold")
		local gold = take == "short" and d.brief or d.gold
		s.gold:SetWidth(wide(gold, TAKE[r[2]], "bold"))
		s.gold:SetText(gold)
		s.rides:SetWidth(wide(d[take], "caption", "regular"))
		s.rides:SetText(d[take])
		v.today:SetWidth(m.take[take][r[2]])
	end
end

local ROW, STATE, FARE, DAY = { view = "row" }, { view = "state" }, { view = "fare" }, { view = "take" }
local said = { row = {}, state = {}, fare = {}, take = {}, line = {} }
-- the offers of the rows round the big button as they are now (UI.Driver.Console draws the row under it from the same ones)
function Mod.Offers() return Mod.Data(ROW, said.row) end

local function drawStatus(v)
	ensureDrawHooks()
	local s = v.status
	W.Mod("UI.Driver.Build").paintGauge(s.fuel)
	STATE.button = v.slot and v.slot.says
	local d, fare, take, row = Mod.Data(STATE, said.state), Mod.Data(FARE, said.fare), Mod.Data(DAY, said.take), Mod.Offers()
	v.row = row
	local pb = T.ShowPioneer(s, "pioneer", T.PioneerLook(d.me), 16, nil, true, d.me) -- mine, left of the dot
	if pb then pb:ClearAllPoints() pb:SetPoint("LEFT", s, "LEFT", 0, 0) end
	if (s.pioneerShift or 0) ~= (pb and 20 or 0) then
		s.pioneerShift = pb and 20 or 0
		s.dot:ClearAllPoints()
		s.dot:SetPoint("LEFT", s, "LEFT", STRIP.left + s.pioneerShift, 0)
	end
	vertexAt(s.dot, T.RGB(d.tone))
	vertexAt(s.halo, T.RGB(d.tone, 0.45))
	showAt(s.halo, not d.dim) -- hidden when closed, never an alpha change
	-- (arcane fx) the wisp swarm circling the status dot while the service is open: a light accent drawn on Full only
	-- (W.FX hides it on Light / Off / Reduce motion), a plain click-through frame with no text; made on first use
	if d.live and not s.wisps and W.FX and type(W.FX.Flipbook) == "function" then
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
	if s.wisps then showAt(s.wisps, d.live) end
	textColourAt(s.word, T.RGB(d.dim and "quiet" or "white"))
	-- the clock and Skip (Gift ride): the row's, on this line
	local other = row.gift or row.skip
	offerTo(v.clock, row.clock)
	offerTo(v.skip, other)
	W.Mod("UI.Driver.Draw").Shows("skip", v.skip, other and other.act .. " " .. tostring(other.arg.key or other.arg.kind) or nil)
	showAt(v.fare, fare ~= nil)
	if fare then v.fare.act, v.fare.tip, v.fare.tipTitle = fare.act, fare.tip, fare.tipTitle end
	v.today.tip, v.today.tipTitle = take.tip, take.tipTitle
	local line = said.line
	local key = fare and (fare.text .. "|" .. (fare.price or "") .. "|" .. (fare.hour or "")) or nil
	if line.fare ~= key or line.epoch ~= drawEpoch then line.fare, line.epoch, line.words = key, drawEpoch, fare and fareWords(fare) end
	line.word, line.badge, line.gold, line.brief, line.full, line.short = d.twice and "" or d.word, s.pioneerShift or 0, take.gold, take.brief, take.full, take.short
	line.clock, line.skip, line.fuel = row.clock and row.clock.label or false, other and other.label or false, N(s.fuel.w) or 34
	layStatus(v, line)
end
-- [end]

---------------------------------------------------------------------------
-- The Sell / Raid switch (UI.Driver.Build's buildConsole builds it, UI.Driver.Console draws it)
---------------------------------------------------------------------------

-- Sell summons / Raid summons: only for characters that set up driving
function D.SetMode(m)
	if type(DR.SetMode) ~= "function" then
		toast(W.L["Raid summons aren't ready in this Wuber yet"], "warn")
		return false
	end
	if m == dr("Mode") then return true end
	local function go()
		local ok, why = call(DR.SetMode, m)
		if ok == false then toast(S(why) or W.L["Couldn't switch"], "warn") end
		D.Refresh(true)
		return ok ~= false
	end
	-- (3.0.0) raid summons close the sale: with riders still listed it asks first, as Close does
	if m == "raid" and IsOpen() and D.Role() == "driver" then
		local n = D.RidersListed()
		if n > 0 and askClose(n, go) then
			D.Refresh(true)
			return false
		end
	end
	return go()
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

-- (design 2, P2) The switch sits IN the window's header zone, at the left: over the line and the card under it, on the line of the header's
-- buttons, ending before the leftmost of them (UI.HeadRoom(): folded they are over this pane; unfolded they are over the side pane and the
-- switch is as wide as the pane less its margins). (3.0.0) Its halves are as wide as their own words, with the same air beside each: 10 by
-- the width table, 7 when the game draws the words 8 per cent wider than it says (r54 E). Words that do not have it are written a size
-- smaller; when that is too little as well (German, Russian), the switch is a row of its own under the buttons, full width.
-- Called on every draw of the controls (the fold button comes and goes, the window folds); lays out only on a change.
-- Returns inZone, the switch's width, the widest word.
local MODE = { h = 28, left = PAD, open = 16, gap = 6, air = 7, safety = 1.08, sizes = { "sub", "caption" } }
-- (never the drawn width: that is known for one of the sizes only, and the choice between them would go to and fro)
local function wordWidth(label, size) return (N(T.MeasureText(label:GetText(), size, "medium")) or 0) * MODE.safety end
-- the words' widths at the first size that leaves them their air in w, that size, and the air each side gets; nil: none does
local function modeFits(buttons, w)
	for _, size in ipairs(MODE.sizes) do
		local need, all = {}, 0
		for i, b in ipairs(buttons) do
			need[i] = wordWidth(b.label, size)
			all = all + need[i]
		end
		local air = (w - 4 - all) / (2 * #buttons)
		if air >= MODE.air then return need, size, air end
	end
end
function D.PlaceModeBar(v)
	local seg = v and v.modeBar
	if not seg then return false end
	local UI = W.UI
	local room = type(UI.HeadRoom) == "function" and N(UI.HeadRoom()) or 0
	local x = room > 0 and MODE.left or MODE.open
	local w = SLOT_W + PAD * 2 - x - (room > 0 and (room + MODE.gap) or MODE.open)
	local need, size, air = modeFits(seg.buttons, w)
	local zone = need ~= nil
	local y = -((N(UI.HEAD_H) or 56) - MODE.h) / 2
	if not zone then
		w, x, y = SLOT_W, PAD, -((N(UI.HEAD_ROW) or 44) + 4)
		need, size, air = modeFits(seg.buttons, w)
	end
	seg.room, seg.zone = room, zone
	local widest = 0
	for i, b in ipairs(seg.buttons) do widest = math.max(widest, need and need[i] or wordWidth(b.label, "caption")) end
	local key = ("%.1f %s %s"):format(w, zone and "zone" or "row", size or "-")
	if seg.placed ~= key then
		seg.placed = key
		seg:ClearAllPoints()
		seg:SetPoint("TOPLEFT", v, "TOPLEFT", x, y)
		seg:SetWidth(w)
		if W.UI and W.UI.HeadHit then pcall(W.UI.HeadHit) end
		local at = 2
		for i, b in ipairs(seg.buttons) do
			-- (words no size gives their air, even in a row of their own: two halves, and the kit shrinks them)
			local bw, pad = (w - 4) / #seg.buttons, 3
			if need then bw = need[i] + 2 * air end
			b:SetWidth(bw)
			b:ClearAllPoints()
			b:SetPoint("LEFT", seg, "LEFT", at, 0)
			at = at + bw
			b.label:ClearAllPoints()
			b.label:SetPoint("LEFT", b, "LEFT", pad, 0)
			b.label:SetPoint("RIGHT", b, "RIGHT", -pad, 0)
			pcall(T.SetFont, b.label, size or "sub", "medium")
			b.label.wuberRoom = bw - pad * 2
			T.Fit(b.label)
		end
	end
	return zone, w, widest
end

local function buildModeBar(v)
	local seg = T.Segmented(v, {
		{ value = "sell", label = W.L["Sell summons"], tip = W.L["Paying riders from anywhere: they find you on the map and in chat, and pay the Warlock who summons them."] },
		{ value = "raid", label = W.L["Raid summons"], tip = W.L["Summons at no charge for your own raid: raiders type 123 in raid chat and your Warlocks bring them to where they stand."] },
	}, "sell", function(m) D.SetMode(m) end, SLOT_W, MODE.h, { quiet = true }) -- (it lies on the bare header: on the see-through track its quiet word is under 4.5 to 1 with snow behind)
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
Mod.frameShown = frameShown
Mod.shownAt, Mod.paintAt, Mod.wordsAt, Mod.placeAt = shownAt, paintAt, wordsAt, placeAt
Mod.showAt, Mod.vertexAt, Mod.textColourAt = showAt, vertexAt, textColourAt
Mod.inCombat = inCombat
Mod.buildStatus, Mod.buildModeBar, Mod.placeModeBar = buildStatus, buildModeBar, D.PlaceModeBar
Mod.offerIn, Mod.offerTo, Mod.paintAdvert = offerIn, offerTo, paintAdvert
D.PaintAdvert = paintAdvert
Mod.planStatus, Mod.layStatus, Mod.drawStatus = planStatus, layStatus, drawStatus
Mod.money = money
Mod.now = now
Mod.safeScript = safeScript
Mod.setShown = setShown
Mod.short, Mod.crewName = short, crewName
Mod.toast = toast
