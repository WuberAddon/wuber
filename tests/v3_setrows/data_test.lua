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
		onlyWhenOpened = false, flightOffers = true, favOnline = true, flightMapCard = true,
		suggestions = true, showDriverNotes = true, listButtons = false, dangerMarks = false, thankSellers = true, acceptSeller = false,
		eatsOff = true, eatsMark = true, stowOff = true, stowEasy = false, ballerShades = true, ballerOthers = true, glowMine = true,
		glowOthers = true, groupShare = true, autoAccept = true, autoLeave = true, mapPins = true, minimap = true, sound = true,
		clickSound = true, soundMaster = false, leadSound = true, reduceMotion = false, plates = true, xmasHat = true,
	}
	for id, on in pairs(want) do eq(Rows.Value(id), on, id) end
	eq(Rows.Value("driverSounds"), "all") eq(Rows.Value("fx"), "full")
	T.clean(w)
end)

-- what each switch writes, and nothing else: { id, what is saved when on, when off, the key when it is another }
local SAVED = {
	{ "onlyWhenOpened", true, false }, { "favOnline", true, false }, { "flightMapCard", true, false },
	{ "suggestions", true, false }, { "showDriverNotes", nil, false }, { "listButtons", true, nil }, { "dangerMarks", true, false }, { "heardSellers", true, false },
	{ "thankSellers", true, false }, { "acceptSeller", true, false }, { "ballerShades", true, false }, { "ballerOthers", true, false }, { "glowMine", true, false },
	{ "glowOthers", true, false }, { "groupShare", true, false }, { "autoAccept", true, false }, { "autoLeave", true, false },
	{ "mapPins", true, false }, { "minimap", false, true, "minimapHidden" }, { "sound", true, false }, { "soundMaster", true, false },
	{ "clickSound", true, false }, { "leadSound", true, false }, { "reduceMotion", true, false }, { "xmasHat", true, false }, { "eatsMark", true, false },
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
	put("driverSounds", "fares") eq(Rows.Value("driverSounds"), "fares")
	put("fx", "light") eq(Rows.Value("fx"), "light")
	-- the thank-you
	put("thankText", "Cheers, {driver}!") eq(db.thankText, "Cheers, {driver}!")
	local fine, _, words = put("thankText", "can I get a summon to Booty Bay please")
	eq(fine, false, "a line that reads as a request is refused") ok(type(words) == "string" and words ~= "", "and it says why")
	eq(db.thankText, "Cheers, {driver}!", "the old words stay")
	put("thankText", "") eq(Rows.Value("thankText"), "", "empty: nothing is sent")
	UI.Act(Rows, "thankReset") eq(Rows.Value("thankText"), "Thank you, {driver}! o/")
	-- (its own switch until 2.9: whoever had it off has an empty box, and words typed there send it again)
	db.thankWhisper = false eq(Rows.Value("thankText"), "", "off is an empty box")
	put("thankText", "") eq(db.thankWhisper, false, "left empty it stays off")
	put("thankText", "Cheers!") eq(db.thankWhisper, true) eq(db.thankText, "Cheers!")
	db.thankWhisper = false UI.Act(Rows, "thankReset") eq(db.thankWhisper, true, "Reset puts Wuber's own words back, and sends them")
	-- Eats and Stowaways have their own switches
	UI.Act(Rows, "set", { id = "eatsOff", on = false }) eq(c.W.Eats.IsOn(), false) UI.Act(Rows, "set", { id = "eatsOff", on = true }) eq(c.W.Eats.IsOn(), true)
	UI.Act(Rows, "set", { id = "stowOff", on = false }) eq(Rows.Value("stowOff"), false) UI.Act(Rows, "set", { id = "stowOff", on = true }) eq(Rows.Value("stowOff"), true)
	UI.Act(Rows, "set", { id = "stowEasy", on = true }) eq(Rows.Value("stowEasy"), true)
	T.clean(w)
end)

test("setrows data: which rows a page has: the switches of what is there, for this player", function()
	local w, c, Rows = player()
	local rows, list = rowsOf(Rows.Data("riding"))
	eq(list[1], "onlyWhenOpened", "No pop-ups first")
	for _, id in ipairs({ "tips", "weeklyRecap", "eatsOffers", "mageTip" }) do eq(rows[id], nil, id .. ": a switch of something that is gone") end
	eq(rows.hidden.hidden, true, "nobody is hidden: no row for it")
	c.W.HideDriver("Bob") c.W.HideDriver("Ann")
	rows = rowsOf(Rows.Data("riding"))
	eq(rows.hidden.hidden, false) eq(rows.hidden.sub, "2 drivers are blocked.")
	c.W.UI.Act(Rows, "showHidden")
	eq(Rows.hiddenCount(), 0, "everybody is back")
	ok(rows.eatsMark and not rows.eatsMage, "a buyer's Eats rows")
	ok(not rows.groupShare and not rows.autoAccept, "nothing of Advanced")
	local adv
	adv, list = rowsOf(Rows.Data("ridingAdv"))
	eq(list[1], "groupShare")
	ok(adv.autoAccept and adv.autoLeave and adv.thankText and adv.sending, "Advanced has the rest")
	ok(not adv.timeValue and not adv.thankWhisper, "(3.0.0) no price for the player's time, no second row for the thank-you")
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
	ok(rows.eatsMage and not rows.mageTip and not rows.eatsOffers, "a Mage delivers")
	T.clean(w2)
end)

test("setrows data: a row that only says what Wuber does anyway stands for whoever changed it", function()
	local w, c, Rows = player()
	local db, st = c.W.db, c.W.UI.settings
	local function hidden(page, id) return rowsOf(Rows.Data(page))[id].hidden and true or false end
	for id, page in pairs({ eatsMark = "riding", ballerOthers = "riding", glowOthers = "riding" }) do
		eq(hidden(page, id), true, id .. ": as Wuber does it")
		db[id] = false
		eq(hidden(page, id), false, id .. ": switched off in an older version, so it can be switched on")
		st.open = true
		Rows.Data(page)
		db[id] = true
		eq(hidden(page, id), false, id .. ": it does not go from under the mouse")
		st.open = false
		Rows.ForgetChanged()
		eq(hidden(page, id), true, id .. ": gone the next time")
	end
	local month = "07"
	c.env.date = function(how) return how == "%m" and month or os.date(how, 0) end
	eq(hidden("sound", "xmasHat"), true, "no hat to switch in July")
	month = "12"
	eq(hidden("sound", "xmasHat"), false, "December")
	T.clean(w)
end)

test("setrows data: Map and Sound say how the game stands", function()
	local w, c, Rows = player()
	local function pins() return rowsOf(Rows.Data("map")).mapPins end
	eq(pins().sub, "", "(3.0.0) nothing of OpenMap in the row: its tip says it")
	ok(pins().tip:find("Best with OpenMap: not installed", 1, true))
	c.env.OpenMapAPI = {}
	ok(pins().tip:find("Best with OpenMap: installed", 1, true))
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
