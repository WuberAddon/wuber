-- 3.0.0: the faults players told of in the two weeks before the bug report came, each played again (broken once more on purpose where it is
-- mended by now), and the report taken from the window a player would have sent it from. The cause has to stand in that text, in plain words:
-- in a verdict line, or in one row of the log. Loaded by tests/run.lua with its helper table T. lua5.1 tests/run.lua "log fault"
-- (WUBER_LOG_SAMPLES=<folder>: each text is written there, <number>.txt)
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)

local ANA, BEA, DEE, DAN, EVE = "Ana Smith", "Bea Jones", "Dee Ward", "Dan Miller", "Eve Moss"
local HOME, FAR = "Undercity", "Orgrimmar"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function shown(text) return "\n" .. text:sub(1, 6000) end
-- (the servers of the game, as its players' ids name them: one whose type Wuber knows, and in fault 4 one it does not)
local SERVER = { [4] = 5807 }
local function report(c, number)
	c.env.UnitGUID = function(u) return u == "player" and "Player-" .. (SERVER[number] or 6841) .. "-0A1B2C3D" or nil end
	local text = c.W.UI.Bug.Report()
	if not SERVER[number] then ok(text:find("server 6841, server type EU-PvE (known for this server)", 1, true), "the server's type, and what it rests on\n" .. text:sub(1, 3000)) end
	local dir = os.getenv("WUBER_LOG_SAMPLES")
	if dir and dir ~= "" then
		local f = assert(io.open(("%s/%02d.txt"):format(dir, number), "wb"))
		f:write(text)
		f:close()
	end
	-- the form of every one: one main cause, at most one "Do this:", the further ones under "Also:"
	local verdict = text:match("Verdict:\n(.-)\n\n") or ""
	local lines = {}
	for l in (verdict .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = l end
	ok(lines[1]:find("^%- "), "the main cause first: " .. verdict)
	local dos = 0
	for i, l in ipairs(lines) do
		if l:find("^Do this: ") then dos = dos + 1 eq(i, 2, "right under the main cause: " .. verdict) end
		if i > 1 and not l:find("^Do this: ") and l ~= "Also:" then ok(l:find("^%- ") and verdict:find("\nAlso:\n", 1, true), "under Also: " .. l) end
	end
	ok(dos <= 1, "one thing to do: " .. verdict)
	return text, verdict, lines[1], lines[2] or ""
end
local function saysNot(text, words, what)
	ok(text:find(words, 1, true) == nil, (what or "the text does not say") .. " \"" .. words .. "\"\n" .. text:sub(1, 3000))
end
local function says(text, words, what)
	ok(text:find(words, 1, true) ~= nil, (what or "the text says") .. " \"" .. words .. "\"" .. shown(text))
end

-- Ana is the captain, Bea a Warlock of her crew, Dee clicks; Dan and Eve are riders without Wuber
local function crew(o)
	o = o or {}
	local s = { w = H.NewWorld({}), cl = {}, D = {} }
	local class = { [ANA] = "WARLOCK", [BEA] = "WARLOCK", [DEE] = "MAGE" }
	for _, n in ipairs({ ANA, BEA, DEE }) do
		local mates = {}
		for _, m in ipairs({ ANA, BEA, DEE }) do
			if m ~= n then mates[#mates + 1] = { name = m, role = class[m] == "WARLOCK" and "lock" or "helper", app = true } end
		end
		s.cl[n] = s.w:addClient(n, { rewrite = o.rewrite, spot = HOME, class = class[n], shards = o.shards or 10, money = 100000, saved = { Wuber = { chars = { [key(n)] = {
			crew = (o.alone and o.alone ~= n) and {} or mates, captain = n == ANA and "" or not o.alone and ANA or "", wizard = true, price = n == ANA and 5000 or 30000 } } } } })
		s.D[n] = s.cl[n].W.Drive
	end
	for _, n in ipairs({ DAN, EVE }) do s.w:addBot(n, { spot = FAR, class = "ROGUE", acceptsInvites = true, money = 1000000 }) end
	function s.group(lead)
		local all = { lead }
		for _, n in ipairs({ ANA, BEA, DEE }) do if n ~= lead then all[#all + 1] = n end end
		s.w:group(all)
	end
	if o.lead then s.group(o.lead) end
	s.w:advance(20)
	return s
end

local function pair(o)
	o = o or {}
	local w = T.newWorld(o.world)
	local d = T.driver(w, ANA, { spot = HOME, shards = 10 })
	local r = T.rider(w, DAN, { spot = FAR, money = 1000000 })
	T.settle(w)
	if o.open ~= false then d.W.Drive.SetOpen(true) w:advance(20) end
	return w, d, r
end

test("log fault 1: the crew is dead in one window: a refusal of the game had switched its crew messages off for good", function()
	-- (mended by now: broken again, a saved mark counts for the crew's messages too)
	local line, broken = '	if cap == "comm" then return false end', 0
	local s = crew({ lead = ANA, rewrite = function(_, file, text)
		if not file:gsub("\\", "/"):find("Core/Runtime.lua", 1, true) then return nil end
		local a, b = text:find(line, 1, true)
		if a then broken = broken + 1 return text:sub(1, a - 1) .. text:sub(b + 1) end
	end })
	ok(broken > 0, "control: the fault is back in")
	local d = s.cl[ANA]
	s.D[ANA].Hello(true)
	-- the game refuses something and names no call; the message of that moment is taken for it, and saved (as it was until 3.0.0)
	local real = d.W.LogRefused
	d.W.LogRefused = function(_, func) return real("comm", func, "a-guess") end
	d:fire("ADDON_ACTION_BLOCKED", "Wuber", "UNKNOWN()")
	d.W.LogRefused = real
	s.w:advance(2)
	if not d.W.IsBlocked("comm") then
		d.W.db.blockedBuild = { [d.W.Build()] = { comm = true } }
		d.W.Fire("BLOCKED", "comm", "UNKNOWN()")
	end
	s.w:advance(90)
	s.D[ANA].SetOpen(true)
	s.D[ANA].SendConfig()
	s.w:advance(60)
	local text, _, main, todo = report(d, 1)
	says(main, "crew messages are switched off", "the main cause is")
	says(main, "a guess", "and says itself that it is one")
	says(main, "the game did not name what it refused")
	says(todo, "/wuber drive retry")
	says(text, "crew.unsent the-game-refuses-crew-messages")
end)

test("log fault 2: crew offers never reach a window: the one who asks is on its own blocked list", function()
	local s = crew({ lead = ANA, alone = ANA })
	local b = s.cl[BEA]
	s.D[BEA].db.blocklist = { [key(ANA)] = { name = ANA, at = "14 Nov" } }
	s.D[ANA].OfferCrew(BEA)
	s.w:advance(30)
	local text, _, main, todo = report(b, 2)
	says(main, "crew1's crew offer was thrown away")
	says(main, "on this window's own blocked list, since 14 Nov")
	says(todo, "take crew1 off the blocked list")
	says(text, "offer.heard on-my-blocked-list", "Bea's window says")
	says(text, "was thrown away")
end)

test("log fault 3: Open jumps back to closed at 50s: the captain's settings undo a click in another window", function()
	local s = crew({ lead = BEA })
	s.D[ANA].SetOpen(true) s.w:advance(6)
	s.D[ANA].SetOpen(false) s.w:advance(6)
	-- stub: until 2.9.13 the newest click did not count; the captain's settings did, always
	for _, n in ipairs({ ANA, BEA }) do s.D[n].HeardSign = function() return false end end
	s.D[BEA].SetPrice(30000)
	s.D[BEA].SetOpen(true)
	s.w:advance(1)
	s.D[ANA].SendConfig()
	s.w:advance(6)
	eq(s.D[BEA].IsOpen(), false, "closed again (the fault)")
	s.w:advance(5)
	local text, verdict, main, todo = report(s.cl[BEA], 3)
	says(main, "crew1", "the main cause names the captain")
	says(main, "closed")
	says(todo, "ask crew1")
	says(text, "drive.closed crew-settings-say-so crew1")
	says(verdict, "the 3g typed here", "and the price")
	says(text, "price.ignored captains-price-counts-here crew1 3g", "gold, not copper:")
	saysNot(text, "30000")
end)

-- a driver only the channel knows: whispers to them come back "No player named" (another type of server, or logged out)
local function ghostBeacon(name)
	return "D~1~" .. table.concat({ HOME, "1458", "620", "380", "10000", "", "open", "3", "3", "H", "2.9.13", "", "0", "0", "", "1" }, "~")
end

test("log fault 4: every driver \"has just closed\": the whispers come back, the names are not on this server", function()
	local w, d, r = pair({ open = false })
	local W = r.W
	local chan = W.CHANNEL or "WuberNet"
	for i, n in ipairs({ "Gus Hill", "Hal Frost", "Ida Lane" }) do
		w:inject(n, ghostBeacon(n), "CHANNEL", r, "WUBER", chan)
		w:advance(0.05)
		local k = key(n)
		if W.drivers[k] then W.RequestRide(k) end
		w:advance(8 + i)
	end
	local text, verdict, main, todo = report(r, 4)
	says(main, "3 of 3 players")
	says(main, "they were offline then, or are on another server")
	says(main, "Wuber does not know this server's type", "and why they were on the list at all")
	says(todo, "server type")
	saysNot(verdict, "declined", "the driver said nothing, so nobody declined:")
	saysNot(text, "reason closed")
	says(text, "(nobody of that name was online here then)")
	says(text, "server type not known (the game does not name it, and nobody picked it in Settings, Server type)")
	says(text, "msg.bounced")
	says(text, "driver.off game-says-no-player-of-that-name")
end)

test("log fault 5: nobody hears this driver: her own messages stopped coming back from the channel", function()
	local w = T.newWorld({ seed = 2 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local d = T.driver(w, ANA, { spot = HOME, shards = 10 })
	T.settle(w, 40)
	d.W.Drive.SetOpen(true)
	w:advance(60)
	for i = 1, 4 do w:muteChannel(d.W.Mod("Net.Channels").Name(i), d) end
	w:advance(1200)
	local text, verdict, main, todo = report(d, 5)
	local W = d.W
	local C = W.Mod("Net.Channels")
	says(main:lower(), "own messages stopped coming back from " .. C.Name(1):lower())
	-- (what the log shows has to be so in the verdict: some did come back)
	says(text, "channel.echo")
	saysNot(verdict, "none of", "some came back:")
	saysNot(text, "in=no", "the channel's line does not contradict itself:")
	saysNot(text, "name 1", "channels by their names:")
	says(text, "Channel: in " .. W.CHANNEL)
	says(text, "in-doubt")
	says(text, "my-messages-did-not-come-back", "why a name was left")
	ok(todo:find("^Do this: "), todo)
	-- each name: what went out and what came back since the login, over every join
	local all, back = 0, 0
	for _, f in ipairs(W.FindLog.NameFacts()) do all, back = all + f.allSent, back + f.allBack end
	ok(back > 0 and all > back, ("control: %d of %d came back"):format(back, all))
end)

test("log fault 6: a Mage who delivers is in nobody's list: nobody hears her on the channel", function()
	local w = T.newWorld({ seed = 2 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local m = E.mage(w, ANA, { level = 60 })
	T.rider(w, BEA, { class = "WARRIOR" })
	T.settle(w, 30)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	for i = 1, 4 do w:muteChannel(m.W.Mod("Net.Channels").Name(i), m) end
	m.W.UI.Show("home")
	w:advance(3)
	m.W.Eats.SignUp()
	eq(m.W.Eats.SetDelivering(true), true, "Delivering: on")
	w:advance(600)
	local text, verdict, main = report(m, 6)
	says(main, "this Mage delivers for Wuber Eats, but as far as Wuber can tell no buyer hears it")
	says(main, "0 of ", "and what that rests on")
	says(main:lower(), "own messages")
	saysNot(verdict, " or ", "one cause, not two to choose from:")
	saysNot(text, "in=no")
	says(text, "eats.delivering on")
	says(text, "eats.riders-hear-me no-nothing-comes-back-from-the-channel")
end)

local function row(s, name) return s.D[ANA].customers[key(name)] end
local function untilState(s, name, state, secs)
	for _ = 1, secs * 10 do
		local c = row(s, name)
		if c and c.state == state then return c end
		s.w:advance(0.1)
	end
	error(name .. " is not " .. state .. " but " .. tostring((row(s, name) or {}).state))
end
test("log fault 7: a rider who has paid is asked for the gold again: they paid, left, came back, and were summoned in the same second", function()
	local s = crew({ lead = ANA })
	s.D[ANA].SetOpen(true) s.w:advance(10)
	s.w:botWhisper(DAN, s.cl[ANA], "summon pls")
	local c = untilState(s, DAN, "joined", 30)
	s.w:advance(2)
	s.D[ANA].Do("PAID", DAN, c.price) s.w:advance(2)
	eq(row(s, DAN).paid, 10000, "paid")
	s.w:leave(DAN)
	s.w:advance(130)
	-- stub: the fault. Wuber counts that gold for the new ride by itself; here it does not find it until the summon is over
	local kept = s.D[ANA].db.paidEarly
	ok(kept and kept[key(DAN)], "control: the gold is remembered")
	for _, D in pairs(s.D) do D.db.paidEarly = {} end -- (every window of the crew has noted it)
	s.w:botWhisper(DAN, s.cl[ANA], "sorry, summon pls")
	for _ = 1, 40 do if row(s, DAN) and row(s, DAN).state == "queued" then s.w:advance(1) end end
	if not (row(s, DAN) and row(s, DAN).state == "joined") then s.w:invite(s.cl[ANA], DAN) end
	untilState(s, DAN, "joined", 40)
	s.D[ANA].Do("CAST", DAN) s.D[ANA].Do("END", DAN, "1") s.w:advance(3)
	s.w:move(DAN, HOME)
	for _ = 1, 600 do if s.D[ANA].trade then break end s.w:advance(0.02) end -- (the trade is open, and nothing paid yet)
	ok(s.D[ANA].trade, "control: the trade is open")
	eq(row(s, DAN).state, "arrived", "control: they have landed and not paid")
	s.D[ANA].db.paidEarly = kept
	local text, _, main, todo = report(s.cl[ANA], 7)
	says(main, "rider1 is asked for 1g, but paid 1g before they left (2 min ago) and came back")
	says(todo, "mark rider1 as paid")
	says(text, "pay.kept left-before-the-summon rider1 1g")
	says(text, "trade.open wuber-asked rider1 1g")
end)

test("log fault 8: the rider picked one town and was booked to another: the button had gone back to a town of its own", function()
	local w = T.newWorld()
	local d1 = T.driver(w, ANA, { spot = HOME, shards = 10 })
	local d2 = T.driver(w, BEA, { spot = "Ratchet", shards = 10 })
	local r = T.rider(w, DAN, { spot = FAR, money = 1000000 })
	T.settle(w)
	d1.W.Drive.SetOpen(true) d2.W.Drive.SetOpen(true)
	w:advance(20)
	local W = r.W
	W.UI.Toggle(true) w:advance(2)
	w:advance(8) -- (past the splash)
	W.SetAdvanced(false) W.UI.HomeView("where") W.UI.Refresh(true) w:advance(2)
	local M = W.Mod("UI.Rider.Confirm")
	local ui = W.UI.state
	local mine, other = "Ratchet", HOME
	if ui.wherePlace == mine then mine, other = other, mine end
	W.UI.Act(M, "tile", mine) w:advance(1)
	-- stub: until 24 December the button took a town of its own when another page had been up
	ui.wherePlace = other
	W.UI.Refresh(true) w:advance(1)
	W.RequestRide(key(ui.wherePlace == HOME and ANA or BEA)) w:advance(6)
	local text, _, main, todo = report(r, 8)
	says(main, mine .. " was tapped, but 1 s later Wuber itself put " .. other .. " on the button")
	says(main, "left over from the page before", "and why that town")
	says(todo, mine)
	says(text, "where.button tapped-by-me " .. mine)
	says(text, "where.button left-over-from-the-page-before " .. other)
	says(text, "Ratchet 1, Undercity 1", "where the drivers on the list go to:")
	says(text, "myride.place by-wuber driver1 " .. other)
end)

test("log fault 9: a rider sits in the group and is not summoned: the Warlock has no Soul Shards", function()
	local s = crew({ lead = ANA, shards = 1 }) -- (with none left nobody new is taken: the last ones go while the rider sits there)
	s.D[ANA].SetOpen(true) s.w:advance(10)
	s.w:botWhisper(DAN, s.cl[ANA], "summon pls")
	s.w:advance(10)
	if not (row(s, DAN) and row(s, DAN).state == "joined") then s.w:invite(s.cl[ANA], DAN) end
	untilState(s, DAN, "joined", 30)
	for name in pairs(s.D) do s.w:player(name).shards = 0 s.cl[name]:fire("BAG_UPDATE_DELAYED") end
	s.w:advance(120)
	local text, _, main, todo = report(s.cl[ANA], 9)
	says(main, "rider1")
	says(main, "no Soul Shards")
	says(main, "crew2 has none either", "the second Warlock too")
	says(todo, "Soul Shards")
	says(text, "shards.now none", "the log has it as well")
	says(text, "button.shows no-soul-shards rider1", "and the button's word")
end)

test("log fault 10: guild rides are free, but a guild member who booked is asked for gold and blocked when they leave", function()
	local w = H.NewWorld({})
	local d = w:addClient(ANA, { spot = HOME, class = "WARLOCK", shards = 10 })
	w:addBot(DAN, { spot = FAR, class = "MAGE", acceptsInvites = true, money = 1000000 })
	w:addBot(EVE, { spot = FAR, class = "MAGE", acceptsInvites = true, money = 1000000 })
	for _, n in ipairs({ ANA, DAN, EVE }) do w:player(n).guild = "Night Shift" end
	w:advance(15)
	local s = { w = w, cl = { [ANA] = d }, D = { [ANA] = d.W.Drive } }
	local DR = d.W.Drive
	DR.SetOpt("guildHouse", true)
	DR.GuildHouseRide = function() return false end -- stub: the fault
	local real = d.W.InMyGuild
	d.W.InMyGuild = function() return false end
	DR.SetOpen(true) w:advance(8)
	local function one(name)
		w:botWhisper(name, d, "summon pls")
		untilState(s, name, "joined", 30)
		DR.customers[key(name)].booked = true -- (their Wuber booked it; only such a ride is free)
		DR.Do("CAST", name) DR.Do("END", name, "1") w:advance(3)
		w:move(name, HOME) w:advance(12)
	end
	one(EVE)
	w:leave(EVE) w:advance(20)
	one(DAN)
	d.W.InMyGuild = real
	local text, verdict, main, todo = report(d, 10)
	says(main, "guild rides are on the house here")
	says(main, "is in this driver's guild")
	says(main, "still costs 1g")
	says(main, "the game's guild list is loaded", "and whether the list was there")
	says(verdict, "rider2, a member of this driver's guild, is on the blocked list")
	says(todo, "take no gold")
	says(text, "Guild list: loaded, 3 players")
	saysNot(text, "guildHouse", "a setting by its words:")
	says(text, "blocked.added left-without-paying rider")
end)

test("log fault 11: nobody gets an invite: a refusal of the game had switched them off", function()
	local s = crew({ lead = ANA })
	local d = s.cl[ANA]
	s.D[ANA].SetOpen(true) s.w:advance(6)
	d.W.db.blockedBuild = { [d.W.Build()] = { invite = true } } -- (saved by an older Wuber, three evenings ago)
	s.w:botWhisper(DAN, d, "summon pls") s.w:advance(5)
	s.w:botWhisper(EVE, d, "summon pls") s.w:advance(60)
	local text, _, main, todo = report(d, 11)
	says(main, "invites are switched off", "the main cause is")
	says(main, "rider1 and rider2 wait", "and who waits for one")
	says(todo, "/wuber drive retry")
	says(text, "button.shows switched-off-after-a-refusal rider1", "the button's own reason:")
	saysNot(text, "no-room-for-the-invite-yet")
	-- and what the driver reads there
	local plan = s.D[ANA].Plan()
	says(plan.sub, "the game refuses addon invites", "the big button says")
	saysNot(plan.sub, "as soon as there is room")
end)

test("log fault 12: the crew card never came: the window was in a fight", function()
	local s = crew({ lead = ANA, alone = ANA })
	s.w:enterCombat(s.cl[BEA])
	s.w:advance(1)
	s.D[ANA].OfferCrew(BEA)
	s.w:advance(15)
	local text, _, main, todo = report(s.cl[BEA], 12)
	says(text, "offer.heard card crew")
	says(text, "card.waits crew-because-combat")
	says(main, "the crew card waits")
	says(main, "in a fight")
	says(todo, "fight")
end)

test("log fault 13: riders ask and nothing happens: the driver is in an instance, so Wuber waits", function()
	local s = crew({ lead = ANA })
	s.D[ANA].SetOpen(true) s.w:advance(6)
	s.cl[ANA].env.IsInInstance = function() return true, "party" end
	s.w:advance(5)
	s.w:botWhisper(DAN, s.cl[ANA], "summon pls") s.w:advance(30)
	local text, verdict, main, todo = report(s.cl[ANA], 13)
	says(main, "in an instance")
	says(main, "rider1")
	says(todo, "leave the instance")
	saysNot(verdict, "Also:", "one cause, one line:")
	says(text, "drive.waits in-an-instance")
end)

test("log fault 14: a player books and never comes into the group: they are in another one", function()
	local w, d, r = pair()
	w:addBot(EVE, { spot = FAR, class = "ROGUE" })
	w:group({ EVE, DAN })
	w:advance(3)
	r.W.RequestRide(key(ANA))
	w:advance(30)
	local text, _, main, todo = report(r, 14)
	says(main, "driver1 was not asked for a ride")
	says(main, "in another group")
	says(todo, "leave the group")
	says(text, "myride.not-asked i-am-in-another-group")
end)

-- a world in which Wuber walks from one channel name to the next, and the game refuses the first name to one player
local function refusedName(who)
	local w = H.NewWorld({ seed = 3 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local cl = {}
	for _, n in ipairs({ ANA, BEA, DAN }) do
		cl[n] = w:addClient(n, { spot = HOME, class = n == DAN and "MAGE" or "WARLOCK", shards = 10 })
		if n == ANA then
			local first = cl[n].W.Mod("Net.Channels").Name(1)
			w:disableChannel(first, function(c) return c.player.name == who end)
		end
		w:advance(3)
	end
	return w, cl
end

test("log fault 15: a rider hears nobody: the game refuses this player the first channel name", function()
	local w, cl = refusedName(DAN)
	cl[ANA].W.SetDriving(true) cl[BEA].W.SetDriving(true)
	w:advance(20)
	cl[DAN].W.UI.Toggle(true)
	w:advance(60)
	local text, verdict, main, todo = report(cl[DAN], 15)
	local W = cl[DAN].W
	local C, worlds = W.Mod("Net.Channels"), W.db.chanCycle.worlds
	local first = C.Name(1)
	-- (2.9.20: about a minute after a refusal the first name is asked once more, from the second seat: ChannelSlots, lookHome)
	local _, times = text:gsub("channel%.notice NOT_ALLOWED_IN_CHANNEL " .. first, "")
	ok(times == 1 or times == 2, "refused once, and at most once more in this minute: " .. times)
	says(main, "the game did not let this player into Wuber's channel " .. first .. (times == 1 and " (1 time, last " or " (" .. times .. " times, last "))
	says(main, " ago: NOT_ALLOWED_IN_CHANNEL)")
	says(main, "Wuber is in " .. W.CHANNEL .. " instead")
	ok(W.CHANNEL ~= first, "control: another name")
	ok(todo:find("^Do this: "), todo)
	saysNot(verdict, "Also:", "one cause, one line:")
	says(text, "channel.notice NOT_ALLOWED_IN_CHANNEL " .. first)
	says(text, first .. ": nothing sent there, nobody else heard, the game refused it " .. times .. "x")
	-- the whole way in one line: asked, refused, the next name, let in, the own message back, the first driver
	local story = text:match("\nChannel since login: ([^\n]+)") or ""
	local at = 0
	for _, step in ipairs({ "window open", "asked for " .. first, first .. ": NOT_ALLOWED_IN_CHANNEL", "left " .. first .. " (the game does not let me in)", "asked for " .. C.Name(2), C.Name(2) .. " let in",
		"my own message came back on " .. C.Name(2), "first driver" }) do
		local p = story:find(step, 1, true)
		ok(p and p > at, step .. ": " .. story)
		at = p
	end
	-- and a refusal Wuber keeps for the next login (the walk's own memory, where it has one)
	worlds[C.world()] = worlds[C.world()] or {}
	local mine = worlds[C.world()]
	mine.refused = { [C.Name(1):lower()] = W.WallNow() - 1500 }
	says(W.UI.Bug.Report(), "remembered: " .. first .. " refused 25 min ago")
end)

---------------------------------------------------------------------------
-- What must not be said: a verdict stands only while it is so, and names no cause that nothing proves
---------------------------------------------------------------------------

local function verdictOf(c)
	local text = c.W.UI.Bug.Report()
	return text:match("Verdict:\n(.-)\n\n") or "", text
end
-- waits until that rider is so in Ana's window
local function untilState(s, name, state, secs)
	for _ = 1, secs * 10 do
		local c = s.D[ANA].customers[key(name)]
		if c and c.state == state then return c end
		s.w:advance(0.1)
	end
	error(name .. " is not " .. state)
end

test("log verdict: a driver who only logged off is \"offline or on another server\", never \"does not exist\"; back and answering, the line is gone", function()
	local w, d, r = pair()
	ok(r.W.drivers[key(ANA)], "control: listed")
	local saved = w:logout(d)
	r.W.RequestRide(key(ANA)) w:advance(8)
	local v, text = verdictOf(r)
	saysNot(text, "do not exist")
	saysNot(text, "no player of that name is on this server")
	says(v, "1 of 1 players whispered in the last 2 hours got nothing")
	says(v, "\"No player named\"")
	says(v, "they were offline then, or are on another server")
	says(text, "1 to players who were offline or on another server", "the messages say it too")
	-- they are back, and the next whisper reaches them
	d = w:addClient(ANA, { spot = HOME, class = "WARLOCK", shards = 10, saved = saved })
	w:advance(30) d.W.Drive.SetOpen(true) w:advance(40)
	r.W.ClearRide()
	ok(r.W.RequestRide(key(ANA)), "control: asked again") w:advance(12)
	eq(r.W.ride and r.W.ride.state ~= "declined", true, "control: they answer")
	saysNot(verdictOf(r), "got nothing", "reached since")
	T.clean(w)
end)

test("log verdict: a crew mate who left the group is \"not in my group\", not \"never heard\"; mates who are not there are no verdict at all", function()
	local s = crew({ lead = ANA })
	s.w:advance(30)
	saysNot(verdictOf(s.cl[ANA]), "not linked", "control")
	s.w:leave(BEA) s.w:advance(10)
	local v, text = verdictOf(s.cl[ANA])
	saysNot(v, "not linked")
	saysNot(v, "has not been heard")
	ok(text:match("\ncrew2: [^\n]*not in my group"), "the crew's line says it: " .. text:sub(1, 1500))
	T.clean(s.w)
	-- a driver alone, eight saved mates who are not there
	local mates = {}
	for i = 1, 8 do mates[i] = { name = "Mate Number" .. string.char(96 + i), role = "lock", app = true } end
	local w = T.newWorld()
	local d = T.driver(w, ANA, { spot = HOME, shards = 10, saved = { Wuber = { chars = { [key(ANA)] = { crew = mates, captain = "", wizard = true } } } } })
	T.settle(w)
	d.W.Drive.SetOpen(true) w:advance(30)
	saysNot(verdictOf(d), "linked")
	T.clean(w)
end)

test("log verdict: why a rider is not summoned is the reason of now: one who was offline for a moment is not \"offline\" any more", function()
	local s = crew({ lead = ANA })
	s.D[ANA].SetOpen(true) s.w:advance(10)
	s.w:botWhisper(DAN, s.cl[ANA], "summon pls")
	untilState(s, DAN, "joined", 30)
	s.w:advance(3)
	local real, off = s.D[ANA].Online, true
	s.D[ANA].Online = function(u, ...) if off and tostring(s.cl[ANA].env.UnitName(u)):find("Dan") then return false end return real(u, ...) end
	s.w:advance(5)
	says(verdictOf(s.cl[ANA]), "rider1 is in the group and not summoned: offline", "while it is so")
	off = false
	s.w:advance(15)
	eq((s.D[ANA].NextSummon() or {}).key, key(DAN), "control: Dan is the next")
	saysNot(verdictOf(s.cl[ANA]), "offline")
	s.w:advance(200)
	saysNot(verdictOf(s.cl[ANA]), "offline", "nor later")
	s.D[ANA].Online = real
	T.clean(s.w)
end)

test("log verdict: summons that failed are named with their reason and how often, until one goes out or the rider lands", function()
	local s = crew({ lead = ANA })
	s.D[ANA].SetOpen(true) s.w:advance(10)
	s.w:botWhisper(DAN, s.cl[ANA], "summon pls")
	untilState(s, DAN, "joined", 30)
	for _ = 1, 3 do s.w:advance(4) s.D[ANA].Do("CAST", DAN) s.w:advance(9) s.D[ANA].Do("END", DAN, "0") end
	s.w:advance(20)
	says(verdictOf(s.cl[ANA]), "- the summon of rider1 failed 3 times, last 26 s ago: portal ended early")
	s.D[ANA].Do("CAST", DAN) s.w:advance(2)
	saysNot(verdictOf(s.cl[ANA]), "failed 3 times", "one is under way")
	s.D[ANA].Do("END", DAN, "1") s.w:advance(3) s.w:move(DAN, HOME) s.w:advance(8)
	saysNot(verdictOf(s.cl[ANA]), "failed 3 times", "landed")
	T.clean(s.w)
end)

test("log verdict: who paused: Wuber after a rider waited 4 minutes, another window of the crew, the player by hand, or before this log", function()
	local w = T.newWorld()
	local d = T.driver(w, ANA, { spot = HOME, shards = 10 }) T.settle(w)
	w:addBot(DAN, { spot = FAR, class = "ROGUE", acceptsInvites = true, money = 1000000 })
	d.W.Drive.SetOpen(true) w:advance(10)
	w:botWhisper(DAN, d, "summon pls") w:advance(320)
	ok(d.W.Drive.IsPaused(), "control: paused")
	local v, text = verdictOf(d)
	saysNot(v, "by hand")
	says(v, "Wuber paused this window")
	says(v, "a rider waited 4 minutes and nobody summoned them")
	saysNot(text, "drive.paused this-window", "the log has one row of it")
	d.W.Drive.SetPaused(false) w:advance(2)
	d.W.Drive.SetPaused(true) w:advance(2)
	says(verdictOf(d), "this window was paused by hand")
	T.clean(w)
	-- the captain's window paused the crew
	local s = crew({ lead = ANA })
	s.D[ANA].SetOpen(true) s.w:advance(20)
	s.D[ANA].SetPaused(true) s.w:advance(5)
	ok(s.D[BEA].IsPaused(), "control: paused there too")
	v = verdictOf(s.cl[BEA])
	saysNot(v, "by hand here")
	says(v, "was paused by crew1's window")
	T.clean(s.w)
	-- the pause of an earlier login: no row says who
	w = T.newWorld()
	d = T.driver(w, ANA, { spot = HOME, shards = 10, saved = { Wuber = { chars = { [key(ANA)] = { paused = true, drive = true, wizard = true } } } } }) T.settle(w)
	w:advance(10)
	if d.W.Drive.IsOpen() and d.W.Drive.IsPaused() then
		v = verdictOf(d)
		saysNot(v, "by hand")
		says(v, "this window is paused (the log does not say by whom)")
	end
	T.clean(w)
end)

test("log verdict: raid summons that paused because the runner lost lead or assist say so, and what to do follows what is so now", function()
	local w = T.newWorld()
	w:addBot("Lea Dorn", { spot = HOME, class = "WARRIOR" })
	local run = w:addClient(DEE, { spot = HOME, class = "DRUID" })
	local lock = w:addClient(BEA, { spot = HOME, class = "WARLOCK", shards = 10 })
	local names = { "Lea Dorn", DEE, BEA }
	for i = 1, 5 do names[i + 3] = "Raider R" .. string.char(96 + i) w:addBot(names[i + 3], { spot = FAR, class = "WARRIOR" }) end
	w:group(names) w:setAssist(DEE, true) T.settle(w)
	local D = run.W.Drive
	ok(D.SetMode("raid")) ok(D.RaidPick(BEA, true)) w:advance(1)
	lock.W.Drive.AnswerOffer(DEE, true) w:advance(3)
	ok(D.SetOpen(true)) w:advance(2)
	w:setAssist(DEE, false) w:advance(3)
	ok(D.IsPaused(), "control: paused")
	local v = verdictOf(run)
	says(v, "Wuber paused this window") says(v, "because raid summons need lead or assist and this player had neither: the raid summons stand still\nDo this: get lead or assist, then press the big button.")
	w:setAssist(DEE, true) w:advance(3)
	ok(D.IsPaused(), "control: still paused")
	says(verdictOf(run), "Do this: press the big button to go on.")
	T.clean(w)
end)

test("log verdict: a price that does not count is told only while the captain's counts: after leaving the crew it is one's own again", function()
	local s = crew({ lead = ANA })
	s.D[BEA].SetPrice(40000) s.w:advance(5)
	says(verdictOf(s.cl[BEA]), "does not count: crew1 is the captain and sets the price", "control")
	s.D[BEA].LeaveCrew() s.w:advance(5)
	eq(s.D[BEA].PriceFrom(), nil, "control: their own price counts")
	saysNot(verdictOf(s.cl[BEA]), "does not count")
	T.clean(s.w)
end)

test("log verdict: a card is held back only until it opens, by whichever way, and only while what holds it back is so", function()
	local w = T.newWorld()
	local r = T.rider(w, DAN, { spot = FAR, money = 1000000 })
	T.settle(w)
	local card = r.W.UI.Float("WuberTestCard", { what = "tip", near = "top", width = 200, title = "x" })
	-- a card that was refused once and that nobody tries again does not wait: the log has it, no verdict does
	w:enterCombat(r)
	ok(not card:Open(), "control: not in a fight")
	local v, text = verdictOf(r)
	says(text, "card.waits tip-because-combat")
	saysNot(v, "card waits")
	w:leaveCombat(r) w:advance(3)
	ok(card:Open(), "control: opened")
	v, text = verdictOf(r)
	says(text, "card.opened tip", "the log has it")
	w:advance(1200)
	saysNot(verdictOf(r), "card waits")
	-- one that does wait, and a newer one that took its place
	w:enterCombat(r)
	r.W.UI.WhenMayOpen("crew", function() end, { key = "crew", every = 1 }) w:advance(3)
	says(verdictOf(r), "the crew card waits, for 3 s now: this window is in a fight", "while it does")
	w:leaveCombat(r)
	saysNot(verdictOf(r), "card waits", "nothing holds it any more")
	local up, _
	r.W.UI.WhenMayOpen("crew", function() up = true end, { key = "crew", every = 1 }) w:advance(60)
	ok(up, "control: it came")
	_, text = verdictOf(r)
	says(text, "card.opened crew", "the log has that one too")
	w:enterCombat(r)
	saysNot(verdictOf(r), "card waits")
	w:leaveCombat(r)
	T.clean(w)
end)

test("log verdict: gold paid before a rider left counts for half an hour: an older entry is no verdict, and a fresh one is counted by itself", function()
	for _, age in ipairs({ 21 * 86400, 600 }) do
		local w, d, r = pair()
		d.W.Drive.db.paidEarly = { [key(DAN)] = { paid = 10000, at = d.env.time() - age } }
		r.W.RequestRide(key(ANA)) w:advance(15)
		local c = d.W.Drive.customers[key(DAN)]
		ok(c and c.state == "joined", "control: in the group")
		eq(d.W.Drive.Due(c), age > 1800 and 10000 or 0, "asked for the fare only when that gold is too long ago")
		saysNot(verdictOf(d), "before they left")
		T.clean(w)
	end
end)

test("log verdict: when nothing is found it says so, and names the newest thing that failed; it never says that all is well", function()
	for _, ev in ipairs({ "summon.failed", "trade.failed", "invite.failed", "whisper.failed", "raid.failed", "eats.order-refused", "eats.not-accepted", "eats.invite-not-sent", "msg.dropped", "offer.unsent", "crew.unsent" }) do
		local w, d = pair()
		saysNot(verdictOf(d), "nothing is switched off", ev)
		d.W.Log(ev, "some-reason", key(DAN)) w:advance(1)
		local v = verdictOf(d)
		ok(v:find("some reason", 1, true), ev .. ": the newest failure is named: " .. v)
		if v:find("no cause found", 1, true) then
			says(v, "- no cause found; read the log below. Newest of what failed:")
			says(v, "1 s ago")
		end
		T.clean(w)
	end
	local w = T.newWorld()
	local r = T.rider(w, DAN, { spot = FAR }) T.settle(w)
	eq((verdictOf(r)), "- no cause found; read the log below")
	T.clean(w)
end)

test("log verdict: a ride the player cancelled says so; one asked for since is no longer \"ended\", nor \"not asked for\"", function()
	local w, d, r = pair()
	r.W.RequestRide(key(ANA)) w:advance(2)
	r.W.CancelRide() w:advance(5)
	local v, text = verdictOf(r)
	saysNot(v, "no reason given")
	says(v, "you cancelled the ride with driver1 5 s ago")
	says(text, "My ride: cancelled by you, with driver1")
	says(text, "myride.cancelled by-me")
	-- asked again, and the driver takes it: the old end is no verdict
	w:advance(90)
	r.W.RequestRide(key(ANA)) w:advance(3)
	ok(r.W.RideActive(), "control: a new ride")
	saysNot(verdictOf(r), "you cancelled")
	-- refused before it was asked, then asked for real
	r.W.CancelRide() w:advance(90)
	r.W.Log("myride.not-asked", "driver-paused", key(ANA)) w:advance(2)
	says(verdictOf(r), "driver1 was not asked for a ride 2 s ago: the driver was paused")
	r.W.RequestRide(key(ANA)) w:advance(3)
	saysNot(verdictOf(r), "was not asked for a ride")
	-- what stood in the way: gone by now, or still there
	r.W.ClearRide() w:advance(30)
	if r.W.InGroup() then w:leave(DAN) w:advance(2) end
	r.W.Log("myride.not-asked", "i-am-in-another-group", key(ANA)) w:advance(2)
	says(verdictOf(r), "the player was in another group\nDo this: ask again.")
	T.clean(w)
end)

test("log verdict: a crew offer thrown away for a list is told only while they are on it", function()
	local s = crew({ lead = ANA, alone = ANA })
	s.D[BEA].db.blocklist[key(ANA)] = { name = ANA, at = "14 Nov" }
	s.D[ANA].OfferCrew(BEA) s.w:advance(5)
	says(verdictOf(s.cl[BEA]), "crew offer was thrown away", "control")
	s.D[BEA].db.blocklist[key(ANA)] = nil
	saysNot(verdictOf(s.cl[BEA]), "crew offer was thrown away")
	T.clean(s.w)
end)

-- (each of these was printed once although it was not so: ten minutes later, or before the rider had joined)
local function alone(money)
	local w = T.newWorld()
	local d = T.driver(w, ANA, { spot = HOME, shards = 10 }) T.settle(w)
	w:addBot(DAN, { spot = FAR, class = "ROGUE", acceptsInvites = true, money = money or 1000000 })
	d.W.Drive.SetOpen(true) w:advance(10)
	return { w = w, cl = { [ANA] = d }, D = { [ANA] = d.W.Drive } }, d, d.W.Drive
end

test("log verdict: gold paid before a rider left is no verdict while they only stand on the list: it is counted as they join", function()
	local s, d, D = alone()
	local w = s.w
	w:botWhisper(DAN, d, "summon pls")
	local c = untilState(s, DAN, "joined", 30) w:advance(2)
	D.Do("PAID", DAN, c.price) w:advance(2)
	w:leave(DAN) w:advance(130)
	w:botWhisper(DAN, d, "sorry, summon pls") w:advance(5)
	c = D.customers[key(DAN)]
	ok(c and c.state ~= "joined" and D.Due(c) > 0 and D.db.paidEarly[key(DAN)], "control: on the list, not in the group, and the gold is remembered")
	local v, text = verdictOf(d)
	saysNot(v, "not counted") saysNot(v, "mark rider1 as paid") saysNot(v, "take no second payment")
	says(text, "paid 1g before they left (2 min ago)", "the rider's own line has the fact")
	D.Invite(c)
	c = untilState(s, DAN, "joined", 30)
	saysNot(verdictOf(d), "not counted", "in the group, counted with the next look")
	w:advance(3)
	eq(D.Due(c), 0, "control: Wuber counted it by itself")
	v, text = verdictOf(d)
	saysNot(v, "not counted") saysNot(text, "before they left (")
	T.clean(w)
end)

test("log verdict: a driver who was offline when they were asked and is heard again: \"were offline then\", and nobody is said to be offline now", function()
	local w, d, r = pair()
	local saved = w:logout(d)
	r.W.RequestRide(key(ANA)) w:advance(8)
	says(verdictOf(r), "they were offline then", "control")
	d = w:addClient(ANA, { spot = HOME, class = "WARLOCK", shards = 10, saved = saved })
	w:advance(20) d.W.Drive.SetOpen(true) w:advance(400)
	ok(r.W.drivers[key(ANA)] and not r.W.drivers[key(ANA)].told, "control: heard and listed again")
	local v, text = verdictOf(r)
	saysNot(v, "got nothing") saysNot(text, "they are offline") saysNot(text, "who is online here")
	says(v, "- driver1 did not get the ride request 7 min ago: they were offline then, and have been heard since\nDo this: ask again.")
	says(text, "My ride: did not reach driver1 (nobody of that name was online here then), ")
	saysNot(text, "reason closed")
	T.clean(w)
end)

test("log verdict: a pause of an older version's setup is not \"by hand\"; the setup of now pauses nobody", function()
	local s, d, D = alone()
	local w, UD = s.w, d.W.Driver
	d.W.UI.Toggle(true) w:advance(2)
	UD.ShowSetup("again") w:advance(5)
	ok(UD.SetupShown() and not D.IsPaused(), "the setup shows and the driver drives on")
	saysNot(verdictOf(d), "paused")
	D.SetPaused(true, "the-setup-is-open") w:advance(5) -- (as versions before 3.0.0 did)
	d.W.Char().youDecideHeld = true
	local v, text = verdictOf(d)
	saysNot(v, "by hand") saysNot(v, "press the big button")
	says(v, "this window is paused while the setup is open")
	says(v, "Do this: finish the setup, or close it.")
	says(text, "drive.paused the-setup-is-open")
	UD.SetupDone() w:advance(3)
	ok(not D.IsPaused(), "control: goes on")
	saysNot(verdictOf(d), "paused")
	T.clean(w)
end)

test("log verdict: a guild member who only stands on the list is not \"still\" asked for gold: the ride is on the house as they come", function()
	local s, d, D = alone()
	local w = s.w
	for _, n in ipairs({ ANA, DAN }) do w:player(n).guild = "Night Shift" end
	D.SetOpt("guildHouse", true) w:advance(15)
	D.SetOpt("autoInvite", false)
	w:botWhisper(DAN, d, "summon pls") w:advance(5)
	local c = D.customers[key(DAN)]
	ok(c, "control: listed")
	c.state, c.gifted, c.guildHouse, c.price = "lead", nil, nil, 10000 -- (as one who is only listed stands there)
	eq(d.W.InMyGuild(DAN), true, "control: of the guild")
	saysNot(verdictOf(d), "still costs")
	T.clean(w)
end)

test("log verdict: a guild member who did not book through Wuber costs what anybody does: no fault", function()
	local s, d, D = alone()
	local w = s.w
	for _, n in ipairs({ ANA, DAN }) do w:player(n).guild = "Night Shift" end
	D.SetOpt("guildHouse", true) w:advance(15)
	w:botWhisper(DAN, d, "summon pls")
	untilState(s, DAN, "joined", 30)
	local c = D.customers[key(DAN)]
	ok(D.Due(c) > 0, "control: the fare")
	saysNot(verdictOf(d), "still costs")
	c.booked, c.gifted, c.guildHouse = true, nil, nil
	says(verdictOf(d), "still costs")
	T.clean(w)
end)

test("log verdict: Open refused, a rider not asked, a town tapped: what stood in the way is told as it was then, and what to do as it is now", function()
	local w, d, r = pair({ open = false })
	d.W.Log("drive.open-refused", "flight") w:advance(600)
	says(verdictOf(d), "Open was refused 10 min ago: the driver was on a flight\nDo this: press Open again.")
	r.W.Log("myride.not-asked", "not-enough-gold", key(ANA)) w:advance(300)
	says(verdictOf(r), "driver1 was not asked for a ride 5 min ago: the player had less gold than the fare")
	r.W.Log("myride.not-asked", "another-ride-is-under-way", key(ANA)) w:advance(300)
	ok(not r.W.RideActive(), "control: no ride now")
	says(verdictOf(r), "another ride of the player was under way then\nDo this: ask again.")
	r.W.Log("myride.not-asked", "i-am-there-already", key(ANA)) w:advance(300)
	says(verdictOf(r), "the player was in that place already")
	-- the town that was tapped, long after that ride was over
	r.W.Log("where.button", "tapped-by-me", nil, "Ratchet") w:advance(1)
	r.W.Log("where.button", "left-over-from-the-page-before", nil, HOME) w:advance(1)
	r.W.Log("myride.place", "by-wuber", key(ANA), HOME) r.W.Log("myride.asked", "", key(ANA)) w:advance(900)
	local v = verdictOf(r)
	says(v, "Ratchet was tapped, but")
	saysNot(v, "tell the driver now") saysNot(v, "cancel and ask again")
	says(v, "look at the town on the button before you press it")
	T.clean(w)
end)

test("log verdict: a channel name that let the player in after all is no refused one, and a window that left on purpose has no trouble", function()
	local w = T.newWorld()
	local r = T.rider(w, DAN, { spot = FAR }) T.settle(w)
	local W = r.W
	local name = W.CHANNEL:lower()
	local real = W.FindLog.NameFacts
	W.FindLog.NameFacts = function()
		return { { name = name, refused = 1, ban = 0, kick = 0, password = 0, sent = 0, back = 0, allSent = 0, allBack = 0 } }
	end
	W.Log("channel.notice", "refused", nil, W.CHANNEL) w:advance(60)
	W.Log("channel.notice", "let-in", nil, W.CHANNEL) w:advance(60)
	local here = W.OnNetwork
	W.OnNetwork = function() return false end
	saysNot(verdictOf(r), "did not let this player into", "let in since")
	W.Log("channel.notice", "refused", nil, W.CHANNEL) w:advance(5)
	says(verdictOf(r), "did not let this player into", "control: refused again")
	-- with the window closed and nobody driving it leaves the channel by itself
	local S = W.Mod("Net.ChannelSlots")
	local on, use = S.on, S.inUse
	S.on, S.inUse = function() return true end, function() return false end
	eq((verdictOf(r)):find("channel", 1, true), nil, "left on purpose")
	S.on, S.inUse = on, use
	W.OnNetwork, W.FindLog.NameFacts = here, real
	T.clean(w)
end)

test("log verdict: a driver whose whisper to a rider came back is not told to ask another driver", function()
	local s, d = alone()
	d.W.Log("msg.bounced", "somebody-else", key(EVE)) s.w:advance(5)
	local v = verdictOf(d)
	says(v, "1 of 1 players whispered in the last 2 hours got nothing")
	saysNot(v, "ask another driver")
	T.clean(s.w)
end)

test("log verdict: a part of the fare, and a wish for another place, are told only while they are so", function()
	local s, d, D = alone()
	local w = s.w
	w:botWhisper(DAN, d, "summon pls")
	local c = untilState(s, DAN, "joined", 30) w:advance(2)
	D.Do("PAID", DAN, 4000) w:advance(2)
	says(verdictOf(d), "rider1 paid 40s of the 1g fare and still owes 60s")
	D.Do("PAID", DAN, 6000) w:advance(2)
	eq(D.Due(c), 0, "control: all paid")
	saysNot(verdictOf(d), "still owes")
	-- one who wants another place: until this window goes there, or they are invited
	w:addBot(EVE, { spot = FAR, class = "ROGUE", acceptsInvites = true, money = 1000000 })
	w:botWhisper(EVE, d, "WTB summon to Ratchet") w:advance(10)
	says(verdictOf(d), "wants Ratchet, this window drives to Undercity: listed, not invited")
	local real = D.ServedPlaces
	D.ServedPlaces = function() return { "Ratchet" } end
	saysNot(verdictOf(d), "wants Ratchet", "this window goes there now")
	D.ServedPlaces = real
	D.Invite(D.customers[key(EVE)]) w:advance(3)
	saysNot(verdictOf(d), "wants Ratchet", "invited")
	T.clean(w)
end)

test("log verdict: invites off after a refusal: by hand, or shards first when nobody has one", function()
	local s = crew({ lead = ANA })
	local d = s.cl[ANA]
	s.D[ANA].SetOpen(true) s.w:advance(30)
	d.W.db.blockedBuild, d.W.db.blockedSure = { [d.W.Build()] = { invite = true } }, true
	says(verdictOf(d), "Until then invite the riders by hand", "there are shards")
	d.W.Drive.Shards = function() return 0 end
	says(verdictOf(d), "Until then invite the riders by hand", "the other Warlock has some")
	s.D[ANA].peers[key(BEA)].shards = 0
	local v = verdictOf(d)
	says(v, "Do this: get Soul Shards first") saysNot(v, "by hand")
	T.clean(s.w)
end)

test("log verdict: a driver who closed while my ride is under way: until they open again, or the summon is on its way", function()
	local w, d, r = pair()
	ok(r.W.RequestRide(key(ANA)), "control: asked") w:advance(3)
	saysNot(verdictOf(r), "driver1 closed")
	d.W.Drive.SetOpen(false) w:advance(5)
	ok(r.W.RideActive(), "control: the ride goes on")
	says(verdictOf(r), "driver1 closed 5 s ago, while this player's ride with them is under way\nDo this: ask driver1 whether they still drive; if not, leave the group and ask another driver.")
	local was = r.W.ride.state
	r.W.ride.state = "summoning"
	saysNot(verdictOf(r), "driver1 closed", "they summon")
	r.W.ride.state = was
	d.W.Drive.SetOpen(true) w:advance(40)
	saysNot(verdictOf(r), "driver1 closed", "open again")
	T.clean(w)
end)

test("log verdict: a rider the driver put on hold did not \"ask for a wait\"", function()
	local s, d, D = alone()
	local w = s.w
	w:enterCombat(d)
	D.SetOpt("autoInvite", false)
	w:botWhisper(DAN, d, "summon pls") w:advance(3)
	local c = D.customers[key(DAN)]
	ok(c, "control: listed") if c.state ~= "queued" then D.SetState(c, "queued") end
	D.SetServeHold(DAN, true) D.SetOpt("autoInvite", true)
	eq(D.WhyNoInvite(), "wants-another-place-or-is-on-hold", "control")
	local v = verdictOf(d)
	saysNot(v, "they asked for")
	says(v, "this driver put them on hold")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Six more for a reader who knows nothing of them: two that are no fault of Wuber's, two with two faults at once, two full of names
-- (WUBER_LOG_SAMPLES2=<folder>: each text is written there, <number>.txt)
---------------------------------------------------------------------------

local function sample(c, number)
	c.env.UnitGUID = function(u) return u == "player" and "Player" .. "-6841-0A1B2C3D" or nil end
	local v, text = verdictOf(c)
	local dir = os.getenv("WUBER_LOG_SAMPLES2")
	if dir and dir ~= "" then
		local f = assert(io.open(("%s/%02d.txt"):format(dir, number), "wb"))
		f:write(text)
		f:close()
	end
	return v, text
end

local function notIn(text, words, what)
	local low = text:lower()
	for _, word in ipairs(words) do
		local at = low:find(word:lower(), 1, true)
		ok(not at, what .. ": \"" .. word .. "\" is in it: " .. text:sub(math.max(1, (at or 1) - 120), (at or 1) + 120))
	end
end

test("log sample 1: two faults: no Soul Shards for the rider who is there, and invites are off after a refusal for the one who waits", function()
	local s = crew({ lead = ANA, shards = 1 }) -- (with none left nobody new is taken)
	local d = s.cl[ANA]
	s.D[ANA].SetOpen(true) s.w:advance(30)
	s.w:botWhisper(DAN, d, "summon pls")
	untilState(s, DAN, "joined", 30)
	for name in pairs(s.D) do s.w:player(name).shards = 0 s.cl[name]:fire("BAG_UPDATE_DELAYED") end
	d:fire("ADDON_ACTION_BLOCKED", "Wuber", "InviteUnit()") s.w:advance(1)
	if not d.W.IsBlocked("invite") then d:fire("ADDON_ACTION_BLOCKED", "Wuber", "InviteUnit()") s.w:advance(1) end
	s.w:botWhisper(EVE, d, "wtb summon") s.w:advance(40)
	local v = sample(d, 1)
	ok(v:find("^%- invites are switched off: the game refused one"), v)
	says(v, "rider1 waits for one\nDo this: get Soul Shards first, without them nobody can be summoned. Then type /wuber drive retry in the chat")
	saysNot(v, "by hand", "no use while nobody has a shard")
	says(v, "\nAlso:\n- rider2 is in the group and can't be summoned by this Warlock: no Soul Shards")
	T.clean(s.w, { violations = true })
end)

test("log sample 2: a rider paid a part of the fare and is still asked for the rest", function()
	local s = crew({ lead = ANA })
	local w = s.w
	s.D[ANA].SetOpen(true) w:advance(10)
	w:botWhisper(DAN, s.cl[ANA], "summon pls")
	untilState(s, DAN, "joined", 30)
	s.D[ANA].Do("CAST", DAN) s.D[ANA].Do("END", DAN, "1") w:advance(3)
	w:move(DAN, HOME) w:advance(4)
	if not w:player(DAN).trade then w:openTrade(DAN, s.cl[ANA]) end
	w:advance(1) w:tradeMoney(w:player(DAN), 5000) w:advance(0.5)
	w:tradeAccept(w:player(DAN)) w:advance(0.5) w:tradeAccept(s.cl[ANA]) w:advance(20)
	local v, text = sample(s.cl[ANA], 2)
	eq(v, "- rider1 paid 50s of the 1g fare and still owes 50s\nDo this: take the missing 50s, or mark rider1 as paid to let it go.")
	says(text, "rider1: arrived")
	says(text, "owes 50s")
	says(text, "pay.")
	T.clean(w, { violations = true })
end)

test("log sample 3: real-looking names: a crew with an error of Wuber's, other addons, a guild and words of the chat", function()
	local names = { "Thorgrim Ashenveil", "Lunavara Dawnbriar", "Quillon Marrowick", "Sedrath Vexmoor", "Imeryn Stillwater" }
	local w = H.NewWorld({})
	local function mates(me) local out = {} for i = 1, 3 do if names[i] ~= me then out[#out + 1] = { name = names[i], role = i < 3 and "lock" or "helper", app = true } end end return out end
	local cl = {}
	for i = 1, 3 do
		cl[i] = w:addClient(names[i], { spot = HOME, class = i < 3 and "WARLOCK" or "PRIEST", shards = 7,
			saved = { Wuber = { chars = { [key(names[i])] = { crew = mates(names[i]), captain = i == 1 and "" or names[1], wizard = true, price = 20000 } } } } })
		w:player(names[i]).guild = "Emberfall Wardens"
		cl[i].addons = { "Wuber", "Details", "WeakAuras", "Leatrix_Plus" }
	end
	for i = 4, 5 do w:addBot(names[i], { spot = FAR, class = "ROGUE", acceptsInvites = true, money = 1000000 }) end
	w:group({ names[1], names[2], names[3] }) w:advance(20)
	local d = cl[1]
	d.W.Drive.SetOpen(true) w:advance(10)
	w:chatFrom(names[5], "WTB summon to Undercity, my brother Imeryn waits there too", "CHANNEL", "Trade") w:advance(2)
	w:botWhisper(names[4], d, "summon pls, Quillon told me you are quick") w:advance(12)
	d.W.Error("Drive.Trade", "Interface/AddOns/Wuber/Drive/Trade.lua:245: attempt to index field 'sedrath vexmoor' (a nil value)")
	d.W.Error("ride", "no answer from Imeryn Stillwater-Argentdawn: C" .. ":\\Use" .. "rs\\thorgrim.a\\Games\\WTF\\Account\\ASHENVEIL77\\SavedVariables\\Wuber.lua:12: '=' expected near 'Lunavara'")
	w:advance(20)
	local v, text = sample(d, 3)
	notIn(text, { "Thorgrim Ashenveil", "Ashenveil", "Lunavara", "Dawnbriar", "Quillon", "Marrowick", "Sedrath", "Vexmoor", "Imeryn", "Stillwater", "Argentdawn", "Emberfall", "Wardens", "brother", "quick", "Users", "thorgrim.a", "ASHENVEIL77", "WTF", "Games" }, "sample 3")
	says(v, "- the saved data in Wuber.lua can't be read (line 12)")
	says(v, "Do this: if you need the old settings and earnings, first copy that file out of the folder SavedVariables. Then type /reload")
	says(v, "\nAlso:\n- 1 error in Wuber's own code")
	says(text, "SavedVariables/Wuber.lua:12", "its plain name, without the folder")
	says(text, "Drive/Trade.lua:245")
	says(text, "Leatrix_Plus", "the other addons stay: they matter")
	d.W.lastError = nil
	T.clean(w, { violations = true })
end)

test("log sample 4: a rider asked for a place this driver does not go to", function()
	local w, d = pair()
	w:addBot(EVE, { spot = FAR, class = "ROGUE", acceptsInvites = true, money = 1000000 })
	w:botWhisper(EVE, d, "WTB summon to Ratchet") w:advance(60)
	local v, text = sample(d, 4)
	eq(v, "- rider1 wants Ratchet, this window drives to Undercity: listed, not invited\nDo this: ask rider1 whether Undercity will do, then click their name in the list to invite them.")
	says(text, "ask.only-listed asks-for-another-place rider1 Ratchet")
	says(text, "rider1: asked in chat")
	T.clean(w)
end)

test("log sample 5: two faults: every whisper comes back, and the one driver who is there costs more than the player has", function()
	local w, _, r = pair()
	local W = r.W
	for i, n in ipairs({ "Gus Hill", "Hal Frost", "Ida Lane" }) do
		w:inject(n, ghostBeacon(n), "CHANNEL", r, "WUBER", W.CHANNEL or "WuberNet")
		w:advance(0.05)
		if W.drivers[key(n)] then W.RequestRide(key(n)) end
		w:advance(8 + i)
	end
	w:player(DAN).money = 2500 w:advance(1)
	eq((W.RequestRide(key(ANA))), nil, "control: not asked")
	w:advance(5)
	local v, text = sample(r, 5)
	says(v, "3 of 3 players whispered in the last 2 hours got nothing")
	says(v, "was not asked for a ride 5 s ago: the player had less gold than the fare")
	says(v, "\nAlso:\n")
	says(text, "myride.not-asked not-enough-gold")
	T.clean(w)
end)

test("log sample 6: real-looking names with special letters: a rider whose driver went away, an error text of another addon, a guild", function()
	local me, lock, other = "\195\137lowen Nachtschatten", "S\195\184ren Lichtbringer", "Marie-Ange Beaulieu"
	local w = T.newWorld()
	local d = T.driver(w, lock, { spot = HOME, shards = 10 })
	local d2 = T.driver(w, other, { spot = "Ratchet", shards = 10 })
	local r = T.rider(w, me, { spot = FAR, money = 1000000 })
	r.addons = { "Wuber", "Bartender4", "ElvUI", "EasyInvite" }
	w:player(me).guild, w:player(lock).guild = "Les Gardiens du Cr\195\169puscule", "Les Gardiens du Cr\195\169puscule"
	T.settle(w)
	d.W.Drive.SetOpen(true) d2.W.Drive.SetOpen(true) w:advance(20)
	ok(r.W.RequestRide(key(lock)), "control: asked") w:advance(3)
	d.W.Drive.SetOpen(false) w:advance(4)
	if r.W.RideActive() then d.W.Drive.Remove(me) w:advance(4) end
	r.W.Error("UI.Home", "Interface/AddOns/Wuber/UI/Rider/Home.lua:88: bad argument #1 to 'format' (string expected, got nil) for " .. lock .. " of Les Gardiens")
	w:chatFrom(other, "WTS summons Ratchet, whisper Marie", "CHANNEL", "Trade")
	w:advance(20)
	local v, text = sample(r, 6)
	says(v, "\nAlso:\n- driver1 closed 28 s ago, while this player's ride with them is under way")
	notIn(text, { "lowen", "Nachtschatten", "ren Licht", "Lichtbringer", "Marie", "-Ange", "Beaulieu", "Gardiens", "puscule", "whisper Marie" }, "sample 6")
	r.W.lastError = nil
	T.clean(w, { violations = true })
end)
