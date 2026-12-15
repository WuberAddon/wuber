-- "Find a summon" on a Stowaway that hides anywhere in a ZONE: it does what "/wuber <zone>" does ("Where to?" with the
-- zone in the search box, no place page: a wish for a zone is refused and its page would say "Summon to <zone>").
-- A town or a dungeon spot still opens that place's own page.
-- lua tests/run.lua "stow zone find"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local L = dofile(T.dir .. "/ui/stow/lib.lua")(T)

local function shelf(spot)
	local w, c, S = L.load()
	L.spots(S, { spot })
	S.OpenShelf()
	w:advance(1.5)
	return w, c, S
end

local function state(c)
	c.W.UI.RefreshNow()
	return c.W.UI.state
end

test("stow zone find: a zone spot sends the player to Where to? with the zone, as /wuber does", function()
	for _, name in ipairs({ "Stranglethorn Vale", "Ashenvale" }) do
		local w, c, S = shelf({ id = "c1", place = name, kind = "zone" })
		local sent = c.W.net.sent
		c:clickText("Find a summon")
		w:advance(1)
		local ui = state(c)
		eq(ui.screen, "home", name .. ": Where to?, not a place page")
		eq(ui.screens.home.search.edit:GetText(), name, name .. ": the zone is in the box")
		-- the very same state the slash command leaves
		local w2 = T.newWorld()
		local r = T.rider(w2, T.TESTCHAR)
		T.settle(w2)
		r:slash("/wuber " .. name)
		if r.W.UI.state.splashing then r.W.UI.EndSplash() end
		w2:advance(0.5)
		r.W.UI.RefreshNow()
		eq(ui.screen, r.W.UI.state.screen, name .. ": the same screen as /wuber")
		eq(ui.screens.home.search.edit:GetText(), r.W.UI.state.screens.home.search.edit:GetText(), name .. ": the same words")
		eq(c.W.Booking.State().active and true or false, false, name .. ": nothing booked")
		ok(c.W.net.sent - sent <= 0, name .. ": nothing sent")
		eq(S.errors, 0, name .. ": no error")
		T.clean(w)
		T.clean(w2)
	end
end)

test("stow zone find: a town spot still opens the town's own page", function()
	local w, c, S = shelf({ id = "c1", place = "Booty Bay", kind = "town" })
	c:clickText("Find a summon")
	w:advance(1)
	local ui = state(c)
	eq(ui.screen, "confirm", "the place page")
	eq(ui.placeName, "Booty Bay", "of the town")
	eq(S.errors, 0, "no error")
	T.clean(w)
end)
