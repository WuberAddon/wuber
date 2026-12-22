-- Cases taken out of tests/mutants270/eats_console_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

test("m270 eats.console: combat refusal, signup click, advert visibility, signup pill placement, line stacking", function()
	local w = T.newWorld()
	local m = E.mage(w, T.ANA, { spot = "Orgrimmar", spells = { 5504 } }) -- (2.8.2) knows Conjure Water: may start delivering
	T.settle(w)

	local holder = m.env.CreateFrame("Frame", nil, m.env.UIParent)
	holder:SetSize(320, 600)
	local con = m.W.Eats.Console(holder, 300)
	ok(con ~= nil, "Console created")

	-- L234: unsigned Mage sees signup pill; L181: advert hidden while unsigned
	ok(H.visible(con.signup), "unsigned Mage sees signup pill")
	ok(not H.visible(con.advert), "unsigned Mage does not see advert holder")

	-- L55: combat refusal returns true and blocks signup click
	m.env.InCombatLockdown = function() return true end
	con.signup:Click() -- direct-click: mutant guard invokes pill OnClick on standalone test holder
	eq(m.W.Eats.SignedUp(), false, "signup blocked in combat")
	eq(con.combat, true, "combat flag set on console")
	m.env.InCombatLockdown = function() return false end

	-- L60: signup click outside combat signs up and starts delivering
	con.signup:Click() -- direct-click: mutant guard invokes pill OnClick on standalone test holder
	eq(m.W.Eats.SignedUp(), true, "signup pill signs up Mage")
	eq(m.W.Eats.Delivering(), true, "signup pill starts delivering")
	ok(not H.visible(con.signup), "signed-up Mage hides signup pill")

	-- L141: console height grows from stacked elements
	ok((tonumber(con:GetHeight()) or 0) > 100, "console grows to hold stacked controls")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
