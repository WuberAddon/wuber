-- Cases taken out of tests/locale/rounds_t_test.lua when version 3 was split up: they look at the screens of the part "trips" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a client whose game and Wuber are in loc (nil: English)
local function client(loc, opts0)
	local w = T.newWorld()
	local opts = { spot = "Orgrimmar", class = "WARLOCK", money = 100000, shards = 20, allowMissing = not T.HAVE_UI }
	for k, v in pairs(opts0 or {}) do opts[k] = v end
	if loc then
		w:setLocale(loc)
		opts.locale = loc
		opts.saved = { Wuber = { languageTest = true } }
		local prep = opts.prepare
		opts.prepare = function(env) env.GetLocale = function() return loc end if prep then prep(env) end end
	end
	local c = w:addClient(opts.name or "Lockale", opts)
	T.settle(w)
	eq(c.W.Locale.Code(), loc or "enUS", "the language Wuber shows")
	return w, c
end

-- the Trips tab with n paid rides; -> the count over the list
local function tripCount(loc, n)
	local w, c = client(loc, { class = "MAGE" })
	local W = c.W
	W.db.rides = {}
	for i = 1, n do W.db.rides[i] = { at = 1700000000 + i * 100, driver = "Anita Lift", dest = "Orgrimmar", price = 50000 } end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Trips")
	w:advance(1)
	W.UI.UpdateTrips()
	local text = W.UI.trips.hCount:GetText()
	T.clean(w)
	return text
end

test("locale rounds t: the Trips count says trips in the shown language, with its plural", function()
	eq(tripCount("deDE", 11), "11 Fahrten", "German")
	eq(tripCount("deDE", 1), "1 Fahrt", "German, one")
	eq(tripCount("frFR", 11), "11 trajets", "French")
	eq(tripCount("ruRU", 11), "11 поездок", "Russian, many")
	eq(tripCount("ruRU", 3), "3 поездки", "Russian, few")
	eq(tripCount("ptBR", 2), "2 viagens", "Portuguese")
	eq(tripCount(nil, 11), "11 trips", "English as before")
	eq(tripCount(nil, 1), "1 trip", "English, one, as before")
end)

test("locale rounds t: Trips' time saved writes hours and minutes in the shown language; English keeps 1h 50m", function()
	local want = { deDE = "1 Std. 50 Min.", frFR = "1 h 50 min", ruRU = "1 ч 50 мин", esES = "1 h 50 min" }
	for _, loc in ipairs({ "deDE", "frFR", "ruRU", "esES" }) do
		local w, c = client(loc)
		eq(c.W.UI.TripsHM(110 * 60), want[loc], loc .. ": 1 hour 50")
		eq(c.W.UI.TripsHM(42 * 60), (loc == "deDE" and "42 Min.") or (loc == "ruRU" and "42 мин") or "42 min", loc .. ": 42 minutes")
		T.clean(w)
	end
	local w, c = client(nil)
	eq(c.W.UI.TripsHM(110 * 60), "1h 50m", "English: as before")
	eq(c.W.UI.TripsHM(42 * 60), "42m", "English: minutes as before")
	T.clean(w)
end)
