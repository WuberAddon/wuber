-- Version 3, the driver's page (UI/Rider/Confirm.lua): in a language with long words it can be a little too tall. The comparison gives its
-- scale then, so that its last card is read without scrolling, and the page comes out the same at every redraw. Loaded by
-- tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local METRICS = dofile("tools/preview/textlayout.lua") -- (the shipped fonts' own widths: words wrap as in the game)
local KEY = "mia runner"

-- a rider in Orgrimmar on the page of a dear driver, nine minutes by flight path away
local function open(loc)
	H.textMetrics = METRICS
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", class = "PRIEST", screenW = 1365, screenH = 768, locale = loc, languageOn = loc ~= nil,
		saved = { Wuber = { coach = true, sizeAsked = true, advanced = true, groupFinder = false, heardSellers = false, tipsOn = false } } })
	T.settle(w)
	w:advance(20)
	local W = r.W
	W.SetAdvanced(true)
	W.TIMEGOLD_ON, W.db.timeValue = true, 100000
	W.drivers[KEY] = { name = "Mia Runner", key = KEY, dest = "Ratchet", price = 90000, state = "open", team = 3, crew = 3, queue = 0, avgSummon = 45,
		service = "Mia's Rides", note = "Portal by the bank, two clickers here", heard = r.env.GetServerTime() }
	W.TravelSaved = function() return 540, "same continent", true end
	W.FlightTime = function() return 540, "own" end
	W.FlightCost = function() return 2300, true, 1 end
	W.FlightRoute = function() return nil end
	W.OwnWay = function() return { state = "known" } end
	W.UI.Toggle(true)
	w:advance(2.5)
	W.UI.Show("confirm", KEY)
	w:advance(2)
	return w, W, W.UI.state.screens.confirm
end

test("v3 the driver's page: its last card is in sight without scrolling, in ten languages, and stays there", function()
	local gave = 0
	for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		local w, W, s = open(loc ~= "enUS" and loc or nil)
		local was
		eq(s.gold:IsShown(), false, loc .. ": (3.0.0) no card about what time is worth")
		local last = s.dial
		for _, f in ipairs({ s.about, s.signs, s.note }) do if H.visible(f) and f:GetBottom() < last:GetBottom() then last = f end end
		for sec = 1, 5 do
			W.UI.Refresh(true)
			w:advance(1)
			eq(last:GetAlpha(), 1, loc .. ": not faded at the page's edge")
			ok(last:GetBottom() >= s.column.scroll:GetBottom() - 0.5, loc .. ": whole in sight")
			local at = ("scale %s, the line at %.1f"):format(tostring(s.dial.scale:IsShown()), last:GetTop())
			ok(was == nil or was == at, ("%s, second %d: %s; before: %s"):format(loc, sec, at, tostring(was)))
			was = at
		end
		if not s.dial.scale:IsShown() then gave = gave + 1 end
		H.textMetrics = nil
		eq(#w.errors, 0, table.concat(w.errors, "\n"))
		T.clean(w)
	end
	eq(gave, 0, "(3.0.0) without the card about what time is worth every language has room for the scale")
end)
