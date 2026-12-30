-- (2.6.0 look) "Your usual" on Home stands out from the list, and hovering does not take that away. Until 3.0.0 it was a card with an
-- accent edge and a small pin before its caption; now it is the page's one gold button, at the foot (the pin went with the card).
-- What is asked is the same: it stands out (gold, nothing of the violet slab that once shone through), its words are whole and say the
-- place and the price, and with the mouse over it and after it is still the gold button.
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function drv(env, name, dest, price)
	return { name = name, key = name:lower(), short = name, dest = dest, price = price, state = "open", team = 3,
		service = name .. "'s Rides", heard = env.GetTime(), queue = 0 }
end

-- a rider with Home open, two drivers listed and Mia's ride to Thunder Bluff as the usual
local function homeWithUsual(glass)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	if not glass then c.W.Theme.PICTURES = nil end -- the 2.9 handset (a /reload straight after the update); the glass: tests/v3_shell/cards_test.lua
	local UI = c.W.UI
	local list = { drv(c.env, "Mia", "Thunder Bluff", 12000), drv(c.env, "Zed", "Undercity", 7500) }
	UI.Drivers = function() return list end
	UI.Driver = function(key)
		for _, d in ipairs(list) do if d.key == key then return d end end
	end
	c.W.Usual = function() return { dest = "Thunder Bluff", driverKey = "mia", count = 3 } end
	c.W.AlreadyAt = function() return nil end
	UI.Toggle(true)
	w:advance(3)
	UI.Refresh(true)
	w:advance(2)
	return w, c, UI.state.screens.home
end

for _, glass in ipairs({ false, true }) do
local look = glass and ": the glass" or ": the older pictures"
test("usual edge 1: Your usual is the one gold button, under the list" .. look, function()
	local w, c, home = homeWithUsual(glass)
	local b = home.main
	ok(H.visible(b), "the button shows")
	eq(home.data.main.mode, "usual", "and it is the usual ride")
	eq(b.style, "primary", "it is the gold one")
	ok(b:GetTop() <= home.clip:GetBottom() + 0.5, "it stands under the list, which never covers it")
	for id, part in pairs(home.parts) do
		if H.visible(part) then ok(part.style ~= "primary", "no second gold button: " .. id) end
	end
	T.clean(w)
end)

test("usual edge 2: its words are whole, inside the button, and say the place and the price" .. look, function()
	local w, c, home = homeWithUsual(glass)
	local b = home.main
	local U, K = H.rect(b), H.rect(b.label)
	ok(K.l >= U.l and K.l + K.w <= U.l + U.w and K.b >= U.b - 0.5 and K.b + K.h <= U.b + U.h + 0.5, "inside the button")
	eq(H.truncation(b.label), nil, "the words are whole")
	local words = b.label:GetText()
	ok(words:find("Thunder Bluff", 1, true) and words:find("1g 20s", 1, true), "the place and the price: " .. tostring(words))
	T.clean(w)
end)
end

test("usual edge 3: it stays the gold button while the mouse is over it and after it leaves", function()
	local w, c, home = homeWithUsual(true)
	local b = home.main
	local rest = b.label:GetText()
	ok(c:hoverOn(b), "the mouse is over the button") -- (over its middle: the invisible button of its slot may lie there)
	eq(b.style, "primary", "hovered")
	eq(b.label:GetText(), rest, "with the same words")
	c:moveMouse(1, 1)
	w:advance(0.5)
	eq(b.style, "primary", "after leaving")
	ok(H.visible(b), "still there")
	T.clean(w)
end)
