-- 2.6.3 step 10a: The empty Ride screen ("Seen earlier today", 24-hour strip, Watch again, minimap hover).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local TESTCHAR = T.TESTCHAR

local BASE = { "D", "1", "Ratchet", "1413", "500", "500", "5000", "Svc", "open", "1", "4", "", "2.3.4-dev", "", "0", "1", "", "1" }
local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i, v in ipairs(BASE) do f[i] = v end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 5000)
	f[9] = o.state or "open"
	f[11] = tostring(o.seats or 4)
	f[15] = tostring(o.queue or 0)
	f[18] = o.starter or "1"
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end

local function rider(w, opts)
	opts = opts or {}
	local saved = opts.saved or { Wuber = { coach = false, advanced = opts.advanced ~= false } }
	local r = T.rider(w, TESTCHAR, { screenW = 1365, screenH = 768, saved = saved })
	w:advance(15)
	if opts.advanced ~= false then r.W.SetAdvanced(true) end
	return r
end

test("10a empty ride: SeenToday reader: 1 driver is enough, 24h window, capped at 3, no names; RecentPlaces stays 2+", function()
	local w = T.newWorld()
	local r = rider(w)
	local DL = r.W.DriverList
	ok(type(DL.SeenToday) == "function", "W.DriverList.SeenToday exists")
	eq(#DL.SeenToday(r.env.time()), 0, "nobody seen: empty")

	beacon(w, "Org One", { dest = "Orgrimmar" })
	local list = DL.SeenToday(r.env.time())
	eq(#list, 1, "1 driver is enough for SeenToday")
	eq(list[1].place, "Orgrimmar", "place is Orgrimmar")
	eq(list[1].count, 1, "count is 1")
	eq(#DL.RecentPlaces(r.env.time()), 0, "RecentPlaces still requires 2+ drivers")

	beacon(w, "Org Two", { dest = "Orgrimmar" })
	beacon(w, "Bb One", { dest = "Booty Bay" })
	r.W.db.seenDrivers["org one"].at = r.env.time() - 3600
	r.W.db.seenDrivers["org two"].at = r.env.time() - 2400 -- 40 min ago
	r.W.db.seenDrivers["bb one"].at = r.env.time() - 600 -- 10 min ago

	list = DL.SeenToday(r.env.time())
	eq(#list, 2, "two places")
	eq(list[1].place, "Booty Bay", "most recent first")
	eq(list[1].count, 1, "Booty Bay count 1")
	eq(list[2].place, "Orgrimmar", "second is Orgrimmar")
	eq(list[2].count, 2, "Orgrimmar count 2")
	eq(list[2].ago, 2400, "Orgrimmar ago is latest driver (40 min)")

	-- Older than 24h: excluded from SeenToday
	r.W.db.seenDrivers["bb one"].at = r.env.time() - 86401
	list = DL.SeenToday(r.env.time())
	eq(#list, 1, "older than 24h excluded")

	-- Hidden and unlisted excluded
	r.W.HideDriver("org two", true)
	list = DL.SeenToday(r.env.time())
	eq(list[1].count, 1, "hidden driver excluded")
	r.W.HideDriver("org two", false)
	beacon(w, "Opt Out", { dest = "Ratchet", starter = "0" })
	list = DL.SeenToday(r.env.time())
	eq(#list, 1, "unlisted driver excluded")

	-- Cap at 3 places and no driver names in returned entries
	for _, p in ipairs({ "Undercity", "Gadgetzan", "Thunder Bluff", "Stormwind City" }) do
		beacon(w, p .. " Driver", { dest = p })
	end
	list = DL.SeenToday(r.env.time())
	eq(#list, 3, "capped at 3 places")
	for _, e in ipairs(list) do
		for k in pairs(e) do
			ok(k == "place" or k == "count" or k == "ago", "only place/count/ago: " .. tostring(k))
		end
	end

	-- Pluralization check n = 1, 2, 5, 21
	eq(r.W.Plural(1, "%d driver", "%d drivers"), "1 driver", "n=1")
	eq(r.W.Plural(2, "%d driver", "%d drivers"), "2 drivers", "n=2")
	eq(r.W.Plural(5, "%d driver", "%d drivers"), "5 drivers", "n=5")
	eq(r.W.Plural(21, "%d driver", "%d drivers"), "21 drivers", "n=21")
	T.clean(w)
end)

test("10a empty ride: minimap hover at zero drivers names place seen earlier, or stays as today without one", function()
	local w = T.newWorld()
	local r = rider(w)
	local mm = r.env.WuberMinimapButton
	ok(mm and H.visible(mm), "minimap button visible")

	-- Without any seen-earlier row: stays as today ("0 drivers open now")
	r:hoverOn(mm)
	local card = r.env.WuberTip
	local line1 = card and card.lines and card.lines[1] and card.lines[1]:GetText() or ""
	ok(line1:find("0 drivers open now", 1, true), "without seen row stays as today: " .. tostring(line1))
	r:moveMouse(0, 0)

	-- With a seen-earlier row at zero drivers: names the place
	beacon(w, "Org One", { dest = "Orgrimmar", price = 5000 })
	w:advance(200)
	r.W.db.seenDrivers["org one"].at = r.env.time() - 600
	r:hoverOn(mm)
	card = r.env.WuberTip
	line1 = card and card.lines and card.lines[1] and card.lines[1]:GetText() or ""
	eq(line1, "No driver open. Seen earlier: Orgrimmar.", "hover names place seen earlier")
	r:moveMouse(0, 0)

	-- With an open driver: stays as today ("1 driver open now")
	beacon(w, "Live One", { dest = "Ratchet", price = 5000 })
	r:hoverOn(mm)
	card = r.env.WuberTip
	line1 = card and card.lines and card.lines[1] and card.lines[1]:GetText() or ""
	ok(line1:find("1 driver open now", 1, true), "with open driver stays as today: " .. tostring(line1))
	r:moveMouse(0, 0)
	T.clean(w)
end)
