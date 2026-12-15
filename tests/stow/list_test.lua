-- The Passenger list (Stow.List): the first pickup, the count, the best time, the clean star, one pickup per spot and day
-- per character, the surprise only after its first, old days forgotten.
-- lua tests/run.lua "stow list"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local DAY = 20820

local function load(saved)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = saved })
	T.settle(w)
	return w, c, c.W.Stow
end

test("stow list: the first pickup, the count, the best time and the clean star", function()
	local w, c, S = load()
	eq(c.W.db.stow, nil, "nothing saved before a pickup")
	eq((S.Count()), 0, "empty")
	local spot = { id = "c1", creature = "s1", place = "Tanaris" }
	local e, new = S.PickUp(spot, DAY, { seconds = 9.5, clean = false })
	eq(new, true, "a new passenger")
	eq(e.n, 1) eq(e.where, "Tanaris") eq(e.best, 9.5) eq(e.clean, nil)
	ok(e.first and e.first > 0, "when")
	eq(S.PickUp(spot, DAY, { seconds = 2 }), nil, "one pickup per spot and day")
	eq(S.PickUp(spot, DAY + 1, { seconds = 12, clean = true }).n, 2, "tomorrow again")
	e = S.Entry("s1")
	eq(e.best, 9.5, "a slower time does not count")
	eq(e.clean, true, "a clean one, once ever")
	S.PickUp({ id = "c2", creature = "s1", place = "Feralas" }, DAY, { seconds = 4 })
	eq(S.Entry("s1").best, 4, "a faster time")
	eq(S.Entry("s1").clean, true, "the star stays")
	eq(S.Entry("s1").where, "Tanaris", "the first place")
	local n, of = S.Count()
	eq(n, 1) eq(of, 8)
	S.PickUp({ id = "c3", creature = "s2", place = "Azshara" }, DAY)
	eq((S.Count()), 2)
	eq(S.PickUp({ id = "c4", creature = "nobody" }, DAY), nil, "no such creature")
	eq(S.PickUp(nil, DAY), nil, "no spot")
	T.clean(w)
end)

test("stow list: the marks are the character's, the list is the account's", function()
	local w, c, S = load()
	local spot = { id = "r", creature = "s8", place = "Everlook" }
	S.PickUp(spot, DAY, {})
	eq(S.Got(DAY, "r"), true)
	ok(c.W.Char().stow.got[DAY .. ":r"], "saved on the character")
	ok(c.W.db.stow.list.s8, "saved on the account")
	c.W.myKey = "someone else"
	eq(S.Got(DAY, "r"), false, "another character has not picked it up")
	eq(S.Entry("s8").n, 1, "but sees the passenger")
	T.clean(w)
end)

test("stow list: the surprise shows only after its first one, and only while open", function()
	local w, _, S = load()
	local t = S.Spots(DAY, "H")
	local x
	for _, s in ipairs(t.slots) do if s.surprise then x = s end end
	ok(x, "there is a surprise")
	local noon = DAY * 86400 + 43200
	local function shown()
		for _, s in ipairs(S.Visible(t, noon)) do if s.surprise then return true end end
		return false
	end
	eq(shown(), false, "hidden")
	for _, s in ipairs(t.slots) do
		if s.id == x.after then eq(s.place, x.place, "at the same place") S.PickUp(s, DAY, {}) end
	end
	eq(shown(), true, "there is another one")
	eq(#S.Visible(t, DAY * 86400 + 5 * 86400), 0, "nothing of another day is open")
	T.clean(w)
end)

test("stow list: days older than yesterday are forgotten at login", function()
	local w, c, S = load()
	local today = S.Day(S.Now())
	local spot = { id = "c1", creature = "s1", place = "Tanaris" }
	S.PickUp(spot, today - 2, {})
	S.PickUp(spot, today - 1, {})
	S.PickUp(spot, today, {})
	S.Prune(today)
	eq(S.Got(today - 2, "c1"), false, "gone")
	eq(S.Got(today - 1, "c1"), true, "yesterday stays")
	eq(S.Got(today, "c1"), true, "today stays")
	eq(S.Entry("s1").n, 3, "the list is untouched")
	S.PickUp(spot, today - 9, {})
	c:fire("PLAYER_LOGIN")
	w:advance(5)
	eq(S.Got(today - 9, "c1"), false, "forgotten at login")
	T.clean(w)
end)
