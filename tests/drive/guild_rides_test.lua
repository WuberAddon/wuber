-- "Guild rides on the house" (Settings, Driving): "Guildies who book you with Wuber ride free. Everyone else pays your
-- normal price." (3.0.0) Only a ride booked through Wuber is on the house. A guild member who whispers, answers in chat, is
-- added by hand or is simply in the group is a customer like any other: the fare, the trade, the reminder. Their row says
-- that they would ride free with a booking, a booking while they are on the list makes it so at once, and Wuber never
-- blocks them by itself for leaving unpaid: the driver has the row with the button.
-- Here: every way in, every way out, for a guild member and for a stranger (as ever).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local LOCK, DAN, BEA = "Ana Smith", "Dan Moss", "Bea Jones"
local HOME, FAR = "Undercity", "Orgrimmar"
local OURS, OTHER = "Night Shift", "Day Shift"
local FARE = 10000

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- o.guild: the rider's guild (false: none; default: the driver's); o.set: the setting (default on); o.roster: "empty" (the
-- game has not loaded it) or "stale" (it still lists the rider as offline); o.wuber: the rider runs Wuber
local function scene(o)
	local w = H.NewWorld({})
	local d = w:addClient(LOCK, { spot = HOME, class = "WARLOCK", shards = 10, version = "3.0.0" }) -- (riders are promised it from 3.0.0 on)
	d.W.Char().frontDoor = true
	w:player(LOCK).guild = OURS
	local r
	if o.wuber then
		r = w:addClient(DAN, { spot = FAR, class = "MAGE", money = 1000000, version = "3.0.0" })
		r.W.Char().frontDoor = true
	else
		w:addBot(DAN, { spot = FAR, class = "MAGE", acceptsInvites = true, money = 1000000 })
	end
	if o.guild == nil then w:player(DAN).guild = OURS elseif o.guild then w:player(DAN).guild = o.guild end
	w:advance(15)
	local s = { w = w, d = d, r = r, DR = d.W.Drive, o = o }
	if o.set ~= false then s.DR.SetOpt("guildHouse", true) end
	-- stub: the guild roster as the game has it before it is loaded, or before it is brought up to date
	local n, info = d.env.GetNumGuildMembers, d.env.GetGuildRosterInfo
	if o.roster == "empty" then
		d.env.GetNumGuildMembers = function() return 0, 0, 0 end
	elseif o.roster == "stale" then
		d.env.GetGuildRosterInfo = function(i)
			local name = info(i)
			if name then return name, "Member", 2, 60, "Mage", FAR, "", "", name == LOCK end
		end
	end
	s.rosterLoads = function(inside)
		d.env.GetNumGuildMembers, d.env.GetGuildRosterInfo = n, info
		d:fire("GUILD_ROSTER_UPDATE", false)
		if not inside then w:advance(1) end
	end
	s.DR.SetOpen(true)
	w:advance(8)
	return s
end

local function row(s) return s.DR.customers[key(DAN)] end

-- the ways a rider comes into the driver's group; each leaves them on the list as "joined"
local WAYS = {
	{ "a whisper", function(s) s.w:botWhisper(DAN, s.d, "summon pls") end },
	{ "guild chat and an invite by hand", function(s) s.w:guildLine(DAN, "can someone summon me to UC pls") end },
	{ "trade chat and an invite by hand", function(s)
		s.w:publicLine(DAN, "Horde", "WTB summon to Undercity", "CHANNEL", s.d.player.channels[2] and s.d.player.channels[2].name or "Trade - City")
	end },
	{ "added by hand", function(s) s.DR.Request(DAN, "manual") end },
	{ "in the group, never asked", function(s) s.w:group({ LOCK, DAN }) end },
	{ "a Wuber booking", function(s) ok(s.r.W.RequestRide(key(LOCK)), "requested") end, wuber = true },
}

local function join(s, how)
	how[2](s)
	s.w:advance(6)
	if s.r and not s.r.W.InGroup() and s.w:player(DAN).pendingInvite then s.r.env.AcceptGroup() s.w:advance(2) end
	if not s.w:player(DAN).group then s.w:invite(s.d, DAN) s.w:advance(3) end
	if s.r and not s.r.W.InGroup() then s.r.env.AcceptGroup() s.w:advance(2) end
	local c = row(s)
	eq(c and c.state, "joined", "on the list and in the group")
	return c
end

local function cast(s)
	s.DR.Do("CAST", DAN)
	s.DR.Do("END", DAN, "1")
	s.w:advance(3)
	eq(row(s).state, "waiting", "summoned, the rider has the summon window")
end

local function land(s, secs)
	s.w:move(DAN, HOME)
	s.w:advance(secs or 6)
	eq(row(s) and row(s).state, "arrived", "landed")
end

local function leave(s)
	local p = s.w:player(DAN)
	if p.trade then s.w:tradeCancel(p) s.w:advance(1) end
	s.w:leave(DAN)
	s.w:advance(15)
end

-- the whispers owed to the rider that speak of money
local function asks(s)
	local n = 0
	for _, p in ipairs(s.DR.Pending()) do
		if p.kind == "pay" or p.kind == "short" or p.kind == "mailpay" or p.kind == "price" then n = n + 1 end
	end
	return n
end

local function lines(s)
	local out = {}
	for _, line in ipairs(s.d.W.db.drive.log.rides or {}) do
		if tostring(line):find("," .. DAN .. ",", 1, true) then out[#out + 1] = line end
	end
	return out
end

local function blocked(s) return s.DR.BlockEntry(key(DAN)) end

-- nobody is asked, marked or blocked
local function onTheHouse(s, what)
	eq(s.w.tradeOpens or 0, 0, what .. ": no trade is opened")
	eq(asks(s), 0, what .. ": nobody is asked for money")
	eq(blocked(s), nil, what .. ": not blocked")
	eq(s.DR.MailRecord(DAN), nil, what .. ": not on the list of riders who owe")
	eq(#s.DR.LeftUnpaidList(), 0, what .. ": no \"left after the summon, unpaid\" row")
	eq(#s.DR.LeftEarlyList(), 0, what .. ": no \"left before the summon\" row")
end

-- a member of my guild who did not book left owing: the driver's to decide, nobody is blocked by Wuber
local function mineToDecide(s, what)
	eq(blocked(s), nil, what .. ": not blocked by itself")
	local list = s.DR.LeftUnpaidList()
	eq(#list, 1, what .. ": the \"left after the summon\" row")
	eq(list[1] and list[1].due, FARE, what .. ": with what they owe")
	ok(s.DR.BlockLeftUnpaid(key(DAN)), what .. ": its button")
	ok(blocked(s), what .. ": blocks them, by the driver's click")
end

local HINT = "Guildie: free with Wuber"

local function wasBlocked(s, what)
	local b = blocked(s)
	ok(b and b.reason:find("left without paying", 1, true), what .. ": blocked for leaving without paying")
end

---------------------------------------------------------------------------
-- Every way in
---------------------------------------------------------------------------

for _, how in ipairs(WAYS) do
	if how.wuber then test("guild rides: " .. how[1] .. ": a guild member rides for nothing and may leave", function()
		local s = scene({ wuber = how.wuber })
		local c = join(s, how)
		eq(s.DR.Due(c), 0, "nothing due")
		eq(s.DR.GuildHouseHint(c), nil, "booked: no hint on the row")
		ok(not s.DR.Text("greet", c):find("1g", 1, true), "the greeting names no fare: " .. s.DR.Text("greet", c))
		cast(s)
		land(s)
		s.w:advance(30) -- past the reminder
		eq(s.DR.GuildHouseLabel(DAN), "Guildie: on the house", "the driver's row says so")
		onTheHouse(s, "landed")
		leave(s)
		onTheHouse(s, "after leaving")
		local l = lines(s)
		eq(#l, 1, "one line in the earnings log")
		ok(l[1] and l[1]:match("^%d+,0,") and l[1]:find(",g,0$"), "a guild ride at 0g: " .. tostring(l[1]))
		eq(s.DR.Stats().rides, 1, "one ride")
		T.clean(s.w)
	end) else test("guild rides: " .. how[1] .. ": a guild member who did not book pays as any rider, and is not blocked by itself", function()
		local s = scene({})
		local c = join(s, how)
		eq(s.DR.Due(c), FARE, "the fare is due")
		eq(s.DR.GuildHouseHint(c), HINT, "the row says how it would be free")
		ok(s.DR.Text("greet", c):find("1g", 1, true), "the greeting names the fare: " .. s.DR.Text("greet", c))
		cast(s)
		land(s)
		eq(s.w.tradeOpens, 1, "the trade is opened")
		s.w:tradeCancel(s.w:player(DAN))
		s.w:advance(24)
		ok(asks(s) > 0, "the driver is reminded to ask")
		eq(s.DR.GuildHouseHint(c), HINT, "and the row still says it")
		leave(s)
		mineToDecide(s, "after leaving")
		eq(#lines(s), 0, "no guild ride in the log")
		T.clean(s.w)
	end) end

	test("guild rides: " .. how[1] .. ": a stranger pays as ever, and leaving without paying is still blocked", function()
		local s = scene({ wuber = how.wuber, guild = OTHER })
		local c = join(s, how)
		eq(s.DR.Due(c), FARE, "the fare is due")
		cast(s)
		land(s)
		eq(s.w.tradeOpens, 1, "the trade is opened")
		s.w:tradeCancel(s.w:player(DAN))
		s.w:advance(24)
		ok(asks(s) > 0, "the driver is reminded to ask")
		leave(s)
		wasBlocked(s, "after leaving")
		T.clean(s.w)
	end)
end

test("guild rides: with the setting off a guild member pays as any rider, booked or not", function()
	for _, how in ipairs({ WAYS[1], WAYS[6] }) do
	local s = scene({ set = false, wuber = how.wuber })
	local c = join(s, how)
	eq(s.DR.GuildHouseHint(c), nil, "no hint")
	eq(s.DR.Due(c), FARE, "the fare is due")
	cast(s)
	land(s)
	eq(s.w.tradeOpens, 1, "the trade is opened")
	leave(s)
	wasBlocked(s, "after leaving")
	T.clean(s.w)
	end
end)

---------------------------------------------------------------------------
-- Every way out
---------------------------------------------------------------------------

test("guild rides: a guild member who leaves before the summon is not held against", function()
	local s = scene({ wuber = true })
	join(s, WAYS[6])
	leave(s)
	onTheHouse(s, "left before the summon")
	-- and their next request is taken at once, not kept waiting for the driver's decision
	s.w:advance(60)
	eq(join(s, WAYS[6]).guildHouse, true, "taken again, for nothing")
	T.clean(s.w)
end)

test("guild rides: a guild member who leaves with the summon window open, or straight after landing, is not marked", function()
	local s = scene({ wuber = true })
	join(s, WAYS[6])
	cast(s)
	leave(s)
	onTheHouse(s, "left after the summon")
	T.clean(s.w)
	s = scene({ wuber = true })
	join(s, WAYS[6])
	cast(s)
	land(s, 1.2)
	leave(s)
	onTheHouse(s, "left straight after landing")
	eq(#lines(s), 1, "the ride is logged")
	T.clean(s.w)
end)

test("guild rides: after the driver's /reload the guild member may still leave", function()
	local s = scene({ wuber = true })
	join(s, WAYS[6])
	cast(s)
	land(s)
	s.d = s.w:reload(s.d)
	s.DR = s.d.W.Drive
	s.w:advance(5)
	eq(row(s) and row(s).guildHouse, true, "still a guild ride")
	s.w:advance(30)
	onTheHouse(s, "after the /reload")
	leave(s)
	onTheHouse(s, "left after the /reload")
	eq(#lines(s), 1, "still one line")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- The guild known late
---------------------------------------------------------------------------

for _, roster in ipairs({ "empty", "stale" }) do
	for _, how in ipairs({ WAYS[1], WAYS[6] }) do
		if not how.wuber then test("guild rides: the guild roster is " .. roster .. ", " .. how[1] .. ": known as a guild member later, they still pay", function()
			local s = scene({ roster = roster })
			local c = join(s, how)
			eq(s.DR.Due(c), FARE, "the fare")
			cast(s)
			land(s)
			s.w:advance(30)
			eq(s.DR.Due(c), FARE, "the fare still")
			eq(s.DR.GuildHouseHint(c), HINT, "and the row says how it would be free")
			leave(s)
			mineToDecide(s, "after leaving")
			T.clean(s.w)
		end) else test("guild rides: the guild roster is " .. roster .. ", " .. how[1] .. ": the game knows them once they land", function()
			local s = scene({ roster = roster, wuber = how.wuber })
			local c = join(s, how)
			eq(s.DR.Due(c), FARE, "control: not known as a guild member yet")
			cast(s)
			land(s)
			s.w:advance(30)
			eq(s.DR.Due(c), 0, "nothing due")
			onTheHouse(s, "landed")
			if s.r then
				eq(s.r.W.ride.guildRide, true, "the rider's Wuber is told it is a guild ride")
				eq(s.r.W.ride.price, 0, "with nothing to pay")
			end
			leave(s)
			onTheHouse(s, "after leaving")
			eq(#lines(s), 1, "one line")
			T.clean(s.w)
		end) end
	end
end

test("guild rides: the roster that arrives in the middle of a ride ends the asking", function()
	local s = scene({ roster = "empty", wuber = true })
	s.d.env.GetGuildInfo = function(unit) if unit == "player" then return OURS, "Member", 2 end end -- stub: the game never tells the rider's guild
	local c = join(s, WAYS[6])
	cast(s)
	land(s)
	eq(s.w.tradeOpens, 1, "control: not known, so the trade is opened")
	s.w:tradeCancel(s.w:player(DAN))
	s.rosterLoads()
	eq(s.DR.Due(c), 0, "the roster is here: nothing due")
	s.w:advance(30)
	eq(s.w.tradeOpens, 1, "no second trade")
	eq(asks(s), 0, "no reminder")
	leave(s)
	eq(blocked(s), nil, "not blocked")
	eq(#lines(s), 1, "one line")
	T.clean(s.w)
end)

-- the game's own request for the roster: counted, and answered a moment later
local function roster(s, c, load)
	s.asked = 0
	c.env.C_GuildInfo = { GuildRoster = function() -- stub: the fake game has no C_GuildInfo of its own
		s.asked = s.asked + 1
		s.w:after(0.5, load, c, "guild roster")
	end }
end

for _, state in ipairs({ "empty", "stale" }) do
	test("guild rides: the guild roster is " .. state .. ": Wuber asks the game for it, and the fare is gone before the summon", function()
		local s = scene({ roster = state, wuber = true })
		roster(s, s.d, function() s.rosterLoads(true) end)
		local c = join(s, WAYS[6])
		eq(s.asked, 1, "asked for once")
		eq(s.DR.Due(c), 0, "nothing due")
		eq(c.guildHouse, true, "a guild ride")
		eq(s.r.W.ride.guildRide, true, "the rider's Wuber is told")
		cast(s)
		land(s)
		s.w:advance(30)
		onTheHouse(s, "landed")
		eq(s.asked, 1, "not asked for again")
		leave(s)
		onTheHouse(s, "after leaving")
		T.clean(s.w)
	end)
end

test("guild rides: a loaded roster is not asked for again, and an empty one at most every 15 seconds", function()
	local s = scene({ guild = OTHER, wuber = true })
	roster(s, s.d, function() end)
	join(s, WAYS[6])
	cast(s)
	land(s)
	s.w:advance(30)
	eq(s.asked, 0, "a stranger, the roster loaded: never asked for")
	T.clean(s.w)
	s = scene({ roster = "empty" })
	roster(s, s.d, function() end)
	for _ = 1, 28 do
		s.d.W.InMyGuild(DAN)
		s.w:advance(1)
	end
	eq(s.asked, 2, "28 looks at an empty roster: asked for twice")
	T.clean(s.w)
end)

test("guild rides: the rider's own list says \"On the house (guild)\" once the roster it asked for is here", function()
	local s = scene({ wuber = true })
	local W, env = s.r.W, s.r.env
	local n = env.GetNumGuildMembers
	env.GetNumGuildMembers = function() return 0, 0, 0 end -- stub: not loaded yet
	s.r:fire("GUILD_ROSTER_UPDATE", false)
	roster(s, s.r, function()
		env.GetNumGuildMembers = n
		s.r:fire("GUILD_ROSTER_UPDATE", false)
	end)
	local heard = W.drivers[key(LOCK)]
	eq(W.GuildRideWith(heard), false, "not known yet")
	eq(s.asked, 1, "asked for")
	s.w:advance(1)
	eq(W.GuildRideWith(heard), true, "known now")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- The setting switched in the middle of a ride
---------------------------------------------------------------------------

test("guild rides: switched on after the trade came up, the ride is on the house from then on", function()
	local s = scene({ set = false, wuber = true })
	local c = join(s, WAYS[6])
	cast(s)
	land(s)
	eq(s.w.tradeOpens, 1, "control: off, so the trade was opened")
	s.DR.SetOpt("guildHouse", true)
	eq(s.DR.Due(c), 0, "nothing due any more")
	s.w:tradeCancel(s.w:player(DAN))
	s.w:advance(30)
	eq(s.w.tradeOpens, 1, "no second trade")
	eq(asks(s), 0, "no reminder")
	leave(s)
	eq(blocked(s), nil, "not blocked")
	eq(#lines(s), 1, "one line")
	T.clean(s.w)
end)

test("guild rides: switched off in the middle of a ride, the ride stays on the house", function()
	local s = scene({ wuber = true })
	local c = join(s, WAYS[6])
	s.DR.SetOpt("guildHouse", false)
	cast(s)
	land(s)
	s.w:advance(30)
	eq(s.DR.Due(c), 0, "still nothing due")
	onTheHouse(s, "landed")
	leave(s)
	onTheHouse(s, "after leaving")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- Gold on a guild ride
---------------------------------------------------------------------------

local function pay(s, copper)
	local p = s.w:player(DAN)
	if not p.trade then ok(s.w:openTrade(s.d.player, p), "trade opened by hand") end
	s.w:advance(1)
	s.w:tradeMoney(p, copper)
	s.w:tradeAccept(s.d.player)
	s.w:tradeAccept(p)
	s.w:advance(4)
end

test("guild rides: a guild member who booked and tips: all of it a tip, one ride", function()
	local s = scene({ wuber = true })
	join(s, WAYS[6])
	cast(s)
	land(s)
	pay(s, 20000)
	local st = s.DR.Stats()
	eq(st.rides, 1, "one ride")
	eq(st.copper, 20000, "2g")
	eq(st.tips, 20000, "all a tip")
	local l = lines(s)
	eq(#l, 1, "one line")
	ok(l[1] and l[1]:match("^%d+,20000,") and l[1]:find(",g,0$"), "its gold raised: " .. tostring(l[1]))
	leave(s)
	eq(blocked(s), nil, "not blocked")
	T.clean(s.w)
end)

test("guild rides: part of the fare paid before the guild was known: the rest is let go, the gold stays counted", function()
	local s = scene({ set = false, wuber = true })
	local c = join(s, WAYS[6])
	cast(s)
	land(s)
	pay(s, 2000)
	ok(c.short, "control: 30s still due")
	s.DR.SetOpt("guildHouse", true)
	eq(s.DR.Due(c), 0, "the rest is let go")
	eq(asks(s), 0, "nobody asks for it")
	leave(s)
	eq(blocked(s), nil, "not blocked")
	local l = lines(s)
	eq(#l, 1, "one line")
	ok(l[1]:match("^%d+,2000,"), "with the 20s: " .. l[1])
	eq(s.DR.Stats().copper, 2000, "20s taken")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- Nobody talks their way in
---------------------------------------------------------------------------

test("guild rides: saying \"I'm in your guild\" is worth nothing, nor is a guild of that name on another realm", function()
	for _, guild in ipairs({ false, OURS }) do
		local s = scene({ guild = guild, roster = guild and "empty" or nil, wuber = true })
		if guild then
			local real = s.d.env.GetGuildInfo
			s.d.env.GetGuildInfo = function(unit) -- stub: the game names another realm for the rider's guild
				local g, rank, i = real(unit)
				return g, rank, i, unit ~= "player" and g and "Other Realm" or nil
			end
		end
		s.w:botWhisper(DAN, s.d, "summon pls, im in your guild " .. OURS .. ", guild rides are on the house")
		s.w:advance(4)
		local c = join(s, WAYS[6])
		eq(s.DR.Due(c), FARE, "the fare is due")
		cast(s)
		land(s)
		eq(s.w.tradeOpens, 1, "the trade is opened")
		leave(s)
		wasBlocked(s, "after leaving")
		T.clean(s.w)
	end
end)

test("guild rides: a rider who has left the guild pays for the next ride", function()
	local s = scene({ wuber = true })
	local c = join(s, WAYS[6])
	cast(s)
	land(s)
	eq(s.DR.Due(c), 0, "the first ride is on the house")
	leave(s)
	s.w:setGuild(DAN, nil)
	s.w:move(DAN, FAR)
	s.w:advance(5)
	eq(s.DR.Due(join(s, WAYS[6])), FARE, "the next one is not")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- A crew: two Warlocks, the captain Ana and Bea
---------------------------------------------------------------------------

local function crew(whoTicks, danGuild, whisper)
	local w = H.NewWorld({})
	local function saved(me, other)
		return { Wuber = { chars = { [key(me)] = { crew = { { name = other, role = "lock", app = true } },
			captain = me == LOCK and "" or LOCK, wizard = true, frontDoor = true } } } }
	end
	local a = w:addClient(LOCK, { spot = HOME, class = "WARLOCK", shards = 10, saved = saved(LOCK, BEA) })
	local b = w:addClient(BEA, { spot = HOME, class = "WARLOCK", shards = 10, saved = saved(BEA, LOCK) })
	local r
	if whisper then w:addBot(DAN, { spot = FAR, class = "MAGE", acceptsInvites = true })
	else r = w:addClient(DAN, { spot = FAR, class = "MAGE", money = 1000000 }) r.W.Char().frontDoor = true end
	for _, n in ipairs({ LOCK, BEA }) do w:player(n).guild = OURS end
	w:player(DAN).guild = danGuild
	w:group({ LOCK, BEA })
	w:advance(15)
	a.W.Drive.SetOpen(true)
	w:advance(4)
	if whoTicks == LOCK then a.W.Drive.SetOpt("guildHouse", true) else b.W.Drive.SetOpt("guildHouse", true) end
	if whisper then w:botWhisper(DAN, a, "summon pls") else w:advance(8) ok(r.W.RequestRide(key(LOCK)), "booked") end
	w:advance(6)
	if r and not r.W.InGroup() then r.env.AcceptGroup() w:advance(2) end
	eq(a.W.Drive.customers[key(DAN)] and a.W.Drive.customers[key(DAN)].state, "joined", "in the captain's list")
	eq(b.W.Drive.customers[key(DAN)] and b.W.Drive.customers[key(DAN)].state, "joined", "and in Bea's")
	-- Bea summons
	b.W.Drive.Do("CAST", DAN)
	b.W.Drive.Do("END", DAN, "1") w:advance(3)
	w:move(DAN, HOME) w:advance(6)
	return w, a, b
end

test("guild rides: a crew: the captain's switch counts in the window that summoned too", function()
	local w, a, b = crew(LOCK, OURS)
	for _, c in ipairs({ a, b }) do eq(c.W.Drive.Due(c.W.Drive.customers[key(DAN)]), 0, "nothing due in " .. c.player.name .. "'s window") end
	eq(w.tradeOpens or 0, 0, "nobody opens a trade")
	w:advance(30)
	w:leave(DAN) w:advance(20)
	for _, c in ipairs({ a, b }) do eq(c.W.Drive.BlockEntry(key(DAN)), nil, "not blocked in " .. c.player.name .. "'s window") end
	T.clean(w)
end)

test("guild rides: a crew member's own switch does not give away the captain's fare", function()
	local w, a, b = crew(BEA, OURS)
	for _, c in ipairs({ a, b }) do eq(c.W.Drive.Due(c.W.Drive.customers[key(DAN)]), FARE, "the fare is due in " .. c.player.name .. "'s window") end
	eq(w.tradeOpens, 1, "the summoner opens the trade")
	T.clean(w)
end)

test("guild rides: a crew: a guild member who only whispered pays, and no window blocks them by itself", function()
	local w, a, b = crew(LOCK, OURS, true)
	for _, c in ipairs({ a, b }) do eq(c.W.Drive.Due(c.W.Drive.customers[key(DAN)]), FARE, "the fare is due in " .. c.player.name .. "'s window") end
	eq(w.tradeOpens, 1, "the summoner opens the trade")
	w:tradeCancel(w:player(DAN)) w:advance(1)
	w:leave(DAN) w:advance(45)
	for _, c in ipairs({ a, b }) do
		eq(c.W.Drive.BlockEntry(key(DAN)), nil, "not blocked in " .. c.player.name .. "'s window")
		eq(#c.W.Drive.LeftUnpaidList(), 1, "a row for " .. c.player.name)
	end
	T.clean(w)
end)

test("guild rides: the driver's own crew member stays a crew ride, not a guild ride", function()
	local s = scene({})
	s.DR.AddPlainHelper(DAN)
	s.DR.Request(DAN, "manual")
	s.w:advance(6)
	local c = row(s)
	ok(c and c.crewRide, "a crew ride")
	eq(c.guildHouse, nil, "not a guild ride")
	eq(s.DR.Due(c), 0, "nothing due")
	cast(s)
	land(s)
	eq(#lines(s), 0, "a crew ride is not logged")
	leave(s)
	onTheHouse(s, "after leaving")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- A guild member in the group who walks up
---------------------------------------------------------------------------

test("guild rides: a guild member who walks up instead goes off the list, as any rider does", function()
	for _, guild in ipairs({ OURS, OTHER }) do
		local s = scene({ guild = guild })
		join(s, WAYS[1])
		s.w:advance(3)
		s.w:move(DAN, HOME)
		s.w:advance(8)
		eq(row(s), nil, guild .. ": off the list")
		eq(#lines(s), 0, "no ride logged")
		eq(blocked(s), nil, "not blocked")
		T.clean(s.w)
	end
end)
