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

local ADVERTS = {
	"-- Ports to %s from %s -- For Tips!",
	"Portals to %s",
	"Ports to %s from %s",
	"portal to %s for tips",
	"WTS port to %s",
	"Portals for tips! %s",
}
local ASKS = {
	"portal to %s",
	"WTB port to %s",
	"port to %s pls",
	"LF portals to %s",
	"can i get a port to %s for tips?",
	"anyone doing portals to %s?",
}
local CITIES = {
	Horde = { { "Orgrimmar", "UC" }, { "Undercity", "Org" }, { "Thunder Bluff", "Org" } },
	Alliance = { { "Stormwind", "IF" }, { "Ironforge", "SW" }, { "Darnassus", "SW" } },
}

for faction, cities in pairs(CITIES) do
	test("862: " .. faction .. " cities: advert lines are no request, asking lines still are", function()
		local w = H.NewWorld({})
		local a = w:addClient(ANA, { spot = cities[1][1], class = "WARLOCK", faction = faction, shards = 10 })
		w:advance(15)
		local DR = a.W.Drive
		for _, c in ipairs(cities) do
			DR.SetDest(c[1])
			ok(DR.SetOpen(true), "open " .. c[1])
			w:advance(3)
			for _, f in ipairs(ADVERTS) do
				local line = f:format(c[1], c[2])
				eq(DR.PortalAsk(line), nil, line)
			end
			for _, f in ipairs(ASKS) do
				local line = f:format(c[1])
				eq(DR.PortalAsk(line), c[1], line)
			end
		end
	end)
end
