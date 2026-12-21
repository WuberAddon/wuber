-- Tests of the rider screens (Wuber/UI/Rider/*.lua) in another language: the words they show go through the
-- localisation framework (Core/Locale.lua, keys from docs/localisation/KEYS.md), so a client whose language has a
-- translation reads it on screen, and an English client reads the English byte for byte.
-- A made-up German pack marks each translated key with "[de] ", so the test sees which words came through W.L. The
-- client reads German from the start (harness option locale), and the pack is put into Locales/deDE.lua as the
-- client loads it (harness option rewrite), so words set when a screen is built are covered as in the game.
-- Loaded by tests/run.lua (every folder of tests/ is found by name) with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- the keys this test reads on screen, each shown as "[de] <English>"
local KEYS = {
	-- Home (the empty list), Cards (a driver's card), Confirm (the booking card), Booking (the fly-or-summon dial)
	"No drivers online", "Tell me when a driver opens", "More", "Ping drivers", "Why can't I see anyone?", "Fly", "Summon", "Favourite",
	-- ListBar (its words sit in a table the file fills as it loads)
	"Sort: Price", "Drivers set their own price and note. Wuber can't check them.",
	-- Confirm's waiting screen, Done (a cancelled ride)
	"Finding your driver", "Cancel request", "Ride cancelled",
	-- Trips
	"Trips", "Milestones", "Your trips", "No trips yet. Your first ride shows up here.",
	-- Wrapped's driver slide (a number goes into the words: W.Lf)
	"Best hour: %02d:00",
}

-- the made-up pack, added to the end of the German file as the client loads it
local function packSource()
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	for _, k in ipairs(KEYS) do lines[#lines + 1] = ("\tL[%q] = %q"):format(k, "[de] " .. k) end
	lines[#lines + 1] = "end"
	return table.concat(lines, "\n")
end

-- a rider whose game client reads German (the made-up pack above) from login
local function germanRider(w, name)
	local extra = packSource()
	local r = w:addClient(name or T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = "deDE", languageOn = true,
		allowMissing = not T.HAVE_UI,
		rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. extra end
			return nil
		end })
	T.settle(w)
	eq(r.W.Locale.Code(), "deDE", "the client plays in German")
	return r
end

local function shows(r, text)
	return #r:findText(text, false, true) > 0
end

local function seen(r)
	return table.concat(r:visibleTexts(), " | ")
end

test("locale rider: Home's empty list reads the client's language (title, Tell me when a driver opens, More, Ping drivers, Why can't I see anyone?)", function()
	local w = T.newWorld()
	local r = germanRider(w)
	if r.W.Char then r.W.Char().frontDoor = true end
	r.W.UI.Toggle(true)
	w:advance(3)
	if r.W.UI.EndCoach then r.W.UI.EndCoach(); w:advance(0.5) end
	r.W.UI.Show("home")
	w:advance(2)
	ok(shows(r, "[de] No drivers online"), "the empty title is translated (" .. seen(r) .. ")")
	ok(shows(r, "[de] Tell me when a driver opens"), "the main button is translated")
	ok(shows(r, "[de] More"), "the More link is translated")
	r:scrollIntoView(r.W.UI.state.screens.home.empty.more)
	w:advance(0.5)
	r:clickOn(r.W.UI.state.screens.home.empty.more)
	w:advance(0.5)
	ok(shows(r, "[de] Ping drivers"), "the Ping drivers button is translated")
	ok(shows(r, "[de] Why can't I see anyone?"), "the Why button is translated")
	T.clean(w)
end)

test("locale rider: the list bar, the booking card and its dial read the client's language", function()
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	T.goOnline(d, { price = 5000 })
	local r = germanRider(w)
	if r.W.Char then r.W.Char().frontDoor = true end
	r.W.db.listButtons = true -- (2.8.1) the Sort and Open now chips are off by default: the switch in Settings, Riding
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.Show("home")
	w:advance(2)
	local s = r.W.UI.state.screens.home
	if s and s.moreToggle and s.moreToggle:IsShown() then
		r:clickOn(s.moreToggle)
		w:advance(0.5)
	end
	ok(shows(r, "[de] Sort: Price"), "the list bar's sort pill is translated (" .. seen(r) .. ")")
	ok(shows(r, "[de] Drivers set their own price and note. Wuber can't check them."), "the list bar's line is translated")
	T.openConfirm(r, "anita lift")
	ok(shows(r, "[de] Favourite"), "the heart's word is translated (" .. seen(r) .. ")")
	ok(shows(r, "[de] Fly") and shows(r, "[de] Summon"), "the dial's two ends are translated")
	T.clean(w)
end)

test("locale rider: the waiting screen and a cancelled ride read the client's language", function()
	local w = T.newWorld()
	local r = germanRider(w)
	local W = r.W
	W.ride = { id = "r9", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "requesting", at = r.env.GetTime() }
	W.Fire("RIDE")
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.RefreshNow()
	ok(shows(r, "[de] Finding your driver"), "the waiting title is translated (" .. seen(r) .. ")")
	ok(shows(r, "[de] Cancel request"), "the cancel button is translated")
	W.ride.state = "cancelled"
	W.Fire("RIDE")
	w:advance(1)
	W.UI.RefreshNow()
	ok(shows(r, "[de] Ride cancelled"), "the cancelled title is translated (" .. seen(r) .. ")")
	T.clean(w)
end)

test("locale rider: Trips reads the client's language", function()
	local w = T.newWorld()
	local r = germanRider(w)
	if r.W.Char then r.W.Char().frontDoor = true end
	r.W.UI.Toggle(true)
	w:advance(1)
	r.W.UI.SelectTab("Trips")
	w:advance(1)
	r.W.UI.UpdateTrips()
	ok(shows(r, "[de] Trips"), "the page title is translated (" .. seen(r) .. ")")
	ok(shows(r, "[de] Milestones"), "the milestones heading is translated")
	ok(shows(r, "[de] No trips yet. Your first ride shows up here."), "the empty history line is translated")
	T.clean(w)
end)

test("locale rider: an English client reads the same English words on the same screens", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	eq(r.W.Locale.Code(), "enUS", "the test client plays in English")
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.Show("home")
	w:advance(2)
	ok(shows(r, "No drivers online"), "the empty title in English")
	eq(#r:findText("[de]", false, true), 0, "no made-up German shows")
	r.W.UI.SelectTab("Trips")
	w:advance(1)
	r.W.UI.UpdateTrips()
	ok(shows(r, "No trips yet. Your first ride shows up here."), "the empty history line in English")
	T.clean(w)
end)

test("locale rider: Wrapped's driver slide puts the best hour into the client's words (W.Lf), and English is unchanged", function()
	local w = T.newWorld()
	local r = germanRider(w)
	local Wrapped = r.W.Mod("UI.Rider.Wrapped")
	ok(Wrapped and Wrapped.Slides, "the Wrapped module")
	local function lines(rr)
		local out = {}
		for _, s in ipairs(rr) do for _, l in ipairs(s.lines or {}) do out[#out + 1] = l end end
		return table.concat(out, " | ")
	end
	local slides = Wrapped.Slides({ name = "May", rides = 4, places = 2, saved = 120, driver = { rides = 3, bestHour = 7 } })
	local text = lines(slides)
	ok(text:find("[de] Best hour: 07:00", 1, true), "the German words carry the hour (" .. text .. ")")
	local w2 = T.newWorld()
	local e = w2:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 100000, allowMissing = not T.HAVE_UI })
	T.settle(w2)
	local en = lines(e.W.Mod("UI.Rider.Wrapped").Slides({ name = "May", rides = 4, places = 2, saved = 120, driver = { rides = 3, bestHour = 7 } }))
	ok(en:find("Best hour: 07:00", 1, true) and not en:find("[de]", 1, true), "an English client reads Best hour: 07:00 (" .. en .. ")")
end)
