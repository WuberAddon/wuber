-- What the pages of Request say has to be true: the first fare of a place, the cap of WUBER HOUR, an answered wish, who is open, and why a
-- click asked nobody.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C, P = X.C, X.P

-- A very low fare is never the one a headline or a place's card begins with; alone at its place that driver is shown as any other. The engine
-- marks such a driver in the plan (quiet).
local function put(S, name, price)
	local key = S.W.Key(name)
	S.W.drivers[key] = { name = name, key = key, addr = name, dest = C.PLACE, price = price, state = "open", team = 3, crew = 3, queue = 0, heard = S.env.GetTime(), service = name }
	S.w:addBot(name, { spot = C.PLACE, class = "WARLOCK" })
	S.W.Fire("DRIVERS")
	S.w:advance(0.6)
	return key
end
local function low(S, price, state)
	local key = put(S, "Low Moon", price)
	S.W.drivers[S.akey].state = state or "open"
	S.W.Fire("DRIVERS")
	S.w:advance(0.6)
	return key
end

test("v3 request words: Where to?: a 50s driver beside one at 1g 1s does not lead the place's card, and the button keeps its price", function()
	local S = X.scene({})
	local key = low(S, 5000)
	eq(S.W.DriverList.Quiet(key), true, "control: 50s is a very low fare here")
	X.PAGES[3].open(S)
	local said = P.words(S.r, P.page(S.r))
	ok(not said:find("from 50s", 1, true), "the place's card: " .. said:sub(1, 160))
	ok(said:find("from 1g 1s", 1, true), "it says the first usual fare: " .. said:sub(1, 160))
	ok(said:find("up to 1g 1s", 1, true), "the button still says the most it can cost: " .. said:sub(1, 240))
	T.clean(S.w)
end)

test("v3 request words: a place's page: the range beside the drivers does not start at a very low fare", function()
	local S = X.scene({})
	local key = low(S, 5000)
	eq(S.W.DriverList.Quiet(key), true, "control: 50s is a very low fare here")
	X.PAGES[2].open(S)
	local said = P.words(S.r, P.page(S.r))
	ok(not said:find("50s - ", 1, true), "the headline: " .. said:sub(1, 200))
	ok(said:find("up to 1g 1s", 1, true), "the button still says the most it can cost: " .. said:sub(1, 240))
	local sent = X.click(S, X.button(S), 0.5)
	eq(#sent.asks, 1, "and it books")
	T.clean(S.w)
end)

test("v3 request words: a very low fare that is the only one at its place is shown as usual, and books", function()
	for _, i in ipairs({ 2, 3 }) do
		local S = X.scene({})
		S.a.w = nil
		local key = low(S, 5000, "paused")
		eq(S.W.DriverList.Quiet(key), false, "control: alone it is an ordinary fare")
		X.PAGES[i].open(S)
		local said = P.words(S.r, P.page(S.r))
		ok(said:find("50s", 1, true), "its price stands there: " .. said:sub(1, 200))
		ok(not said:find("no driver yet | Orgrimmar", 1, true), "the place is served")
		T.clean(S.w)
	end
end)

-- WUBER HOUR is a promise of 67s at most: a driver who carries the hour's mark at a higher fare is not shown with "67s cap" over a button that
-- says 2g 50s.
local function page(price)
	local S = X.scene({})
	local key = S.W.Key("Hour Moon")
	S.W.drivers[key] = { name = "Hour Moon", key = key, addr = "Hour Moon", dest = C.PLACE, price = price, wuberHour = true, state = "open", team = 3, crew = 3, queue = 0, heard = S.env.GetTime(), service = "Hour" }
	S.w:addBot("Hour Moon", { spot = C.PLACE, class = "WARLOCK" })
	S.W.Fire("DRIVERS")
	S.UI.Show("confirm", key)
	X.up(S)
	return S, P.words(S.r, P.page(S.r))
end

test("v3 request words: a driver with the hour's mark who asks 2g 50s is not shown as WUBER HOUR", function()
	local S, said = page(25000)
	ok(said:find("Summon me · 2g 50s", 1, true), "control: the button says her price: " .. said:sub(1, 300))
	ok(not said:find("WUBER HOUR", 1, true), "the card over it: " .. said:sub(1, 200))
	T.clean(S.w)
end)
test("v3 request words: at 67s the card stands", function()
	local S, said = page(6700)
	ok(said:find("WUBER HOUR", 1, true), said:sub(1, 200))
	ok(not said:find("67s cap", 1, true), "(3.0.0) the price stands on the page three times already: " .. said:sub(1, 200))
	T.clean(S.w)
end)

-- "Zed Moon goes there now." is news for a while. It does not come back an hour later, when the same place is searched again and that driver is open.
test("v3 request words: the answer to a wish is told while it is news, not an hour later", function()
	local S = X.scene({})
	S.W.SetAdvanced(true)
	S.UI.HomeView("list")
	S.UI.Show("home")
	X.up(S)
	ok(S.W.Bounty.Pin("Undercity", 15000), "control: pinned")
	S.w:advance(2)
	S.UI.SetSearch("Undercity")
	S.w:advance(1)
	local key = S.W.Key("Zed Moon")
	S.w:addBot("Zed Moon", { spot = "Undercity", class = "WARLOCK" })
	local function there(on)
		S.W.drivers[key] = on and { name = "Zed Moon", key = key, addr = "Zed Moon", dest = "Undercity", price = 14000, state = "open", team = 3, crew = 3, queue = 0, heard = S.env.GetTime(), service = "Zed" } or nil
		S.W.Fire("DRIVERS")
		S.w:advance(2)
	end
	local function says() return P.words(S.r, P.page(S.r)):find("Zed Moon goes there now.", 1, true) ~= nil end
	there(true)
	eq(S.W.Bounty.Mine(), nil, "control: the bounty ended, somebody goes there")
	eq(says(), true, "told at once")
	there(false)
	S.UI.SetSearch("")
	S.w:advance(3600)
	there(true)
	S.UI.SetSearch("Undercity")
	S.w:advance(1)
	local said = P.words(S.r, P.page(S.r))
	ok(said:find("Zed", 1, true), "control: the driver is in the list")
	eq(says(), false, "an hour later the old news stands on the page: " .. said:sub(1, 330))
	T.clean(S.w)
end)

test("v3 request words: a place's page in a group does not say that nobody is open while two drivers are", function()
	local S = X.scene({ second = { price = 10200 } })
	S.W.InGroup = function() return true end
	S.env.IsInGroup = function() return true end
	S.UI.Show("place", C.PLACE)
	X.up(S)
	local said = P.words(S.r, P.page(S.r))
	ok(said:find("Leave group", 1, true), "control: the button that helps: " .. said:sub(1, 300))
	ok(not said:find("No open drivers", 1, true), said:sub(1, 300))
	T.clean(S.w)
end)

-- (24 Dec: until then the button said "Summon me", and a click opened the list with a note)
test("v3 request words: Where to?, the network is away: the button says that it opens the list, and the page says why", function()
	local S = X.scene({})
	X.PAGES[3].open(S)
	S.W.net.cantSend = true
	S.UI.RefreshNow()
	S.w:advance(0.6)
	local words = P.words(S.r, P.page(S.r))
	ok(not words:find("Summon me", 1, true), "Summon me, while nobody can be asked: " .. words:sub(1, 200))
	ok(words:find("Wuber can't send messages right now.", 1, true), "why: " .. words:sub(1, 300))
	local b = P.button(S.r, "See all drivers")
	ok(b, "control: the button is there")
	local sent = X.click(S, b, 0.6)
	eq(#sent.asks, 0, "nobody is asked")
	ok(not S.UI.state.screens.home.where:IsVisible(), "the list")
	T.clean(S.w)
end)
