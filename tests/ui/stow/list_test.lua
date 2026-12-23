-- The Passenger list page (UI.Stow.List): eight shadows with their hint lines before anything is picked up; a picked
-- creature with its name, count, first place, best time, clean star and joke.
-- lua tests/run.lua "stow passenger"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local L = dofile(T.dir .. "/ui/stow/lib.lua")(T)

-- what the album says of each of its places, one after the other under the mouse: how many say this
local function count(c, text)
	local n = 0
	for _, cell in ipairs(c.W.UI.state.screens.stowList.cells) do
		local f = c:hoverOn(cell)
		while f and not f.wuberTip do f = f:GetParent() end
		if f == cell and f.wuberTip.title(f) == text then n = n + 1 end
	end
	return n
end

test("stow passenger list: empty: eight shadows, their hints, nobody on board", function()
	local w, c, S = L.load()
	L.spots(S, { { id = "c1", place = "The Barrens" }, { id = "c2", creature = "s2", place = "Tanaris" } })
	ok(S.OpenList(), "the page")
	w:advance(1.5)
	ok(L.sees(c, "Passenger list"), "title")
	ok(L.sees(c, "0 of 8 picked up"), "count")
	ok(L.sees(c, "Nobody on board yet."), "nobody")
	ok(L.sees(c, "2 are out today."), "out")
	ok(L.sees(c, "Not picked up yet"), "the one in the portal is missing")
	eq(count(c, "Not picked up yet"), 8, "eight missing")
	-- each place of the album shows its own hint, by a click
	for i, creature in ipairs(S.CREATURES) do
		L.click(c, c.W.UI.state.screens.stowList.cells[i])
		w:advance(0.2)
		ok(L.sees(c, S.Hint(creature.id)), "the hint of " .. creature.id)
	end
	L.click(c, c.W.UI.state.screens.stowList.cells[1])
	w:advance(0.2)
	ok(L.sees(c, "Likes thunderstorms. Out all day."), "a hint")
	ok(not L.sees(c, "Did someone order a spark?"), "no joke yet")
	ok(not L.sees(c, "Fell out of a summon"), "no bio yet")
	T.clean(w)
end)

test("stow passenger list: a picked up creature: name, count, where first, best time, star and joke", function()
	local w, c, S = L.load()
	local day = S.Day(S.Now())
	S.PickUp({ id = "c1", creature = "s1", place = "Ratchet" }, day, { seconds = 75, clean = true })
	S.PickUp({ id = "c2", creature = "s1", place = "Tanaris" }, day, { seconds = 90 })
	S.OpenList()
	w:advance(1.5)
	ok(L.sees(c, "1 of 8 picked up"), "count")
	ok(L.sees(c, "Fizzle"), "name")
	ok(L.sees(c, "Fell out of a summon in a thunderstorm and kept the spark."), "bio")
	ok(L.sees(c, "x2"), "times")
	ok(L.sees(c, "First picked up: Ratchet, "), "where first")
	ok(L.sees(c, "Best time: 1:15"), "best")
	ok(L.sees(c, "Clean pickup"), "star")
	ok(L.sees(c, "\"Did someone order a spark?\""), "joke")
	eq(count(c, "Not picked up yet"), 7, "seven missing")
	ok(not L.sees(c, "Nobody on board yet."), "somebody is")
	T.clean(w)
end)
