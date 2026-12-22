-- Version 3, UI.Bird: Mod.Data, what the flight, dock and Next stop cards say, as plain data, with no window and no card built.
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
	eq(d.summon, nil) eq(d.quiet, nil)
	ok(d.tip:find("A Wuber driver summons there faster than the flight. Click to book.", 1, true), "the tooltip says why")
	ok(d.tip:find("really about 27s", 1, true), "and what it costs once the flight is saved")
	d = Mod.Data(flight({ wait = 120, secs = 1500 }))
	eq(d.title, "Summon about 2 min", "a slow driver, in minutes") eq(d.against, "Fly about 25 min")
	eq(Mod.Card(), nil, "nothing was built for it")
	T.clean(w)
end)

test("v3 bird data: no flight there, a boat, a zeppelin: the question, then who summons; each fare once", function()
	local w, _, _, Mod = rider()
	local out = {}
	local d = Mod.Data(flight({ cantFly = true }), out)
	eq(d, out, "the same table is filled again")
	eq(d.title, "Can't fly to Tarren Mill?") eq(d.line, "Mia summons there") eq(d.fare, "50s") eq(d.against, nil)
	eq(d.tip, "You have not discovered the flight to Tarren Mill yet. Click to book a summon instead.")
	d = Mod.Data({ view = "dock", kind = "by zeppelin", key = "mia runner", name = "Mia", place = "Undercity", price = 10000 }, out)
	eq(d.title, "Skip the zeppelin?") eq(d.line, "Mia summons to Undercity") eq(d.fare, "1g")
	eq(d.book.arg, "mia runner") eq(d.book.tip, "You can book a summon to Undercity instead of waiting.")
	d = Mod.Data({ view = "dock", kind = "by boat", key = "mia runner", name = "Mia", place = "Ratchet", price = 5000 }, out)
	eq(d.title, "Skip the boat?") eq(d.line, "Mia summons to Ratchet")
	T.clean(w)
end)

test("v3 bird data: Next stop: place, driver, wait and fare; two buttons, each with its tooltip", function()
	local w, _, _, Mod = rider()
	local d = Mod.Data({ view = "next", name = "Mia", place = "Gadgetzan", price = 5000, wait = 45 })
	eq(d.title, "Next stop Gadgetzan?") eq(d.line, "Mia · 45 sec") eq(d.fare, "50s") eq(d.book, nil)
	eq(d.summon.label, "Summon me") eq(d.summon.act, "summon") eq(d.summon.arg, "Gadgetzan")
	eq(d.quiet.label, "Not now") eq(d.quiet.act, "quiet") eq(d.quiet.arg, "Gadgetzan")
	for _, o in ipairs({ d.summon, d.quiet }) do ok(#o.tip > 10, "a tooltip on " .. o.label) end
	eq(Mod.Data({ view = "next", name = "Mia", place = "Gadgetzan", price = 5000, wait = 120 }).line, "Mia · about 2 min")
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
		for _, price in ipairs({ 1000, 2300, 5000 }) do for _, secs in ipairs({ 45, 90, 540 }) do -- (cheaper than the flight, as dear, dearer)
			local tip = Mod.Data(flight({ price = price, secs = secs })).tip
			ok(not tip:find("%.%."), "no double full stop in the tooltip: " .. tip)
		end end
		d = Mod.Data(flight())
		for what, a in pairs({ cantFly = flight({ cantFly = true }), boat = { view = "dock", kind = "by boat", name = "Mia", place = "Ratchet", price = 5000 },
			zeppelin = { view = "dock", kind = "by zeppelin", name = "Mia", place = "Ratchet", price = 5000 }, next = { view = "next", name = "Mia", place = "Ratchet", price = 5000, wait = 30 } }) do
			d = Mod.Data(a)
			ok(d.title:find("?", 1, true) or d.title:find("\239\188\159", 1, true), what .. ": a question: " .. d.title)
			ok(d.line and d.line:find("Mia", 1, true), what .. ": who: " .. tostring(d.line))
			ok(not d.title:find("Mia", 1, true) and not (d.title .. d.line):find(d.fare, 1, true), what .. ": the fare stands by itself")
			ok(not d.line:find(" · $") and not d.line:find("^%s"), what .. ": clean ends: '" .. d.line .. "'")
		end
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
			flight({ cantFly = true }), flight({ view = "dock", kind = "by boat" }), flight({ view = "dock", kind = "by zeppelin" }), flight({ view = "next" }) }) do
			local d = Mod.Data(arg)
			for name, v in pairs({ title = d.title, against = d.against, line = d.line, tip = d.tip, titleTip = d.titleTip,
				book = d.book and d.book.tip, summon = d.summon and d.summon.tip, quiet = d.quiet and d.quiet.tip }) do
				many = many + 1
				ok(not (v .. " "):find("[^%.]%.%.[^%.]"), loc .. " " .. arg.view .. " " .. name .. ": " .. v)
			end
		end
		T.clean(w)
	end
	ok(many > 300, "control: the texts looked at: " .. many)
end)
