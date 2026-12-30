-- tests/v3_slots_request/ask_test.lua: "Ask for a summon" (today: Ask for a summon). The wish goes out for the place that the page named, at
-- the price on its button, once; it never books, and never stands beside a driver who goes there. Also the three things version 3 adds:
-- it is there without the Advanced setting, a zone offers its towns, and the page leads to the driver who opens. Run through tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C, P = X.C, X.P

local PLACE = "Gadgetzan"

-- the player types a place where the list has its search box. simple: without the Advanced setting
local function typed(S, place, simple)
	S.W.SetAdvanced(not simple)
	S.UI.HomeView(simple and "list" or nil)
	S.UI.Show("home")
	X.up(S)
	S.UI.SetSearch(place)
	S.UI.Refresh(true)
	S.w:advance(1)
end
-- the button that sends the wish, by its words
local function button(S)
	for _, words in ipairs({ "^Ask for a summon" }) do
		local b = S.r:button(words, { pattern = true })
		if b then return b end
	end
	return nil
end
local function pick(S, copper)
	for _, words in ipairs({ S.W.Money(copper), "Pledge " .. S.W.Money(copper) }) do
		local b = P.button(S.r, words)
		if b then S.r:clickOn(b) S.w:advance(0.2) return true end
	end
	return false
end
-- the wishes that went out, as { place, copper } (copper 0: taken down)
local function wishes(S)
	local out = {}
	for _, e in ipairs(T.msgs(S.w, "W", S.r.player.name, "CHANNEL")) do
		local f = T.fields(e)
		out[#out + 1] = { place = f[3], copper = tonumber(f[4]) }
	end
	return out
end
local function prices(S)
	local out = {}
	for i, copper in ipairs(S.UI.BOUNTY_PICKS) do out[i] = copper end
	return out
end
local function scene(opts) return X.scene(opts or { second = { price = 10200, spot = PLACE, state = "off" } }) end

test("slots-request ask: each price: the wish goes out once, for the place typed, at the price on the button", function()
	for i = 1, 3 do
		local S = scene()
		typed(S, PLACE)
		local copper = prices(S)[i]
		ok(pick(S, copper), "control: the price " .. copper .. " is offered")
		local b = button(S) or error("control: no button that asks", 0)
		ok(C.says(S.r, P.words(S.r, b), copper) or C.seesPrice(S.r, copper), "the button's words name the price")
		local sent = X.click(S, b)
		X.nobody(sent, "a wish books nobody")
		local out = wishes(S)
		eq(#out, 1, "one wish")
		eq(out[1].place, PLACE, "for the place typed") eq(out[1].copper, copper, "at the price shown")
		eq(S.W.Bounty.Mine().place, PLACE, "and it is up")
		T.clean(S.w)
	end
end)

test("slots-request ask: a double-click pins it once and does not take it down again", function()
	for _, gap in ipairs({ 0.1, 0.2, 0.35 }) do
		local S = scene()
		typed(S, PLACE)
		local x, y = X.middle(button(S))
		S.r:moveMouse(x, y)
		S.r:clickAt(x, y)
		S.w:advance(gap)
		S.r:clickAt(x, y)
		S.w:advance(1)
		local mine = S.W.Bounty.Mine()
		ok(mine and mine.place == PLACE, "it is up after a double-click")
		eq(#wishes(S), 1, "one wish went out")
		T.clean(S.w)
	end
end)

test("slots-request ask: a new place typed: the button asks for the place the page names, never for the one before", function()
	local S = scene()
	typed(S, PLACE)
	S.UI.SetSearch("Everlook")
	S.w:advance(0.05) -- (typed, and pressed at once)
	local b = button(S)
	local named = P.words(S.r, P.page(S.r))
	if b then X.click(S, b, 1) end
	S.w:advance(1)
	local mine = S.W.Bounty.Mine()
	if mine then ok(named:find(mine.place, 1, true), "the wish is for a place the page named: " .. mine.place .. " / " .. named) end
	if mine and mine.place == PLACE then ok(not named:find("Everlook", 1, true), "never for the place typed before") end
	S.w:advance(1)
	if not (mine and mine.place == "Everlook") then X.click(S, button(S) or error("control: no button for the new place", 0), 1) end
	eq(S.W.Bounty.Mine().place, "Everlook", "a second later it is the new place")
	T.clean(S.w)
end)

test("slots-request ask: a driver opens there as the player presses: no wish goes out, nobody is asked, and the page says so", function()
	local S = scene()
	typed(S, PLACE)
	local b = button(S)
	S.b.offer.state = "open"
	-- (the page draws itself again as soon as it hears of her: held here for the blink between the two)
	local refresh, draw = S.UI.Refresh, S.UI.RefreshNow
	S.UI.Refresh, S.UI.RefreshNow = function() end, function() end
	T.goOnline(S.b)
	for _ = 1, 300 do
		S.w:advance(0.1)
		local d = S.W.drivers[S.bkey]
		if d and d.state == "open" and d.dest == PLACE then break end
	end
	ok(H.visible(b), "control: the button is still there as the player presses")
	C.mark(S)
	S.r:clickOn(b)
	S.UI.Refresh, S.UI.RefreshNow = refresh, draw
	S.UI.Refresh(true)
	S.w:advance(1)
	X.nobody(C.sent(S), "the press")
	eq(#wishes(S), 0, "no wish beside an open driver")
	eq(S.W.Bounty.Mine(), nil, "and none is up")
	eq(button(S), nil, "the button is gone")
	ok(P.sees(S.r, "Bob"), "her row is there instead: " .. P.words(S.r, P.page(S.r)))
	T.clean(S.w)
end)

test("slots-request ask: no wish beside a driver who goes there, for a place the rider stands in, or during a ride", function()
	local S = scene()
	typed(S, C.PLACE)
	eq(button(S), nil, "beside an open driver")
	typed(S, "Orgrimmar")
	eq(button(S), nil, "for the town the rider is in")
	ok(S.W.RequestRide(S.akey), "control: a ride")
	S.w:advance(1)
	eq((S.W.Bounty.Pin(PLACE, 10000)), false, "the engine takes none during a ride")
	eq(#wishes(S), 0, "nothing went out")
	T.clean(S.w)
end)

test("slots-request ask: in a fight the wish goes out all the same, once, and nothing protected is tried", function()
	for _, way in ipairs({ "stuck", "drawn" }) do
		local S = scene()
		typed(S, PLACE)
		X.fight(S, way)
		X.nobody((X.click(S, button(S), 1)), way)
		eq(#wishes(S), 1, way .. ": wishes")
		eq(#S.w.violations, 0, way .. ": nothing protected")
		T.clean(S.w)
	end
end)

test("slots-request ask: Take down takes it down, once; a /reload keeps it, and nothing is asked twice", function()
	local S = scene()
	typed(S, PLACE)
	X.click(S, button(S), 1)
	local copper = S.W.Bounty.Mine().copper
	local was = S.r
	S.r = S.w:reload(S.r)
	ok(S.r ~= was, "control: a new window")
	S.W, S.UI, S.env = S.r.W, S.r.W.UI, S.r.env
	S.W.db.coach = true
	S.w:advance(10)
	local mine = S.W.Bounty.Mine()
	ok(mine and mine.place == PLACE and mine.copper == copper, "the wish is up after /reload, at its price")
	S.UI.Toggle(true)
	typed(S, PLACE)
	S.w:advance(62) -- (the engine sends one wish a minute)
	local down = P.button(S.r, "Remove") or error("control: no Take down on the page: " .. P.words(S.r, P.page(S.r)), 0)
	local x, y = X.middle(down)
	S.r:moveMouse(x, y)
	S.r:clickAt(x, y)
	S.w:advance(0.2)
	S.r:clickAt(x, y) -- (a double-click: whatever stands there next is not pressed)
	S.w:advance(2)
	eq(S.W.Bounty.Mine(), nil, "taken down")
	local out = wishes(S)
	eq(out[#out].copper, 0, "and the drivers hear it")
	T.clean(S.w)
end)

test("slots-request ask: an amount of the player's own: what the button says is what goes out", function()
	local S = scene()
	typed(S, PLACE)
	local own = P.button(S.r, "Custom")
	if own then S.r:clickOn(own) S.w:advance(0.2) end
	local box
	for _, f in ipairs(S.r.widgets) do
		local s = H.state[f]
		if s.otype == "EditBox" and H.visible(f) and s.text ~= PLACE and X.inside(f, P.page(S.r)) then box = f end
	end
	ok(box, "control: a box for the player's own amount")
	S.r:type(box, "2g 50s")
	S.w:advance(0.3)
	local b = button(S)
	ok(C.says(S.r, P.words(S.r, b), 25000), "the button says it: " .. P.words(S.r, b))
	S.r:type(box, "9g", false) -- (typed over, not confirmed)
	S.w:advance(0.2)
	b = button(S)
	local said = P.words(S.r, b)
	X.click(S, b, 1)
	ok(C.says(S.r, said, S.W.Bounty.Mine().copper), ("the button said \"%s\" and %s went out"):format(said, S.W.Money(S.W.Bounty.Mine().copper)))
	T.clean(S.w)
end)

---------------------------------------------------------------------------
-- What version 3 adds
---------------------------------------------------------------------------

test("slots-request ask: a player without the Advanced setting types a place nobody serves, and one main button asks for a summon", function()
	local S = scene()
	typed(S, PLACE, true)
	local b = button(S)
	ok(b, "no button that asks: " .. P.words(S.r, P.page(S.r)))
	X.click(S, b, 1)
	eq(wishes(S)[1].place, PLACE, "for the place typed")
	T.clean(S.w)
end)

test("slots-request ask: a zone typed offers its towns, and the wish goes out for the town (attack ask-zone)", function()
	local S = scene()
	typed(S, "Winterspring")
	ok(P.sees(S.r, "Everlook"), "a zone offers its towns: " .. P.words(S.r, P.page(S.r)))
	local town = X.pick(S, "Everlook")
	if town then S.r:clickOn(town) S.w:advance(0.5) end
	X.click(S, button(S), 1)
	eq(wishes(S)[1].place, "Everlook", "for the town")
	T.clean(S.w)
end)

test("slots-request ask: a driver opens at the place asked for: a minute and a half later the page still names her, with a Request button (attack ask-hands-over)", function()
		local S = scene()
		typed(S, PLACE)
		pick(S, prices(S)[2])
		X.click(S, button(S), 1)
		S.b.offer.state = "open"
		T.goOnline(S.b)
		S.w:advance(90)
		ok(S.W.drivers[S.bkey] and S.W.drivers[S.bkey].state == "open", "control: the rider heard of the driver")
		C.mark(S)
		X.nobody(C.sent(S), "nothing is asked by itself")
		local slot = S.UI.SlotButtons().request
		ok(slot, "the page leads to the driver")
		local words = P.words(S.r, P.page(S.r))
		ok(words:find("Bob", 1, true) and C.says(S.r, words, 10200), "it names her and her price: " .. words)
		X.one(S, X.click(S, slot), { to = T.BOB, place = PLACE, price = 10200 }, "one click")
		T.clean(S.w)
	end)
