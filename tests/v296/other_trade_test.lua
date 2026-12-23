-- 2.9.6, Wuber Eats: while the buyer's Mage is on the way, a trade window with somebody else says so (whom to pay, and no "Type 50s"
-- under it). The Mage's own trade, a trade the game does not name and people the buyer has other business with: no word.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 other trade"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local OTHER = "Zed Stone"

local function start()
	local w, m, b, id = E.accepted()
	local toasts, real = {}, b.W.UI.Toast
	b.W.UI.Toast = function(t, ...) toasts[#toasts + 1] = tostring(t) return real(t, ...) end
	local function strip() local card = E.card(b, 320) return table.concat(E.words(card), " | ") end
	return w, m, b, id, toasts, strip
end
local function trade(w, b, who)
	w:openTrade(b, w:player(who) or w:addBot(who, { spot = "Orgrimmar" }))
	w:advance(0.5)
end

test("296 other trade: a trade with somebody else names the Mage to pay, once, and takes the fee line away", function()
	local w, m, b, id, toasts, strip = start()
	local line = b.W.Lf("Don't pay this trade: pay %s.", T.ANA)
	ok(strip():find("Type 50s", 1, true), "setup: the fee line: " .. strip())
	trade(w, b, OTHER)
	eq(#toasts, 1, "one toast") eq(toasts[1], line, "whom to pay")
	eq((b.W.Eats.TradeWarning(id)), line, "the same words on the card")
	local words = strip()
	ok(words:find(line, 1, true), "drawn: " .. words)
	ok(not words:find("Type 50s", 1, true), "no fee line under it: " .. words)
	eq(b.W.Eats.TradeWarning("another"), nil, "only for the order it is about")
	w:tradeCancel(b)
	w:advance(1)
	eq(b.W.Eats.TradeWarning(id), nil, "gone with the window")
	ok(strip():find("Type 50s", 1, true), "the fee line is back")
	-- the Mage's own trade afterwards is the delivery, as ever
	E.trade(w, m, b)
	eq(#toasts > 1 and toasts[2]:find("Don't pay", 1, true) or nil, nil, "no such word at the Mage's trade")
	eq(b.W.Eats.Order(id).state, "delivered", "delivered")
	T.clean(w)
end)

test("296 other trade: the Mage's trade shows the fee line and no warning", function()
	local w, m, b, id, toasts, strip = start()
	w:openTrade(m, b)
	w:advance(0.5)
	eq(b.W.Eats.TradeWarning(id), nil, "no warning")
	eq(#toasts, 0, "no toast")
	ok(strip():find("Type 50s", 1, true), "the fee line stays")
	T.clean(w)
end)

test("296 other trade: no word when the game does not say who it is", function()
	local w, _, b, id, toasts = start()
	local real = b.env.UnitName
	b.env.UnitName = function(u, ...) if type(u) == "string" and u:lower() == "npc" then return nil end return real(u, ...) end
	trade(w, b, OTHER)
	eq(b.W.Eats.TradeWarning(id), nil, "no warning")
	eq(#toasts, 0, "no toast")
	T.clean(w)
end)

test("296 other trade: no word for the driver of the buyer's ride, their crew or a rider they drive", function()
	local w, _, b, id, toasts = start()
	local W = b.W
	local key = W.Key(OTHER)
	w:addBot(OTHER, { spot = "Orgrimmar" })
	local function quiet(why)
		trade(w, b, OTHER)
		eq(W.Eats.TradeWarning(id), nil, why .. ": no warning")
		for _, t in ipairs(toasts) do ok(not t:find("pay " .. T.ANA, 1, true), why .. ": " .. t) end
		w:tradeCancel(b)
		w:advance(1)
	end
	W.ride = { id = "rideXb", driver = OTHER, driverKey = key, dest = "Undercity", price = 5000, state = "done", paid = 5000 }
	quiet("the ride's driver")
	W.ride = nil
	W.Drive.customers[key] = { key = key, name = OTHER, state = "arrived" }
	quiet("a rider")
	W.Drive.customers[key] = nil
	W.Drive.char().crew[1] = { name = OTHER, role = "helper", app = true }
	quiet("a crew member")
	W.Drive.char().crew[1] = nil
	trade(w, b, OTHER)
	ok(W.Eats.TradeWarning(id), "control: anybody else is warned about")
	T.clean(w)
end)

test("296 other trade: while a ride is under way only the ride's own warning is a toast", function()
	local w, _, b, id, toasts = start()
	local W = b.W
	W.ride = { id = "rideXc", driver = T.CAL, addr = T.CAL, driverKey = W.Key(T.CAL), dest = "Undercity", price = 5000, state = "arrived",
		at = W.Now(), changed = W.Now(), acceptedAt = W.Now() }
	trade(w, b, OTHER)
	ok(W.Eats.TradeWarning(id), "the card names the Mage")
	for _, t in ipairs(toasts) do ok(not t:find("pay " .. T.ANA, 1, true), "no second payee in a toast: " .. t) end
	T.clean(w)
end)
