-- Batch 8 Item E: rider leaves the group right after the summon, unpaid.
-- Tests:
--   1. Rider leaves at waiting within 30s, unaccepted: NOT auto-blocked, no Mail offer,
--      driver window shows 'left after the summon, unpaid' with fare due and Block + Dismiss buttons;
--      hardware click on Block blocks the rider and clears the card.
--   2. Rider leaves at waiting within 30s, unaccepted, hardware click on Dismiss clears the card
--      without blocking or sending a Mail offer.
--   3. Rider leaves at summoning within 30s, unaccepted: treated as 'left after the summon, unpaid'
--      with Block and Dismiss buttons, not auto-blocked.
--   4. Rider leaves at waiting AFTER 30s, unaccepted: NOT shown as 'left after the summon, unpaid'.
--   5. Rider with Wuber reports summonAccepted=true and leaves before arrival: treated as arrived,
--      existing non-payer path runs (Mail offer queued, autoBlock runs if on), no double entry.
--   6. Rider leaves after arrival (state == "arrived"): existing non-payer path unchanged, no double entry.
--   7. No double entries when leaving/re-triggering or when summonAccepted arrives after left.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANITA = T.ANITA or "Anita Lift"
local SPOT = "Undercity"

local function setupDriver(w)
	local d = w:addClient(ANITA, { spot = SPOT, class = "WARLOCK" })
	w:addBot("Bob Helper", { spot = SPOT })
	w:addBot("Bo Second", { spot = SPOT })
	w:group({ ANITA, "Bob Helper", "Bo Second" })
	w:advance(1)
	d.W.Drive.SetOpen(true)
	d.W.Driver.Toggle(true)
	w:advance(2)
	return d
end

local function addBotRider(w, d, name)
	w:addBot(name, { spot = "Orgrimmar", acceptsSummon = false })
	w:botWhisper(name, d, "summon pls")
	w:advance(3)
	local c = d.W.Drive.Find(name)
	ok(c and c.state == "joined", name .. " is joined: " .. tostring(c and c.state))
	return c
end

local function castOnly(w, d, name)
	local b = d.env.WuberDriveButton
	ok(b and H.visible(b), "big button shown")
	d:clickOn(b)
	w:advance(1)
	local c = d.W.Drive.Find(name)
	eq(c and c.state, "summoning", name .. " is summoning")
	return c
end

local function finishRitual(w, d, name)
	castOnly(w, d, name)
	w:advance(2)
	ok(w:clickPortal("Bob Helper"), "Bob clicks portal")
	ok(w:clickPortal("Bo Second"), "Bo clicks portal")
	w:advance(2.5)
	local c = d.W.Drive.Find(name)
	eq(c and c.state, "waiting", name .. " is waiting")
	return c
end

local function cardTexts(row)
	local out = {}
	if row.title and row.title.GetText then out[#out + 1] = tostring(row.title:GetText() or "") end
	if row.sub and row.sub.GetText then out[#out + 1] = tostring(row.sub:GetText() or "") end
	return table.concat(out, " | ")
end

local function findOwingRow(d, key)
	local v = d.W.Driver.ui and d.W.Driver.ui.console
	local card = v and v.owing
	if not (card and H.visible(card)) then return nil, card end
	for _, r in ipairs(card.rows or {}) do
		if r:IsShown() and r.key == key then return r, card end
	end
	return nil, card
end

local function hasMailOffer(d, name)
	if d.W.Drive.MailRecord and d.W.Drive.MailRecord(name) then return true end
	for _, p in ipairs(d.W.Drive.Pending and d.W.Drive.Pending() or {}) do
		if p.kind == "mailpay" and p.c and d.W.Key(p.c.name) == d.W.Key(name) then return true end
	end
	return false
end

test("b8-e: rider leaves at waiting within 30s unaccepted -> owing card with Block & Dismiss, Block works", function()
	local w = T.newWorld({ incomingSummon = true })
	local d = setupDriver(w)
	local c = addBotRider(w, d, "Dan Moss")
	finishRitual(w, d, "Dan Moss")
	w:advance(5)
	w:uninvite(d, "Dan Moss")
	w:advance(12)

	-- Not auto-blocked and no Mail offer
	eq(d.W.Drive.BlockEntry(c.key), nil, "not auto-blocked when unaccepted")
	eq(hasMailOffer(d, "Dan Moss"), false, "no Mail offer when unaccepted")

	-- Driver window shows owing card with fare due, Block and Dismiss
	local row, card = findOwingRow(d, c.key)
	ok(card and H.visible(card), "owing card is visible in driver window")
	ok(row, "owing row for Dan Moss is shown")
	local txt = cardTexts(row)
	ok(txt:find("left after the summon, unpaid", 1, true), "shows 'left after the summon, unpaid': " .. txt)
	ok(txt:find(d.W.Money(c.price), 1, true), "shows fare due: " .. txt)
	ok(row.block and H.visible(row.block), "Block button visible")
	ok(row.dismiss and H.visible(row.dismiss), "Dismiss button visible")

	-- Hardware click on Block
	-- (the "Can riders see you?" row moves the page down: the player scrolls there first)
	ok(d:scrollIntoView(row.block), "the Block button scrolls into view")
	local hit = d:clickOn(row.block)
	eq(hit, row.block, "hardware click hits Block button")
	w:advance(0.5)
	ok(d.W.Drive.BlockEntry(c.key) ~= nil, "Block button blacklists rider")
	eq(hasMailOffer(d, "Dan Moss"), false, "still no Mail offer after manual Block when unaccepted")
	local rowAfter = findOwingRow(d, c.key)
	eq(rowAfter, nil, "owing row removed after Block")
	T.clean(w)
end)

test("b8-e: rider leaves at waiting within 30s unaccepted -> Dismiss clears card without blocking", function()
	local w = T.newWorld({ incomingSummon = true })
	local d = setupDriver(w)
	local c = addBotRider(w, d, "Eva Pine")
	finishRitual(w, d, "Eva Pine")
	w:advance(4)
	w:uninvite(d, "Eva Pine")
	w:advance(2)

	local row = findOwingRow(d, c.key)
	ok(row, "owing row shown")
	ok(d:scrollIntoView(row.dismiss), "the Dismiss button scrolls into view")
	local hit = d:clickOn(row.dismiss)
	eq(hit, row.dismiss, "hardware click hits Dismiss button")
	w:advance(0.5)
	eq(d.W.Drive.BlockEntry(c.key), nil, "Dismiss does not block rider")
	eq(hasMailOffer(d, "Eva Pine"), false, "Dismiss sends no Mail offer")
	eq(findOwingRow(d, c.key), nil, "owing row removed after Dismiss")
	T.clean(w)
end)

test("b8-e: rider leaves at summoning within 30s unaccepted -> owing card shown, not auto-blocked", function()
	local w = T.newWorld({ incomingSummon = true })
	local d = setupDriver(w)
	local c = addBotRider(w, d, "Gus Reed")
	castOnly(w, d, "Gus Reed")
	w:advance(1)
	w:uninvite(d, "Gus Reed")
	w:advance(12)

	eq(d.W.Drive.BlockEntry(c.key), nil, "not auto-blocked at summoning")
	eq(hasMailOffer(d, "Gus Reed"), false, "no Mail offer at summoning")
	local row = findOwingRow(d, c.key)
	ok(row, "owing row shown for rider leaving at summoning")
	T.clean(w)
end)

test("b8-e: rider leaves at waiting AFTER 30s unaccepted -> no owing card", function()
	local w = T.newWorld({ incomingSummon = true })
	local d = setupDriver(w)
	local c = addBotRider(w, d, "Hal Oak")
	finishRitual(w, d, "Hal Oak")
	w:advance(32)
	w:uninvite(d, "Hal Oak")
	w:advance(2)

	eq(d.W.Drive.BlockEntry(c.key), nil, "not auto-blocked after 30s")
	eq(findOwingRow(d, c.key), nil, "no owing card after 30s")
	T.clean(w)
end)

test("b8-e: Wuber rider with summonAccepted=true leaves before arrival -> non-payer path runs, no double entry", function()
	local w = T.newWorld({ incomingSummon = true })
	local d = w:addClient(ANITA, { spot = SPOT, class = "WARLOCK" })
	w:addBot("Bob Helper", { spot = SPOT })
	w:addBot("Bo Second", { spot = SPOT })
	w:group({ ANITA, "Bob Helper", "Bo Second" })
	local r = T.rider(w, "Wuber Rocks")
	T.settle(w)
	d.W.Drive.SetOpen(true)
	d.W.Driver.Toggle(true)
	w:advance(2)

	r.W.RequestRide("anita lift")
	w:advance(4)
	r.W.UI.Toggle(true)
	w:advance(2.5)
	if r.W.ride and r.W.ride.state == "invited" then r:clickText("Accept invite") end
	w:advance(1)

	local b = d.env.WuberDriveButton
	d:clickOn(b)
	w:advance(2)
	w:clickPortal("Bob Helper")
	w:clickPortal("Bo Second")
	w:advance(2)

	local c = d.W.Drive.Find("Wuber Rocks")
	ok(c and (c.state == "waiting" or c.state == "summoning"), "rider is waiting/summoning")
	-- Rider accepts summon (sets summonAccepted = true on W.ride), then leaves group immediately before arrival
	r.W.AcceptSummon()
	ok(r.W.ride and r.W.ride.summonAccepted == true, "W.ride.summonAccepted is true")
	w:advance(0.5)
	w:uninvite(d, "Wuber Rocks")
	w:advance(12)

	ok(d.W.Drive.BlockEntry(c.key) ~= nil, "autoBlock ran via existing non-payer path")
	eq(hasMailOffer(d, "Wuber Rocks"), true, "Mail offer queued when rider accepted")
	eq(findOwingRow(d, c.key), nil, "no double entry in manual owing card")
	T.clean(w)
end)

test("b8-e: rider leaves after arrival -> existing autoBlock unchanged, no double entry", function()
	local w = T.newWorld({ incomingSummon = true })
	local d = setupDriver(w)
	local c = addBotRider(w, d, "Ivy Wren")
	finishRitual(w, d, "Ivy Wren")
	w:answerSummon("Ivy Wren", true)
	w:advance(5)
	eq(c.state, "arrived", "Ivy Wren arrived")
	w:uninvite(d, "Ivy Wren")
	w:advance(12)

	ok(d.W.Drive.BlockEntry(c.key) ~= nil, "arrived rider auto-blocked as before")
	eq(hasMailOffer(d, "Ivy Wren"), true, "arrived rider gets Mail offer")
	eq(findOwingRow(d, c.key), nil, "no double entry in manual owing card")
	T.clean(w)
end)

test("b8-e: no double entries when left twice", function()
	local w = T.newWorld({ incomingSummon = true })
	local d = setupDriver(w)
	local c = addBotRider(w, d, "Jan Cole")
	finishRitual(w, d, "Jan Cole")
	w:advance(3)
	w:uninvite(d, "Jan Cole")
	w:advance(1)
	-- Simulate a second trigger/refresh
	d.W.Drive.SyncRoster()
	w:advance(1)

	local v = d.W.Driver.ui and d.W.Driver.ui.console
	local card = v and v.owing
	local count = 0
	for _, r in ipairs(card and card.rows or {}) do
		if r:IsShown() and r.key == c.key then count = count + 1 end
	end
	eq(count, 1, "exactly one owing row for Jan Cole")
	T.clean(w)
end)
