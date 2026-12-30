-- Accept a lower price: with "Skip requests that offer less than my price" OFF and a "Lowest price I accept" set, a
-- public line naming a price under the driver's own but at least the lowest price is taken at THE ASKER'S price:
-- that price is on their record (c.agreed, c.price) and is what every whisper, the due, the paid check, the crew and
-- the app use; the driver's own price never reaches them. Below the lowest price: skipped like the skip switch.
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
	if o.reply == false then DR.SetOpt("autoReply", false) end
	if o.skip ~= true then DR.SetOpt("skipLowOffers", false) end
	DR.char().price = o.price or GOLD
	if o.lowest ~= false then DR.SetLowestPrice(o.lowest or 16000) end
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, a, DR, (a.player and a.player.faction) or "Horde"
end

local function say(w, faction, text, name)
	name = name or "Pat Rider"
	if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = faction }) end
	w:chatFrom(name, text, "CHANNEL", "Trade", faction)
	w:advance(0.5)
	return name
end

-- every whisper the rider got, as one text
local function heardBy(w, name)
	local out = {}
	for _, x in ipairs(w:whispersTo(name)) do out[#out + 1] = tostring(x.text) end
	return table.concat(out, "\n")
end

local function noNormalPrice(text, what)
	ok(not text:find("2g", 1, true), what .. ": the driver's own price (2g) is never named: " .. text)
end

test("accept lower 1: the rule table (skip on, lowest unset, below, at, between, at my price, no price, unclear)", function()
	local w, a, DR = openDriver()
	local function deal(line) local what, p = DR.OfferDeal(line, "Undercity") return what, p end
	eq(DR.LowestPrice("Undercity"), 16000, "lowest in force with the skip switch off")
	eq(deal("wtb summon to uc 1g 50s"), "skip", "below the lowest: skipped")
	eq(deal("wtb summon to uc free"), "skip", "free: below any lowest")
	local what, p = deal("wtb summon to uc 1g 60s")
	eq(what, "deal", "at the lowest: a deal") eq(p, 16000, "at their price")
	what, p = deal("wtb summon to uc 1g 70s")
	eq(what, "deal", "between: a deal") eq(p, 17000, "at their price")
	eq(deal("wtb summon to uc 2g"), nil, "at my price: the normal price")
	eq(deal("wtb summon to uc 3g"), nil, "above my price: the normal price")
	eq(deal("wtb summon to uc"), nil, "no price: the normal price")
	eq(deal("wtb summon to uc 5s or 2g"), nil, "a price that cannot be read cleanly: the normal price")
	eq(deal("wtb summon to uc 70"), nil, "a bare number: no price")
	-- (3.0.0) the lowest price at or above mine: less than my price is skipped, as the setting's words say (it was ignored, and a
	-- lower offer invited at my price); under Wuber's lowest fare it is that fare
	DR.SetLowestPrice(GOLD)
	eq(DR.LowestPrice("Undercity"), GOLD, "lowest = my price: my price")
	eq(deal("wtb summon to uc 1g 70s"), "skip", "below it: skipped")
	eq(deal("wtb summon to uc 2g"), nil, "at it: the normal price")
	DR.SetLowestPrice(30000)
	eq(DR.LowestPrice("Undercity"), GOLD, "lowest above my price: my price")
	eq(deal("wtb summon to uc 2g"), nil, "at my price: the normal price")
	DR.SetLowestPrice(100)
	eq(DR.char().lowestPrice, 10000, "stored no lower than Wuber's lowest fare")
	DR.SetLowestPrice(nil)
	eq(DR.char().lowestPrice, nil, "empty: off")
	eq(deal("wtb summon to uc 50c"), "tell", "lowest unset, skip off: (3.0.0) told my price first")
	-- the skip switch on: as before, and the lowest price does nothing
	DR.SetLowestPrice(16000)
	DR.SetOpt("skipLowOffers", true)
	eq(DR.LowestPrice("Undercity"), nil, "skip on: the lowest price is not used")
	eq(deal("wtb summon to uc 1g 70s"), "skip", "skip on: below my price is skipped")
	T.clean(w)
end)

test("accept lower 2: an accepted offer is invited at their price, and every whisper names their price only", function()
	local w, a, DR, f = openDriver()
	local who = say(w, f, "wtb summon to uc 1g 70s")
	local c = DR.customers[key(who)]
	ok(c ~= nil, "on the list")
	eq(invitesTo(w, who), 1, "invited")
	eq(c and c.agreed, 17000, "the agreed price is on their record")
	eq(c and c.price, 17000, "their ride is at their price")
	eq(DR.Due(c), 17000, "the expected payment is their price")
	for _, kind in ipairs({ "offer", "greet", "price", "pay", "short" }) do
		local text = DR.Text(kind, c)
		ok(text:find("1g 70s", 1, true) ~= nil, kind .. " names 1g 70s: " .. text)
		noNormalPrice(text, kind)
	end
	noNormalPrice(heardBy(w, who), "what they were whispered")
	T.clean(w)
end)

test("accept lower 3: below the lowest price: no invite, no whisper, not even a lead", function()
	for _, line in ipairs({ "wtb summon to uc 1g 50s", "wtb summon to uc free", "wtb summon to uc 1g 59s" }) do
		local w, a, DR, f = openDriver({ autoPublic = false })
		local who = say(w, f, line)
		eq(invitesTo(w, who) + #w:whispersTo(who), 0, line .. ": nothing sent")
		eq(DR.customers[key(who)], nil, line .. ": not listed")
		ok(DR.lastLowSkip ~= nil and DR.lastLowSkip.price == 16000, line .. ": skipped for the lowest price")
		T.clean(w)
	end
end)

test("accept lower 4: the whisper back names their price and how to go on; their whisper starts the ride at that price", function()
	local w, a, DR, f = openDriver({ autoPublic = false })
	local who = say(w, f, "wtb summon to uc 1g 70s")
	local sent = w:whispersTo(who, "reply")
	eq(#sent, 1, "one whisper back")
	eq(sent[1] and sent[1].text, 'Deal: I\'m in Undercity and can summon you here for 1g 70s. Whisper me "summon UC".', "the deal whisper")
	eq(invitesTo(w, who), 0, "not invited yet (Invite public chat riders is off)")
	local c = DR.customers[key(who)]
	eq(c and c.state, "lead", "a lead")
	eq(c and c.price, 17000, "the lead holds their price")
	w:botWhisper(who, a, "summon Undercity")
	w:advance(1)
	c = DR.customers[key(who)]
	ok(c and c.state ~= "lead", "their whisper made them a rider")
	eq(c and c.price, 17000, "still their price")
	noNormalPrice(heardBy(w, who), "what they were whispered")
	-- an offer at or above my price gets the normal whisper, never a deal
	local w2, a2, DR2, f2 = openDriver({ autoPublic = false })
	local who2 = say(w2, f2, "wtb summon to uc 3g")
	local s2 = w2:whispersTo(who2, "reply")
	eq(s2[1] and s2[1].text, 'I\'m in Undercity and can summon you here for ' .. a2.W.Money(GOLD) .. '. Whisper me "summon UC".', "the normal whisper")
	eq(DR2.customers[key(who2)] and DR2.customers[key(who2)].agreed, nil, "no deal")
	T.clean(w2)
	T.clean(w)
end)

test("accept lower 5: Whisper back off: no whisper, the lead still holds their price", function()
	local w, a, DR, f = openDriver({ autoPublic = false, reply = false })
	local who = say(w, f, "wtb summon to uc 1g 70s")
	eq(#w:whispersTo(who), 0, "no whisper")
	local c = DR.customers[key(who)]
	eq(c and c.price, 17000, "their price on the lead")
	T.clean(w)
end)

test("accept lower 6: the first accepted price wins; a second line with another price changes nothing", function()
	local w, a, DR, f = openDriver({ autoPublic = false })
	local who = say(w, f, "wtb summon to uc 1g 70s")
	say(w, f, "wtb summon to uc 1g 65s", who)
	say(w, f, "wtb summon to uc 1g 90s", who)
	local c = DR.customers[key(who)]
	eq(c and c.agreed, 17000, "still the first price")
	eq(c and c.price, 17000, "and the fare")
	eq(#w:whispersTo(who, "reply"), 1, "still one whisper")
	-- invited, then a new line with a price: a rider's fare never moves
	local w2, a2, DR2, f2 = openDriver()
	local who2 = say(w2, f2, "wtb summon to uc 1g 70s")
	say(w2, f2, "wtb summon to uc 1g 61s", who2)
	eq(DR2.customers[key(who2)] and DR2.customers[key(who2)].price, 17000, "an invited rider keeps the first price")
	T.clean(w2)
	T.clean(w)
end)

test("accept lower 7: a sell offer is never read; no clean price is the normal price", function()
	local w, a, DR, f = openDriver()
	local who = say(w, f, "WTS summons to uc 1g 70s")
	eq(invitesTo(w, who) + #w:whispersTo(who), 0, "a sell offer is ignored")
	eq(DR.customers[key(who)], nil, "not listed")
	eq(DR.lastLowSkip, nil, "never read for a price")
	local who2 = say(w, f, "wtb summon to uc 5s or 2g", "Una Clear")
	eq(DR.customers[key(who2)] and DR.customers[key(who2)].price, GOLD, "an unclear price: my price")
	eq(DR.customers[key(who2)] and DR.customers[key(who2)].agreed, nil, "no deal")
	T.clean(w)
end)

test("accept lower 8: paid at their price; less is short, more is a tip; Count a smaller payment as paid works against their price", function()
	local w, a, DR, f = openDriver()
	local who = say(w, f, "wtb summon to uc 1g 70s")
	local c = DR.customers[key(who)]
	DR.Do("PAID", c.name, 16000)
	eq(c.short, true, "1g 60s of 1g 70s: the rest is due")
	ok(c.state ~= "paid", "not paid yet")
	eq(DR.Due(c), 1000, "10s due")
	DR.Do("PAID", c.name, 1000)
	eq(c.state, "paid", "1g 70s in all: paid at their price")
	-- a tip on their price
	local w2, a2, DR2, f2 = openDriver()
	local who2 = say(w2, f2, "wtb summon to uc 1g 70s")
	local c2 = DR2.customers[key(who2)]
	local tip
	a2.W.Listen("DRIVE_PAID", function(_, _, t) tip = t end)
	DR2.Do("PAID", c2.name, 18000)
	eq(c2.state, "paid", "paid")
	eq(tip, 1000, "10s over their price is the tip")
	-- Count a smaller payment as paid: less than their price counts
	local w3, a3, DR3, f3 = openDriver()
	DR3.SetOpt("acceptUnder", true)
	local who3 = say(w3, f3, "wtb summon to uc 1g 70s")
	local c3 = DR3.customers[key(who3)]
	DR3.Do("PAID", c3.name, 16500)
	eq(c3.state, "paid", "a smaller payment counts with the switch on")
	T.clean(w3)
	T.clean(w2)
	T.clean(w)
end)

test("accept lower 9: a deal holds for its place and its time only", function()
	local w, a, DR, f = openDriver({ autoPublic = false })
	local who = say(w, f, "wtb summon to uc 1g 70s")
	local c = DR.customers[key(who)]
	eq(c and c.agreedFor, "Undercity", "the deal's place")
	DR.Request(who, "manual", "summon to orgrimmar")
	c = DR.customers[key(who)]
	eq(c and c.price, GOLD, "another place: my price")
	eq(c and c.agreed, nil, "the deal is gone")
	-- an old deal never taken up
	local w2, a2, DR2, f2 = openDriver({ autoPublic = false })
	local who2 = say(w2, f2, "wtb summon to uc 1g 70s")
	local c2 = DR2.customers[key(who2)]
	eq(c2.price, 17000, "setup: their price")
	w2:advance(DR2.DEAL_KEEP + 1) -- (2.9.15: the price they were whispered holds as long, also when their row is gone)
	w2:botWhisper(who2, a2, "summon Undercity")
	w2:advance(1)
	c2 = DR2.customers[key(who2)]
	eq(c2 and c2.price, GOLD, "an expired deal: my price")
	-- a finished ride takes no deal along
	local w3, a3, DR3, f3 = openDriver()
	local who3 = say(w3, f3, "wtb summon to uc 1g 70s")
	local c3 = DR3.customers[key(who3)]
	DR3.Do("PAID", c3.name, 17000)
	DR3.SetState(c3, "done")
	DR3.ResetRide(c3)
	eq(c3.price, GOLD, "the next ride is at my price")
	T.clean(w3)
	T.clean(w2)
	T.clean(w)
end)

test("accept lower 10: the driver's price never drops under the deal's cap; a lower own price wins", function()
	local w, a, DR, f = openDriver()
	local who = say(w, f, "wtb summon to uc 1g 70s")
	local c = DR.customers[key(who)]
	DR.char().price = 16500
	eq(DR.AgreedPrice(c), nil, "my price now under the deal: no deal price, mine is lower")
	DR.ResetRide(c)
	eq(c.price, 16500, "never charged more than my own price")
	T.clean(w)
end)

test("accept lower 11: crew: the helper hears the offer and passes their price; the leader's ride uses it", function()
	local w = T.newWorld()
	local lead = T.driver(w, T.ANITA, { spot = "Undercity", saved = { Wuber = { chars = {
		[key(T.ANITA)] = { crew = { { name = T.BOB, role = "lock", app = true } }, captain = "", wizard = true },
	} } } })
	local helper = T.driver(w, T.BOB, { spot = "Undercity", saved = { Wuber = { chars = {
		[key(T.BOB)] = { crew = { { name = T.ANITA, role = "lock", app = true } }, captain = T.ANITA, wizard = true },
	} } } })
	w:group({ T.ANITA, T.BOB })
	T.settle(w)
	for _, d in ipairs({ lead, helper }) do
		d.W.Drive.opts().autoInvite, d.W.Drive.opts().watchPublic = true, true
		d.W.Drive.SetOpt("skipLowOffers", false)
		d.W.Drive.char().price = GOLD
		d.W.Drive.SetLowestPrice(16000)
	end
	lead.W.Drive.opts().autoPublic, helper.W.Drive.opts().autoPublic = true, false
	ok(lead.W.Drive.SetOpen(true), "leader open")
	ok(helper.W.Drive.SetOpen(true), "helper open")
	lead.W.Drive.SetBookOwn(helper.W.myKey, true) -- (2.9.6: the helper is the player's own window, marked on the Crew page)
	w:advance(3)
	local function heard(text, who, guid)
		w:addBot(who, { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
		helper:fire("CHAT_MSG_CHANNEL", text, who, "", "Trade - City", "", "", 0, 2, "Trade", 0, 1, guid)
		w:advance(3)
	end
	heard("wtb summon to uc 1g 70s", "Dee Relay", "Player-1-0021")
	local lc = lead.W.Drive.customers[key("Dee Relay")]
	ok(lc ~= nil, "the leader has the rider")
	eq(lc and lc.price, 17000, "the leader's ride is at their price")
	eq(lc and lc.agreed, 17000, "and keeps the deal")
	eq(invitesTo(w, "Dee Relay"), 1, "the leader invites")
	noNormalPrice(heardBy(w, "Dee Relay"), "what they were whispered")
	heard("wtb summon to uc 1g 50s", "Low Relay", "Player-1-0022")
	eq(lead.W.Drive.customers[key("Low Relay")], nil, "below the lowest: the helper passed nothing on")
	eq(invitesTo(w, "Low Relay"), 0, "nobody invited")
	T.clean(w)
end)

test("accept lower 12: an asker with Wuber who books in the app is charged the agreed price", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	local r = T.rider(w)
	T.settle(w)
	local DR = d.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, false
	DR.SetOpt("skipLowOffers", false)
	DR.char().price = GOLD
	DR.SetLowestPrice(16000)
	T.goOnline(d)
	w:chatFrom(T.TESTCHAR, "wtb summon to uc 1g 70s", "CHANNEL", "Trade", (r.player and r.player.faction) or "Horde")
	w:advance(1)
	local c = DR.customers[key(T.TESTCHAR)]
	eq(c and c.agreed, 17000, "the deal is on the lead")
	local ride = r.W.RequestRide("anita lift")
	ok(ride, "a ride booked in the app")
	w:advance(3)
	c = DR.customers[key(T.TESTCHAR)]
	eq(c and c.price, 17000, "the driver bills their price")
	eq(c and c.wuberPrice, 17000, "the app ride is at their price")
	local acc = T.msgs(w, "A", T.ANITA)
	local fields = acc[#acc] and T.fields(acc[#acc]) or {}
	local named = false
	for _, v in ipairs(fields) do if v == "17000" then named = true end ok(v ~= tostring(GOLD), "the accept never carries my price") end
	ok(named, "the accept message carries their price")
	T.clean(w)
end)

test("accept lower 13: saved data: old data has no lowest price (as today); the deal is saved with the queue", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", saved = { Wuber = { drive = { opts = { skipLowOffers = false } } } } })
	T.settle(w)
	local DR = a.W.Drive
	eq(DR.char().lowestPrice, nil, "no lowest price in old data")
	eq(DR.LowestPrice("Undercity"), nil, "nothing in force")
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	DR.char().price = GOLD
	ok(DR.SetOpen(true), "open")
	w:advance(3)
	local f = (a.player and a.player.faction) or "Horde"
	local who = say(w, f, "wtb summon to uc 1g 70s")
	eq(DR.customers[key(who)] and DR.customers[key(who)].price, GOLD, "old data: answered at my price, as today")
	T.clean(w)
	local w2, a2, DR2, f2 = openDriver()
	local who2 = say(w2, f2, "wtb summon to uc 1g 70s")
	DR2.customers[key(who2)].state = "joined" -- (the queue saves riders in the group or still queued)
	DR2.Snapshot()
	local q = DR2.char().queue
	local saved
	for _, s in ipairs(q and q.list or {}) do if s.key == key(who2) then saved = s end end
	ok(saved ~= nil, "the rider is saved")
	eq(saved and saved.agreed, 17000, "with the deal")
	eq(saved and saved.price, 17000, "and their fare")
	T.clean(w2)
end)

test("accept lower 14: Settings, Driving: the Lowest price I accept row, the one place for it: never greyed", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("driving")
	w:advance(1)
	local fld = d.W.UI.settings.controls["drive.lowestPrice"]
	ok(fld ~= nil, "the field exists")
	if fld then
		local row = fld:GetParent()
		eq(row.label and row.label:GetText(), "Lowest price I accept", "exact row label")
		ok(not fld.disabled, "usable at once (3.0.0: a price typed here needs no switch first)")
		fld.edit:SetFocus() fld.edit:SetText("1g 20s") fld.edit:ClearFocus()
		w:advance(1)
		eq(d.W.Char().lowestPrice, 12000, "saved")
		eq(d.W.Drive.opts().skipLowOffers, false, "and counted: lower offers are no longer all skipped")
		d.W.Drive.SetOpt("skipLowOffers", false)
		d.W.Fire("SETTINGS", "drive.skipLowOffers")
		w:advance(1)
		ok(not fld.disabled, "usable with the skip switch off")
		d.W.Drive.SetLowestPrice(17000)
		fld:Sync()
		eq(fld:Text(), "1g 70s", "shows the money like the price")
		d.W.Drive.SetLowestPrice(nil)
		fld:Sync()
		eq(fld:Text(), "", "empty when off")
	end
	T.clean(w)
end)
