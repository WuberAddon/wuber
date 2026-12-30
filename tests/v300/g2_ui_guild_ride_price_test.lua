-- A free guild ride beside a driver who takes gold: the place's tile and the flight map's row say "On the house", so no fare was read
-- there, and the click after it asks the guild's driver at once.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local LOCK = G.key(G.LOCK)

local function scene()
	local s = G.scene({ wuber = true })
	local W = s.r.W
	W.db.coach, W.db.bookMaxGold = true, 10
	W.SetAdvanced(false)
	s.w:addBot("Sam Stone", { spot = G.HOME, class = "WARLOCK" })
	W.drivers["sam stone"] = { name = "Sam Stone", key = "sam stone", dest = G.HOME, price = 50000, state = "open", team = 3, queue = 0, service = "Sam's Rides", heard = s.r.env.GetTime() }
	s.said = {}
	local toast = W.UI.Toast
	W.UI.Toast = function(text, ...) s.said[#s.said + 1] = tostring(text) return toast(text, ...) end
	W.UI.Toggle(true)
	s.w:advance(3)
	return s, W
end

-- "Where to?" with the tile of G.HOME on the house -> the page, that tile
local function where(s, W)
	W.UI.Show("home")
	s.w:advance(2)
	W.UI.RefreshNow()
	local wh, tile = W.UI.state.screens.home.where, nil
	for i = 1, 3 do if wh.tiles[i].place == G.HOME then tile = wh.tiles[i] end end
	ok(tile and tile:IsVisible() and tile.sub:GetText() == W.L["On the house"], "control: the tile says so")
	local plan = W.Booking.Plan(G.HOME, 100000)
	eq(plan.drivers[1].key, LOCK, "control: the guild's driver first")
	ok(#plan.drivers > 1, "control: and the other one after them")
	return wh, tile
end

test("v300 guild ride price: \"Where to?\", the tile on the house: the click after it asks the guild's driver at once", function()
	local s, W = scene()
	local wh, tile = where(s, W)
	s.r:clickOn(tile)
	s.w:advance(0.6)
	s.r:clickOn(wh.go)
	s.w:advance(0.6)
	eq(W.ride and W.ride.driverKey, LOCK, "asked by the first click (" .. table.concat(s.said, " | ") .. ")")
	T.clean(s.w)
end)

test("v300 guild ride price: the guild's driver goes as the tile is tapped: the other one's fare has to be read first", function()
	local s, W = scene()
	W.drivers["cal brown"] = { name = "Cal Brown", key = "cal brown", dest = "Ratchet", price = 20000, state = "open", team = 3, queue = 0, service = "Cal's Rides", heard = s.r.env.GetTime() }
	local wh, tile = where(s, W)
	-- (the button is about another place, so it has said no fare to this one)
	for i = 1, 3 do if wh.tiles[i].place == "Ratchet" then s.r:clickOn(wh.tiles[i]) end end
	s.w:advance(3)
	W.UI.RefreshNow()
	ok(wh.go.sub:GetText():find("Ratchet", 1, true), "control: " .. tostring(wh.go.sub:GetText()))
	W.drivers[LOCK] = nil
	s.r:clickOn(tile)
	s.w:advance(0.6)
	s.r:clickOn(wh.go)
	s.w:advance(0.3)
	eq(W.ride and W.ride.driverKey, nil, "nobody is asked at a fare the tile never said")
	s.w:advance(2.5)
	W.drivers[LOCK] = nil
	s.r:clickOn(wh.go)
	s.w:advance(0.5)
	eq(W.ride and W.ride.driverKey, "sam stone", "read, it asks (" .. table.concat(s.said, " | ") .. ")")
	T.clean(s.w)
end)

test("v300 guild ride price: the flight map's row on the house has no fare", function()
	local s, W = scene()
	W.SetAdvanced(true)
	W.Char().fly = { side = "H", known = {}, seen = { [0] = W.Now() } }
	local seen
	for _, it in ipairs(W.Mod("UI.Rider.FlightMap").Data().open) do
		if it.driver and it.driver.key == LOCK then
			seen = true
			eq(it.house, true)
			eq(it.fare, 0, "no fare was read on it")
		elseif it.driver then eq(it.fare, it.driver.price, "another driver's is theirs") end
	end
	ok(seen, "control: the row is there")
	T.clean(s.w)
end)
