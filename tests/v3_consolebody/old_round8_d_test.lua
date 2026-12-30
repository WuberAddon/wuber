-- Cases taken out of tests/round8_d.lua when version 3 was split up: they look at the screens of the part "consolebody" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Fit = dofile(T.dir .. "/lib/fit.lua")
local newWorld, clean = Fit.freshWorld, T.clean

local function key(n) return n:lower() end

-- a driver with the console open; o.queue = the customers, o.shards = my shards (nil: unknown)
local function console(o)
	o = o or {}
	local w = newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	local cs = o.queue or {}
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	DR.IsOpen = function() return o.closed ~= true end
	DR.Shards = function() return o.shards end
	if o.crew then DR.Crew = function() return o.crew end end
	if o.prepare then o.prepare(a, W, DR) end
	-- (2.3) the harness screen is 1920 wide: the console unfolds by itself unless told not to
	if o.wide then
		a.wide = true -- the harness keeps old tests folded unless they opt in
		W.db.coach = true
		W.UI.WindowWide(true)
	elseif W.UI and W.UI.WindowWide then
		W.UI.WindowWide(false)
	end
	T.openDrive(a)
	if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("console") end
	w:advance(2)
	W.Driver.RefreshNow()
	w:advance(1)
	return w, a, W, DR
end

local function texts(c) return table.concat(c:visibleTexts(), " | ") end

-- a control's tooltip, as the player hovers it (all its lines, joined)
local function tipOf(c, f)
	local S = H.state
	local gt = c.env.GameTooltip
	S[gt].tipLines = {}
	local fn = S[f].scripts and S[f].scripts.OnEnter
	ok(fn, "the control has a tooltip")
	fn(f)
	local out = {}
	for _, l in ipairs(S[gt].tipLines or {}) do out[#out + 1] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l) end
	return table.concat(out, "\n")
end

---------------------------------------------------------------------------
-- 5.6 pvp: the console's chip
---------------------------------------------------------------------------

-- a picture drawn in one of the theme's colours
local function tinted(W, icon, name)
	local r, g, b = icon:GetVertexColor()
	local R, G, B = W.Theme.RGB(name)
	return math.abs(r - R) < 0.01 and math.abs(g - G) < 0.01 and math.abs(b - B) < 0.01
end

test("r8 driver: pvp - 'Danger nearby · riders are warned' on the console at level 1 (amber) and 2 (red)", function()
	local level = 2
	local w, a, W, DR = console({ prepare = function(_, W2, DR2)
		DR2.DangerLevel = function() return level, 120 end
	end })
	local D = W.Driver
	local v = D.ui.console
	ok(v.pvp and T.H.visible(v.pvp), "the chip shows")
	ok(tipOf(a, v.pvp):find("fought enemy players 2 min ago", 1, true), "the tip says when")
	eq(v.pvp.text.wuberText, "Danger nearby · riders are warned", "its words")
	ok(tinted(W, v.pvp.icon, "red"), "red at level 2")
	level = 1
	D.RefreshNow()
	ok(tinted(W, v.pvp.icon, "amber"), "amber at level 1")
	level = 0
	D.RefreshNow()
	ok(not v.pvp:IsShown(), "gone at level 0")
	clean(w)
end)

---------------------------------------------------------------------------
-- SPEC7 8.2: two-client scenarios over the real wire (the driver's screens only)
---------------------------------------------------------------------------

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"

local function crewSaved(me, names, captain)
	local crew = {}
	for _, n in ipairs(names) do
		if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
	end
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

-- a three-window crew (open, Ana captain) with their own Soul Shards, and a 2.3.0 rider at Orgrimmar
local function crewWorld(shards)
	local w = H.NewWorld({})
	local names = { ANA, BEA, CAL }
	local cs = {}
	for i, name in ipairs(names) do
		cs[i] = w:addClient(name, { spot = SPOT, class = "WARLOCK", shards = shards[i],
			saved = { Wuber = crewSaved(name, names, ANA) } })
	end
	local r = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	r.W.VERSION = "2.3.0"
	w:group(names)
	w:advance(15)
	cs[1].W.Drive.SetOpen(true)
	w:advance(8)
	return w, cs[1], cs[2], cs[3], r
end

-- the Drive tab open on this window, folded unless wide
local function openConsole(c, wide)
	if wide then
		c.wide = true
		c.W.db.coach = true
	end
	c.W.UI.WindowWide(wide == true)
	T.openDrive(c)
	c.world:advance(2)
	c.W.Driver.RefreshNow()
end

test("r8 driver e2e: Cal fights an enemy player; Ana's console shows the PvP chip", function()
	local w, ana, bea, cal, r = crewWorld({ 12, 9, 7 })
	openConsole(ana)
	local v = ana.W.Driver.ui.console
	ok(not (v.pvp and v.pvp:IsShown()), "calm: no chip")
	w:addBot("Ally Foe", { faction = "Alliance", spot = SPOT })
	w:advance(1)
	w:pvpFight(cal, "Ally Foe")
	w:advance(8)
	ana.W.Driver.RefreshNow()
	ok(v.pvp and H.visible(v.pvp), "the chip shows on Ana's console: " .. texts(ana))
	eq(v.pvp.text.wuberText, "Danger nearby · riders are warned", "its words")
	ok(tinted(ana.W, v.pvp.icon, "red"), "a hot drop: red")
	T.clean(w)
end)
