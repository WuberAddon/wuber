-- Cases taken out of tests/round8_d.lua when version 3 was split up: they look at the screens of the part "earnings" and nothing else,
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

---------------------------------------------------------------------------
-- 5.5 cut: casts and clicks, the fair split, "Post to party"
---------------------------------------------------------------------------

local CUT = {
	{ name = T.ANITA, key = key(T.ANITA), casts = 5, clicks = 0, share = 21000 },
	{ name = FARRA, key = key(FARRA), casts = 0, clicks = 9, share = 14000 },
	{ name = HAYLEY, key = key(HAYLEY), casts = 0, clicks = 8, share = 13000 },
}

local function crewOf()
	return {
		{ name = T.ANITA, key = key(T.ANITA), role = "lock", me = true },
		{ name = FARRA, key = key(FARRA), role = "lock", shards = 9 },
		{ name = HAYLEY, key = key(HAYLEY), role = "helper" },
	}
end

test("r8 driver: earnings - (2.3.2, S4) the headline gold-per-hour figure is never cut and stays clear of Me | Crew", function()
	local w, a, W, DR = console({ shards = 12, crew = crewOf() })
	local D = W.Driver
	D.ShowScreen("earnings")
	w:advance(1)
	local s = W.UI.drive.screens.earnings
	for _, per in ipairs({ 9999, 99999, 12340000, 123450000 }) do
		DR.LogTotals = function() return { copper = per, tips = 0, rides = 3, asks = 0, match = 0, open = 60, wreq = 0, wdec = 0, rivals = 0 } end
		s.update()
		local what = s.per.wuberText .. " (" .. per .. "c/h)"
		ok(not T.H.truncation(s.per), what .. " is not cut short")
		local need = W.Theme.MeasureText(s.per.wuberText, s.per.wuberPx or 40, "bold")
		ok(need <= s.per:GetWidth(), what .. " needs " .. need .. ", the label has " .. s.per:GetWidth())
		ok(s.per:GetLeft() + s.per:GetWidth() <= s.who:GetLeft(), what .. " runs under Me | Crew")
	end
	clean(w)
end)

test("r8 driver: iou - Earnings counts the rainchecks given and used", function()
	local w, a, W, DR = console({ prepare = function(a2, W2, DR2)
		local t = a2.env.time()
		DR2.Rainchecks = function()
			return {
				{ id = "a", state = "active", issued = t - 60 }, { id = "b", state = "used", issued = t - 120 },
				{ id = "c", state = "offered", issued = t - 30 },
			}
		end
	end })
	local D = W.Driver
	eq(select(1, D.RaincheckCounts()), 2, "given (an offer still waiting is not)")
	eq(select(2, D.RaincheckCounts()), 1, "used")
	D.ShowScreen("earnings")
	w:advance(1)
	local s = W.UI.drive.screens.earnings
	ok(s.iou and T.H.visible(s.iou), "the line")
	eq(s.iou.text.wuberText, "Rainchecks: given 2 · used 1", "its words")
	DR.Rainchecks = function() return {} end
	s.update()
	ok(not s.iou:IsShown(), "none given: no line")
	clean(w)
end)

test("r8 driver: fold - Earnings unfolded: numbers left, the heatmap and the shift's split right", function()
	local w, a, W, DR = console({ wide = true, crew = crewOf(), prepare = function(_, W2, DR2)
		DR2.Cut = function() return CUT, "clicks" end
	end })
	local D, UI = W.Driver, W.UI
	D.ShowScreen("earnings")
	w:advance(1)
	eq(UI.Fold.Page(), "earnings", "the earnings page")
	ok(UI.Fold.IsUnfolded(), "unfolded")
	local s = W.UI.drive.screens.earnings
	ok(s.side, "its side pane")
	ok(s.heatW and T.H.visible(s.heatW) and s.heatW:GetParent() == s.side.content, "the heatmap is on the right")
	ok(not s.heat:IsShown(), "not under the numbers")
	eq(s.heatW:GetWidth(), 324, "324 wide (18 px padding)")
	local pane = UI.Fold.Pane()
	eq(math.floor(s.heatW:GetLeft() - pane:GetLeft() + 0.5), 18, "18 from the pane's left")
	ok(s.cutW and T.H.visible(s.cutW) and s.cutW:GetParent() == s.side.content, "the shift's split on the right (any view)")
	ok(math.abs(pane:GetRight() - s.cutW:GetRight() - 18) < 0.5, "18 from the pane's right")
	ok(s.frame.bgMid:IsShown(), "the screen's background has no right edge (no divider)")
	UI.Fold.Toggle()
	w:advance(1)
	s.update()
	ok(T.H.visible(s.heat) and s.heat:GetParent() == s.content, "folded: the heatmap is back under the numbers")
	-- (2.3.2, S4) folded, the Me view shows the fair split too (in the one column, not the side pane)
	ok(s.cut and s.cut:IsShown() and not s.cutW:IsShown(), "folded, Me view: the fair split card, in the column")
	ok(not s.frame.bgMid:IsShown(), "folded: the one background as before")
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

test("r8 driver e2e: raincheck - Wuber's paid ride fails; Ana's alert opens Give raincheck; Wuber accepts; Earnings counts it", function()
	local w, ana, bea, cal, r = crewWorld({ 12, 9, 7 })
	local TESTCHAR = T.TESTCHAR
	openConsole(ana)
	local DR, D = ana.W.Drive, ana.W.Driver
	-- Wuber books Ana and pays by trade (Ana steps over to Orgrimmar for it, then back)
	ok(r.W.RequestRide(key(ANA)), "Wuber asks Ana")
	w:advance(9)
	local c = DR.customers[key(TESTCHAR)]
	ok(c and c.wuberRide, "Ana took the Wuber ride")
	local ride = c and c.wuberRide
	w:move(ANA, "Orgrimmar")
	w:advance(1)
	ok(w:openTrade(w:player(ANA), w:player(TESTCHAR)), "a trade")
	w:tradeMoney(w:player(TESTCHAR), tonumber(c.price) or 5000)
	w:tradeAccept(w:player(ANA))
	w:tradeAccept(w:player(TESTCHAR))
	w:advance(1)
	ok(r.W.ride and r.W.ride.paid, "Wuber paid by trade")
	w:move(ANA, SPOT)
	w:advance(1)
	-- the summon never comes: Wuber gives up; Ana's window has the paid ride, ended
	ok(r.W.CancelRide(), "Wuber cancels")
	w:advance(3)
	local okE, why = DR.RaincheckEligible(ride)
	ok(okE, "the book: eligible (" .. tostring(why) .. ")")
	-- Wuber asks (the real V ask); Ana's alert
	ok(r.W.Raincheck.Ask(r.W.ride.id), "Wuber asks for a raincheck")
	w:advance(2)
	ok(texts(ana):find("asks for a raincheck", 1, true), "Ana's alert: " .. texts(ana))
	ana:clickText("asks for a raincheck", { pattern = true })
	w:advance(1)
	local m = ana.W.UI.drive.menu
	ok(m and m.frame.open and H.visible(m.items.raincheck), "Give raincheck for that ride")
	ana:clickOn(m.items.raincheck)
	w:advance(2)
	ok(texts(ana):find("Raincheck offered to Wuber", 1, true), "Ana's note: " .. texts(ana))
	local id, mine
	for k, v in pairs(r.W.db.rainchecks or {}) do id, mine = k, v end
	ok(mine and mine.state == "offered", "Wuber's copy: offered")
	-- Wuber accepts: active in Ana's book, counted on her Earnings
	ok(r.W.Raincheck.Accept(id), "Wuber accepts")
	w:advance(2)
	eq(ana.W.db.drive.iou[id] and ana.W.db.drive.iou[id].state, "active", "Ana's book: active")
	D.ShowScreen("earnings")
	w:advance(1)
	local s = ana.W.UI.drive.screens.earnings
	s.update()
	ok(s.iou and H.visible(s.iou), "the rainchecks line shows")
	eq(s.iou.text.wuberText, "Rainchecks: given 1 · used 0", "given 1")
	T.clean(w)
end)
