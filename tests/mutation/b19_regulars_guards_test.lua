-- The discount for regulars is gone (3.0.0). These were its guards: who counted, how the rule was saved, its limits, the price the
-- rider saw. Each now guards that the same saved data gives the driver's own price. Loaded by tests/run.lua with its helper table T.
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

-- the fare a rider who asks in chat gets, with this rule saved and this many rides behind them
local function fareOf(rule, rides, price, captain)
	local w, a, DR, f = openDriver()
	DR.char().price = price or GOLD
	DR.char().regulars = rule
	if captain then DR.char().captain = captain end
	history(a, DR, "Pat Rider", rides)
	w:addBot("Pat Rider", { spot = "Ratchet", acceptsInvites = false, faction = f })
	w:botWhisper("Pat Rider", a, "summon pls")
	w:advance(1)
	local c = DR.customers[key("Pat Rider")]
	local fare = c and c.price
	T.clean(w)
	return fare
end

test("mutation b19 regulars no rule, or one that is no table: the driver's price", function()
	eq(fareOf(nil, 9), GOLD)
	eq(fareOf("3,10", 9), GOLD, "a string")
	eq(fareOf(5, 9), GOLD, "a number")
end)

test("mutation b19 regulars numbers saved as text, fractions and too large ones: the driver's price", function()
	for _, r in ipairs({ { after = "3", off = "10" }, { after = 2.7, off = 80.5 }, { after = 1, off = 1 }, { after = 3 } }) do eq(fareOf(r, 9), GOLD) end
end)

test("mutation b19 regulars the driver's own save keeps the old rule and adds nothing to it", function()
	local w, a, DR = openDriver()
	DR.char().regulars = { after = 4, off = 50 }
	history(a, DR, "Pat Rider", 9)
	w:addBot("Pat Rider", { spot = "Ratchet", acceptsInvites = false })
	w:botWhisper("Pat Rider", a, "summon pls")
	w:advance(3)
	ok(DR.customers["pat rider"], "control: listed")
	local n = 0
	for _ in pairs(DR.char().regulars) do n = n + 1 end
	eq(n, 2)
	eq(DR.char().regularsAt, nil, "no time is written")
	T.clean(w)
end)

test("mutation b19 regulars the settings page can't write a rule any more", function()
	local w, a, DR = openDriver()
	local Pages = a.W.Mod("UI.Settings.Pages")
	for _, id in ipairs({ "drive.regularsAfter", "drive.regularsOff" }) do
		pcall(a.W.UI.Act, Pages, "set", { id = id, value = "3" })
		ok(not Pages.Value(id), id)
	end
	eq(DR.char().regulars, nil)
	T.clean(w)
end)

test("mutation b19 regulars a new price is the fare of the next request at once, for a regular too", function()
	local w, a, DR = openDriver()
	DR.char().regulars = { after = 3, off = 10 }
	history(a, DR, "Pat Rider", 9)
	history(a, DR, "Pat Second", 9)
	for i, price in ipairs({ 30000, 12300 }) do
		DR.char().price = price
		local name = i == 1 and "Pat Rider" or "Pat Second"
		w:addBot(name, { spot = "Ratchet", acceptsInvites = false })
		w:botWhisper(name, a, "summon pls")
		w:advance(1)
		eq(DR.customers[key(name)].price, price)
	end
	T.clean(w)
end)

test("mutation b19 regulars exactly the rides needed, one fewer, many more: one price", function()
	for _, n in ipairs({ 4, 5, 60 }) do
		eq(fareOf({ after = 5, off = 25 }, n), GOLD, n .. " rides")
		eq(fareOf({ after = 5, off = 50 }, n, 10001), 10001, "not rounded either")
	end
end)

test("mutation b19 regulars the rider sees the driver's price in the whisper, as a newcomer does", function()
	local w, a, DR, f = openDriver()
	DR.char().regulars = { after = 2, off = 20 }
	history(a, DR, "Pat Rider", 2)
	for _, name in ipairs({ "Pat Rider", "Sam Stranger" }) do
		w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = f })
		w:chatFrom(name, "wtb summon to uc", "CHANNEL", "Trade", f)
		w:advance(0.5)
		local c = DR.customers[key(name)]
		eq(c and c.price, GOLD, name)
		local text = c and DR.Text("price", c) or ""
		ok(text:find("1g", 1, true) and not text:find("80s", 1, true), text)
	end
	T.clean(w)
end)
