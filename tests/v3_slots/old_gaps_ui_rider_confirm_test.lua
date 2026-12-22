-- Cases taken out of tests/r52/gaps_ui_rider_confirm_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local KEY = "mia runner"

-- a fresh rider who has settled, and Mia in the driver list (injected as the suite's other card tests do)
local function setup(opts, over)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, opts)
	w:advance(15)
	local d = { name = "Mia Runner", key = KEY, dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	for k, v in pairs(over or {}) do d[k] = v end
	r.W.drivers = r.W.drivers or {}
	r.W.drivers[d.key] = d
	-- Mia must be a player in the fake world: a whisper to nobody is answered "No player named" and Net drops her from the list (Net/Rides.lua:130)
	w:addBot(d.name)
	return w, r, d
end

local function open(w, r, key)
	T.openConfirm(r, key or KEY) -- loads the UI first (needUI), then Show and the splash
	w:advance(1)
	return r.W.UI.state.screens.confirm
end

local function has(r, text) return #r:findText(text, nil, true) > 0 end

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: aboutLines - first ride, the usual-fare line needs 3 drivers and uses a 100 copper band, crew line", function()
	local w, r = setup()
	local W = r.W
	W.DriversSorted = nil -- the plain W.drivers path (Kit.lua:271), so the list is exactly the drivers set here
	local Mod = W.Mod("UI.Rider.Confirm")
	local d = W.UI.Driver(KEY)
	local short = d.short
	-- alone to Undercity: no fare line (fewer than 3 prices)
	local lines = Mod.aboutLines(d)
	eq(#lines, 2, "first ride and crew only")
	eq(lines[1], "Your first ride with " .. short, "first ride") -- Confirm.lua:860
	eq(lines[2], "Their crew clicks the portal", "a full crew") -- Confirm.lua:882
	-- three to Undercity: Mia is the median
	local t = r.env.GetTime()
	W.drivers["bea jones"] = { name = "Bea Jones", key = "bea jones", dest = "Undercity", price = 4000, state = "open", team = 3, service = "B", heard = t }
	W.drivers["cal brown"] = { name = "Cal Brown", key = "cal brown", dest = "Undercity", price = 6000, state = "open", team = 3, service = "C", heard = t }
	lines = Mod.aboutLines(W.UI.Driver(KEY))
	eq(lines[2], "The usual fare to Undercity (50s)", "the median fare is the usual") -- Confirm.lua:871-874
	eq(Mod.aboutLines(W.UI.Driver("bea jones"))[2], "10s under the usual 50s to Undercity", "cheaper: under") -- Confirm.lua:876
	eq(Mod.aboutLines(W.UI.Driver("cal brown"))[2], "10s over the usual 50s to Undercity", "dearer: over") -- Confirm.lua:878
	-- the boundary: 99 copper off the usual is the usual, 100 is not
	W.drivers["cal brown"].price = 5099
	eq(Mod.aboutLines(W.UI.Driver("cal brown"))[2], "The usual fare to Undercity (50s)", "99 copper over: still the usual") -- Confirm.lua:873 (< 100)
	W.drivers["cal brown"].price = 5100
	eq(Mod.aboutLines(W.UI.Driver("cal brown"))[2], "1s over the usual 50s to Undercity", "100 copper over: over") -- Confirm.lua:873, 878
	-- a crew of one
	W.drivers[KEY].team = 1
	lines = Mod.aboutLines(W.UI.Driver(KEY))
	eq(lines[#lines], "Bring friends to click the portal", "an incomplete crew: bring friends") -- Confirm.lua:882
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: againLine counts the kept trips with this driver (by key or by name); junk entries and nil are skipped", function()
	local w, r = setup()
	local W = r.W
	local Mod = W.Mod("UI.Rider.Confirm")
	local d = W.UI.Driver(KEY)
	W.db.rides = nil
	eq(Mod.againLine(d), nil, "no trips table: no line") -- Confirm.lua:840
	W.db.rides = { "junk", 7, {}, { driverKey = "somebody else" }, { driver = false } }
	eq(Mod.againLine(d), nil, "junk and other drivers' trips do not count")
	W.db.rides = { { driverKey = KEY, dest = "Undercity" } }
	eq(Mod.againLine(d), "2nd ride with " .. d.short, "one kept trip: this is the 2nd") -- Confirm.lua:852
	W.db.rides = { { driverKey = KEY }, { driver = "Mia Runner" }, { driver = "Mia Runner", driverKey = "x" } }
	eq(Mod.againLine(d), "4th ride with " .. d.short, "a trip is matched by key or by the name's key; each trip counts once") -- Confirm.lua:842
	local many = {}
	for i = 1, 11 do many[i] = { driverKey = KEY } end
	W.db.rides = many
	eq(Mod.againLine(d), "12th ride with " .. d.short, "11 trips: the 12th, not the 12st") -- Kit.lua ordinal: 11-13 take th
	eq(Mod.againLine(nil), nil, "no driver")
	eq(Mod.againLine({ name = "No Key" }), nil, "a driver without a key")
	eq(Mod.aboutLines(d)[1], "12th ride with " .. d.short, "the About card uses the same count") -- Confirm.lua:860
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: a returning rider's card says the Nth ride and the About card drops its own first line", function()
	local w, r = setup()
	r.W.db.rides = { { driverKey = KEY, dest = "Undercity" }, { driverKey = KEY, dest = "Undercity" } }
	open(w, r)
	local short = r.W.UI.Driver(KEY).short
	ok(has(r, "3rd ride with " .. short), "the card says the 3rd ride (" .. T.list(r:visibleTexts()):sub(1, 500) .. ")") -- Confirm.lua:482-483
	local n = 0
	for _, t in ipairs(r:visibleTexts()) do if t:find("ride with " .. short, 1, true) then n = n + 1 end end
	eq(n, 1, "said once: the About card leaves its first line out when the chip says it") -- Confirm.lua:939
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: folded the sheet sits at 100..168, unfolded at 62 with no grab handle", function()
	local w, r = setup()
	local s = open(w, r)
	ok(not s.wide, "control: folded")
	ok(s.cardTop >= 100 and s.cardTop <= 168, "folded sheet top: " .. tostring(s.cardTop)) -- Confirm.lua:124
	ok(s.card.grab:IsShown(), "the grab handle shows folded")
	T.clean(w)
	local w2 = T.newWorld()
	local r2 = T.rider(w2, T.TESTCHAR, { spot = "Orgrimmar" })
	r2.wide = true
	w2:advance(15)
	r2.W.drivers = r2.W.drivers or {}
	r2.W.drivers[KEY] = { name = "Mia Runner", key = KEY, dest = "Undercity", price = 5000, state = "open", team = 3, service = "Mia's Rides", heard = r2.env.GetTime() }
	r2.W.UI.Show("confirm", KEY)
	w2:advance(3)
	local s2 = r2.W.UI.state.screens.confirm
	ok(s2.wide, "control: unfolded")
	eq(s2.cardTop, 62, "unfolded: the sheet starts under the back and route row") -- Confirm.lua:115, 124
	ok(not s2.card.grab:IsShown(), "no grab handle unfolded") -- Confirm.lua:1122
	T.clean(w2)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: finding screen - waiting line, countdown clamps to 0 and to the limit, a whisper-only request waits 120 s", function()
	local w, r = setup()
	local W = r.W
	local t = r.env.GetTime()
	W.ride = { id = "r9", driver = "Mia Runner", driverKey = KEY, dest = "Undercity", price = 5000, state = "requesting", at = t }
	W.Fire("RIDE")
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.RefreshNow()
	local s = W.UI.state.screens.finding
	ok(has(r, "Finding your driver"), "the title (" .. T.list(r:visibleTexts()):sub(1, 400) .. ")") -- Confirm.lua:726
	ok(has(r, "Waiting for Mia to accept..."), "who it waits for") -- Confirm.lua:771
	ok(has(r, "Cancel request"), "the Cancel request pill") -- Confirm.lua:777
	local left = tonumber((s.left:GetText() or ""):match("^(%d+) s$"))
	ok(left and left > 0 and left <= 40, "a countdown of at most 40 s: " .. tostring(s.left:GetText())) -- Kit.lua:63, Confirm.lua:795
	-- long past the limit: the bar is at its floor and the text says 0 s
	W.ride.at = r.env.GetTime() - 100
	s.frameTick()
	eq(s.left:GetText(), "0 s", "past the limit: 0 s") -- Confirm.lua:793
	eq(s.fill:GetWidth(), 4, "the bar keeps its 4 px floor") -- Confirm.lua:794
	-- a request time in the future (clock skew): never more than the limit
	W.ride.at = r.env.GetTime() + 50
	s.frameTick()
	eq(s.left:GetText(), "40 s", "a future time is capped at the limit")
	eq(s.fill:GetWidth(), 260, "a full bar")
	-- no request time at all
	W.ride.at = nil
	s.frameTick()
	eq(s.left:GetText(), "40 s", "no time: the full limit")
	-- a request that goes by whisper waits 120 s
	W.ride.noAddon = true
	s.frameTick()
	eq(s.left:GetText(), "120 s", "whisper-only: 120 s (FAB-08)") -- Confirm.lua:791
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: rider level chip - hidden below Bronze, clamped to the top level, hidden in Simple mode", function()
	local w, r = setup()
	local W = r.W
	local c = W.UI.TierChip(r.env.UIParent)
	c:SetPoint("CENTER", r.env.UIParent, "CENTER")
	W.TierName = function(t) return "Tier" .. t end
	W.Tier = function() return 0 end
	c:Update()
	ok(not c:IsShown(), "no rides yet: no chip") -- Confirm.lua:667
	W.Tier = function() return nil end
	c:Update()
	ok(not c:IsShown(), "no answer: no chip")
	W.Tier = function() return -4 end
	c:Update()
	ok(not c:IsShown(), "a negative level: no chip") -- Confirm.lua:666 (clamp 0..3)
	W.Tier = function() return 2.7 end
	c:Update()
	ok(c:IsShown(), "level 2 shows")
	ok(#r:findText("Tier2 rider", true, true) > 0, "the chip says '<name> rider' with the floor of the level") -- Confirm.lua:672
	W.Tier = function() return 9 end
	c:Update()
	ok(#r:findText("Tier3 rider", true, true) > 0, "above the top level: the top level") -- Confirm.lua:666
	T.clean(w)
	local w2 = T.newWorld()
	local r2 = T.rider(w2, T.TESTCHAR, { simple = true })
	w2:advance(15)
	local c2 = r2.W.UI.TierChip(r2.env.UIParent)
	r2.W.Tier = function() return 3 end
	c2:Update()
	ok(not c2:IsShown(), "Simple mode never shows the level chip") -- Confirm.lua:661
	T.clean(w2)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.confirm: Simple mode - no dial and no About card on the booking card", function()
	local w, r = setup({ simple = true })
	local s = open(w, r)
	ok(not s.dial:IsShown(), "no Fly or summon dial in Simple mode") -- Confirm.lua:536 (adv false)
	local side = r.W.Mod("UI.Rider.Confirm").side
	ok(not (side.about and side.about:IsShown()), "no About this driver card") -- Confirm.lua:1038
	ok(has(r, "Request summon \194\183 50s"), "booking still works (" .. T.list(r:visibleTexts()):sub(1, 400) .. ")")
	T.clean(w)
end)

-- (taken out of "a driver whose place you already stand in is not bookable", which keeps the promise)
test("ui.rider.confirm: a driver whose place you already stand in: no route header and no route on the map", function()
	local w, r = setup({ spot = "Orgrimmar" }, { dest = "Orgrimmar" })
	local s = open(w, r)
	ok(not s.route:IsShown(), "no 'Orgrimmar > Orgrimmar' route header")
	eq(s.map.routeDest, nil, "no route on the map, no portal pin")
	T.clean(w)
end)

-- (taken out of "a held raincheck shows what it covers", which keeps the promise)
test("ui.rider.confirm: with a raincheck its row stands where how-you-pay stood", function()
	local w, r = setup()
	r.W.Raincheck.ForDriver = function() return "rc1", 3000 end
	local s = open(w, r)
	ok(s.rc:IsShown(), "the raincheck row shows")
	ok(not s.pay:IsShown(), "how-you-pay steps aside while it does")
	T.clean(w)
end)
