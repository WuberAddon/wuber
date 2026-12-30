-- "Where to?" while the window stays open: a tile with a driver keeps its slot, only a grey one that nobody tapped gives its slot to another
-- place, and a tap on a tile whose place has just changed picks the place that was seen there.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local count = 0
-- somebody drives to dest (state: "open", "busy")
local function drives(w, r, name, dest, state)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet" }) end
	w:inject(name, "D~1~" .. dest .. "~1413~500~500~20000~~" .. (state or "open") .. "~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
end
local function more(w, r, dest, n)
	for _ = 1, n do
		count = count + 1
		drives(w, r, "Mor" .. string.char(97 + math.floor(count / 26)) .. string.char(97 + count % 26) .. " Driver", dest)
	end
end
local function draw(w, r, s)
	w:advance(s or 1)
	r.W.UI.RefreshNow()
end
-- the page with one driver to Booty Bay and one to Ratchet, the third tile grey
local function scene()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Horde" })
	local W = r.W
	T.settle(w)
	W.db.coach, W.db.advanced, W.db.bookMaxGold = true, false, 10
	drives(w, r, "Ann Bay", "Booty Bay")
	drives(w, r, "Bea Rat", "Ratchet")
	w:advance(1)
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	return w, r, W.UI.state.screens.home.where
end
local function places(wh)
	local out = {}
	for i = 1, 3 do out[i] = wh.tiles[i].place .. (wh.tiles[i].grey and " (grey)" or "") end
	return table.concat(out, ", ")
end

test("tiles stay: a tile with a driver keeps its slot while the window is open, however many drive elsewhere", function()
	local w, r, wh = scene()
	eq(places(wh), "Booty Bay, Ratchet, Orgrimmar (grey)", "setup")
	more(w, r, "Ratchet", 2)
	draw(w, r)
	eq(places(wh), "Booty Bay, Ratchet, Orgrimmar (grey)", "Ratchet has the most drivers now")
	more(w, r, "Gadgetzan", 4)
	draw(w, r)
	eq(places(wh), "Booty Bay, Ratchet, Gadgetzan", "a new place takes the grey tile")
	more(w, r, "Everlook", 5)
	draw(w, r)
	eq(places(wh), "Booty Bay, Ratchet, Gadgetzan", "and no other tile")
	r.W.UI.Toggle(false)
	w:advance(1)
	r.W.UI.Toggle(true)
	draw(w, r)
	eq(places(wh), "Everlook, Gadgetzan, Ratchet", "opened again: the busiest places first")
	T.clean(w)
end)

test("tiles stay: a tile without a driver is given away, unless the player tapped it", function()
	local w, r, wh = scene()
	more(w, r, "Gadgetzan", 1)
	draw(w, r)
	eq(places(wh), "Booty Bay, Ratchet, Gadgetzan", "setup")
	more(w, r, "Everlook", 1)
	drives(w, r, "Bea Rat", "Ratchet", "busy")
	draw(w, r)
	eq(places(wh), "Booty Bay, Everlook, Gadgetzan", "the tile that turned grey went to another place, the others stood still")
	w:advance(1)
	r:clickOn(wh.tiles[2])
	draw(w, r)
	eq(wh.selectedPlace, "Everlook", "setup: tapped")
	more(w, r, "Kargath", 3)
	for name, d in pairs(r.W.drivers) do if d.dest == "Everlook" then drives(w, r, d.name, "Everlook", "busy") end end
	draw(w, r)
	eq(places(wh), "Booty Bay, Everlook (grey), Gadgetzan", "the tapped tile stays, grey, where it was")
	eq(wh.selectedPlace, "Everlook", "and picked")
	T.clean(w)
end)

test("tiles stay: a tap picks the place that stood on the tile until 0.6 seconds ago, and the tile stays with it", function()
	for _, wait in ipairs({ 0.4, 0.8 }) do
		local w, r, wh = scene()
		w:advance(1)
		more(w, r, "Tarren Mill", 1)
		for _ = 1, 40 do
			w:advance(0.05)
			if wh.tiles[3].place == "Tarren Mill" then break end
		end
		eq(places(wh), "Booty Bay, Ratchet, Tarren Mill", "setup: the grey tile has another place")
		w:advance(wait)
		r:clickOn(wh.tiles[3])
		r.W.UI.RefreshNow()
		local seen = wait < 0.6 and "Orgrimmar" or "Tarren Mill"
		eq(wh.selectedPlace, seen, wait .. " seconds later: the place that is picked")
		more(w, r, "Everlook", 5)
		draw(w, r)
		eq(wh.tiles[3].place, seen, "and it stays there")
		eq(wh.tiles[1].place .. ", " .. wh.tiles[2].place, "Booty Bay, Ratchet", "the others stood still")
		T.clean(w)
	end
end)
