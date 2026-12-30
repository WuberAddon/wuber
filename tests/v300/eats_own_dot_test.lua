-- The map of an order: your own dot goes with you while the other one stands still.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

local function orgrimmar(x, y) return { mapID = 1454, x = x, y = y, zone = "Orgrimmar", sub = "" } end

test("v300 eats own dot: the map is drawn again at each step of the player, and rests when nobody moves", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { spot = orgrimmar(0.2, 0.8) })
	local b = T.rider(w, BUYER, { class = "WARRIOR", spot = "Orgrimmar" })
	T.settle(w)
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	m.W.Eats.AcceptOrder(id)
	w:advance(35)
	ok(m.W.Eats.PinView(id).state == "shown", "control: the Mage knows where the buyer stands")
	local n = 0
	m.W.Listen("EATS", function(what, which) if what == "track" and which == id then n = n + 1 end end)
	for i = 1, 5 do
		w:move(MAGE, orgrimmar(0.2, 0.8 - 0.01 * i))
		w:advance(1)
	end
	ok(n >= 4, "drawn with the steps, not once in half a minute: " .. n)
	n = 0
	w:advance(10)
	ok(n <= 1, "standing still draws nothing: " .. n)
	T.clean(w)
end)
