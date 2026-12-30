-- (3.0.0) A driver on a client in another language, whole: real clients, the channel, the ride and a crew. The names alone:
-- place_grid_test.lua. The driver stands at the service gate of Stratholme or out in an old zone, where the rider read "Unknown".
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local G = dofile(T.dir .. "/lib/place_grid.lua")(T)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local ANITA, BEA, CAL, RIDER = T.ANITA, "Bea Jones", "Cal Brown", T.TESTCHAR
local GATE = { mapID = 1423, x = 0.415, y = 0.170, zone = "Eastern Plaguelands", sub = "" }
local FIELD = { mapID = 1446, x = 0.7, y = 0.7, zone = "Tanaris", sub = "" }
local HYJAL = { mapID = 2482, x = 0.3, y = 0.3, zone = "Mount Hyjal", sub = "" }
local BARROW = { mapID = 1452, x = 0.498, y = 0.472, zone = "Winterspring", sub = "" }
local SUMMIT = { mapID = 2482, x = 0.898, y = 0.327, zone = "Mount Hyjal", sub = "" }

local function ride(lang, spot, want, to, typed)
	local w = T.newWorld()
	w:setLocale(lang)
	local d = T.driver(w, ANITA, { spot = spot })
	w:setLocale(to)
	local r = T.rider(w, RIDER, { spot = "Ratchet" })
	T.settle(w)
	r.W.db.autoAccept = false
	if typed then d.W.Drive.SetDest(typed) end
	T.goOnline(d)
	w:advance(5)
	local key = r.W.Key(ANITA)
	local row = r.W.drivers[key]
	ok(row, "the rider hears the driver")
	eq(row.dest, want, lang .. " driver, " .. to .. " rider" .. (typed and ', typed "' .. typed .. '"' or ""))
	eq(d.W.Drive.ChosenMismatch(), nil, "the console sees no other place in it")
	for _, e in ipairs(w:messages("D", ANITA)) do ok(not e.text:find("[\128-\255]"), "nothing broken travels: " .. e.text) end
	r.W.RequestRide(key)
	w:advance(1)
	T.take(d)
	w:advance(1)
	ok(d.W.Drive.customers[r.W.Key(RIDER)], "the driver has the rider in the queue")
	r.W.UI.Toggle(true)
	w:advance(2.5)
	eq(T.rideState(r) ~= nil, true, "a ride is on")
	T.clean(w)
end
test("300 place ride: a driver at the service gate of Stratholme, in Russian, French, Chinese and English, is asked for a ride there", function()
	G.with(function()
		ride("ruRU", GATE, "Stratholme", "enUS")
		ride("frFR", GATE, "Stratholme", "enUS")
		ride("zhCN", GATE, "Stratholme", "deDE")
		ride("enUS", GATE, "Stratholme", "koKR")
		ride("ruRU", BARROW, "Barrow Deeps: Winterspring", "enUS")
		ride("enUS", SUMMIT, "Hyjal Summit", "deDE")
	end)
end)
test("300 place ride: a driver out in an old zone, and one who typed the zone in their own language", function()
	G.with(function()
		ride("ruRU", FIELD, "Tanaris", "enUS")
		ride("koKR", HYJAL, "Mount Hyjal", "enUS")
		ride("deDE", { mapID = 1423, x = 0.6, y = 0.6, zone = "Eastern Plaguelands", sub = "" }, "Eastern Plaguelands", "enUS", "Östliche Pestländer")
		ride("frFR", { mapID = 1423, x = 0.6, y = 0.6, zone = "Eastern Plaguelands", sub = "" }, "Eastern Plaguelands", "ruRU", "Maleterres de l'est")
		ride("enUS", GATE, "Stratholme", "enUS", "Strat UD")
	end)
end)

-- Two Warlocks of one crew at one spot, each in a language and a version of their own: one station in both windows
local NEW = "3.0.0" -- (the first version with these names; the copy under test may still carry the number before it)
local function crew(anaLang, beaLang, spot, tag)
	local w, c = H.NewWorld({}), {}
	local dir = tag and assert(release(tag))
	w.helperEvents = false
	w:addBot(CAL, { spot = spot, class = "MAGE" })
	for _, me in ipairs({ ANITA, BEA }) do
		w:setLocale(me == ANITA and anaLang or beaLang)
		local old = me == BEA and dir
		c[me] = w:addClient(me, { spot = spot, class = "WARLOCK", shards = 10, addonDirs = old and { Wuber = dir } or nil, version = not old and NEW or nil,
			saved = { Wuber = { chars = { [me:lower()] = { wizard = true, price = 50000,
				crew = { { name = me == ANITA and BEA or ANITA, role = "lock", app = true }, { name = CAL, role = "helper", app = false } }, captain = me == BEA and ANITA or "" } } } } })
	end
	w:group({ ANITA, BEA, CAL })
	w:advance(3)
	ok(c[ANITA].W.Drive.SetOpen(true), "the crew opens")
	w:advance(60)
	-- (two copies of 2.9.9 in two languages see two stations there: nothing this side sends can mend that in the older window)
	for _, who in ipairs(tag and anaLang ~= beaLang and { ANITA } or { ANITA, BEA }) do
		local d = c[who]
		local names = {}
		for _, st in ipairs(d.W.Drive.Stations()) do names[#names + 1] = st.place end
		eq(#names, 1, who .. " (" .. anaLang .. " and " .. beaLang .. (tag and ", " .. tag or "") .. "): " .. table.concat(names, ", "))
	end
	T.clean(w)
end
test("300 place ride: a crew in two languages at one spot is one station in both windows", function()
	G.with(function()
		crew("enUS", "ruRU", GATE)
		crew("deDE", "frFR", FIELD)
		crew("zhCN", "enUS", HYJAL)
		crew("deDE", "enUS", BARROW)
	end)
end)
test("300 place ride: a crew with a mate on 2.9.9 is one station in both windows, in English and in other languages", function()
	G.with(function()
		for _, spot in ipairs({ GATE, FIELD, "Undercity", BARROW, SUMMIT }) do
			crew("enUS", "enUS", spot, "v2.9.9")
			crew("deDE", "deDE", spot, "v2.9.9")
			crew("enUS", "deDE", spot, "v2.9.9")
		end
	end)
end)
