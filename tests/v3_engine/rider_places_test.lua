-- tests/v3_engine/rider_places_test.lua: ring discovery (Net/RingRider.lua, through Net/Discovery.lua) asks the screens which places the rider looks at, through
-- the one call UI.RiderPlaces(), and never reads a screen in silence: without a usable answer the old way goes on, and an error says so.
-- The call here is this file's own stand-in, so the engine's side is tested whatever the screens are like.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local SPOT, HOME, TOLD = "Ratchet", "Lig Housea", "Ann Toldone"

-- A rider on "Where to?" whose home is about to tell her of one open driver she has not heard herself (as in net/rings_where_test).
-- answer(UI): puts the stand-in in place, or takes the call away.
local function rider(answer)
	local w = T.newWorld({ seed = 52 })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists })
	local W = r.W
	w:splitChannel(r, "lonely")
	W.Mod("Net.Rings").K.MIN_VER = W.VERSION
	W.Mod("Net.RingRider").K.SELF_AUDIT = false -- (her check on her home is another question)
	w:addBot(HOME, { spot = SPOT })
	w:addBot(TOLD, { spot = SPOT })
	W.db.seenDrivers[W.Key(HOME)] = { name = HOME, addr = HOME, at = r.env.time() - 11, place = SPOT }
	answer(W.UI)
	T.settle(w)
	W.db.coach, W.db.advanced = true, false
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	w:advance(4)
	return w, r
end

-- her home answers with that driver; returns how many plain questions she whispered him in the seconds after
local function told(w, r)
	local W = r.W
	w:inject(HOME, "D~1~" .. SPOT .. "~1413~500~500~6000~~busy~1~0~~" .. W.VERSION .. "~~~~Stormrage", "WHISPER", r)
	local list = W.Mod("Net.RingList").buildM("f", "", { { name = TOLD, state = "o", price = 5000, age = 5, mark = 1 } }, nil)
	w:inject(HOME, W.Encode("M", unpack(list)), "WHISPER", r)
	w:advance(2)
	local d = W.drivers[W.Key(TOLD)]
	ok(d and W.Mod("Net.RingRider").isTold(d), "control: her home told her of an open driver")
	w:advance(8)
	local n = 0
	for _, m in ipairs(T.msgs(w, "Q", r.player.name, "WHISPER")) do
		if m.target:lower() == TOLD:lower() then n = n + 1 end
	end
	return n
end

-- the place in the first question to her home that asks for a list
local function askedFor(w, r)
	for _, m in ipairs(T.msgs(w, "Q", r.player.name, "WHISPER")) do
		local _, _, f = r.W.Decode(m.text)
		if m.target:lower() == HOME:lower() and f and f[5] == "l" then return f[4] end
	end
end

-- how often an error names ring discovery, and the last one's words
local function said(r)
	local n, words = 0, nil
	for _, e in ipairs(r.W.errorLog) do
		if e.where == "ring discovery" then n, words = n + e.n, e.text end
	end
	return n, words
end

test("v3 engine: ring discovery goes by what UI.RiderPlaces answers, not by the fields of the page", function()
	local calls = 0
	local answer = { tiles = { { place = "Orgrimmar", served = false } }, open = 0 }
	local w, r = rider(function(UI) UI.RiderPlaces = function() calls = calls + 1 return answer end end)
	-- a rebuilt page keeps none of the old fields
	local ui = r.W.UI.state
	ui.whereTiles, ui.whereOpen = nil, nil
	r.W.UI.RefreshNow = function() end
	r.W.UI.Refresh = function() end
	eq(told(w, r), 1, "the told driver is asked, once")
	ok(calls > 0, "the call was asked")
	eq(said(r), 0, "nothing to report")
end)

test("v3 engine: when UI.RiderPlaces says \"Where to?\" is not up, no told driver is whispered, whatever the page's fields hold", function()
	local w, r = rider(function(UI) UI.RiderPlaces = function() return { picked = nil } end end)
	ok(type(r.W.UI.state.whereTiles) == "table", "control: the old fields say it is up")
	eq(told(w, r), 0, "nobody is asked")
	T.clean(w)
end)

test("v3 engine: a told driver is left alone when every tile has a driver and somebody is open", function()
	local w, r = rider(function(UI) UI.RiderPlaces = function() return { tiles = { { place = "Orgrimmar", served = true } }, open = 1 } end end)
	eq(told(w, r), 0, "nobody is asked")
	T.clean(w)
end)

test("v3 engine: the place the rider picked is the place her home is asked for; none picked is every place", function()
	local w, r = rider(function(UI) UI.RiderPlaces = function() return { picked = SPOT } end end)
	eq(askedFor(w, r), SPOT, "the picked place")
	T.clean(w)
	w, r = rider(function(UI) UI.RiderPlaces = function() return {} end end)
	eq(askedFor(w, r), "", "every place")
	T.clean(w)
end)

test("v3 engine: an empty list of tiles is an answer like any other: only the count of open drivers decides, and nothing is reported", function()
	for open, want in pairs({ [0] = 1, [1] = 0 }) do
		local w, r = rider(function(UI) UI.RiderPlaces = function() return { tiles = {}, open = open } end end)
		eq(told(w, r), want, open .. " open: the told driver is asked " .. want .. " times")
		T.clean(w)
	end
end)

-- Every way the answer can be missing, or be one the engine can't read: the old way still finds the driver, and the error is there,
-- once a session and not once a second. (A slip in a page's list must never just mean fewer drivers.)
local function tiles(list) return function(UI) UI.RiderPlaces = function() return { tiles = list, open = 1 } end end end
for _, case in ipairs({
	{ "there is no such call", function(UI) UI.RiderPlaces = nil end, "UI.RiderPlaces is missing" },
	{ "it raises an error", function(UI) UI.RiderPlaces = function() error("the page fell over", 0) end end, "the page fell over" },
	{ "it answers nothing", function(UI) UI.RiderPlaces = function() end end, "UI.RiderPlaces gave no answer" },
	{ "its tiles are no list", tiles(3), "tiles is not a list" },
	{ "its tiles are only names", tiles({ SPOT, "Everlook" }), "a tile without the name of its place" },
	{ "its tiles call the place something else", tiles({ { dest = SPOT } }), "a tile without the name of its place" },
	{ "a tile's place is a table", tiles({ { place = { name = SPOT } } }), "a tile without the name of its place" },
	{ "a tile's place is empty", tiles({ { place = "Everlook", served = true }, { place = "" } }), "a tile without the name of its place" },
	{ "its tiles are kept by name, not in a row", tiles({ [SPOT] = { place = SPOT } }), "a tile without the name of its place" },
	{ "its first tile was taken away", tiles({ nil, { place = SPOT } }), "a tile without the name of its place" },
	{ "the picked place is a table", function(UI) UI.RiderPlaces = function() return { picked = { place = SPOT } } end end, "picked is not the name of a place" },
}) do
	test("v3 engine: UI.RiderPlaces, " .. case[1] .. ": the told driver is asked the old way and an error says why", function()
		local w, r = rider(case[2])
		eq(told(w, r), 1, "the told driver is asked, once")
		local n, words = said(r)
		eq(n, 1, "one error for it")
		ok(words:find(case[3], 1, true), "it says why: " .. words)
	end)
end

test("v3 engine: the old way without the call: a searched place is still the place asked for", function()
	local w, r = rider(function(UI)
		UI.RiderPlaces = nil
		UI.SetSearch(SPOT)
	end)
	eq(askedFor(w, r), SPOT, "the searched place")
end)

test("v3 engine: the old way finds the page moved: that is an error too, never silence", function()
	local w, r = rider(function(UI) UI.RiderPlaces = nil end)
	local home = r.W.UI.state.screens.home
	home.wherePart, home.where = home.where, nil
	r.W.UI.RefreshNow = function() end
	r.W.UI.Refresh = function() end
	eq(told(w, r), 0, "control: the old way cannot see the page")
	local n, words = said(r)
	eq(n, 2, "the missing call, and the page")
	ok(words:find("its view is not where", 1, true), "it says what is wrong: " .. tostring(words))
end)
