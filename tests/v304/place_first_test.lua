-- 3.0.4: who asks for a city or a zone is offered the drivers in the place itself first. One at a dungeon entrance in or near it, whose
-- riders land at that entrance, is asked when no driver in the place is open to this rider: nobody is listed, or they said no or gave no
-- answer. Then the button and the ride say where the rider lands.
--   whom   the first, the next after a no, what "up to" says, the list of the place, nobody lost
--   words  the button's place is where the first driver asked goes
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "v304 place first"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local ME = T.TESTCHAR
local G = 10000

local PAIRS = {
	{ place = "Undercity", door = "Ruins of Lordaeron", at = { 1458, 500, 500 }, gate = { 1420, 632, 675 } },
	{ place = "Orgrimmar", door = "Ragefire Chasm", at = { 1454, 500, 700 }, gate = { 1454, 526, 490 } },
	{ place = "Dustwallow Marsh", door = "Alcaz Prison", at = { 1445, 500, 500 }, gate = { 1445, 754, 139 } },
}
local IN, IN2, DOOR = "Anita Lift", "Bea Jones", "Dora Gate" -- two in the place, one at the entrance

local function world(opts)
	local w = T.newWorld()
	local r = T.rider(w, ME, { spot = "Ratchet", faction = "Horde", money = opts and opts.money or 5000000 })
	T.settle(w)
	r.W.SetAdvanced(false)
	return w, r
end
-- a driver's own word, as it comes: the entrance goes by the name older copies know
local function hear(w, r, name, p, door, price, state)
	if not w:player(name) then w:addBot(name, { class = "WARLOCK" }) end
	local s = door and p.gate or p.at
	w:inject(name, ("D~1~%s~%d~%d~%d~%d~~%s~1~2~~%s~~~~Stormrage"):format(p.place, s[1], s[2], s[3], price, state or "open", r.W.VERSION), "WHISPER", r)
	eq(r.W.drivers[r.W.Key(name)].dest, door and p.door or p.place, "control: where " .. name .. " stands")
end
local function names(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = d.name end
	return table.concat(out, ", ")
end
local function where(r) return r.W.UI.state.screens.home.where end
-- the button's second line, in one line
local function foot(v) return (v.go.sub:GetText():gsub("\n", " ")) end
local function pick(w, r, place)
	r.W.UI.Show("home") w:advance(1)
	r.W.UI.state.wherePlace = place
	r.W.UI.RefreshNow() w:advance(1)
	return where(r)
end
local function click(w, r)
	local b = r.W.UI.SlotButtons().request
	ok(b, "the button asks")
	local x, y = X.middle(b)
	X.press({ w = w, r = r, W = r.W, UI = r.W.UI, toasts = {} }, x, y, 0.3)
end
local function press(w, r)
	w:advance(2.5) -- (the price on it has been read)
	click(w, r)
end
local function no(w, r, name) w:inject(name, "N~1~" .. (r.W.ride and r.W.ride.id or "none") .. "~busy", "WHISPER", r) w:advance(0.5) end

for _, p in ipairs(PAIRS) do
	test("v304 place first: " .. p.place .. ": the dearer driver in it before the cheaper one at " .. p.door, function()
		local w, r = world()
		hear(w, r, IN, p, false, 3 * G)
		hear(w, r, DOOR, p, true, 1 * G)
		local W = r.W
		eq(names(W.Booking.Plan(p.place).drivers), IN .. ", " .. DOOR, "whom a request asks, in order")
		local v = pick(w, r, p.place)
		eq(foot(v), ("to %s \194\183 up to 3g"):format(p.place), "the button")
		press(w, r)
		eq(W.ride and W.ride.driver, IN, "asked")
		eq(W.ride.dest, p.place, "the ride goes to the place itself")
		T.clean(w)
	end)

	test("v304 place first: " .. p.place .. ": only the driver at " .. p.door .. " is open", function()
		local w, r = world()
		hear(w, r, DOOR, p, true, 1 * G)
		local W, UI = r.W, r.W.UI
		local v = pick(w, r, p.place)
		eq(foot(v), ("to %s \194\183 1g"):format(p.door), "Where to? says where they land")
		UI.Show("place", p.place) w:advance(1)
		eq(UI.state.screens.confirm.goes:IsShown() and UI.state.screens.confirm.goes:GetText() or UI.state.screens.confirm.request.place:GetText(), "To " .. p.door, "and so does the place's page")
		press(w, r)
		eq(W.ride and W.ride.driver, DOOR, "asked")
		eq(W.ride.dest, p.door, "the ride names the landing place")
		no(w, r, "Nobody Else") -- (a stranger's word changes nothing)
		ok(W.ride and W.ride.state == "requesting", "control: still being asked")
		w:inject(DOOR, "A~1~" .. W.ride.id .. "~10000~5", "WHISPER", r) w:advance(1)
		ok(T.list(r:visibleTexts()):find(p.door, 1, true), "on the ride's page: " .. T.list(r:visibleTexts()))
		T.clean(w)
	end)

	test("v304 place first: " .. p.place .. ": the driver in it says no, then the one at " .. p.door .. " is asked", function()
		local w, r = world()
		hear(w, r, IN, p, false, 3 * G)
		hear(w, r, DOOR, p, true, 1 * G)
		local W = r.W
		pick(w, r, p.place)
		press(w, r)
		eq(W.ride.driver, IN, "control: first the one in the place")
		no(w, r, IN)
		eq(W.ride and W.ride.driver, DOOR, "then the one at the entrance")
		eq(W.ride.dest, p.door, "the ride names the landing place")
		w:advance(1)
		ok(T.list(r:visibleTexts()):find(p.door, 1, true), "and so does the page: " .. T.list(r:visibleTexts()))
		T.clean(w)
	end)
end
local UC, ORG = PAIRS[1], PAIRS[2]

test("v304 place first: no answer in the place, then the entrance; a second one in the place comes before it", function()
	local w, r = world()
	hear(w, r, IN, UC, false, 3 * G)
	hear(w, r, IN2, UC, false, 8 * G)
	hear(w, r, DOOR, UC, true, 1 * G)
	local W = r.W
	local step = W.Mod("Net.Base").NETK.BOOK_STEP
	eq(names(W.Booking.Plan("Undercity").drivers), table.concat({ IN, IN2, DOOR }, ", "), "the order")
	pick(w, r, "Undercity") press(w, r)
	for _, who in ipairs({ IN, IN2, DOOR }) do
		eq(W.ride and W.ride.driver, who, "asked now")
		w:advance(step + 1)
	end
	T.clean(w)
end)

test("v304 place first: a driver in the place who let this rider down comes after the entrance; a blocked one is not asked", function()
	local w, r = world()
	hear(w, r, IN, UC, false, 3 * G)
	hear(w, r, IN2, UC, false, 4 * G)
	hear(w, r, DOOR, UC, true, 1 * G)
	local W = r.W
	eq(names(W.DriverList.OpenFor("Undercity")), table.concat({ IN, IN2, DOOR }, ", "), "control")
	W.HideDriver(W.Key(IN2))
	eq(names(W.DriverList.OpenFor("Undercity")), IN .. ", " .. DOOR, "blocked")
	local down = W.LetDown
	W.LetDown = function(key) return key == W.Key(IN) or down(key) end
	eq(names(W.DriverList.OpenFor("Undercity")), DOOR .. ", " .. IN, "let down")
	eq(foot(pick(w, r, "Undercity")), "to Ruins of Lordaeron \194\183 up to 3g", "the button names where the first one goes")
	W.LetDown = down
	T.clean(w)
end)

-- the button of "Where to?", the plan, the place's page, its list and a click all say and ask the same one
local function agree(w, r, p, who, lands, words, pays)
	local W, UI = r.W, r.W.UI
	local max = W.Mod("UI.Secure").placeMaxCopper(p.place)
	eq(W.Booking.Plan(p.place, max, max).drivers[1].name, who, "the plan")
	eq(names(W.DriverList.OpenFor(p.place)):find(who, 1, true), 1, "first of those open there")
	UI.Show("place", p.place) w:advance(1)
	local d = W.Mod("UI.Rider.Confirm").Data({ view = "place", place = p.place })
	eq(d.goes, "To " .. lands, "the page's place")
	eq(d.ask.label, "Summon me \194\183 " .. words, "the page's price")
	eq(foot(pick(w, r, p.place)), ("to %s \194\183 %s"):format(lands, words), "Where to?")
	press(w, r)
	eq(W.ride and W.ride.driver, who, "the click asks")
	eq(W.ride.dest, lands, "the ride goes to")
	ok(W.Booking.State().maxCopper == pays, "and nobody dearer than " .. pays .. ": " .. tostring(W.Booking.State().maxCopper))
end

test("v304 place first: over 10g in the place while the entrance is cheaper: the entrance, and nobody is asked for more than 10g", function()
	local w, r = world()
	hear(w, r, IN, UC, false, 12 * G)
	hear(w, r, DOOR, UC, true, 1 * G)
	agree(w, r, UC, DOOR, UC.door, "1g", 1 * G)
	no(w, r, DOOR)
	ok(not r.W.ride or r.W.ride.driver ~= IN, "the dear one is not asked by itself")
	T.clean(w)
end)

test("v304 place first: at 10g the place still goes first; over 10g only when nobody there or at the entrance is cheaper", function()
	local w, r = world()
	hear(w, r, IN, UC, false, 10 * G)
	hear(w, r, DOOR, UC, true, 1 * G)
	agree(w, r, UC, IN, "Undercity", "up to 10g", 10 * G)
	T.clean(w)
	w, r = world()
	hear(w, r, IN, UC, false, 12 * G)
	hear(w, r, DOOR, UC, true, 13 * G)
	agree(w, r, UC, IN, "Undercity", "12g", 12 * G)
	T.clean(w)
	w, r = world()
	hear(w, r, IN, UC, false, 12 * G)
	hear(w, r, IN2, UC, false, 3 * G)
	hear(w, r, DOOR, UC, true, 1 * G)
	eq(names(r.W.DriverList.OpenFor("Undercity")), table.concat({ IN2, DOOR, IN }, ", "), "the dear one holds nobody back")
	agree(w, r, UC, IN2, "Undercity", "up to 3g", 3 * G)
	T.clean(w)
end)

test("v304 place first: the map names the fare that the place's page will", function()
	local w, r = world()
	local M = r.W.Mod("UI.Map.Map")
	local to = M.DriversTo or r.W.UI.Map and r.W.UI.Map.DriversTo or r.W.Map and r.W.Map.DriversTo
	hear(w, r, IN, UC, false, 3 * G)
	hear(w, r, DOOR, UC, true, 1 * G)
	eq(select(2, to({ name = "Undercity" })), 3 * G, "the place first")
	hear(w, r, IN, UC, false, 12 * G)
	w:advance(1)
	eq(select(2, to({ name = "Undercity" })), 1 * G, "over 10g: the cheaper one at the entrance")
	T.clean(w)
end)

-- these drivers give this rider a guild ride on the house
local function house(r, ...)
	local yes = {}
	for _, n in ipairs({ ... }) do yes[r.W.Key(n)] = true end
	r.W.GuildRideWith = function(d) return type(d) == "table" and yes[(type(d.raw) == "table" and d.raw or d).key] == true end
end

test("v304 place first: a guild ride on the house at the entrance before a fare in the place", function()
	local w, r = world()
	hear(w, r, IN, ORG, false, 3 * G)
	hear(w, r, DOOR, ORG, true, 3 * G)
	eq(names(r.W.DriverList.OpenFor("Orgrimmar")), IN .. ", " .. DOOR, "control: at a fare the place goes first")
	house(r, DOOR)
	agree(w, r, ORG, DOOR, ORG.door, "Free, or up to 3g", 3 * G)
	T.clean(w)
	w, r = world()
	hear(w, r, IN, ORG, false, 3 * G)
	hear(w, r, IN2, ORG, false, 4 * G)
	hear(w, r, DOOR, ORG, true, 3 * G)
	hear(w, r, "Eve Arch", ORG, true, 1 * G)
	house(r, DOOR)
	eq(names(r.W.DriverList.OpenFor("Orgrimmar")), table.concat({ DOOR, IN, IN2, "Eve Arch" }, ", "), "the other one at the entrance waits as ever")
	r.W.UI.Show("confirm", r.W.Key(IN)) w:advance(1)
	press(w, r)
	no(w, r, IN)
	eq((r.W.Mod("UI.Rider.Done").Data({ view = "sorry" }).next or {}).key, r.W.Key(DOOR), "the next best after a no")
	T.clean(w)
end)

test("v304 place first: what the purse can't pay in the place, the entrance can take", function()
	local w, r
	w, r = world({ money = 5 * G })
	hear(w, r, IN, UC, false, 9 * G)
	hear(w, r, DOOR, UC, true, 1 * G)
	eq(foot(pick(w, r, "Undercity")), "to Ruins of Lordaeron \194\183 1g", "nobody who found a driver finds none now")
	T.clean(w)
end)

test("v304 place first: \"up to\" leaves out the fare of a guild ride that this rider would not pay", function()
	local w, r = world()
	hear(w, r, IN, UC, false, 3 * G)
	hear(w, r, DOOR, UC, true, 5 * G)
	eq(foot(pick(w, r, "Undercity")), "to Undercity \194\183 up to 5g", "control: both fares count")
	r.W.IsFav = function(key) return key == r.W.Key(IN) end -- (a favourite goes before a guild ride)
	house(r, DOOR)
	eq(foot(pick(w, r, "Undercity")), "to Undercity \194\183 3g", "the most this rider pays")
	eq(names(r.W.Booking.Plan("Undercity", 3 * G, 10 * G).drivers), IN .. ", " .. DOOR, "the guild ride is still asked next")
	T.clean(w)
end)

test("v304 place first: the order inside each of the two sets stays", function()
	local w, r = world()
	hear(w, r, IN, UC, false, 9 * G)
	hear(w, r, IN2, UC, false, 5 * G)
	hear(w, r, DOOR, UC, true, 3 * G)
	hear(w, r, "Eve Arch", UC, true, 1 * G)
	eq(names(r.W.DriverList.OpenFor("Undercity")), table.concat({ IN2, IN, "Eve Arch", DOOR }, ", "), "the cheaper one first in both")
	eq(names(r.W.DriverList.OpenFor("Ruins of Lordaeron")), "Eve Arch, " .. DOOR, "who asks for the entrance gets only that")
	T.clean(w)
end)

test("v304 place first: a click on one driver asks that driver", function()
	local w, r = world()
	hear(w, r, IN, UC, false, 3 * G)
	hear(w, r, DOOR, UC, true, 1 * G)
	r.W.UI.Show("confirm", r.W.Key(DOOR)) w:advance(1)
	press(w, r)
	eq(r.W.ride.driver, DOOR, "the one picked")
	eq(r.W.ride.dest, "Ruins of Lordaeron", "where they go")
	T.clean(w)
end)

test("v304 place first: the place's list, whatever it is sorted by", function()
	local w, r = world()
	hear(w, r, IN, UC, false, 3 * G)
	hear(w, r, IN2, UC, false, 9 * G, "busy")
	hear(w, r, DOOR, UC, true, 1 * G)
	local W = r.W
	local LB = W.Mod("UI.Rider.ListBar")
	local function rows(place)
		local out = {}
		for _, it in ipairs(LB.Data({ place = place, text = place }).items) do if it.key then out[#out + 1] = W.drivers[it.key].name end end
		return table.concat(out, ", ")
	end
	eq(rows("Undercity"), table.concat({ IN, DOOR, IN2 }, ", "), "the open one in the place, then the entrance, then who is busy")
	local order = LB.Order
	LB.Order = function() return "price" end
	eq(rows("Undercity"):find(IN, 1, true), 1, "by price too")
	LB.Order = order
	eq(rows("Ruins of Lordaeron"), DOOR, "the entrance's own list")
	T.clean(w)
end)

test("v304 place first: who is only told of by others holds nobody back", function()
	local w, r = world()
	hear(w, r, IN, UC, false, 3 * G)
	hear(w, r, DOOR, UC, true, 1 * G)
	local W = r.W
	local list = { W.drivers[W.Key(DOOR)], W.drivers[W.Key(IN)] }
	eq(names(W.DriverList.PlaceFirst(list, "Undercity")), IN .. ", " .. DOOR, "control: heard themselves")
	W.drivers[W.Key(IN)].told = true
	eq(names(W.DriverList.PlaceFirst(list, "Undercity")), DOOR .. ", " .. IN, "told of")
	T.clean(w)
end)

test("v304 place first: the offer after a no names the place's driver before the entrance's", function()
	local w, r = world()
	hear(w, r, IN, UC, false, 3 * G)
	hear(w, r, IN2, UC, false, 4 * G)
	hear(w, r, DOOR, UC, true, 1 * G)
	local W = r.W
	W.UI.Show("confirm", W.Key(IN)) w:advance(1)
	press(w, r)
	no(w, r, IN)
	local d = W.Mod("UI.Rider.Done").Data({ view = "sorry" })
	eq(d.next and d.next.key, W.Key(IN2), "the next best")
	T.clean(w)
end)

test("v304 place first: the button changes from the place to the entrance under the mouse: that click asks nobody", function()
	local w, r = world()
	hear(w, r, IN, UC, false, 3 * G)
	hear(w, r, DOOR, UC, true, 1 * G)
	local W = r.W
	pick(w, r, "Undercity")
	w:advance(1)
	W.drivers[W.Key(IN)].state = "paused" -- (nothing is drawn yet)
	click(w, r)
	eq(W.ride, nil, "nobody was asked: the button said Undercity")
	w:advance(1)
	eq(foot(where(r)), "to Ruins of Lordaeron \194\183 1g", "now it says where")
	press(w, r)
	eq(W.ride and W.ride.driver, DOOR, "and asks")
	T.clean(w)
end)

-- every entrance there is, in every language, as wide as in the game
local METRICS = dofile("tools/preview/textlayout.lua")
for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("v304 place first: the entrance's name has room at the button: " .. loc, function()
		H.textMetrics = METRICS
		local w = T.newWorld()
		local r = T.rider(w, ME, { spot = "Ratchet", faction = "Horde", money = 5000000, locale = loc, languageOn = true })
		T.settle(w)
		local W, UI = r.W, r.W.UI
		W.SetAdvanced(false)
		hear(w, r, DOOR, UC, true, 123456)
		local v = pick(w, r, "Undercity")
		w:advance(2)
		eq(foot(v), W.Lf("to %s \194\183 %s", W.PlaceLabel(UC.door), W.Money(123456)), "Where to?")
		local function inside(f, b, what)
			local x, y = H.rect(f), H.rect(b)
			ok(x.l >= y.l and x.l + x.w <= y.l + y.w and x.b >= y.b and x.b + x.h <= y.b + y.h, what .. ": inside")
			ok(not f:IsTruncated(), what .. ": whole")
		end
		inside(v.go.sub, v.go, "Where to?")
		UI.Show("place", "Undercity") w:advance(2)
		local c = UI.state.screens.confirm
		local f = c.request.place:IsShown() and c.request.place or c.goes
		ok(f:IsShown(), "the place's page names it")
		eq(f:GetText(), W.Lf("To %s", W.PlaceLabel(UC.door)), "the place's page")
		if f == c.request.place then inside(f, c.request, "the place's page") end
		H.textMetrics = nil
		T.clean(w)
	end)
end

test("v304 place first: a driver at an entrance is no other place for who asks for the raid", function()
	local w, r = world()
	local W = r.W
	for _, p in ipairs(PAIRS) do
		ok(W.AtEntrance(p.door, p.place), p.door)
		ok(not W.AtEntrance(p.door, p.door), "asked for itself")
		ok(not W.AtEntrance(p.place, p.place), "the place itself")
	end
	ok(W.GoesTo("Barrow Deeps: Winterspring", "The Barrow Deeps") and not W.AtEntrance("Barrow Deeps: Winterspring", "The Barrow Deeps"), "both doors are the raid")
	ok(not W.AtEntrance("Thunder Bluff", "Undercity"), "somewhere else")
	T.clean(w)
end)
