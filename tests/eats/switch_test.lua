-- Wuber Eats E1, the two off switches (design "Answer 1" A). The code switch: Eats.ENABLED = false on the first code line
-- of Wuber/Eats/Switch.lua and Eats registers nothing (no event, no W.NetKind, no frame named Wuber...Eats..., no saved
-- key starting "eats", no login function, no internal listener): the client is the same as one without the Eats files.
-- The saved switch: WuberDB.eatsOff (Settings "Wuber Eats: on/off", /wuber eats off | on) takes effect at once, no
-- reload, and fires EATS "off" / "on" for the later Eats modules; the card says "Wuber Eats is off (Settings)".
-- Loaded by tests/run.lua with its helper table T (tests/eats/ is found by the folder sweep); lua tests/run.lua "eats switch"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

-- what a client registered while it loaded: W.On / W.OnLogin / W.Listen / W.NetKind calls from the Eats files (a spy put
-- in front of the first Eats file), the events of every frame, the frames' names
-- (only while the Eats files load: ADDON_LOADED sets done, so later calls of other modules are not counted)
local SPY = "do local _, W = ... ; local t = { on = {}, login = 0, listen = {}, kinds = {} } ; W.eatsSpy = t ; " ..
	"local on, login, listen, nk = W.On, W.OnLogin, W.Listen, W.NetKind ; " ..
	"W.On = function(e, ...) if not t.done then t.on[#t.on + 1] = e end return on(e, ...) end ; " ..
	"W.OnLogin = function(...) if not t.done then t.login = t.login + 1 end return login(...) end ; " ..
	"W.Listen = function(n, ...) if not t.done then t.listen[#t.listen + 1] = n end return listen(n, ...) end ; " ..
	"W.NetKind = function(k, ...) if not t.done then t.kinds[#t.kinds + 1] = k end return nk(k, ...) end ; " ..
	"on(\"ADDON_LOADED\", function() t.done = true end) end\n" -- (every file has loaded; Wuber's frame has the event already)

local function events(c)
	local set = {}
	for _, f in ipairs(c.frames) do
		for e in pairs(T.S[f].events or {}) do set[e] = true end
	end
	local out = {}
	for e in pairs(set) do out[#out + 1] = e end
	table.sort(out)
	return table.concat(out, " ")
end

local function eatsFrames(c)
	local out = {}
	for _, f in ipairs(c.widgets) do
		local n = T.S[f] and T.S[f].name
		if type(n) == "string" and n:find("^Wuber") and n:lower():find("eats", 1, true) then out[#out + 1] = n end
	end
	return out
end

-- how: "off" (ENABLED = false), "none" (no Eats file runs: the client as before Eats) or "on"
local function load(how)
	local w = T.newWorld()
	local seen = { switch = 0, files = 0 }
	local c = E.mage(w, T.TESTCHAR, { rewrite = function(addon, file, text)
		-- (2.7.0) Stowaways loads after Eats: the spy counts Eats files only, so it stops where Stowaways starts
		if addon == "Wuber" and file:gsub("/", "\\") == "Stow\\Core.lua" then
			return "do local _, W = ... ; if W.eatsSpy then W.eatsSpy.done = true end end\n" .. text
		end
		if addon ~= "Wuber" or not E.isEats(file) then return text end
		seen.files = seen.files + 1
		if how == "none" then return "" end
		local f = (file:gsub("/", "\\")) -- (as the TOC spells it)
		if f == E.FILES[1] then text = SPY .. text end
		if how == "off" and f == "Eats\\Switch.lua" then
			local n
			text, n = text:gsub("\nEats%.ENABLED = true", "\nEats.ENABLED = false", 1)
			seen.switch = seen.switch + n
		end
		return text
	end })
	T.settle(w)
	return w, c, seen
end

test("eats switch: the TOC lists every Eats file after every other Wuber file", function()
	local files = H.tocFiles("Wuber")
	ok(files, "Wuber.toc reads")
	local firstEats, lastOther
	for i, f in ipairs(files or {}) do
		-- (2.7.0) the Stowaways block is a feature of its own and loads after Eats
		if E.isEats(f) then firstEats = firstEats or i elseif not f:find("Stow[/\\]") then lastOther = i end
	end
	ok(firstEats, "the TOC lists the Eats files")
	ok(firstEats and lastOther and firstEats > lastOther, "Eats loads last (first Eats file " .. tostring(firstEats) .. ", last other file " .. tostring(lastOther) .. ")")
	local n = 0
	for _, f in ipairs(files or {}) do if E.isEats(f) then n = n + 1 end end
	eq(n, #E.FILES, "every Eats file is listed once")
end)

test("eats switch: ENABLED = false registers nothing: no event, no net kind, no Eats frame, no saved eats key", function()
	local w, c, seen = load("off")
	eq(seen.files, #E.FILES, "the Eats files load")
	eq(seen.switch, 1, "Switch.lua has the line Eats.ENABLED = true of its own")
	local spy = c.W.eatsSpy
	ok(type(spy) == "table", "the spy ran in front of the first Eats file")
	spy = spy or { on = {}, login = 0, listen = {}, kinds = {} }
	eq(table.concat(spy.on, " "), "", "W.On from Eats")
	eq(spy.login, 0, "W.OnLogin from Eats")
	eq(table.concat(spy.listen, " "), "", "W.Listen from Eats")
	eq(table.concat(spy.kinds, " "), "", "W.NetKind from Eats (no E, no O)")
	eq(table.concat(eatsFrames(c), " "), "", "frames named Wuber...Eats...")
	c:slash("/wuber eats off") -- the word is not known with Eats built out: Settings opens, nothing is saved
	w:advance(6)
	for _, k in ipairs(E.keys(c.W.db)) do
		ok(not k:lower():find("^eats") and not k:lower():find("%.eats"), "saved key " .. k)
	end
	eq(c.W.Eats, nil, "W.Eats is not there")
	-- the same events as a client with no Eats code at all
	local w2, c2 = load("none")
	eq(events(c), events(c2), "the events registered are those of a client without Eats")
	T.clean(w)
	T.clean(w2)
end)

test("eats switch: eatsOff saved: the card says off; /wuber eats on turns it on at once and fires EATS on; off fires off", function()
	local w = T.newWorld()
	local c = E.mage(w, T.TESTCHAR, { saved = { Wuber = { eatsOff = true } } })
	T.settle(w)
	local Eats = c.W.Eats
	ok(type(Eats) == "table", "W.Eats is there")
	if type(Eats) ~= "table" then return end
	eq(Eats.IsOn(), false, "Eats is off")
	local card = E.card(c)
	ok(card and H.visible(card), "the card shows")
	eq(card and E.text(card.title), c.W.L["Wuber Eats is off (Settings)"], "the off line")
	c:slash("/wuber eats on")
	eq(Eats.IsOn(), true, "on at once, no reload")
	eq(c.W.db.eatsOff, nil, "nothing saved for on (the default)")
	local n, last = E.fired(c, "EATS")
	ok(n >= 1, "EATS fired")
	eq(last, "on", "EATS on")
	eq(Eats.CardState(), "on", "the card's state")
	c:slash("/wuber eats off")
	eq(Eats.IsOn(), false, "off at once")
	eq(c.W.db.eatsOff, true, "saved off")
	n, last = E.fired(c, "EATS")
	eq(last, "off", "EATS off")
	ok(card and H.visible(card), "the card shows again")
	eq(card and E.text(card.title), c.W.L["Wuber Eats is off (Settings)"], "the off line again")
	-- a second off fires nothing new
	local before = E.fired(c, "EATS")
	c:slash("/wuber eats off")
	eq((E.fired(c, "EATS")), before, "off again: no second EATS")
	T.clean(w)
end)

test("eats switch: the Settings row Wuber Eats: on/off flips the saved switch and fires EATS", function()
	local w = T.newWorld()
	local c = E.mage(w, T.TESTCHAR)
	T.settle(w)
	local Eats = c.W.Eats
	ok(type(Eats) == "table", "W.Eats is there")
	if type(Eats) ~= "table" then return end
	local Rows = c.W.Mod("UI.Settings.Rows")
	ok(type(Rows.eatsRow) == "function", "the Settings rows have the Eats row")
	if type(Rows.eatsRow) ~= "function" then return end
	local holder = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	holder:SetSize(400, 400)
	local st = c.W.UI.settings
	st.controls = st.controls or {} -- (the panel makes it when Settings first opens; the row alone here)
	local y = Rows.eatsRow(holder, 0)
	ok(y > 0, "the row takes room")
	local sw = c.W.UI.settings.controls.eatsOff
	ok(sw and sw.put and sw.get, "the switch is listed as eatsOff")
	eq(sw.get(), true, "it reads on")
	sw.put(false)
	eq(Eats.IsOn(), false, "off")
	eq(select(2, E.fired(c, "EATS")), "off", "EATS off")
	sw.put(true)
	eq(Eats.IsOn(), true, "on")
	eq(select(2, E.fired(c, "EATS")), "on", "EATS on")
	T.clean(w)
end)
