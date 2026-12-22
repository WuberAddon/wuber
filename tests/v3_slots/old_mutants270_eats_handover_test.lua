-- Cases taken out of tests/mutants270/eats_handover_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

test("m270 eats.handover: ActiveOrder lookup, targetIsBuyer, inRange, put hide/show, openClick combat guard", function()
	local w = T.newWorld()
	local m = E.mage(w, T.ANA, { spot = "Orgrimmar" })
	local b = T.rider(w, T.BEA, { class = "WARRIOR", spot = "Orgrimmar" })
	T.settle(w)
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)

	local id = b.W.Eats.PlaceOrder(b.W.Key(T.ANA), { { item = "w", stacks = 1 } })
	w:advance(1)
	ok(id ~= nil, "order placed")
	m.W.Eats.AcceptOrder(id)
	w:advance(1)

	local holder = m.env.CreateFrame("Frame", nil, m.env.UIParent)
	holder:SetSize(320, 600)
	local con = m.W.Eats.Console(holder, 300)
	m.W.Eats.RefreshConsole()
	local ho = con.handover
	ok(ho and H.visible(ho), "handover holder shown for accepted order")

	-- L52 & L82: ActiveOrder drives handover by-hand text; empty text hides note
	local h = ho.wuberHandover
	ok(h and h.byHand and H.visible(h.byHand), "by-hand line shown")
	ok(E.text(h.byHand):find(T.BEA, 1, true) ~= nil, "by-hand line names buyer")
	ok(h.noteLine and not H.visible(h.noteLine), "empty note line is hidden")

	-- L70 & L77: targeting buyer in range enables Open trade button when TradeOpenable is true
	local oldOpenable = m.W.Eats.TradeOpenable
	m.W.Eats.TradeOpenable = function() return true end
	m.env.UnitName = function(u) if u == "target" then return T.BEA, nil end return nil end
	m.env.CheckInteractDistance = function(u, d) return u == "target" and d == 2 end
	m.W.Eats.RefreshConsole()
	ok(h.open and H.visible(h.open), "Open trade button shown when TradeOpenable")
	ok(not H.visible(h.close), "Get close first hidden when in range")

	-- Out of range shows Get close first
	m.env.CheckInteractDistance = function() return false end
	m.W.Eats.RefreshConsole()
	ok(H.visible(h.close), "Get close first shown when out of range")

	-- L118: Open trade click in combat sets combat note and does not call InitiateTrade
	local tradeCalls = 0
	m.env.InitiateTrade = function() tradeCalls = tradeCalls + 1 end
	m.env.CheckInteractDistance = function() return true end
	m.env.InCombatLockdown = function() return true end
	h.open:Click() -- direct-click: mutant guard invokes pill OnClick on standalone test holder
	eq(tradeCalls, 0, "InitiateTrade blocked in combat")
	ok(H.visible(h.noteLine), "combat note shown after combat click")
	m.env.InCombatLockdown = function() return false end

	-- Outside combat, clicking Open trade calls InitiateTrade
	h.open:Click() -- direct-click: mutant guard invokes pill OnClick on standalone test holder
	eq(tradeCalls, 1, "InitiateTrade called outside combat when targeting buyer")

	m.W.Eats.TradeOpenable = oldOpenable
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
