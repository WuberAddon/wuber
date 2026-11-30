-- Regulars (step 1): a rider who already had enough rides from this driver gets a lower price. The driver's own rule,
-- off unless set, computed from the driver's own earnings log; the price is kept like an accepted deal (c.agreed), so
-- every whisper, the due and the paid check use it. Nothing new is sent, shown or saved about the rider.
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

-- n finished rides for name, a day apart (so each counts as its own ride)
local function history(a, DR, name, n)
	local t0 = a.env.time()
	local l = DR.Log()
	for i = 1, n do
		l.rides[#l.rides + 1] = table.concat({ t0 - i * 86400, GOLD, name, "Undercity", "t", GOLD }, ",")
	end
end

local function say(w, faction, text, name)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = faction }) end
	w:chatFrom(name, text, "CHANNEL", "Trade", faction)
	w:advance(0.5)
	return name
end

test("regulars 1: off by default; the rule needs both numbers; stored within limits", function()
	local w, a, DR = openDriver()
	eq(DR.Regulars(), nil, "off by default")
	history(a, DR, "Pat Rider", 9)
	eq(DR.RegularPrice("Pat Rider", "Undercity"), nil, "no rule: no regular price")
	eq(DR.SetRegulars(3, 10).after, 3, "set")
	eq(DR.Regulars().off, 10, "ten percent")
	eq(DR.SetRegulars(3, 90).off, 50, "never more than half off")
	eq(DR.SetRegulars(0, 10), nil, "no rides needed: off")
	eq(DR.char().regulars, nil, "off leaves nothing saved")
	eq(DR.SetRegulars(3, nil), nil, "no percent: off")
	eq(DR.SetRegulars("x", 10), nil, "not a number: off")
	T.clean(w)
end)

test("regulars 2: the price for a regular, a newcomer, the floor and a rule that gives nothing", function()
	local w, a, DR = openDriver()
	DR.SetRegulars(3, 10)
	history(a, DR, "Pat Rider", 3)
	history(a, DR, "New Rider", 2)
	eq(DR.RegularPrice("Pat Rider", "Undercity"), 9000, "three rides: ten percent off 1g")
	eq(DR.RegularPrice("New Rider", "Undercity"), nil, "two rides: not yet")
	eq(DR.RegularPrice("Nobody Here", "Undercity"), nil, "no rides")
	eq(DR.RegularPrice(nil, "Undercity"), nil, "no name")
	DR.char().price = 5200
	eq(DR.RegularPrice("Pat Rider", "Undercity"), 5000, "never under Wuber's lowest fare")
	DR.char().price = 5000
	eq(DR.RegularPrice("Pat Rider", "Undercity"), nil, "already at the lowest fare: nothing to give")
	T.clean(w)
end)

test("regulars 3: a regular's ride is at the regular price in every whisper and the due; others pay the normal price", function()
	local w, a, DR, f = openDriver()
	DR.SetRegulars(3, 10)
	history(a, DR, "Pat Rider", 3)
	local who = say(w, f, "wtb summon to uc", "Pat Rider")
	local c = DR.customers[key(who)]
	ok(c ~= nil, "on the list")
	eq(c and c.price, 9000, "the fare is the regular price")
	eq(DR.Due(c), 9000, "the expected payment")
	local text = DR.Text("price", c)
	ok(text:find("90s", 1, true) ~= nil, "the price whisper names 90s: " .. text)
	local other = say(w, f, "wtb summon to uc", "Sam Stranger")
	local oc = DR.customers[key(other)]
	eq(oc and oc.price, GOLD, "a newcomer pays the normal price")
	eq(oc and oc.agreed, nil, "no deal on their record")
	T.clean(w)
end)

test("regulars 4: rule off: a regular pays the normal price; a lower price they typed still wins", function()
	local w, a, DR, f = openDriver()
	history(a, DR, "Pat Rider", 5)
	local who = say(w, f, "wtb summon to uc", "Pat Rider")
	eq(DR.customers[key(who)] and DR.customers[key(who)].price, GOLD, "rule off: normal price")
	T.clean(w)
	local w2, a2, DR2, f2 = openDriver()
	DR2.SetRegulars(3, 10)
	DR2.SetOpt("skipLowOffers", false)
	DR2.SetLowestPrice(6000)
	history(a2, DR2, "Pat Rider", 5)
	local who2 = say(w2, f2, "wtb summon to uc 70s", "Pat Rider")
	eq(DR2.customers[key(who2)] and DR2.customers[key(who2)].price, 7000, "the accepted offer is kept, not the regular price")
	T.clean(w2)
end)
