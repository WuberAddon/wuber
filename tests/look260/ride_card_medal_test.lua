-- (2.6.0 look) The title medal on Ride driver cards: a driver with a verified rank shows their title medal (the 2.6.0
-- title art, FX.TitleEmblem; the rung's id from FX.TitleForRung, the founder's crest for a founder) right after the name
-- and before the Founder word. A driver with no rank shows no medal, and a click
-- at the card's centre (the topmost frame there, as the mouse would hit) still opens the booking.
-- Before this change the cards had no medal (tests 1 and 2 failed); test 3 guards the click.
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function drv(env, name, dest, price, extra)
	local d = { name = name, key = name:lower(), short = name, dest = dest, price = price, state = "open", team = 3,
		service = name .. "'s Rides", heard = env.GetTime(), queue = 0 }
	for k, v in pairs(extra or {}) do d[k] = v end
	return d
end

-- a rider with Home open: Mia has 12 verified summons, Zed none, Anita is a founder with 40, Kim (a short name: room
-- for the rank chip on the name's line) 5
local function world()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local UI = c.W.UI
	local env = c.env
	local list = {
		drv(env, "Mia", "Thunder Bluff", 12000, { rank = 12 }),
		drv(env, "Zed", "Undercity", 7500),
		drv(env, "Anita", "Gadgetzan", 9000, { rank = 40, creator = true }),
		drv(env, "Kim", "Ratchet", 500, { rank = 5, service = "Kim" }),
	}
	UI.Drivers = function() return list end
	UI.Driver = function(key)
		for _, d in ipairs(list) do if d.key == key then return d end end
	end
	c.W.Usual = function() return nil end
	c.W.AlreadyAt = function() return nil end
	c.W.db.coach = true -- (no first-open guide over the list)
	UI.Toggle(true)
	w:advance(3)
	UI.Refresh(true)
	w:advance(2)
	return w, c, UI.state.cards
end

local function overlaps(a, b)
	return a.l < b.l + b.w and b.l < a.l + a.w and a.b < b.b + b.h and b.b < a.b + a.h
end

-- the medal of a row sits after the drawn name, on the name's line, clear of the fare
local function medalPlaced(c, row, what)
	local m = row.medal
	ok(m ~= nil and H.visible(m), what .. ": the title medal shows")
	if not (m and H.visible(m)) then return end
	local px = H.rect(row).w / row:GetWidth()
	ok(math.abs(m:GetWidth() - 15) < 0.5 and math.abs(m:GetHeight() - 15) < 0.5, what .. ": about 15 px")
	local M, Ti = H.rect(m), H.rect(row.title)
	local textRight = Ti.l + row.title:GetStringWidth() * px
	ok(M.l >= textRight - 0.01, what .. ": right of the name's words (" .. M.l .. " vs " .. textRight .. ")")
	ok(M.b < Ti.b + Ti.h and Ti.b < M.b + M.h, what .. ": on the name's line")
	local nameRect = { l = Ti.l, b = Ti.b, w = row.title:GetStringWidth() * px, h = Ti.h }
	ok(not overlaps(M, nameRect), what .. ": does not overlap the name")
	local P = H.rect(row.price)
	ok(not overlaps(M, P), what .. ": does not overlap the price")
	local R = H.rect(row)
	ok(M.l >= R.l and M.l + M.w <= R.l + R.w and M.b >= R.b and M.b + M.h <= R.b + R.h, what .. ": inside the card")
end

test("ride medal 1: a ranked driver's card shows the title medal of their rung after the name", function()
	local w, c, cards = world()
	local W = c.W
	local row = cards.mia
	ok(row and H.visible(row), "Mia's card shows")
	local rung = W.RankOf(12)
	local want = W.FX.TitleForRung(rung)
	ok(want ~= nil, "setup: a title for rung " .. tostring(rung))
	eq(row.medal and row.medal.titleId, want, "the medal is the rung's title")
	medalPlaced(c, row, "Mia")
	local kim = cards.kim
	eq(kim.medal and kim.medal.titleId, W.FX.TitleForRung((W.RankOf(5))), "Kim's medal is her rung's title")
	medalPlaced(c, kim, "Kim")
	eq(row.title:GetText(), "Mia's Rides", "the name is whole")
	-- a founder: the founder's crest, before the Founder word
	local a = cards.anita
	eq(a.medal and a.medal.titleId, W.FX.TitleForRung(W.RankOf(40), true), "a founder's medal is the founder's crest")
	medalPlaced(c, a, "Anita")
	local chip = a.tag
	ok(chip and H.visible(chip), "the Founder word shows")
	if chip and a.medal then
		local M, F, Ti = H.rect(a.medal), H.rect(chip), H.rect(a.title)
		ok(not overlaps(M, F), "the crest is clear of the Founder word")
		if F.b < Ti.b + Ti.h and Ti.b < F.b + F.h then
			ok(M.l + M.w <= F.l + 0.01, "the crest is before the Founder word on the name's line")
		else
			ok(F.b + F.h <= M.b + 0.01, "the Founder word, with no room on the name's line, is under it")
		end
	end
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("ride medal 2: a driver with no verified rank shows no medal", function()
	local w, c, cards = world()
	local row = cards.zed
	ok(row and H.visible(row), "Zed's card shows")
	ok(not (row.medal and H.visible(row.medal)), "no medal")
	-- a ranked driver who loses the rank (an older beacon): the medal goes too
	local mia = cards.mia
	c.W.UI.Drivers()[1].rank = nil -- direct table edit of the stub list
	c.W.UI.Refresh(true)
	w:advance(1)
	ok(mia.medal ~= nil, "setup: Mia's row made a medal before")
	ok(not H.visible(mia.medal), "the medal hides with the rank")
	T.clean(w)
end)

test("ride medal 3: a click at a ranked card's centre, and one on the medal, still opens the booking", function()
	local w, c, cards = world()
	local UI = c.W.UI
	local row = cards.mia
	local shown = {}
	local real = UI.Show
	UI.Show = function(screen, key) shown[#shown + 1] = screen .. ":" .. tostring(key) end
	eq(c:topAt(row), row, "the card itself is on top at its centre")
	c:clickOn(row)
	eq(shown[1], "confirm:mia", "the click at the centre opens Mia's booking")
	if row.medal then
		eq(c:topAt(row.medal), row, "the medal takes no mouse: the card is on top there")
		c:clickOn(row.medal)
		eq(shown[2], "confirm:mia", "a click on the medal opens the booking too")
	end
	UI.Show = real
	T.clean(w)
end)
