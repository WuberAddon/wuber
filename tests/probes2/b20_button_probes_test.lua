-- Topmost-frame click probes (c:frameAt / c:clickOn) for every button added or updated since v2.4.5:
--   UI/Rider/ListBar.lua (Sort chip, Open now chip, busy-hidden Show button, recent-places chips)
--   UI/Rider/HeardRows.lua + UI/Secure.lua (Heard in chat Whisper button + WuberHeardButton overlay)
--   UI/Driver/Mini.lua (WuberDriveMini Main window pill + crew-short Open pill)
--   UI/Driver/Console.lua + UI/Driver/Draw.lua (crew-short Open & Advertise pills, owing card Block & Dismiss)
--   UI/Settings/Find.lua (search result buttons for post-2.4.5 settings + settings_search_pay)
local META = {
	buttons = {
		{ id = "Sort: Price <Button> @ListBar.lua", file = "ListBar.lua", screen = "home_list" },
		{ id = "Sort: Ready now <Button> @ListBar.lua", file = "ListBar.lua", screen = "home_list" },
		{ id = "Open now <Button> @ListBar.lua", file = "ListBar.lua", screen = "home_list" },
		{ id = "3 busy drivers hidden \194\183 Show <Button> @ListBar.lua", file = "ListBar.lua", screen = "home_list" },
		{ id = "1 busy driver hidden \194\183 Show <Button> @ListBar.lua", file = "ListBar.lua", screen = "home_list" },
		{ id = "Ratchet (2) <Button> @ListBar.lua", file = "ListBar.lua", screen = "home_list" },
		{ id = "All <Button> @ListBar.lua", file = "ListBar.lua", screen = "home_list" }, -- (3.0.0) the place chips above the list came here from Home.lua
		{ id = "Ratchet <Button> @ListBar.lua", file = "ListBar.lua", screen = "home_list" },
		{ id = "Orgrimmar (3) <Button> @ListBar.lua", file = "ListBar.lua", screen = "home_list_recent" },
		{ id = "Whisper <Button> @HeardRows.lua", file = "HeardRows.lua", screen = "home_heard" },
		{ id = "(no label) Secure.lua <Button> @Secure.lua", file = "Secure.lua", name = "WuberHeardButton", screen = "home_heard" },
		{ id = "Main window <Button> @Mini.lua", file = "Mini.lua", screen = "float_open" },
		{ id = "[rounded] <Button> @Mini.lua", file = "Mini.lua", screen = "float_open" }, -- (2.8.0) the drag grip left of Main window
		{ id = "Run the setup again <Button> @Pages.lua", file = "Pages.lua", screen = "settings_driving" }, -- (2.8.0) Settings > Driving: shows the setup card (probed in b20_settings_probes_test.lua)
		{ id = "Arcane Plasma <Button> @ThemePicker.lua", file = "ThemePicker.lua", screen = "settings_realm_type_chosen" }, -- (living themes) probed in b20_settings_probes_test.lua
		{ id = "Arcane Plasma <Button> @ThemePicker.lua", file = "ThemePicker.lua", screen = "settings_realm_type_unknown" }, -- (living themes) probed in b20_settings_probes_test.lua
		{ id = "Fel Fire <Button> @ThemePicker.lua", file = "ThemePicker.lua", screen = "settings_realm_type_chosen" }, -- (living themes) probed in b20_settings_probes_test.lua
		{ id = "Fel Fire <Button> @ThemePicker.lua", file = "ThemePicker.lua", screen = "settings_realm_type_unknown" }, -- (living themes) probed in b20_settings_probes_test.lua
		{ id = "Liquid Gold <Button> @ThemePicker.lua", file = "ThemePicker.lua", screen = "settings_realm_type_chosen" }, -- (living themes) probed in b20_settings_probes_test.lua
		{ id = "Liquid Gold <Button> @ThemePicker.lua", file = "ThemePicker.lua", screen = "settings_realm_type_unknown" }, -- (living themes) probed in b20_settings_probes_test.lua
		{ id = "Whisper back: on <Button> @Mini.lua", file = "Mini.lua", screen = "float_open" },
		{ id = "Open <Button> @Mini.lua", file = "Mini.lua", screen = "float_closed" },
		{ id = "Open <Button> @Console.lua", file = "Console.lua", screen = "console_crew_short" },
		{ id = "Advertise <Button> @Console.lua", file = "Console.lua", screen = "console_crew_paused" },
		{ id = "Block <Button> @Draw.lua", file = "Draw.lua", screen = "console_owing" },
		{ id = "Dismiss <Button> @Draw.lua", file = "Draw.lua", screen = "console_owing" },
		{ id = "Count a smaller payment as paid <Button> @Find.lua", file = "Find.lua", screen = "settings_search_pay" },
		{ id = "smaller payment <Frame> @Find.lua", file = "Find.lua", screen = "settings_search_pay" },
		{ id = "smaller payment <EditBox> @Find.lua", file = "Find.lua", screen = "settings_search_pay" },
		{ id = "What riders see about you <Button> @Find.lua", file = "Find.lua", screen = "settings_search" },
		{ id = "Lowest price I accept <Button> @Find.lua", file = "Find.lua", screen = "settings_search" },
		{ id = "Guild rides on the house <Button> @Find.lua", file = "Find.lua", screen = "settings_search" }, -- (2.8.2) "price" is in its help line
		{ id = "Regulars: rides needed <Button> @Find.lua", file = "Find.lua", screen = "settings_search" },
		{ id = "What Wuber sends <Button> @Find.lua", file = "Find.lua", screen = "settings_search" },
		{ id = "(long text) <Button> @Find.lua", file = "Find.lua", screen = "settings_search" },
		-- (2.6.0) the Trips tab's Show my week button (UI.Weekly); its topmost click probe is tests/look260/weekly_recap_test.lua 7
		{ id = "Show my week <Button> @Weekly.lua", file = "Weekly.lua", screen = "trips" },
		{ id = "Show my week <Button> @Weekly.lua", file = "Weekly.lua", screen = "simple_trips" },
		{ id = "Show my week <Button> @Weekly.lua", file = "Weekly.lua", screen = "trips_cue" },
		{ id = "Show my week <Button> @Weekly.lua", file = "Weekly.lua", screen = "trips_empty" },
		-- (2.6.0) the weekly recap card's See my week, Not now, Got it and close (tests/look260/weekly_recap_test.lua 2, 10 and 11 click them)
		{ id = "See my week <Button> @Weekly.lua", file = "Weekly.lua", screen = "weekly" },
		{ id = "Not now <Button> @Weekly.lua", file = "Weekly.lua", screen = "weekly" },
		{ id = "[circle] <Button> @Weekly.lua", file = "Weekly.lua", screen = "weekly" },
		{ id = "Got it <Button> @Weekly.lua", file = "Weekly.lua", screen = "weekly_list" },
		{ id = "[circle] <Button> @Weekly.lua", file = "Weekly.lua", screen = "weekly_list" },
		{ id = "Got it <Button> @Weekly.lua", file = "Weekly.lua", screen = "weekly_empty" },
		{ id = "[circle] <Button> @Weekly.lua", file = "Weekly.lua", screen = "weekly_empty" },
		{ id = "Click to help <Button> @Toasts.lua", file = "Toasts.lua", screen = "clicker_toast" },
		-- (2.6.4 05c) helper's end-of-shift card close button
		{ id = "Nice <Button> @Sheets.lua", file = "Sheets.lua", screen = "helper_shift" },
	},
}

local T = ...
if not T then return META end

local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local BASE_BEACON = { "D", "1", "Ratchet", "1413", "500", "500", "5000", "Svc", "open", "1", "4", "", "2.4.9", "", "0", "1", "", "1" }

local function injectBeacon(w, name, o)
	o = o or {}
	local f = {}
	for i, v in ipairs(BASE_BEACON) do f[i] = v end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 5000)
	f[9] = o.state or "open"
	f[11] = tostring(o.seats or 4)
	f[15] = tostring(o.queue or 0)
	f[18] = o.starter or "1"
	if o.note then
		for i = 19, 24 do f[i] = "" end
		f[25] = o.note
	end
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.4)
end

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if tostring(t):find(needle, 1, true) then return true end
	end
	return false
end

local function assertTopmost(c, region, label, allowOverlay)
	ok(isVisible(region), label .. ": region is visible")
	local r = H.rect(region)
	ok(r and r.w > 0 and r.h > 0, label .. ": region has positive rect")
	local cx, cy = r.l + r.w / 2, r.b + r.h / 2
	local taker = c:frameAt(cx, cy)
	ok(taker ~= nil, label .. ": frameAt found a topmost frame")
	if allowOverlay and taker == allowOverlay then
		return taker
	end
	ok(taker == region or Lib.isUnder(taker, region),
		label .. ": topmost frame at centre is " .. Lib.describe(taker) .. ", expected " .. Lib.describe(region))
	return taker
end

local function openRiderHome(ctx)
	local W, w = ctx.W, ctx.w
	W.db.coach = true
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.EndCoach()
	W.UI.SelectTab("Ride")
	W.UI.Show("home")
	w:advance(0.8)
	W.UI.Refresh(true)
	w:advance(0.6)
	return W.UI.state.screens.home
end

local function isShown(f)
	return f ~= nil and f.IsShown ~= nil and f:IsShown() == true
end

local function rowOrder(W)
	local rows = {}
	for key, card in pairs(W.UI.state.cards or {}) do
		if card.IsShown and card:IsShown() and not card.off then
			rows[#rows + 1] = { key = key, y = card:GetTop() or 0 }
		end
	end
	table.sort(rows, function(a, b)
		if a.y ~= b.y then return a.y > b.y end
		return a.key < b.key
	end)
	local out = {}
	for i, r in ipairs(rows) do out[i] = r.key end
	return table.concat(out, ",")
end

test("probes2 b20 ListBar: recent place chip on filtered home_list toggles watch for Ratchet", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	injectBeacon(w, "Open One", { dest = "Ratchet", price = 5000, state = "open" })
	injectBeacon(w, "Busy One", { dest = "Ratchet", price = 5100, state = "busy", queue = 2 })

	local s = openRiderHome(ctx)
	W.Mod("UI.Rider.ListBar").SetFreeOnly(true)
	W.UI.Refresh(true)
	w:advance(0.4)
	local chip = s.listFoot and s.listFoot.places and s.listFoot.places[1]
	ok(chip ~= nil and chip.place == "Ratchet", "Ratchet (2) recent place chip shown under filtered list")
	c:scrollIntoView(chip)
	w:advance(0.3)
	assertTopmost(c, chip, "Ratchet (2) recent place chip")
	eq(W.UI.IsWatching("Ratchet"), false, "not watching Ratchet before click")
	c:clickOn(chip)
	w:advance(0.5)
	eq(W.UI.IsWatching("Ratchet"), true, "clicking Ratchet (2) chip enabled watch for Ratchet")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 ListBar: a place chip above the list keeps only its drivers, and All brings the others back", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	injectBeacon(w, "Open One", { dest = "Ratchet", price = 5000 })
	injectBeacon(w, "Bea Two", { dest = "Gadgetzan", price = 5100 })

	local s = openRiderHome(ctx)
	local chips = {}
	for _, b in ipairs(s.chips.list) do if isShown(b) then chips[b.place or "All"] = b end end
	eq(rowOrder(W), "open one,bea two", "both drivers are listed")
	c:scrollIntoView(chips.Ratchet)
	w:advance(0.3)
	assertTopmost(c, chips.Ratchet, "Ratchet place chip")
	c:clickOn(chips.Ratchet)
	w:advance(0.6)
	eq(W.UI.state.filter and W.UI.state.filter.place, "Ratchet", "the list is for Ratchet")
	eq(rowOrder(W), "open one", "only the driver to Ratchet is left")
	c:scrollIntoView(chips.All)
	w:advance(0.3)
	assertTopmost(c, chips.All, "All chip")
	c:clickOn(chips.All)
	w:advance(0.6)
	eq(W.UI.state.filter, nil, "no place is chosen")
	eq(rowOrder(W), "open one,bea two", "both drivers are back")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 ListBar: recent place chip toggles watch alert immediately even behind WhatsNew card", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.rides = {} -- short empty stack so recent places stand above the empty state
	for _, nm in ipairs({ "Ana One", "Bea Two", "Cal Three" }) do
		injectBeacon(w, nm, { dest = "Orgrimmar" })
	end
	for _, nm in ipairs({ "Bob One", "Mia Two" }) do
		injectBeacon(w, nm, { dest = "Gadgetzan" })
	end
	w:advance(200) -- expire live beacons while keeping 48h sightings
	-- age sightings past 24h (within 48h) so the 48-hour recent-places chips show instead of Seen earlier today
	for _, s in pairs(W.db.seenDrivers) do s.at = c.env.time() - 25 * 3600 end

	local s = openRiderHome(ctx)
	ok(hasText(c, "Seen in the last 48 hours:"), "recent places heading shown")
	local chip = s.listFoot and s.listFoot.places and s.listFoot.places[1]
	ok(chip ~= nil and chip.place == "Orgrimmar", "first recent place chip is Orgrimmar")

	-- Open WhatsNew collapsed card at the side to verify direct bell toast is not held (#260)
	local WN = W.Mod("UI.WhatsNew")
	W.db.newsSeen = nil
	WN.Show(WN.Version() or "2.4.9", false)
	w:advance(0.4)

	c:scrollIntoView(chip)
	w:advance(0.3)
	assertTopmost(c, chip, "Orgrimmar (3) recent place chip")
	eq(W.UI.IsWatching("Orgrimmar"), false, "not watching Orgrimmar before click")

	c:clickOn(chip)
	w:advance(0.5)
	eq(W.UI.IsWatching("Orgrimmar"), true, "clicking recent place chip enabled watch for Orgrimmar")
	ok(hasText(c, "We'll tell you when a driver to Orgrimmar comes online"), "direct watch toast shown immediately")

	c:clickOn(chip)
	w:advance(0.5)
	eq(W.UI.IsWatching("Orgrimmar"), false, "second click disabled watch for Orgrimmar")
	ok(hasText(c, "No more alerts for Orgrimmar"), "unwatch toast shown")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Clickers: Click to help toast button is topmost and sends offer", function()
	local w = T.newWorld()
	local lock = w:addClient("Mia Lock", { spot = "Undercity", class = "WARLOCK", saved = { Wuber = { chars = {
		["mia lock"] = { captain = "", wizard = true, crew = {
			{ name = "Bea Helper", role = "helper", app = false },
			{ name = "Cal Helper", role = "helper", app = false },
		} },
	} } } })
	lock.crewRule = true
	w:addBot("Bea Helper", { spot = "Undercity", class = "MAGE" })
	w:addBot("Cal Helper", { spot = "Undercity", class = "MAGE" })
	local c = w:addClient("Dan Clicker", { spot = "Orgrimmar", class = "MAGE" })
	T.settle(w)
	w:group({ "Mia Lock", "Bea Helper" })
	w:advance(2)
	local captured
	local origToast = c.W.UI.Toast
	c.W.UI.Toast = function(text, kind, onClick, direct, button)
		local t = origToast(text, kind, onClick, direct, button)
		if kind == "ask" then captured = t end
		return t
	end
	eq(c.W.Clickers.Available(true), true, "Dan says I can click")
	w:advance(1)
	lock.W.Clickers.Ask(true)
	w:advance(2)
	ok(captured and captured.action and isVisible(captured.action), "Click to help button is visible")
	assertTopmost(c, captured.action, "Click to help toast button")
	c:clickOn(captured.action)
	w:advance(2)
	eq(c.W.Clickers.Offered("mia lock"), true, "clicking Click to help sent the offer")
end)

test("b20 probes: helper_shift Nice button closes the helper end-of-shift card", function()
	local w = H.NewWorld({})
	local c = w:addClient("Bea Jones", { spot = "Undercity", class = "MAGE" })
	w:advance(16)
	c.W.UI.ShowDrive("console")
	w:advance(0.5)
	local D = c.W.Driver
	D.lastHelperShift = { clicks = 4, share = 12000, at = 100 }
	ok(D.ShowSheet("helpershift"), "helpershift sheet opens")
	w:advance(1)
	eq(D.SheetOpen(), true, "helpershift sheet is open")
	local st = D.ui and D.ui.sheets and D.ui.sheets.helpershift
	local nice = st and st.done
	assertTopmost(c, nice, "helper_shift Nice")
	c:clickOn(nice)
	w:advance(0.5)
	eq(D.SheetOpen(), false, "Nice closed helpershift sheet")
	T.clean(w)
end)

return META
