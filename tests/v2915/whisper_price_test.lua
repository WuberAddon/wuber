-- 2.9.15: "Whisper back to public requests" in a raid group, and the price it names. A raid group outside an instance is a
-- party with more seats: the whisper goes out and the ride it promises comes. It names the fare that the asker is charged when
-- they whisper back, and no more than that is asked later. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, ANA, BEA = T.ANITA, T.ANA, T.BEA
local TWO = 20000 -- (version 3: nobody asks for less than 1g, WUBER HOUR apart)
local LOCALES = { "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function letters(i) return string.char(65 + math.floor(i / 26), 97 + i % 26) end

local function setup(c, price)
	local DR = c.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic = true, true
	if price then DR.char().price = price end
	return DR
end

-- one open driver in Orgrimmar
local function world(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local DR = setup(a, o.price or 16000)
	ok(DR.SetOpen(true), "setup: open")
	w:advance(3)
	return w, a, DR
end

-- the driver's own friends join (never riders): size people in all, a raid group unless raid is false; lead: who leads
local function gather(w, DR, size, raid, lead)
	local names = { ANITA }
	for i = 1, size - 1 do
		local n = "Friend" .. letters(i):lower() .. " Mate"
		names[#names + 1] = n
		if not w:player(n) then w:addBot(n, { spot = "Orgrimmar" }) end
		DR.helpers[key(n)] = true
	end
	DR.opts().maxGroup = DR.opts().maxGroup or 0
	local g = w:group(names)
	g.raid = raid ~= false
	if lead then g.leader = names[lead] end
	w:rosterChanged(g)
	w:advance(9)
	return names, g
end

local function ask(w, name, text)
	w:advance(9) -- (whispers back leave 8 s apart)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = true, faction = "Horde", money = 50 * TWO }) end
	w:chatFrom(name, text or "WTB summon to Orgrimmar", "CHANNEL", "Trade", "Horde")
	w:advance(0.5)
end
local function heard(w, name)
	local r = w:whispersTo(name, "reply")
	return #r, r[#r] and r[#r].text, r[#r] and r[#r].from
end
local function line(price) return 'I\'m in Orgrimmar and can summon you here for ' .. price .. '. Whisper me "summon Org".' end
local PLAIN = 'I\'m in Orgrimmar and can summon you here. Whisper me "summon Org".'
local function invited(w, name) local n = 0 for _, i in ipairs(w.invites) do if key(i.to) == key(name) then n = n + 1 end end return n end

-- what they whisper back in their own words; the fare of their ride, or nil while they are only listed (or not at all)
local function answer(w, c, name, text)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = true, faction = "Horde", money = 50 * TWO }) end
	w:botWhisper(name, c, text)
	w:advance(3)
	local row = c.W.Drive.customers[key(name)]
	return row and row.state ~= "lead" and row.price or nil
end

-- the asker whispers back what the whisper told them; the fare of their ride
local function back(w, c, name) return answer(w, c, name, "summon Org") end

---------------------------------------------------------------------------
-- The raid group
---------------------------------------------------------------------------

test("v2915 whisper: a party, and a raid group in the open, are answered alike", function()
	for _, raid in ipairs({ false, true }) do
		local w, a, DR = world()
		DR.SetOpt("maxGroup", 20)
		gather(w, DR, 4, raid)
		eq(DR.InRaid(), raid, "setup: the group")
		ask(w, "Dan Miller")
		eq(heard(w, "Dan Miller"), 1, raid and "in a raid group" or "in a party")
		eq(back(w, a, "Dan Miller"), 16000, "their whisper is taken")
		eq(invited(w, "Dan Miller"), 1, "and the invite follows")
		ok(w:player("Dan Miller").group == a.player.group, "they are in the group")
		T.clean(w)
	end
end)

test("v2915 whisper: the whole way in a raid group: public line, whisper, invite, summon, paid", function()
	local w, a, DR = world({ price = 17500 })
	DR.SetOpt("maxGroup", 20)
	gather(w, DR, 7)
	ask(w, "Dan Miller")
	local n, text = heard(w, "Dan Miller")
	eq(n, 1) eq(text, line("1g 75s"))
	eq(back(w, a, "Dan Miller"), 17500, "the fare is the price named")
	local c = DR.customers[key("Dan Miller")]
	eq(c.state, "joined", "in the raid, a rider")
	ask(w, "Eve Moss")
	eq(heard(w, "Eve Moss"), 0, "during the ride nobody is whispered, as in a party")
	DR.Do("CAST", "Dan Miller")
	w:advance(1)
	w:summon(a, "Dan Miller")
	w:advance(1)
	w:move("Dan Miller", "Orgrimmar")
	w:advance(5)
	eq(c.state, "arrived", "landed")
	eq(DR.Due(c), 17500, "what is asked")
	DR.Do("PAID", c.name, 17500)
	eq(c.state, "paid")
	ask(w, "Fay Wood")
	eq(heard(w, "Fay Wood"), 1, "the next one, still in the raid group")
	T.clean(w)
end)

test("v2915 whisper: a full raid, and one as large as the driver wants it, is not answered", function()
	local w, a, DR = world()
	DR.SetOpt("maxGroup", 40)
	gather(w, DR, 40)
	ask(w, "Dan Miller")
	eq(heard(w, "Dan Miller"), 0, "40 people")
	eq(select(2, DR.CanReply("Dan Miller")), "group is full")
	w:leave("Friendab Mate")
	w:advance(3)
	ask(w, "Eve Moss")
	eq(heard(w, "Eve Moss"), 1, "39: one more seat")
	eq(back(w, a, "Eve Moss"), 16000)
	eq(#a.player.group.members, 40, "taken by the one who was whispered")
	T.clean(w)
	w, a, DR = world()
	DR.SetOpt("maxGroup", 10)
	gather(w, DR, 10)
	ask(w, "Dan Miller")
	eq(heard(w, "Dan Miller"), 0, "10 of the driver's 10")
	T.clean(w)
end)

test("v2915 whisper: only when the invite would come: never for a stranger's raid, assistant or not", function()
	for _, assist in ipairs({ false, true }) do
		local w, a, DR = world()
		DR.SetOpt("maxGroup", 40)
		gather(w, DR, 6, true, 2)
		if assist then w:setAssist(ANITA, true) w:advance(1) end
		eq(select(2, DR.CanReply("Dan Miller")), "cannot invite")
		ask(w, "Dan Miller")
		eq(heard(w, "Dan Miller"), 0, assist and "an assistant" or "a plain member")
		eq(back(w, a, "Dan Miller"), 16000, "control: listed when they ask")
		eq(invited(w, "Dan Miller"), 0, "control: Wuber invites nobody into somebody else's raid")
		T.clean(w)
	end
end)

test("v2915 whisper: never while the driver runs raid summons", function()
	local w, a, DR = world()
	DR.SetOpt("maxGroup", 40)
	gather(w, DR, 6)
	ask(w, "Dan Miller")
	eq(heard(w, "Dan Miller"), 1, "control: selling")
	DR.SetMode("raid")
	ok(DR.SetRaidRun(true), "setup: raid summons run")
	ask(w, "Eve Moss")
	eq(heard(w, "Eve Moss"), 0)
	eq(DR.CanReply("Eve Moss"), false)
	T.clean(w)
end)

test("v2915 whisper: never in an instance, a battleground or an arena, in combat, on a flight or paused", function()
	local w, a, DR = world()
	DR.SetOpt("maxGroup", 40)
	gather(w, DR, 6)
	for i, kind in ipairs({ "party", "raid", "pvp", "arena" }) do
		for _, pause in ipairs({ true, false }) do
			DR.SetOpt("autoPause", pause)
			a.W.db.bgAlerts = not pause
			a.player.instance = kind
			local who = "Dan" .. letters(i):lower() .. (pause and "x" or "y") .. " Miller"
			ask(w, who)
			eq(heard(w, who), 0, kind .. (pause and "" or ", the automatic pause off"))
			eq(DR.CanReply(who), false, kind)
			a.player.instance = nil
		end
	end
	DR.SetOpt("autoPause", true)
	a.W.db.bgAlerts = nil
	w:enterCombat(a)
	ask(w, "Eve Moss")
	eq(heard(w, "Eve Moss"), 0, "in combat")
	w:leaveCombat(a)
	local taxi = a.env.UnitOnTaxi
	a.env.UnitOnTaxi = function() return true end
	ask(w, "Fay Wood")
	eq(heard(w, "Fay Wood"), 0, "on a flight")
	a.env.UnitOnTaxi = taxi
	DR.SetPaused(true)
	ask(w, "Gil Moss")
	eq(heard(w, "Gil Moss"), 0, "paused")
	DR.SetPaused(false)
	w:advance(1)
	ask(w, "Hal Reed")
	eq(heard(w, "Hal Reed"), 1, "control: outside again")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The price
---------------------------------------------------------------------------

test("v2915 whisper: the price is the driver's own, and nobody is asked for more than they were told", function()
	local w, a, DR = world({ price = 16000 })
	ask(w, "Dan Miller")
	eq(select(2, heard(w, "Dan Miller")), line("1g 60s"))
	ask(w, "Eve Moss")
	DR.char().price = 22500
	w:advance(100) -- (the row of a public asker lasts a minute)
	eq(DR.customers[key("Dan Miller")], nil, "control: off the list")
	eq(back(w, a, "Dan Miller"), 16000, "the price went up after the whisper: still theirs")
	DR.Remove(DR.customers[key("Dan Miller")], "drop")
	w:leave("Dan Miller")
	w:advance(DR.DEAL_KEEP)
	eq(back(w, a, "Eve Moss"), 22500, "a quarter of an hour on: today's price")
	DR.Remove(DR.customers[key("Eve Moss")], "drop")
	w:leave("Eve Moss")
	w:advance(3)
	ask(w, "Fay Wood")
	eq(select(2, heard(w, "Fay Wood")), line("2g 25s"))
	DR.char().price = 15000
	eq(back(w, a, "Fay Wood"), 15000, "a price that went down is theirs too")
	T.clean(w)
end)

test("v2915 whisper: the told price is for one ride, and holds in the app too", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet" })
	T.settle(w)
	local DR = setup(d, 16000)
	T.goOnline(d)
	w:chatFrom(T.TESTCHAR, "WTB summon to Orgrimmar", "CHANNEL", "Trade", (r.player and r.player.faction) or "Horde")
	w:advance(1)
	eq(select(2, heard(w, T.TESTCHAR)), line("1g 60s"))
	DR.char().price = TWO
	w:advance(200)
	ok(r.W.RequestRide(key(ANITA)), "they book in Wuber")
	w:advance(3)
	local c = DR.customers[key(T.TESTCHAR)]
	eq(c and c.price, 16000, "the price they were told")
	eq(r.W.ride and r.W.ride.price, 16000, "and their Wuber says so")
	DR.SetState(c, "paid")
	DR.SetState(c, "done")
	DR.ResetRide(c)
	eq(DR.FareFor(T.TESTCHAR, "Orgrimmar"), TWO, "the next ride")
	T.clean(w)
end)

test("v2915 whisper: WUBER HOUR: its price, also for who answers just after it", function()
	local w, a, DR = world({ price = TWO })
	DR.WuberHourActive = function() return true end
	ask(w, "Dan Miller")
	eq(select(2, heard(w, "Dan Miller")), line("67s"))
	eq(back(w, a, "Dan Miller"), a.W.WUBER_HOUR_PRICE)
	DR.Remove(DR.customers[key("Dan Miller")], "drop")
	w:leave("Dan Miller")
	w:advance(3)
	ask(w, "Eve Moss")
	DR.WuberHourActive = function() return false end
	w:advance(90)
	eq(back(w, a, "Eve Moss"), a.W.WUBER_HOUR_PRICE, "told in the hour, answered after it")
	DR.Remove(DR.customers[key("Eve Moss")], "drop")
	w:leave("Eve Moss")
	w:advance(3)
	ask(w, "Fay Wood")
	eq(select(2, heard(w, "Fay Wood")), line("2g"), "the hour is over")
	T.clean(w)
end)

test("v2915 whisper: an asker with a price of their own keeps the Deal words; a regular hears the price, whatever 2.9.x saved", function()
	local w, a, DR = world({ price = TWO })
	DR.SetOpt("skipLowOffers", false)
	DR.SetLowestPrice(16000)
	ask(w, "Dan Miller", "wtb summon to org 1g 70s")
	eq(select(2, heard(w, "Dan Miller")), "Deal: " .. line("1g 70s"))
	w:advance(100)
	eq(back(w, a, "Dan Miller"), 17000, "also when they answer after their row is gone")
	DR.Remove(DR.customers[key("Dan Miller")], "drop")
	w:leave("Dan Miller")
	w:advance(3)
	DR.char().regulars = { after = 3, off = 10 }
	for i = 1, 3 do DR.Log().rides[i] = table.concat({ a.env.time() - i * 86400, TWO, "Eve Moss", "Orgrimmar", "t", TWO }, ",") end
	eq(DR.FaresSince("Eve Moss"), 3, "setup: a regular")
	ask(w, "Eve Moss")
	eq(select(2, heard(w, "Eve Moss")), line("2g"))
	eq(back(w, a, "Eve Moss"), TWO)
	T.clean(w)
end)

test("v2915 whisper: a deal over the hour's price is told and billed at the hour's price", function()
	local w, a, DR = world({ price = TWO })
	DR.SetOpt("skipLowOffers", false)
	DR.SetLowestPrice(16000)
	DR.WuberHourActive = function() return true end
	ask(w, "Dan Miller", "wtb summon to org 1g 90s")
	eq(select(2, heard(w, "Dan Miller")), line("67s"))
	eq(back(w, a, "Dan Miller"), 6700)
	T.clean(w)
end)

test("v2915 whisper: a guild member who whispers is named the price, \"Guild rides on the house\" or not (3.0.0: only a booking is free); a ride paid before names none", function()
	local w, a, DR = world()
	w:player(ANITA).guild = "Night Bus"
	w:addBot("Dan Miller", { spot = "Ratchet", acceptsInvites = true, faction = "Horde" })
	w:player("Dan Miller").guild = "Night Bus"
	a:fire("GUILD_ROSTER_UPDATE")
	ask(w, "Dan Miller")
	eq(select(2, heard(w, "Dan Miller")), line("1g 60s"), "control: the setting is off")
	DR.SetOpt("guildHouse", true)
	w:addBot("Eve Moss", { spot = "Ratchet", acceptsInvites = true, faction = "Horde" })
	w:player("Eve Moss").guild = "Night Bus"
	a:fire("GUILD_ROSTER_UPDATE")
	ask(w, "Eve Moss")
	eq(select(2, heard(w, "Eve Moss")), line("1g 60s"), "a guild mate who has not booked")
	ask(w, "Fay Wood")
	eq(select(2, heard(w, "Fay Wood")), line("1g 60s"), "everybody else")
	DR.db.paidEarly = { [key("Gil Moss")] = { paid = 16000, at = a.env.time() } }
	ask(w, "Gil Moss")
	eq(select(2, heard(w, "Gil Moss")), PLAIN, "their gold is here already")
	T.clean(w)
end)

local function crewOfThree(raid, hour, words)
	local copper, said = hour and 6700 or 18500, line(hour and "67s" or "1g 85s")
	local w = T.newWorld()
	local names = { ANITA, ANA, BEA }
	local cs = {}
	for i, n in ipairs(names) do
		local crew = {}
		for j, m in ipairs(names) do if j ~= i then crew[#crew + 1] = { name = m, role = "lock", app = true } end end
		cs[i] = T.driver(w, n, { spot = "Orgrimmar", saved = { Wuber = { chars = {
			[key(n)] = { crew = crew, captain = i > 1 and ANITA or "", wizard = true } } } } })
	end
	w:group(names).raid = raid
	T.settle(w)
	for i, c in ipairs(cs) do setup(c, 14000 + 1000 * i) end
	cs[1].W.Drive.char().price = 18500
	if hour then for _, c in ipairs(cs) do c.W.Drive.WuberHourActive = function() return true end end end
	ok(cs[1].W.Drive.SetOpen(true), "setup: the captain opens")
	w:advance(20)
	for _, c in ipairs(cs) do eq(c.W.Drive.InRaid(), raid, "setup") ok(c.W.Drive.Selling(), "setup: " .. c.player.name .. " sells") end
	local by = {}
	for i = 1, 12 do
		local who = "Asker" .. letters(i):lower() .. " Moss"
		ask(w, who)
		local n, text, from = heard(w, who)
		eq(n, 1, who .. ": one whisper from the three")
		eq(text, said, who .. ": the captain's price")
		by[from or "?"] = (by[from or "?"] or 0) + 1
		local c = w:clientOf(from)
		if (by[from] or 0) == 1 then
			eq(answer(w, c, who, words or "summon Org"), copper, who .. ": taken by " .. from)
			eq(cs[1].W.Drive.customers[key(who)] and cs[1].W.Drive.customers[key(who)].price, copper, "and on the captain's list at that price")
			eq(invited(w, who), 1, "invited by the one who leads")
			for _, x in ipairs(cs) do
				local row = x.W.Drive.customers[key(who)]
				if row then x.W.Drive.Remove(row, "drop") end
			end
			w:leave(who)
			w:advance(12)
		end
	end
	local windows = 0
	for _ in pairs(by) do windows = windows + 1 end
	eq(windows, 3, "control: each of the three had a turn")
	T.clean(w)
end

test("v2915 whisper: a crew of three in a raid group: one whisper, the captain's price, and whoever of them was asked, the ride comes", function()
	crewOfThree(true)
end)

test("v2915 whisper: the same crew in a party", function()
	crewOfThree(false)
end)

test("v2915 whisper: the same crew in WUBER HOUR", function()
	crewOfThree(true, true)
end)

test("v2915 whisper: the same crew, and the answer names the price", function()
	crewOfThree(true, false, "summon Org for 1g 85s")
end)

test("v2915 whisper: the Reply button's tooltip and whisper name the same price", function()
	local w, a, DR = world()
	DR.SetOpt("autoReply", false)
	gather(w, DR, 6)
	DR.SetOpt("maxGroup", 20)
	ask(w, "Dan Miller")
	eq(heard(w, "Dan Miller"), 0, "control: not by itself")
	local c = DR.customers[key("Dan Miller")]
	local state, tip = DR.ManualReplyState(c)
	eq(state, "live")
	ok(tip:find(line("1g 60s"), 1, true), "the tooltip: " .. tostring(tip))
	w.hardware = a
	ok(DR.ManualReply(c), "clicked")
	w.hardware = nil
	eq(select(2, heard(w, "Dan Miller")), line("1g 60s"))
	T.clean(w)
end)

-- their ride is over before the next one
local function drop(w, DR, name)
	local row = DR.customers[key(name)]
	if row then DR.Remove(row, "drop") end
	if w:player(name).group then w:leave(name) end
	w:advance(3)
end

test("v2915 whisper: an answer that names the price is taken like one that doesn't, at the told price", function()
	local w, a, DR = world({ price = 16000 })
	local n = 0
	for _, raised in ipairs({ false, true }) do
		for _, text in ipairs({ "summon Org 1g 60s", "summon Org for 1g 60s", "summon org for 160 silver", "1g 60s summon Org", "inv 1g 60s", "summon 1g 60s", "ok summon Org, 1g 60s",
			"summon Org 1g 60s pls", "summon Org 1g 60s ty", "summon Org 1g 70s" }) do
			n = n + 1
			local who = "Asker" .. letters(n):lower() .. " Moss"
			DR.char().price = 16000
			ask(w, who)
			eq(select(2, heard(w, who)), line("1g 60s"), "setup")
			if raised then DR.char().price = 22500 end
			eq(answer(w, a, who, text), 16000, text .. (raised and ", the price went up since" or ""))
			eq(invited(w, who), 1, text .. ": the invite")
			drop(w, DR, who)
		end
	end
	T.clean(w)
end)

test("v2915 whisper: who was told no price, or names less than theirs, goes the old way", function()
	local w, a, DR = world({ price = 16000 })
	for i, text in ipairs({ "summon Org 1g 60s", "summon Org for 2g", "summon 5g", "inv 1g 60s" }) do
		local who = "Asker" .. letters(i):lower() .. " Moss"
		eq(answer(w, a, who, text), nil, text .. ", from a stranger: it may be an advert")
		eq(DR.customers[key(who)] and DR.customers[key(who)].state, "lead", text .. ": listed for a click")
		eq(invited(w, who), 0, text)
	end
	eq(answer(w, a, "Fay Wood", "summon Org 1g 55s"), nil)
	eq(DR.customers[key("Fay Wood")], nil, "less: skipped, as before")
	eq(answer(w, a, "Gil Moss", "summon Org for free"), nil, "nothing is no price")
	DR.SetOpt("skipLowOffers", false)
	DR.SetLowestPrice(15000)
	eq(answer(w, a, "Hal Reed", "summon Org 1g 55s"), nil)
	local c = DR.customers[key("Hal Reed")]
	eq(c and c.state, "lead", "less, over the lowest price: listed for a click, as before")
	eq(c and c.price, 15500, "at theirs")
	-- told 1g 60s, and they haggle
	ask(w, "Ida Wood")
	eq(select(2, heard(w, "Ida Wood")), line("1g 60s"), "setup")
	eq(answer(w, a, "Ida Wood", "summon Org 1g 55s"), nil)
	eq(invited(w, "Ida Wood"), 0)
	T.clean(w)
end)

test("v2915 whisper: an amount makes no invite that the same words without it would not make", function()
	local n = 0
	for _, told in ipairs({ false, true }) do
		for _, raised in ipairs({ false, true }) do
			local w, a, DR = world({ price = 16000 })
			for _, text in ipairs({
				"WTS summon Org 1g 60s", "selling summons Org 1g 60s", "I can summon you for 1g 60s", "I can summon you to Org for 1g 60s", "I summon to Org 1g 60s", "need a summon to Org? 1g 60s",
				"is it 1g 60s?", "how much, 1g 60s?", "summon Org 1g 60s?", "1g 60s for a summon to Org?", "is summon Org 1g 60s", "1g 60s?", "summon Org in 60s",
				"summon Org 1g 60s or 1g 70s", "gave you 1g 60s for the summon", "ty for the summon, 1g 60s was fair", "thx for summon 1g 60s", "got a summon to Org for 1g 60s",
				"my friend wants a summon to Org 1g 60s", "summon from Org 1g 60s", "no summon Org for 1g 60s" }) do
				n = n + 1
				local who = "Asker" .. letters(n):lower() .. " Moss"
				DR.char().price = 16000
				if told then ask(w, who) eq(heard(w, who), 1, "setup") end
				if raised then DR.char().price = 22500 end
				eq(answer(w, a, who, text), nil, text .. (told and ", told" or "") .. (raised and ", raised" or ""))
				eq(invited(w, who), 0, text .. ": no invite")
				local c = DR.customers[key(who)]
				eq(c and c.agreed, nil, text .. ": and no deal")
				if c then DR.Remove(c, "drop") end
			end
			T.clean(w)
		end
	end
	-- an advert to a driver: "summons", more than one, with a price
	local w, a, DR = world({ price = 16000 })
	eq(answer(w, a, "Una Lock", "summons Org 1g 60s"), nil, "an advert is no request")
	eq(invited(w, "Una Lock"), 0)
	T.clean(w)
end)

test("v2915 whisper: with the price in it, words after a finished ride start no second one", function()
	local w, a, DR = world({ price = 16000 })
	for i, text in ipairs({ "summon Org 1g 60s", "1g 60s summon", "inv 1g 60s", "summon Org for 1g 60s" }) do
		local who = "Asker" .. letters(i):lower() .. " Moss"
		ask(w, who)
		eq(back(w, a, who), 16000, "setup")
		local c = DR.customers[key(who)]
		DR.SetState(c, "arrived")
		DR.Do("PAID", c.name, 16000)
		w:advance(20)
		eq(answer(w, a, who, text) and DR.customers[key(who)].state, "paid", text .. ", still in the group: the ride they paid")
		if w:player(who).group then w:leave(who) end
		w:advance(20)
		local before = invited(w, who)
		answer(w, a, who, text)
		eq(invited(w, who), before, text .. ", after they left: listed at most")
		if DR.customers[key(who)] then DR.Remove(DR.customers[key(who)], "drop") end
		w:advance(3)
	end
	T.clean(w)
end)

test("v2915 whisper: who offered less and then names the price is taken at it", function()
	local w, a, DR = world({ price = 16000 })
	DR.SetOpt("skipLowOffers", false)
	ask(w, "Dan Miller")
	eq(select(2, heard(w, "Dan Miller")), line("1g 60s"), "setup")
	eq(answer(w, a, "Dan Miller", "summon Org 1g 30s pls"), nil, "less than the ride costs: they hear the price first")
	local c = DR.customers[key("Dan Miller")]
	eq(c and c.lowOffer, 13000, "setup")
	eq(answer(w, a, "Dan Miller", "summon Org 1g 60s"), 16000)
	eq(invited(w, "Dan Miller"), 1)
	T.clean(w)
end)

test("v2915 whisper: words the driver marked as a wrong invite stay marked with the price in them", function()
	local w, a, DR = world({ price = 16000 })
	ask(w, "Dan Miller")
	eq(answer(w, a, "Dan Miller", "inv 1g 60s"), 16000, "control")
	local c = DR.customers[key("Dan Miller")]
	eq(DR.Oops(c), true, "setup: Oops")
	drop(w, DR, "Dan Miller")
	ask(w, "Eve Moss")
	eq(heard(w, "Eve Moss"), 1, "setup")
	eq(answer(w, a, "Eve Moss", "inv 1g 60s"), nil, "the same words from somebody else")
	eq(invited(w, "Eve Moss"), 0)
	T.clean(w)
end)

test("v2915 whisper: the told price is for the place it was told for, also when they name none or are added by hand", function()
	for _, moved in ipairs({ true, false }) do
		for _, how in ipairs({ "summon pls", "inv", "by hand", "joins" }) do
			local w, a, DR = world({ price = 16000 })
			ask(w, "Dan Miller")
			eq(select(2, heard(w, "Dan Miller")), line("1g 60s"), "setup")
			w:advance(70)
			eq(DR.customers[key("Dan Miller")], nil, "control: off the list")
			DR.char().price = 22500
			if moved then w:move(ANITA, "Ratchet") end
			w:advance(60)
			if moved then eq((DR.ServedPlaces() or {})[1], "Ratchet", "setup: moved") end
			if how == "by hand" then
				DR.Request("Dan Miller", "manual")
				w:advance(3)
			elseif how == "joins" then
				w:group({ ANITA, "Dan Miller" })
				w:rosterChanged(w:player(ANITA).group)
				w:advance(3)
			else
				answer(w, a, "Dan Miller", how)
			end
			local c = DR.customers[key("Dan Miller")]
			ok(c and c.state ~= "lead", how .. ": a rider, " .. tostring(c and c.state))
			eq(c and c.price, moved and 22500 or 16000, how .. (moved and ", from another place" or ", from the same place"))
			T.clean(w)
		end
	end
end)

---------------------------------------------------------------------------
-- The words
---------------------------------------------------------------------------

test("v2915 whisper: every place in every language: under 255 bytes, the price and the request word in it", function()
	local top = 99999999 -- the dearest price a driver can set: 9999g 99s 99c
	for _, code in ipairs(LOCALES) do
		local w = T.newWorld()
		local c = w:addClient(ANITA, { spot = "Orgrimmar", class = "WARLOCK", locale = code, languageOn = true })
		local W, DR = c.W, c.W.Drive
		local longest = 0
		for _, p in ipairs(W.PLACES) do
			local said = DR.ReplyText(p.name, top)
			longest = math.max(longest, #said)
			local short = p.short or p.name
			ok(#said <= 255, code .. " " .. p.name .. ": " .. #said)
			ok(said:find('"summon ' .. short .. '"', 1, true), code .. ": the request word: " .. said)
			ok(said:find(W.Money(top), 1, true), code .. ": the price: " .. said)
			ok(said:find(p.name, 1, true), code .. ": the place: " .. said)
			ok(not said:find("can summon you here", 1, true), code .. ": translated: " .. said)
		end
		ok(longest > 60, code .. ": measured")
		T.clean(w)
	end
end)

test("v2915 whisper: another driver's Wuber takes it for no request and no advert, in any language", function()
	local w, a, DR = world({ price = TWO })
	DR.SetOpt("skipLowOffers", false)
	DR.SetLowestPrice(15000)
	local said = { line("1g 60s"), line("2g 25s") }
	for _, code in ipairs(LOCALES) do
		local w2 = T.newWorld()
		local c = w2:addClient(ANITA, { spot = "Orgrimmar", class = "WARLOCK", locale = code, languageOn = true })
		for _, place in ipairs({ "Orgrimmar", "Feathermoon Stronghold" }) do said[#said + 1] = c.W.Drive.ReplyText(place, 16000) end
		T.clean(w2)
	end
	w:addBot("Una Lock", { spot = "Orgrimmar", class = "WARLOCK", acceptsInvites = true, faction = "Horde" })
	local before = #w:whispersTo("Una Lock")
	for _, text in ipairs(said) do
		ok(DR.Careful(text, "whisper") ~= "invite", "whispered: " .. text)
		eq(DR.Careful(text, "public"), "ignore", "seen in public: " .. text)
		w:botWhisper("Una Lock", a, text)
		w:advance(3)
		eq(invited(w, "Una Lock"), 0, "nobody is invited: " .. text)
		local c = DR.customers[key("Una Lock")]
		ok(c == nil or c.state == "lead", "no rider: " .. text)
		eq(c and c.agreed, nil, "and no deal: " .. text)
		if c then DR.Remove(c, "drop") end
	end
	eq(#w:whispersTo("Una Lock"), before, "and nothing is whispered back")
	eq(a.W.drivers[key("Una Lock")], nil, "no driver on the list")
	T.clean(w)
end)

test("v2915 whisper: the settings say an instance, not a raid, in every language", function()
	local TIP = "Whispers once to a clear public request for your place. Once an hour per person; never in combat, an instance or a ride."
	local NOTE = "Wuber won't whisper the same person twice in an hour, and never in combat, in an instance or during a ride."
	local LINE = 'I\'m in %s and can summon you here for %s. Whisper me "summon %s".'
	local w = T.newWorld()
	local a = T.driver(w, ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	eq(a.W.Mod("UI.Settings.Rows").NOTES.replyNote, NOTE)
	T.clean(w)
	local raid = { deDE = "Schlachtzug", esES = "banda", esMX = "banda", frFR = "raid", koKR = "공격대", ptBR = "raide", ruRU = "рейд",
		zhCN = "团队", zhTW = "團隊" }
	for _, code in ipairs(LOCALES) do
		local w2 = T.newWorld()
		local c = w2:addClient(ANITA, { spot = "Orgrimmar", class = "WARLOCK", locale = code, languageOn = true })
		for _, k in ipairs({ TIP, NOTE, LINE }) do
			local own = rawget(c.W.L, k)
			ok(type(own) == "string" and own ~= "" and own ~= k, code .. " has: " .. k)
			ok(not tostring(own):find(raid[code], 1, true), code .. " says no raid: " .. tostring(own))
		end
		T.clean(w2)
	end
end)

test("v2915 whisper: the price they were told stays when they name another place on the way and then ours again", function()
	local w, a, DR = world({ price = 17500 })
	DR.SetOpt("maxGroup", 20)
	ask(w, "Dan Miller")
	eq(select(2, heard(w, "Dan Miller")), line("1g 75s"), "setup: told")
	eq(answer(w, a, "Dan Miller", "summon Org 1g75s"), 17500, "an answer with the price in it")
	local c = DR.customers[key("Dan Miller")]
	eq(c.wants, nil, "that is no other place")
	for _, s in ipairs({ { "1g75s ok?" }, { "Thunder Bluff", "Thunder Bluff" }, { "Thunder Bluff for 1g75s" , "Thunder Bluff" }, { "summon org" }, { "tb", "Thunder Bluff" }, { "org" } }) do
		w:botWhisper("Dan Miller", a, s[1])
		w:advance(3)
		eq(c.wants, s[2], "after \"" .. s[1] .. "\"")
		eq(DR.Due(c), 17500, "and the fare stays, after \"" .. s[1] .. "\"")
	end
	T.clean(w)
end)
