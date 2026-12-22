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

test("r8 c: found - the live tracker per phase, pips by alpha only", function()
	local w, r = riderWorld()
	withRide(w, r, "ingroup", { ritual = { phase = "t", tapped = 0, need = 2, caster = "Anita Lift" } })
	local s = show(w, r, "found")
	local rv = r.W.UI.Ride()
	ok(H.visible(s.kitchen), "the tracker card: " .. texts(r))
	eq(s.kitchen.text.wuberText, "Anita is getting ready", "t")
	local phases = {
		{ "c", 0, "Opening rift..." }, { "h", 1, "Opening rift... 1/2 clickers tapped" },
		{ "h", 2, "Opening rift... 2/2 clickers tapped" }, { "f", 0, "The rift closed - trying again" },
		{ "s", 2, "Summon sent - accept it!" },
	}
	for _, p in ipairs(phases) do
		r.W.ride.ritual = { phase = p[1], tapped = p[2], need = 2, caster = "Anita Lift" }
		r.W.UI.Refresh(true)
		w:advance(1)
		eq(s.kitchen.text.wuberText, p[3], "phase " .. p[1])
	end
	ok(s.kitchen.pips[1]:GetAlpha() > 0.9 and s.kitchen.pips[2]:GetAlpha() > 0.9, "both pips lit")
	for _, pip in ipairs(s.kitchen.pips) do
		local sc = H.state[pip].scale
		ok(sc == nil or sc == 1, "never scaled")
	end
	-- queued: the place in line
	r.W.ride.state, r.W.ride.position = "accepted", 2
	r.W.ride.ritual = { phase = "q", need = 2 }
	r.W.UI.Refresh(true)
	w:advance(1)
	eq(s.kitchen.text.wuberText, "In the queue · 2nd", "q")
	ok(not H.visible(s.queue), "the tracker takes the queue line's place")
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
	-- (round 9, C7) the tier chip (same corner) stays hidden under the Share pill
	eq(s.tier:GetAlpha(), 0, "the tier chip steps aside for Share")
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

test("r8 c: sorry - ask for a raincheck after a paid ride that failed; pay - a raincheck lowers what to type", function()
	local w, r = riderWorld()
	local askedId, canAsk = nil, {}
	-- Net decides who may ask (W.Raincheck.CanAsk(rideId) -> ok, why); the stub says yes for r8 only
	r.W.Raincheck = { Ask = function(id) askedId = id return true end, Mine = function() return {} end,
		CanAsk = function(id) canAsk[#canAsk + 1] = id if id == "r8" then return true end return false, "unpaid" end }
	withRide(w, r, "cancelled", { paid = 5000 })
	local s = show(w, r, "sorry")
	ok(H.visible(s.ask), "Ask for a raincheck: " .. texts(r))
	s.ask:Click()
	w:advance(1)
	eq(askedId, "r8", "W.Raincheck.Ask(rideId)")
	eq(canAsk[1], "r8", "W.Raincheck.CanAsk(rideId)")
	ok(not H.visible(s.ask), "asked once")
	-- unpaid: no button
	withRide(w, r, "cancelled", { id = "r9" })
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(s.ask), "unpaid: nothing to ask")
	-- arrived rides never qualify
	withRide(w, r, "failed", { id = "r10", paid = 5000, arrived = true })
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(s.ask), "arrived: never")
	-- pay: the driver took a raincheck (Net.Rides: W.ride.voucher, .voucherCover, .voucherTaken /
	-- .voucherRefused from the A; .fare = the full fare and .price = what is due)
	local UI = r.W.UI
	r.W.db.tipPct = 0
	local function rv(price, cover, taken)
		return { price = price, raw = { price = price, fare = 5000, voucher = "v1abcdef", voucherCover = cover,
			voucherTaken = taken == true or nil, voucherRefused = taken == false or nil } }
	end
	eq(UI.PayTotal(rv(0, 5000, true)), 0, "covered: nothing")
	eq(UI.PayTotal(rv(1000, 4000, true)), 1000, "the difference")
	eq(UI.PayTotal(rv(5000, 4000, false)), 5000, "not taken: normal fare")
	eq(UI.RaincheckLine(rv(5000, 4000, false)), "Raincheck not taken: normal fare", "says so")
	eq(UI.RaincheckLine(rv(0, 5000, true)), "Raincheck covers 50s · nothing to pay", "covered line")
	eq(UI.RaincheckLine(rv(1000, 4000, true)), "Raincheck covers 40s · type 10s", "part covered")
	eq(UI.RaincheckLine(rv(5000, 4000, nil)), nil, "before the driver answered: nothing yet")
	clean(w)
end)

-- (2.3.2, S3) folded Confirm shows "About this driver"; standing in the place: no X > X route
test("r8 c: 2.3.2 S3 - folded Confirm: About this driver; no route to the place you stand in", function()
	local w, r = riderWorld()
	local W = r.W
	local UI = W.UI
	W.db.rides = {}
	local s = show(w, r, "confirm", "mia runner")
	local side = r.W.Mod("UI.Rider.Confirm").side
	ok(not UI.Fold.IsUnfolded(), "folded")
	ok(side.about and H.visible(side.about), "About this driver folded: " .. texts(r))
	eq(side.about.head:GetText(), "About this driver", "its heading")
	ok(inside(R(side.about), R(s.card), 1), "inside the sheet")
	ok(R(side.about).b >= R(s.request).b + R(s.request).h - 0.5, "above Request")
	ok(H.visible(s.route), "the route header is there")
	-- standing in Mia's place: no route
	W.DestHere = function() return "Undercity", { name = "Undercity", kind = "city" } end
	W.AlreadyAt = function(dest) return dest == "Undercity" and "Undercity" or nil end
	UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(s.route), "no Undercity > Undercity header")
	ok(not H.visible(s.map.destPin), "no portal pin on the spot")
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
test("r8 c: I29 - '10th ride with Mia' in the driver card folded and unfolded; About this driver in the booking column, never over the map", function()
	local check = dofile(T.dir .. "/lib/listfade.lua")(H)
	local w, r = wideWorld()
	local UI = r.W.UI
	r.W.DestHere = function() return "Orgrimmar", { name = "Orgrimmar", kind = "city" } end
	r.W.db.rides = {}
	for i = 1, 9 do r.W.db.rides[i] = { at = i, driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000 } end
	local s = show(w, r, "confirm", "mia runner")
	local side = r.W.Mod("UI.Rider.Confirm").side
	ok(UI.Fold.IsUnfolded(), "unfolded")
	-- unfolded: the chip in the driver card, About under it on the left
	ok(H.visible(s.card.again), "the ride count" .. errs(w, r))
	eq(s.card.again.label:GetText(), "10th ride with Mia", "10th ride")
	ok(inside(R(s.card.again), R(s.card.row)), "inside the driver card")
	ok(H.visible(side.about) and inLeft(r, side.about), "About this driver in the booking column")
	ok(R(side.about).l + R(side.about).w <= sideLeft(r) + 0.5, "nothing of it over the map")
	ok(R(side.about).b + R(side.about).h <= R(s.card.row).b + 0.5, "under the driver card")
	ok(R(side.about).b >= R(s.request).b + R(s.request).h - 0.5, "above Request")
	eq(side.about.lines[1].wuberText, "Their crew clicks the portal", "the card leaves out the ride count (the driver card says it)")
	eq(#check(r, "confirm unfolded"), 0, "nothing cut: " .. table.concat(check(r, "confirm unfolded"), "; "))
	-- three drivers to Undercity: the fare line too; About comes before the bigger dial
	local t0 = r.env.GetTime()
	r.W.drivers["bea"] = { name = "Bea", key = "bea", dest = "Undercity", price = 7000, state = "open", team = 3, service = "Bea", heard = t0 }
	r.W.drivers["cal"] = { name = "Cal", key = "cal", dest = "Undercity", price = 6000, state = "open", team = 3, service = "Cal", heard = t0 }
	r.W.Fire("DRIVERS")
	UI.Refresh(true)
	w:advance(1)
	ok(H.visible(side.about.lines[2]), "two lines: " .. tostring(side.about.lines[1].wuberText))
	Fit.expect(T, r, s.card, { kinds = { "inside", "truncated" } })
	ok(R(side.about).b >= R(s.request).b + R(s.request).h - 0.5, "still above Request")
	eq(#check(r, "confirm unfolded, 3 drivers"), 0, "nothing cut")
	-- folded: the chip in the driver card, no About, nothing over Request
	UI.Fold.Toggle()
	w:advance(1)
	ok(not UI.Fold.IsUnfolded(), "folded")
	ok(H.visible(s.card.again) and s.card.again.label:GetText() == "10th ride with Mia", "folded: the ride count too")
	ok(inside(R(s.card.again), R(s.card.row)), "inside the driver card")
	-- (r19, F3) About this driver now always shows folded (tighter card, how-you-pay steps aside)
	ok(H.visible(side.about), "About folded too")
	ok(R(side.about).b >= R(s.request).b + R(s.request).h - 0.5, "About above Request folded")
	ok(R(s.card.row).b >= R(s.request).b + R(s.request).h - 0.5, "the driver card above Request")
	eq(#check(r, "confirm folded"), 0, "nothing cut: " .. table.concat(check(r, "confirm folded"), "; "))
	ok(s.card.again.wuberTip, "the chip has a tooltip")
	-- a first ride: no chip, the driver card as before
	r.W.db.rides = {}
	UI.Refresh(true)
	w:advance(1)
	ok(not (s.card.again and H.visible(s.card.again)), "a first ride: no chip")
	Fit.expect(T, r, s.card.row, { kinds = { "inside", "truncated" } })
	-- unfolded again on a first ride: the card says so
	UI.Fold.Toggle()
	w:advance(1)
	eq(side.about.lines[1].wuberText, "Your first ride with Mia", "the first ride in the card")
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
	ok(H.visible(s.pvp), "the PvP card: " .. texts(r))
	eq(s.pvp.head.wuberText, "Danger at the landing spot", "its head")
	ok(tostring(s.pvp.body.wuberText):match("^Anita's crew fought enemy players %d+ min ago%. You may land in a fight%.$"),
		"its words: " .. tostring(s.pvp.body.wuberText))
	ok(has(r, "Request summon · 50s", true), "a warning, never a block: " .. texts(r))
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
		{ "t", 0, "Anita is getting ready" }, { "c", 0, "Opening rift..." }, { "h", 1, "Opening rift... 1/2 clickers tapped" },
		{ "h", 2, "Opening rift... 2/2 clickers tapped" }, { "s", 2, "Summon sent - accept it!" },
	}
	for _, p in ipairs(want) do
		d.W.SendRitual(ride.id, TESTCHAR, p[1], p[2], 2, ANITA, 0)
		w:advance(2)
		ok(H.visible(s.kitchen), "the tracker shows (" .. p[1] .. ")")
		eq(s.kitchen.text.wuberText, p[3], "phase " .. p[1] .. " " .. p[2])
	end
	ok(s.kitchen.pips[1]:GetAlpha() > 0.9 and s.kitchen.pips[2]:GetAlpha() > 0.9, "both pips lit")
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
	ok(has(r, "Type in trade window", true), "what to do: " .. texts(r))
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
