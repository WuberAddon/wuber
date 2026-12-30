-- Shared by the data tests of the crew page and the setup wizard (version 3): made-up drivers and the promises every
-- Mod.Data keeps. Not a test file. local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)
local T = ...
local eq, ok, H = T.eq, T.ok, T.H
local C = {}

function C.key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- One driver whose window was never opened. o: class, level, knowsRitual, crew = { { name, role, app } } (saved), captain
-- (a saved captain's name), group = { names besides the driver }, classes = { [name] = class }, chr (more saved fields).
function C.driver(o)
	o = o or {}
	local w = T.newWorld()
	local crew = {}
	for _, m in ipairs(o.crew or {}) do crew[#crew + 1] = { name = m[1], role = m[2] or "helper", app = m[3] ~= false } end
	local chr = { captain = o.captain or "", crew = crew }
	for k, v in pairs(o.chr or {}) do chr[k] = v end
	local a = w:addClient(T.ANITA, { spot = "Orgrimmar", class = o.class or "WARLOCK", shards = o.shards or 5,
		level = o.level, knowsRitual = o.knowsRitual, saved = { Wuber = { chars = { [T.ANITA:lower()] = chr } } } })
	a.W.Char().frontDoor = true
	local group = { T.ANITA }
	for _, n in ipairs(o.group or {}) do
		w:addBot(n, { spot = "Orgrimmar", class = (o.classes or {})[n] or "MAGE" })
		group[#group + 1] = n
	end
	if #group > 1 then w:group(group) end
	T.settle(w)
	return w, a, a.W, a.W.Drive
end

function C.crewMod(a) return a.W.Mod("UI.Driver.Crew") end
function C.wizardMod(a) return a.W.Mod("UI.Driver.Wizard") end

-- The crew the engine reports: me first, then list (as DR.Crew gives them).
function C.stubCrew(a, list)
	a.W.Drive.Crew = function()
		local out = { { name = a.player.name, key = a.W.myKey, role = "lock", app = true, me = true, here = true } }
		for _, m in ipairs(list) do
			m.key = m.key or C.key(m.name)
			if m.app == nil then m.app = true end
			if m.here == nil then m.here = true end
			out[#out + 1] = m
		end
		return out
	end
end

-- Every toast a window is told to show, in order.
function C.toasts(a)
	local seen = {}
	local orig = a.W.UI.Toast
	a.W.UI.Toast = function(text, ...)
		seen[#seen + 1] = tostring(text)
		return orig(text, ...)
	end
	return seen
end

function C.find(list, id)
	for _, it in ipairs(list or {}) do if it.id == id then return it end end
	return nil
end

function C.titles(list)
	local out = {}
	for _, it in ipairs(list or {}) do out[#out + 1] = it.title end
	return T.list(out, ", ")
end

local function copy(v)
	if type(v) ~= "table" then return v end
	local t = {}
	for k, x in pairs(v) do t[k] = copy(x) end
	return t
end
C.copy = copy

local function same(a, b, at)
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b, at .. ": " .. tostring(a) .. " / " .. tostring(b)
	end
	for k, v in pairs(a) do
		local yes, where = same(v, b[k], at .. "." .. tostring(k))
		if not yes then return false, where end
	end
	for k in pairs(b) do if a[k] == nil then return false, at .. "." .. tostring(k) .. ": nil / " .. tostring(b[k]) end end
	return true
end

-- plain values and tables only; every button names an act that exists and carries a plain value or one flat table; ids are
-- there and used once
local function plain(Mod, v, at)
	local kind = type(v)
	ok(kind == "string" or kind == "number" or kind == "boolean" or kind == "table", at .. " is a " .. kind)
	if kind ~= "table" then return end
	eq(getmetatable(v), nil, at .. " is no frame or live object")
	if v.act ~= nil then
		eq(type(Mod.Acts[v.act]), "function", at .. ": the act " .. tostring(v.act))
		ok(type(v.label) == "string" and v.label ~= "" or v.title, at .. " has words")
		if type(v.arg) == "table" then
			for k, x in pairs(v.arg) do ok(type(x) ~= "table", at .. ".arg." .. tostring(k) .. " is flat") end
		end
	end
	local ids = {}
	for i, it in ipairs(v) do
		if type(it) == "table" then
			ok(it.id ~= nil, at .. "[" .. i .. "] has an id")
			ok(not ids[it.id], at .. ": the id " .. tostring(it.id) .. " twice")
			ids[it.id] = true
		end
	end
	for k, x in pairs(v) do plain(Mod, x, at .. "." .. tostring(k)) end
end

-- Mod.Data(arg) with the promises of every Data checked: plain; the same answer twice, also into a used table; nothing
-- saved, sent or remembered by asking. Returns a fresh answer.
function C.data(a, Mod, arg, used)
	local w, chr, db = a.world, copy(a.W.Char()), copy(a.W.db)
	local sent, page = #w.addonLog, copy(Mod.page)
	local d = Mod.Data(arg)
	plain(Mod, d, "data")
	ok(same(d, Mod.Data(arg), "data"))
	local yes, where = same(d, Mod.Data(arg, used or Mod.Data(arg)), "data")
	ok(yes, "the same answer in a used table: " .. tostring(where))
	yes, where = same(chr, a.W.Char(), "saved")
	ok(yes, "asking saved something: " .. tostring(where))
	yes, where = same(db, a.W.db, "db")
	ok(yes, "asking changed a setting: " .. tostring(where))
	yes, where = same(page, Mod.page, "page")
	ok(yes, "asking changed what the page remembers: " .. tostring(where))
	eq(#w.addonLog, sent, "asking sent nothing")
	return d
end

-- A click on a button drawn from data: its act with the argument it carried.
function C.click(Mod, o)
	ok(type(o) == "table" and o.act, "a button to click")
	eq(o.off, nil, "the button is on")
	local yes, why = Mod.Acts[o.act](copy(o.arg))
	ok(yes == true or (yes == false and type(why) == "string"), o.act .. " answers true, or false and a reason: " .. tostring(yes) .. ", " .. tostring(why))
	return yes, why
end

return C
