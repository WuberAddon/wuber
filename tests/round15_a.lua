-- BRIEF15, agent A: Pioneer badges (FIXROUND-2.3.0 "LATER: 2.3.1" items 1 and 2) on every surface,
-- with the tests' own fake lists (W.PIONEERS ships empty, put back after each test): the queue row,
-- its tooltip and menu header, raid rows; driver cards, Confirm, the map pins' tooltips, the driver's
-- own console header, the rider's own Trips card; the nameplate variant and its tooltip line; the
-- credits in Settings. With the shipped (empty) lists nothing is made or shown; a network field or
-- saved data claiming Pioneer gives nothing; the founder's look wins.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local S = H.state
local ANITA, TESTCHAR, BOB = T.ANITA, T.TESTCHAR, T.BOB

local RIDER_TIP = "Pioneer: one of Wuber's first riders"
local DRIVER_TIP = "Pioneer Driver: one of Wuber's first drivers"
local DAN, EVE, FARRA = "Dan Rider", "Eve Night", "Farra Way"

-- this client's fake lists (EU-PvE, the harness's ruleset); returns the restorer
local function fake(c, riders, drivers)
	local W = c.W
	local shipped = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = riders or {} }, drivers = { ["EU-PvE"] = drivers or {} } }
	return function() W.PIONEERS = shipped end
end

local function shown(f) return f ~= nil and H.visible(f) end

-- a world map / OpenMap pin's tooltip lines (UI.Map.Pins' Tooltip, the pin not placed)
local function pinTip(c, key, creator)
	local Pins = c.W.Mod("UI.Map.Pins")
	local pin = Pins.NewPin(c.env.UIParent)
	pin.key, pin.creator = key, creator
	local gt = c.env.GameTooltip
	S[gt].tipLines = {}
	Pins.Tooltip(pin)
	local out = {}
	for _, l in ipairs(S[gt].tipLines or {}) do out[#out + 1] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l) end
	return table.concat(out, "\n")
end

local function tipOf(c, f)
	local gt = c.env.GameTooltip
	S[gt].tipLines = {}
	local fn = S[f].scripts and S[f].scripts.OnEnter
	ok(fn, "the frame has a tooltip")
	fn(f)
	local out = {}
	for _, l in ipairs(S[gt].tipLines or {}) do out[#out + 1] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l) end
	return table.concat(out, "\n")
end

-- a driver (Bob) with the console open and a stubbed queue (as tests/ui/driver/customers_test.lua)
local function console(queue, before)
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local a = T.driver(w, BOB, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	if before then before(a) end
	DR.Sorted = function() return queue end
	DR.customers = {}
	for _, c in ipairs(queue) do DR.customers[c.key] = c end
	DR.IsOpen = function() return true end
	T.openDrive(a)
	if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("console") end
	w:advance(2)
	W.Driver.RefreshNow()
	w:advance(1)
	return w, a, W
end

local function rider(name, o)
	local c = { name = name, key = name:lower(), state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

local function rowOf(W, name)
	for _, r in ipairs(W.Driver.ui.console.rows or {}) do
		if r.c and r.c.name == name and r:IsShown() then return r end
	end
end

test("r15 a: the shipped Pioneer lists are empty - no badge, line or credit anywhere, nothing made", function()
	local W0 = nil
	local w, a, W = console({ rider(DAN), rider(FARRA) })
	W0 = W
	for rs, names in pairs(W.PIONEERS.riders) do eq(#names, 0, "riders " .. rs) end
	for rs, names in pairs(W.PIONEERS.drivers) do eq(#names, 0, "drivers " .. rs) end
	for _, r in ipairs(W.Driver.ui.console.rows or {}) do eq(r.pioneer, nil, "no badge made on a row") end
	eq(W.Driver.ui.console.status.pioneer, nil, "no badge in the console header")
	ok(not W.Driver.RowTip(rider(DAN)):find("Pioneer", 1, true), "no line in the row tip")
	ok(not W.Driver.RaidTip({ name = DAN, state = "asked" }):find("Pioneer", 1, true), "nor the raid tip")
	ok(not table.concat(a:visibleTexts(), " "):find("Pioneer", 1, true), "no Pioneer text on screen")
	T.clean(w)
	-- a rider: cards, Trips, Settings
	local w2 = T.newWorld()
	local d = T.driver(w2, BOB, { netOnly = true })
	local r = T.rider(w2)
	T.settle(w2)
	T.goOnline(d)
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w2:advance(3)
	local card = r.W.UI.state.cards["bob stone"]
	ok(card, "Bob's card")
	eq(card.pioneer, nil, "no badge on the card")
	r.W.UI.Show("trips")
	w2:advance(2)
	eq(r.W.UI.trips.level.pioneer, nil, "no badge on Trips")
	r.W.UI.OpenSettings("window")
	w2:advance(1)
	eq(r.W.UI.settings.credits, nil, "no credits made")
	ok(not table.concat(r:visibleTexts(), " "):find("Thanks to our first", 1, true), "no credits shown")
	ok(not table.concat(r:visibleTexts(), " "):find("Pioneer", 1, true), "no Pioneer text on screen")
	eq(r.W.Theme.PioneerLook(BOB), nil)
	T.clean(w2)
end)

test("r15 a: driver side - a Pioneer rider's queue row has the badge, its tooltip and menu header say so; raid rows too; a founder gets none", function()
	local dan, eve, farra = rider(DAN), rider(EVE), rider(FARRA)
	local restore
	local w, a, W = console({ dan, eve, farra }, function(c) restore = fake(c, { DAN, FARRA }) end)
	local D = W.Driver
	local rd, re, rf = rowOf(W, DAN), rowOf(W, EVE), rowOf(W, FARRA)
	ok(rd and re and rf, "three rows")
	ok(shown(rd.pioneer), "Dan's row: the badge")
	eq(rd.pioneer.kind, "rider", "the rider look")
	eq(rd.pioneer.tipText, RIDER_TIP, "its tooltip")
	ok(not (re.pioneer and re.pioneer:IsShown()), "Eve: none")
	ok(not (rf.pioneer and rf.pioneer:IsShown()), "Farra (a founder) on the list: the founder look wins, no badge")
	ok(not S[rd.pioneer].mouse, "the badge takes no clicks from the row")
	ok(D.RowTip(dan):find(RIDER_TIP, 1, true), "the row tip: " .. D.RowTip(dan))
	ok(tipOf(a, rd):find(RIDER_TIP, 1, true), "hovering the row")
	ok(not D.RowTip(eve):find("Pioneer", 1, true), "not in Eve's")
	ok(not D.RowTip(farra):find("Pioneer", 1, true), "not in a founder's")
	-- the menu's header
	ok(D.OpenMenu(dan), "menu")
	w:advance(1)
	local sh = D.ui.sheets.menu
	ok(sh.frame.sub:GetText():find("^Pioneer"), "the menu header: " .. tostring(sh.frame.sub:GetText()))
	D.OpenMenu(eve)
	w:advance(1)
	ok(not tostring(sh.frame.sub:GetText()):find("Pioneer", 1, true), "Eve's header: " .. tostring(sh.frame.sub:GetText()))
	-- a raid row and its tip
	local r = D.Row(a.env.UIParent, 320)
	D.PaintRaidRow(r, { name = DAN, state = "asked", asked = 0 })
	ok(shown(r.pioneer), "the raid row's badge")
	ok(D.RaidTip({ name = DAN, state = "asked" }):find(RIDER_TIP, 1, true), "the raid tip")
	D.PaintRaidRow(r, { name = EVE, state = "asked", asked = 0 })
	ok(not r.pioneer:IsShown(), "repainted for Eve: hidden")
	restore()
	D.PaintRow(rd, dan)
	ok(not rd.pioneer:IsShown(), "the lists back to empty: hidden")
	T.clean(w)
end)

-- a rider (Wuber) with Bob driving (Net-only), the app open on Home; lists set before the window opens
local function riderWorld(riders, drivers, spot)
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, BOB, { netOnly = true })
	local r = T.rider(w, TESTCHAR, { spot = spot })
	local restore = fake(r, riders, drivers)
	T.settle(w)
	T.goOnline(d)
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, restore
end

test("r15 a: rider side - a Pioneer Driver's card, Confirm and the panel pin's tooltip; the rider's own Trips card", function()
	local w, r, restore = riderWorld({ TESTCHAR }, { BOB }, "Crossroads") -- (on Bob's map: his pin on the panel)
	local UI = r.W.UI
	local card = UI.state.cards["bob stone"]
	-- (design 2) no emblem after the name: the Pioneer line is in the row's tooltip
	ok(card and not (card.pioneer and card.pioneer:IsShown()), "no Pioneer emblem on the row")
	ok(tipOf(r, card):find(DRIVER_TIP, 1, true), "the card's tooltip: " .. tipOf(r, card))
	-- Confirm
	UI.Show("confirm", "bob stone")
	w:advance(2)
	local s = UI.state.screens.confirm
	local cc = s and s.card
	ok(cc and shown(cc.pioneer), "Confirm: the badge by the avatar")
	ok(tipOf(r, cc.pioneer):find(DRIVER_TIP, 1, true), "Confirm: its tooltip")
	-- the app's map pins (Home / Confirm map panel)
	local hit
	-- (3.0.0: Confirm's map is in the wide window's side pane only: a panel of the same kind here)
	local panel = r.W.Mod("UI.Rider.HomeMap").buildMapPanel(s.frame, 300, 200)
	r.W.Mod("UI.Rider.HomeMap").updateMap(panel, UI.Drivers()) -- (folded, Confirm's panel draws only when shown)
	for _, p in ipairs(panel.pins) do if p.key == "bob stone" then hit = p end end
	ok(hit, "Bob's pin on a map panel")
	ok(tipOf(r, hit):find(DRIVER_TIP, 1, true), "the panel pin's tooltip")
	-- the world map / OpenMap pin's card is small (3.0.0): no line for it
	local pt = pinTip(r, "bob stone")
	ok(#pt > 0 and not pt:find("Pioneer", 1, true), "the world map pin's card: " .. pt)
	-- Trips: my own card
	UI.Show("trips")
	w:advance(2)
	local lv = UI.trips.level
	ok(shown(lv.pioneer), "Trips: my Pioneer badge")
	eq(lv.pioneer.kind, "rider")
	ok(tipOf(r, lv.pioneer):find(RIDER_TIP, 1, true), "its tooltip")
	restore()
	T.clean(w)
end)
