-- Mutation run guards for Regulars (Wuber/Drive/Book.lua DR.Regulars, DR.SetRegulars, DR.SetRegularsPart,
-- DR.RegularPrice): who counts as a regular, how the rule is saved, its limits, the price the rider sees, and old
-- saved data with no rule. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local GOLD = 10000

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function openDriver()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	DR.char().price = GOLD
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, a, DR, (a.player and a.player.faction) or "Horde"
end

local function history(a, DR, name, n)
	local t0 = a.env.time()
	local l = DR.Log()
	for i = 1, n do
		l.rides[#l.rides + 1] = table.concat({ t0 - i * 86400, GOLD, name, "Undercity", "t", GOLD }, ",")
	end
end

-- guards Wuber/Drive/Book.lua:748 (old saved data: no rule, or a rule that is not a table, is off)
-- guards Wuber/Drive/Book.lua:789 (rule off: no regular price)
test("mutation b19 regulars old saved data with no rule or a broken rule stays off", function()
	local w, a, DR = openDriver()
	history(a, DR, "Pat Rider", 9)
	DR.char().regulars = nil
	eq(DR.Regulars(), nil, "no rule saved")
	eq(DR.RegularPrice("Pat Rider", "Undercity"), nil, "no regular price")
	DR.char().regulars = "3,10"
	eq(DR.Regulars(), nil, "a string is not a rule")
	eq(DR.RegularPrice("Pat Rider", "Undercity"), nil, "still no regular price")
	DR.char().regulars = 5
	eq(DR.Regulars(), nil, "a number is not a rule")
	T.clean(w)
end)

-- guards Wuber/Drive/Book.lua:749 (saved numbers as text are read)
-- guards Wuber/Drive/Book.lua:750 (each number under 1 switches the rule off)
-- guards Wuber/Drive/Book.lua:751 (saved percent above 50 is read as 50; fractions are floored)
test("mutation b19 regulars saved rule lines are read within limits", function()
	local w, a, DR = openDriver()
	DR.char().regulars = { after = "3", off = "10" }
	local r = DR.Regulars()
	eq(r and r.after, 3, "rides needed read from text")
	eq(r and r.off, 10, "percent read from text")
	DR.char().regulars = { after = 0, off = 10 }
	eq(DR.Regulars(), nil, "zero rides needed: off")
	DR.char().regulars = { after = 3, off = 0 }
	eq(DR.Regulars(), nil, "zero percent: off")
	DR.char().regulars = { after = 1, off = 1 }
	eq(DR.Regulars() and DR.Regulars().off, 1, "one ride and one percent: on")
	DR.char().regulars = { after = 2.7, off = 80.5 }
	r = DR.Regulars()
	eq(r and r.after, 2, "rides needed floored")
	eq(r and r.off, 50, "never more than half off")
	DR.char().regulars = { after = 3 }
	eq(DR.Regulars(), nil, "half a rule: off")
	T.clean(w)
end)

-- guards Wuber/Drive/Book.lua:759 (each number under 1 clears the saved rule)
-- guards Wuber/Drive/Book.lua:762 (exact saved line; rides needed at most 99, percent at most 50, floored)
test("mutation b19 regulars SetRegulars saves exactly the two limited numbers", function()
	local w, a, DR = openDriver()
	DR.SetRegulars(500, 7.9)
	local s = DR.char().regulars
	eq(s and s.after, 99, "rides needed never above 99")
	eq(s and s.off, 7, "percent floored")
	local n = 0
	for _ in pairs(s or {}) do n = n + 1 end
	eq(n, 2, "only the two numbers are saved")
	DR.SetRegulars(4.5, 60)
	eq(DR.char().regulars and DR.char().regulars.after, 4, "rides needed floored")
	eq(DR.char().regulars and DR.char().regulars.off, 50, "percent saved at 50")
	DR.SetRegulars(3, 0)
	eq(DR.char().regulars, nil, "zero percent clears")
	DR.SetRegulars(1, 1)
	eq(DR.char().regulars and DR.char().regulars.after, 1, "one is enough")
	T.clean(w)
end)

-- guards Wuber/Drive/Book.lua:772 (only "after" and "off" are numbers of the rule)
-- guards Wuber/Drive/Book.lua:775 (under 1 clears that number)
-- guards Wuber/Drive/Book.lua:778 (each number has its own limit)
-- guards Wuber/Drive/Book.lua:780 (one number alone is kept; none leaves nothing saved)
test("mutation b19 regulars SetRegularsPart keeps half a rule, limits each number, ignores other names", function()
	local w, a, DR = openDriver()
	eq(DR.SetRegularsPart("price", 3), nil, "unknown part")
	eq(DR.char().regulars, nil, "nothing saved for an unknown part")
	DR.SetRegularsPart("after", 3)
	DR.SetRegularsPart("price", 4)
	eq(DR.char().regulars and DR.char().regulars.price, nil, "an unknown part is never saved next to the rule")
	DR.SetRegularsPart("after", nil)
	eq(DR.SetRegularsPart("off", 70), nil, "percent alone: off")
	eq(DR.char().regulars and DR.char().regulars.off, 50, "percent alone kept at its limit")
	eq(DR.SetRegularsPart("after", 70).after, 70, "rides needed 70 is under its own limit")
	eq(DR.SetRegularsPart("after", 0.5), nil, "under one clears it")
	eq(DR.char().regulars and DR.char().regulars.after, nil, "rides needed gone")
	eq(DR.char().regulars and DR.char().regulars.off, 50, "percent still kept")
	DR.SetRegularsPart("off", nil)
	eq(DR.char().regulars, nil, "both gone: nothing saved")
	T.clean(w)
end)

-- guards Wuber/Drive/Book.lua:764 and 781 (a changed rule tells the screens)
test("mutation b19 regulars changing the rule calls DR.Changed", function()
	local w, a, DR = openDriver()
	local n, orig = 0, DR.Changed
	DR.Changed = function(...) n = n + 1; if orig then return orig(...) end end
	DR.SetRegulars(3, 10)
	eq(n, 1, "SetRegulars tells the screens")
	DR.SetRegularsPart("off", 20)
	eq(n, 2, "SetRegularsPart tells the screens")
	DR.Changed = orig
	T.clean(w)
end)

-- guards Wuber/Drive/Book.lua:790 (exactly the rides needed makes a regular; one fewer does not)
-- guards Wuber/Drive/Book.lua:792 (percent off the driver's price, floored, never under the lowest fare)
-- guards Wuber/Drive/Book.lua:793 (no price at or above the driver's own)
test("mutation b19 regulars who is a regular and the price they get", function()
	local w, a, DR = openDriver()
	DR.SetRegulars(5, 25)
	history(a, DR, "Pat Rider", 5)
	history(a, DR, "Nia Close", 4)
	eq(DR.RegularPrice("Pat Rider", "Undercity"), 7500, "five rides: a quarter off 1g")
	eq(DR.RegularPrice("Nia Close", "Undercity"), nil, "four rides: not yet")
	eq(DR.RegularPrice("Pat Rider"), 7500, "no place: the driver's price")
	DR.char().price = 10001
	eq(DR.RegularPrice("Pat Rider", "Undercity"), 7500, "floored to copper")
	-- (3.0.0) a driver's own price starts at 1g; a regular's may still go down to 50s, the lowest fare that is heard
	DR.char().price = 6000
	eq(DR.RegularPrice("Pat Rider", "Undercity"), 7500, "a price under 1g is 1g")
	DR.SetRegulars(5, 50)
	eq(DR.RegularPrice("Pat Rider", "Undercity"), 5000, "half off 1g")
	DR.char().regulars.off = 50
	DR.char().captain, DR.char().price = "Bea Jones", 6000 -- (a captain with an older Wuber asks 60s)
	eq(DR.RegularPrice("Pat Rider", "Undercity"), 5000, "never under the lowest fare that is heard")
	DR.char().price = 5001
	eq(DR.RegularPrice("Pat Rider", "Undercity"), 5000, "one copper under the driver's own")
	DR.char().price = 5000
	eq(DR.RegularPrice("Pat Rider", "Undercity"), nil, "at the lowest fare: nothing to give")
	DR.char().captain = ""
	T.clean(w)
end)

-- guards Wuber/Drive/Book.lua:790 and 792 (what the player sees: the regular price in the price whisper)
test("mutation b19 regulars the rider sees the regular price; a newcomer sees the normal one", function()
	local w, a, DR, f = openDriver()
	DR.SetRegulars(2, 20)
	history(a, DR, "Pat Rider", 2)
	for _, name in ipairs({ "Pat Rider", "Sam Stranger" }) do
		w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = f })
		w:chatFrom(name, "wtb summon to uc", "CHANNEL", "Trade", f)
		w:advance(0.5)
	end
	local c = DR.customers[key("Pat Rider")]
	eq(c and c.price, 8000, "regular fare")
	local text = c and DR.Text("price", c) or ""
	ok(text:find("80s", 1, true) ~= nil, "the price whisper names 80s: " .. text)
	local o = DR.customers[key("Sam Stranger")]
	eq(o and o.price, GOLD, "newcomer pays 1g")
	T.clean(w)
end)
