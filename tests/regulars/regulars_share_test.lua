-- The discount for regulars is gone (3.0.0), also between the windows of a crew: a rule saved by 2.9.x stays where it is, no window
-- tells another, no message sets one, and nobody's fare hangs on it. Loaded by tests/run.lua.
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

local function rides(c, name)
	local l = c.W.Drive.Log()
	for i = 1, 3 do l.rides[i] = table.concat({ c.env.time() - i * 86400, 50000, name, "Ratchet", "t", 50000 }, ",") end
end
-- the fare of a rider who comes into the group: the leader's window has it, and no window another one
local function fares(w, a, b)
	ok(a.W.Drive.SetOpen(true), "open")
	w:advance(3)
	w:addBot("Dan Miller", { spot = "Orgrimmar" })
	w:group({ ANITA, MIA, "Dan Miller" })
	w:advance(5)
	local mine, theirs = a.W.Drive.customers["dan miller"], b.W.Drive.customers["dan miller"]
	if theirs then eq(theirs.price, mine and mine.price, "the other window") end
	return mine and mine.price
end

test("regulars share 1: a rule saved in the window that follows never reaches the leader, and the fare is the leader's", function()
	local w, a, b = crew(true, true)
	a.W.Drive.char().price = 50000
	rides(a, "Dan Miller")
	rides(b, "Dan Miller")
	b.W.Drive.char().regulars, b.W.Drive.char().regularsAt = { after = 3, off = 10 }, b.env.time()
	w:advance(10)
	eq(rule(a), "0/0")
	eq(rule(b), "3/10", "kept as it was")
	eq(fares(w, a, b), 50000)
	T.clean(w)
end)

test("regulars share 2: whoever marked whom, and whatever both saved: one fare, the driver's", function()
	for _, marks in ipairs({ { false, true }, { false, false }, { true, false } }) do
		local w, a, b = crew(marks[1], marks[2])
		a.W.Drive.char().price = 50000
		rides(a, "Dan Miller")
		a.W.Drive.char().regulars = { after = 3, off = 5 }
		b.W.Drive.char().regulars = { after = 1, off = 50 }
		w:advance(330)
		eq(rule(a) .. " " .. rule(b), "3/5 1/50", "marks " .. tostring(marks[1]) .. " " .. tostring(marks[2]))
		eq(fares(w, a, b), 50000)
		T.clean(w)
	end
end)

test("regulars share 3: a rule in the saved data at login stays in that window", function()
	local w, a, b = crew(true, true, { regulars = { after = 3, off = 10 } })
	w:advance(20)
	eq(rule(a) .. " " .. rule(b), "3/10 0/0")
	T.clean(w)
end)

test("regulars share 4: a message with a rule sets nothing", function()
	local w, a = crew(true, true)
	local DR, t = a.W.Drive, a.env.time()
	for _, m in ipairs({ { tostring(t), "3", "10" }, { tostring(t + 5), "1", "50" }, {}, { "x", "1", "1" } }) do
		eq(DR.BookHeard("BKG", key(MIA), MIA, { "BKG", "1", unpack(m) }), false, "no kind of the book's")
	end
	eq(rule(a), "0/0")
	T.clean(w)
end)

test("regulars share 5: nothing is whispered about a saved rule", function()
	local w, a = crew(true, true, { regulars = { after = 3, off = 10 } })
	local n = 0
	local whisper = a.W.Drive.Whisper
	a.W.Drive.Whisper = function(to, kind, ...) if kind == "BKG" then n = n + 1 end return whisper(to, kind, ...) end
	w:advance(620)
	eq(n, 0)
	T.clean(w)
end)
