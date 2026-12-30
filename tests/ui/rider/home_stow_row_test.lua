-- The Ride page while a Stowaway is where the rider stands (2.7.0): a capital now often has one, so the row that says so
-- must not push the controls of the driver list away. A page that fits keeps fitting, the list stays where it was when
-- the page is nearly full, and a long list still gets the whole row above it.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- a rider in Orgrimmar with n open drivers on Ride; here: a Stowaway of today is where the rider stands (a capital's
-- spot), else the day's one spot is in Feralas
local function home(n, here, tall)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768, saved = { Wuber = { coach = false } } })
	w:advance(15)
	local W = r.W
	if tall then W.db.winHeight = "tall" if W.UI.ApplyHeight then W.UI.ApplyHeight() end end
	local S = W.Stow
	-- stub: today's timetable is one spot, in the rider's capital (here) or in Feralas (not here), so the row does not depend on the clock
	S.Spots = function(day, side)
		return { day = day, side = side, slots = { { id = "c1", creature = "s2", rarity = "common", place = here and "Orgrimmar" or "Feralas",
			kind = here and "city" or "zone", from = day * 86400, to = (day + 1) * 86400 } } }
	end
	-- stub: the rider stands at that spot (the real answer reads where the player is; the fake player has no zone to compare)
	if here then S.Here = function() return { here = true, bars = 5 } end end
	W.drivers = W.drivers or {}
	for i = 1, n do
		local nm = "Driver" .. string.char(64 + i) .. " Test"
		local k = nm:lower()
		W.drivers[k] = { name = nm, key = k, dest = "Undercity", price = 5000 + i, state = "open", team = 3,
			service = nm .. "'s Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	end
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("home")
	w:advance(3)
	W.UI.Refresh(true)
	w:advance(3)
	return w, r, W, W.UI.state.screens.home
end

local function has(r, text)
	for _, t in ipairs(r:visibleTexts()) do if t:find(text, 1, true) then return true end end
	return false
end

-- the top edge of the first driver's row on the page (y grows upward in the fake game)
local function firstCardTop(W)
	local best
	for _, c in pairs(W.UI.state.cards) do
		local rc = H.rect(c)
		local top = rc.b + rc.h
		if not best or top > best then best = top end
	end
	return best
end

test("stow row: one driver in the usual window: the row that alone would start the scroll stays away", function()
	local w, r, W, s = home(1, true)
	ok(s.content:GetHeight() <= s.clip:GetHeight() + 1, "the page fits: " .. s.content:GetHeight() .. " in " .. s.clip:GetHeight())
	ok(not s.clip.edgeFade:BarShown(), "no scroll bar")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("stow row: one driver in a tall window: the whole row stands above the driver and a click opens Explore", function()
	local w, r, W, s = home(1, true, true)
	ok(has(r, "STOWAWAYS") and has(r, "A Stowaway is here!"), "the row is on the page (" .. T.list(r:visibleTexts()):sub(1, 300) .. ")")
	ok(s.content:GetHeight() <= s.clip:GetHeight() + 1, "the page fits: " .. s.content:GetHeight() .. " in " .. s.clip:GetHeight())
	r:clickText("A Stowaway is here!")
	w:advance(1)
	eq(W.UI.state.screen, "flightmap", "the row opens Explore")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

-- what FM.Settle makes of a page: the room the row takes above the drivers is asked again after it
test("stow row: the room counted after a layout: whole, one line, or held to the end", function()
	local w, r, W, s = home(1, true)
	local FM, content = W.UI.FlightMap, r.env.CreateFrame("Frame", nil, r.env.UIParent)
	local function room() return FM.HomeSlot(content, 0, 0, "top", false) end
	FM.Settle(1000, 232) -- (a page far longer than its view: the whole row)
	local whole = room()
	ok(whole > 40, "the whole row takes " .. whole)
	local function settle(base, view) FM.Settle(base + room(), view) return room() end
	eq(settle(100, 232), whole, "it fits whole: the same")
	local one = settle(190, 232)
	ok(one > 0 and one < whole, "a page that fits only with one line: " .. one .. " (whole " .. whole .. ")")
	eq(settle(215, 232), 0, "a page that fits and would start to scroll: held to the end (nothing above the drivers)")
	eq(settle(250, 232), 0, "a page that scrolls by less than the row: held to the end")
	eq(settle(500, 232), whole, "a page that scrolls by far more: the whole row")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("stow row: a nearly full page keeps its list where it was: the row goes to the end of the page", function()
	-- (3.0.0) with up to four drivers there is room for the row over them and each of them is still in sight; with more it stands under
	-- them, so it never pushes a full list
	for _, n in ipairs({ 2, 4, 5, 9 }) do
		local w0, r0, W0 = home(n, false)
		W0.db.stowOff = true
		W0.Fire("STOW", "off")
		W0.UI.Refresh(true)
		w0:advance(2)
		local before = firstCardTop(W0)
		T.clean(w0)
		local w, r, W, s = home(n, true)
		if n > 4 then eq(firstCardTop(W), before, n .. " drivers: the first driver's row did not move for the Stowaway")
		else
			ok(firstCardTop(W) <= before, n .. " drivers: the row is over them")
			local view, seen = H.rect(s.clip), 0
			for _, c in pairs(W.UI.state.cards) do
				local rc = H.rect(c)
				if H.visible(c) then seen = seen + 1 ok(rc.b >= view.b and rc.b + rc.h <= view.b + view.h, n .. " drivers: each of them is still wholly in sight") end
			end
			eq(seen, n, n .. " drivers: all of them")
			ok(not s.clip.edgeFade:BarShown(), n .. " drivers: and nothing has to be scrolled")
		end
		eq(#w.errors, 0, table.concat(w.errors, "; "))
		T.clean(w)
	end
end)

test("stow row: a long list gets the whole row above the drivers", function()
	local w, r, W, s = home(9, true)
	ok(has(r, "STOWAWAYS"), "the label is there (" .. T.list(r:visibleTexts()):sub(1, 200) .. ")")
	ok(has(r, "A Stowaway is here!"), "and the line")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)
