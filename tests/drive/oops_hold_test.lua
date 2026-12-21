-- Issue #862: a Mage selling portals was invited, the driver pressed "Oops, wrong invite", and the same line
-- invited them again. Oops now holds that player ("don't serve again until", Drive.Book); a Mage's advert is no
-- ride request at all. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, MAGE = "Ana Smith", "Mira Frost"
local LINE = "-- Ports to UC from ORG -- For Tips!"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function setup()
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 10 })
	w:addBot(MAGE, { spot = "Orgrimmar", class = "MAGE", acceptsInvites = false })
	w:advance(15)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic, DR.opts().answerPortals = true, true, true, true
	ok(DR.SetOpen(true), "open")
	w:advance(3)
	return w, a, DR
end

local seq = 0
local function say(w, a, text, name)
	seq = seq + 1
	a:fire("CHAT_MSG_CHANNEL", text, name or MAGE, "", "Trade - City", "", "", 0, 2, "Trade", 0, seq, "Player-1-0862")
	w:advance(3)
end

local function invitesTo(w, name)
	local n = 0
	for _, i in ipairs(w.invites) do if key(i.to) == key(name or MAGE) then n = n + 1 end end
	return n
end

-- A line a rider would write, from a player who turns out not to want a ride
local ASK = "portal to UC pls"

-- the wrong invite, then Oops, then the row is gone (declined, timed out or removed by the Oops step)
local function wrongInviteThenOops(w, a, DR, line)
	say(w, a, line)
	eq(invitesTo(w), 1, "Wuber invites on the first line")
	local c = DR.customers[key(MAGE)]
	ok(c, "they are on the list")
	eq(DR.Oops(c), true, "Oops")
	w:advance(5)
	DR.Remove(DR.customers[key(MAGE)], "drop")
	w:advance(90)
end

test("862: after Oops the same player is not invited or whispered again, on the same line or a near one", function()
	local w, a, DR = setup()
	wrongInviteThenOops(w, a, DR, ASK)
	local whispers = #w:whispersTo(MAGE)
	say(w, a, ASK)
	say(w, a, "Portal to UC please")
	say(w, a, "WTB summon to Undercity")
	eq(invitesTo(w), 1, "no second invite")
	eq(#w:whispersTo(MAGE), whispers, "no auto reply either")
	ok(DR.ServeHold(MAGE), "held: the driver sees it and can lift it")
	eq(DR.customers[key(MAGE)] and DR.customers[key(MAGE)].state, "lead", "listed for the driver to decide")
end)

test("862: the words marked wrong invite nobody else by themselves", function()
	local w, a, DR = setup()
	wrongInviteThenOops(w, a, DR, ASK)
	w:addBot("Other Person", { spot = "Orgrimmar", acceptsInvites = false })
	say(w, a, ASK, "Other Person")
	eq(invitesTo(w, "Other Person"), 0, "the marked words stay a lead")
end)

test("862: an invite by hand still works after Oops and clears the hold", function()
	local w, a, DR = setup()
	wrongInviteThenOops(w, a, DR, ASK)
	say(w, a, ASK)
	local lead = DR.customers[key(MAGE)]
	ok(lead, "a lead")
	DR.Invite(lead)
	w:advance(5)
	eq(invitesTo(w), 2, "the click invites")
	eq(DR.ServeHold(MAGE), nil, "and lifts the hold")
end)

test("862: an invite by hand leaves a hold the driver set themselves", function()
	local w, a, DR = setup()
	DR.SetServeHold(MAGE, true)
	say(w, a, ASK)
	local lead = DR.customers[key(MAGE)]
	ok(lead, "a lead")
	DR.Invite(lead)
	w:advance(5)
	eq(invitesTo(w), 1, "the click invites")
	ok(DR.ServeHold(MAGE), "the driver's own hold stays")
end)

test("862: a Mage's advert from the report is no ride request", function()
	local w, a, DR = setup()
	say(w, a, LINE)
	say(w, a, LINE)
	eq(invitesTo(w), 0, "not invited")
	eq(#w:whispersTo(MAGE), 0, "not whispered")
	eq(DR.customers[key(MAGE)], nil, "not listed")
end)

-- "%1$s" is the city the driver serves, "%2$s" another one
local ADVERTS = {
	"-- Ports to %s from %s -- For Tips!",
	"Ports to %s from %s for tips",
	"portal to %s for tips",
	"WTS port to %s",
	"WTS portals %s %s TB",
	"selling ports to %s, tips welcome",
	"Portals for tips! %s",
	"Portals up %s, tips appreciated",
	"port service to %s",
	"Ports to %s from %s",
	"-- Ports to %s from %s --",
	"Portals to %s from %s",
	"ports from %2$s to %1$s",
}
-- buyers, and lines with no seller word: read as in 2.6.5
local ASKS = {
	"portal to %s",
	"Portals to %s",
	"port to %s from %2$s",
	"WTB ports to %s from %2$s",
	"LF ports to %s from %2$s",
	"need ports to %s from %2$s",
	"anyone doing ports to %s from %2$s",
	"can someone do ports to %s from %2$s",
	"ports to %s from %2$s pls",
	"ports to %s from %2$s?",
	"ports to %s",
	"WTB port to %s",
	"wtb portal %s",
	"LF port %s",
	"need a port to %s pls",
	"port to %s pls",
	"LF portals to %s",
	"anyone port %s?",
	"can i get a port to %s for tips?",
	"can you port me to %s, tips",
	"anyone doing portals to %s?",
}
-- "port from X to Y" was never read by the portal path in 2.6.5 (the careful gate reads it): no seller word either
local FROM_TO = {
	"port from %2$s to %1$s",
	"anyone port from %2$s to %1$s?",
}
local CITIES = {
	Horde = { { "Orgrimmar", "UC" }, { "Undercity", "Org" }, { "Thunder Bluff", "Org", "TB" } },
	Alliance = { { "Stormwind", "IF" }, { "Ironforge", "SW" }, { "Darnassus", "SW" } },
}

local function fill(f, city, other)
	return (f:gsub("%%(%d)%$s", function(n) return n == "1" and city or other end):format(city, other))
end

for faction, cities in pairs(CITIES) do
	test("862: " .. faction .. " cities: only a seller word drops a line, buyers are still read", function()
		local w = H.NewWorld({})
		local a = w:addClient(ANA, { spot = cities[1][1], class = "WARLOCK", faction = faction, shards = 10 })
		w:advance(15)
		local DR = a.W.Drive
		for _, c in ipairs(cities) do
			if not pcall(w.move, w, ANA, c[1]) then
				w:placePlayer(w:player(ANA), { mapID = 1457, x = 0.5, y = 0.5, zone = c[1], sub = "" })
			end
			w:advance(1)
			DR.SetDest(c[1])
			local said = c[3] or c[1] -- "LF port Thunder Bluff" (two words after "port") was not read in 2.6.5 either
			ok(DR.SetOpen(true), "open " .. c[1])
			w:advance(3)
			for _, f in ipairs(ADVERTS) do
				local line = fill(f, said, c[2])
				eq(DR.PortalAsk(line), nil, line)
			end
			for _, f in ipairs(ASKS) do
				local line = fill(f, said, c[2])
				eq(DR.PortalAsk(line), c[1], line)
			end
			for _, f in ipairs(FROM_TO) do
				local line = fill(f, said, c[2])
				local place, why = DR.PortalAsk(line)
				eq(place, nil, line)
				eq(why, "no portal word", line)
			end
		end
	end)
end

-- The maintainer's own examples (14 Dec), each way
test("862: the plural advert shape is a seller's, a singular or asking line is a buyer's", function()
	local _, _, DR = setup()
	for _, line in ipairs({ "Ports to UC from ORG", "-- Ports to UC from ORG --", "Portals to TB from Org",
		"ports from org to uc" }) do
		eq(DR.PortalSeller(line), true, line)
		eq(DR.PortalAsk(line), nil, line)
	end
	for _, line in ipairs({ "port from uc to org", "anyone port from UC to Org?", "WTB port to UC", "LF port uc",
		"need a port to UC pls", "wtb portal org", "wtb ports to UC from org", "lf ports from org to uc",
		"lfm ports to UC from org", "need ports to UC from org", "anyone ports from org to uc",
		"can someone do ports to UC from org", "ports to UC from org pls", "ports to UC from org?" }) do
		eq(DR.PortalSeller(line), false, line)
	end
	for _, line in ipairs({ "WTB port to UC", "LF port uc", "need a port to UC pls" }) do
		eq(DR.PortalAsk(line), "Undercity", line)
	end
end)

-- docs/corpus-270: the labelled chat lines. The seller rule drops no BUYER line.
test("862: the corpus: no BUYER line is taken for a seller's", function()
	local _, _, DR = setup()
	local f = assert(io.open("docs/corpus-270/portal-lines.tsv", "rb"))
	local buyers, sellers, caught = 0, 0, 0
	for row in f:lines() do
		local line, label = row:match("^([^\t]*)\t([^\t]*)\t")
		if label == "BUYER" then
			buyers = buyers + 1
			eq(DR.PortalSeller(line), false, line)
		elseif label == "SELLER" then
			sellers = sellers + 1
			if DR.PortalSeller(line) then caught = caught + 1 end
			eq(DR.PortalAsk(line), nil, "a seller's line is no portal request: " .. line)
		end
	end
	f:close()
	eq(buyers, 122, "BUYER lines read")
	eq(sellers, 114, "SELLER lines read")
	eq(caught, 14, "SELLER lines the rule reads")
end)

test("862: a tips advert saying \"me\" is still a seller's, a buyer saying \"me\" is not", function()
	local _, _, DR = setup()
	for _, line in ipairs({ "-- Ports to UC from ORG -- For Tips! ask me", "-- Ports to UC from ORG -- For Tips! hit me up" }) do
		eq(DR.PortalSeller(line), true, line)
		eq(DR.PortalAsk(line), nil, line)
	end
	for _, line in ipairs({ "portal me to UC, tips", "port me to UC from org, tips", "can you port me to UC, tips" }) do
		eq(DR.PortalSeller(line), false, line)
	end
end)

test("862: seller lines invite, whisper and list nobody", function()
	local w, a, DR = setup()
	for _, line in ipairs({ LINE, "WTS portals Org UC TB", "selling ports, tips welcome",
		"Ports to UC from ORG for tips", "port from uc to org for tips", "Ports to UC from ORG",
		"-- Ports to UC from ORG --", "ports from org to uc", "-- Ports to UC from ORG -- For Tips! ask me",
		"-- Ports to UC from ORG -- For Tips! hit me up" }) do
		say(w, a, line)
		eq(invitesTo(w), 0, "not invited: " .. line)
		eq(#w:whispersTo(MAGE), 0, "not whispered: " .. line)
		eq(DR.customers[key(MAGE)], nil, "not listed: " .. line)
	end
end)

test("862: a buyer's portal line is still invited", function()
	for _, line in ipairs({ "WTB port to UC", "LF port uc", "need a port to UC pls", "port to UC from ORG" }) do
		local w, a = setup()
		say(w, a, line)
		eq(invitesTo(w), 1, "invited: " .. line)
	end
end)

-- Lifting the hold Oops made lifts Oops's memory of the player too: a card with no hold blocks nothing. The words
-- marked wrong stay marked, so each rider below comes back with other words.
local NEW_LINE = "need summon to Undercity please"

local LIFTS = {
	["an invite by hand"] = function(w, a, DR)
		say(w, a, ASK)
		DR.Invite(DR.customers[key(MAGE)])
		w:advance(5)
	end,
	["Lift on the customer card"] = function(_, _, DR)
		DR.SetServeHold(MAGE, false)
	end,
	["the 30 days running out"] = function(w, _, DR)
		local b = DR.db.book
		b.hold[key(MAGE)] = 1 -- the hold's date is long past
	end,
}

for how, lift in pairs(LIFTS) do
	for _, reload in ipairs({ false, true }) do
		test("862: after " .. how .. (reload and " and a /reload" or "") .. " the player is served again", function()
			local w, a, DR = setup()
			wrongInviteThenOops(w, a, DR, ASK)
			if reload then
				a = w:reload(a)
				w:advance(5)
				DR = a.W.Drive
				ok(DR.SetOpen(true), "open again")
				w:advance(3)
			end
			lift(w, a, DR)
			if reload then
				a = w:reload(a)
				w:advance(5)
				DR = a.W.Drive
				ok(DR.SetOpen(true), "open again")
				w:advance(3)
			end
			if DR.customers[key(MAGE)] then DR.Remove(DR.customers[key(MAGE)], "drop") end
			w:advance(90)
			local before, whispers = invitesTo(w), #w:whispersTo(MAGE)
			say(w, a, NEW_LINE)
			eq(DR.ServeHold(MAGE), nil, "no hold on the card")
			eq(invitesTo(w), before + 1, "invited by itself again")
			ok(#w:whispersTo(MAGE) >= whispers, "whisper count never falls")
		end)
	end
end

-- The clearest real request there is: the held player books through their own Wuber (Drive.Net's onRequest).
for _, reload in ipairs({ false, true }) do
	test("862: a held player who asks through their own Wuber" .. (reload and " after a /reload" or "") ..
		" lifts the hold and is taken", function()
		local w = H.NewWorld({})
		local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 10 })
		local r = w:addClient(MAGE, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
		w:advance(15)
		local DR = a.W.Drive
		DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
		ok(DR.SetOpen(true), "open")
		w:advance(3)
		wrongInviteThenOops(w, a, DR, ASK)
		ok(DR.ServeHold(MAGE), "control: held")
		if reload then
			a = w:reload(a)
			w:advance(5)
			DR = a.W.Drive
			ok(DR.SetOpen(true), "open again")
			w:advance(10)
			ok(DR.ServeHold(MAGE), "control: still held")
		end
		local declined = {}
		local decline = a.W.DeclineRequest
		a.W.DeclineRequest = function(id, reason, ...)
			declined[#declined + 1] = reason
			return decline(id, reason, ...)
		end
		ok(r.W.RequestRide(key(ANA)), "requested")
		w:advance(9)
		eq(table.concat(declined, ","), "", "not declined")
		eq(DR.ServeHold(MAGE), nil, "the hold is lifted")
		local c = DR.customers[key(MAGE)]
		ok(c and c.wuberRide, "the Wuber ride is taken")
		ok(c.state ~= "lead", "a rider, not a lead")
	end)
end

-- The wrong invite is often declined too: that is no "left early" against the same player's own booking.
test("862: a held player who declined the wrong invite is taken when they ask through Wuber", function()
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 10 })
	local r = w:addClient(MAGE, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:advance(15)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	ok(DR.SetOpen(true), "open")
	w:advance(3)
	say(w, a, ASK)
	eq(invitesTo(w), 1, "invited")
	eq(DR.Oops(DR.customers[key(MAGE)]), true, "Oops")
	r.env.DeclineGroup()
	w:advance(90)
	ok(r.W.RequestRide(key(ANA)), "requested")
	w:advance(9)
	eq(DR.ServeHold(MAGE), nil, "the hold is lifted")
	local c = DR.customers[key(MAGE)]
	ok(c and c.wuberRide, "the Wuber ride is taken")
end)

test("862: a request through Wuber leaves a hold the driver set themselves", function()
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 10 })
	local r = w:addClient(MAGE, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:advance(15)
	local DR = a.W.Drive
	DR.SetServeHold(MAGE, true)
	ok(DR.SetOpen(true), "open")
	w:advance(10)
	ok(r.W.RequestRide(key(ANA)), "requested")
	w:advance(9)
	ok(DR.ServeHold(MAGE), "the driver's own hold stays")
	local c = DR.customers[key(MAGE)]
	ok(not (c and c.wuberRide), "no ride taken")
end)

test("862: after a lifted hold a portal line is answered again", function()
	local w, a, DR = setup()
	wrongInviteThenOops(w, a, DR, ASK)
	DR.SetServeHold(MAGE, false)
	eq(DR.OopsPortal("WTB port to UC", MAGE, "ignore", nil, "Undercity"), "ignore", "the player is no longer marked")
	eq(select(2, DR.OopsPortal(ASK, MAGE, "ignore", nil, "Undercity")), "you marked these words as a wrong invite",
		"the words stay marked")
end)

test("862: Lift then Oops again holds them again", function()
	local w, a, DR = setup()
	wrongInviteThenOops(w, a, DR, ASK)
	DR.SetServeHold(MAGE, false)
	say(w, a, NEW_LINE)
	eq(DR.Oops(DR.customers[key(MAGE)]), true, "Oops again")
	ok(DR.ServeHold(MAGE), "held")
	eq(select(2, DR.OopsPortal("WTB port to UC", MAGE, "ignore", nil, "Undercity")),
		"you marked this player's invite as wrong", "marked again")
end)

-- 2.6.5 saved an Oops as a mark alone: no hold, so no "Lift" on the card and a hand invite cleared nothing.
-- At login each mark gets the hold a new Oops sets.
local DAY = 86400

-- a 2.6.5 WuberDB, then a /reload into this version
local function upgraded(players)
	local w, a, DR = setup()
	local norm = DR.Norm(ASK)
	DR.db.oops = { players = players(a), lines = { [norm] = 5000.5 }, log = { { text = ASK, at = 5000.5 } } }
	a = w:reload(a)
	w:advance(5)
	DR = a.W.Drive
	ok(DR.SetOpen(true), "open again")
	w:advance(3)
	return w, a, DR
end

-- 2.6.5 stamped a mark with the game's uptime clock, which is no date
local function uptimeMark() return { [key(MAGE)] = 5000.5 } end

test("862: a 2.6.5 mark gets a hold at login, on the card and over the portal path", function()
	local w, a, DR = upgraded(uptimeMark)
	local till = DR.ServeHold(MAGE)
	ok(till, "held")
	ok(math.abs(till - (a.env.time() + DR.BOOK.HOLD_DAYS * DAY)) < 60, "30 days from now")
	say(w, a, "WTB port to UC")
	eq(invitesTo(w), 0, "not invited")
end)

test("862: a 2.6.5 mark with a saved date is held from that date, an old one is gone", function()
	local at
	local _, _, DR = upgraded(function(a)
		at = a.env.time() - 10 * DAY
		return { [key(MAGE)] = at, ["old mark"] = a.env.time() - 40 * DAY }
	end)
	eq(DR.ServeHold(MAGE), at + DR.BOOK.HOLD_DAYS * DAY, "counted from the mark")
	eq(DR.ServeHold("Old Mark"), nil, "run out")
	eq(DR.db.oops.players["old mark"], nil, "and unmarked")
end)

test("862: a hold the driver set themselves stays theirs for a marked player", function()
	local _, _, DR = upgraded(function(a)
		a.W.Drive.SetServeHold(MAGE, true)
		return uptimeMark()
	end)
	DR.LiftOopsHold(MAGE)
	ok(DR.ServeHold(MAGE), "a hand invite does not lift it")
end)

for how, lift in pairs(LIFTS) do
	test("862: after " .. how .. " a 2.6.5 marked player is served again", function()
		local w, a, DR = upgraded(uptimeMark)
		lift(w, a, DR)
		if DR.customers[key(MAGE)] then DR.Remove(DR.customers[key(MAGE)], "drop") end
		w:advance(90)
		local before = invitesTo(w)
		say(w, a, NEW_LINE)
		eq(DR.ServeHold(MAGE), nil, "no hold on the card")
		eq(invitesTo(w), before + 1, "invited by itself again")
	end)
end

-- The driver's own hold and an Oops's hold are kept apart: only Oops's is lifted by an invite by hand.
local function oopsMark(DR) return (DR.db.book.oopsHold or {})[key(MAGE)] end

-- the player's next line is a lead (held), and the driver invites them by hand
local function handInvite(w, a, DR)
	if DR.customers[key(MAGE)] then DR.Remove(DR.customers[key(MAGE)], "drop") end
	w:advance(90)
	local before = invitesTo(w)
	say(w, a, NEW_LINE)
	local lead = DR.customers[key(MAGE)]
	eq(lead and lead.state, "lead", "listed for the driver to decide")
	eq(invitesTo(w), before, "not invited by itself")
	DR.Invite(lead)
	w:advance(5)
	eq(invitesTo(w), before + 1, "the click invites")
end

test("862: Oops on a player the driver already holds leaves the hold the driver's", function()
	local w, a, DR = setup()
	say(w, a, ASK)
	eq(invitesTo(w), 1, "invited by itself")
	DR.SetServeHold(MAGE, true)
	eq(DR.Oops(DR.customers[key(MAGE)]), true, "Oops")
	w:advance(5)
	eq(oopsMark(DR), nil, "not marked as Oops's hold")
	handInvite(w, a, DR)
	ok(DR.ServeHold(MAGE), "the driver's hold stays")
end)

test("862: an Oops hold that ran out leaves no mark in the book", function()
	local w, a, DR = setup()
	wrongInviteThenOops(w, a, DR, ASK)
	eq(oopsMark(DR), true, "control: Oops's hold")
	w:skipRealClock((DR.BOOK.HOLD_DAYS + 1) * DAY)
	eq(DR.ServeHold(MAGE), nil, "run out")
	eq(oopsMark(DR), nil, "no mark left behind")
	DR.SetServeHold(MAGE, true)
	handInvite(w, a, DR)
	ok(DR.ServeHold(MAGE), "the driver's later hold stays")
end)

test("862: a hold the driver sets while an Oops hold runs is the driver's", function()
	local w, a, DR = setup()
	wrongInviteThenOops(w, a, DR, ASK)
	eq(oopsMark(DR), true, "control: Oops's hold")
	DR.SetServeHold(MAGE, true)
	handInvite(w, a, DR)
	ok(DR.ServeHold(MAGE), "the driver's hold stays")
end)

test("862: a held player's plain whisper lifts nothing, a request from their Wuber app does", function()
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 10 })
	local r = w:addClient(MAGE, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:advance(15)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	ok(DR.SetOpen(true), "open")
	w:advance(3)
	wrongInviteThenOops(w, a, DR, ASK)
	w:botWhisper(MAGE, a, "summon pls")
	w:advance(9)
	ok(DR.ServeHold(MAGE), "still held")
	eq(invitesTo(w), 1, "nobody is invited")
	eq(DR.customers[key(MAGE)] and DR.customers[key(MAGE)].state, "lead", "listed for the driver to decide")
	ok(r.W.RequestRide(key(ANA)), "requested")
	w:advance(9)
	eq(DR.ServeHold(MAGE), nil, "the app request lifts the hold")
	ok(DR.customers[key(MAGE)] and DR.customers[key(MAGE)].wuberRide, "and the ride is taken")
end)

-- A crew window passes on what it hears ("relay"). That is neither the driver's hand nor the player's own app.
test("862: a held player heard by a crew window stays held on the driver's window", function()
	local BEA = "Bea Reed"
	local function crewSaved(me, captain, other)
		return { Wuber = { chars = { [me:lower()] = { crew = { { name = other, role = "lock", app = true } },
			captain = captain, wizard = true } } } }
	end
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 10, saved = crewSaved(ANA, "", BEA) })
	local b = w:addClient(BEA, { spot = "Undercity", class = "WARLOCK", shards = 10, saved = crewSaved(BEA, ANA, ANA) })
	w:group({ ANA, BEA })
	w:addBot(MAGE, { spot = "Orgrimmar", class = "MAGE", acceptsInvites = false })
	w:advance(15)
	local DR = a.W.Drive
	ok(DR.SetOpen(true), "open")
	w:advance(3)
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	b.W.Drive.opts().watchPublic, b.W.Drive.opts().autoPublic = true, false
	wrongInviteThenOops(w, a, DR, ASK)
	eq(DR.customers[key(MAGE)], nil, "control: no row left on the driver's window")
	local before = invitesTo(w)
	say(w, b, NEW_LINE) -- only the crew window hears it
	eq(DR.customers[key(MAGE)] and DR.customers[key(MAGE)].state, "lead", "passed on, and listed for the driver to decide")
	ok(DR.ServeHold(MAGE), "still held")
	eq(invitesTo(w), before, "nobody is invited")
end)
