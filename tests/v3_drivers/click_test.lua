-- Version 3, the driver list: a click on a row is for the driver the player pressed, at the price and place the row said; and the rows
-- stand still while the mouse is on them. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, dofile(T.dir .. "/lib/attacks.lua")(T))
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)

local function words(fs) return fs.wuberText or fs:GetText() or "" end
local function middle(f)
	local b = H.rect(f)
	return b.l + b.w / 2, b.b + b.h / 2
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
-- a rider with Home's list open and still for a while
local function rider(drivers)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1920, screenH = 1080 })
	w:advance(15)
	local W = r.W
	W.SetAdvanced(true)
	W.db.coach, W.db.suggestions, W.db.sizeCard, W.db.sizeAsked = true, false, true, true
	W.db.fold = { v = 1, pages = {}, narrow = true }
	for key in pairs(W.drivers) do W.drivers[key] = nil end
	local said = {}
	local toast = W.UI.Toast
	W.UI.Toast = function(text, ...) said[#said + 1] = tostring(text) return toast(text, ...) end
	local function hear(name, dest, price, more)
		local d = { name = name, key = W.Key(name), dest = dest, price = price, state = "open", team = 3, crew = 3, queue = 0, service = name:match("^%S+") .. "'s Rides", heard = r.env.GetTime() }
		for k, v in pairs(more or {}) do d[k] = v end
		W.drivers[d.key] = d
		return d
	end
	local function redraw()
		W.Fire("DRIVERS")
		W.UI.Refresh(true)
		W.UI.RefreshNow()
		return W.UI.state.cards
	end
	for _, d in ipairs(drivers) do hear(d[1], d[2], d[3], d[4]) end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.Show("home")
	W.UI.HomeView("list")
	redraw()
	w:advance(1)
	return w, r, W, hear, redraw, said
end
-- the names from the top of the list down
local function order(W)
	local rows = {}
	for _, row in pairs(W.UI.state.cards) do if H.visible(row) then rows[#rows + 1] = row end end
	table.sort(rows, function(a, b) return a:GetTop() > b:GetTop() end)
	for i, row in ipairs(rows) do rows[i] = row.short end
	return table.concat(rows, " ")
end

test("v3 drivers click: pressed on one driver, who goes and leaves the row to another before the button is let go: nothing opens", function()
	for _, part in ipairs({ "ride", "row", "title sign" }) do
		local w, r, W, hear, redraw = rider({ { "Mia Runner", "Ratchet", 12500, { danger = 2 } } })
		local row = W.UI.state.cards["mia runner"]
		local x, y = middle(part == "ride" and row.ride or part == "row" and row or row.shield)
		local again
		r:hold(x, y, 0.2, nil, function()
			W.drivers["mia runner"] = nil
			hear("Zed Dear", "Booty Bay", 90000, { danger = 2 })
			again = redraw()["zed dear"]
		end)
		eq(again, row, "the other driver stands on the same row")
		w:advance(0.6)
		eq(W.UI.state.screen, "home", part .. ": no page opened")
		-- and a click of its own opens the new driver's
		r:clickOn(again.ride)
		w:advance(0.6)
		eq(W.UI.state.screen, "confirm", part)
		eq(W.UI.state.confirmKey, "zed dear", part)
		done(w)
	end
end)

test("v3 drivers click: the same for the heart, for the right button's menu and for a place chip", function()
	local w, r, W, hear, redraw = rider({ { "Mia Runner", "Ratchet", 12500, {} } })
	local row = W.UI.state.cards["mia runner"]
	local function swap(from, name, dest)
		return function()
			W.drivers[from] = nil
			hear(name, dest, 90000)
			redraw()
		end
	end
	r:hoverOn(row)
	local x, y = middle(row.heart)
	r:hold(x, y, 0.2, nil, swap("mia runner", "Zed Dear", "Booty Bay"))
	ok(not W.IsFav("zed dear") and not W.IsFav("mia runner"), "nobody got the heart")
	w:advance(1)
	x, y = middle(row)
	r:hold(x, y, 0.2, "RightButton", swap("zed dear", "Mia Runner", "Ratchet"))
	local menu = W.Mod("UI.Rider.Cards").Menu()
	ok(not menu or not menu:IsShown(), "no menu for somebody else")
	w:advance(1)
	hear("Bob Stone", "Undercity", 9000)
	hear("Ivy Moss", "Undercity", 9000)
	redraw()
	w:advance(1)
	local chips = W.UI.state.screens.home.chips
	eq(chips.items[2].place, "Undercity")
	x, y = middle(chips.list[2])
	r:hold(x, y, 0.2, nil, function()
		W.drivers["bob stone"], W.drivers["ivy moss"] = nil, nil
		hear("Nia Walker", "Booty Bay", 9000)
		hear("Eva Stone", "Booty Bay", 9000)
		redraw()
	end)
	eq(chips.items[2].place, "Booty Bay", "another place took the chip")
	eq(W.UI.state.filter, nil, "and was not searched for")
	done(w)
end)

-- (Request's first 0.4 s on the screen ask nobody, and a click in them says so: tests/v3_slots_request/appears_test.lua)
test("v3 drivers click: the usual click opens the page and Request counts half a second later; nothing lies over it", function()
	local S = C.scene({ second = { price = 5200, spot = "Booty Bay" } })
	SCREENS.rows.open(S)
	S.w:advance(2.5)
	C.mark(S)
	S.r:clickOn(SCREENS.rows.ride(S, S.bkey))
	S.w:advance(0.55)
	S.r:clickOn(SCREENS.confirm.button(S))
	S.w:advance(0.3)
	eq(#C.sent(S).asks, 1, "asked")
	T.clean(S.w)
end)

-- (the button by its place on the screen: what lies over it takes the click)
local function press(S)
	local x, y = middle(SCREENS.confirm.button(S))
	S.r:clickAt(x, y)
	S.w:advance(0.05)
end
test("v3 drivers click: the price or the place changed since the row was drawn: the page says so, and Request waits half a second", function()
	for _, one in ipairs({
		{ "price", "Their price has just changed.", function(d) d.price = 80000 end },
		{ "place", "They have just moved to another place.", function(d) d.dest = "Ratchet" end },
	}) do
		for _, part in ipairs({ "row", "ride" }) do
			local S = C.scene({ second = { price = 5200, spot = "Booty Bay" } })
			SCREENS.rows.open(S)
			S.w:advance(2.5)
			local W, at = S.r.W, one[1] .. " by the " .. part .. ": "
			local row = SCREENS.rows.row(S, S.bkey)
			local was = words(row.price)
			one[3](W.drivers[S.bkey]) -- (heard this moment: the list is not drawn again yet)
			C.mark(S)
			S.toasts = {}
			S.r:clickOn(SCREENS.rows[part](S, S.bkey))
			eq(W.UI.state.screen, "confirm", at .. "the page is open")
			ok(table.concat(S.toasts, "\n"):find(one[2], 1, true), at .. "says it: " .. table.concat(S.toasts, " / "))
			if one[1] == "price" then
				ok(C.says(S.r, SCREENS.confirm.words(S), 80000), at .. "the new price stands there: " .. SCREENS.confirm.words(S))
				ok(was ~= SCREENS.confirm.words(S))
			end
			for _ = 1, 3 do -- 0, 0.15 and 0.3 seconds after it opened
				press(S)
				eq(#C.sent(S).asks, 0, at .. "not asked before it could be read")
				S.w:advance(0.1)
			end
			S.w:advance(0.6)
			press(S)
			S.w:advance(0.3)
			eq(#C.sent(S).asks, 1, at .. "asked half a second later")
			T.clean(S.w)
		end
	end
end)

test("v3 drivers click: the same in a fight, where the button that asks cannot be moved away", function()
	local S = C.scene({ second = { price = 5200, spot = "Booty Bay" } })
	SCREENS.confirm.open(S) -- (the button is made and laid before the fight)
	S.w:advance(2.5)
	SCREENS.rows.open(S)
	S.w:advance(1)
	S.w:enterCombat(S.r)
	S.w:advance(0.5)
	S.r.W.drivers[S.bkey].price = 80000
	C.mark(S)
	S.r:clickOn(SCREENS.rows.ride(S, S.bkey))
	press(S)
	S.w:advance(0.2)
	press(S)
	eq(#C.sent(S).asks, 0, "not asked")
	T.clean(S.w)
end)

test("v3 drivers click: a row that has only just come there, or only just said its price, is not asked by a double click", function()
	for _, how in ipairs({ "new price", "new driver", "moved" }) do
		local S = C.scene({ second = { price = 5200, spot = "Booty Bay" } })
		SCREENS.rows.open(S)
		S.w:advance(2.5)
		local W = S.r.W
		if how == "new price" then W.drivers[S.bkey].price = 80000 end
		if how == "new driver" then
			local d = W.drivers[S.bkey]
			W.drivers[S.bkey] = nil
			W.UI.Refresh(true)
			W.UI.RefreshNow()
			S.w:advance(1)
			W.drivers[S.bkey] = d
		end
		if how == "moved" then
			local d = {}
			for k, v in pairs(W.drivers[S.akey]) do d[k] = v end
			d.name, d.key, d.dest, d.avgSummon = "Ada Vale", "ada vale", "Ratchet", 20 -- (the only one there: no fare of theirs is very low)
			W.drivers["ada vale"] = d
		end
		W.Fire("DRIVERS")
		W.UI.Refresh(true)
		W.UI.RefreshNow()
		C.mark(S)
		S.r:clickOn(SCREENS.rows.ride(S, S.bkey))
		eq(W.UI.state.screen, "confirm", how)
		press(S)
		eq(#C.sent(S).asks, 0, how .. ": a double click asks nobody")
		S.w:advance(0.7)
		press(S)
		S.w:advance(0.3)
		eq(#C.sent(S).asks, 1, how .. ": half a second later it does")
		T.clean(S.w)
	end
end)

test("v3 drivers click: while the mouse is on the list everybody keeps their place; the order comes when it leaves", function()
	local w, r, W, hear, redraw = rider({ { "Mia Runner", "Ratchet", 12500 }, { "Bob Stone", "Ratchet", 13000 }, { "Nia Walker", "Ratchet", 14000 } })
	eq(order(W), "Mia Bob Nia")
	r:hoverOn(W.UI.state.cards["bob stone"].title and W.UI.state.cards["bob stone"])
	W.drivers["mia runner"].state = "paused"
	W.drivers["nia walker"].price = 11000
	hear("Ada Vale", "Ratchet", 10000)
	redraw()
	eq(order(W), "Mia Bob Nia Ada", "nobody moved, the new driver is last")
	eq(words(W.UI.state.cards["nia walker"].price), "1g 10s", "but what they say is new")
	eq(W.UI.state.cards["mia runner"].off, true)
	w:advance(3)
	eq(order(W), "Mia Bob Nia Ada", "as long as the mouse is there")
	-- gone: their row goes too
	W.drivers["bob stone"] = nil
	redraw()
	eq(order(W), "Mia Nia Ada")
	-- (today's Home keeps its rows in f.rows too, in the order they stand; the new one has only the list)
	local today = W.UI.state.screens.home.rows
	local rows = today and today.rows
	if rows and rows[1] then eq(rows[1].short .. rows[2].short .. rows[3].short, "MiaNiaAda") end
	r:moveMouse(2, 2)
	w:advance(0.6)
	eq(order(W), "Ada Nia Mia", "the mouse has left")
	done(w)
end)

test("v3 drivers click: another search is a new list, also with the mouse on it", function()
	local w, r, W, _, redraw = rider({ { "Mia Runner", "Ratchet", 12500 }, { "Bob Stone", "Ratchet", 13000 }, { "Nia Walker", "Undercity", 14000 } })
	r:hoverOn(W.UI.state.cards["nia walker"])
	W.drivers["bob stone"].price = 11000
	redraw()
	eq(order(W), "Mia Bob Nia")
	W.Mod("UI.Rider.Cards").applySearch("Ratchet", false)
	W.UI.RefreshNow()
	eq(order(W), "Bob Mia")
	done(w)
end)
