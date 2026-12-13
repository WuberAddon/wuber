-- Tests of the 2.6.5 "after dark" moments (Wuber/FX/Effects.lua AFTER_DARK, Wuber/FX/Moments.lua): ChatGPT's round-2
-- art as random variations on the existing triggers, the thanks after a ride, and the warlock's portal on my
-- driver's nameplate (Wuber/FX/Nameplates.lua). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB, CAL = T.TESTCHAR, T.BOB, T.CAL

local SLOTS = {
	summon = 4, booking = 4, found = 4, arrival = 4, thanks = 4, thanks_coupon = 4, complete = 4, bigfare = 4,
	fivestar = 4, goal = 4, milestone = 4, plate = 5,
}
-- ChatGPT's pick per moment (round2 EFFECTS.md "My picks") plays as variation 1
local PICK = {
	summon = "a", booking = "c", found = "a", arrival = "a", thanks = "a", thanks_coupon = "a", complete = "c",
	bigfare = "a", fivestar = "a", goal = "b", milestone = "a", plate = "c",
}

local function tgaSize(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local head = f:read(18)
	f:close()
	if not head or #head < 18 then return nil end
	return head:byte(13) + head:byte(14) * 256, head:byte(15) + head:byte(16) * 256, head:byte(3)
end

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, {})
	w:advance(5)
	r.W.db.fx, r.W.db.reduceMotion = "full", false
	return w, r
end

test("fx.after_dark: every moment keeps all its variations, the pick first, each sheet on disk (512 px, packed)", function()
	local w, r = rider()
	local FX = r.W.FX
	for slot, n in pairs(SLOTS) do
		local list = FX.Variants(slot)
		ok(list, slot .. " has variations")
		eq(#list, n, slot .. ": all of ChatGPT's finished variations")
		ok(list[1]:find("^ad_" .. slot .. "_" .. PICK[slot]), slot .. ": the pick plays as variation 1 (" .. tostring(list[1]) .. ")")
		for _, b in ipairs(list) do
			local info = FX.BookInfo(b)
			ok(info and info.count == 16, b .. ": 16 frames")
			local sheet = FX.SheetInfo(info.sheet)
			local wd, ht, kind = tgaSize("Wuber/Media/fx/" .. sheet.file .. ".tga")
			eq(wd, 512, sheet.file .. " is 512 wide")
			eq(ht, 512, sheet.file .. " is 512 high")
			eq(kind, 10, sheet.file .. " is run-length packed like the rest of Media")
			ok(sheet.cell * 4 <= 512, sheet.file .. ": the 4 x 4 grid fits")
			ok(info.still and info.still >= 0 and info.still < 16, b .. ": has a still frame")
		end
	end
	-- the old portal, arrival, milestone and paid sheets are gone (the new art replaced them)
	for _, old in ipairs({ "portal_open", "portal_loop", "portal_open_gold", "portal_loop_gold", "arrival", "arrival_gold", "milestone", "milestone_gold", "paid" }) do
		eq(tgaSize("Wuber/Media/fx/" .. old .. ".tga"), nil, old .. ".tga is no longer shipped")
	end
	T.clean(w)
end)

test("fx.after_dark: a variation is random, never the same twice in a row, and the shared math.random never moves", function()
	local w, r = rider()
	local FX = r.W.FX
	math.randomseed(4242)
	local want = math.random()
	math.randomseed(4242)
	local seenN, last = {}, nil
	for _ = 1, 60 do
		local n = FX.Variant("arrival")
		ok(n >= 1 and n <= 4, "one of four")
		ok(n ~= last, "never the same one twice in a row")
		seenN[n], last = true, n
	end
	eq(math.random(), want, "the shared random numbers (ride ids) are untouched")
	ok(seenN[1] and seenN[2] and seenN[3] and seenN[4], "every variation turns up")
	eq(FX.Variant("arrival", 3), 3, "a forced variation (tests, previews)")
	eq(FX.Variant("nothing"), nil, "no variations: nil")
	T.clean(w)
end)

test("fx.after_dark: the rider's summon plays one variation and keeps it into its loop; founder gold is the same sheet in gold", function()
	local w, r = rider()
	local FX = r.W.FX
	local h = FX.Fullscreen("portal_open", { loop = true, variant = 2 })
	ok(h, "the portal plays")
	local book
	for _, layer in ipairs(h.fx.layers) do if layer.book then book = layer.book end end
	eq(book.name, "ad_summon_b_open", "variation 2: the whole sheet")
	local cr, cg, cb = book.tex:GetVertexColor()
	ok(math.abs(cr - FX.AD_VIOLET[1]) < 0.01 and math.abs(cb - FX.AD_VIOLET[3]) < 0.01, "white art tinted violet")
	w:advance(1.2)
	eq(book.name, "ad_summon_b_loop", "held open: the same variation breathes back and forth")
	FX.StopAll(true)
	local g = FX.Fullscreen("portal_open", { loop = true, gold = true, variant = 1 })
	for _, layer in ipairs(g.fx.layers) do if layer.book then book = layer.book end end
	eq(book.name, "ad_summon_a_open", "gold: the same sheets")
	cr, cg, cb = book.tex:GetVertexColor()
	ok(cr > 0.9 and cg > 0.7 and cb < 0.4, "in gold")
	FX.StopAll(true)
	T.clean(w)
end)

test("fx.after_dark: moments on their triggers: driver found, booking, five stars, big fare, ride paid", function()
	local w, r = rider()
	local W, FX = r.W, r.W.FX
	local played = {}
	local orig = FX.Fullscreen
	FX.Fullscreen = function(name, opts) played[#played + 1] = name return orig(name, opts) end
	W.ride = { id = "AD1", state = "accepted", driverKey = W.Key(CAL), driver = CAL }
	W.Fire("RIDE", W.ride)
	W.Fire("RIDE", W.ride)
	eq(played[1], "found", "a driver found")
	eq(#played, 1, "once per ride")
	FX.OnRating("AD1", BOB, 5)
	eq(played[2], "fivestar", "five stars: the five-star moment")
	FX.OnRating("AD1", BOB, 4)
	eq(#played, 2, "four stars: nothing")
	eq(FX.OnDrivePaid(BOB, 5000, 2000, nil, true, "t"), "coins", "a tip: the big fare")
	eq(played[3], "coins", "big fare played")
	W.ride = nil
	FX.Fullscreen = orig
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Thanks for riding
---------------------------------------------------------------------------

local function doneRide(W, price, id)
	W.ride = { id = id or "TH1", state = "done", arrivedAt = 1000, driver = CAL, driverKey = W.Key(CAL), price = price }
	return W.ride
end

test("fx.after_dark thanks: after the ride, once, with the words and the driver's name", function()
	local w, r = rider()
	local W = r.W
	local M = W.Mod("FX.Moments")
	W.Fire("RIDE", doneRide(W, 5000))
	local run = M.ThanksRun()
	ok(run, "the thanks plays when the ride is over and the rider is out of the driver's group")
	ok(run.book:find("^ad_thanks_[a-d]$"), "the full-size art: " .. tostring(run.book))
	eq(run.coupon, false, "a paid ride")
	local card = r.W.Mod("FX.Moments") and run and true
	ok(card, "a card")
	ok(#r:findText("Thanks for riding with Wuber") > 0, "the words show")
	ok(#r:findText(W.Short(CAL)) > 0, "the driver's name shows")
	w:advance(0.5)
	ok(run.frame and run.frame > 0, "it moves")
	w:advance(3)
	eq(M.ThanksRun(), nil, "gone after a few seconds")
	W.Fire("RIDE", W.ride)
	eq(M.ThanksRun(), nil, "never twice for one ride")
	-- a ride that never arrived (cancelled, removed) gets none
	W.ride = { id = "TH2", state = "done", driver = CAL, driverKey = W.Key(CAL), price = 5000 }
	W.Fire("RIDE", W.ride)
	eq(M.ThanksRun(), nil, "no arrival: no thanks")
	W.ride = nil
	T.clean(w)
end)

test("fx.after_dark thanks: never in combat (it waits for the fight to end), and a fight hides it", function()
	local w, r = rider()
	local W = r.W
	local M = W.Mod("FX.Moments")
	w:enterCombat(r)
	W.Fire("RIDE", doneRide(W, 5000, "TH3"))
	eq(M.ThanksRun(), nil, "nothing in combat")
	w:advance(2)
	eq(M.ThanksRun(), nil, "still nothing while the fight lasts")
	w:leaveCombat(r)
	w:advance(1)
	ok(M.ThanksRun(), "after the fight it plays")
	w:enterCombat(r)
	eq(M.ThanksRun(), nil, "a new fight takes it away at once")
	w:leaveCombat(r)
	W.ride = nil
	T.clean(w)
end)

test("fx.after_dark thanks: a free coupon ride uses the smaller version", function()
	local w, r = rider()
	local W = r.W
	local M = W.Mod("FX.Moments")
	W.Fire("RIDE", doneRide(W, 0, "TH4"))
	local run = M.ThanksRun()
	ok(run, "plays")
	eq(run.coupon, true, "free: the coupon version")
	ok(run.book:find("^ad_thanks_coupon_[a-d]$"), "the smaller art: " .. tostring(run.book))
	W.ride = nil
	T.clean(w)
end)

test("fx.after_dark thanks: Reduce motion shows the still frame; effects off shows nothing", function()
	local w, r = rider()
	local W, FX = r.W, r.W.FX
	local M = W.Mod("FX.Moments")
	W.db.reduceMotion = true
	W.Fire("RIDE", doneRide(W, 5000, "TH5"))
	local run = M.ThanksRun()
	ok(run, "the thanks still shows")
	eq(run.still, true, "as a still")
	local info = FX.BookInfo(run.book)
	local f0 = run.frame
	w:advance(0.6)
	eq(run.frame, f0, "the still never moves")
	ok(#r:findText("Thanks for riding with Wuber") > 0, "the words show")
	ok(info.still and info.still > 0, "the moment's still frame is a middle one")
	M.thanksStop()
	W.db.reduceMotion = false
	W.db.fx = "off"
	W.Fire("RIDE", doneRide(W, 5000, "TH6"))
	eq(M.ThanksRun(), nil, "effects off: nothing")
	W.db.fx = "full"
	W.ride = nil
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The warlock's portal on my driver's nameplate
---------------------------------------------------------------------------

local function plateWorld()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	for _, n in ipairs({ BOB, CAL }) do w:addBot(n, { spot = "Orgrimmar", class = "WARLOCK" }) end
	T.settle(w)
	r.W.db.fx, r.W.db.reduceMotion = "full", false
	for _, n in ipairs({ BOB, CAL }) do r:showPlate(n, { force = true }) end
	w:advance(2.5)
	return w, r
end

local function onPlate(r, name, h)
	for _, f in ipairs(r:onPlate(name)) do if f == h then return true end end
	return false
end

test("fx.after_dark plate: my driver's cast shows the portal on that warlock's plate, nobody else's", function()
	local w, r = plateWorld()
	local W, P = r.W, r.W.Plates
	W.ride = { id = "NP1", state = "portal", driverKey = W.Key(CAL), driver = CAL, acceptedAt = 1 }
	W.Fire("RITUAL", { phase = "c", casterKey = W.Key(CAL) }, W.ride)
	local h, key = P.CastPortal()
	ok(h, "the portal shows")
	eq(key, W.Key(CAL), "for the caster")
	ok(onPlate(r, CAL, h), "pinned to the caster's nameplate")
	ok(not onPlate(r, BOB, h), "not on anyone else's")
	ok(h.book and h.book.name:find("^ad_plate_[a-e]_loop$"), "one of the portal's variations: " .. tostring(h.book and h.book.name))
	w:advance(1)
	ok(h:GetAlpha() > 0.9, "open after its opening")
	-- not mine: another ride's ritual, or a caster nobody trusts
	P.CastPortalOff()
	w:advance(1)
	W.Fire("RITUAL", { phase = "c", casterKey = W.Key(BOB) }, { id = "OTHER" })
	eq((P.CastPortal()), nil, "another ride's cast: nothing")
	W.Fire("RITUAL", { phase = "c", casterKey = nil }, W.ride)
	eq((P.CastPortal()), nil, "a caster in doubt: nothing")
	W.ride = nil
	T.clean(w)
end)

test("fx.after_dark plate: hidden in combat, back after it; gone when the cast ends", function()
	local w, r = plateWorld()
	local W, P = r.W, r.W.Plates
	W.ride = { id = "NP2", state = "portal", driverKey = W.Key(CAL), driver = CAL, acceptedAt = 1 }
	W.Fire("RITUAL", { phase = "c", casterKey = W.Key(CAL) }, W.ride)
	ok((P.CastPortal()), "shows")
	w:enterCombat(r)
	eq((P.CastPortal()), nil, "hidden in combat")
	W.Fire("RITUAL", { phase = "c", casterKey = W.Key(CAL) }, W.ride)
	eq((P.CastPortal()), nil, "still hidden while the fight lasts")
	w:leaveCombat(r)
	w:advance(0.5)
	ok((P.CastPortal()), "back after the fight while the cast lasts")
	W.Fire("RITUAL", { phase = "s", casterKey = W.Key(CAL) }, W.ride)
	ok((P.CastPortal()), "closing, not cut off")
	w:advance(1)
	eq((P.CastPortal()), nil, "the cast ended: gone")
	-- Reduce motion: never shown
	W.db.reduceMotion = true
	W.Fire("RITUAL", { phase = "c", casterKey = W.Key(CAL) }, W.ride)
	eq((P.CastPortal()), nil, "Reduce motion: no portal")
	W.db.reduceMotion = false
	W.Fire("RIDE", W.ride)
	W.ride.state = "arrived"
	W.Fire("RIDE", W.ride)
	w:advance(1)
	eq((P.CastPortal()), nil, "the ride moved on: nothing left behind")
	W.ride = nil
	T.clean(w)
end)
