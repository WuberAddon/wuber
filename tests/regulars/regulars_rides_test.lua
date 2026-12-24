-- Regulars (2.9.13): which rides count towards the lower price. Every ride with a fare does, also three in one evening; one ride
-- paid in parts, or with a tip after it, is one; a ride on the house is none. Old log lines cannot tell and go by the clock.
-- And: whose window's rule counts, and a deal in WUBER HOUR. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, RIDER = T.ANITA, T.TESTCHAR
local GOLD = 10000

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function world()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	local r = T.rider(w, RIDER, { spot = "Orgrimmar", money = 100 * GOLD })
	d.W.Drive.char().price = 2 * GOLD
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	d.W.Drive.SetRegulars(3, 10)
	d.W.Drive.SetOpt("autoTrade", false)
	r.W.db.autoAccept = false
	return w, d, r
end

local function pay(w, d, r, copper)
	ok(w:openTrade(d, r), "a trade")
	w:advance(0.5)
	w:tradeMoney(r, copper)
	w:tradeAccept(d)
	w:tradeAccept(r)
	w:advance(3)
end

-- one ride booked in Wuber; the fare both sides show; paid as given (nil: in full)
local function ride(w, d, r, parts, before)
	r.W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(1)
	r.W.UI.Toggle(true)
	w:advance(2.5)
	r:clickText("Accept invite")
	w:advance(1)
	local c = d.W.Drive.customers[key(RIDER)]
	local fare = r.W.ride.price
	eq(c.price, fare, "both sides show the same fare")
	if before then before(c) end
	d.W.Drive.Do("CAST", RIDER)
	w:advance(1)
	w:summon(d, RIDER)
	w:advance(1)
	r:clickText("Accept summon")
	w:advance(3)
	for _, copper in ipairs(parts or { fare }) do pay(w, d, r, copper) end
	w:advance(2)
	if r.player.group then w:leave(RIDER) end
	r.W.ClearRide()
	r.W.UI.Toggle(false)
	w:move(RIDER, "Orgrimmar")
	w:advance(60)
	return fare
end

-- (the count on a driver's row leaves out the ride of a row that is still listed)
local function unlisted(d) d.W.Drive.customers[key(RIDER)] = nil return d.W.Drive end

local function facts(d) return d.W.Drive.CustomerFacts(RIDER) end

test("regulars rides 1: three rides in one evening are three, and the fourth has the lower fare on both sides", function()
	local w, d, r = world()
	for i = 1, 3 do eq(ride(w, d, r), 2 * GOLD, "ride " .. i .. ": not yet") end
	ok(d.env.time() - facts(d).last < 1800, "control: all within half an hour")
	eq(facts(d).rides, 3)
	eq(unlisted(d).RideCount(RIDER), 3, "the number on a driver's row says the same")
	eq(d.W.Drive.RecentRides(RIDER).total, 3)
	eq(facts(d).tipTotal, 0, "and none of it is a tip")
	eq(ride(w, d, r), 18000, "the fourth")
	T.clean(w)
end)

test("regulars rides 2: a fare in two parts, and a tip after the fare, are one ride", function()
	local w, d, r = world()
	ride(w, d, r, { 5000, 15000 })
	eq(facts(d).rides, 1, "two parts")
	ride(w, d, r, { 2 * GOLD, 3000 })
	eq(facts(d).rides, 2, "a tip in a second trade")
	eq(facts(d).tipTotal, 3000)
	eq(unlisted(d).RecentRides(RIDER).total, 2)
	eq(ride(w, d, r), 2 * GOLD, "two rides so far: the normal fare")
	T.clean(w)
end)

test("regulars rides 3: marked paid by hand, then traded, is one ride", function()
	local w, d, r = world()
	local DR = d.W.Drive
	w:move(RIDER, "Ratchet")
	w:group({ ANITA, RIDER })
	w:advance(3)
	local c = DR.customers[key(RIDER)]
	DR.SetState(c, "arrived")
	DR.MarkPaid(c)
	w:advance(1)
	pay(w, d, r, 2 * GOLD)
	eq(#DR.Log().rides, 2, "control: two lines")
	eq(facts(d).fares, 1)
	T.clean(w)
end)

test("regulars rides 4: a ride on the house, a stranger's gold and a guild ride are none towards the lower fare", function()
	local w, d, r = world()
	local DR, l = d.W.Drive, d.W.Drive.Log()
	for _ = 1, 4 do ride(w, d, r, { 1000 }, function(c) ok(DR.GiftRide(c), "a gift") end) end
	eq(facts(d).fares, 0, "gifts with a tip")
	eq(DR.RegularPrice(RIDER, "Ratchet"), nil)
	local t = d.env.time()
	for i = 1, 4 do
		l.rides[#l.rides + 1] = table.concat({ t - i * 86400, 500, "Dan Miller", "Ratchet", "g", 0 }, ",")
		l.rides[#l.rides + 1] = table.concat({ t - i * 86400, 500, "Eve Moss", "Ratchet", "t", 0 }, ",")
	end
	eq(DR.CustomerFacts("Dan Miller").rides, 4, "still listed with their rides")
	eq(DR.CustomerFacts("Dan Miller").fares, 0)
	eq(DR.CustomerFacts("Eve Moss").fares, 0)
	T.clean(w)
end)

test("regulars rides 5: old log lines go by the clock as before, and a new line is read by an older Wuber", function()
	local w, d = world()
	local DR, l = d.W.Drive, d.W.Drive.Log()
	local t = d.env.time() - 90000
	local function old(at, name) l.rides[#l.rides + 1] = table.concat({ at, 20000, name, "Ratchet", "t", 20000 }, ",") end
	for i = 0, 2 do old(t + i * 600, "Dan Miller") old(t - i * 86400, "Eve Moss") end
	eq(DR.CustomerFacts("Dan Miller").rides, 1, "ten minutes apart: cannot tell")
	eq(DR.CustomerFacts("Eve Moss").fares, 3, "a day apart")
	DR.LogRide(23000, "Bea Jones", "t", 20000, "1")
	DR.LogTeamRide(20000, "Bea Jones", "bob stone", "bob stone", "1")
	local line, team = l.rides[#l.rides], l.team[#l.team]
	-- 2.9.12's own patterns (Drive.Book, Drive.Log)
	local at, copper, name, _, how, price = line:match("^([^,]*),([^,]*),([^,]*),([^,]*),?([^,]*),?([^,]*)")
	eq(tonumber(at), d.env.time())
	eq(table.concat({ copper, name, how, price }, " "), "23000 Bea Jones t 20000")
	eq(select(6, team:match("^([^,]*),([^,]*),([^,]*),([^,]*),?([^,]*),?([^,]*)")), "bob stone")
	eq(DR.CustomerFacts("Bea Jones").fares, 2, "a crew mate's line counts too")
	T.clean(w)
end)

test("regulars rides 6: in WUBER HOUR a regular never pays more than everybody else", function()
	local w, d = world()
	local DR = d.W.Drive
	for i = 1, 3 do DR.Log().rides[i] = table.concat({ d.env.time() - i * 86400, 20000, "Dan Miller", "Ratchet", "t", 20000 }, ",") end
	eq(DR.RegularPrice("Dan Miller", "Ratchet"), 18000)
	DR.WuberHourActive = function() return true end
	w:addBot("Dan Miller", { spot = "Orgrimmar" })
	w:group({ ANITA, "Dan Miller" })
	w:advance(3)
	eq(DR.customers["dan miller"].price, d.W.WUBER_HOUR_PRICE)
	T.clean(w)
end)

test("regulars rides 7: a crew member's Settings say that the captain's rule counts", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	T.settle(w)
	d.W.db.coach = true
	local function words()
		d.W.UI.Toggle(true)
		w:advance(3)
		d.W.UI.OpenSettings("driving")
		w:advance(1)
		d.W.UI.UpdateSettings()
		local c = d.W.UI.settings.controls
		local a, b = c["drive.regularsAfter"]:GetParent().desc:GetText(), c["drive.regularsOff"]:GetParent().desc:GetText()
		eq(a, b)
		d.W.UI.Toggle(false)
		w:advance(1)
		return a
	end
	eq(words(), "Empty: off.", "a driver on their own")
	d.W.Drive.SetRegulars(3, 10)
	d.W.Drive.char().price = 5000
	eq(words(), "Your price is already the lowest.", "the rule can give nothing")
	d.W.Drive.char().price = 10000
	eq(words(), "Empty: off.")
	d.W.Drive.char().captain = T.BOB
	eq(words(), "Follows your captain's setting.")
	w:addBot(T.BOB, { spot = "Ratchet", class = "WARLOCK" })
	w:group({ ANITA, T.BOB })
	w:advance(2)
	eq(words(), "Empty: off.", "a member who leads the group takes the riders by their own rule")
	T.clean(w)
end)

test("regulars rides 8: a regular invited by hand costs the same in every crew window, by the rule of the one that leads", function()
	for lead = 1, 2 do
		local w = T.newWorld()
		local names, cs = { ANITA, T.BOB }, {}
		for i, n in ipairs(names) do
			cs[i] = T.driver(w, n, { spot = "Ratchet", saved = { Wuber = { chars = { [key(n)] = {
				crew = { { name = names[3 - i], role = "lock", app = true }, { name = "Cam Helper", role = "helper", app = true } }, captain = i == 2 and ANITA or "", wizard = true, price = 2 * GOLD } } } } })
		end
		local mage = w:addClient("Cam Helper", { spot = "Ratchet", class = "MAGE", saved = { Wuber = { chars = { [key("Cam Helper")] = {
			crew = { { name = ANITA, role = "lock", app = true } }, captain = ANITA, wizard = true, price = GOLD } } } } })
		w:group({ names[lead], names[3 - lead], "Cam Helper" })
		T.settle(w)
		cs[1].W.Drive.SetOpen(true)
		w:advance(5)
		for i, c in ipairs(cs) do
			c.W.Drive.char().price = 2 * GOLD
			c.W.Drive.SetRegulars(3, i == lead and 10 or 30)
			for n = 1, 3 do c.W.Drive.Log().rides[n] = table.concat({ c.env.time() - n * 86400, 20000, "Dan Miller", "Ratchet", "t", 20000 }, ",") end
		end
		w:addBot("Dan Miller", { spot = "Orgrimmar", acceptsInvites = true })
		cs[lead].env.C_PartyInfo.InviteUnit("Dan Miller")
		w:advance(6)
		for _, c in ipairs({ cs[1], cs[2], mage }) do
			local row = c.W.Drive.customers["dan miller"]
			eq(row and row.price, 18000, c.player.name .. ", window " .. lead .. " leads")
		end
		T.clean(w)
	end
end)
