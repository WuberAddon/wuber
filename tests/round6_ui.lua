-- Wuber 2.2 (round six, SPEC5.md) tests: agent C's part (UI). Loaded by run.lua with the
-- same helpers as round five. Test names start "r6 ui:".
--
-- Each item of SPEC5's C list has a regression test here (the purely visual ones are checked
-- in the previews, tools/preview6.png). The engine's answers (A: W.FlightCost,
-- W.SummonerMapOK; B: DR.RideCount, DR.ShiftSummary, DR.Heatmap) are set on the window where
-- a scenario needs them, so the screens are checked against the interfaces of BUILD-NOTES.

local T = ...
local SI = "s" -- (design 1 H: money is letters, "23s", no coin icons)
local function G(s) return "|cfff9c53e" .. s .. "|r" end -- (design 1 P) an amount beside a time is gold letters
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, clean = T.newWorld, T.clean
local SRC = dofile(T.dir .. "/lib/srctext.lua") -- (anchors) strings and comments of a source file

local MIA, BEA, DAN, GUS, SLY = "Mia Runner", "Bea Jones", "Dan Rider", "Gus Hill", "Sly Fox"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function texts(c) return list(c:visibleTexts(), " | ") end
local function has(c, pattern, plain) return #c:findText(pattern, false, plain) > 0 end

local function openTab(c, tab)
	c.W.db.coach = true
	c.W.UI.Toggle(true)
	c.world:advance(2.5)
	c:clickText(tab or "Drive")
	c.world:advance(1)
end

-- a rider whose ride (driven by Mia, summoned by Bea) is at `state`
local function riderWithRide(state, extra, opts)
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR, opts)
	w:advance(15)
	local ride = { id = "r6", driver = MIA, driverKey = key(MIA), dest = "Undercity", price = 5000, state = state,
		at = r.env.GetTime(), payee = BEA, payto = "Bea", summoner = BEA, service = "Mia's Rides" }
	for k, v in pairs(extra or {}) do ride[k] = v end
	r.W.ride = ride
	r.W.db.tipPct = 0
	r.W.Fire("RIDE")
	return w, r
end

-- the text of every toast this client asked for (UI.Toast wrapped)
local function catchToasts(c)
	local seen = {}
	local orig = c.W.UI.Toast
	c.W.UI.Toast = function(text, kind, onClick)
		seen[#seen + 1] = tostring(text) .. " [" .. tostring(kind) .. "]"
		return orig(text, kind, onClick)
	end
	return seen
end

local function anyFind(l, pattern)
	for _, t in ipairs(l) do if tostring(t):find(pattern, 1, true) then return true end end
	return false
end

test("r6 ui: the file loads", function()
	ok(H ~= nil, "the harness")
	eq(type(T.newWorld), "function")
end)

test("r6 ui: tradecheck - no ride, no warning (strangers may trade you any time)", function()
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	local seen = catchToasts(r)
	w:addBot(SLY, { spot = "Orgrimmar" })
	H.state[r.env.TradeFrame].shown = true
	w:openTrade(w:player(SLY), r.player)
	w:advance(1)
	ok(not anyFind(seen, "isn't your driver"), "no warning without a ride: " .. list(seen))
	ok(#r:findText("^Wuber: ") == 0, "no strip")
	clean(w)
end)

---------------------------------------------------------------------------
-- unpaidtext (#14)
---------------------------------------------------------------------------

test("r6 ui: unpaidtext - the unpaid end never says 'saved to your trips' and says drivers can block", function()
	local w, r = riderWithRide("done", { unpaid = true, saved = 600 })
	r.W.UI.Show("done")
	w:advance(3)
	ok(has(r, "Ride ended", true), texts(r))
	ok(not has(r, "saved to your trips", true) and not has(r, "Saved to your trips", true), "no 'saved to your trips': " .. texts(r))
	ok(has(r, "Drivers can block riders who don't pay.", true), "the block line: " .. texts(r))
	ok(not has(r, "You saved", true), "no time-saved brag on an unpaid end")
	-- a paid ride still says it
	r.W.ride.unpaid, r.W.ride.paid = nil, 5000
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(has(r, "saved to your trips", true), "paid: " .. texts(r))
	ok(not has(r, "Drivers can block", true), "paid: no warning")
	clean(w)
end)

---------------------------------------------------------------------------
-- helperpause (#17): helpers can't pause from the mini console or the minimap
---------------------------------------------------------------------------

test("r6 ui: helperpause - a helper's mini Pause, minimap shift-right-click and D.SetPaused never pause", function()
	local w = newWorld()
	local h = T.rider(w, "Pat Helper", { class = "PRIEST" })
	w:advance(15)
	local DR = h.W.Drive
	local pauses = 0
	DR.Role = function() return "helper" end
	DR.IsOpen = function() return true end
	DR.IsPaused = function() return false end
	DR.SetPaused = function() pauses = pauses + 1 return true end
	local D = h.W.Driver
	eq(D.CanPause(), false, "a helper can't pause")
	eq(h.W.UI.MayPause(), false, "UI.MayPause")
	eq(D.SetPaused(true), false, "D.SetPaused refuses")
	-- the minimap: shift-right-click
	h.env.IsShiftKeyDown = function() return true end
	local mm = h.env.WuberMinimapButton
	ok(mm, "the minimap button")
	h:click(mm, "RightButton")
	w:advance(1)
	eq(pauses, 0, "no pause from the minimap")
	-- the mini console's Pause (built on demand): its click does nothing, its label says so
	local mini = h.W.UI.drive.mini
	if not mini then
		DR.button = DR.button or h.env.WuberDriveButton
		D.UpdateMini()
		mini = h.W.UI.drive.mini
	end
	if mini then
		H.runScript(mini.pause, "OnClick", "LeftButton")
		eq(pauses, 0, "no pause from the mini console")
	end
	-- a Warlock can
	DR.Role = function() return "driver" end
	eq(D.CanPause(), true)
	h:click(mm, "RightButton")
	w:advance(1)
	eq(pauses, 1, "the driver's shift-right-click pauses")
	clean(w)
end)

test("r6 ui: timers - the mini console's ticker never runs on a rider, and only while the big button floats", function()
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	eq(r.W.Driver.MiniTicking(), false, "a rider: no ticker")
	-- count the 0.25 s tickers this client has
	local function quarterTickers(c)
		local n = 0
		for _, t in ipairs(w.timers) do
			if t.client == c and t.every == 0.25 and not t.cancelled then n = n + 1 end
		end
		return n
	end
	local base = quarterTickers(r)
	-- a Warlock with the big button floating: it runs; docked or hidden: it stops
	local a = w:addClient(T.ANA, { spot = "Undercity", class = "WARLOCK" })
	w:advance(15)
	local DR, D = a.W.Drive, a.W.Driver
	local floating = false
	DR.Button = DR.Button or {}
	local realFloating = DR.Button.Floating
	DR.Button.Floating = function() return floating end
	DR.button = DR.button or a.env.WuberDriveButton
	ok(DR.button, "the big button")
	H.state[DR.button].shown = true
	D.SyncMini()
	eq(D.MiniTicking(), false, "docked: no ticker")
	floating = true
	D.SyncMini()
	eq(D.MiniTicking(), true, "floating: the ticker runs")
	floating = false
	a.W.Fire("DRIVE")
	eq(D.MiniTicking(), false, "docked again: stopped (on the DRIVE event)")
	DR.Button.Floating = realFloating
	eq(quarterTickers(r), base, "the rider never got one")
	clean(w)
end)

---------------------------------------------------------------------------
-- redraws (#10): the map's pins redraw at most 4 times a second
---------------------------------------------------------------------------

test("r6 ui: redraws - 60 DRIVERS events in half a second redraw the map pins at most 3 times", function()
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR, { openMap = { stitched = true } })
	w:advance(15)
	r.env.WorldMapFrame:Show()
	r.env.WorldMapFrame:SetMapID(1414)
	w:advance(1)
	local M = r.W.Map
	local refreshes = 0
	local orig = M.Refresh
	M.Refresh = function(...) refreshes = refreshes + 1 return orig(...) end
	local before = M.redraws
	for i = 1, 60 do
		r.W.Fire("DRIVERS")
		if i % 6 == 0 then w:advance(0.05) end
	end
	w:advance(1)
	ok(M.redraws - before >= 1, "redrawn at least once")
	ok(M.redraws - before <= 3, "at most 3 redraws for 60 events: " .. (M.redraws - before))
	M.Refresh = orig
	-- closed map: none
	r.env.WorldMapFrame:Hide()
	before = M.redraws
	for _ = 1, 10 do r.W.Fire("DRIVERS") end
	w:advance(1)
	eq(M.redraws, before, "closed map: nothing")
	clean(w)
end)

---------------------------------------------------------------------------
-- shift (#20): the end-of-shift card when the driver closes
---------------------------------------------------------------------------

test("r6 ui: shift - closing after a shift with rides shows the summary card; a shift with none shows nothing", function()
	local w = newWorld()
	local a = w:addClient(T.ANA, { spot = "Undercity", class = "WARLOCK" })
	w:advance(15)
	local DR = a.W.Drive
	a.W.Char().wizard = true
	local open = true
	DR.IsOpen = function() return open end
	DR.SetOpen = function(on) open = on return true end
	local sum = { rides = 7, copper = 41000, tips = 3000, open = 7200, bestHour = 20, bestCopper = 15000, crewRides = 0, crewCopper = 0 }
	local called = 0
	DR.ShiftSummary = function() called = called + 1 return sum end
	openTab(a)
	a:clickOn(a.W.Driver.ui.console.open) -- Close
	w:advance(1)
	eq(open, false, "closed")
	eq(called, 1, "DR.ShiftSummary once, after closing")
	ok(has(a, "Shift complete", true), "the card: " .. texts(a))
	ok(has(a, "4g 10s", true), "gold: " .. texts(a))
	ok(has(a, "20:00", true), "best hour: " .. texts(a))
	ok(has(a, "2 h", true), "time open: " .. texts(a))
	ok(has(a, "this shift · 2g an hour", true), "gold per hour: " .. texts(a))
	a.W.UI.drive.screens.shift.frame:Close(true)
	w:advance(1)
	-- open and close with no rides: no card
	open = true
	sum = { rides = 0, copper = 0, tips = 0, open = 600, crewRides = 0 }
	a.W.Driver.Refresh(true)
	w:advance(1)
	a:clickOn(a.W.Driver.ui.console.open)
	w:advance(1)
	ok(not a.W.UI.drive.screens.shift.frame.open, "no card for an empty shift")
	clean(w)
end)

---------------------------------------------------------------------------
-- flight costs (Wuber): Confirm, the pay strip, Done, Trips; hidden without data
---------------------------------------------------------------------------

test("r6 ui: flight - Confirm says what flying costs against the summon (exact costs only, review 2.2 #10); nothing without data", function()
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	r.W.db.coach, r.W.db.tipPct = true, 0
	r.W.drivers = r.W.drivers or {}
	-- (round 13, I14) a place a flight goes from Orgrimmar: Undercity is by zeppelin (free, no flight)
	r.W.drivers[key(MIA)] = { name = MIA, key = key(MIA), dest = "Thunder Bluff", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime() }
	local cost, exact = 2300, 0
	r.W.FlightCost = function(from, to)
		eq(from, nil, "from where I stand")
		eq(to, "Thunder Bluff")
		return cost, exact
	end
	r.W.UI.Show("confirm", key(MIA))
	w:advance(2)
	ok(not has(r, "vs flying", true), "a cost no flight master showed: no line: " .. texts(r))
	ok(not has(r, "about 23s", true), "never 'about'")
	exact = 1
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(has(r, "Net " .. G("27" .. SI) .. " vs flying", true), "learnt: " .. texts(r))
	-- flying costs more than the fare: the summon saves
	cost = 6200
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(has(r, "Saves " .. G("12" .. SI) .. " vs flying", true), "saves: " .. texts(r))
	ok(not has(r, "Net -", true) and not has(r, "really costs -", true), "never negative")
	-- no data: no line
	cost = nil
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not has(r, "vs flying", true), "hidden: " .. texts(r))
	r.W.FlightCost = nil
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not has(r, "vs flying", true), "no engine: hidden")
	clean(w)
end)

---------------------------------------------------------------------------
-- rrmentions (#4): the old addon is never named on screen
---------------------------------------------------------------------------

test("r6 ui: rrmentions - the retire card says 'Your old summoning addon is still on'; no UI file has a 'Ritual Rides' string", function()
	local files = {}
	for _, old in ipairs({ "Driver", "UI_Drive", "UI", "UI_Settings", "UI_Trips", "Theme", "FX", "Map", "Nameplates" }) do
		local src = H.F.sources(old) -- the old file, or the modules its code moved to (tests/lib/files.lua)
		ok(#src > 0, old .. "'s files in the TOC")
		for _, f in ipairs(src) do files[#files + 1] = f end
	end
	for _, f in ipairs(files) do
		local t = T.readFile(H.ADDONS.Wuber .. "/" .. f) or ""
		-- (anchors) only the strings a player could see: the words "Ritual Rides" in a comment or a code name are no mention
		local at = {}
		for _, p in ipairs(SRC.pieces(t)) do
			if p.kind == "string" and SRC.hasWord(p.text, "ritual rides") then at[#at + 1] = p.line end
		end
		ok(#at == 0, f .. " names it (lines " .. table.concat(at, ", ") .. ")")
		for s in t:gmatch('"([^"\n]*)"') do
			ok(not s:lower():find("ritualrides", 1, true) or s == "RitualRides", f .. ": " .. s)
		end
	end
	-- the card itself, with the old addon still driving
	local w = newWorld()
	local a = w:addClient(T.ANA, { spot = "Undercity", class = "WARLOCK" })
	w:advance(15)
	local DR = a.W.Drive
	DR.Lock = function() return "rr" end
	local db = DR.db or a.W.db.drive
	db.imported = db.imported or { at = 1 }
	openTab(a)
	ok(has(a, "Your old summoning addon is still on", true), "the card: " .. texts(a))
	ok(has(a, "Switch it off and reload", true), texts(a))
	ok(has(a, "Your old addon is driving", true), "the provider view: " .. texts(a))
	for _, t in ipairs(a:visibleTexts()) do ok(not t:lower():find("ritual rides", 1, true), "on screen: " .. t) end
	clean(w)
end)

test("r6 ui: wuberhint - bare 'wuber' in Trade is asked, never a buyer, shown only once the sender answers as a driver; tip toast once; editor line", function()
	local w = newWorld()
	local d = T.driver(w, "Bob Stone")
	local r = T.rider(w)
	w:splitChannel(d, "other")
	T.settle(w, 20)
	T.goOnline(d)
	w:advance(5)
	local function qs()
		local n = 0
		for _, e in ipairs(T.msgs(w, "Q", "Wuber TestCharacter", "WHISPER")) do
			if H.key(e.target) == "bob stone" then n = n + 1 end
		end
		return n
	end
	-- a non-driver saying wuber: asked, never shown, never a buyer
	-- (job 2884: a bare "wuber" is a mention now; mentions wait a minute after login and go 3-15 s later)
	w:advance(60)
	local q0 = qs()
	w:chatFrom("Some Body", "anyone use wuber? wts summons", "CHANNEL", "Trade")
	w:advance(8)
	eq(r.W.drivers["some body"], nil, "a non-driver is never listed")
	eq(r.W.net.advertsHeard, 0, "a hint is not a tagged advert")
	ok(not (r.W.queue and r.W.queue["some body"]), "never a buyer")
	-- the driver typed wuber himself: a Q goes out, he is listed only after his own D
	w:chatFrom("Bob Stone", "WTS summons, Wuber ok", "CHANNEL", "Trade")
	w:advance(1)
	eq(r.W.fallback.unconfirmed["bob stone"], nil, "a mention is not an unconfirmed advert name")
	w:advance(25)
	ok(qs() > q0, "a Q went to the hint sender")
	ok(r.W.drivers["bob stone"], "listed once his addon answered as a driver")
	-- tip toast: once per character
	local d2 = T.driver(w, "Cal Lock")
	T.settle(w, 5)
	local seen = catchToasts(d2)
	T.goOnline(d2)
	d2.W.Driver.SetOnline(false)
	T.goOnline(d2)
	local n = 0
	for _, t in ipairs(seen) do if t:find("put the word Wuber in any advert", 1, true) then n = n + 1 end end
	eq(n, 1, "the tip toast shows once: " .. list(seen))
	ok(d2.W.Char().advertTipShown, "flag stored")
	-- the editor line
	openTab(d, "Drive")
	d.W.UI.ShowDrive("messages", "advert")
	w:advance(1)
	ok(has(d, "Put Wuber in them", true), "editor line: " .. texts(d))
	clean(w)
end)
