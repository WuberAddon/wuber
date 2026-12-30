-- Regulars (3.0.0): one rule for the player's own windows. Set in any window marked "My own window" in both, it counts in all of
-- them; the last change wins; a friend's window never changes it. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, MIA = T.ANITA, "Mia"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- ANITA leads a crew with MIA's window; marks: which of the two marked the other
local function crew(leaderMarks, miaMarks, leaderChar)
	local w = T.newWorld()
	local ch = { crew = { { name = MIA, role = "helper", app = true } }, captain = "", wizard = true }
	for k, v in pairs(leaderChar or {}) do ch[k] = v end
	local a = T.driver(w, ANITA, { spot = "Ratchet", saved = { Wuber = { chars = { [key(ANITA)] = ch } } } })
	local b = T.driver(w, MIA, { spot = "Ratchet", class = "PRIEST", saved = { Wuber = { chars = {
		[key(MIA)] = { crew = {}, captain = ANITA, wizard = true } } } } })
	T.settle(w)
	w:group({ ANITA, MIA })
	w:advance(10)
	if leaderMarks then a.W.Drive.SetBookOwn(key(MIA), true) end
	if miaMarks then b.W.Drive.SetBookOwn(key(ANITA), true) end
	w:advance(10)
	return w, a, b
end

local function rule(c)
	local r = c.W.Drive.char().regulars or {}
	return (r.after or 0) .. "/" .. (r.off or 0)
end

test("regulars share 1: set in the window that follows, it counts for the leader's riders", function()
	local w, a, b = crew(true, true)
	a.W.Drive.char().price = 5 * 10000
	local l = a.W.Drive.Log()
	for i = 1, 3 do l.rides[i] = table.concat({ a.env.time() - i * 86400, 50000, "Dan Miller", "Ratchet", "t", 50000 }, ",") end
	b.W.Drive.SetRegularsPart("after", 3)
	b.W.Drive.SetRegularsPart("off", 10)
	w:advance(5)
	eq(rule(a), "3/10")
	eq(a.W.Drive.RegularPrice("Dan Miller", "Ratchet"), 45000)
	a.W.Drive.SetRegularsPart("off", 20)
	w:advance(5)
	eq(rule(b), "3/20", "the last change wins, whichever window")
	b.W.Drive.SetRegularsPart("off", 20)
	eq(b.W.Drive.char().regularsAt, a.W.Drive.char().regularsAt, "the same number again is no change")
	b.W.Drive.SetRegularsPart("after", nil)
	b.W.Drive.SetRegularsPart("off", nil)
	w:advance(5)
	eq(rule(a), "0/0", "and off is off in both")
	T.clean(w)
end)

test("regulars share 2: a friend's window never changes the leader's prices", function()
	for _, marks in ipairs({ { false, true }, { false, false }, { true, false } }) do
		local w, a, b = crew(marks[1], marks[2])
		a.W.Drive.SetRegulars(5, 5)
		w:advance(5)
		b.W.Drive.SetRegulars(1, 50)
		w:advance(330)
		eq(rule(a), "5/5", "marks " .. tostring(marks[1]) .. " " .. tostring(marks[2]))
		eq(rule(b), "1/50", "nor the other way")
		T.clean(w)
	end
end)

test("regulars share 3: a rule from an older Wuber reaches the other window; two such rules stay until one is changed", function()
	local w, a, b = crew(true, true, { regulars = { after = 3, off = 10 } })
	eq(rule(b), "3/10")
	T.clean(w)
	w, a, b = crew(true, false, { regulars = { after = 3, off = 10 } })
	b.W.Drive.char().regulars = { after = 7, off = 7 }
	b.W.Drive.SetBookOwn(key(ANITA), true)
	w:advance(20)
	eq(rule(a) .. " " .. rule(b), "3/10 7/7")
	b.W.Drive.SetRegularsPart("after", 8)
	w:advance(5)
	eq(rule(a), "8/7")
	T.clean(w)
end)

test("regulars share 4: numbers from the wire are kept within limits, broken ones and a far future are left alone", function()
	local w, a = crew(true, true)
	local DR, t = a.W.Drive, a.env.time()
	local function says(...) DR.BookHeard("BKG", key(MIA), MIA, { "BKG", "1", ... }) end
	says(tostring(t), "500", "90")
	eq(rule(a), "99/50")
	says(tostring(t + 999999), "1", "1")
	says("x", "1", "1")
	says(tostring(t + 5), "nan", "1")
	says(tostring(t + 5), "-1", "1")
	says(tostring(t - 5), "2", "2")
	says()
	eq(rule(a), "99/50")
	T.clean(w)
end)

test("regulars share 5: nothing is whispered while no rule was ever set", function()
	local w, a = crew(true, true)
	local n = 0
	local whisper = a.W.Drive.Whisper
	a.W.Drive.Whisper = function(to, kind, ...) if kind == "BKG" then n = n + 1 end return whisper(to, kind, ...) end
	w:advance(320)
	eq(n, 0)
	a.W.Drive.SetRegulars(3, 10)
	w:advance(60)
	eq(n, 1, "one message for one change")
	T.clean(w)
end)
