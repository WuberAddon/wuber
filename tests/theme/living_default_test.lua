-- Living themes, lane A: a player who never opens the skin setting sees exactly what they see today.
-- Also: a chosen skin survives a login and a /reload with the old file list; the setup card never opens by itself.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local LEGACY = { "classic", "daylight", "night", "fel", "ember", "contrast", "parchment", "ocean", "rose" }
local SKINS = { "arcane_plasma", "fel_fire", "liquid_gold", "molten", "frost", "shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe" }

local function same(a, b, what)
	if type(a) == "table" and type(b) == "table" then
		for k, v in pairs(a) do same(v, b[k], what .. "." .. tostring(k)) end
		for k in pairs(b) do ok(a[k] ~= nil, what .. "." .. tostring(k) .. " present") end
	else
		eq(a, b, what)
	end
end

local function client(w, saved, rewrite)
	return w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 100000, allowMissing = true,
		saved = saved, rewrite = rewrite, simple = true })
end

-- the Living Themes files load as empty chunks, as after a /reload with the old file list
local function oldFileList(addon, file, text)
	local f = file:gsub("\\", "/")
	if addon == "Wuber" and (f:find("^Theme/Skins/") or f:find("^FX/Living/")) then return "" end
	return text
end

local function skinRegistered(c)
	return type(c.W.Theme.Skins) == "table" and c.W.Theme.THEMES.fel_fire ~= nil
end

for _, id in ipairs(SKINS) do
	test("living default: a chosen skin (" .. id .. ") is kept by the next login", function()
		local w = T.newWorld()
		local c = client(w, { Wuber = { theme = id, quickSetupDone = true } })
		T.settle(w)
		eq(c.W.db.theme, id, "db.theme still " .. id .. " after InitDB")
		eq(c.W.Theme.activeTheme, id, "the skin is the active look")
		T.clean(w)
	end)
end

test("living default: a skin chosen in Settings comes back after a /reload", function()
	local w = T.newWorld()
	local c = client(w, { Wuber = { quickSetupDone = true } })
	T.settle(w)
	c.W.Theme.SetTheme("fel_fire")
	eq(c.W.db.theme, "fel_fire", "chosen")
	local c2 = w:reload(c)
	w:advance(5)
	eq(c2.W.db.theme, "fel_fire", "kept")
	eq(c2.W.Theme.activeTheme, "fel_fire", "applied")
	T.clean(w)
end)

test("living default: an unknown theme id still falls back to classic", function()
	local w = T.newWorld()
	local c = client(w, { Wuber = { theme = "no_such_look", quickSetupDone = true } })
	T.settle(w)
	eq(c.W.db.theme, "classic", "unknown id reset")
	T.clean(w)
end)

test("living default: /reload with the old file list keeps the saved skin and shows classic colours, no errors", function()
	local w = T.newWorld()
	local c = client(w, { Wuber = { theme = "fel_fire", quickSetupDone = true } }, oldFileList)
	T.settle(w)
	ok(not skinRegistered(c), "the skin files are not loaded in this window")
	eq(c.W.db.theme, "fel_fire", "the saved choice is not overwritten")
	eq(c.W.Theme.activeTheme, "classic", "the look is classic")
	eq(c.W.Theme.ThemeId(), "classic", "ThemeId falls back")
	for k, v in pairs(c.W.Theme.THEMES.classic.c) do
		same(c.W.Theme.C[k], v, "classic colour " .. k)
	end
	w:advance(30)
	T.clean(w) -- no Lua errors
	-- the full restart brings it back
	local saved = w:logout(c)
	local c2 = client(w, saved)
	T.settle(w)
	eq(c2.W.db.theme, "fel_fire", "still saved after the full restart")
	eq(c2.W.Theme.activeTheme, "fel_fire", "comes back")
	T.clean(w)
end)

test("living default: the setup card never opens by itself, fresh profile or existing profile", function()
	for _, saved in ipairs({ false, { Wuber = { theme = "night", advanced = false, tipsSeen = {} } }, { Wuber = { quickSetupDone = false } } }) do
		local w = T.newWorld()
		local c = client(w, saved or nil)
		T.settle(w)
		w:advance(60)
		local f = c.env.WuberQuickSetupFrame
		ok(f == nil or not f:IsShown(), "WuberQuickSetupFrame not shown")
		eq(c.W.UI.QuickSetup.IsShown(), false, "QuickSetup.IsShown")
		T.clean(w)
	end
end)

test("living default: /wuber theme setup still opens the setup card", function()
	local w = T.newWorld()
	local c = client(w)
	T.settle(w)
	eq(c.W.UI.QuickSetup.Open(), true, "Open")
	eq(c.W.UI.QuickSetup.IsShown(), true, "shown on request")
	c.W.UI.QuickSetup.Close()
	eq(c.W.UI.QuickSetup.IsShown(), false, "closed")
	T.clean(w)
end)

test("living default: a player who never opens the skin setting sees exactly what they see today", function()
	for _, case in ipairs({ { name = "fresh", saved = nil, theme = "classic" },
		{ name = "night", saved = { Wuber = { theme = "night", quickSetupDone = true } }, theme = "night" } }) do
		local w = T.newWorld()
		local c = client(w, case.saved)
		T.settle(w)
		local Th, W = c.W.Theme, c.W
		eq(Th.activeTheme, case.theme, case.name .. ": active look after login")
		W.UI.Show("home")
		w:advance(60)
		eq(Th.activeTheme, case.theme, case.name .. ": active look after 60 s")
		eq(W.db.theme, case.theme, case.name .. ": saved look")
		for k, v in pairs(Th.THEMES[case.theme].c) do
			-- (3.0.0) on the glass the grey words are lighter, so that they read there (tests/v3_foundation/glass_table_test.lua)
			if k ~= "muted" or not Th.GlassWindow() then same(Th.C[k], v, case.name .. ": T.C." .. tostring(k)) end
		end
		local M, P = W.FX.Motion.Stats(), W.FX.Particles.Stats()
		eq(M.registered, 0, case.name .. ": no motion registered")
		eq(M.active, 0, case.name .. ": no motion active")
		eq(M.driverShown, false, case.name .. ": motion driver hidden")
		eq(P.layers, 0, case.name .. ": no particle layers")
		eq(P.driverRunning, false, case.name .. ": particle driver stopped")
		ok(W.db.colorblind ~= true, case.name .. ": colourblind off")
		T.clean(w)
	end
end)

test("living default: every legacy theme paints the same T.C as its table says", function()
	local w = T.newWorld()
	local c = client(w)
	c.W.db.firstOpen = nil -- (the window opens by itself at a new player's first login: tests/v3_first_open/; here it stays shut)
	T.settle(w)
	local Th = c.W.Theme
	for _, id in ipairs(LEGACY) do
		ok(Th.THEMES[id], id .. " exists")
		Th.ApplyTheme(id, true)
		eq(Th.activeTheme, id, id .. " applied")
		for k, v in pairs(Th.THEMES[id].c) do
			same(Th.C[k], v, id .. ": T.C." .. tostring(k))
		end
	end
	Th.ApplyTheme("classic", true)
	T.clean(w)
end)
