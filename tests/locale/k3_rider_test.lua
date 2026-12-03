-- Wave 3 of the localisation round, rider screens (Wuber/UI/Rider/*, Moments, Bird, InFlight, FlightPins):
--   1. words kept in a table from the moment a file loads (W.LWords): a client that loads in English (the gate shut) and
--      then gets German from the saved test switch shows the German words, and one that goes back shows English again;
--   2. keys that had two meanings, or a vehicle word with an article, are whole sentences now: a made-up German pack
--      ("[de] " + the key, its places filled in) shows on screen, and the English client reads the old bytes.
-- Loaded by tests/run.lua (tests/locale is found by folder) with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local KEYS = {
	-- Booking: one sentence for the boat and one for the zeppelin
	"The zeppelin costs nothing, about %s slower", "The zeppelin costs nothing, %s slower", "The boat costs nothing, about %s slower",
	"The boat costs nothing, %s slower", "The zeppelin costs nothing", "The boat costs nothing", "The zeppelin wins", "The boat wins",
	"Fly + zeppelin", "Fly + boat", "Flying is %s cheaper", "Summon wins by %s",
	"%s to %s. Flying there takes a zeppelin on the way.", "%s to %s. Flying there takes a boat on the way.",
	-- Wrapped: a month that has no name is a whole sentence, a taken sum has its own meaning
	"Your %s in Azeroth", "Your month in Azeroth", "%s in short", "Month in short", "gold the driver took: %s taken", "%s summon", "%s summons",
	-- Confirm and Cards: the state "Open" of a driver is not the word "Open" of an opening hour
	"driver state: Open",
	-- the load-time words
	"Free only", "Heard in chat", "Kalimdor", "Eastern Kingdoms", "A bounty is a wish, not a payment. You still pay the driver's fare.",
	"Sort: Price", "Whisper", "Their group is full right now.",
}

local function packSource()
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	for _, k in ipairs(KEYS) do lines[#lines + 1] = ("\tL[%q] = %q"):format(k, "[de] " .. k) end
	lines[#lines + 1] = "end"
	return table.concat(lines, "\n")
end

-- opts: german = true (on from the first file), saved = true (German taken off the gate: English at load, the saved
-- test switch turns German on)
local function client(w, opts)
	opts = opts or {}
	local o = { spot = "Orgrimmar", class = "MAGE", money = 100000, allowMissing = not T.HAVE_UI }
	if opts.german or opts.saved then
		local extra = packSource()
		o.locale = "deDE"
		o.languageOn = opts.german or nil
		o.languageOff = (not opts.german) and "deDE" or nil
		o.saved = opts.saved and { Wuber = { languageTest = true } } or nil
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

-- the same call on an English client and on a German one
local function bothWays(fn, german)
	local w = T.newWorld()
	local r = client(w, { german = german })
	local out = fn(r.W)
	T.clean(w)
	return out
end

test("locale k3 rider: Booking's verdicts are one sentence for the boat and one for the zeppelin", function()
	local cases = {
		{ { timeSaved = 420, flyAbout = true, crossing = "zeppelin", flightCost = 0, fare = 5000 }, -5000, "The zeppelin costs nothing, about 7 min slower" },
		{ { timeSaved = 420, crossing = "zeppelin", flightCost = 0, fare = 5000 }, -5000, "The zeppelin costs nothing, 7 min slower" },
		{ { timeSaved = 420, flyAbout = true, crossing = "boat", flightCost = 0, fare = 5000 }, -5000, "The boat costs nothing, about 7 min slower" },
		{ { timeSaved = 420, crossing = "boat", flightCost = 0, fare = 5000 }, -5000, "The boat costs nothing, 7 min slower" },
		{ { timeSaved = 0, crossing = "zeppelin", flightCost = 0, fare = 5000 }, -5000, "The zeppelin costs nothing" },
		{ { timeSaved = 0, crossing = "boat", flightCost = 0, fare = 5000 }, -5000, "The boat costs nothing" },
		{ { timeSaved = 0, crossing = "zeppelin", flightCost = 0, fare = 0 }, -5000, "The zeppelin wins" },
		{ { timeSaved = 0, crossing = "boat", flightCost = 0, fare = 0 }, -5000, "The boat wins" },
	}
	for _, c in ipairs(cases) do
		local run = function(W) return W.Mod("UI.Rider.Booking").Verdict(c[1], c[2]) end
		eq(bothWays(run, false), c[3], "English: " .. c[3])
		eq(bothWays(run, true), "[de] " .. c[3], "German: " .. c[3])
	end
end)

local RECAP = { rides = 4, places = 1, saved = 120, about = true, flightSaved = 100, driver = { rides = 2, gold = 1234 } }

test("locale k3 rider: Wrapped's month with no name, and what a driver took, are their own sentences", function()
	local function slides(W, name)
		local rc = {}
		for k, v in pairs(RECAP) do rc[k] = v end
		rc.name = name
		local out = {}
		for _, s in ipairs(W.Mod("UI.Rider.Wrapped").Slides(rc)) do
			out[#out + 1] = s.kicker
			out[#out + 1] = s.big
			for _, l in ipairs(s.lines or {}) do out[#out + 1] = l end
		end
		return "|" .. table.concat(out, "|") .. "|"
	end
	local en = bothWays(function(W) return slides(W, nil) end, false)
	local de = bothWays(function(W) return slides(W, nil) end, true)
	ok(en:find("|Your month in Azeroth|4 summons|", 1, true), "English: the month without a name (" .. en .. ")")
	ok(de:find("|[de] Your month in Azeroth|[de] 4 summons|", 1, true), "German: the month without a name (" .. de .. ")")
	ok(en:find("|Month in short|", 1, true), "English: the summary head without a name")
	ok(de:find("|[de] Month in short|", 1, true), "German: the summary head without a name")
	local money = bothWays(function(W) return W.Money(1234) end, false)
	ok(en:find("|" .. money .. " taken|", 1, true), "English: the sum the driver took (" .. en .. ")")
	ok(de:find("|[de] gold the driver took: " .. money .. " taken|", 1, true), "German: the sum the driver took (" .. de .. ")")
	local en2 = bothWays(function(W) return slides(W, "May") end, false)
	local de2 = bothWays(function(W) return slides(W, "May") end, true)
	ok(en2:find("|Your May in Azeroth|", 1, true) and en2:find("|May in short|", 1, true), "English: a named month (" .. en2 .. ")")
	ok(de2:find("|[de] Your May in Azeroth|", 1, true) and de2:find("|[de] May in short|", 1, true), "German: a named month (" .. de2 .. ")")
end)

test("locale k3 rider: a driver's state Open is its own key on the booking card", function()
	local function texts(german)
		local w = T.newWorld()
		local d = T.driver(w)
		T.settle(w)
		T.goOnline(d, { price = 5000 })
		local r = client(w, { german = german })
		r.W.UI.Toggle(true)
		w:advance(3)
		r.W.UI.Show("home")
		w:advance(2)
		local home = seen(r)
		T.openConfirm(r, "anita lift")
		local card = seen(r)
		T.clean(w)
		return home, card
	end
	local enHome, enCard = texts(false)
	local deHome, deCard = texts(true)
	ok(not enHome:find("[de]", 1, true), "English: no German on the list (" .. enHome .. ")")
	ok(enCard:find(" · Open", 1, true), "English: the card's driver line (" .. enCard .. ")")
	ok(deCard:find(" · [de] driver state: Open", 1, true), "German: the card's driver line (" .. deCard .. ")")
end)

-- a client that loaded in English (the gate shut), then got German from the saved test switch
test("locale k3 rider: words kept from load time follow the language: English at load, German from the saved switch, English again", function()
	local function words(W)
		local LB = W.Mod("UI.Rider.ListBar")
		return {
			free = LB.WORDS.free, sort = LB.WORDS.sortPrice, heading = W.UI.HeardBlock.WORDS.heading, whisper = W.UI.HeardBlock.WORDS.button,
			kal = W.Mod("UI.Rider.WorldMap").WM.BOX[1].name, east = W.Mod("UI.Rider.WorldMap").WM.BOX[0].name, note = W.UI.BOUNTY_NOTE,
		}
	end
	local want = {
		free = "Free only", sort = "Sort: Price", heading = "Heard in chat", whisper = "Whisper", kal = "Kalimdor", east = "Eastern Kingdoms",
		note = "A bounty is a wish, not a payment. You still pay the driver's fare.",
	}
	local w = T.newWorld()
	local r = client(w, { saved = true })
	eq(r.W.Locale.Code(), "deDE", "the saved switch turned German on after the files loaded")
	local de = words(r.W)
	for k, v in pairs(want) do eq(de[k], "[de] " .. v, "German after load: " .. k) end
	local LB, tbl = r.W.Mod("UI.Rider.ListBar"), r.W.Mod("UI.Rider.ListBar").WORDS
	r.W.Locale.Use("enUS")
	local en = words(r.W)
	for k, v in pairs(want) do eq(en[k], v, "English again: " .. k) end
	ok(LB.WORDS == tbl, "the same table, refilled")
	T.clean(w)
	-- the control: an English client that never gets a switch
	local w2 = T.newWorld()
	local e = client(w2, {})
	local en2 = words(e.W)
	for k, v in pairs(want) do eq(en2[k], v, "English client: " .. k) end
	T.clean(w2)
end)
