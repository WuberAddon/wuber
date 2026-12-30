-- (3.0.0) The usual summon time a driver sends (D field 21) is read and kept, and no rider's screen says it or counts with it: every
-- summon counts as W.SUMMON_SECS. Two drivers alike in all but that time stand and are offered the same, whichever of them sends which.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local A, B, SPOT = "anna gray", "bert holt", "Orgrimmar"
local MAP = { { name = "Thunder Bluff, Mulgore", type = "CURRENT", x = 0.44, y = 0.43 }, { name = "Orgrimmar, Durotar", type = "REACHABLE", cost = 50, x = 0.63, y = 0.56 } }

-- says: the seconds Anna and Bert send (nil: none)
local function setup(a, b)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.SetAdvanced(true)
	W.drivers = {}
	for key, secs in pairs({ [A] = a or false, [B] = b or false }) do
		W.drivers[key] = { name = key == A and "Anna Gray" or "Bert Holt", key = key, dest = SPOT, price = 10000, state = "open", team = 3, crew = 3, queue = 0,
			seats = 4, service = key == A and "Anna Gray" or "Bert Holt", heard = r.env.GetTime(), avgSummon = secs or nil }
	end
	W.FlightCost = function() return 50, true, 1 end
	W.FlightTime = function() return 300, "own" end
	W.TravelSaved = function() return 300, "same continent", true end
	W.Fire("DRIVERS")
	return w, r, W
end

local function keys(list)
	local out = {}
	for i, d in ipairs(list or {}) do out[i] = tostring(d.key) end
	return table.concat(out, " ")
end

-- every word on the screen, and every tooltip of what is on it
local function words(r)
	local out = {}
	local function walk(f)
		if f.IsVisible and not f:IsVisible() then return end
		for _, rg in ipairs({ f:GetRegions() }) do
			local t = rg.GetText and rg:IsVisible() and rg:GetText()
			if type(t) == "string" and t ~= "" then out[#out + 1] = t end
		end
		local tip = rawget(f, "wuberTip")
		if type(tip) == "table" then
			for _, name in ipairs({ "title", "text" }) do
				local v = tip[name]
				if type(v) == "function" then v = select(2, pcall(v, f)) end
				if type(v) == "string" then out[#out + 1] = v end
			end
		end
		for _, ch in ipairs({ f:GetChildren() }) do walk(ch) end
	end
	walk(r.env.UIParent)
	return (table.concat(out, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%d%d?:%d%d", "clock"))
end

local function gameTip(r)
	local out = {}
	for i, line in ipairs(T.S[r.env.GameTooltip].tipLines or {}) do out[i] = type(line) == "table" and tostring(line[1] or line.text) or tostring(line) end
	return (table.concat(out, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- all a rider sees and is offered: { what, words }
local function rider(a, b)
	local w, r, W = setup(a, b)
	local UI, DL, out = W.UI, W.DriverList, {}
	local function add(what, v) out[#out + 1] = { what, tostring(v) } end
	for _, order in ipairs({ "best", "offer", "list", "ready", "price" }) do add("the list by " .. order, keys(DL.Sorted(order))) end
	add("the screens' list", keys(UI.Drivers()))
	add("who is asked for the place", keys(DL.OpenFor(SPOT)))
	add("the booking's plan", keys(W.Booking.Plan(SPOT, 100000).drivers))
	local g = DL.PlaceGroups(UI.Drivers())[1]
	add("the place's group", g.fastest.key .. " " .. keys(g.drivers))
	local x, y = W.drivers[A], W.drivers[B]
	add("ties", table.concat({ tostring(W.PickBefore(x, y)), tostring(W.PickBefore(y, x)), tostring(W.LowerFare(x, y)), tostring(W.LowerFare(y, x)) }, " "))
	add("how strongly they show", tostring((UI.Prominence(UI.Driver(A)))) .. " " .. tostring((UI.Prominence(UI.Driver(B)))))
	UI.Toggle(true)
	UI.Show("home") UI.state.homeList = true UI.RefreshNow() w:advance(1)
	add("Ride home", words(r))
	for _, key in ipairs({ A, B }) do
		add("the row of " .. key, table.concat(UI.state.cards[key].says, " | "))
		UI.Show("confirm", key) w:advance(3)
		add("the page of " .. key, words(r))
		local info = W.Mod("UI.Rider.Booking").DialInfo(UI.Driver(key), 10000)
		add("fly or summon with " .. key, info.wait .. " " .. info.timeSaved)
	end
	UI.Show("place", SPOT) w:advance(3)
	add("the page of the place", words(r))
	UI.Toggle(false) w:advance(2)
	-- the flight map: the card beside it, at every length of flight, and the tag with its tooltip
	local Bird, picks = W.Mod("UI.Bird"), {}
	for _, secs in ipairs({ 80, 90, 120, 300, 900, 1000 }) do
		W.FlightTime = function() return secs, "own" end
		local d, info = Bird.Pick()
		picks[#picks + 1] = secs .. ":" .. tostring(d and d.key) .. ":" .. tostring(info and info.back)
	end
	add("Skip the bird", table.concat(picks, " "))
	W.FlightTime = function() return 80, "own" end
	add("Skip the bird, why not", Bird.Why())
	W.FlightTime = function() return 300, "own" end
	w:openTaxiMap(r, MAP) w:advance(1)
	add("the flight map", words(r))
	for _, p in ipairs(W.Mod("UI.FlightPins").Pins()) do
		if p.tag and H.visible(p.tag) then
			r:hoverOn(p.tag) w:advance(0.5)
			add("the tag on the flight map", p.driver .. "\n" .. words(r) .. "\n" .. gameTip(r))
		end
	end
	eq(out[#out][1], "the tag on the flight map", "control: the tag was looked at")
	ok(out[#out][2]:find("summon to Orgrimmar · " .. W.SUMMON_SECS .. " sec", 1, true), "its tooltip says the shared time: " .. out[#out][2])
	T.clean(w)
	return out
end

test("v3 no time: two drivers alike but for the time they send stand and are offered the same, whoever sends which", function()
	local none = rider()
	ok(#none >= 20, "control: every place was looked at (" .. #none .. ")")
	for _, says in ipairs({ { 20, 900 }, { 900, 20 }, { nil, 900 }, { 20, nil } }) do
		local got = rider(says[1], says[2])
		eq(#got, #none, "as many places")
		for i, one in ipairs(got) do eq(one[2], none[i][2], ("%s, %s s and %s s sent"):format(one[1], tostring(says[1]), tostring(says[2]))) end
	end
end)

test("v3 no time: no screen, card, tag or tooltip says a time a driver sends", function()
	for _, says in ipairs({ { 20, 900 }, { 900, 20 }, { 47, 77 } }) do
		for _, one in ipairs(rider(says[1], says[2])) do
			for _, bad in ipairs({ "20 sec", "15 min", "47 sec", "77 sec", "Usually about", "· usually" }) do
				ok(not one[2]:find(bad, 1, true), one[1] .. " says '" .. bad .. "': " .. one[2])
			end
		end
	end
end)
