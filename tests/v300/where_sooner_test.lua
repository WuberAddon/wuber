-- "Where to?" while one of its tiles is grey: a told open driver at a place that has no tile is asked too, so her place comes on the page
-- in seconds and not with her next word on the channel (minutes). Never more questions than before: tests/net/rings_where_test.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local HOME = "Lig Housea"

local function say(w, r, name, dest, state, price)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet" }) end
	w:inject(name, "D~1~" .. dest .. "~1413~500~500~" .. (price or 20000) .. "~~" .. (state or "open") .. "~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
end
-- a rider on the page who heard HOME herself (open, to Ratchet), and is told of rows { name, place, price } in HOME's list
local function scene(seed, rows, heard)
	local w = T.newWorld({ seed = seed })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists })
	w:splitChannel(r, "lonely")
	local W = r.W
	W.Mod("Net.Rings").K.MIN_VER = W.VERSION
	W.Mod("Net.RingRider").K.SELF_AUDIT = false
	w:addBot(HOME, { spot = "Ratchet" })
	W.db.seenDrivers[W.Key(HOME)] = { name = HOME, addr = HOME, at = r.env.time() - 11, place = "Ratchet" }
	T.settle(w)
	W.db.coach, W.db.advanced, W.db.bookMaxGold = true, false, 10
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	w:advance(4)
	local since = #w.addonLog
	say(w, r, HOME, "Ratchet")
	for i, place in ipairs(heard or {}) do say(w, r, "Hea Rd" .. string.char(96 + i), place) end
	local list = {}
	for i, e in ipairs(rows) do
		w:addBot(e[1], { spot = "Ratchet" })
		list[i] = { name = e[1], place = e[2], state = "o", price = e[3] or 20000, age = 5, mark = 1 }
	end
	local fields = W.Mod("Net.RingList").buildM("f", list)
	w:inject(HOME, W.Encode("M", unpack(fields)), "WHISPER", r)
	w:advance(1)
	W.UI.RefreshNow()
	for _, e in ipairs(rows) do ok(W.Mod("Net.RingRider").isTold(W.drivers[W.Key(e[1])]), e[1] .. " is known from a table") end
	return w, r, since
end
local function asked(w, r, since, rows)
	local n, to = 0, {}
	for i = since + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == r.player.name and e.target and tostring(e.text):sub(1, 1) == "Q" then
			for _, x in ipairs(rows) do if x[1]:lower() == e.target:lower() then n = n + 1 to[x[1]] = (to[x[1]] or 0) + 1 end end
		end
	end
	return n, to
end
local function tile(r, place)
	for _, t in ipairs(r.W.UI.RiderPlaces().tiles or {}) do if t.place == place then return t.served and "served" or "grey" end end
end

test("where sooner: a told driver at a place without a tile is asked while a tile is grey, and the page shows the place once she answers", function()
	local rows = { { "Ann Toldone", "Booty Bay" } }
	local w, r, since = scene(61, rows)
	eq(r.W.UI.RiderPlaces().open, 1, "one driver heard")
	eq(tile(r, "Booty Bay"), nil, "no tile for a driver only told of")
	w:advance(3)
	eq(asked(w, r, since, rows), 1, "she is asked within four seconds")
	eq(tile(r, "Booty Bay"), nil, "and still no tile before she answers")
	say(w, r, "Ann Toldone", "Booty Bay")
	w:advance(1)
	r.W.UI.RefreshNow()
	eq(tile(r, "Booty Bay"), "served", "her place is on the page")
	eq(r.W.UI.RiderPlaces().open, 2, "and she is counted")
	T.clean(w)
end)

test("where sooner: the two questions of a half minute go to two places, and no more than two", function()
	local rows = { { "Ann Toldone", "Booty Bay" }, { "Bea Toldtwo", "Booty Bay" }, { "Cat Toldtri", "Booty Bay" }, { "Dee Toldfor", "Gadgetzan" } }
	for seed = 62, 65 do
		local w, r, since = scene(seed, rows)
		w:advance(20)
		local n, to = asked(w, r, since, rows)
		eq(n, 2, "two questions")
		eq(to["Dee Toldfor"], 1, "one of them to the only driver of the other place")
		T.clean(w)
	end
end)

test("where sooner: nobody is asked for a tile when a heard open driver has none yet, nor for the other faction's town", function()
	local rows = { { "Ann Toldone", "Stormwind City" } }
	local w, r, since = scene(66, rows)
	w:advance(20)
	eq(asked(w, r, since, rows), 0, "a town that can never be a tile")
	T.clean(w)
	rows = { { "Ann Toldone", "Booty Bay" } }
	w, r, since = scene(67, rows, { "Gadgetzan", "Everlook", "Kargath" })
	w:advance(35)
	eq(asked(w, r, since, rows), 0, "all tiles have a driver")
	T.clean(w)
end)
