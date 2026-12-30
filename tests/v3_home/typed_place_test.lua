-- (3.0.0) The big button never books another place than the one typed. A player typed "everlook" in the search and was taken to Darnassus,
-- the town of their last rides (2.9.11). Here: Darnassus has a driver and was the last two rides, Everlook has none unless a case says so.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function drives(w, r, name, dest, copper)
	w:addBot(name, { spot = "Ratchet" })
	w:inject(name, "D~1~" .. dest .. "~1413~500~500~" .. copper .. "~~open~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
end
local function scene(o)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance", spot = "Stormwind", screenW = 1365, screenH = 768 })
	local W = r.W
	T.settle(w)
	W.db.coach, W.db.sizeAsked, W.db.bookMaxGold, W.Booking.ON = true, true, 10, true
	W.db.fold = { v = 1, pages = {}, narrow = not o.wide }
	W.SetAdvanced(o.advanced == true)
	for i = 1, 2 do W.db.rides[i] = { driver = "Ann Bay", driverKey = "ann bay", dest = "Darnassus", price = 20000, at = r.env.time() - 86400 * i } end
	drives(w, r, "Ann Bay", "Darnassus", 20000)
	if o.served then drives(w, r, "Eve Snow", "Everlook", 30000) end
	w:advance(1)
	W.UI.Toggle(true)
	if W.UI.state.splashing then W.UI.EndSplash() end
	w:advance(2)
	return w, r, W, W.UI.state.screens.home
end
local function calm(r)
	local UI = r.W.UI
	UI.RefreshNow()
	UI.state.animUntil = 0
	UI.SyncSecure()
	r.world:advance(0.6)
end
-- what a click on the big button would ask for: the words on it, and whether the button of the game that sends a request lies there
local function where(r, s)
	calm(r)
	ok(s.where:IsVisible(), "\"Where to?\" is up")
	local b = r.env.WuberRequestButton
	return tostring(s.where.go.title:GetText()), tostring(s.where.go.sub:GetText() or ""), b ~= nil and b:IsVisible() == true
end
local function toList(r, s) r:clickOn(s.where.tiles[4]) r.world:advance(1) end -- ("Somewhere else")
local function asked(W) return W.ride ~= nil or W.Booking.State().active == true end

for _, o in ipairs({ { "narrow" }, { "wide", wide = true }, { "advanced", advanced = true }, { "advanced and wide", advanced = true, wide = true } }) do
	test("typed place: \"everlook\", Enter and the search icon ask for no other place, " .. o[1], function()
		local w, r, W, s = scene(o)
		if not o.advanced then
			local title, sub, live = where(r, s)
			eq(title, "Summon me", "before: the town of the last rides is offered")
			ok(sub:find("Darnassus", 1, true) and live, "before: " .. sub)
			toList(r, s)
		end
		local function look(how)
			calm(r)
			eq(W.UI.state.filter and W.UI.state.filter.place, "Everlook", how .. ": the place searched for")
			eq(s.header:GetText(), "Drivers to Everlook", how .. ": the page says it")
			eq(#s.data.list, 0, how .. ": nobody is listed")
			eq(s.main:IsVisible(), false, how .. ": no big button for the town of the last rides")
			local b = r.env.WuberRequestButton
			eq(b ~= nil and b:IsVisible() == true, false, how .. ": nothing that sends a request")
			eq(asked(W), false, how .. ": nobody was asked")
		end
		r:type(s.search.edit, "everlook", false) w:advance(0.5) look("typed")
		r:type(s.search.edit, "everlook", true) w:advance(0.5) look("Enter")
		s.search.edit:ClearFocus()
		local i = H.rect(s.search.icon)
		r:moveMouse(i.l + i.w / 2, i.b + i.h / 2)
		r:clickAt(i.l + i.w / 2, i.b + i.h / 2) w:advance(0.5) look("the icon")
		W.UI.Toggle(false) w:advance(1) W.UI.Toggle(true) w:advance(1) look("the window opened again")
		T.clean(w)
	end)
end

-- the ways from a typed place back to "Where to?"
local BACK = {
	{ "Back", function(r, s) toList(r, s) r:type(s.search.edit, "everlook", true) r.world:advance(1) r:clickOn(s.back) end },
	{ "Back, with another town tapped before", function(r, s)
		for i = 1, 3 do if s.where.tiles[i].place == "Darnassus" then r:clickOn(s.where.tiles[i]) end end
		r.world:advance(1) toList(r, s) r:type(s.search.edit, "everlook", true) r.world:advance(1) r:clickOn(s.back)
	end },
	{ "/wuber everlook and home", function(r) r:slash("/wuber everlook") r.world:advance(1) r.W.UI.Show("home") end },
	{ "searched from another page, and the cross", function(r, s) r.W.UI.SetSearch("Everlook") r.world:advance(1) r:clickOn(s.search.clear) end },
}
for _, b in ipairs(BACK) do
	test("typed place: \"Where to?\" keeps Everlook without a driver: " .. b[1], function()
		local w, r, W, s = scene({})
		where(r, s)
		b[2](r, s) w:advance(1)
		local title, sub, live = where(r, s)
		eq(W.UI.state.wherePlace, "Everlook", "the place on the button (it says " .. title .. ", " .. sub .. ")")
		eq(live, false, "nothing that sends a request lies on it")
		ok(not (title .. sub):find("Darnassus", 1, true), "it does not name the town of the last rides: " .. title .. ", " .. sub)
		r:clickOn(s.where.go) w:advance(1)
		eq(asked(W), false, "a click asks nobody")
		eq(W.IsWatched("Everlook"), true, "a click tells them when a driver to Everlook opens")
		eq(W.IsWatched("Darnassus"), false, "and nothing about Darnassus")
		-- a tap on a tile still chooses
		for i = 1, 3 do if s.where.tiles[i].place == "Darnassus" then r:clickOn(s.where.tiles[i]) end end
		w:advance(1)
		title, sub, live = where(r, s)
		ok(title == "Summon me" and sub:find("Darnassus", 1, true) and live, "a tapped tile is the choice again: " .. title .. ", " .. sub)
		T.clean(w)
	end)
	test("typed place: \"Where to?\" keeps Everlook and its driver: " .. b[1], function()
		local w, r, W, s = scene({ served = true })
		where(r, s)
		b[2](r, s) w:advance(1)
		local title, sub, live = where(r, s)
		eq(title, "Summon me", "a driver goes there")
		ok(sub:find("Everlook", 1, true) and live, "and the button says where: " .. sub)
		T.clean(w)
	end)
end

test("typed place: words that are no one place mark no town until a tile is tapped", function()
	for _, words in ipairs({ "winterspring", "dm", "nosuchplaceatall" }) do
		local w, r, W, s = scene({})
		where(r, s)
		toList(r, s)
		r:type(s.search.edit, words, true) w:advance(1)
		r:clickOn(s.back) w:advance(1)
		local title, sub, live = where(r, s)
		eq(title, "Choose a place", words .. ": the button asks for a place (" .. sub .. ")")
		eq(live, false, words .. ": nothing that sends a request")
		for i = 1, 3 do if s.where.tiles[i].place == "Darnassus" then r:clickOn(s.where.tiles[i]) end end
		w:advance(1)
		title, sub, live = where(r, s)
		ok(title == "Summon me" and sub:find("Darnassus", 1, true) and live, words .. ": a tapped tile: " .. title .. ", " .. sub)
		T.clean(w)
	end
end)

test("typed place: words wiped away leave the page as it was", function()
	local w, r, W, s = scene({})
	where(r, s)
	toList(r, s)
	r:type(s.search.edit, "everlook", true) w:advance(1)
	r:clickOn(s.search.clear) w:advance(1)
	r:clickOn(s.back) w:advance(1)
	local title, sub = where(r, s)
	ok(title == "Summon me" and sub:find("Darnassus", 1, true), "the town of the last rides: " .. title .. ", " .. sub)
	T.clean(w)
end)
