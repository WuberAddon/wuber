-- (from 2.9.19, 3.0.0's own pages) The medal of a driver's rank on the Drive page and at the places a rider sees, at ranks 1 to 16.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok, S = T.H, T.test, T.eq, T.ok, T.S

local function isMedal(tex, rung, where)
	local name = type(tex) == "string" and tex or tostring(S[tex].texture)
	eq((name:match("[^\\/]+$")), rung <= 5 and "title_emblems" or "title_emblems_top", where .. " at rank " .. rung)
end

test("top medals 300: the driver's own Drive page", function()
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
	for rung = 1, 16 do
		n = W.RANKS[rung].at
		W.Driver.RefreshNow()
		w:advance(0.5)
		local emblem
		for _, o in ipairs(d.widgets) do
			if type(o) == "table" and rawget(o, "emblemId") and rawget(o, "emblem") then emblem = o.emblem end
		end
		ok(emblem and emblem:IsVisible(), "the Drive page has its medal")
		isMedal(emblem.tex, rung, "Drive page")
	end
	T.clean(w)
end)

test("top medals 300: what a rider sees: the driver's card, the booking page and the game's tooltip", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local key = W.Key("Bob Stone")
	W.db.coach = true
	W.UI.Toggle(true)
	w:advance(2)
	local seen = 0
	for rung = 1, 16 do
		local n = math.max(1, W.RANKS[rung].at)
		W.drivers[key] = { key = key, name = "Bob Stone", dest = "Undercity", price = 10000, state = "open", heard = r.env.GetTime(), rank = n, version = "2.9.18" }
		eq((W.RankOf(n)), rung, "control: the rank")
		W.UI.Refresh(true)
		w:advance(1)
		local row = W.UI.state.cards[key]
		ok(row and row.medal and row.medal:IsVisible(), "his card has its medal")
		isMedal(row.medal.emblem.tex, rung, "driver's card")
		W.UI.Show("confirm", key)
		w:advance(1)
		W.UI.Refresh(true)
		local conf = W.UI.state.screens.confirm
		-- (a long rank says it alone: its medal would push the row to a second line)
		ok(conf and conf.medal.art and H.visible(conf.rank), "the booking page has its rank at rank " .. rung)
		seen = seen + (H.visible(conf.medal) and 1 or 0)
		isMedal(conf.medal.art.emblem.tex, rung, "booking page")
		W.UI.Show("home")
		w:advance(1)
		if rung >= (W.TOP_RANK_RUNG or 9) then -- (the tooltip shows the rank's medal from there on)
			isMedal(W.Plates.TooltipLine(key):match("|T([^:]+):"), rung, "tooltip")
		end
	end
	ok(seen >= 8, "the booking page shows most medals: " .. seen)
	T.clean(w)
end)
