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

-- (2.7.0 places) the Skip / Gift ride tips and toasts, the gift and crew toasts a rider gets, a row being summoned by
-- someone else, and the Stowaways card's driver line
test("hide names: on, the Skip and Gift ride tips, their toast and a 'summoning' row never draw a name", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	local busy = rider(EVE)
	busy.state, busy.caster = "summoning", "zebulon quillon"
	local cs = { rider(DAN), busy }
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	DR.IsOpen = function() return true end
	DR.WhoIs = function() return "Zebulon Quillon" end
	W.db.streamHide = true
	T.openDrive(a)
	if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("console") end
	w:advance(2)
	W.Driver.RefreshNow()
	w:advance(1)
	local text = all(a)
	eq(leaks(text), "", "the console leaks: " .. text)
	local function tipWords()
		local out = { W.Driver.PillTipTitle() }
		for _, l in ipairs(W.Driver.PillTip()) do out[#out + 1] = l[1] end
		return plain(table.concat(out, " | "))
	end
	-- (with both there the button shows their names)
	cs[1].wantsPrice = true
	W.Driver.ShowNames("skip", "page")
	cs[1].wantsPrice = nil
	local names = {}
	for _, r in ipairs(a.env.WuberNames.rows) do if r:IsVisible() then names[#names + 1] = plain(r.label:GetText() .. " " .. r.sub:GetText()) end end
	eq(#names, 2, "both are on the list of names")
	eq(leaks(table.concat(names, " | ")), "", "the list of names leaks: " .. table.concat(names, " | "))
	a.env.WuberNames:Hide()
	local dan = cs[1]
	cs[1], cs[2] = dan, nil
	DR.SkipTarget = function() return dan end
	eq(W.Driver.PillKind(), "skip", "a waiting rider is skipped")
	local skip = tipWords()
	eq(leaks(skip), "", "the Skip tip leaks: " .. skip)
	ok(skip:find("Rider ", 1, true), "the Skip tip names them by number: " .. skip)
	cs[1], DR.customers[busy.key] = busy, busy -- (on the engine's list again: a gift is for somebody who is)
	DR.SkipTarget = function() return busy end
	eq(W.Driver.PillKind(), "gift", "a ride under way is gifted")
	local gift = tipWords()
	eq(leaks(gift), "", "the Gift tip leaks: " .. gift)
	ok(gift:find("Rider ", 1, true), "the Gift tip names them by number: " .. gift)
	local said = {}
	W.UI.Toast = function(msg) said[#said + 1] = plain(msg) end
	DR.GiftRide = function() return true end
	W.Driver.PillClick()
	ok(said[1], "the gift toast was said")
	eq(leaks(table.concat(said, " | ")), "", "the gift toast leaks: " .. table.concat(said, " | "))
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("hide names: on, the rider's gifted-ride toasts and the Stowaways card draw Driver numbers, never the names", function()
	local w, r, W = riderWorld()
	W.db.streamHide = true
	local said = {}
	local toast = W.UI.Toast
	W.UI.Toast = function(msg) said[#said + 1] = plain(msg) end
	W.Fire("GIFTED", { id = "g1", driver = "Zebulon Quillon", gifted = true, guildRide = true })
	W.Fire("GIFT_NOPAY", { id = "g2", driver = "Zebulon Quillon" })
	W.UI.Toast = toast
	eq(#said, 2, "both toasts were said")
	said[3] = plain(W.Mod("UI.Gift").Data({ id = "g3", driver = "Zebulon Quillon" }).who) -- (3.0.0) the gift's own moment
	ok(said[3]:find("Driver ", 1, true), "and there too: " .. said[3])
	local words = table.concat(said, " | ")
	eq(leaks(words), "", "the gift toasts leak: " .. words)
	ok(words:find("Driver ", 1, true), "the driver is numbered: " .. words)
	local S = W.Stow
	-- stub: today's timetable is this one spot, at the listed drivers' destination, so the card does not depend on the clock
	S.Spots = function(day, side)
		return { day = day, side = side, slots = { { id = "c1", creature = "s2", rarity = "common", place = "Undercity",
			kind = "city", from = day * 86400, to = (day + 1) * 86400 } } }
	end
	-- stub: not picked up yet (the real answer reads the saved list)
	S.Got = function() return false end
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("stow")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	w:advance(3)
	-- the driver of a spot is named in its row's tooltip
	local tips = {}
	for _, f in ipairs(r.widgets) do
		local tip = f.wuberTip
		if tip and f.IsVisible and f:IsVisible() then
			local text = tip.text
			if type(text) == "function" then text = text(f) end
			tips[#tips + 1] = plain(tostring(text))
		end
	end
	local card = all(r) .. " | " .. table.concat(tips, " | ")
	eq(leaks(card), "", "the Stowaways card leaks: " .. card)
	ok(card:find("Driver ", 1, true), "the card's driver line is numbered: " .. card)
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

-- (2.7.2) Eats buyer status text, FirstFareCard via DRIVE_PAID, Bell W.Print lines, and Wrapped Favourite driver slide/summary
test("hide names: on, Eats.StatusText, FirstFareCard, Bell prints, and Wrapped slides never draw a name", function()
	local w, r, W = riderWorld()
	W.db.streamHide = true

	-- 1) Eats.StatusText
	local st = plain(W.Eats.StatusText({ mageName = "Zebulon Quillon", state = "waiting" }))
	eq(leaks(st), "", "Eats.StatusText leaks: " .. st)
	ok(st:find("Mage ", 1, true), "Eats.StatusText numbers the mage: " .. st)

	-- 2) Wrapped Slides (Favourite driver slide + summary slide)
	local slides = W.Mod("UI.Rider.Wrapped").Slides({ rides = 5, places = 2, saved = 300, topDriver = "Zebulon", topDriverN = 3 })
	local wrappedOut = {}
	for _, sl in ipairs(slides) do
		if sl.big then wrappedOut[#wrappedOut + 1] = plain(sl.big) end
		for _, ln in ipairs(sl.lines or {}) do wrappedOut[#wrappedOut + 1] = plain(ln) end
	end
	local wrappedText = table.concat(wrappedOut, " | ")
	eq(leaks(wrappedText), "", "Wrapped slides leak: " .. wrappedText)
	ok(wrappedText:find("Driver ", 1, true), "Wrapped slides number the top driver: " .. wrappedText)
	T.clean(w)

	-- 3) FirstFareCard via DRIVE_PAID: keeps raw who so numbering matches W.ShowName("Ferris Wrenlow", "rider", "as")
	local w2 = T.newWorld()
	local a = T.driver(w2, T.ANITA, { spot = "Undercity", saved = { Wuber = { coach = false } } })
	w2:advance(45)
	local W2 = a.W
	W2.db.streamHide = true
	local ch = W2.Char()
	if type(ch) == "table" then ch.firstFareSeen = nil; ch.firstFare = nil end
	W2.Drive.RankInfo = function() return { n = 1, rung = 1, title = "Learner", nextAt = 10 } end
	local expected = plain(W2.ShowName("Ferris Wrenlow", "rider", "as"))
	W2.Fire("DRIVE_PAID", "Ferris Wrenlow", 5000, 0, nil, true, "t")
	w2:advance(1)
	local cardText = all(a)
	eq(ch.firstFare and ch.firstFare.who, "Ferris Wrenlow", "DRIVE_PAID stores raw who")
	eq(leaks(cardText), "", "FirstFareCard leaks: " .. cardText)
	ok(cardText:find(expected, 1, true), "FirstFareCard keeps consistent rider numbering (" .. expected .. "): " .. cardText)

	-- 4) Bell W.Print lines (offline alert char + team learned)
	local printed = {}
	local origPrint = W2.Print
	W2.Print = function(msg) printed[#printed + 1] = plain(msg) end
	W2.Drive.BellSet("Zebulon Quillon")
	w2:advance(1)
	a:fire("CHAT_MSG_SYSTEM", "No player named 'Zebulon Quillon' is currently playing.")
	w2:advance(1)
	local p1 = table.concat(printed, " | ")
	eq(leaks(p1), "", "Bell offline print leaks: " .. p1)
	ok(p1:find("Driver ", 1, true), "Bell offline print numbers the driver: " .. p1)

	printed = {}
	a:fire("CHAT_MSG_ADDON", "WUBERT", "BH~1~Rides~zebulon quillon,marigold thistle~Zebulon~2.4.4", "WHISPER", "Zebulon Quillon")
	w2:advance(1)
	local p2 = table.concat(printed, " | ")
	eq(leaks(p2), "", "Bell team print leaks: " .. p2)
	ok(p2:find("Driver ", 1, true), "Bell team print numbers the drivers: " .. p2)
	W2.Print = origPrint

	eq(#w2.errors, 0, table.concat(w2.errors, "; "))
	T.clean(w2)
end)
