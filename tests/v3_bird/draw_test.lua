-- Version 3, UI.Bird: the cards as a player uses them: what a click opens, what the x does, where the cards stand and when they go.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local said = assert(loadfile(T.dir .. "/v3_bird/said.lua"))()

local NODES = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 580, x = 0.47, y = 0.44 } }

local function rider(o)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, o or { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.drivers = { ["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Tarren Mill", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime() } }
	W.FlightCost = function() return 2300, 1 end
	W.FlightTime = function() return 540, "est" end
	return w, r, W, W.Mod("UI.Bird")
end

local function nextStop(w, r, W, Mod)
	W.Booking.ON = true
	W.Booking.Plan = function() return { drivers = { { driver = W.UI.Driver("mia runner") } } } end
	W.Heading.Best = function() return { place = "Tarren Mill", since = r.env.GetTime() } end
	ok(Mod.TryNextStop(true), "the Next stop card comes")
	w:advance(1)
	return Mod.NextStopCard()
end

-- what the page that opened asks for first counts as the player's own pick: UI.Picked was said in the click, before the page
local function order(W)
	local seen = {}
	local picked, show = W.UI.Picked, W.UI.Show
	W.UI.Picked = function(...) seen[#seen + 1] = "picked " .. tostring((...)) return picked(...) end
	W.UI.Show = function(page, what, ...) seen[#seen + 1] = page .. " " .. tostring(what) return show(page, what, ...) end
	return seen
end

test("v3 bird: Book and the card itself open that driver's page, say so first, and ask nobody", function()
	for _, part in ipairs({ "book", "hit" }) do
		local w, r, W, Mod = rider()
		w:openTaxiMap(r, NODES)
		w:advance(0.5)
		local c = Mod.Card()
		eq(said(c), "Summon 30 sec Fly about 9 min Mia · Tarren Mill · 50s")
		local seen, sent = order(W), #w.addonLog
		local at = H.rect(c)
		if part == "hit" then r:clickAt(at.l + 40, at.b + at.h - 30) else r:clickOn(c.book) end
		w:advance(1)
		eq(table.concat(seen, ", ", 1, 2), "picked request, confirm mia runner", part)
		eq(W.UI.state.confirmKey, "mia runner") ok(not H.visible(c), "the card is gone")
		ok(r.env.TaxiFrame:IsShown(), "the flight map stays")
		eq(#w.addonLog, sent, "nothing was sent")
		T.clean(w)
	end
end)

test("v3 bird: Next stop: Summon me opens the place; Not now and the x both keep it quiet for 15 minutes", function()
	local w, r, W, Mod = rider()
	local c = nextStop(w, r, W, Mod)
	eq(said(c), "Next stop Tarren Mill? Mia · 30 sec · 50s")
	local seen = order(W)
	r:clickOn(c.summon)
	w:advance(1)
	eq(table.concat(seen, ", ", 1, 2), "picked request, place Tarren Mill")
	T.clean(w)
	for _, part in ipairs({ "notNow", "x" }) do
		w, r, W, Mod = rider()
		c = nextStop(w, r, W, Mod)
		r:clickOn(c[part])
		w:advance(1)
		ok(not H.visible(c), part .. " puts it away")
		W.Heading.Best = function() return { place = "Undercity", since = r.env.GetTime() } end
		w:advance(800)
		eq(Mod.TryNextStop(), false, part .. ": nothing for a while")
		T.clean(w)
	end
end)

test("v3 bird: the x at a dock keeps only that place quiet; Book does not", function()
	local w, r, W, Mod = rider({ spot = "Orgrimmar", faction = "Horde", screenW = 1365, screenH = 768 })
	W.drivers["mia runner"].dest = "Undercity"
	r.player.mapID, r.player.x, r.player.y, r.player.subzone, r.player.zone = 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar"
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	local c = Mod.Card()
	eq(said(c), "Skip the zeppelin? Mia summons to Undercity · 50s")
	Mod.Hide()
	w:advance(0.5)
	r:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(0.5)
	ok(H.visible(c), "put away by Wuber: a new visit shows it again")
	r:clickOn(c.x)
	w:advance(0.5)
	r:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(6)
	ok(not H.visible(c), "put away with its x: not again")
	T.clean(w)
end)

test("v3 bird: a flight map that goes without a word takes the card along, and it never jumps first, also when Wuber opens or turns a page then", function()
	for _, then_ in ipairs({ "nothing", "window", "page" }) do
		local w, r, W, Mod = rider()
		w:openTaxiMap(r, NODES)
		w:advance(0.5)
		local c = Mod.Card()
		local at = H.rect(c)
		r.env.TaxiFrame:SetScript("OnHide", nil) -- (this script tells the game, which sends TAXIMAP_CLOSED)
		r.env.TaxiFrame:Hide()
		ok(H.visible(c), "no event came")
		if then_ == "window" then W.UI.Toggle(true) elseif then_ == "page" then W.Fire("PAGE", "home") end
		for _ = 1, 15 do
			w:advance(0.1)
			if H.visible(c) then
				local now = H.rect(c)
				ok(math.abs(now.l - at.l) < 1 and math.abs(now.b - at.b) < 1, then_ .. ": it stays where it was until it is gone")
			end
		end
		ok(not H.visible(c), "gone within a second or so")
		T.clean(w)
	end
end)

test("v3 bird: opening the flight map at a dock: the same card goes from the top beside the map, with the flight's words", function()
	local w, r, W, Mod = rider({ spot = "Orgrimmar", faction = "Horde", screenW = 1365, screenH = 768 })
	W.drivers["mia runner"].dest = "Undercity"
	r.player.mapID, r.player.x, r.player.y, r.player.subzone, r.player.zone = 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar"
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	local c = Mod.Card()
	w:openTaxiMap(r, { { name = "Orgrimmar, Durotar", type = "CURRENT", cost = 0, x = 0.4, y = 0.4 } })
	w:advance(2.5)
	ok(H.visible(c), "it shows")
	eq(said(c), "Summon 30 sec Fly about 9 min Mia · Undercity · 50s")
	local at, map = H.rect(c), H.rect(r.env.TaxiFrame)
	ok(at.l >= map.l + map.w or at.l + at.w <= map.l or at.b + at.h <= map.b, "beside the map")
	w:advance(70)
	ok(H.visible(c), "and the dock's minute is no longer its end")
	w:closeTaxiMap(r)
	w:advance(0.05)
	ok(not H.visible(c), "it goes with the map, at once")
	T.clean(w)
end)

test("v3 bird: the mouse is on the dock's card when the flight map opens: the flight's card comes beside the map, not on it", function()
	local w, r, W, Mod = rider({ spot = "Orgrimmar", faction = "Horde", screenW = 1365, screenH = 768 })
	W.drivers["mia runner"].dest = "Undercity"
	r.player.mapID, r.player.x, r.player.y, r.player.subzone, r.player.zone = 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar"
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	local c = Mod.Card()
	local at = H.rect(c)
	r:moveMouse(at.l + 30, at.b + at.h / 2)
	w:advance(0.2)
	w:openTaxiMap(r, { { name = "Orgrimmar, Durotar", type = "CURRENT", cost = 0, x = 0.4, y = 0.4 } })
	w:advance(1)
	ok(H.visible(c) and said(c):find("Fly about", 1, true), "the flight's card shows")
	at = H.rect(c)
	local map = H.rect(r.env.TaxiFrame)
	ok(at.l >= map.l + map.w or at.l + at.w <= map.l or at.b + at.h <= map.b, ("at %d to %d it is off the map"):format(at.l, at.l + at.w))
	T.clean(w)
end)

test("v3 bird: a card that can't be built says why once; the look a second later adds no error of its own", function()
	local w, r, W, Mod = rider()
	W.UI.Float = function() error("no card today") end
	w:openTaxiMap(r, NODES)
	for _, secs in ipairs({ 0.5, 3 }) do
		w:advance(secs)
		eq(Mod.Card(), nil)
		ok(tostring(W.lastError):find("no card today", 1, true), "the real error, not " .. tostring(W.lastError))
	end
	W.lastError = nil
	T.clean(w)
end)

test("v3 bird: who and where on one line while it fits; else a line each, without the dot", function()
	local w, r, W, Mod = rider()
	local d = W.drivers["mia runner"]
	for _, x in ipairs({ { "Mia Runner", "Tarren Mill", "Mia · Tarren Mill" }, { "Wolfgangbert Runner", "Light's Hope Chapel", "Wolfgangbert\nLight's Hope Chapel" },
		{ "Mia Runner", "Tarren Mill", "Mia · Tarren Mill" } }) do
		d.name, d.dest = x[1], x[2]
		w:openTaxiMap(r, NODES)
		w:advance(0.5)
		eq(Mod.Card().sub:GetText(), x[3])
		w:closeTaxiMap(r)
		w:advance(0.5)
	end
	d.name, d.dest, d.price = "Wolfgangbert Runner", "Tarren Mill", 125000
	W.UI.SummonWait = function() return 150 end
	eq(nextStop(w, r, W, Mod).sub:GetText(), "Wolfgangbert\nabout 3 min")
	T.clean(w)
end)

test("v3 bird: the words never lie on the portal, on each other, on the x or on a button, short or long", function()
	local w, r, W, Mod = rider()
	local function apart(c, what)
		local parts = { c.text, c.against, c.sub, c.fare, c.head.portal, c.x, c.book or c.summon, c.notNow }
		local all = H.rect(c)
		for i, a in ipairs(parts) do
			if H.visible(a) then
				local p = H.rect(a)
				ok(p.l >= all.l - 0.5 and p.b >= all.b - 0.5 and p.l + p.w <= all.l + all.w + 0.5 and p.b + p.h <= all.b + all.h + 0.5, what .. ": part " .. i .. " is on the card")
				for j = i + 1, #parts do
					local q = parts[j]
					if H.visible(q) then
						q = H.rect(q)
						ok(p.l + p.w <= q.l + 0.5 or q.l + q.w <= p.l + 0.5 or p.b + p.h <= q.b + 0.5 or q.b + q.h <= p.b + 0.5, what .. ": parts " .. i .. " and " .. j .. " are apart")
					end
				end
			end
		end
	end
	for _, place in ipairs({ "Tarren Mill", "Light's Hope Chapel", "Feathermoon Stronghold" }) do
		for _, cant in ipairs({ false, true }) do
			local d = W.drivers["mia runner"]
			d.dest, d.name, d.price = place, "Wolfgangbert Runner", 125000
			W.FlightUnreachable = function() return cant end
			w:openTaxiMap(r, NODES)
			w:advance(0.6)
			ok(H.visible(Mod.Card()), place)
			apart(Mod.Card(), place .. (cant and ", no flight" or ""))
			w:closeTaxiMap(r)
			w:advance(0.3)
		end
	end
	apart(nextStop(w, r, W, Mod), "Next stop")
	T.clean(w)
end)

test("v3 bird: with Wuber's window open the card is clear of it and of the flight map, also in the gap between the two", function()
	for _, left in ipairs({ false, 893 }) do -- where the window opens by itself, and moved to the right of the map
		local w, r, W, Mod = rider()
		W.UI.Toggle(true)
		w:advance(2)
		local win = W.UI.state.win
		if left then
			win:ClearAllPoints()
			win:SetPoint("TOPLEFT", r.env.UIParent, "BOTTOMLEFT", left * r.env.UIParent:GetEffectiveScale() / win:GetEffectiveScale(), 740)
		end
		w:openTaxiMap(r, NODES)
		w:advance(1)
		local c = Mod.Card()
		ok(c and H.visible(c), "it shows")
		local at = H.rect(c)
		for name, f in pairs({ map = r.env.TaxiFrame, window = W.UI.state.phone or win }) do
			local q = H.rect(f)
			ok(at.l >= q.l + q.w - 0.5 or at.l + at.w <= q.l + 0.5 or at.b >= q.b + q.h - 0.5 or at.b + at.h <= q.b + 0.5,
				("the card at %d to %d is clear of the %s at %d to %d"):format(at.l, at.l + at.w, name, q.l, q.l + q.w))
		end
		T.clean(w)
	end
end)

-- (the game sends no OnHide for a card put away while the whole interface is hidden: Alt-Z, a cinematic)
test("v3 bird: the flight map closed with the interface hidden: the next flight map has its card", function()
	local w, r, W, Mod = rider()
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	ok(H.visible(Mod.Card()), "up")
	r.env.UIParent:Hide()
	w:advance(0.5)
	r.env.TaxiFrame:Hide()
	r:fire("TAXIMAP_CLOSED")
	w:advance(1)
	r.env.UIParent:Show()
	w:advance(1)
	ok(not H.visible(Mod.Card()), "gone with its map") eq(W.UI.OtherCardUp(), nil, "nothing waits for it")
	w:openTaxiMap(r, NODES)
	w:advance(1)
	ok(H.visible(Mod.Card()), "there again: " .. tostring(Mod.Why()))
	T.clean(w)
end)

test("v3 bird: the Next stop card put away by a cinematic comes again", function()
	local w, r, W, Mod = rider()
	local c = nextStop(w, r, W, Mod)
	ok(H.visible(c), "up")
	r.env.UIParent:Hide()
	r:fire("CINEMATIC_START")
	w:advance(5)
	r:fire("CINEMATIC_STOP")
	r.env.UIParent:Show()
	w:advance(1)
	ok(not H.visible(c), "put away")
	ok(Mod.TryNextStop(true), "it comes again") w:advance(1)
	ok(H.visible(c), "and is seen")
	T.clean(w)
end)
