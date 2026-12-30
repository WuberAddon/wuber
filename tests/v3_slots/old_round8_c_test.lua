-- Cases taken out of tests/round8_c.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local Fit = dofile(T.dir .. "/lib/fit.lua")
local newWorld, clean = Fit.freshWorld, T.clean

local MIA = "Mia Runner"
local function texts(c) return list(c:visibleTexts(), " | ") end
local function has(c, pattern, plain) return #c:findText(pattern, false, plain) > 0 end
local function R(f) return H.rect(f) end
local function inside(a, b, slack)
	slack = slack or 0.5
	return a.l >= b.l - slack and a.l + a.w <= b.l + b.w + slack and a.b >= b.b - slack and a.b + a.h <= b.b + b.h + slack
end
local function apart(a, b)
	return a.l + a.w <= b.l + 0.5 or b.l + b.w <= a.l + 0.5 or a.b + a.h <= b.b + 0.5 or b.b + b.h <= a.b + 0.5
end

-- media other agents add (G: shield.tga, fx/runes_gold.tga): until they land in this branch, a
-- missing one is forgiven here (only these two names)
local function forgiveArt(w)
	for path in pairs(w.missingFiles) do
		if path:match("shield$") or path:match("runes_gold$") then w.missingFiles[path] = nil end
	end
end

local function riderWorld()
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local t0 = r.env.GetTime()
	r.W.drivers = r.W.drivers or {}
	r.W.drivers["mia runner"] = { name = MIA, key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = t0, queue = 0, ver = "2.3.0" }
	w:addBot(MIA) -- (she answers: a whisper to nobody would take her off the list)
	r.W.FlightCost = function() return 2300, 1 end
	r.W.TravelSaved = function() return 540 end
	-- the folded layouts (the Fold would open every page on this screen by itself)
	r.W.db.fold = { v = 1, pages = {}, narrow = true }
	return w, r
end

local function withRide(w, r, state, extra)
	local ride = { id = "r8", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = state,
		at = r.env.GetTime(), payee = MIA, payto = "Mia", service = "Mia's Rides" }
	for k, v in pairs(extra or {}) do ride[k] = v end
	r.W.ride = ride
	r.W.Fire("RIDE")
end

local function show(w, r, screen, key)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.Show(screen, key)
	w:advance(1.5)
	return r.W.UI.state.screens[screen]
end

---------------------------------------------------------------------------
-- Found
---------------------------------------------------------------------------

test("r8 c: found - the live tracker per phase", function()
	local w, r = riderWorld()
	withRide(w, r, "ingroup", { ritual = { phase = "t", tapped = 0, need = 2, caster = "Anita Lift" } })
	local s = show(w, r, "found")
	local rv = r.W.UI.Ride()
	-- (3.0.0) the line under the title says it, and the clickers have a row: words, count and one dot each at the portal
	eq(s.sub.wuberText, "Anita is getting ready", "t")
	ok(H.visible(s.taps), "the clickers' row: " .. texts(r))
	local phases = {
		{ "c", 0, "Portal opening", "0 of 2 have clicked" }, { "h", 1, "Portal opening", "1 of 2 have clicked" }, { "h", 2, "Portal opening", "2 of 2 have clicked" },
		{ "f", 0, "You're in the group" }, { "s", 2, "Your summon is under way", "2 of 2 have clicked" },
	}
	for _, p in ipairs(phases) do
		r.W.ride.ritual = { phase = p[1], tapped = p[2], need = 2, caster = "Anita Lift" }
		r.W.UI.Refresh(true)
		w:advance(1)
		eq((s.title.wuberText:gsub("\n", " ")), p[3], "phase " .. p[1])
		eq(H.visible(s.taps) and s.taps.count.wuberText or nil, p[4], "phase " .. p[1] .. " " .. p[2] .. ": how many clicked")
	end
	eq(s.sub.wuberText, "Summon sent - accept it!", "s")
	-- queued: the place in line
	r.W.ride.state, r.W.ride.position = "accepted", 2
	r.W.ride.ritual = { phase = "q", need = 2 }
	r.W.UI.Refresh(true)
	w:advance(1)
	eq(s.queueText.wuberText, "You're 2nd in line", "q")
	ok(H.visible(s.queue) and not H.visible(s.taps), "the queue line, and no clickers yet")
	eq(r.W.UI.RitualText(rv) ~= nil, true, "UI.RitualText")
	clean(w)
end)

test("r8 c: found and done - the arrival share once per ride, grouped only; its text", function()
	local w, r = riderWorld()
	withRide(w, r, "arrived", { saved = 540 })
	local s = show(w, r, "found")
	ok(not H.visible(s.share), "not grouped: no share")
	r.W.InGroup = function() return true end
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(H.visible(s.share), "grouped: Share")
	-- (round 9, C7) the tier chip stays hidden while Share shows (3.0.0: it is not on the pay page at all)
	r.W.Tier = function() return 2 end
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(s.tier) and H.visible(s.share), "the tier chip steps aside for Share")
	eq(s.shareLine, "Summoned to Undercity by Mia with Wuber - about 9 min saved.", "the line")
	r.W.ride.savedHow = "own"
	eq(r.W.UI.FlexText(r.W.UI.Ride()), "Summoned to Undercity by Mia with Wuber - 9 min saved.", "measured: no about")
	-- (round 9, C1) an hour or more ("1 h 5 min") still gives a line; Goldshire is a place, not "gold"
	r.W.ride.saved = 3900
	eq(r.W.UI.FlexText(r.W.UI.Ride()), "Summoned to Undercity by Mia with Wuber - 1 h 5 min saved.", "an hour: still a line")
	r.W.ride.dest = "Goldshire"
	eq(r.W.UI.FlexText(r.W.UI.Ride()), "Summoned to Goldshire by Mia with Wuber - 1 h 5 min saved.", "Goldshire passes")
	r.W.ride.dest = "Undercity"
	r.W.ride.saved = 540
	r.W.ride.saved = nil
	eq(r.W.UI.FlexText(r.W.UI.Ride()), "Summoned to Undercity by Mia with Wuber.", "no time known: no time")
	ok(#s.shareLine <= 240 and not s.shareLine:lower():find("gold") and not s.shareLine:find("%d+[gs]%f[%s%p]"), "no price, no gold")
	-- once per ride
	r.W.UI.state.flexShared = { r8 = true }
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(s.share), "shared: gone")
	-- Done
	r.W.UI.state.flexShared = nil
	r.W.ride.state = "done"
	r.W.ride.saved = 540
	r.W.Fire("RIDE")
	w:advance(1)
	local d = show(w, r, "done")
	ok(H.visible(d.share) and d.shareLine ~= nil, "Done's share: " .. texts(r))
	ok(apart(R(d.share), R(d.done)) and apart(R(d.share), R(d.savedPill)), "clear of Done and the pills")
	clean(w)
end)

-- (2.3.2, S3) folded Confirm shows "About this driver"; standing in the place: no X > X route
test("r8 c: 2.3.2 S3 - folded Confirm: About this driver; no route to the place you stand in", function()
	local w, r = riderWorld()
	local W = r.W
	local UI = W.UI
	W.db.rides = {}
	local s = show(w, r, "confirm", "mia runner")
	ok(not UI.Fold.IsUnfolded(), "folded")
	ok(H.visible(s.dial) and H.visible(s.about), "the flight card, and About this driver folded: " .. texts(r)) -- (3.0.0: the portal gives way)
	eq(s.about.title:GetText(), "About this driver", "its heading")
	ok(s.about.sub:GetText():find("Your first ride with Mia", 1, true), "its words: " .. s.about.sub:GetText())
	ok(R(s.about).b >= R(s.request).b + R(s.request).h - 0.5, "above Request")
	ok(H.visible(s.route), "the route header is there")
	-- standing in Mia's place: no route
	W.DestHere = function() return "Undercity", { name = "Undercity", kind = "city" } end
	W.AlreadyAt = function(dest) return dest == "Undercity" and "Undercity" or nil end
	UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(s.route), "no Undercity > Undercity header")
	clean(w)
end)

---------------------------------------------------------------------------
-- Unfolded pages (2.9 page tests)
---------------------------------------------------------------------------

-- a rider on a wide screen (1920 x 1080), every page free to unfold; the pages' starting
-- choices can be given ("closed" keeps one folded until the button is clicked)
local function wideWorld(pages)
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	r.W.FlightCost = function() return 2300, 1 end
	r.W.TravelSaved = function() return 540 end
	-- past the first-open tips (the Fold keeps every page folded while they run)
	r.W.db.coach = true
	r.W.db.fold = { v = 1, pages = pages or {}, narrow = false }
	r.W.UI.Toggle(true)
	w:advance(3)
	-- (the window's first open starts the driver list afresh: Mia comes after it)
	r.W.drivers = r.W.drivers or {}
	r.W.drivers["mia runner"] = { name = MIA, key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	w:addBot(MIA)
	r.W.Fire("DRIVERS")
	w:advance(0.5)
	return w, r
end

-- screen units per window unit (the window's scale), and the side pane's left edge on screen
local function unit(r) return R(r.env.WuberFrame).w / r.env.WuberFrame:GetWidth() end
local function sideLeft(r) return R(r.env.WuberFrame).l + 360 * unit(r) end
local function errs(w, r)
	return " [errors: " .. table.concat(w.errors or {}, " / ") .. ((r and r.W.lastError) and (" / last: " .. r.W.lastError) or "") .. "]"
end

-- the left (primary) pane of the window: x from its left edge to 360
local function inLeft(r, f)
	local win = R(r.env.WuberFrame)
	local a = R(f)
	return a.l >= win.l - 0.5 and a.l + a.w <= sideLeft(r) + 0.5
end

-- (2.3.2, I29: a reviewer's shots 8 and 9) "About this driver" covered the south of both continents in the
-- side pane, and folded Confirm never said "10th ride with Mia"
test("r8 c: I29 - '10th ride with Mia' under the driver folded and unfolded; About this driver in the booking column, never over the map", function()
	local check = dofile(T.dir .. "/lib/listfade.lua")(H)
	local w, r = wideWorld()
	local UI = r.W.UI
	r.W.DestHere = function() return "Orgrimmar", { name = "Orgrimmar", kind = "city" } end
	r.W.db.rides = {}
	for i = 1, 9 do r.W.db.rides[i] = { at = i, driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000 } end
	local s = show(w, r, "confirm", "mia runner")
	ok(UI.Fold.IsUnfolded(), "unfolded")
	local function stands(how, about)
		ok(H.visible(s.again), how .. ": the ride count" .. errs(w, r))
		eq(s.again.label:GetText(), "10th ride with Mia", how .. ": 10th ride")
		ok(R(s.again).b + R(s.again).h <= R(s.card).b + 0.5, how .. ": under the driver's card")
		ok(H.visible(s.about) and inLeft(r, s.about), how .. ": About this driver in the booking column")
		ok(R(s.about).b + R(s.about).h <= R(s.card).b + 0.5, how .. ": under the driver card")
		ok(R(s.about).b >= R(s.request).b + R(s.request).h - 0.5, how .. ": above Request")
		eq(s.about.sub:GetText(), about, how .. ": the card leaves out the ride count (it is said above)")
		eq(#check(r, how), 0, how .. ": nothing cut: " .. table.concat(check(r, how), "; "))
	end
	stands("confirm unfolded", "No clickers needed")
	-- three drivers to Undercity: the fare line too
	local t0 = r.env.GetTime()
	r.W.drivers["bea"] = { name = "Bea", key = "bea", dest = "Undercity", price = 7000, state = "open", team = 3, service = "Bea", heard = t0 }
	r.W.drivers["cal"] = { name = "Cal", key = "cal", dest = "Undercity", price = 6000, state = "open", team = 3, service = "Cal", heard = t0 }
	r.W.Fire("DRIVERS")
	UI.Refresh(true)
	w:advance(1)
	local two = "10s under the usual 60s to Undercity\nNo clickers needed"
	stands("two lines", two)
	-- folded: the same
	UI.Fold.Toggle()
	w:advance(1)
	ok(not UI.Fold.IsUnfolded(), "folded")
	stands("confirm folded", two)
	ok(s.again.wuberTip, "the chip has a tooltip")
	-- a first ride: no chip, and the card says so
	r.W.db.rides = {}
	UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(s.again), "a first ride: no chip")
	ok(s.about.sub:GetText():find("^Your first ride with Mia"), "the first ride in the card")
	clean(w)
end)

---------------------------------------------------------------------------
-- Two clients over the real wire: what the rider sees
---------------------------------------------------------------------------

local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local function online(c)
	if c.netOnly then ok(c.W.SetDriving(true) ~= false, "online") else ok(c.W.Driver.SetOnline(true) ~= false, "online") end
	c.world:advance(3)
end

-- Anita, a Net-only driver on 2.3.0 whose beacon can carry more (a PvP level)
local function netDriver(w, extra)
	local d = T.driver(w, ANITA, { netOnly = true })
	d.W.VERSION = "2.3.0"
	local W, env = d.W, d.env
	W.SetLocalDriver(function()
		if W.Char().drive ~= true then return nil end
		local m = env.C_Map.GetBestMapForUnit("player")
		local pos = m and env.C_Map.GetPlayerMapPosition(m, "player")
		local b = { dest = "Ratchet", mapID = m, x = pos and pos.x, y = pos and pos.y, price = 5000,
			service = W.Me(), state = "open", team = 3, seats = 4,
			showPass = W.PassphraseOn and W.PassphraseOn() or nil } -- round 9: as DR.NetBeacon (D field 19)
		for k, v in pairs(extra or {}) do b[k] = v end
		return b
	end)
	return d
end

-- Wuber on 2.3.0, the window folded and open
local function appRider(w, opts)
	local r = T.rider(w, TESTCHAR, opts or {})
	r.W.VERSION = "2.3.0"
	r.W.db.fold = { v = 1, pages = {}, narrow = true }
	return r
end

local function openApp(w, r)
	r.W.UI.Toggle(true)
	w:advance(3)
end

-- a ride booked with Anita, accepted, in her group: the rider's Found screen
local function bookedRide(w, d, r)
	local ride = r.W.RequestRide("anita lift")
	w:advance(1)
	local inc = d.W.incoming[1]
	ok(inc and ride and inc.id == ride.id, "the driver has the request")
	d.W.AcceptRequest(ride.id, 5)
	w:group({ ANITA, TESTCHAR })
	w:advance(2)
	return ride, inc
end

test("r8 c e2e: a hot drop on the driver's beacon warns on Confirm; Request is still there", function()
	local w = newWorld()
	local d = netDriver(w, { danger = 2, dangerSecs = 120 })
	local r = appRider(w)
	T.settle(w)
	online(d)
	local dr = r.W.drivers["anita lift"]
	ok(dr and dr.danger == 2, "level 2 came over D field 18")
	openApp(w, r)
	r.W.UI.Show("confirm", "anita lift")
	w:advance(1.5)
	local s = r.W.UI.state.screens.confirm
	forgiveArt(w)
	ok(H.visible(s.danger), "the danger card: " .. texts(r))
	eq(s.danger.head.wuberText, "Danger at the landing spot", "its head")
	ok(tostring(s.danger.body.wuberText):match("^Anita's crew fought enemy players %d+ min ago%. You may land in a fight%.$"),
		"its words: " .. tostring(s.danger.body.wuberText))
	ok(has(r, "Summon me · 1g", true), "a warning, never a block: " .. texts(r))
	forgiveArt(w)
	clean(w)
end)

test("r8 c e2e: the passphrase on the rider's Found screen is the words the driver sees", function()
	local w = newWorld()
	local d = netDriver(w)
	local r = appRider(w)
	T.settle(w)
	online(d)
	openApp(w, r)
	local ride, inc = bookedRide(w, d, r)
	eq(r.W.UI.state.screen, "found", "the Found screen")
	local s = r.W.UI.state.screens.found
	local words = d.W.Passphrase(inc.id, inc.buyerKey)
	ok(words and words:match("^%u%l+ %u%l+$"), "two words: " .. tostring(words))
	-- round 9: off by default; the driver's "Show ride passphrase" setting rides on its beacon (D field 19)
	ok(not H.visible(s.pass), "off by default: no passphrase")
	-- the driver's next beacon after a change refreshes the rider's cached flag (C10)
	local function nextBeacon()
		local heard = r.W.drivers[r.W.ride.driverKey] and r.W.drivers[r.W.ride.driverKey].heard
		for _ = 1, 12 do
			w:advance(10)
			local e = r.W.drivers[r.W.ride.driverKey]
			if e and e.heard ~= heard then break end
		end
		r.W.UI.Refresh(true)
		w:advance(1)
	end
	d.W.Drive.SetOpt("showPass", true)
	nextBeacon()
	eq(r.W.ride.showPass, true, "the driver turned it on: the beacon carries it")
	ok(H.visible(s.pass) and has(r, words, true), "the same words on the rider's screen: " .. texts(r))
	d.W.Drive.SetOpt("showPass", false)
	nextBeacon()
	eq(r.W.ride.showPass, nil, "a beacon without the flag turns it off")
	ok(not H.visible(s.pass), "off again: no passphrase")
	clean(w)
end)

test("r8 c e2e: the live tracker on Found follows the driver's G messages, phase by phase", function()
	local w = newWorld()
	local d = netDriver(w)
	local r = appRider(w)
	T.settle(w)
	online(d)
	openApp(w, r)
	local ride = bookedRide(w, d, r)
	local s = r.W.UI.state.screens.found
	local want = {
		{ "t", 0, "Your summon is under way", "0 of 2 have clicked" }, { "c", 0, "Portal opening", "0 of 2 have clicked" }, { "h", 1, "Portal opening", "1 of 2 have clicked" },
		{ "h", 2, "Portal opening", "2 of 2 have clicked" }, { "s", 2, "Your summon is under way", "2 of 2 have clicked" },
	}
	for _, p in ipairs(want) do
		d.W.SendRitual(ride.id, TESTCHAR, p[1], p[2], 2, ANITA, 0)
		w:advance(2)
		ok(H.visible(s.taps), "the tracker shows (" .. p[1] .. ")")
		eq((s.title.wuberText:gsub("\n", " ")), p[3], "phase " .. p[1] .. " " .. p[2])
		eq(s.taps.count.wuberText, p[4], "how many clicked, phase " .. p[1] .. " " .. p[2])
	end
	clean(w)
end)

---------------------------------------------------------------------------
-- The app opens on the pay screen (the author's test 18 Nov #1: "Wuber didn't open for the passenger
-- when he got there"): arrived with a fare due, once per ride; not when paid or free; not in
-- combat (after it); an open window is left alone; the driver's trade opens it too.
---------------------------------------------------------------------------

local function shown(r) return r.W.UI.IsShown() == true end

test("r8 c: pay open - arrived with a fare due opens the app on the pay screen, once per ride", function()
	local w, r = riderWorld()
	ok(not shown(r), "closed to begin with")
	withRide(w, r, "arrived")
	w:advance(1.5)
	ok(shown(r), "arrival opened the app")
	eq(r.W.UI.state.screen, "found", "on the ride's pay screen")
	eq(r.W.UI.state.tab, "Ride", "the Ride tab")
	ok(has(r, "to pay now", true), "what to do: " .. texts(r))
	-- closed by the player: not again for this ride
	r.W.UI.Toggle(false)
	w:advance(1.5)
	eq(r.W.UI.OpenForPay("arrived"), false, "once per ride")
	r.W.Fire("RIDE")
	w:advance(1)
	ok(not shown(r), "stays closed")
	-- a new ride arriving opens it again
	withRide(w, r, "arrived", { id = "r8b" })
	w:advance(1.5)
	ok(shown(r), "the next ride's arrival opens it")
	eq(#w.errors, 0, "no errors")
	clean(w)
end)
