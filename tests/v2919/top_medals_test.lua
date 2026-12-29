-- 2.9.19: the medal of a driver's rank at every place that shows one, at ranks 1 to 16: the usual one, the same for every driver.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, S = T.test, T.eq, T.ok, T.S

local function isUsual(tex, rung, where)
	local name = type(tex) == "string" and tex or tostring(S[tex].texture)
	eq((name:match("[^\\/]+$")), rung <= 5 and "title_emblems" or "title_emblems_top", where .. " at rank " .. rung)
end

test("top medals 2919: the driver's own screens: the Drive page, the new title card and the trophy shelf", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANA, { spot = "Undercity" })
	w:advance(15)
	local W = d.W
	local n = 0
	W.Drive.RankCount = function() return n end -- stub: the character's own count of summons; no fake game makes 99,999 of them
	W.Drive.IsOpen = function() return true end -- stub: true while driving; the rank card is on the console only then
	W.db.coach = true
	d.wide = true
	T.openDrive(d)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.UI.MayOpen = function() return true end -- stub: whether a card may open now; the card is asked for by hand here
	for rung = 1, 16 do
		n = W.RANKS[rung].at
		W.Driver.RefreshNow()
		w:advance(0.5)
		local emblem
		for _, o in ipairs(d.widgets) do
			if type(o) == "table" and rawget(o, "emblemId") and rawget(o, "emblem") then emblem = o.emblem end
		end
		ok(emblem and emblem:IsVisible(), "the Drive page has its medal")
		isUsual(emblem.tex, rung, "Drive page")
		if rung >= 6 then -- (the card shows a medal from there on)
			W.Char().rank = { n = n, seen = {}, cardRung = rung, cardSeen = 0 }
			local f = W.UI.RankCard()
			w:advance(0.5)
			ok(f and f.emblem and f.emblem:IsVisible(), "the title card has its medal")
			isUsual(f.emblem.emblem.tex, rung, "new title card")
			f:Close(true)
			w:advance(0.5)
		end
	end
	W.UI.SelectTab("Trips")
	w:advance(1)
	W.UI.OpenShelf()
	w:advance(1)
	local seen = 0
	for _, o in ipairs(d.widgets) do
		if type(o) == "table" and rawget(o, "group") == "titles" and rawget(o, "tile") then
			seen = seen + 1
			isUsual(o.tile, seen, "shelf")
		end
	end
	eq(seen, 16, "the sixteen titles are on the shelf")
	T.clean(w)
end)

test("top medals 2919: what a rider sees: the driver's card, the booking page and the game's tooltip", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local key = W.Key("Bob Stone")
	W.db.coach = true
	W.UI.Toggle(true)
	w:advance(2)
	local card
	for rung = 1, 16 do
		local n = math.max(1, W.RANKS[rung].at)
		W.drivers[key] = { key = key, name = "Bob Stone", dest = "Undercity", price = 10000, state = "open", heard = r.env.GetTime(), rank = n, version = "2.9.18" }
		eq((W.RankOf(n)), rung, "control: the rank")
		W.UI.Refresh(true)
		w:advance(1)
		local row = W.UI.state.cards[key]
		ok(row and row.medal and row.medal:IsVisible(), "his card has its medal")
		isUsual(row.medal.emblem.tex, rung, "driver's card")
		local d
		for _, x in ipairs(W.UI.Drivers()) do if x.key == key then d = x end end
		if not card then
			local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
			card = { row = host, service = host:CreateFontString(nil, "OVERLAY", "GameFontNormal") }
		end
		W.Mod("UI.Rider.Confirm").rankOnCard(card, d)
		isUsual(card.medal.emblem.tex, rung, "booking page")
		if rung >= (W.TOP_RANK_RUNG or 9) then -- (the tooltip shows the rank's medal from there on)
			isUsual(W.Plates.TooltipLine(key):match("|T([^:]+):"), rung, "tooltip")
		end
	end
	T.clean(w)
end)
