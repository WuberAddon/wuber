-- The no-pressure guard of 2.9.0 GLOW UP (brief section 1 and 8): a ride with no tip is mentioned to nobody. A whole paid
-- ride with tip 0, with GLOW UP on, at bars 0 and again at bars 8, against the same ride with the feature absent (riders
-- treat the driver as older, the driver sends no field 30 and has no glow): what each side's screen newly shows during the
-- ride, its chat lines, its sounds and its sent messages are the same; the bars and the clocks are untouched; no RIDE_GLOW,
-- no DRIVE_GLOW; and no shown string holds a word of section 10.
-- (What a lit driver's own console showed BEFORE the ride, the chip, is the glow's standing look, not news of this ride:
-- the screens are compared by what appears during the ride.)
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local SECTION10 = { "GLOW UP", "GLOWING", "BLAZING", "SUPERNOVA", "tipped ride", "Your tip took", "Your tip keeps", "Riders have been tipping",
	"Cooled to", "is resting", "burned out" }
local function glowWord(s)
	for _, w in ipairs(SECTION10) do if s:find(w, 1, true) then return w end end
	if s:find("%f[%w]LIT%f[%W]") then return "LIT" end
	return nil
end

local function set(list)
	local out = {}
	for _, s in ipairs(list or {}) do out[tostring(s)] = true end
	return out
end
local function newSince(base, now)
	local out = {}
	for s in pairs(now) do if not base[s] then out[#out + 1] = s end end
	table.sort(out)
	return out
end
local function copy(list)
	local out = {}
	for i, v in ipairs(list or {}) do out[i] = type(v) == "table" and (v.text or v[1] or v.path or v.file or tostring(i)) or tostring(v) end
	return out
end

local function run(bars, absent)
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	local fired = { ride = 0, drive = 0 }
	if absent then
		d.W.VERSION = "2.9.0"
		r.W.GLOW.VER = "99.0.0" -- (every rider piece is gated on it: the driver reads as older)
		if type(r.W.FX) == "table" then r.W.FX.OnGlow = nil end
		d.W.Drive.GlowWire = function() return nil end
		d.W.Drive.GlowInfo = function() return { tier = 0, bars = 0 } end
	else
		d.W.VERSION = "2.9.0"
		if bars > 0 then
			local now = d.env.time and d.env.time() or 0
			d.W.Char().glow = { bars = bars, road = 0, seen = now, top = d.W.GlowTier(bars), novas = 0 }
		end
	end
	T.settle(w) T.goOnline(d) w:advance(5)
	r.W.Listen("RIDE_GLOW", function() fired.ride = fired.ride + 1 end)
	d.W.Listen("DRIVE_GLOW", function() fired.drive = fired.drive + 1 end)
	local glowBefore = d.W.Char().glow and { bars = d.W.Char().glow.bars, road = d.W.Char().glow.road, nova = d.W.Char().glow.nova }
	local base = { r = set(r:visibleTexts()), d = set(d:visibleTexts()) }
	local seen = { r = {}, d = {} }
	local function look()
		for _, s in ipairs(r:visibleTexts()) do seen.r[s] = true end
		for _, s in ipairs(d:visibleTexts()) do seen.d[s] = true end
	end
	local chatR, chatD = #(r.chatLines or {}), #(d.chatLines or {})
	local sndR, sndD = #(r.sounds or {}), #(d.sounds or {})
	local sentR, sentD = r.sent or 0, d.sent or 0
	local DR = d.W.Drive
	DR.SetOpt("autoTrade", false)
	r.W.db.autoAccept = false
	r.W.db.tipPct = 0
	r.W.RequestRide("anita lift")
	w:advance(1) look()
	T.take(d)
	w:advance(1) look()
	r.W.UI.Toggle(true) w:advance(2.5) look()
	r:clickText("Accept invite") w:advance(1) look()
	DR.Do("CAST", TESTCHAR) w:advance(1) look()
	w:summon(d, TESTCHAR) w:advance(1) look()
	r:clickText("Accept summon") w:advance(3) look()
	local fare = r.W.ride and r.W.ride.price or 0
	w:openTrade(d, r) w:advance(0.5) look()
	w:tradeMoney(r, fare) w:tradeAccept(d) w:tradeAccept(r)
	for _ = 1, 8 do w:advance(0.5) look() end
	local out = {
		paid = r.W.ride and r.W.ride.paid ~= nil,
		tip = (r.W.ride and r.W.ride.paidSoFar or 0) - fare,
		rTexts = newSince(base.r, seen.r), dTexts = newSince(base.d, seen.d),
		rChat = copy({ unpack(r.chatLines or {}, chatR + 1) }), dChat = copy({ unpack(d.chatLines or {}, chatD + 1) }),
		rSnd = copy({ unpack(r.sounds or {}, sndR + 1) }), dSnd = copy({ unpack(d.sounds or {}, sndD + 1) }),
		rSent = (r.sent or 0) - sentR, dSent = (d.sent or 0) - sentD,
		fired = fired, glowBefore = glowBefore,
		glowAfter = d.W.Char().glow and { bars = d.W.Char().glow.bars, road = d.W.Char().glow.road, nova = d.W.Char().glow.nova },
		rideGlow = r.W.ride and r.W.ride.glow,
		all = {},
	}
	for s in pairs(seen.r) do out.all[#out.all + 1] = s end
	for s in pairs(seen.d) do out.all[#out.all + 1] = s end
	for _, s in ipairs(out.rChat) do out.all[#out.all + 1] = s end
	for _, s in ipairs(out.dChat) do out.all[#out.all + 1] = s end
	T.clean(w)
	return out
end

local function same(a, b, what)
	eq(table.concat(a, " || "), table.concat(b, " || "), what)
end

for _, bars in ipairs({ 0, 8 }) do
	test("glow rider: no pressure: a tip-0 ride at bars " .. bars .. " says, plays and sends what it does with GLOW UP absent", function()
		local on = run(bars, false)
		local off = run(bars, true)
		eq(on.paid, true, "control: the ride was paid")
		eq(on.tip, 0, "control: no tip")
		eq(off.paid, true, "control: paid with the feature absent too")
		ok(#on.rTexts >= 3 and #on.dTexts >= 1, "control: the screens were read (" .. #on.rTexts .. " rider and " .. #on.dTexts .. " driver strings)")
		same(on.rTexts, off.rTexts, "the rider's screens show the same new strings")
		same(on.dTexts, off.dTexts, "the driver's screens show the same new strings")
		same(on.rChat, off.rChat, "the rider's chat lines")
		same(on.dChat, off.dChat, "the driver's chat lines (bell lines)")
		same(on.rSnd, off.rSnd, "the rider's sounds")
		same(on.dSnd, off.dSnd, "the driver's sounds")
		eq(on.rSent, off.rSent, "the rider sent as many messages")
		eq(on.dSent, off.dSent, "the driver sent as many messages")
		eq(on.fired.ride, 0, "no RIDE_GLOW")
		eq(on.fired.drive, 0, "no DRIVE_GLOW")
		eq(on.rideGlow, nil, "no r.glow")
		if bars > 0 then
			ok(on.glowBefore and on.glowAfter, "control: the driver's glow is saved")
			eq(on.glowAfter.bars, on.glowBefore.bars, "the bars are untouched")
			eq(on.glowAfter.nova, on.glowBefore.nova, "no SUPERNOVA clock")
			ok((on.glowAfter.road or 0) >= (on.glowBefore.road or 0), "the road clock was not reset by the ride")
		else
			eq(on.glowAfter and on.glowAfter.bars or 0, 0, "still not lit")
		end
		for _, s in ipairs(on.rTexts) do eq(glowWord(s), nil, "a rider string holds a GLOW UP word: " .. s) end
		for _, s in ipairs(on.dTexts) do eq(glowWord(s), nil, "a driver string holds a GLOW UP word: " .. s) end
		for _, s in ipairs(on.rChat) do eq(glowWord(s), nil, "a rider chat line holds a GLOW UP word: " .. s) end
		for _, s in ipairs(on.dChat) do eq(glowWord(s), nil, "a driver chat line holds a GLOW UP word: " .. s) end
	end)
end
