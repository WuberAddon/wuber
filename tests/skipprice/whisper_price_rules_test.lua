-- Whispers follow the same price rules as public chat: a whisper that names a price ("summon uc pls 1g 70s") is skipped
-- below the driver's price (skip switch on) or below the lowest price (switch off), taken at the asker's own price
-- from the lowest price up to the driver's price, and answered at the normal price with no price, an unclear price or
-- a price at or above the driver's own. The same deal rules hold: first price wins, place-bound, a rider already in
-- a ride changes nothing.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local GOLD = 20000

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function invitesTo(w, name)
	local n, k = 0, key(name)
	for _, inv in ipairs(w.invites) do
		if key(inv.to) == k then n = n + 1 end
	end
	return n
end

-- a driver at Undercity, price 2g; skip off and lowest 1g 60s unless told otherwise
local function openDriver(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic = true, true
	DR.opts().autoPublic = o.autoPublic ~= false
	if o.skip ~= true then DR.SetOpt("skipLowOffers", false) end
	DR.char().price = o.price or GOLD
	if o.lowest ~= false then DR.SetLowestPrice(o.lowest or 16000) end
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, a, DR, (a.player and a.player.faction) or "Horde"
end

local function whisper(w, a, faction, text, name)
	name = name or "Pat Rider"
	if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = faction }) end
	w:botWhisper(name, a, text)
	w:advance(1)
	return name
end

local function heardBy(w, name)
	local out = {}
	for _, x in ipairs(w:whispersTo(name)) do out[#out + 1] = tostring(x.text) end
	return table.concat(out, "\n")
end

local function nothingSent(w, who, what)
	eq(invitesTo(w, who) + #w:whispersTo(who), 0, what .. ": no invite and no reply")
end

test("whisper price 1: skip on: 1g 70s is skipped, 2g and no price are normal", function()
	local w, a, DR, f = openDriver({ skip = true, lowest = false })
	local who = whisper(w, a, f, "summon uc pls 1g 70s")
	nothingSent(w, who, "1g 70s under 2g")
	eq(DR.customers[key(who)], nil, "not listed")
	ok(DR.lastLowSkip ~= nil and DR.lastLowSkip.offered == 17000, "skipped for the price")
	local who2 = whisper(w, a, f, "summon uc pls 2g", "Gil Rider")
	eq(invitesTo(w, who2), 1, "2g: invited")
	eq(DR.customers[key(who2)] and DR.customers[key(who2)].price, GOLD, "at the normal price")
	local who3 = whisper(w, a, f, "summon undercity", "Nora Rider")
	eq(invitesTo(w, who3), 1, "no price: invited")
	eq(DR.customers[key(who3)] and DR.customers[key(who3)].price, GOLD, "at the normal price")
	T.clean(w)
end)

test("whisper price 2: skip off, lowest 1g 60s: 1g 70s is taken at 1g 70s and the reply names 1g 70s only", function()
	local w, a, DR, f = openDriver()
	local who = whisper(w, a, f, "summon uc pls 1g 70s")
	local c = DR.customers[key(who)]
	ok(c ~= nil, "on the list")
	eq(invitesTo(w, who), 1, "invited")
	eq(c and c.agreed, 17000, "their price on their record")
	eq(c and c.price, 17000, "their ride is at their price")
	eq(DR.Due(c), 17000, "the expected payment is their price")
	ok(not heardBy(w, who):find("2g", 1, true), "never the driver's own price: " .. heardBy(w, who))
	for _, kind in ipairs({ "offer", "greet", "price", "pay", "short" }) do
		local text = DR.Text(kind, c)
		ok(text:find("1g 70s", 1, true) ~= nil and not text:find("2g", 1, true), kind .. " names 1g 70s only: " .. text)
	end
	T.clean(w)
end)

test("whisper price 3: skip off, lowest 1g 60s: 1g 50s and free are skipped, 1g 60s is taken", function()
	for _, line in ipairs({ "summon uc pls 1g 50s", "summon uc pls free", "summon uc pls 1g 59s" }) do
		local w, a, DR, f = openDriver()
		local who = whisper(w, a, f, line)
		nothingSent(w, who, line)
		eq(DR.customers[key(who)], nil, line .. ": not listed")
		ok(DR.lastLowSkip ~= nil and DR.lastLowSkip.price == 16000, line .. ": skipped for the lowest price")
		T.clean(w)
	end
	local w, a, DR, f = openDriver()
	local who = whisper(w, a, f, "summon uc pls 1g 60s")
	eq(DR.customers[key(who)] and DR.customers[key(who)].price, 16000, "1g 60s: at the lowest")
	eq(invitesTo(w, who), 1, "invited")
	T.clean(w)
end)

test("whisper price 4: at or above the driver's price, no price, unclear price: the normal price", function()
	for _, line in ipairs({ "summon uc pls 2g", "summon uc pls 3g", "summon undercity", "can i get a summon to uc, 5s or 2g?", "summon uc pls 70" }) do
		local w, a, DR, f = openDriver()
		local who = whisper(w, a, f, line)
		local c = DR.customers[key(who)]
		if not line:find("5s or 2g", 1, true) then eq(invitesTo(w, who), 1, line .. ": invited") end
		ok(c ~= nil, line .. ": not skipped")
		eq(c and c.agreed, nil, line .. ": no deal")
		eq(c and c.price, GOLD, line .. ": the normal price")
		ok(not heardBy(w, who):find("1g 70s", 1, true), line .. ": no deal named")
		T.clean(w)
	end
end)

test("whisper price 5: two prices in one whisper: skipped or normal, never a deal at a guess", function()
	local w, a, DR, f = openDriver()
	local who = whisper(w, a, f, "summon uc pls 1g 70s or 1g 80s")
	local c = DR.customers[key(who)]
	eq(c and c.agreed, nil, "no clean price: no deal")
	eq(c and c.price, GOLD, "the normal price")
	local who2 = whisper(w, a, f, "summon uc pls pay 1g 70s not 1g 50s", "Two Prices")
	local c2 = DR.customers[key(who2)]
	eq(c2 and c2.price, 17000, "the paying price is the one read")
	T.clean(w)
end)

test("whisper price 6: the first accepted price wins; a second whisper with another price changes nothing", function()
	local w, a, DR, f = openDriver({ autoPublic = false })
	local who = whisper(w, a, f, "summon uc pls 1g 70s")
	whisper(w, a, f, "summon uc pls 1g 65s", who)
	whisper(w, a, f, "summon uc pls 1g 90s", who)
	local c = DR.customers[key(who)]
	eq(c and c.agreed, 17000, "still the first price")
	eq(c and c.price, 17000, "and the fare")
	-- an invited rider's second whisper, even a cheaper one, changes nothing
	local w2, a2, DR2, f2 = openDriver()
	local who2 = whisper(w2, a2, f2, "summon uc pls 1g 70s")
	whisper(w2, a2, f2, "summon uc pls 1g 61s", who2)
	whisper(w2, a2, f2, "summon uc pls 10s", who2)
	eq(DR2.customers[key(who2)] and DR2.customers[key(who2)].price, 17000, "an invited rider keeps the first price")
	eq(invitesTo(w2, who2), 1, "invited once")
	T.clean(w2)
	T.clean(w)
end)

test("whisper price 7: a public deal and then a whisper: the first price stays", function()
	local w, a, DR, f = openDriver({ autoPublic = false })
	local who = "Mix Rider"
	w:addBot(who, { spot = "Ratchet", acceptsInvites = false, faction = f })
	w:chatFrom(who, "wtb summon to uc 1g 70s", "CHANNEL", "Trade", f)
	w:advance(0.5)
	eq(DR.customers[key(who)] and DR.customers[key(who)].agreed, 17000, "the public deal")
	whisper(w, a, f, "summon uc pls 1g 65s", who)
	eq(DR.customers[key(who)] and DR.customers[key(who)].price, 17000, "the whisper does not change it")
	T.clean(w)
end)

test("whisper price 8: a deal holds only for its place", function()
	local w, a, DR, f = openDriver({ autoPublic = false })
	local who = whisper(w, a, f, "summon uc 1g 70s")
	local c = DR.customers[key(who)]
	eq(c and c.agreedFor, "Undercity", "the deal's place")
	DR.Request(who, "manual", "summon to orgrimmar")
	c = DR.customers[key(who)]
	eq(c and c.price, GOLD, "another place: my price")
	eq(c and c.agreed, nil, "the deal is gone")
	T.clean(w)
end)

test("whisper price 9: a sell offer whisper is never read for a price; a rider already in a ride changes nothing", function()
	local w, a, DR, f = openDriver()
	local who = whisper(w, a, f, "WTS summons uc 1g 70s")
	eq(DR.lastLowSkip, nil, "never read for a price")
	eq(DR.customers[key(who)] and DR.customers[key(who)].agreed, nil, "no deal")
	local who2 = whisper(w, a, f, "summon uc pls 2g", "Ride Rider")
	local c = DR.customers[key(who2)]
	eq(c and c.price, GOLD, "in a ride at my price")
	whisper(w, a, f, "summon uc pls 1g 50s", who2)
	whisper(w, a, f, "summon uc pls 1g 70s", who2)
	c = DR.customers[key(who2)]
	eq(c and c.price, GOLD, "a later cheaper whisper changes nothing")
	eq(c and c.agreed, nil, "no deal made")
	eq(DR.lastLowSkip, nil, "and nothing skipped")
	T.clean(w)
end)

test("whisper price 10: the setting changes the rules (switch on, lowest unset, lowest at or above the price)", function()
	local w, a, DR, f = openDriver()
	DR.SetOpt("skipLowOffers", true)
	local who = whisper(w, a, f, "summon uc pls 1g 70s")
	nothingSent(w, who, "switch on")
	DR.SetOpt("skipLowOffers", false)
	DR.SetLowestPrice(nil)
	local who2 = whisper(w, a, f, "summon uc pls 1g 50s", "Late Rider")
	eq(DR.customers[key(who2)] and DR.customers[key(who2)].price, GOLD, "skip off, no lowest: the normal price, as today")
	eq(DR.customers[key(who2)] and DR.customers[key(who2)].state, "lead", "(3.0.0) and no invite before they were told it")
	DR.SetLowestPrice(16000)
	local who3 = whisper(w, a, f, "summon uc pls 1g 70s", "Third Rider")
	eq(DR.customers[key(who3)] and DR.customers[key(who3)].price, 17000, "lowest set: a deal")
	T.clean(w)
end)

test("whisper price 11: a whisper that is only a lead (no asking word) follows the same rules: skipped below, their price kept as a lead", function()
	local w, a, DR, f = openDriver()
	local who = whisper(w, a, f, "summon uc 1g 50s")
	nothingSent(w, who, "1g 50s under the lowest")
	eq(DR.customers[key(who)], nil, "not listed")
	local who2 = whisper(w, a, f, "summon uc 1g 70s", "Lead Rider")
	local c = DR.customers[key(who2)]
	eq(c and c.state, "lead", "a lead")
	eq(c and c.agreed, 17000, "their price is on the lead")
	eq(c and c.price, 17000, "and the fare")
	local w2, a2, DR2, f2 = openDriver({ skip = true, lowest = false })
	local who3 = whisper(w2, a2, f2, "summon uc 1g 70s")
	nothingSent(w2, who3, "skip on")
	eq(DR2.customers[key(who3)], nil, "not listed")
	T.clean(w2)
	T.clean(w)
end)
