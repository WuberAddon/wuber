-- Tests of the 2.6.5 "after dark" moments (Wuber/FX/Effects.lua AFTER_DARK, Wuber/FX/Moments.lua): ChatGPT's round-2
-- art as one variation a moment on the existing triggers, the thanks after a ride, and the warlock's portal on my
-- driver's nameplate (Wuber/FX/Nameplates.lua). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB, CAL = T.TESTCHAR, T.BOB, T.CAL

-- the maintainer's pick: exactly one variation per moment
local SLOTS = {
	summon = "c", booking = "c", found = "a", arrival = "a", thanks = "a", thanks_coupon = "a", complete = "d",
	bigfare = "d", fivestar = "b", goal = "b", milestone = "c", plate = "a",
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

local function near(a, b) return math.abs(a - b) < 0.01 end
-- "gold" or "violet": the tint a texture is drawn in
local function tintOf(tex, FX)
	local cr, cg, cb = tex:GetVertexColor()
	if near(cr, FX.AD_GOLD[1]) and near(cg, FX.AD_GOLD[2]) and near(cb, FX.AD_GOLD[3]) then return "gold" end
	if near(cr, FX.AD_VIOLET[1]) and near(cg, FX.AD_VIOLET[2]) and near(cb, FX.AD_VIOLET[3]) then return "violet" end
	return "other"
end
local function layerBook(h, i)
	local n = 0
	for _, layer in ipairs(h.fx.layers) do
		if layer.book then
			n = n + 1
			if n == i then return layer.book end
		end
	end
end

test("fx.after_dark: one variation per moment, 32 frames at 18 fps on a 1024 x 512 packed sheet, no other sheet", function()
	local w, r = rider()
	local FX = r.W.FX
	for slot, letter in pairs(SLOTS) do
		local list = FX.Variants(slot)
		ok(list, slot .. " is a moment")
		eq(#list, 1, slot .. ": the pick alone")
		ok(list[1]:find("^ad_" .. slot .. "_" .. letter), slot .. ": the maintainer's pick (" .. tostring(list[1]) .. ")")
		local info = FX.BookInfo(list[1])
		eq(info.count, 32, slot .. ": 32 frames")
		eq(info.fps, 18, slot .. ": 18 fps")
		eq(info.still, 16, slot .. ": the still is the middle frame")
		local sheet = FX.SheetInfo(info.sheet)
		local wd, ht, kind = tgaSize("Wuber/Media/fx/" .. sheet.file .. ".tga")
		eq(wd, 1024, sheet.file .. " is 1024 wide")
		eq(ht, 512, sheet.file .. " is 512 high")
		eq(kind, 10, sheet.file .. " is run-length packed like the rest of Media")
		ok(sheet.cell * sheet.cols <= 1024 and sheet.cell * 4 <= 512, sheet.file .. ": the 8 x 4 grid fits")
		for x in ("abcde"):gmatch("%a") do
			if x ~= letter then eq(tgaSize("Wuber/Media/fx/ad_" .. slot .. "_" .. x .. ".tga"), nil, slot .. " " .. x .. " is not shipped") end
		end
	end
	for _, old in ipairs({ "portal_open", "portal_open_gold", "arrival", "arrival_gold", "milestone", "milestone_gold", "paid" }) do
		eq(tgaSize("Wuber/Media/fx/" .. old .. ".tga"), nil, old .. ".tga is no longer shipped")
	end
	for _, kept in ipairs({ "portal_loop", "portal_loop_gold" }) do
		eq(tgaSize("Wuber/Media/fx/" .. kept .. ".tga"), 512, kept .. ".tga, the turning loop, stays")
	end
	T.clean(w)
end)

test("fx.after_dark: playing a moment never moves the shared math.random", function()
	local w, r = rider()
	local FX = r.W.FX
	math.randomseed(4242)
	local want = math.random()
	math.randomseed(4242)
	eq(FX.Variant("arrival"), 1, "the one variation")
	eq(FX.Variant("arrival"), 1, "again")
	eq(math.random(), want, "the shared random numbers (ride ids) are untouched")
	eq(FX.Variant("nothing"), nil, "no variations: nil")
	T.clean(w)
end)

test("fx.after_dark: the new opening hands off to the old turning loop, which keeps turning", function()
	local w, r = rider()
	local FX = r.W.FX
	local h = FX.Fullscreen("portal_open", { loop = true })
	ok(h, "the portal plays")
	local open, loop = layerBook(h, 1), layerBook(h, 2)
	eq(open.name, "ad_summon_c_open", "the new opening")
	eq(loop.name, "portal_loop", "the old loop art")
	eq(tintOf(open.tex, FX), "violet", "white art tinted violet")
	w:advance(0.5)
	eq(loop.tex:GetAlpha(), 0, "the loop waits for the opening")
	ok(open.tex:GetAlpha() > 0.9, "the opening plays")
	w:advance(2)
	ok(h:IsPlaying(), "still up after the opening ended")
	ok(loop.tex:GetAlpha() > 0.9, "the old loop plays")
	local seen = {}
	for _ = 1, 8 do
		w:advance(0.11)
		seen[loop.pos] = true
	end
	local n = 0
	for _ in pairs(seen) do n = n + 1 end
	ok(n >= 3, "and keeps turning")
	FX.StopAll(true)
	local g = FX.Fullscreen("portal_open", { loop = true, gold = true })
	eq(layerBook(g, 2).name, "portal_loop_gold", "gold: the old gold loop")
	eq(tintOf(layerBook(g, 1).tex, FX), "gold", "gold: the opening in gold")
	FX.StopAll(true)
	local once = FX.Fullscreen("portal_open", { loop = false })
	w:advance(1.5)
	eq(layerBook(once, 2).tex:GetAlpha(), 0, "played once: the opening alone")
	w:advance(0.5)
	eq(once:IsPlaying(), false, "and it ends")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Gold: the driver's founder look (Net.Portal), and the rider's own for the rider's moments
---------------------------------------------------------------------------

local function drawn(c, FX, part)
	local out = {}
	for _, o in ipairs(c.widgets) do
		local s = T.S[o]
		if s.otype == "Texture" and type(s.texture) == "string" and s.texture:lower():find(part, 1, true) then
			out[tintOf(o, FX)] = true
		end
	end
	return out
end

-- the founders of this window's world, by key
local function founders(W, ...)
	local set = {}
	for _, k in ipairs({ ... }) do set[k] = true end
	W.IsCreator = function(k) return set[W.Key(k) or ""] == true end -- stub: the founder's list names no character of these tests
end

-- a whole ride for a rider grouped with the driver: the tints of the portal, the arrival and the thanks
local function rideTints(driverGold, riderGold)
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, "Pop Lock")
	local r = T.rider(w, "Gold Rider")
	T.settle(w)
	local W, FX = r.W, r.W.FX
	W.db.fx, W.db.reduceMotion = "full", false
	founders(W, driverGold and d.W.myKey or "", riderGold and W.myKey or "")
	w:group({ d.player.name, r.player.name })
	w:advance(1)
	W.ride = { id = "G1", state = "portal", driver = d.player.name, driverKey = d.W.myKey, payee = d.player.name,
		summonedBy = d.player.name, price = 5000, arrivedAt = 1000, paid = true }
	FX.OnRide(W.ride)
	w:advance(0.6)
	local portal = drawn(r, FX, "fx\\ad_summon_")
	W.ride.state = "arrived"
	FX.OnRide(W.ride)
	w:advance(0.6)
	local arrival = drawn(r, FX, "fx\\ad_arrival_")
	W.ride.state = "done"
	FX.OnRide(W.ride)
	w:leave(r.player.name)
	w:advance(1)
	local run = W.Mod("FX.Moments").ThanksRun()
	ok(run, "the thanks plays once out of the group")
	local thanks = drawn(r, FX, "fx\\ad_thanks_")
	W.ride = nil
	T.clean(w)
	local function one(t) return t.gold and (t.violet and "both" or "gold") or (t.violet and "violet" or "none") end
	return one(portal) .. " " .. one(arrival) .. " " .. one(thanks)
end

test("fx.after_dark gold: a founder driver gives gold, an ordinary driver violet", function()
	eq(rideTints(true, false), "gold gold gold", "portal, arrival, thanks")
	eq(rideTints(false, false), "violet violet violet", "an ordinary rider with an ordinary driver: violet everywhere")
end)

test("fx.after_dark gold: a founder rider with an ordinary driver: gold arrival and thanks, violet portal", function()
	eq(rideTints(false, true), "violet gold gold", "portal follows the driver")
end)

test("fx.after_dark gold: the warlock's portal follows the driver, not the rider", function()
	for _, case in ipairs({ { driver = true, rider = false, want = "gold" }, { driver = false, rider = true, want = "violet" } }) do
		local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
		local r = T.rider(w, TESTCHAR)
		w:addBot(CAL, { spot = "Orgrimmar", class = "WARLOCK" })
		T.settle(w)
		local W, P = r.W, r.W.Plates
		W.db.fx, W.db.reduceMotion = "full", false
		founders(W, case.driver and W.Key(CAL) or "", case.rider and W.myKey or "")
		w:group({ CAL, r.player.name })
		r:showPlate(CAL, { force = true })
		w:advance(2.5)
		W.ride = { id = "NPG", state = "portal", driverKey = W.Key(CAL), driver = CAL, acceptedAt = 1 }
		W.Fire("RITUAL", { phase = "c", casterKey = W.Key(CAL) }, W.ride)
		local h = P.CastPortal()
		ok(h, "the portal shows")
		w:advance(0.5)
		eq(tintOf(h.book.tex, W.FX), case.want, "the warlock's portal")
		W.ride = nil
		T.clean(w)
	end
end)

test("fx.after_dark gold: a ride milestone is gold for a founder rider", function()
	local w, r = rider()
	local W, UI = r.W, r.W.UI
	local played, orig = {}, W.FX.Play
	W.FX.Play = function(name, ...) played[#played + 1] = name return orig(name, ...) end
	local function pop()
		UI.Celebrate("first_ride")
		w:advance(0.5)
		if UI.state.pop then UI.state.pop:Hide() end
		return played[#played]
	end
	eq(pop(), "milestone", "ordinary rider: violet")
	W.IsCreator = function() return true end
	eq(pop(), "milestone_gold", "founder rider: gold")
	W.FX.Play = orig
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
	eq(run.book, "ad_thanks_a", "the full-size art")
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
	eq(run.book, "ad_thanks_coupon_a", "the smaller art")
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
	eq(h.book and h.book.name, "ad_plate_a_loop", "the picked portal")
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
