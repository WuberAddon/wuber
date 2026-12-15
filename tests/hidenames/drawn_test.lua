-- (2.7.1) "Streaming: hide names": with it on, Wuber's own windows never draw another player's name. The rider's Home list and
-- the driver page, and the driver's console with its rows, are opened in the fake game and every drawn text is read.
-- Run: lua5.1 tests/run.lua --files=hidenames/drawn_test
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local NAMES = { "Zebulon", "Quillon", "Marigold", "Thistle", "Ferris", "Wrenlow" }

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function all(c) return plain(table.concat(c:visibleTexts(), " | ")) end
local function leaks(text)
	local out = {}
	for _, n in ipairs(NAMES) do if text:find(n, 1, true) then out[#out + 1] = n end end
	return table.concat(out, ",")
end

local function riderWorld()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768, saved = { Wuber = { coach = false } } })
	w:advance(15)
	local W = r.W
	-- stub: the real W.TravelSaved reads the flight paths the character knows; the fake game has none, and the page only needs a number
	W.TravelSaved = function() return 540 end
	-- stub: the real W.FlightCost prices a flight path; the fake game has none, and the page only needs a number
	W.FlightCost = function() return 2300, 1 end
	W.drivers = W.drivers or {}
	for i, nm in ipairs({ "Zebulon Quillon", "Marigold Thistle" }) do
		local k = W.Key(nm)
		W.drivers[k] = { name = nm, key = k, dest = "Undercity", price = 5000 + i, state = "open", team = 3,
			service = i == 1 and nm or (nm:match("^%S+") .. "'s Rides"), heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	end
	return w, r, W
end

test("hide names: the Settings row is there, off to begin with, and clicking it turns it on", function()
	local w, r, W = riderWorld()
	W.db.coach = true
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.OpenSettings("window")
	w:advance(1)
	local st = W.UI.settings
	local ctl = st.controls.streamHide
	ok(ctl, "the row is on the window page")
	eq(W.db.streamHide, false, "off to begin with")
	ok(r:scrollIntoView(ctl), "the switch scrolls into view")
	r:clickOn(ctl)
	w:advance(1)
	eq(W.db.streamHide, true, "on after the click")
	ok(all(r):find("Streaming: hide names", 1, true), "its words are drawn")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("hide names: on, the rider's Home list and the driver page draw Rider and Driver numbers, never the names", function()
	local w, r, W = riderWorld()
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("home")
	w:advance(3)
	W.UI.Refresh(true)
	w:advance(3)
	local before = all(r)
	local nd = 0 for _ in pairs(W.drivers) do nd = nd + 1 end
	ok(before:find("Zebulon", 1, true) or before:find("Marigold", 1, true), "off: the names are drawn (drivers " .. nd .. ", sorted " .. #W.DriversSorted() .. ", view " .. #W.UI.Drivers() .. ", key " .. W.Key("Zebulon Quillon") .. ") " .. before)
	W.db.streamHide = true
	W.UI.Refresh(true)
	w:advance(3)
	local home = all(r)
	eq(leaks(home), "", "the Home list leaks: " .. home)
	ok(home:find("Driver 1", 1, true) and home:find("Driver 2", 1, true), "the drivers are numbered: " .. home)
	T.openConfirm(r, W.Key("Zebulon Quillon"))
	w:advance(2)
	local confirm = all(r)
	eq(leaks(confirm), "", "the driver page leaks: " .. confirm)
	ok(confirm:find("Driver 1", 1, true), "the same driver keeps its number: " .. confirm)
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

local DAN, EVE = "Ferris Wrenlow", "Marigold Thistle"
local function rider(name)
	return { name = name, key = name:lower(), state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
end

test("hide names: on, the driver's console and its rows draw Rider numbers, never the names", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	local cs = { rider(DAN), rider(EVE) }
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	DR.IsOpen = function() return true end
	W.db.streamHide = true
	T.openDrive(a)
	if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("console") end
	w:advance(2)
	W.Driver.RefreshNow()
	w:advance(1)
	local text = all(a)
	eq(leaks(text), "", "the console leaks: " .. text)
	ok(text:find("Rider 1", 1, true), "the riders are numbered: " .. text)
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)
