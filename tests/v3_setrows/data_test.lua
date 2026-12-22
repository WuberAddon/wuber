-- The Settings pages of UI.Settings.Rows as data: what each page offers, how every setting stands for a new player, and that a click
-- saves what it always saved (Mod.Data, Mod.Value, Mod.Acts).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)

local function player()
	local w = T.newWorld()
	local c = T.rider(w, T.BEA, { class = "WARRIOR" })
	T.settle(w)
	return w, c, c.W.Mod("UI.Settings.Rows"), c.W.UI
end
local function rowsOf(data)
	local out, list = {}, {}
	for _, g in ipairs(data.groups) do
		for _, r in ipairs(g.rows) do
			ok(out[r.id] == nil, "one row called " .. r.id)
			out[r.id], list[#list + 1] = r, r.id
		end
	end
	return out, list
end

test("setrows data: a new player's settings stand as they always did", function()
	local w, _, Rows = player()
	local want = {
		tips = true, onlyWhenOpened = false, flightOffers = true, favOnline = true, weeklyRecap = true, newsCard = true, flightMapCard = true,
		suggestions = true, nextStop = true, showDriverNotes = true, listButtons = false, thankSellers = true, acceptSeller = false,
		eatsOff = true, eatsOffers = true, eatsMark = true, stowOff = true, stowEasy = false, ballerShades = true, ballerOthers = true, glowMine = true,
		glowOthers = true, groupShare = true, autoAccept = true, autoLeave = true, thankWhisper = true, mapPins = true, minimap = true, sound = true,
		soundMaster = false, leadSound = true, reduceMotion = false, plates = true, xmasHat = true,
	}
	for id, on in pairs(want) do eq(Rows.Value(id), on, id) end
	eq(Rows.Value("bookMaxGold"), 10) eq(Rows.Value("timeValue"), 100000) eq(Rows.Value("driverSounds"), "all") eq(Rows.Value("fx"), "full")
	T.clean(w)
end)

-- what each switch writes, and nothing else: { id, what is saved when on, when off, the key when it is another }
local SAVED = {
	{ "onlyWhenOpened", true, false }, { "favOnline", true, false }, { "weeklyRecap", true, false }, { "newsCard", true, false }, { "flightMapCard", true, false },
	{ "suggestions", true, false }, { "nextStop", true, false }, { "showDriverNotes", nil, false }, { "listButtons", true, nil }, { "heardSellers", true, false },
	{ "thankSellers", true, false }, { "acceptSeller", true, false }, { "ballerShades", true, false }, { "ballerOthers", true, false }, { "glowMine", true, false },
	{ "glowOthers", true, false }, { "groupShare", true, false }, { "clickersBoard", true, false }, { "autoAccept", true, false }, { "autoLeave", true, false },
	{ "thankWhisper", true, false }, { "mapPins", true, false }, { "minimap", false, true, "minimapHidden" }, { "sound", true, false }, { "soundMaster", true, false },
	{ "leadSound", true, false }, { "reduceMotion", true, false }, { "xmasHat", true, false }, { "eatsOffers", true, false }, { "eatsMark", true, false }, { "mageTip", true, false },
	{ "flightOffers", true, false }, { "flightOffers", true, false, "birdTip" }, { "plates", true, false }, { "plates", true, false, "emblems" },
}
test("setrows data: a click saves the setting, says so once, and the page reads it back", function()
	local w, c, Rows, UI = player()
	local heard = {}
	c.W.Listen("SETTINGS", function(key) heard[key] = (heard[key] or 0) + 1 end)
	for _, s in ipairs(SAVED) do
		local id, key = s[1], s[4] or s[1]
		for _, on in ipairs({ false, true, false }) do
			heard = {}
			local want = s[3]
			if on then want = s[2] end
			ok(UI.Act(Rows, "set", { id = id, on = on }) ~= false, id)
			eq(c.W.db[key], want, id .. " saved in " .. key)
			eq(heard[key], 1, key .. " is said once")
			eq(Rows.Value(id), on, id .. " reads back")
		end
	end
	T.clean(w)
end)

test("setrows data: the other ways of saving", function()
	local w, c, Rows, UI = player()
	local db = c.W.db
	local function put(id, v) return UI.Act(Rows, "set", { id = id, value = v }) end
	db.midFlight = true
	UI.Act(Rows, "set", { id = "flightOffers", on = true })
	eq(db.midFlight, nil, "flight offers on again: also in mid-flight")
	put("bookMaxGold", 99) eq(db.bookMaxGold, 20) put("bookMaxGold", 0) eq(db.bookMaxGold, 1) put("bookMaxGold", 7.4) eq(db.bookMaxGold, 7)
	put("timeValue", 250000) eq(db.timeValue, 250000) eq(db.timeValueSet, true, "the player's own number")
	put("driverSounds", "fares") eq(Rows.Value("driverSounds"), "fares")
	put("fx", "light") eq(Rows.Value("fx"), "light")
	-- the thank-you
	put("thankText", "Cheers, {driver}!") eq(db.thankText, "Cheers, {driver}!")
	local fine, _, words = put("thankText", "can I get a summon to Booty Bay please")
	eq(fine, false, "a line that reads as a request is refused") ok(type(words) == "string" and words ~= "", "and it says why")
	eq(db.thankText, "Cheers, {driver}!", "the old words stay")
	put("thankText", "") eq(Rows.Value("thankText"), "", "empty: nothing is sent")
	UI.Act(Rows, "thankReset") eq(Rows.Value("thankText"), "Thank you, {driver}! o/")
	-- Eats and Stowaways have their own switches
	UI.Act(Rows, "set", { id = "eatsOff", on = false }) eq(c.W.Eats.IsOn(), false) UI.Act(Rows, "set", { id = "eatsOff", on = true }) eq(c.W.Eats.IsOn(), true)
	UI.Act(Rows, "set", { id = "stowOff", on = false }) eq(Rows.Value("stowOff"), false) UI.Act(Rows, "set", { id = "stowOff", on = true }) eq(Rows.Value("stowOff"), true)
	UI.Act(Rows, "set", { id = "stowEasy", on = true }) eq(Rows.Value("stowEasy"), true)
	UI.Act(Rows, "set", { id = "tips", on = false }) eq(Rows.Value("tips"), false) UI.Act(Rows, "set", { id = "tips", on = true }) eq(Rows.Value("tips"), true)
	T.clean(w)
end)

test("setrows data: which rows a page has: the switches of what is there, for this player", function()
	local w, c, Rows = player()
	local rows, list = rowsOf(Rows.Data("riding"))
	eq(list[1], "tips", "Login tips first")
	eq(rows.hidden.hidden, true, "nobody is hidden: no row for it")
	c.W.HideDriver("Bob") c.W.HideDriver("Ann")
	rows = rowsOf(Rows.Data("riding"))
	eq(rows.hidden.hidden, false) eq(rows.hidden.sub, "2 drivers are hidden.")
	c.W.UI.Act(Rows, "showHidden")
	eq(Rows.hiddenCount(), 0, "everybody is back")
	ok(rows.eatsOffers and rows.eatsMark and not rows.eatsMage and not rows.mageTip, "a buyer's Eats rows")
	ok(not rows.groupShare and not rows.autoAccept, "nothing of Advanced")
	local adv
	adv, list = rowsOf(Rows.Data("ridingAdv"))
	eq(list[1], "groupShare")
	ok(adv.autoAccept and adv.autoLeave and adv.thankWhisper and adv.thankText and adv.timeValue and adv.sending, "Advanced has the rest")
	eq(adv.sending.sub, Rows.SENDING.text, "all of what Wuber sends")
	-- a part of Wuber that is not built has no row
	local eats, stow = c.W.Eats, c.W.Stow
	c.W.Eats, c.W.Stow = nil, nil
	rows = rowsOf(Rows.Data("riding"))
	ok(not rows.eatsOff and not rows.stowOff and not rows.stowEasy, "no Eats, no Stowaways")
	c.W.Eats, c.W.Stow = eats, stow
	T.clean(w)
	local w2 = T.newWorld()
	local m = E.mage(w2, T.TESTCHAR)
	T.settle(w2)
	rows = rowsOf(m.W.Mod("UI.Settings.Rows").Data("riding"))
	ok(rows.eatsMage and rows.mageTip and not rows.eatsOffers, "a Mage delivers")
	T.clean(w2)
end)

test("setrows data: Map and Sound say how the game stands", function()
	local w, c, Rows = player()
	eq((rowsOf(Rows.Data("map"))).mapPins.sub, "Best with OpenMap: not installed")
	c.env.OpenMapAPI = {}
	eq((rowsOf(Rows.Data("map"))).mapPins.sub, "Best with OpenMap: installed")
	c.env.C_CVar = { GetCVar = function() return "0" end }
	eq((rowsOf(Rows.Data("sound"))).plates.extra.hidden, false, "friendly nameplates are off: the button for them")
	c.env.C_CVar = { GetCVar = function() return "1" end }
	eq((rowsOf(Rows.Data("sound"))).plates.extra.hidden, true, "they are on: no button")
	T.clean(w)
end)

test("setrows data: what the check says", function()
	local w, c, Rows = player()
	eq(Rows.CheckData(nil).head, "The check isn't available in this version")
	local good = Rows.CheckData({ { name = "Drawing", ok = true }, { name = "Map", ok = true } })
	eq(good.good, true) eq(good.head, "All 2 checks passed. Your game runs Wuber fully.") eq(#good.lines, 2)
	local bad = Rows.CheckData({ { name = "Drawing", ok = true }, { name = "Map", ok = false, detail = "no map" } })
	eq(bad.good, false) eq(bad.head, "1 passed, 1 not working (Wuber works around them)") eq(bad.lines[2].detail, "no map")
	-- a driver's own lines
	c.W.Drive.Role = function() return "driver" end
	c.W.Drive.Readiness = function() return { { text = "Shards: 0", ok = false }, { text = "Open", ok = true } } end
	c.W.Drive.comm = { sent = 3, failed = 0, heard = 2 }
	local d = Rows.CheckData({ { name = "Drawing", ok = true } })
	eq(#d.lines, 4) eq(d.good, false) eq(d.head, "All 1 game checks passed. 1 driver line needs a look: see your Drive tab.")
	c.W.Drive.comm.failed = 1
	eq(Rows.CheckData({ { name = "Drawing", ok = true } }).head, "All 1 game checks passed. 2 lines below need a look.")
	T.clean(w)
end)
