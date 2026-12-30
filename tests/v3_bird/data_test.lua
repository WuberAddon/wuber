-- Version 3, UI.Bird: Mod.Data, what the card beside the flight map says, as plain data, with no window and no card built.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	T.settle(w)
	return w, r, r.W, r.W.Mod("UI.Bird")
end

local function flight(o)
	local a = { view = "flight", key = "mia runner", name = "Mia", place = "Tarren Mill", price = 5000, wait = 30, cost = 2300, secs = 540, back = 510, about = true }
	for k, v in pairs(o or {}) do a[k] = v end
	return a
end

test("v3 bird data: a flight a summon beats: the summon is the large line, the flight stands against it, the fare by itself", function()
	local w, _, _, Mod = rider()
	local d = Mod.Data(flight())
	eq(d.title, "Summon 30 sec") eq(d.against, "Fly about 9 min") eq(d.line, "Mia · Tarren Mill") eq(d.fare, "50s")
	eq(d.book.label, "Book") eq(d.book.act, "book") eq(d.book.arg, "mia runner", "the click carries the driver that is drawn")
	eq(d.book.tip, "Book this summon instead of flying. The flight map stays open.")
	ok(d.tip:find("A Wuber driver summons there faster than the flight. Click to book.", 1, true), "the tooltip says why")
	ok(d.tip:find("really about 27s", 1, true), "and what it costs once the flight is saved")
	d = Mod.Data(flight({ wait = 120, secs = 1500 }))
	eq(d.title, "Summon about 2 min", "a slow driver, in minutes") eq(d.against, "Fly about 25 min")
	eq(Mod.Card(), nil, "nothing was built for it")
	T.clean(w)
end)

test("v3 bird data: no flight there: the question, then who summons; each fare once", function()
	local w, _, _, Mod = rider()
	local out = {}
	local d = Mod.Data(flight({ cantFly = true }), out)
	eq(d, out, "the same table is filled again")
	eq(d.title, "Can't fly to Tarren Mill?") eq(d.line, "Mia summons there") eq(d.fare, "50s") eq(d.against, nil)
	eq(d.tip, "You have not discovered the flight to Tarren Mill yet. Click to book a summon instead.")
	T.clean(w)
end)

-- the sentences are divided at their own marks: each of the nine files must keep to that shape, or a card shows one long line
for _, loc in ipairs({ "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("v3 bird data: in " .. loc .. " every sentence divides, and no half ends in a stop, a dot or the fare", function()
		local w = T.newWorld()
		w:setLocale(loc)
		local r = w:addClient(T.TESTCHAR, { locale = loc, saved = { Wuber = { languageTest = true } }, prepare = function(env) env.GetLocale = function() return loc end end })
		T.settle(w)
		local Mod = r.W.Mod("UI.Bird")
		eq(r.W.Locale.Code(), loc)
		local d = Mod.Data(flight())
		ok(d.against, "the summon and the flight are two lines")
		ok(d.title:find("30", 1, true) and not d.title:find("9", 1, true) and d.against:find("9", 1, true), d.title .. " / " .. tostring(d.against))
		ok(not d.title:find("%.%.") and not d.against:find("%.%."), "no double full stop: " .. d.title .. " / " .. d.against)
		d = Mod.Data(flight({ cantFly = true, place = "Ratchet" }))
		ok(d.title:find("?", 1, true) or d.title:find("\239\188\159", 1, true), "no flight there: a question: " .. d.title)
		ok(d.line and d.line:find("Mia", 1, true), "who: " .. tostring(d.line))
		ok(not d.title:find("Mia", 1, true) and not (d.title .. d.line):find(d.fare, 1, true), "the fare stands by itself")
		ok(not d.line:find(" · $") and not d.line:find("^%s"), "clean ends: '" .. d.line .. "'")
		T.clean(w)
	end)
end

test("v3 bird data: no language writes two full stops in a row (a German or Russian time ends in one itself)", function()
	local many = 0
	for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		local w = T.newWorld()
		local r = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", locale = loc, languageOn = true })
		w:advance(1)
		local Mod = r.W.Mod("UI.Bird")
		for _, arg in ipairs({ flight(), flight({ secs = 45, back = 30, wait = 20 }), flight({ price = 2300 }), flight({ price = 900 }), flight({ about = false, wait = 120 }),
			flight({ cantFly = true }) }) do
			local d = Mod.Data(arg)
			for name, v in pairs({ title = d.title, against = d.against, line = d.line, tip = d.tip, titleTip = d.titleTip, book = d.book and d.book.tip }) do
				many = many + 1
				ok(not (v .. " "):find("[^%.]%.%.[^%.]"), loc .. " " .. arg.view .. " " .. name .. ": " .. v)
			end
		end
		T.clean(w)
	end
	ok(many > 250, "control: the texts looked at: " .. many)
end)
