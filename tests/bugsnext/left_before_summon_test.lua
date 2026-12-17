-- A rider who joins and leaves (or declines) before the summon stays on the driver's console for 30 minutes
-- with a Block button (Drive.Queue DR.leftEarly, UI.Driver.Draw drawLeftEarly). Nothing is sent to that rider.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ME = T.ANITA or "Anita Lift"
local SPOT = "Undercity"

local function setupDriver(w)
	local d = w:addClient(ME, { spot = SPOT, class = "WARLOCK" })
	w:addBot("Bob Helper", { spot = SPOT })
	w:addBot("Bo Second", { spot = SPOT })
	w:group({ ME, "Bob Helper", "Bo Second" })
	w:advance(1)
	d.W.Drive.SetOpen(true)
	d.W.Driver.Toggle(true)
	w:advance(2)
	return d, d.W, d.W.Drive
end

-- a rider asks, is invited and joins; returns their key
local function joinRider(w, d, name, opts)
	w:addBot(name, opts or { spot = "Orgrimmar", acceptsSummon = false })
	w:botWhisper(name, d, "summon pls")
	w:advance(4)
	local c = d.W.Drive.Find(name)
	eq(c and c.state, "joined", name .. " joined the group")
	return d.W.Key(name)
end

local function card(d)
	local v = d.W.Driver.ui and d.W.Driver.ui.console
	return v and v.leftEarly
end

local function rowFor(d, key)
	local c = card(d)
	if not (c and H.visible(c)) then return nil end
	for _, row in ipairs(c.rows or {}) do
		if row.key == key and H.visible(row) then return row end
	end
	return nil
end

test("left before summon: a rider who leaves after joining keeps a row with Block for 30 minutes", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, W, DR = setupDriver(w)
	local k = joinRider(w, d, "Dan Moss")
	local before = #w:whispersTo("Dan Moss")
	w:leave("Dan Moss")
	w:advance(2)
	eq(DR.customers[k], nil, "Dan Moss is off the riders list")
	local list = DR.LeftEarlyList()
	eq(#list, 1, "one rider left before the summon")
	eq(list[1] and list[1].key, k, "it is Dan Moss")
	local row = rowFor(d, k)
	ok(row ~= nil, "the console shows Dan Moss's row")
	eq(card(d).title:GetText(), "Left before the summon", "card title")
	ok(row and row.block and H.visible(row.block), "the row has a Block button")
	-- 29 minutes on: still there, still nothing sent to the rider
	w:advance(29 * 60)
	ok(rowFor(d, k) ~= nil, "the row is still there after 29 minutes")
	eq(#w:whispersTo("Dan Moss"), before, "nothing whispered to the rider who left")
	-- the Block button, clicked where the mouse lands
	ok(d:scrollIntoView(rowFor(d, k).block), "the Block button scrolls into view")
	d:clickOn(rowFor(d, k).block)
	w:advance(1)
	ok(DR.BlockEntry(k) ~= nil, "Block blocks Dan Moss")
	local inBlocked = false
	for _, e in ipairs(DR.BlockedList()) do if e.key == k then inBlocked = true end end
	ok(inBlocked, "Dan Moss is in the Blocked list")
	eq(#DR.LeftEarlyList(), 0, "the row is gone after Block")
	ok(not (card(d) and H.visible(card(d))), "the card is hidden after Block")
	eq(#w:whispersTo("Dan Moss"), before, "Block sends nothing to the rider")
	T.clean(w)
end)

test("left before summon: the row is gone after 30 minutes, nothing sent", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, _, DR = setupDriver(w)
	local k = joinRider(w, d, "Bea Lane")
	local before = #w:whispersTo("Bea Lane")
	w:leave("Bea Lane")
	w:advance(2)
	ok(rowFor(d, k) ~= nil, "Bea Lane's row shows")
	w:advance(30 * 60 + 5)
	eq(#DR.LeftEarlyList(), 0, "the entry is cleared after 30 minutes")
	eq(rowFor(d, k), nil, "the row is gone after 30 minutes")
	eq(DR.BlockEntry(k), nil, "never blocked by itself")
	eq(#w:whispersTo("Bea Lane"), before, "nothing whispered to the rider who left")
	T.clean(w)
end)

test("left before summon: a rider who declines the invite gets the row too", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, _, DR = setupDriver(w)
	w:addBot("Cal Rider", { spot = "Orgrimmar", declines = true })
	w:botWhisper("Cal Rider", d, "summon pls")
	w:advance(4)
	local k = d.W.Key("Cal Rider")
	eq(DR.customers[k], nil, "Cal Rider is off the riders list")
	ok(rowFor(d, k) ~= nil, "Cal Rider's row shows after declining")
	T.clean(w)
end)

test("left before summon: a rider who paid and leaves is unchanged (no row)", function()
	local w = T.newWorld({ incomingSummon = true })
	local d, _, DR = setupDriver(w)
	local k = joinRider(w, d, "Eve Paid", { spot = "Orgrimmar" })
	local c = DR.Find("Eve Paid")
	DR.Apply("PAID", ME, "Eve Paid", DR.Due(c), "m")
	w:advance(1)
	w:leave("Eve Paid")
	w:advance(2)
	eq(#DR.LeftEarlyList(), 0, "a paid rider is not listed as left before the summon")
	eq(rowFor(d, k), nil, "no row for a paid rider")
	T.clean(w)
end)
