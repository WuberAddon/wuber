-- What a press on a page does to a price, a rider's right to be served, a message, an offer or an order. The old cases that pressed these
-- buttons look inside one page and went to the part that draws it (tests/v3_<part>/old_*); these go by words and presses, so they stay
-- when the page is drawn anew.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses

-- a driver at Orgrimmar with the Drive page open
local function driver(opts)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, opts or { spot = "Orgrimmar" })
	T.settle(w)
	d.W.db.coach = true
	d.W.Char().wizard = true
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)
	return w, d, d.W
end

-- the button on show with this label (or whose label starts so: "Don't serve again until 17 Dec"): pressed where it is drawn, scrolled in first when it must be
local function press(c, label, who)
	local b
	if who then b = P.beside(c, who, label) else b = P.button(c, label) or c:button("^" .. label:gsub("%p", "%%%0"), { pattern = true }) end
	if not b then error("no button \"" .. label .. "\"" .. (who and " beside " .. who or "") .. ": " .. P.words(c), 2) end
	if c:topAt(b) ~= b then c:scrollIntoView(b) end
	c:clickOn(b)
	c.world:advance(0.5)
	return b
end

test("page presses: a price nobody can read is never saved, and one under the lowest fare is saved as the lowest", function()
	local w, d, W = driver()
	W.Char().price = 17500
	ok(W.Driver.ShowSheet("sheet"), "the price sheet opens")
	w:advance(1)
	d:type(P.box(d, W.Money(17500)) or error("no box holds the price: " .. P.words(d)), "notamoney", false)
	w:advance(0.2)
	press(d, "Save")
	eq(W.Char().price, 17500, "Save keeps the old price")
	local box = P.box(d, "notamoney") or error("the sheet stays open for a better price: " .. P.words(d))
	d:type(box, "10s", false)
	w:advance(0.2)
	press(d, "Save")
	eq(W.Char().price, W.MIN_PRICE, "10s becomes the lowest fare")
	eq(P.box(d, "10s"), nil, "and the sheet is closed")
	T.clean(w)
end)

test("page presses: the place she picks by name is the one she sells to from then on", function()
	local w, d, W = driver()
	W.Char().price = 17500
	W.Driver.ShowSheet("sheet")
	w:advance(1)
	press(d, "Choose")
	d:type(P.box(d, "") or error("no empty box for the place: " .. P.words(d)), "Underc", false)
	w:advance(0.5)
	press(d, "Undercity")
	ok(W.Char().dest ~= "Undercity", "nothing is saved before Save")
	press(d, "Save")
	eq(W.Char().dest, "Undercity", "the place")
	eq(W.Char().price, 17500, "the price stays")
	T.clean(w)
end)

test("page presses: Unblock lets the rider ask again, and nobody else", function()
	local w, d, W = driver()
	W.Drive.Blacklist("Bad Rider", "left unpaid")
	W.Drive.Blacklist("Worse One", "left unpaid")
	W.Driver.ShowScreen("blocked")
	w:advance(1)
	press(d, "Unblock", "Bad")
	eq(W.Drive.BlockEntry("bad rider"), nil, "Bad Rider is free")
	ok(W.Drive.BlockEntry("worse one"), "Worse One is still blocked")
	eq(P.beside(d, "Bad", "Unblock"), nil, "and off the list")
	T.clean(w)
end)

test("page presses: Don't serve holds a rider who owes a fare, the next press serves him again", function()
	local w, d, W = driver()
	local DR = W.Drive
	DR.OwesFare = function(name) return name == "Ower" end
	ok(W.Driver.ShowSheet("note", { name = "Ower" }), "the rider's sheet opens")
	w:advance(1)
	eq(DR.ServeHold("Ower"), nil, "setup: he is served")
	local at = press(d, "Don't serve again")
	ok(DR.ServeHold("Ower"), "held")
	d:clickOn(at)
	w:advance(0.5)
	eq(DR.ServeHold("Ower"), nil, "served again")
	T.clean(w)
end)

test("page presses: a message the spam check refuses is not saved, and the page says why", function()
	local w, d, W = driver()
	W.Driver.ShowScreen("messages")
	w:advance(1)
	d:clickText("Thanks")
	w:advance(1)
	W.Drive.TemplateSpam = function(text) return text:find("cheap", 1, true) and "gold selling" or nil end
	local before = W.Drive.db.templates and W.Drive.db.templates.thanks
	local box = P.box(d) or error("no box to type the message in: " .. P.words(d))
	d:type(box, "buy gold cheap", false)
	w:advance(0.5)
	ok(P.words(d, P.page(d)):find("The spam check would refuse this", 1, true), "it says why: " .. P.words(d, P.page(d)))
	press(d, "Save")
	eq(W.Drive.db.templates and W.Drive.db.templates.thanks, before, "not saved")
	d:type(P.box(d), "Thank you, safe travels!", false)
	w:advance(0.5)
	press(d, "Save")
	eq(W.Drive.db.templates.thanks, "Thank you, safe travels!", "good words are")
	T.clean(w)
end)

-- a rider at Orgrimmar with Home open and nobody driving; a searched place, or none
local function home(search, name, class)
	local w = T.newWorld()
	local r = T.rider(w, name or T.TESTCHAR, { spot = "Orgrimmar", class = class })
	w:advance(15)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.EndCoach()
	if search then
		r.W.UI.state.homeList = true -- (the list of drivers: "See all drivers")
		r.W.UI.SetSearch(search)
		r.W.UI.Show("home")
		w:advance(3)
	end
	return w, r
end

test("page presses: a bounty goes out once, for the place and the sum she pressed, and its own button takes it down", function()
	local w, r = home("Undercity")
	press(r, "1g 50s")
	eq(r.W.Bounty.Mine(), nil, "a sum alone pins nothing")
	press(r, "Pin 1g 50s")
	w:advance(5)
	local mine = r.W.Bounty.Mine() or error("no bounty: " .. P.words(r))
	eq(mine.place, "Undercity", "the place she searched")
	eq(mine.copper, 15000, "the sum she chose")
	local n = 0
	for _, e in ipairs(T.msgs(w, "W", T.TESTCHAR)) do
		if e.chatType == "CHANNEL" then
			n = n + 1
			ok(e.text:find("Undercity~15000", 1, true), "the drivers read the same: " .. e.text)
		end
	end
	eq(n, 1, "one message")
	press(r, "Take down")
	eq(r.W.Bounty.Mine(), nil, "taken down")
	T.clean(w)
end)

test("page presses: no bounty can be pinned for words that are no place, or for the city she stands in", function()
	for _, words in ipairs({ "zzzznotaplace", "Orgrimmar" }) do
		local w, r = home(words)
		local pins = 0
		r.W.Bounty.Pin = function() pins = pins + 1 return true end
		if P.button(r, "More") then press(r, "More") end
		if P.button(r, "Pin a bounty") then press(r, "Pin a bounty") end
		local pin = r:button("^Pin %d", { pattern = true })
		if pin then r:clickOn(pin) w:advance(0.5) end
		eq(pins, 0, words .. ": nothing is pinned")
		T.clean(w)
	end
end)

test("page presses: Serve it tells a driver who stands elsewhere to go there, and opens her price only where she stands", function()
	local w, d, W = driver()
	W.Bounty.Demand = function() return { { place = "Ashenvale", riders = 1 }, { place = "Orgrimmar", riders = 2 } } end
	local dest = W.Char().dest
	ok(W.Driver.ShowSheet("demand"), "what riders want")
	w:advance(1)
	press(d, "Serve it", "Ashenvale")
	ok(P.sees(d, "Go to Ashenvale to serve them"), "she is told to go: " .. P.words(d))
	eq(P.button(d, "Save"), nil, "no price sheet for a place she is not at")
	eq(W.Char().dest, dest, "and she does not sell summons to it")
	press(d, "Serve it", "Orgrimmar")
	ok(P.button(d, "Save"), "her price sheet, where she stands")
	T.clean(w)
end)

test("page presses: a Mage starts delivering with one press, and never in a fight", function()
	local w, m = home(nil, T.ANA, "MAGE")
	m:setBag(5350, 40)
	w:advance(1)
	w:enterCombat(m)
	press(m, "Start delivering")
	eq(m.W.Eats.SignedUp(), false, "not in a fight")
	w:leaveCombat(m)
	w:advance(1)
	press(m, "Start delivering")
	eq(m.W.Eats.SignedUp(), true, "signed up")
	eq(m.W.Eats.Delivering(), true, "and delivering")
	T.clean(w)
end)

test("page presses: Order sends one order for what she chose, none in a fight, and a refusal is told", function()
	local E = dofile(T.dir .. "/eats/lib.lua")(T)
	local w, b = home(nil, T.BEA, "WARRIOR")
	local m = E.mage(w, T.ANA, { spot = "Orgrimmar", spells = { 5504 } })
	T.settle(w)
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	local real, asked, answer = b.W.Eats.PlaceOrder, {}, nil
	b.W.Eats.PlaceOrder = function(who, items, ...)
		asked[#asked + 1] = { who = who, items = items }
		if answer then return nil, answer end
		return real(who, items, ...)
	end
	press(b, "Order water")
	eq(#asked, 0, "opening the order orders nothing")
	w:enterCombat(b)
	press(b, "Order")
	eq(b.W.Eats.MyOrder(), nil, "no order in a fight")
	w:leaveCombat(b)
	w:advance(1)
	for why, words in pairs({ live = "already have an order", mage = "delivering" }) do
		answer = why
		press(b, "Order ")
		ok(P.words(b, P.page(b)):find(words, 1, true), why .. ": she is told: " .. P.words(b, P.page(b)))
	end
	answer, asked = nil, {}
	press(b, "Order ")
	w:advance(1)
	eq(#asked, 1, "one press, one order")
	eq(asked[1].who, b.W.Key(T.ANA), "to the Mage on the page")
	eq(#asked[1].items, 1, "one kind")
	eq(asked[1].items[1].stacks, 1, "one stack of it, as the page said")
	ok(b.W.Eats.MyOrder(), "and it is under way")
	T.clean(w)
end)

test("page presses: Send offers asks the friends who are ticked and nobody else, and says when an offer could not go", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	for _, name in ipairs({ T.BOB, T.BEA }) do T.rider(w, name, { spot = "Orgrimmar" }) end
	T.settle(w)
	w:group({ T.ANITA, T.BOB, T.BEA })
	w:advance(2)
	T.openDrive(d)
	d.W.Driver.ShowScreen("wizard")
	w:advance(1)
	local DR, asked = d.W.Drive, {}
	DR.OfferCrew = function(name) asked[#asked + 1] = d.W.Key(name) return false end
	d:clickText("My friends help")
	press(d, "Next")
	eq(#asked, 0, "nobody is asked by themselves")
	-- (everybody in the group is ticked at first) the switch in Bea's row: the button without words nearest to her name
	local row, switch = H.state[P.says(d, T.BEA)].parent, nil
	for _, obj in ipairs(d.widgets) do
		local s = H.state[obj]
		if s.parent == row and (s.otype == "Button" or s.otype == "CheckButton") and H.visible(obj) and P.words(d, obj) == "" then switch = obj end
	end
	d:clickOn(switch or error("no switch in Bea's row"))
	w:advance(0.5)
	press(d, "Send offers")
	eq(table.concat(asked, ", "), d.W.Key(T.BOB), "the one she left ticked")
	ok(P.sees(d, "Couldn't send the offer to " .. T.BOB:match("^%S+")), "she is told: " .. P.words(d))
	T.clean(w)
end)
