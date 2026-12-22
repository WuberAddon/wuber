-- Cases taken out of tests/round8_d.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Fit = dofile(T.dir .. "/lib/fit.lua")
local newWorld, clean = Fit.freshWorld, T.clean
local FARRA, HAYLEY = "Farra Lock", "Hayley Lock"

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

test("r8 driver: fuel - the tip names me and the crew's Warlocks (unknown counts are not added up)", function()
	local crew = {
		{ name = T.ANITA, key = key(T.ANITA), role = "lock", me = true },
		{ name = FARRA, key = key(FARRA), role = "lock", shards = 9 },
		{ name = HAYLEY, key = key(HAYLEY), role = "lock", shards = 10 },
		{ name = "Pat Helper", key = "pat helper", role = "helper" },
	}
	local w, a, W, DR = console({ shards = 12, crew = crew })
	local _, _, tip = W.Driver.FuelInfo()
	eq(tip, "Soul Shards: you 12 · crew 19 (Farra Lock 9, Hayley Lock 10). Each summon uses one.", "the tip")
	ok(tipOf(a, W.Driver.ui.console.status.fuel):find("you 12 · crew 19", 1, true), "the gauge's own tooltip")
	crew[3].shards = nil
	_, _, tip = W.Driver.FuelInfo()
	eq(tip, "Soul Shards: you 12 · crew 9 (Farra Lock 9, Hayley Lock ?). Each summon uses one.", "an unknown count shows ? and adds nothing")
	DR.Shards = function() return nil end
	_, _, tip = W.Driver.FuelInfo()
	eq(tip, "Soul Shards: not known yet. Each summon uses one.", "unknown")
	clean(w)
end)

local function pages(W)
	local list = {}
	W.Listen("PAGE", function() list[#list + 1] = tostring(W.UI.Fold.Page()) end)
	return list
end

test("r8 driver: fold - raid summons unfold to the raid page (side: the raiders, Summoners)", function()
	local w, a, W, DR = console({ wide = true })
	local D, UI = W.Driver, W.UI
	local seen = pages(W)
	DR.SetMode("raid")
	w:advance(1)
	eq(seen[#seen], "raid", "DRIVE_MODE fired PAGE, now raid")
	eq(UI.Fold.Page(), "raid", "the raid page")
	ok(UI.Fold.IsUnfolded(), "unfolded")
	ok(D.Wide("raid"), "drawn wide")
	D.RefreshNow()
	ok(texts(a):find("Summoners", 1, true), "the summoner strip on the right: " .. texts(a))
	DR.SetMode("sell")
	w:advance(1)
	eq(seen[#seen], "console", "and back to the console")
	ok(not D.Wide("raid"), "the raid page is not wide any more")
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

test("r8 driver e2e: fuel - Ana's gauge is her own shards; its tip names Bea's and Cal's from their windows", function()
	local w, ana, bea, cal, r = crewWorld({ 12, 9, 2 })
	openConsole(ana)
	local D = ana.W.Driver
	local g = D.ui.console.status.fuel
	ok(g and H.visible(g), "the gauge shows")
	eq(g.num.wuberText, "12", "Ana's own 12")
	eq(g.shardText, "12 shards", "Ana's own 12, in words for the tooltip")
	local tip = tipOf(ana, g)
	ok(tip:find("Bea", 1, true) and tip:find("9", 1, true), "Bea's 9 in the tip: " .. tip)
	ok(tip:find("Cal", 1, true) and tip:find("2", 1, true), "Cal's 2 in the tip: " .. tip)
	T.clean(w)
end)
