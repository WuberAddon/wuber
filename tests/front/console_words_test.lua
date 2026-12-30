-- (2.6.2 step 10b2) Console words: separators, status strip, one count, crew & clickers pages, Note..., End ride warning.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Rider"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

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
	eq(intro, "", "(3.0.0) no sentence of its own: each row says what is still missing")
	ok(not s.intro:IsShown(), "and it takes no room")
	ok(s.ownNote and s.ownNote:IsShown(), "'my window' caption is shown when switch is shown")
	eq(s.ownNote.wuberText, "Share customer notes with this window and see the chat requests it hears. Only mark your own characters.", "caption matches tooltip")

	-- When BookShareOn is off, the caption (about the notes) is hidden; the switch stays: it also says whose settings count
	a.W.Drive.BookShareOn = function() return false end
	a.W.Driver.RefreshNow()
	ok(not s.ownNote:IsShown(), "'my window' caption is hidden while notes are not shared")
	ok(s.members.list[1].own and s.members.list[1].own:IsShown(), "the switch itself stays")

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
	eq(closed.sub, "Click here to start taking riders", "closed sub uses click")
	eq(closed.here or closed.below, nil, "the same words docked and floating: the card itself opens")

	-- Closed (raid mode)
	DR.SetMode("raid")
	local can = DR.CanRunRaid
	DR.CanRunRaid = function() return true end -- (stub: leading a raid)
	local raidClosed = DR.Plan()
	DR.CanRunRaid = can
	eq(raidClosed.sub, "Click here to start raid summons", "raid closed sub uses click")
	eq(raidClosed.here or raidClosed.below, nil, "the same words docked and floating")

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

-- (3.0.0) "console words 4", what the status strip gives up first, is asked of the new line in tests/v3_slots_console/line_test.lua: it is always
-- one line now, and the fare outlasts the take.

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

	local c = { name = DAN, key = key(DAN), state = "queued" }
	a.W.Drive.SyncRoster = function() end
	a.W.Drive.customers[c.key] = c -- (3.0.0: the menu is about a rider who is in the queue)
	D.OpenMenu(c)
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
	rideScreen.endRide:GetScript("OnClick")(rideScreen.endRide) -- direct-click: the second click, on "End without paying Mia?" (3.0.0)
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
