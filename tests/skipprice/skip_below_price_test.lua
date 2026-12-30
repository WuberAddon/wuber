-- Skip requests that offer less than my price: a public line that names a price under the driver's own is not invited,
-- not whispered and not passed on by a helper; no price, or a price at or above, behaves as before.
-- (A portal line that names any price is no request today, see portal 9, so the portal path is only reached by
-- the word free, or by no price at all. A tip is extra money and is never a price.)
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function invitesTo(w, name)
	local n, k = 0, key(name)
	for _, inv in ipairs(w.invites) do
		if key(inv.to) == k then n = n + 1 end
	end
	return n
end

local function openDriver(price, on)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	if on == false then DR.SetOpt("skipLowOffers", false) end
	if price then DR.char().price = price end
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

-- what the driver did about one line: invites plus automatic whispers, in a fresh world
local function outcome(line, price, on)
	local w, a, DR, f = openDriver(price, on)
	local who = say(w, f, line)
	local n = invitesTo(w, who) + #w:whispersTo(who, "reply")
	local skipped = DR.lastLowSkip
	T.clean(w)
	return n, skipped
end

local GOLD = 10000

test("skip price 1: the stated price is read in the common forms", function()
	local w, a, DR = openDriver()
	local cases = {
		{ "lf port uc 70s", 7000 }, { "lf port uc 70 s", 7000 }, { "lf port uc 70 silver", 7000 }, { "lf port uc 1g", GOLD },
		{ "lf port uc 1 gold", GOLD }, { "lf port uc 1g50s", 15000 }, { "lf port uc 1g 50s", 15000 }, { "lf port uc 5g", 50000 },
		{ "lf port uc 1.5g", 15000 }, { "lf port uc 50c", 50 }, { "lf port uc free", 0 }, { "lf port uc tip 2g", 20000 },
		{ "lf port uc 70s.", 7000 },
	}
	for _, c in ipairs(cases) do eq(DR.OfferedPrice(c[1]), c[2], c[1]) end
	eq(DR.OfferedPrice("lf port uc"), nil, "no price")
	eq(DR.OfferedPrice("lf port uc tip"), nil, "tip alone: no price")
	eq(DR.OfferedPrice("lf port uc will tip"), nil, "will tip: no price")
	eq(DR.OfferedPrice("lf port uc 70s + tip"), 7000, "70s + tip: 70s")
	eq(DR.OfferedPrice("lf port uc 70"), nil, "a bare number is no price")
	eq(DR.OfferedPrice("lf port uc 70sec"), nil, "a word is no unit")
	eq(DR.OfferedPrice("lf port uc in 30s"), nil, "a time is no price")
	T.clean(w)
end)

test("skip price 2: several prices in one line", function()
	local w, a, DR = openDriver()
	eq(DR.OfferedPrice("lf port uc 2g paying 2g"), 2 * GOLD, "the same price twice")
	eq(DR.OfferedPrice("lf port uc 70s, paying 2g"), 2 * GOLD, "the one next to paying")
	eq(DR.OfferedPrice("lf port uc 5s or 1g"), nil, "cannot be told: no price")
	T.clean(w)
	eq(DR.OfferedPrice("wtb summon to uc 5s, 1g"), nil, "two prices, no marker: none")
	eq((outcome("wtb summon to uc 5s, 1g", GOLD)), 1, "cannot be told: answered as today")
	eq((outcome("wtb summon to uc 70s paying 50c", GOLD)), 0, "paying 50c: skipped")
	eq((outcome("wtb summon to uc 50c, paying 2g", GOLD)), 1, "paying 2g: answered")
end)

test("skip price 3: below the price is skipped (summon path)", function()
	for _, line in ipairs({ "wtb summon to uc 70s", "wtb summon to uc 50c", "wtb summon to uc free", "lf summon uc 99s pls", "wtb summon to uc 0g50s" }) do
		local n, skipped = outcome(line, GOLD)
		eq(n, 0, line .. ": no invite, no whisper")
		ok(skipped ~= nil and skipped.price == GOLD, line .. ": the skip is kept for the log")
	end
	local _, skipped = outcome("wtb summon to uc 70s", GOLD)
	eq(skipped and skipped.offered, 7000, "what was offered")
	local w, a, DR, f = openDriver(GOLD)
	local who = say(w, f, "wtb summon to uc 70s")
	eq(DR.customers[key(who)], nil, "not even a lead")
	T.clean(w)
end)

test("skip price 4: at or above the price, or no price, is answered as today (summon path)", function()
	for _, line in ipairs({ "wtb summon to uc", "wtb summon to uc 1g", "wtb summon to uc 2g", "wtb summon to uc 70", "wtb summon to uc 1g50s", "wtb summon to uc 100s" }) do
		eq((outcome(line, GOLD)), 1, line .. ": invited")
	end
end)

test("skip price 5: portal path: no price is answered, free is skipped, a tip alone is answered, a priced portal line stays no request", function()
	eq((outcome("lf port uc", GOLD)), 2, "lf port uc: invited and whispered")
	eq((outcome("lf port uc 70", GOLD)), 2, "a bare number: invited and whispered")
	eq((outcome("lf port uc free", GOLD)), 0, "free: skipped")
	eq((outcome("lf port uc tip", GOLD)), 2, "tip alone: invited and whispered")
	eq((outcome("lf port uc will tip", GOLD)), 2, "will tip: invited and whispered")
	eq((outcome("lf port uc 70s + tip", GOLD)), 0, "70s + tip: skipped for 70s")
	eq((outcome("wtb summon to uc 70s + tip", GOLD)), 0, "summon 70s + tip: skipped for 70s")
	eq((outcome("wtb summon to uc will tip", GOLD)), 1, "summon will tip: invited")
	eq((outcome("lf port uc 70s", GOLD)), 0, "70s: no answer (a price in a portal line is no request, as before)")
	eq((outcome("lf port uc 1g", GOLD)), 0, "1g: no answer, as before")
	eq((outcome("lf port uc free", GOLD, false)), 1, "switch off: free is answered: (3.0.0) told the price, not invited yet")
end)

test("skip price 6: nothing is below a price of 0 copper", function()
	local w, a, DR = openDriver()
	DR.PriceFor = function() return 0 end
	eq(DR.OfferBelowPrice("lf port uc free", "Undercity"), false, "price 0: nothing is below it")
	T.clean(w)
end)

test("skip price 7: the setting off answers whatever the price; (3.0.0) a lower offer hears the price before the invite", function()
	for _, line in ipairs({ "wtb summon to uc 70s", "wtb summon to uc 50c" }) do
		local w, a, DR, f = openDriver(GOLD, false)
		local who = say(w, f, line)
		eq(invitesTo(w, who), 0, line .. ": no invite at a price they did not offer")
		local c = DR.customers[key(who)]
		eq(c and c.state, "lead", line .. ": answered: a lead with the switch off")
		eq(DR.HeldForPrice(c), nil, line .. ": who was told the price")
		T.clean(w)
	end
	-- "free" is no clear request for Careful (a lead at most): with the switch off it still waits as a lead
	local w, a, DR, f = openDriver(GOLD, false)
	local who = say(w, f, "wtb summon to uc free")
	ok(DR.customers[key(who)] ~= nil, "free: a lead with the switch off")
	T.clean(w)
	w, a, DR, f = openDriver(GOLD, true)
	who = say(w, f, "wtb summon to uc free")
	eq(DR.customers[key(who)], nil, "free: not even a lead with the switch on")
	T.clean(w)
end)

test("skip price 8: the price compared is the driver's price now (one price for every place)", function()
	eq((outcome("wtb summon to uc 1g 70s", 15000)), 1, "1g 70s is above a 1g 50s price")
	eq((outcome("wtb summon to uc 70s", GOLD)), 0, "70s is below a 1g price")
	eq((outcome("wtb summon to uc 1g 70s", 17000)), 1, "1g 70s equals a 1g 70s price")
	eq((outcome("wtb summon to uc 1g 69s", 17000)), 0, "1g 69s is below a 1g 70s price")
end)

test("skip price 9: a seller's line is no request and no price", function()
	local w, a, DR, f = openDriver(GOLD)
	local who = say(w, f, "WTS summons to uc 70s")
	eq(invitesTo(w, who) + #w:whispersTo(who, "reply"), 0, "a sell offer is ignored as before")
	eq(DR.lastLowSkip, nil, "and never read for a price")
	T.clean(w)
end)

test("skip price 10: the helper does not relay a below-price ask", function()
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
		d.W.Drive.char().price = GOLD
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
	heard("lf port uc free", "Lowa Relay", "Player-1-0011")
	eq(invitesTo(w, "Lowa Relay"), 0, "below price: the leader invites nobody")
	eq(#w:whispersTo("Lowa Relay", "reply"), 0, "below price: nobody whispers")
	eq(lead.W.Drive.customers[key("Lowa Relay")], nil, "the helper passed nothing on")
	heard("lf port uc", "Higha Relay", "Player-1-0012")
	eq(invitesTo(w, "Higha Relay"), 1, "with no price the relay works as before")
	T.clean(w)
end)

test("skip price 11: on for saved data without the key, a saved off stays off", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", saved = { Wuber = { drive = { opts = { autoReply = true } } } } })
	T.settle(w)
	eq(a.W.Drive.OPT_DEFAULTS.skipLowOffers, true, "default on")
	eq(a.W.Drive.opts().skipLowOffers, true, "an old db without the key gets on")
	local b = T.driver(w, T.BOB, { spot = "Undercity", saved = { Wuber = { drive = { opts = { skipLowOffers = false } } } } })
	T.settle(w)
	eq(b.W.Drive.opts().skipLowOffers, false, "a saved off stays off")
	T.clean(w)
end)

test("skip price 12: Settings, Driving: on by default without a row; switched off, its row stands with its words", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("driving")
	w:advance(1)
	local sw = d.W.UI.settings.controls["drive.skipLowOffers"]
	ok(sw == nil or not T.H.visible(sw), "no row while it is on: the row of the lowest price says it")
	d.W.Drive.SetOpt("skipLowOffers", false)
	w:advance(1)
	sw = d.W.UI.settings.controls["drive.skipLowOffers"]
	ok(sw ~= nil, "the control exists")
	if sw then
		eq(sw.on, false, "off, as saved")
		d.W.Drive.SetOpt("skipLowOffers", true)
		w:advance(1)
		eq(sw.on, true, "on again")
		local row = sw.row or sw:GetParent()
		eq(row.label:GetText(), "Skip requests that offer less than my price", "exact row label")
		d.W.Drive.SetOpt("skipLowOffers", false)
		w:advance(1)
		eq(d.W.Drive.opts().skipLowOffers, false, "the option follows")
	end
	T.clean(w)
end)
