-- Cases taken out of tests/round8_c.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local Fit = dofile(T.dir .. "/lib/fit.lua")
local newWorld, clean = Fit.freshWorld, T.clean
local function texts(c) return list(c:visibleTexts(), " | ") end
local function has(c, pattern, plain) return #c:findText(pattern, false, plain) > 0 end

---------------------------------------------------------------------------
-- Two clients over the real wire: what the rider sees
---------------------------------------------------------------------------

local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local function online(c)
	if c.netOnly then ok(c.W.SetDriving(true) ~= false, "online") else ok(c.W.Driver.SetOnline(true) ~= false, "online") end
	c.world:advance(3)
end

-- Wuber on 2.3.0, the window folded and open
local function appRider(w, opts)
	local r = T.rider(w, TESTCHAR, opts or {})
	r.W.VERSION = "2.3.0"
	r.W.db.fold = { v = 1, pages = {}, narrow = true }
	return r
end

local function openApp(w, r)
	r.W.UI.Toggle(true)
	w:advance(3)
end

test("r8 c e2e: a bounty pinned on Home is served: the rider's toast names the driver and the chip goes", function()
	local w = newWorld()
	local d = T.driver(w, ANITA, { spot = "Gadgetzan" })
	local r = appRider(w)
	T.settle(w)
	local toasts = {}
	local realToast = r.W.UI.Toast
	r.W.UI.Toast = function(text, ...)
		toasts[#toasts + 1] = tostring(text)
		return realToast(text, ...)
	end
	openApp(w, r)
	r.W.UI.SetSearch("Gadgetzan")
	w:advance(1)
	ok(has(r, "Ask for a summon · Gadgetzan", true), "the empty state: " .. texts(r))
	r:button("1g 50s"):Click() -- direct-click: as the case did before
	w:advance(0.5)
	r:button("Ask for a summon · 1g 50s"):Click() -- direct-click: as the case did before
	w:advance(2)
	local mine = r.W.Bounty.Mine()
	ok(mine and mine.place == "Gadgetzan" and mine.copper == 15000, "pinned 1g 50s for Gadgetzan")
	eq(#d.W.Bounty.Demand(), 1, "Anita sees what Wuber wants")
	r.W.UI.SetSearch("")
	w:advance(1)
	ok(has(r, "You asked for Gadgetzan · " .. r.W.Money(mine.copper), true), "the bounty stands over the list: " .. texts(r))
	w:advance(60)
	online(d)
	w:advance(5)
	eq(r.W.Bounty.Mine(), nil, "the bounty is over")
	local said
	for _, t in ipairs(toasts) do
		if t:find("Anita now summons to Gadgetzan", 1, true) then said = true end
	end
	ok(said, "the toast: " .. table.concat(toasts, " / "))
	ok(not has(r, "You asked for", true), "its row is gone: " .. texts(r))
	clean(w)
end)
