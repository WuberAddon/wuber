-- Cases taken out of tests/round6_ui.lua when version 3 was split up: they look at the screens of the part "earnings" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, clean = T.newWorld, T.clean
local function texts(c) return list(c:visibleTexts(), " | ") end
local function has(c, pattern, plain) return #c:findText(pattern, false, plain) > 0 end

local function openTab(c, tab)
	c.W.db.coach = true
	c.W.UI.Toggle(true)
	c.world:advance(2.5)
	c:clickText(tab or "Drive")
	c.world:advance(1)
end

---------------------------------------------------------------------------
-- heatmap (#28): the in-game heatmap on Earnings
---------------------------------------------------------------------------

test("r6 ui: heatmap - Earnings draws a 7 x 24 grid from DR.Heatmap; a tap says that hour's numbers; no tools\\heatmap.cmd", function()
	local w = newWorld()
	local a = w:addClient(T.ANA, { spot = "Undercity", class = "WARLOCK" })
	w:advance(15)
	local DR = a.W.Drive
	a.W.Char().wizard = true
	local asked
	DR.Heatmap = function(days, scope)
		asked = days
		local g = { max = 30000, days = days }
		for d = 0, 6 do
			g[d] = {}
			for h = 0, 23 do g[d][h] = { copper = 0, rides = 0, open = 0, asks = 0 } end
		end
		g[2][20] = { copper = 15000, rides = 2, open = 30, asks = 1, perHour = 30000 }
		g[5][9] = { copper = 0, rides = 0, open = 0, asks = 3 }
		return g
	end
	openTab(a)
	a.W.UI.ShowDrive("earnings")
	w:advance(1)
	local e = a.W.UI.drive.screens.earnings
	ok(not has(a, "heatmap.cmd", true), "no tool to run: " .. texts(a))
	ok(has(a, "Best hours, last 7 days", true), texts(a)) -- (round 7: the card's title; word rule: "Best hours, last N days")
	local hm = e.heat
	eq(#hm.cells, 168, "7 x 24 squares")
	ok(asked and asked >= 7, "at least a week asked: " .. tostring(asked))
	local tue8
	for _, b in ipairs(hm.cells) do if b.wday == 2 and b.hour == 20 then tue8 = b end end
	ok(tue8, "Tue 20:00")
	eq(hm.byId[hm.data.best or -1], tue8, "the brightest square")
	H.runScript(tue8, "OnClick", "LeftButton")
	-- (round 7: the pill as in the mockup, "Fri 20:00 · 4g/hr · ..."; round 13: "g/h", as the chart)
	-- folded, too long for one line: two even lines in a taller pill (never cut)
	eq((hm.info:GetText() or ""):gsub("\n", " · "), "Tue 20:00 · 3g/h · 2 rides · open 30 min · 1 rider asked", "the numbers")
	ok(has(a, "1 rider asked", false), "on screen: " .. texts(a))
	-- no data: the empty line
	DR.Heatmap = function() return nil end
	e.update()
	ok(has(a, "Open for a few hours and your best times light up here.", true), texts(a))
	clean(w)
end)
