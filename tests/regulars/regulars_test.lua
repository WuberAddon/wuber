-- Regulars (step 1): a rider who already had enough rides from this driver gets a lower price. The driver's own rule,
-- off unless set, computed from the driver's own earnings log; the price is kept like an accepted deal (c.agreed), so
-- every whisper, the due and the paid check use it. No new line is sent to the rider (the lower price just appears in the normal price message) and nothing about the rider is saved.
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
	eq(DR.RegularPrice("Pat Rider", "Undercity"), nil, "the driver asks 1g, the lowest fare: nothing to give (3.0.2)")
	DR.char().price = 20000
	eq(DR.RegularPrice("Pat Rider", "Undercity"), 18000, "three rides: ten percent off 2g")
	eq(DR.RegularPrice("New Rider", "Undercity"), nil, "two rides: not yet")
	eq(DR.RegularPrice("Nobody Here", "Undercity"), nil, "no rides")
	eq(DR.RegularPrice(nil, "Undercity"), nil, "no name")
	DR.SetRegulars(3, 50)
	eq(DR.RegularPrice("Pat Rider", "Undercity"), 10000, "half off 2g")
	DR.char().price = 12000
	eq(DR.RegularPrice("Pat Rider", "Undercity"), 10000, "never under 1g")
	-- (3.0.0) only the price of an older Wuber's captain can still be under 1g
	DR.char().captain = "Bea Other"
	DR.char().price = 5200
	eq(DR.RegularPrice("Pat Rider", "Undercity"), nil, "nor is a price under 1g raised by it")
	DR.char().captain = ""
	T.clean(w)
end)

test("regulars 3: a regular's ride is at the regular price in every whisper and the due; others pay the normal price", function()
	local w, a, DR, f = openDriver()
	DR.SetPrice(20000)
	DR.SetRegulars(3, 10)
	history(a, DR, "Pat Rider", 3)
	local who = say(w, f, "wtb summon to uc", "Pat Rider")
	local c = DR.customers[key(who)]
	ok(c ~= nil, "on the list")
	eq(c and c.price, 18000, "the fare is the regular price")
	eq(DR.Due(c), 18000, "the expected payment")
	local text = DR.Text("price", c)
	ok(text:find("1g 80s", 1, true) ~= nil, "the price whisper names 1g 80s: " .. text)
	local other = say(w, f, "wtb summon to uc", "Sam Stranger")
	local oc = DR.customers[key(other)]
	eq(oc and oc.price, 20000, "a newcomer pays the normal price")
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
	DR2.char().price = 20000
	DR2.SetLowestPrice(16000)
	history(a2, DR2, "Pat Rider", 5)
	local who2 = say(w2, f2, "wtb summon to uc 1g 70s", "Pat Rider")
	eq(DR2.customers[key(who2)] and DR2.customers[key(who2)].price, 17000, "the accepted offer is kept, not the regular price")
	T.clean(w2)
end)

test("regulars 5: a half-set rule is kept but stays off; each number is limited", function()
	local w, a, DR = openDriver()
	eq(DR.SetRegularsPart("after", 3), nil, "one number alone: still off")
	eq(DR.char().regulars.after, 3, "the number is kept")
	eq(DR.SetRegularsPart("off", 10).after, 3, "both set: on")
	eq(DR.SetRegularsPart("after", 500).after, 99, "rides needed never above 99")
	eq(DR.SetRegularsPart("off", 90).off, 50, "never more than half off")
	eq(DR.SetRegularsPart("off", ""), nil, "empty percent: off")
	eq(DR.char().regulars.off, nil, "and not kept")
	eq(DR.SetRegularsPart("after", 0), nil, "zero rides: off")
	eq(DR.char().regulars, nil, "both empty leaves nothing saved")
	T.clean(w)
end)

local function type_(f, s)
	f.edit:SetFocus(); f.edit:SetText(s); f.edit:ClearFocus()
end

test("regulars 6: Settings, Driving (advanced): the two Regulars rows, tooltips, nothing sent", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("driving")
	w:advance(1)
	local C = d.W.UI.settings.controls
	local a, o = C["drive.regularsAfter"], C["drive.regularsOff"]
	ok(a ~= nil and o ~= nil, "both fields exist")
	if a and o then
		eq(a:GetParent().label:GetText(), "Regulars: rides needed", "exact label")
		eq(o:GetParent().label:GetText(), "Regulars: percent off", "exact label")
		eq(a:Text(), "", "empty: off")
		type_(a, "3"); w:advance(0.3)
		eq(d.W.Drive.Regulars(), nil, "one number: still off")
		type_(o, "10"); w:advance(0.3)
		eq(d.W.Drive.Regulars().after, 3, "rides needed saved")
		eq(d.W.Drive.Regulars().off, 10, "percent saved")
		type_(o, "90"); w:advance(0.3)
		eq(d.W.Drive.Regulars().off, 50, "at most 50")
		eq(o:Text(), "50", "the box shows the limit")
		type_(a, ""); w:advance(0.3)
		eq(d.W.Drive.Regulars(), nil, "empty: off")
	end
	T.clean(w)
end)
