-- Wave 4 of the localisation round, rider screens (Wuber/UI/Rider/*, Moments, Bird, InFlight, FlightPins):
--   1. place names in the client's language, display only: a German client reads the client's own map name of a city
--      or zone on the booking card, the English client reads the same bytes as before, and what is sent and saved
--      is still the English name;
--   2. a button or pill whose words are longer in another language is as wide as its words (the old width is the least),
--      and the English client keeps every old size.
-- Loaded by tests/run.lua (tests/locale is found by folder) with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a made-up German pack: the given keys, each with its own long sentence
local function packSource(map)
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	for k, v in pairs(map) do lines[#lines + 1] = ("\tL[%q] = %q"):format(k, v) end
	lines[#lines + 1] = "end"
	return table.concat(lines, "\n")
end

-- opts.german: the client reads German from the start (the real deDE words, plus the extra pack when given)
local function client(w, opts)
	opts = opts or {}
	local o = { spot = "Orgrimmar", class = "MAGE", money = 100000, allowMissing = not T.HAVE_UI }
	if opts.german then
		local extra = opts.pack and packSource(opts.pack) or ""
		w:setLocale("deDE")
		o.locale = "deDE"
		o.languageOn = true
		o.prepare = function(env) env.GetLocale = function() return "deDE" end end
		o.rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. extra end
			return nil
		end
	end
	local r = w:addClient(T.TESTCHAR, o)
	T.settle(w)
	return r
end

local function seen(r) return table.concat(r:visibleTexts(), " | ") end

-- the bell pill of Home's list: as wide as its words; the English client keeps 214
test("locale k4 rider: Home's bell pill is as wide as its longer German words, 214 in English", function()
	local LONG = "Sag mir bitte sofort Bescheid, sobald ein Fahrer dorthin seine Fahrten \195\182ffnet"
	local function width(german)
		local w = T.newWorld()
		local d = T.driver(w, nil, { spot = "Barrens" })
		T.settle(w)
		T.goOnline(d, { price = 5000 })
		local r = client(w, { german = german, pack = { ["Tell me when one opens"] = LONG } })
		r.W.UI.Toggle(true)
		w:advance(3)
		r.W.UI.Show("home")
		w:advance(2)
		local s = r.W.UI.state.screens.home
		if s and s.moreToggle and s.moreToggle:IsShown() then
			r:clickOn(s.moreToggle)
			w:advance(0.5)
		end
		local chip = r:findText("The Barrens")
		if #chip == 0 then error("no place chip: " .. seen(r)) end
		r:clickText("The Barrens")
		w:advance(2)
		local hit = r:findText(german and LONG or "Tell me when one opens", false, true)
		if #hit == 0 then error("no bell: " .. seen(r)) end
		local b = r:clickable(hit[1])
		local wd = b:GetWidth()
		T.clean(w)
		return wd
	end
	eq(width(false), 214, "English: the old width")
	local de = width(true)
	ok(de > 214 and de <= 324, "German: wider than 214, inside the list (" .. tostring(de) .. ")")
end)

test("locale k4 rider: the booking card names a zone in the client's language; the ride keeps the English name", function()
	local function run(german)
		local w = T.newWorld()
		local d = T.driver(w, nil, { spot = "Barrens" })
		T.settle(w)
		T.goOnline(d, { price = 5000 })
		local r = client(w, { german = german })
		r.W.UI.Toggle(true)
		w:advance(3)
		T.openConfirm(r, "anita lift")
		local card = seen(r)
		local shown = r.W.PlaceLabel("The Barrens")
		-- the request goes out: what the ride keeps, and what the driver is sent, is the English name
		r:clickText(german and "^Beschw\195\182rung anfragen" or "^Request", { pattern = true })
		w:advance(2)
		local rv = r.W.Mod("UI.Kit").rideView()
		local dest = rv and rv.dest
		T.clean(w)
		return card, shown, dest
	end
	local en, enShown, enDest = run(false)
	local de, deShown, deDest = run(true)
	eq(enDest, "The Barrens", "English client: the ride's place")
	eq(deDest, "The Barrens", "German client: the ride's place stays the English name")
	eq(enShown, "The Barrens", "English client: the label is the English name")
	ok(en:find("The Barrens", 1, true), "English card names The Barrens (" .. en .. ")")
	ok(deShown ~= "The Barrens", "the German client has its own map name (" .. tostring(deShown) .. ")")
	ok(de:find(deShown, 1, true), "German card shows the client's name " .. tostring(deShown) .. " (" .. de .. ")")
	ok(not de:find("The Barrens", 1, true), "German card has no English place name (" .. de .. ")")
end)

-- sentences from three files name the same zone in the client's language: the toast of a watch (Home), the flight card's
-- tooltip words (Bird); what the watch saves is the English name
test("locale k4 rider: a watch toast and the bird's words name the zone in German; the saved watch keeps the English name", function()
	local function run(german)
		local w = T.newWorld()
		local r = client(w, { german = german })
		local W = r.W
		local toasts = {}
		W.UI.Toast = function(msg) toasts[#toasts + 1] = msg end
		W.UI.ToggleWatch("The Barrens")
		local bird = W.Mod("UI.Bird").Message({ short = "Mia", dest = "The Barrens", price = 5000 }, { cost = 3000, secs = 240, back = 240 })
		local saved = false
		for k in pairs(W.db.watch or {}) do if tostring(k):lower():find("barrens", 1, true) then saved = true end end
		T.clean(w)
		return toasts[1] or "", bird, saved
	end
	local enToast, enBird, enSaved = run(false)
	local deToast, deBird, deSaved = run(true)
	ok(enToast:find("The Barrens", 1, true), "English toast (" .. enToast .. ")")
	ok(enBird:find("summons to The Barrens for", 1, true), "English bird words (" .. enBird .. ")")
	ok(deToast:find("Brachland", 1, true) and not deToast:find("The Barrens", 1, true), "German toast (" .. deToast .. ")")
	ok(deBird:find("Brachland", 1, true) and not deBird:find("The Barrens", 1, true), "German bird words (" .. deBird .. ")")
	ok(enSaved and deSaved, "the watch is saved under the English name in both")
end)
