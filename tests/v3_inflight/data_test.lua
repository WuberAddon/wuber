-- Version 3, UI.InFlight: Mod.Data, what the realm question says, as plain data, with no window and no card built.
-- (3.0.0: the offer in the air, the Helper cards and the Mage tip came by themselves and are gone. 4.2.1: so is the Helper's address to copy.)
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	T.settle(w)
	return w, r, r.W, r.W.Mod("UI.InFlight")
end

-- every button the data offers: words that say it all, and an act that is there
local function offers(Mod, d)
	local list = { d.quiet }
	for _, o in ipairs(d.types or {}) do list[#list + 1] = o end
	for _, o in ipairs(list) do
		ok(type(o.label) == "string" and o.label ~= "", "a button has words")
		ok(type(Mod.Acts[o.act]) == "function", o.label .. ": there is an act called " .. tostring(o.act))
	end
	return #list
end

test("v3 inflight data: the copy box is gone: nothing is kept for it, and what is left says no word of the Helper and holds no address", function()
	local w, _, _, Mod = rider()
	eq(Mod.Kept.copy, nil, "no argument kept for a copy box")
	local kept = {}
	for name in pairs(Mod.Kept) do kept[#kept + 1] = name end
	eq(table.concat(kept, " "), "realm", "the realm question is all this file shows")
	local out = {}
	local d = Mod.Data(Mod.Kept.realm, out)
	eq(d, out, "the same table is filled again")
	eq(d.view, "realm") eq(d.address, nil, "no address in it")
	for key, v in pairs(d) do ok(type(v) ~= "string" or not (v:find("Helper", 1, true) or v:find("wuber.io", 1, true)), key .. " names no Helper: " .. tostring(v)) end
	T.clean(w)
end)

test("v3 inflight data: the realm question: shut one line, open its choices, and it marks what others say", function()
	local w, _, _, Mod = rider()
	local d = Mod.Data({ view = "realm" })
	eq(d.title, "Which server type are you on?") eq(d.line, "Click yours and Wuber remembers it here.")
	eq(d.open, false, "the choices are away") eq(d.region, nil, "and Wuber picks no region of its own")
	d = Mod.Data({ view = "realm", open = true, saidRegion = "US", saidType = "RP" })
	eq(d.open, true) eq(d.region, "US")
	local said = {}
	for i, o in ipairs(d.types) do said[i] = o.label .. "=" .. o.arg .. (o.style == "violet" and "*" or "") end
	eq(table.concat(said, " "), "PvE=PvE PvP=PvP RP=RP* RP-PvP=RPPvP Hardcore=HC")
	local first = d.types[1]
	d = Mod.Data({ view = "realm", open = true, region = "EU", saidRegion = "US" }, d)
	eq(d.region, "EU", "what the player tapped counts before what others say")
	eq(d.types[1], first, "the same table for the same button") eq(d.types[3].style, "dark", "nobody claims one: none is marked")
	eq(d.quiet.label, "Not now") eq(offers(Mod, d), 6)
	T.clean(w)
end)

-- the sentence is divided at its own full stop: each of the nine files must keep to that shape, or the row shows one long line
for _, loc in ipairs({ "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("v3 inflight data: in " .. loc .. " the question's sentence divides, and its large line ends in no stop", function()
		local w = T.newWorld()
		w:setLocale(loc)
		local r = w:addClient(T.TESTCHAR, { locale = loc, saved = { Wuber = { languageTest = true } }, prepare = function(env) env.GetLocale = function() return loc end end })
		T.settle(w)
		local L, Mod = r.W.L, r.W.Mod("UI.InFlight")
		eq(r.W.Locale.Code(), loc)
		local whole = L["The game doesn't say on this server. Click yours and Wuber remembers it here."]
		local d = Mod.Data({ view = "realm" })
		ok(#d.line > 5 and #d.line < #whole - 5 and whole:find(d.line, 1, true), "a part of its sentence: " .. d.line)
		ok(not d.title:find("%.$") and not d.title:find("\227\128\130$"), "no full stop at the end: " .. d.title)
		T.clean(w)
	end)
end
