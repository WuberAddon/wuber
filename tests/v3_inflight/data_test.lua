-- Version 3, UI.InFlight: Mod.Data, what the offer in the air, the Helper cards, the copy box, the Mage tip and the realm question
-- say, as plain data, with no window and no card built.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	T.settle(w)
	return w, r, r.W, r.W.Mod("UI.InFlight")
end

local function flight(o)
	local a = { view = "flight", key = "mia runner", name = "Mia", place = "Tarren Mill", price = 5000, wait = 30, left = 250 }
	for k, v in pairs(o or {}) do a[k] = v end
	return a
end

-- every button the data offers: a tooltip or words that say it all, and an act that is there
local function offers(Mod, d)
	local list = { d.quiet }
	if d.main then list[#list + 1] = d.main end
	for _, o in ipairs(d.types or {}) do list[#list + 1] = o end
	for _, o in ipairs(list) do
		ok(type(o.label) == "string" and o.label ~= "", "a button has words")
		ok(type(Mod.Acts[o.act]) == "function", o.label .. ": there is an act called " .. tostring(o.act))
	end
	return #list
end

test("v3 inflight data: the offer in the air: the summon is the large line, the flight stands under it, the fare by itself", function()
	local w, _, _, Mod = rider()
	local out = {}
	local d = Mod.Data(flight(), out)
	eq(d, out, "the same table is filled again")
	eq(d.title, "Summon 30 sec") eq(d.line, "About 4 min left") eq(d.who, "Mia · Tarren Mill") eq(d.fare, "50s")
	eq(d.main.label, "Book") eq(d.main.act, "book") eq(d.main.arg, "mia runner", "the click carries the driver that is drawn")
	eq(d.main.tip, "Opens Wuber on this driver. You still click Request yourself.")
	eq(d.tip, "The summon is at Tarren Mill: check your world map to see it.")
	eq(d.quiet, nil)
	d = Mod.Data(flight({ wait = 120, left = 61 }), out)
	eq(d.title, "Summon about 2 min", "a slow driver, in minutes") eq(d.line, "About 1 min left")
	eq(Mod.Data(flight({ left = 20 }), out).line, "About 1 min left", "never none")
	eq(Mod.Card(), nil, "nothing was built for it")
	T.clean(w)
end)

test("v3 inflight data: the two Helper cards and the copy box: one line, one sentence, Get it and Not now", function()
	local w, _, _, Mod = rider()
	local d = Mod.Data({ view = "nudge", status = "none" })
	eq(d.title, "Find drivers faster") eq(d.line, "The Wuber Helper finds open drivers on every layer in seconds.")
	eq(d.main.label, "Get it") eq(d.main.act, "copy") eq(d.main.arg, "nudge") eq(d.quiet.label, "Not now") eq(offers(Mod, d), 2)
	d = Mod.Data({ view = "nudge", status = "stale" }, d)
	eq(d.title, "Your Wuber Helper isn't updating") eq(d.line, "Is it running?") eq(d.main.label, "How to fix") eq(offers(Mod, d), 2)
	d = Mod.Data({ view = "nudge", status = "stale", fix = true }, d)
	eq(d.line, "Make sure it is running (look for its icon by your clock), then type /reload.") eq(d.main, nil, "that button has done its job")
	eq(d.quiet.label, "Not now")
	d = Mod.Data({ view = "helper" })
	eq(d.title, "Find drivers even when channels are busy") eq(d.main.arg, "helper") eq(d.quiet.act, "later") eq(offers(Mod, d), 2)
	d = Mod.Data({ view = "copy" })
	eq(d.title, "Get Wuber Helper") eq(d.address, "wuber.io/helper") eq(d.main, nil)
	T.clean(w)
end)

test("v3 inflight data: the Mage tip before and after How it works; the realm question marks what others claim", function()
	local w, _, _, Mod = rider()
	local d = Mod.Data({ view = "mage" })
	eq(d.title, "Riders need your food and water")
	eq(d.line, "Deliver it with Wuber Eats: riders order from you, and you set your own fee.")
	eq(d.main.label, "Set it up") eq(d.quiet.label, "How it works") eq(d.address, nil) eq(d.guide, nil) eq(offers(Mod, d), 2)
	d = Mod.Data({ view = "mage", how = true }, d)
	eq(d.quiet, nil) eq(d.address, "wuber.io/mage") eq(d.guide, "Watch the 3-minute guide: wuber.io/mage")
	d = Mod.Data({ view = "realm", region = "US", guess = "RP" })
	eq(d.title, "Which server type are you on?") eq(d.line, "Tap it once and Wuber remembers it here.") eq(d.region, "US")
	local said = {}
	for i, o in ipairs(d.types) do said[i] = o.label .. "=" .. o.arg .. (o.style == "violet" and "*" or "") end
	eq(table.concat(said, " "), "PvE=PvE PvP=PvP RP=RP* RP-PvP=RPPvP Hardcore=HC")
	local first = d.types[1]
	d = Mod.Data({ view = "realm", region = "EU" }, d)
	eq(d.types[1], first, "the same table for the same button") eq(d.types[3].style, "dark", "nobody claims one: none is marked")
	eq(offers(Mod, d), 6)
	T.clean(w)
end)

-- the sentences are divided at their own full stops: each of the nine files must keep to that shape, or a card shows one long line
for _, loc in ipairs({ "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("v3 inflight data: in " .. loc .. " every sentence divides, and no large line ends in a stop", function()
		local w = T.newWorld()
		w:setLocale(loc)
		local r = w:addClient(T.TESTCHAR, { locale = loc, saved = { Wuber = { languageTest = true } }, prepare = function(env) env.GetLocale = function() return loc end end })
		T.settle(w)
		local L, Mod = r.W.L, r.W.Mod("UI.InFlight")
		eq(r.W.Locale.Code(), loc)
		local d = Mod.Data(flight())
		ok(d.title:find("30", 1, true) and not d.title:find("4", 1, true), "the summon: " .. d.title)
		ok(d.line:find("4", 1, true) and not d.line:find("30", 1, true), "the flight: " .. d.line)
		for what, x in pairs({ stale = { { view = "nudge", status = "stale" }, L["Your Wuber Helper isn't updating. Is it running?"] },
			mage = { { view = "mage" }, L["You're a Mage. Riders need your food and water."] },
			realm = { { view = "realm", region = "EU" }, L["The game doesn't say on this server. Tap it once and Wuber remembers it here."] } }) do
			d = Mod.Data(x[1])
			local part = what == "realm" and d.line or d.title
			ok(#part > 5 and #part < #x[2] - 5 and x[2]:find(part, 1, true), what .. ": a part of its sentence: " .. part)
			ok(what ~= "stale" or #d.line > 2, what .. ": and the rest: " .. tostring(d.line))
			ok(not d.title:find("%.$") and not d.title:find("\227\128\130$"), what .. ": no full stop at the end: " .. d.title)
		end
		T.clean(w)
	end)
end
