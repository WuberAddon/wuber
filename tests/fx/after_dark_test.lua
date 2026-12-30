-- Tests of the 2.6.5 "after dark" moments (Wuber/FX/Effects.lua AFTER_DARK, Wuber/FX/Moments.lua): ChatGPT's round-2
-- art as one variation a moment on the existing triggers, no card after a ride any more (3.0.0), and the warlock's portal on my
-- driver's nameplate (Wuber/FX/Nameplates.lua). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB, CAL = T.TESTCHAR, T.BOB, T.CAL
local V = dofile(T.dir .. "/lib/vig.lua")

-- the maintainer's pick: exactly one variation per moment
local SLOTS = {
	summon = "c", booking = "c", found = "a", arrival = "a", complete = "d",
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
	for _, slot in ipairs({ "thanks", "thanks_coupon" }) do -- (3.0.0: the card after a ride is gone, and its pictures with it)
		eq(FX.Variants(slot), nil, slot .. " is no moment")
		eq(tgaSize("Wuber/Media/fx/ad_" .. slot .. "_a.tga"), nil, slot .. " is not shipped")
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
-- Gold: the driver's VIG or founder look (Net.Portal), and the rider's own for the rider's moments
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

-- a whole ride for a rider grouped with the driver: the tints of the portal, the arrival and the thanks (3.0.0: none, it has no picture any more)
local function rideTints(driverVig, riderVig)
	local w = T.newWorld()
	local d = T.driver(w, "Vig Lock")
	local r = T.rider(w, "Gold Rider")
	T.settle(w)
	local W, FX = r.W, r.W.FX
	W.db.fx, W.db.reduceMotion = "full", false
	if driverVig then V.mark(W, d.W.myKey) end
	if riderVig then V.give(W) W.db.vigSeen = true end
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
	local thanks = drawn(r, FX, "fx\\ad_thanks_")
	W.ride = nil
	T.clean(w)
	local function one(t) return t.gold and (t.violet and "both" or "gold") or (t.violet and "violet" or "none") end
	return one(portal) .. " " .. one(arrival) .. " " .. one(thanks)
end

test("fx.after_dark gold: a VIG driver gives gold, an ordinary driver violet", function()
	eq(rideTints(true, false), "gold gold none", "portal, arrival, and no thanks")
	eq(rideTints(false, false), "violet violet none", "an ordinary rider with an ordinary driver: violet everywhere")
end)

test("fx.after_dark gold: a VIG rider with an ordinary driver: gold arrival, violet portal", function()
	eq(rideTints(false, true), "violet gold none", "portal follows the driver")
end)

test("fx.after_dark gold: the warlock's portal follows the driver, not the rider", function()
	for _, case in ipairs({ { driver = true, rider = false, want = "gold" }, { driver = false, rider = true, want = "violet" } }) do
		local w = T.newWorld()
		local r = T.rider(w, TESTCHAR)
		w:addBot(CAL, { spot = "Orgrimmar", class = "WARLOCK" })
		T.settle(w)
		local W, P = r.W, r.W.Plates
		W.db.fx, W.db.reduceMotion = "full", false
		if case.driver then V.mark(W, CAL) end
		if case.rider then V.give(W) W.db.vigSeen = true end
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

test("fx.after_dark gold: a ride milestone is gold for a VIG rider", function()
	local w, r = rider()
	local W, UI = r.W, r.W.UI
	-- (3.0.0) said in the open window, with a small medal: gold, or as every milestone's
	UI.Toggle(true)
	w:advance(3)
	local function gold()
		UI.Celebrate("first_ride")
		w:advance(1)
		local line = UI.state.pop
		ok(line and line:IsShown(), "it is said")
		local g = line.data.gold
		r:clickOn(line.x)
		w:advance(1)
		return g == true
	end
	eq(gold(), false, "ordinary rider")
	V.give(W)
	W.db.vigSeen = true
	eq(gold(), true, "VIG rider: gold")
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
-- (3.0.0) After a ride no card comes over the game any more: the Done page says that it is over
---------------------------------------------------------------------------

local up = assert(loadfile(T.dir .. "/lib/by_itself.lua"))(T)

-- a ride that has just ended, for a rider whose Wuber is shut -> what of Wuber's came over the game in the ten seconds after ("" = nothing)
local function cameAfter(price, before, after)
	local stop = up.begin()
	local w, r = rider()
	local W = r.W
	if before then before(w, r) end
	W.ride = { id = "TH1", state = "arrived", arrivedAt = 1000, driver = CAL, driverKey = W.Key(CAL), price = price, paid = true }
	W.Fire("RIDE", W.ride)
	w:advance(8) -- (the landing's own effect and note)
	local seen = up.watch(r)
	W.ride.state = "done"
	W.Fire("RIDE", W.ride)
	seen.advance(w, 2)
	if after then after(w, r) end
	seen.advance(w, 8)
	eq(#r:findText("Thanks for riding"), 0, "no words of thanks")
	W.ride = nil
	T.clean(w)
	stop()
	return seen.new()
end

test("fx.after_dark thanks: nothing comes over the game after a ride, paid or free", function()
	eq(cameAfter(5000), "", "a paid ride")
	eq(cameAfter(0), "", "a ride at no charge")
end)

test("fx.after_dark thanks: nothing after a fight either", function()
	eq(cameAfter(5000, function(w, r) w:enterCombat(r) end, function(w, r) w:leaveCombat(r) end), "", "the ride ended in a fight")
end)

test("fx.after_dark thanks: nothing with Reduce motion, in Calm or for a VIG rider", function()
	eq(cameAfter(5000, function(_, r) r.W.db.reduceMotion = true end), "", "Reduce motion")
	eq(cameAfter(5000, function(_, r) r.W.db.fx = "light" end), "", "Calm")
	eq(cameAfter(5000, function(_, r) V.give(r.W) r.W.db.vigSeen = true end), "", "a VIG")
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
