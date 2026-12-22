-- (2.6.2 step 10b2) Console words: separators, status strip, one count, crew & clickers pages, Note..., End ride warning.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Rider"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

test("console words 1: Clickers page quotes button names; I need clickers is there for a Warlock only", function()
	local w = T.newWorld()
	-- Non-Warlock: "I need clickers" button is NOT drawn
	local mage = w:addClient(BEA, { spot = SPOT, class = "MAGE" })
	-- Warlock who can ask: "I need clickers" button IS drawn
	local lock = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", crewRule = true })
	T.settle(w)

	for _, c in ipairs({ mage, lock }) do
		c.W.Clickers.List = function() return {} end
		c.W.UI.Toggle(true)
		ok(c.W.UI.SelectTab("Clickers"), "Clickers tab opens")
		w:advance(1)
	end

	local mb = mage.W.UI.ClickersBoard.Board()
	ok(mb and mb.empty and mb.empty:IsShown(), "mage sees empty board message")
	local mtxt = mb.empty.wuberText or ""
	ok(not mtxt:find("I need clickers", 1, true), "non-Warlock without button does not see 'press \"I need clickers\" above': " .. mtxt)
	ok(mb.can and mb.can.desc and (mb.can.desc.wuberText or ""):find('"I can click"', 1, true),
		"'I can click' is quoted in Clickers card: " .. tostring(mb.can and mb.can.desc and mb.can.desc.wuberText))

	local lb = lock.W.UI.ClickersBoard.Board()
	ok(lb and lb.empty and lb.empty:IsShown(), "warlock sees empty board message")
	-- (3.0.0: the button stands at the foot, under the line, and says it itself; no words say "above")
	local ltxt = lb.empty.wuberText or ""
	ok(not ltxt:find("I need clickers", 1, true), "the line does not send a Warlock to a button above it: " .. ltxt)
	ok(lb.need.ask:IsVisible() and lb.need.ask.label:GetText() == "I need clickers", "the Warlock sees the button itself")
	ok(lb.need.text:IsVisible(), "and what it does")
	ok(mb.need.ask.label:GetText() ~= "I need clickers", "the non-Warlock has no such button")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("console words 2: Crew page drops first 'Your crew' sentence and shows 'my window' caption only when switch is shown", function()
	local w = T.newWorld()
	local chars = {
		[key(ANA)] = { captain = "", wizard = true, crew = { { name = BEA, role = "helper", app = true } }, price = 5000, dest = SPOT },
	}
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { coach = true, chars = chars } } })
	w:addBot(BEA, { spot = SPOT, class = "MAGE" })
	T.settle(w)
	T.openDrive(a)
	a.W.UI.ShowDrive("crew")
	w:advance(1)
	a.W.Driver.RefreshNow()

	local s = a.W.Mod("UI.Driver.Screens").st.screens.crew
	local intro = s.intro:GetText() or ""
	ok(not intro:find("^Your crew%."), "Crew intro drops first 'Your crew.' sentence: " .. intro)
	eq(intro, "Warlocks cast and click; others click the portal. Each says yes once.", "Crew intro starts with Warlocks cast and click")
	ok(s.ownNote and s.ownNote:IsShown(), "'my window' caption is shown when switch is shown")
	eq(s.ownNote.wuberText, "Share customer notes with this window and see the chat requests it hears. Only mark your own characters.", "caption matches tooltip")

	-- When BookShareOn is off, switch is hidden and caption is hidden
	a.W.Drive.BookShareOn = function() return false end
	a.W.Driver.RefreshNow()
	ok(not s.ownNote:IsShown(), "'my window' caption is hidden when switch is hidden")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("console words 3: big button uses dot separators and 'click' instead of 'tap'", function()
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = { coach = true } } })
	T.settle(w)
	local W, DR = a.W, a.W.Drive

	-- Closed (sell mode)
	DR.SetOpen(false)
	local closed = DR.Plan()
	eq(closed.sub, "click Open in Wuber's Drive tab", "closed sub uses click")
	eq(closed.here, "Click Open below to start taking riders", "closed here uses Click")
	eq(closed.below, "click Open below", "closed below uses click")

	-- Closed (raid mode)
	DR.SetMode("raid")
	local raidClosed = DR.Plan()
	eq(raidClosed.sub, "click Start in Wuber's Drive tab", "raid closed sub uses click")
	eq(raidClosed.here, "Click Start below to begin raid summons", "raid closed here uses Click")
	eq(raidClosed.below, "click Start below", "raid closed below uses click")

	-- Open idle
	DR.SetMode("sell")
	DR.SetOpen(true)
	local openIdle = DR.Plan()
	eq(openIdle.title, "Open · waiting for riders", "open idle title uses dot")
	ok(openIdle.sub:find(" · whisper word: ", 1, true), "open idle sub uses dot: " .. tostring(openIdle.sub))

	-- Paused with queued rider
	DR.customers = { [key(DAN)] = { name = DAN, key = key(DAN), state = "queued", dest = SPOT } }
	DR.SetPaused(true)
	local pausedPlan = DR.Plan()
	ok(pausedPlan.title:find("Paused · ", 1, true), "paused title uses dot: " .. tostring(pausedPlan.title))

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("console words 4: status strip keeps 'today (7)' whole and narrows price chip first", function()
	local w = T.newWorld()
	local c = w:addClient(ANA, { spot = "Ratchet", class = "WARLOCK", shards = 20 })
	T.settle(w)
	local plan = c.W.Mod("UI.Driver.Build").planStatus
	local m = {
		strip = 340, wordW = 50, room = 324, fuel = 60,
		rides = { full = 70, short = 30, small = 24 },
		gold = { 60, 50, 44, 40 },
		fare = { w = 150, own = 159, min = 120, two = 90 },
	}
	local p = plan(m, nil, false)
	eq(p.rides, "full", "at room 324 (narrower than own=363), 'today (7)' stays whole")
	eq(p.fareLines, 1, "fare stays on 1 line")
	eq(p.gold, 1, "gold stays at heading size while fare narrows to min first")

	-- Even narrower (room 284, typical narrow strip): 'today (7)' still stays whole!
	m.room = 284
	local p2 = plan(m, nil, false)
	eq(p2.rides, "full", "at room 284, 'today (7)' stays whole")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("console words 5: busy-zone 'asking' count shows only while driver's own list is empty", function()
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = { coach = true } } })
	T.settle(w)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	DR.Sorted = function() return {} end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)

	W.BusyZones.Clear()
	W.BusyZones.Heard(key(DAN), SPOT)
	D.RefreshNow()
	local v = D.ui.console
	ok(v.busy and v.busy:IsShown(), "busy-zone line shown when driver's own list is empty")

	-- Non-empty driver list: busy-zone line hides so two counts don't appear together
	DR.Sorted = function() return { { name = DAN, key = key(DAN), state = "queued", dest = SPOT } } end
	D.RefreshNow()
	ok(not v.busy:IsShown(), "busy-zone line hidden when driver's own list is non-empty")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("console words 6: 'Note...' button comes from W.L locale table", function()
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", locale = "deDE", languageOn = true,
		saved = { Wuber = { coach = true, advanced = true } } })
	T.settle(w)
	local W, D = a.W, a.W.Driver
	W.L["Note..."] = "DE:Notiz..."
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)

	D.OpenMenu({ name = DAN, key = key(DAN), state = "queued" })
	w:advance(1)
	local s = D.ui.sheets.menu
	ok(s and s.items and s.items.custnote and s.items.custnote.note, "custnote row built")
	eq(s.items.custnote.note.label:GetText(), "DE:Notiz...", "'Note...' comes from W.L")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("console words 7: End ride lands on unpaid Done page without the red 'Drivers can block' warning; other unpaid paths use quiet colour", function()
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, price = 5000 })
	local r = w:addClient(DAN, { spot = SPOT, class = "MAGE" })
	T.settle(w)
	w:group({ ANA, DAN })
	w:advance(1)

	-- Set up an arrived unpaid ride for Dan
	r.W.ride = {
		id = "endride-1",
		driver = ANA,
		driverKey = key(ANA),
		addr = ANA,
		payee = ANA,
		payto = ANA,
		summoner = ANA,
		dest = SPOT,
		price = 5000,
		state = "arrived",
		at = r.env.GetTime(),
		changed = r.env.GetTime(),
	}
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	r.W.UI.SelectTab("Ride")
	w:advance(1)

	local rideScreen = r.W.UI.state and r.W.UI.state.screens and r.W.UI.state.screens.found
	ok(rideScreen and rideScreen.endRide and rideScreen.endRide:IsShown(), "End ride button is shown on arrived Ride page")

	-- Click End ride
	rideScreen.endRide:GetScript("OnClick")(rideScreen.endRide) -- direct-click: Ride.lua:864 non-secure ghost pill
	w:advance(1)

	eq(r.W.ride.state, "done", "End ride moves ride to done")
	eq(r.W.ride.unpaid, true, "End ride marks ride unpaid")
	eq(r.W.ride.endedBy, "rider", "End ride sets endedBy = 'rider'")

	local doneScreen = r.W.UI.state and r.W.UI.state.screens and r.W.UI.state.screens.done
	ok(doneScreen and doneScreen.unpaidText and doneScreen.unpaidText:IsShown(), "Done screen shows unpaidText")
	local txt = doneScreen.unpaidText.wuberText or ""
	ok(not txt:find("Drivers can block riders who don't pay.", 1, true),
		"End ride path must NOT show 'Drivers can block riders who don't pay.': " .. txt)

	-- Other unpaid path (e.g. endedBy = 'auto'): shows the line in quiet muted colour (NOT red)
	r.W.ride.endedBy = "auto"
	doneScreen.update()
	local autoTxt = doneScreen.unpaidText.wuberText or ""
	ok(autoTxt:find("Drivers can block riders who don't pay.", 1, true), "auto unpaid path shows block warning")
	local redCode = r.W.Theme.Code("red")
	local mutedCode = r.W.Theme.Code("quiet")
	ok(not autoTxt:find(redCode, 1, true), "warning does NOT use red colour: " .. autoTxt)
	ok(autoTxt:find(mutedCode, 1, true), "warning uses quiet muted colour: " .. autoTxt)

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
