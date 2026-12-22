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

local function isShown(f)
	return f ~= nil and f.IsShown ~= nil and f:IsShown() == true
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

local function rowOrder(W)
	local rows = {}
	for key, card in pairs(W.UI.state.cards or {}) do
		if card.IsShown and card:IsShown() and not card.off then
			rows[#rows + 1] = { key = key, y = card.targetY or 0 }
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

---------------------------------------------------------------------------
-- 1. UI/Rider/ListBar.lua: Sort chip, Open now chip, Show button, Recent places
---------------------------------------------------------------------------

test("probes2 b20 ListBar: Sort chip goes Price, Ready now, Best via topmost click and reorders rows", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.listButtons = true -- (2.8.1) the Sort and Open now chips are off by default: Settings, Riding turns them on
	injectBeacon(w, "Paused Cheap", { price = 5000, state = "paused" })
	injectBeacon(w, "Open Dear", { price = 9000 })
	injectBeacon(w, "Open Cheap", { price = 6000 })
	injectBeacon(w, "Busy Long", { price = 5000, state = "busy", queue = 5 })
	injectBeacon(w, "Busy Short", { price = 9000, state = "busy", queue = 1 })

	local s = openRiderHome(ctx)
	local sortBtn = s.listBar and s.listBar.sort
	assertTopmost(c, sortBtn, "Sort: Price chip")
	ok(hasText(c, "Sort: Price"), "screen starts on Sort: Price")
	ok(hasText(c, "Drivers set their own price and note. Wuber can't check them."), "trust line is shown under chips")
	eq(rowOrder(W), "open cheap,open dear,busy long,busy short,paused cheap", "initial Price order")

	c:clickOn(sortBtn)
	w:advance(0.6)
	ok(hasText(c, "Sort: Ready now"), "clicking Sort chip changed label to Sort: Ready now")
	eq(W.db.ui and W.db.ui.driverSort, "ready", "saved driverSort = ready")
	eq(rowOrder(W), "open cheap,open dear,busy short,busy long,paused cheap", "Ready now placed shorter queue first")

	assertTopmost(c, sortBtn, "Sort: Ready now chip")
	c:clickOn(sortBtn)
	w:advance(0.6)
	ok(hasText(c, "Sort: Best"), "(2.6.0) second click goes on to Sort: Best")
	eq(W.db.ui and W.db.ui.driverSort, "best", "saved driverSort = best")
	assertTopmost(c, sortBtn, "Sort: Best chip")
	c:clickOn(sortBtn)
	w:advance(0.6)
	ok(hasText(c, "Sort: Price"), "third click returned label to Sort: Price")
	eq(W.db.ui and W.db.ui.driverSort, nil, "cleared driverSort back to default price")
	eq(rowOrder(W), "open cheap,open dear,busy long,busy short,paused cheap", "Price order restored")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 ListBar: Open now chip hides non-free drivers and Show button restores them", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.listButtons = true -- (2.8.1) the Sort and Open now chips are off by default: Settings, Riding turns them on
	injectBeacon(w, "Open One", { price = 5000, state = "open" })
	injectBeacon(w, "Busy One", { price = 5100, state = "busy", queue = 2 })
	injectBeacon(w, "Paused One", { price = 5200, state = "paused" })
	injectBeacon(w, "Full One", { price = 5300, seats = 0 })

	local s = openRiderHome(ctx)
	local freeBtn = s.listBar and s.listBar.free
	local LB = W.Mod("UI.Rider.ListBar")
	assertTopmost(c, freeBtn, "Open now chip")
	eq(LB.FreeOnly(), false, "Open now starts off")
	eq(rowOrder(W), "open one,full one,busy one,paused one", "all four drivers shown")

	c:clickOn(freeBtn)
	w:advance(0.6)
	eq(LB.FreeOnly(), true, "clicking Open now turned filter on")
	eq(rowOrder(W), "open one", "only open free driver remains")
	ok(hasText(c, "3 busy drivers hidden \194\183 Show"), "screen shows 3 busy drivers hidden · Show")

	local showBtn = s.listFoot and s.listFoot.show
	c:scrollIntoView(showBtn)
	w:advance(0.3)
	assertTopmost(c, showBtn, "3 busy drivers hidden · Show button")
	c:clickOn(showBtn)
	w:advance(0.6)
	eq(LB.FreeOnly(), false, "clicking Show turned Open now off")
	ok(not hasText(c, "busy drivers hidden"), "hidden count line cleared")
	eq(rowOrder(W), "open one,full one,busy one,paused one", "all four drivers shown again")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 ListBar: Open now with only a busy driver shows 1 busy driver hidden and toggles back", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.listButtons = true -- (2.8.1) the Sort and Open now chips are off by default: Settings, Riding turns them on
	injectBeacon(w, "Busy Solo", { price = 5000, state = "busy", queue = 1 })

	local s = openRiderHome(ctx)
	local freeBtn = s.listBar and s.listBar.free
	assertTopmost(c, freeBtn, "Open now chip")
	c:clickOn(freeBtn)
	w:advance(0.6)
	ok(hasText(c, "1 busy driver hidden \194\183 Show"), "singular hidden count shown")
	ok(not hasText(c, "No drivers online"), "empty state does not claim nobody is online")

	local showBtn = s.listFoot and s.listFoot.show
	assertTopmost(c, showBtn, "1 busy driver hidden · Show button")
	c:clickOn(showBtn)
	w:advance(0.6)
	eq(rowOrder(W), "busy solo", "busy driver restored on Show click")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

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

---------------------------------------------------------------------------
-- 2. UI/Rider/HeardRows.lua + UI/Secure.lua: Heard in chat Whisper button
---------------------------------------------------------------------------

test("probes2 b20 HeardRows: Whisper button clicks through WuberHeardButton, sends whisper, updates row, and blocks in combat", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	w:addBot("Cal Seller", { class = "WARLOCK" })
	w:addBot("Bea Seller", { class = "WARLOCK" })
	W.db.heardSellers = true

	local s = openRiderHome(ctx)
	w:chatFrom("Cal Seller", "WTS summons to Undercity 2g", "CHANNEL", "Trade")
	w:advance(0.2)
	w:chatFrom("Bea Seller", "WTS summons to Stratholme", "CHANNEL", "Trade")
	w:advance(2.5)

	ok(hasText(c, "Heard in chat"), "Heard in chat heading is visible")
	ok(hasText(c, "Not Wuber drivers. Wuber only read what they wrote in public chat and can't check it."), "non-driver warning is visible")
	ok(hasText(c, "Cal Seller") and hasText(c, "Bea Seller"), "both sellers listed")

	-- Most recently heard seller (Bea Seller) is row 1; Cal Seller is row 2
	local row1 = s.heardPool and s.heardPool[1]
	local row2 = s.heardPool and s.heardPool[2]
	ok(row1 and row1.button and row2 and row2.button, "both heard rows have Whisper buttons")
	c:scrollIntoView(row1.button)
	w:advance(1.2)
	W.UI.SyncSecure()

	local heardOverlay = c.env.WuberHeardButton
	ok(heardOverlay ~= nil and isVisible(heardOverlay), "WuberHeardButton secure overlay is placed over Whisper")
	assertTopmost(c, row1.button, "Heard row 1 Whisper button", heardOverlay)

	local whispers0 = #w.whispers
	c:clickOn(row1.button)
	w:advance(0.8)
	eq(#w.whispers - whispers0, 1, "clicking Whisper sent exactly 1 whisper")
	eq(w.whispers[#w.whispers].to, "Bea Seller", "whisper sent to newest seller Bea Seller")
	eq(w.whispers[#w.whispers].text, "WTB summon to Stratholme", "no-price seller gets plain WTB line")
	ok(hasText(c, "Whispered. Watch your chat for the answer."), "row updated to Whispered confirmation")
	eq(row1.button.inactive, true, "row 1 Whisper button greyed out after click")
	eq(heardOverlay:GetAttribute("macrotext") or "", "", "WuberHeardButton macrotext cleared after click")

	-- In combat, clicking the second unwhispered row sends nothing and warns
	c:scrollIntoView(row2.button)
	w:advance(0.8)
	w:enterCombat(c)
	w:advance(0.4)
	local whispers1 = #w.whispers
	pcall(function() c:clickOn(row2.button) end)
	w:advance(0.5)
	eq(#w.whispers, whispers1, "no whisper sent in combat")
	ok(hasText(c, "Not in combat."), "combat click shows Not in combat toast")
	w:leaveCombat(c)
	w:advance(0.6)

	-- Out of combat again, scroll row 2 (Cal Seller) fully inside s.clip so WuberHeardButton sits on top of it
	c:wheelOn(s.clip, -4)
	w:advance(1.5)
	W.UI.SyncSecure()
	local taker2 = assertTopmost(c, row2.button, "Heard row 2 Whisper button", heardOverlay)
	eq(taker2, heardOverlay, "WuberHeardButton is topmost over row 2 Whisper button")
	c:clickOn(row2.button)
	w:advance(0.8)
	eq(#w.whispers, whispers1 + 1, "clicking row 2 Whisper out of combat sent 1 whisper")
	eq(w.whispers[#w.whispers].to, "Cal Seller", "whisper sent to Cal Seller")
	eq(w.whispers[#w.whispers].text, "WTB summon to Undercity for 2g", "priced seller gets WTB with price")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 3. UI/Driver/Mini.lua: WuberDriveMini Main window pill and crew-short Open pill
---------------------------------------------------------------------------

test("probes2 b20 Mini: Main window pill opens Drive tab, and refuses in combat or cinematic", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Char().wizard = true
	W.Char().welcomed = true
	W.Drive.Button.KeepClosed(true)
	W.Drive.SetOpen(true)
	if W.UI.IsShown() then W.UI.Toggle(false) end
	w:advance(0.8)
	if W.UI.drive and W.UI.drive.mini then W.UI.drive.mini.dirty = true end
	W.Driver.UpdateMini()
	w:advance(0.4)

	local mini = c.env.WuberDriveMini
	ok(isShown(mini) and isVisible(mini.main), "WuberDriveMini and Main window pill are visible")
	assertTopmost(c, mini.main, "WuberDriveMini Main window pill")

	-- In combat: refuses to open window and toasts Not in combat.
	w:enterCombat(c)
	w:advance(0.2)
	c:clickOn(mini.main)
	w:advance(0.4)
	eq(W.UI.IsShown(), false, "window stays closed when Main window clicked in combat")
	ok(hasText(c, "Not in combat."), "combat toast shown")
	w:leaveCombat(c)
	w:advance(0.4)

	-- During cinematic: refuses to open window and toasts Not during a cinematic.
	local origMayOpen = W.UI.MayOpen
	W.UI.MayOpen = function(which)
		if which == "mini" then return false, "cinematic" end
		return origMayOpen(which)
	end
	c:clickOn(mini.main)
	w:advance(0.4)
	W.UI.MayOpen = origMayOpen
	eq(W.UI.IsShown(), false, "window stays closed during cinematic")
	ok(hasText(c, "Not during a cinematic."), "cinematic toast shown")

	-- Normal out-of-combat click: opens full Wuber window on Drive tab
	c:clickOn(mini.main)
	w:advance(1.2)
	W.UI.SyncSecure()
	W.Driver.UpdateMini()
	eq(W.UI.IsShown(), true, "clicking Main window opened Wuber window")
	eq(W.UI.state.tab, "Drive", "Main window opened Drive tab")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Mini: the grip left of Main window moves the big button when dragged, and its first-time tip goes", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Char().wizard = true
	W.Char().welcomed = true
	W.Drive.Button.KeepClosed(true)
	W.Drive.SetOpen(true)
	if W.UI.IsShown() then W.UI.Toggle(false) end
	w:advance(0.8)
	if W.UI.drive and W.UI.drive.mini then W.UI.drive.mini.dirty = true end
	W.Driver.UpdateMini()
	w:advance(0.4)
	-- (as tests/youdecide/you_decide_test.lua puts the console on screen: floating, the big button shown)
	W.Drive.Button.Floating = function() return true end -- stub: the real Floating() is true while the big button is shown and not docked in the Drive tab; the walk's world has it docked
	H.state[W.Drive.button].shown = true
	W.Drive.button:Show()
	if W.UI.drive and W.UI.drive.mini then W.UI.drive.mini.dirty = true end
	W.Driver.UpdateMini()
	w:advance(1)
	local mini = c.env.WuberDriveMini
	ok(isShown(mini) and isVisible(mini.grip), "the console and its grip are visible")
	assertTopmost(c, mini.grip, "WuberDriveMini grip")
	local before = H.rect(W.Drive.button)
	c:drag(mini.grip, 60, -40)
	w:advance(1)
	local after = H.rect(W.Drive.button)
	ok(after.l - before.l > 20 and before.b - after.b > 10, "the big button moved right and down with the drag (" .. (after.l - before.l) .. ", " .. (after.b - before.b) .. ")")
	eq(W.db.dragTipSeen, true, "the first-time tip is marked seen")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Mini: closed mini console Open pill is greyed when crew is short and toasts why", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	c.crewRule = true
	W.Char().wizard = true
	W.Char().welcomed = true
	W.Char().crew = {
		{ name = "Ana Helper", key = "ana helper", role = "helper", app = false },
		{ name = "Bea Helper", key = "bea helper", role = "helper", app = false },
	}
	if W.UI.IsShown() then W.UI.Toggle(false) end
	W.Drive.Button.Floating = function() return true end
	W.Drive.Button.KeepClosed(true)
	w:advance(0.8)
	W.Drive.button = W.Drive.button or c.env.WuberDriveButton
	if W.UI.drive and W.UI.drive.mini then W.UI.drive.mini.dirty = true end
	W.Driver.UpdateMini()
	w:advance(0.4)

	local mini = c.env.WuberDriveMini
	ok(isShown(mini) and isVisible(mini.close), "closed WuberDriveMini Open pill is visible")
	eq(mini.close.label:GetText(), "Open", "pill label says Open while closed")
	eq(mini.close.inactive, true, "Open pill is greyed while crew is short")
	assertTopmost(c, mini.close, "WuberDriveMini Open pill")

	c:clickOn(mini.close)
	w:advance(0.4)
	eq(W.Drive.IsOpen(), false, "driver stays closed when crew is short")
	ok(hasText(c, "2 others in your group"), "clicking greyed Open pill shows crew-needed message")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 4. UI/Driver/Build.lua + Draw.lua: crew-short Open & Advertise, plus owing card Block & Dismiss
---------------------------------------------------------------------------

local function openDriveConsole(ctx)
	local W = ctx.W
	W.Char().wizard = true
	W.Char().welcomed = true
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Drive")
	W.UI.ShowDrive("console")
	ctx.w:advance(0.6)
	if W.Driver and W.Driver.RefreshNow then W.Driver.RefreshNow() end
	return W.Driver.ui.console
end

test("probes2 b20 Driver Build: Open and Advertise pills grey out and toast when crew is incomplete", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	c.crewRule = true
	W.Char().crew = {
		{ name = "Ana Helper", key = "ana helper", role = "helper", app = false },
		{ name = "Bea Helper", key = "bea helper", role = "helper", app = false },
	}
	w:addBot("Ana Helper", { spot = "Undercity", class = "MAGE" })
	w:addBot("Bea Helper", { spot = "Undercity", class = "PRIEST" })
	w:joinChannel(c, "Trade - City")
	w:advance(0.5)

	-- Solo Warlock (closed, crew short): Open is greyed, uncovered by WuberGoButton, and toasts why
	local v = openDriveConsole(ctx)
	eq(W.Drive.IsOpen(), false, "starts closed")
	eq(v.open.inactive, true, "Open pill is greyed when crew is short")
	assertTopmost(c, v.open, "Drive console crew-short Open pill")
	c:clickOn(v.open)
	w:advance(0.4)
	eq(W.Drive.IsOpen(), false, "stays closed after clicking greyed Open")
	ok(hasText(c, "2 others in your group"), "clicking greyed Open toasts crew requirement")

	-- Group both helpers, open console, then have one helper leave -> auto-paused for crew, Advertise is greyed (#371)
	w:group({ "Anita Lift", "Ana Helper", "Bea Helper" })
	w:advance(1.5)
	W.Driver.RefreshNow()
	w:advance(0.3)
	eq(v.open.inactive, false, "Open pill is active once 2 helpers are in group")
	ok(W.Drive.SetOpen(true), "driver opens once crew is complete")
	w:advance(0.8)
	W.Driver.RefreshNow()

	w:leave("Bea Helper")
	w:advance(1.5)
	eq(W.Drive.AutoPauseReason(), "crew", "leaving crew member triggers auto-pause for crew")
	eq(v.advert.inactive, true, "Advertise pill is greyed while paused for incomplete crew")
	eq(W.Driver.AdvertTarget("advert"), nil, "no secure advert button covers greyed Advertise pill")
	assertTopmost(c, v.advert, "Drive console crew-paused Advertise pill")

	local posts0 = #(w.chatPosts or {})
	c:clickOn(v.advert)
	w:advance(0.4)
	eq(#(w.chatPosts or {}), posts0, "no public advert posted while crew is incomplete")
	ok(hasText(c, "No adverts while your crew is not complete."), "clicking greyed Advertise toasts crew reason")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Driver Draw: Left after the summon owing card Block and Dismiss buttons", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local unpaid = {
		{ key = "bob rider", name = "Bob Rider", due = 5000 },
		{ key = "cal rider", name = "Cal Rider", due = 7500 },
	}
	local blockedKey, dismissedKey
	W.Drive.LeftUnpaidList = function() return unpaid end
	W.Drive.BlockLeftUnpaid = function(key)
		blockedKey = key
		for i = #unpaid, 1, -1 do
			if unpaid[i].key == key then table.remove(unpaid, i) end
		end
	end
	W.Drive.DismissLeftUnpaid = function(key)
		dismissedKey = key
		for i = #unpaid, 1, -1 do
			if unpaid[i].key == key then table.remove(unpaid, i) end
		end
	end

	local v = openDriveConsole(ctx)
	ok(v.owing and isVisible(v.owing), "Left after the summon owing card is visible")
	ok(hasText(c, "Left after the summon"), "owing card heading shown")
	ok(hasText(c, "left after the summon, unpaid"), "owing row subtitle shown")

	local row1 = v.owing.rows[1]
	assertTopmost(c, row1.block, "Owing card Block button")
	c:clickOn(row1.block)
	w:advance(0.4)
	eq(blockedKey, "bob rider", "clicking Block called BlockLeftUnpaid for bob rider")
	ok(not hasText(c, "Bob"), "Bob Rider removed from owing card")

	local rowAfter = v.owing.rows[1]
	assertTopmost(c, rowAfter.dismiss, "Owing card Dismiss button")
	c:clickOn(rowAfter.dismiss)
	w:advance(0.4)
	eq(dismissedKey, "cal rider", "clicking Dismiss called DismissLeftUnpaid for cal rider")
	ok(not isShown(v.owing), "owing card hid once all owing rows handled")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 5. UI/Settings/Find.lua: search result buttons for post-2.4.5 settings & settings_search_pay
---------------------------------------------------------------------------

test("probes2 b20 Settings Find: search results for post-2.4.5 settings open target sections on click", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.SetAdvanced(true)
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.OpenSettings()
	w:advance(0.5)

	local Panel = W.Mod("UI.Settings.Panel")
	local st = W.UI.settings
	local f = st.find

	local cases = {
		{ query = "smaller payment", label = "Count a smaller payment as paid", sec = "driving" },
		{ query = "What riders see about you", label = "What riders see about you", sec = "driving" },
		{ query = "Lowest price I accept", label = "Lowest price I accept", sec = "driving" },
		{ query = "Guild rides on the house", label = "Guild rides on the house", sec = "driving" }, -- (2.8.2)
		{ query = "Regulars: rides needed", label = "Regulars: rides needed", sec = "driving" },
		{ query = "What would this line do", label = "What would this line do?", sec = "driving" },
		{ query = "Show sellers heard", label = "Show sellers heard in chat", sec = "riding" },
		{ query = "Show the Clickers board", label = "Show the Clickers board", sec = "riding" },
		{ query = "Show drivers' notes", label = "Show drivers' notes", sec = "riding" },
	}

	for _, tc in ipairs(cases) do
		Panel.search(tc.query)
		w:advance(0.3)
		local hitBtn
		for _, item in ipairs(f.items or {}) do
			if isVisible(item) and item.m and item.m.label == tc.label then
				hitBtn = item
				break
			end
		end
		ok(hitBtn ~= nil, "search '" .. tc.query .. "' showed result button '" .. tc.label .. "'")
		assertTopmost(c, hitBtn, "Settings search result " .. tc.label)
		c:clickOn(hitBtn)
		w:advance(0.4)
		eq(st.view, "section", "clicking '" .. tc.label .. "' opened section view")
		eq(st.sec, tc.sec, "clicking '" .. tc.label .. "' opened section " .. tc.sec)
		Panel.back()
		w:advance(0.3)
	end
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
