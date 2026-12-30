-- (3.0.0) "Guild rides on the house", from the first word to long after the ride, on the driver's side. Only a ride booked through Wuber
-- is on the house: then a guild member is named no fare, asked for no trade and held nothing against, also when the game names them in
-- the guild only after they left. Who whispers or asks in a chat is quoted, reminded and passed over like anybody; their row says that a
-- booking would be free, and Wuber blocks them never by itself for the fare.
-- lua5.1 tests/run.lua --files=v3_guild_rides/driver_test
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local DAN, EVE, HOME = G.DAN, G.EVE, G.HOME

---------------------------------------------------------------------------
-- Before the ride: what they are told, and what they offer
---------------------------------------------------------------------------

test("v3 guild rides: who asks for the price by whisper is told the price, guild member or not; a guild member who books then rides free", function()
	for _, guild in ipairs({ G.OURS, G.OTHER }) do
		local s = G.scene({ guild = guild, wuber = true })
		s.w:whisper(s.r, G.LOCK, "how much for a summon?", "user")
		s.w:advance(4)
		local c = G.row(s)
		eq(c and c.state, "lead", "control: asked, not invited")
		eq(G.owed(s), "price", "the answer waits for the driver's click")
		local text = s.DR.Text("price", c)
		ok(text:find("3g 37s", 1, true), "the price: " .. text)
		eq(s.DR.GuildHouseHint(c), guild == G.OURS and "Guildie: free with Wuber" or nil, "the row's hint")
		if guild == G.OURS then
			eq(G.ride(s).guildHouse, true, "booked: free")
			eq(s.w.tradeOpens or 0, 0, "no trade")
			G.clean(s, "after asking for the price and booking")
		end
		T.clean(s.w)
	end
end)

-- every way of offering less than the fare, under every rule for low offers
local function market(s) return s.d.player.channels[2] and s.d.player.channels[2].name or "Trade - City" end
local OFFERS = {
	{ "a whisper", function(s) s.w:botWhisper(DAN, s.d, "summon for 20s pls") end },
	{ "a request that Wuber wrote", function(s) s.w:botWhisper(DAN, s.d, "WTB summon to Undercity for 20s") end },
	{ "a request that Wuber wrote for a guild ride", function(s) s.w:botWhisper(DAN, s.d, "WTB summon to Undercity for 0g") end },
	{ "trade chat", function(s) s.w:publicLine(DAN, "Horde", "WTB summon to Undercity 60s", "CHANNEL", market(s)) end },
}
local RULES = {
	{ "low offers are passed over", {} },
	{ "low offers are told the price", { skipLowOffers = false } },
}
for _, how in ipairs(OFFERS) do
	for _, rule in ipairs(RULES) do
		for _, guild in ipairs({ G.OURS, G.OTHER }) do
			local who = guild == G.OURS and "a guild member" or "a stranger"
			test("v3 guild rides: an offer under the fare by " .. how[1] .. " (" .. rule[1] .. "): " .. who .. " is not invited before they know the fare", function()
				local opts = { autoPublic = true }
				for k, v in pairs(rule[2]) do opts[k] = v end
				local s = G.scene({ guild = guild, opts = opts })
				how[2](s)
				s.w:advance(6)
				local c = G.row(s)
				ok(not c or c.state == "lead", "not taken: " .. tostring(c and c.state))
				eq(#(s.w.invites or {}), 0, "no invite")
				if c and guild == G.OURS then
					eq(s.DR.GuildHouseHint(c), "Guildie: free with Wuber")
					if how[1] ~= "trade chat" then eq(s.DR.HeldForPrice(c), G.FARE, "held for the fare") end -- (the whisper back told it)
				end
				T.clean(s.w)
			end)
		end
	end
end

test("v3 guild rides: the whisper back to public chat names a guild member the fare, too", function()
	local s = G.scene({})
	eq(s.DR.FareFor(DAN, HOME), G.FARE, "the fare")
	eq(s.DR.HeldForPrice({ name = DAN, key = G.key(DAN), state = "lead", lowOffer = 100 }), G.FARE, "more than they offered")
	s.w:setGuild(DAN, nil)
	eq(s.DR.FareFor(DAN, HOME), G.FARE, "out of the guild: the fare")
	eq(s.DR.HeldForPrice({ name = DAN, key = G.key(DAN), state = "lead", lowOffer = 100 }), G.FARE)
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- The greeting
---------------------------------------------------------------------------

test("v3 guild rides: the greeting asks for no trade and names no sum; the invite's whisper neither", function()
	local s = G.scene({ wuber = true })
	local c = G.join(s)
	local greet, offer = s.DR.Text("greet", c), s.DR.Text("offer", c)
	eq(greet, "On the house (guild): nothing to pay, no trade. Summon coming from Ana Smith - accept it when it pops")
	ok(offer:find("it's free", 1, true) and not offer:lower():find("trade", 1, true) and not G.names(offer), "the invite: " .. offer)
	-- the driver's own words stay the driver's
	ok(s.DR.SetTemplate("greet", "Hello {name}, off to {dest} we go"), "saved")
	eq(s.DR.Text("greet", c), "Hello Dan, off to Undercity we go")
	T.clean(s.w)
	s = G.scene({ wuber = true, guild = G.OTHER })
	c = G.join(s)
	greet = s.DR.Text("greet", c)
	ok(greet:find("3g 37s", 1, true) and greet:find("trade", 1, true), "a stranger's greeting is as it was: " .. greet)
	T.clean(s.w)
end)

test("v3 guild rides: the greeting after a booking is free of sums, and the row's hint is there, in every language the game has", function()
	for _, lang in ipairs({ "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		local s = G.scene({ wuber = true, locale = lang })
		local W, DR = s.d.W, s.DR
		s.w:whisper(s.r, G.LOCK, "how much for a summon?", "user")
		s.w:advance(4)
		local price = DR.Text("price", G.row(s))
		ok(price:find("3g 37s", 1, true), lang .. ": the usual quote before they book: " .. price)
		local hint, plain = DR.GuildHouseHint(G.row(s)), "Guildie: free with Wuber"
		ok(hint and hint ~= plain and hint:find("Wuber", 1, true), lang .. ": the hint is translated: " .. tostring(hint))
		local c = G.join(s)
		local text = DR.Text("greet", c)
		ok(#text <= DR.TEXT_MAX, lang .. ": fits a whisper: " .. #text)
		ok(text:find("Ana", 1, true) and not text:find("[{}]"), lang .. ": says who summons: " .. text)
		local own = W.L["On the house (guild): nothing to pay, no trade."]
		ok(own ~= "On the house (guild): nothing to pay, no trade.", lang .. ": control: translated")
		eq(text:find(own, 1, true), 1, lang .. ": in the driver's language: " .. text)
		ok(not G.names(text), lang .. ": no sum: " .. text)
		T.clean(s.w)
	end
end)

---------------------------------------------------------------------------
-- The game names them in the guild only after they have left
---------------------------------------------------------------------------

test("v3 guild rides: the roster comes just after they left: nobody is blocked, and it is one free ride", function()
	local s = G.scene({ wuber = true, roster = "late" })
	local c = G.ride(s)
	eq(s.DR.Due(c), G.FARE, "control: the game has not said that they are in the guild")
	G.leave(s, DAN, 0.5)
	ok(s.DR.owing[G.key(DAN)], "control: about to be decided")
	s.load()
	s.w:advance(20)
	G.clean(s, "left")
	local l = G.lines(s)
	eq(#l, 1, "one line in the earnings log")
	ok(l[1] and l[1]:match("^%d+,0,") and l[1]:find(",g,0$"), "a guild ride at 0g: " .. tostring(l[1]))
	eq(s.DR.Stats().rides, 1, "one ride")
	eq(s.DR.Stats().copper, 0, "no gold")
	T.clean(s.w)
end)

test("v3 guild rides: the roster is there when the decision falls, without a word from the game: nobody is blocked", function()
	local s = G.scene({ wuber = true, roster = "late" })
	G.ride(s)
	local fire = s.d.fire
	s.d.fire = function(self, event, ...) if event ~= "GUILD_ROSTER_UPDATE" then return fire(self, event, ...) end end -- stub: the event is lost
	G.leave(s, DAN, 0.5)
	s.load()
	s.w:advance(10)
	s.d.fire = fire
	G.clean(s, "left")
	T.clean(s.w)
end)

test("v3 guild rides: the roster comes after Wuber's decision: the row goes, with the mail record and the whisper; nobody was blocked meanwhile", function()
	local s = G.scene({ wuber = true, roster = "late" })
	G.ride(s)
	G.leave(s, DAN, 10)
	eq(G.blocked(s), nil, "the game can't say yet: not blocked")
	ok(s.DR.owing[G.key(DAN)], "control: waiting for the list")
	s.w:advance(25)
	eq(G.blocked(s), nil, "half a minute later neither")
	eq(#s.DR.LeftUnpaidList(), 1, "a row for the driver")
	ok(s.DR.MailRecord(DAN), "control: on the list of riders who owe")
	eq(G.owed(s), "mailpay", "control: a whisper about paying by mail waits")
	s.load()
	G.clean(s, "the roster is here")
	eq(G.owed(s), "", "no whisper is owed")
	eq(#G.lines(s), 1, "one line")
	s.w:move(DAN, G.FAR)
	s.w:advance(60)
	eq(s.DR.Due(G.join(s)), 0, "and the next ride is given, for nothing")
	T.clean(s.w)
end)

test("v3 guild rides: they left with the summon window open, the row for the driver goes when the roster comes", function()
	local s = G.scene({ wuber = true, roster = "late" })
	G.join(s)
	G.cast(s)
	G.leave(s, DAN, 5)
	eq(#s.DR.LeftUnpaidList(), 1, "control: Block or let it go?")
	s.load()
	G.clean(s, "the roster is here")
	T.clean(s.w)
end)

test("v3 guild rides: part of the fare paid, then they left, then the roster came: the rest is let go and the gold stays counted", function()
	local s = G.scene({ wuber = true, roster = "late" })
	G.ride(s)
	local p = s.w:player(DAN)
	if not p.trade then ok(s.w:openTrade(s.d.player, p), "a trade") end
	s.w:advance(1)
	s.w:tradeMoney(p, 2000)
	s.w:tradeAccept(s.d.player)
	s.w:tradeAccept(p)
	s.w:advance(4)
	G.leave(s, DAN, 35)
	eq(#s.DR.LeftUnpaidList(), 1, "control: a row for the rest")
	s.load()
	G.clean(s, "the roster is here")
	eq(s.DR.Stats().copper, 2000, "20s taken")
	eq(#G.lines(s), 1, "one line")
	T.clean(s.w)
end)

test("v3 guild rides: what the driver blocked by hand stays, and so does a stranger's block", function()
	-- by the button of the row "left after the summon"
	local s = G.scene({ wuber = true, roster = "late" })
	G.join(s)
	G.cast(s)
	G.leave(s, DAN, 5)
	ok(s.DR.BlockLeftUnpaid(G.key(DAN)), "the driver's own click")
	s.load()
	ok(G.blocked(s), "blocked by hand: stays")
	T.clean(s.w)
	-- for another reason, after Wuber had done it
	s = G.scene({ wuber = true, roster = "late" })
	G.ride(s)
	G.leave(s, DAN, 10)
	s.DR.Blacklist(DAN, "rude")
	s.load()
	eq(G.blocked(s) and G.blocked(s).reason, "rude", "the driver's own reason: stays")
	T.clean(s.w)
	-- a stranger
	s = G.scene({ wuber = true, roster = "late", guild = G.OTHER })
	G.ride(s)
	G.leave(s, DAN, 10)
	eq(G.blocked(s), nil, "not before the game can say who is in the guild")
	s.load()
	s.w:advance(2)
	ok(G.blocked(s) and s.DR.MailRecord(DAN), "a stranger who did not pay: as ever")
	T.clean(s.w)
end)

test("v3 guild rides: blocks saved by an earlier Wuber are left alone: nothing in them says that the ride was free", function()
	local s = G.scene({ wuber = true })
	s.DR.db.blocklist[G.key(DAN)] = { reason = s.DR.NONPAY_REASON .. " (1g)", at = "20 Dec" }
	s.DR.GuildHouseSweep()
	s.d = s.w:reload(s.d)
	s.DR = s.d.W.Drive
	s.w:advance(20)
	ok(G.blocked(s), "stays until the driver takes it off")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- In and out of the guild while the ride runs; another server
---------------------------------------------------------------------------

test("v3 guild rides: who joins the guild on the way rides free from then on, and who leaves it on the way still does", function()
	for _, at in ipairs({ "joined", "waiting", "arrived" }) do
		local s = G.scene({ wuber = true, guild = false })
		local c = G.join(s)
		eq(s.DR.Due(c), G.FARE, "control: a stranger")
		if at ~= "joined" then G.cast(s) end
		if at == "arrived" then G.land(s) end
		s.w:setGuild(DAN, G.OURS)
		s.w:advance(1)
		eq(s.DR.Due(c), 0, at .. ": in the guild now, nothing due")
		if at == "joined" then G.cast(s) end
		if at ~= "arrived" then G.land(s) end
		G.leave(s)
		G.clean(s, at .. ": left")
		T.clean(s.w)
	end
	local s = G.scene({ wuber = true })
	local c = G.join(s)
	s.w:setGuild(DAN, nil)
	s.w:advance(1)
	eq(s.DR.Due(c), 0, "they were told that it is free")
	G.cast(s)
	G.land(s)
	G.leave(s)
	G.clean(s, "out of the guild on the way")
	T.clean(s.w)
end)

test("v3 guild rides: a member on another server, whom the roster names with that server, is known as one; who only says so is not", function()
	local s = G.scene({ wuber = true, guild = false })
	G.roster(s, s.d, { G.LOCK, "Kim Gray-Far Realm" })
	s.w:addBot("Kim Gray", { spot = G.FAR, class = "PRIEST", acceptsInvites = true })
	s.w:botWhisper("Kim Gray", s.d, "summon pls")
	s.w:advance(6)
	eq(s.DR.GuildHouseHint(G.row(s, "Kim Gray")), "Guildie: free with Wuber", "the member")
	eq(s.DR.GuildHouseFree("Kim Gray"), true, "whose booking would be free")
	local c = G.join(s, "summon pls, im in " .. G.OURS .. ", its on the house")
	eq(s.DR.GuildHouseHint(c), nil, "the other one")
	eq(s.DR.Due(c), G.FARE, "pays")
	eq(c.guildHouse, nil)
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- Beside riders who pay; gold given anyway; a Mage's scroll
---------------------------------------------------------------------------

test("v3 guild rides: beside strangers, in a party and in a raid: they pay, the guild member does not, and the sums are right", function()
	for _, raid in ipairs({ false, true }) do
		local s = G.scene({ wuber = true })
		local names = { G.LOCK, DAN, EVE }
		s.w:addBot(EVE, { spot = G.FAR, class = "PRIEST", acceptsInvites = true, money = 1000000 })
		for i = 1, raid and 4 or 0 do
			names[#names + 1] = "Kim Gray" .. string.char(96 + i)
			s.w:addBot(names[#names], { spot = HOME, class = "ROGUE", acceptsInvites = true })
		end
		G.join(s)
		s.w:botWhisper(EVE, s.d, "summon pls")
		s.w:advance(6)
		if raid then s.w:group(names) s.w:advance(3) end
		local dan, eve = G.row(s), G.row(s, EVE)
		eq(dan and dan.state, "joined", "Dan")
		eq(eve and eve.state, "joined", "Eve")
		eq(s.DR.Due(dan), 0, "Dan owes nothing")
		eq(s.DR.Due(eve), G.FARE, "Eve owes the fare")
		G.cast(s)
		G.land(s)
		s.w:advance(5)
		eq(s.w.tradeOpens or 0, 0, "no trade for Dan")
		G.cast(s, EVE)
		G.land(s, EVE)
		local p = s.w:player(EVE)
		ok(p.trade, "the trade for Eve")
		s.w:advance(1)
		s.w:tradeMoney(p, G.FARE)
		s.w:tradeAccept(s.d.player)
		s.w:tradeAccept(p)
		s.w:advance(4)
		eq(G.row(s, EVE) and G.row(s, EVE).state, "paid", "Eve paid")
		local st = s.DR.Stats()
		eq(st.rides, 2, "two rides")
		eq(st.copper, G.FARE, "one fare")
		eq(st.tips, 0, "no tip")
		eq(#G.lines(s), 1, "one line for Dan")
		G.leave(s)
		G.clean(s, "Dan left")
		T.clean(s.w)
	end
end)

test("v3 guild rides: gold that they give anyway is a tip, and the ride stays one ride", function()
	local s = G.scene({ wuber = true })
	G.ride(s)
	local p = s.w:player(DAN)
	ok(s.w:openTrade(p, s.d.player) or s.w:openTrade(s.d.player, p), "Dan opens a trade")
	s.w:advance(1)
	s.w:tradeMoney(p, 5000)
	s.w:tradeAccept(s.d.player)
	s.w:tradeAccept(p)
	s.w:advance(4)
	local st = s.DR.Stats()
	eq(st.rides, 1, "one ride")
	eq(st.copper, 5000, "50s")
	eq(st.tips, 5000, "all of it a tip")
	G.leave(s)
	G.clean(s, "left")
	T.clean(s.w)
end)

test("v3 guild rides: a Mage of the guild who takes a scroll instead is not blocked, a stranger still is", function()
	for _, guild in ipairs({ G.OURS, G.OTHER }) do
		local s = G.scene({ wuber = true, guild = guild })
		G.join(s)
		s.DR.OnPartySpellcast("UNIT_SPELLCAST_START", "party1", nil, s.DR.SCROLL_SPELL_ID)
		eq(G.blocked(s) ~= nil, guild == G.OTHER, guild)
		T.clean(s.w)
	end
end)

---------------------------------------------------------------------------
-- The next ride of somebody whose last one was a guild ride
---------------------------------------------------------------------------

-- Dan's Wuber asks once more, at a price it heard long ago
local function again(s, price)
	s.w:move(DAN, G.FAR)
	s.w:advance(2)
	s.r.W.drivers[G.key(G.LOCK)].price = price -- stub: Dan has not heard the fare for longer than an old one counts
	ok(s.r.W.RequestRide(G.key(G.LOCK)), "asked")
	s.w:advance(8)
end

test("v3 guild rides: after a guild ride, with the setting off again or the guild left, a price under the fare is refused as from anybody", function()
	for _, how in ipairs({ "the setting is off", "Dan has left the guild" }) do for _, landed in ipairs({ true, false }) do
		local s = G.scene({ wuber = true })
		G.ride(s)
		s.w:advance(20)
		if not landed then s.DR.SetState(G.row(s), "done") end
		if how == "the setting is off" then s.DR.SetOpt("guildHouse", false) else s.w:setGuild(DAN, nil) end
		s.w:advance(5)
		local id = s.r.W.ride and s.r.W.ride.id
		again(s, 6000)
		local c, ride = G.row(s), s.r.W.ride
		ok(not c or c.state == "lead" or c.guildHouse, how .. ": no new ride at 60s (" .. tostring(c and c.state) .. ", " .. tostring(c and s.DR.Due(c)) .. " due)")
		ok(ride and ride.id ~= id and (ride.state == "declined" or ride.state == "failed" or ride.price == G.FARE), how .. ": Dan is told the fare first: " .. tostring(ride and ride.state))
		eq(s.w.tradeOpens or 0, 0, "no trade")
		eq(s.DR.GuildHouseFree(DAN), false, how .. ": the next ride is no free one")
		T.clean(s.w)
	end end
end)

test("v3 guild rides: after a guild ride the next one booked is free as well, also at an old price, and one asked for by whisper is not; after a ride given as a gift, too", function()
	for _, first in ipairs({ "guild", "gift" }) do for _, way in ipairs({ "request", "whisper" }) do
		local s = G.scene({ wuber = way == "request", set = first == "guild" and way == "request" })
		G.join(s)
		if first == "gift" or way == "whisper" then ok(s.DR.GiftRide(G.row(s)), "a gift") end
		G.cast(s)
		s.w:move(DAN, HOME)
		s.w:advance(26)
		s.DR.SetOpt("guildHouse", true)
		s.w:advance(2)
		eq(s.DR.GuildHouseFree(DAN), true, first .. ": the next ride is one on the house")
		if way == "request" then
			again(s, 6000)
		else
			G.leave(s)
			s.w:move(DAN, G.FAR)
			s.w:advance(300) -- (one who has just landed and left is listed for a click)
			s.w:botWhisper(DAN, s.d, "summon pls")
			s.w:advance(8)
		end
		local c = G.row(s)
		eq(c and c.state, "joined", first .. ", " .. way .. ": taken")
		if way == "whisper" then
			eq(s.DR.Due(c), G.FARE, first .. ": not booked, so the fare")
			eq(c.guildHouse, nil)
			eq(s.DR.GuildHouseHint(c), "Guildie: free with Wuber", first .. ": and the hint")
			T.clean(s.w)
		else
		eq(s.DR.Due(c), 0, first .. ", " .. way .. ": for nothing")
		eq(c.guildHouse, true)
		T.clean(s.w)
		end
	end end
end)

---------------------------------------------------------------------------
-- Only the whisper arrives, and the game has not loaded the guild list
---------------------------------------------------------------------------

local ZERO = "WTB summon to Undercity for 0g"

test("v3 guild rides: only the whisper \"for 0g\" arrives and the guild list is not loaded: Wuber loads it; the whisper alone books nothing, the booking takes them for nothing", function()
	for _, rule in ipairs(RULES) do
		local s = G.scene({ wuber = true, roster = "late", opts = rule[2] })
		local asked = 0
		s.d.env.C_GuildInfo = { GuildRoster = function() asked = asked + 1 end } -- stub: counted; s.load is the game's answer
		s.w:advance(16)
		s.w:whisper(s.r, G.LOCK, ZERO, "user")
		s.w:advance(2)
		local c = G.row(s)
		eq(c and c.state, "lead", rule[1] .. ": on the driver's list at once, for a click")
		ok(asked >= 1, "the game is asked for the guild list")
		eq(G.owed(s), "", "and nothing is whispered yet")
		s.load()
		s.w:advance(6)
		c = G.row(s)
		eq(c and c.state, "lead", rule[1] .. ": the list is here, a guild member: still for the driver to say")
		eq(s.DR.GuildHouseHint(c), "Guildie: free with Wuber", "with the hint")
		eq(s.DR.HeldForPrice(c), G.FARE, "and the fare before any invite")
		eq(s.DR.Due(G.join(s)), 0, "they book: for nothing")
		G.cast(s)
		G.land(s)
		G.free(s, rule[1])
		G.leave(s)
		eq(s.DR.Stats().rides, 1, "one ride")
		T.clean(s.w)
	end
end)

test("v3 guild rides: they cancel by whisper while the guild list is not loaded: not invited when it comes, unless they ask again", function()
	for _, rule in ipairs(RULES) do for _, again in ipairs({ false, true }) do
		local s = G.scene({ roster = "late", opts = rule[2] })
		s.w:botWhisper(DAN, s.d, ZERO)
		s.w:advance(3)
		eq(G.row(s) and G.row(s).state, "lead", rule[1] .. ", control: waiting")
		s.w:botWhisper(DAN, s.d, "sorry, I have to cancel my summon")
		s.w:advance(3)
		if again then
			s.w:botWhisper(DAN, s.d, ZERO)
			s.w:advance(3)
		end
		s.load()
		s.w:advance(20)
		local p = s.w:player(DAN)
		eq((p.group or p.pendingInvite) and true or false, false, rule[1] .. ": not invited: they have not booked")
		if again then eq(G.row(s) and G.row(s).state, "lead", rule[1] .. ": they asked again: on the driver's list") end
		if not again then eq(G.owed(s), "", rule[1] .. ": and not whispered to") end
		T.clean(s.w)
	end end
end)

test("v3 guild rides: the list never comes: the whisper \"for 0g\" stays on the driver's list, and their click tells the fare, then takes the rider", function()
	for _, rule in ipairs(RULES) do
		local s = G.scene({ roster = "late", opts = rule[2] })
		s.w:botWhisper(DAN, s.d, ZERO)
		s.w:advance(60)
		local c = G.row(s)
		eq(c and c.state, "lead", rule[1] .. ": a minute later still there")
		s.DR.Request(DAN, "manual")
		s.w:advance(6)
		eq(G.row(s).state, "lead", "the first click")
		eq(G.owed(s), "price", "tells the fare")
		s.DR.FareHeard(G.row(s)) -- (sent)
		s.DR.Request(DAN, "manual")
		s.w:advance(6)
		c = G.row(s)
		eq(c and c.state, "joined", "the next one invites them")
		s.load()
		s.w:advance(2)
		eq(s.DR.Due(c), G.FARE, "and once the game names them they pay all the same: not booked")
		eq(s.DR.GuildHouseHint(c), "Guildie: free with Wuber")
		eq(#s.d.player.group.members, 2, "one rider, once")
		T.clean(s.w)
	end
end)

test("v3 guild rides: the list says that a \"for 0g\" is no guild member: they get what anybody with too low an offer gets", function()
	for i, rule in ipairs(RULES) do
		local s = G.scene({ roster = "late", guild = G.OTHER, opts = rule[2] })
		s.w:botWhisper(DAN, s.d, ZERO)
		s.w:advance(2)
		s.load()
		s.w:advance(8)
		local c = G.row(s)
		ok(not s.w:player(DAN).group and not s.w:player(DAN).pendingInvite, rule[1] .. ": not invited")
		if i == 1 then
			eq(c, nil, "passed over")
			eq(s.DR.lastLowSkip and s.DR.lastLowSkip.name, DAN, "and noted as such")
		else
			eq(c and c.state, "lead", "listed")
			eq(G.owed(s), "price", "told the price first")
			ok(s.DR.Text("price", c):find("3g 37s", 1, true), "which is the fare")
		end
		T.clean(s.w)
	end
end)

test("v3 guild rides: a stranger's \"for 0g\" with the list loaded, or with the setting off, waits for nothing", function()
	for _, o in ipairs({ { guild = G.OTHER }, { set = false }, { set = false, roster = "late" } }) do
		local s = G.scene(o)
		s.w:botWhisper(DAN, s.d, ZERO)
		s.w:advance(3)
		eq(G.row(s), nil, "passed over at once, as before")
		T.clean(s.w)
	end
end)

test("v3 guild rides: the list shows them as offline still: the same as no list, and the new list brings the hint", function()
	local s = G.scene({})
	local info = s.d.env.GetGuildRosterInfo
	s.d.env.GetGuildRosterInfo = function(i) -- stub: the list from before Dan came online
		local name = info(i)
		if name then return name, "Member", 2, 60, "Mage", G.FAR, "", "", name ~= DAN end
	end
	s.w:botWhisper(DAN, s.d, ZERO)
	s.w:advance(2)
	eq(G.row(s) and G.row(s).state, "lead", "waiting")
	s.d.env.GetGuildRosterInfo = info
	s.d:fire("GUILD_ROSTER_UPDATE", false)
	s.w:advance(6)
	eq(G.row(s) and G.row(s).state, "lead", "not booked: not taken by itself")
	eq(s.DR.GuildHouseHint(G.row(s)), "Guildie: free with Wuber")
	T.clean(s.w)
end)

test("v3 guild rides: whisper and request together while the list is not loaded: one row, one invite, one free ride", function()
	for _, first in ipairs({ "whisper", "request" }) do
		local s = G.scene({ wuber = true, roster = "late" })
		local text = s.r.W.RequestWhisper(G.key(G.LOCK))
		eq(text, ZERO, "control: the rider's own whisper")
		if first == "whisper" then s.w:whisper(s.r, G.LOCK, text, "user") s.w:advance(1) end
		ok(s.r.W.RequestRide(G.key(G.LOCK)), "asked")
		if first == "request" then s.w:advance(1) s.w:whisper(s.r, G.LOCK, text, "user") end
		s.w:advance(2)
		s.load()
		s.w:advance(6)
		if not s.r.W.InGroup() and s.w:player(DAN).pendingInvite then s.r.env.AcceptGroup() s.w:advance(2) end
		local n = 0
		for _ in pairs(s.DR.customers) do n = n + 1 end
		eq(n, 1, first .. " first: one row")
		local c = G.row(s)
		eq(c.state, "joined", first .. " first: in the group")
		ok(c.wuberRide, "with the ride of their Wuber")
		G.cast(s)
		G.land(s)
		G.free(s, first .. " first")
		eq(s.r.W.ride and s.r.W.ride.price, 0)
		T.clean(s.w)
	end
end)

---------------------------------------------------------------------------
-- A guild member who did not book: what the row says, and a booking while they are on the list
---------------------------------------------------------------------------

local HINT = "Guildie: free with Wuber"

-- Dan (with Wuber) whispers Ana and is brought to a state of the list
local function whispered(o, at)
	o.wuber = true
	local s = G.scene(o)
	s.w:whisper(s.r, G.LOCK, at == "lead" and "how much for a summon?" or "summon pls", "user")
	s.w:advance(4)
	if at ~= "lead" and at ~= "invited" then
		if s.w:player(DAN).pendingInvite then s.r.env.AcceptGroup() s.w:advance(2) end
		if at ~= "joined" then G.cast(s) end
		if at == "arrived" then G.land(s) end
	end
	eq(G.row(s) and G.row(s).state, at, "control")
	return s
end
local function closeTrade(s)
	local p = s.w:player(DAN)
	if p.trade then s.w:tradeCancel(p) s.w:advance(1) end
end

for _, at in ipairs({ "lead", "invited", "joined", "waiting", "arrived" }) do
	test("v3 guild rides: a guild member who whispered (" .. at .. ") books in Wuber: the row is free at once and nothing more is asked", function()
		local s = whispered({}, at)
		local c = G.row(s)
		eq(s.DR.Due(c), G.FARE, "control: the fare")
		eq(s.DR.GuildHouseHint(c), HINT, "control: the hint")
		closeTrade(s)
		local trades = s.w.tradeOpens or 0
		if at == "arrived" then s.w:move(DAN, G.FAR) s.w:advance(2) end -- (nobody books a ride to where they stand)
		ok(s.r.W.RequestRide(G.key(G.LOCK)), "booked")
		s.w:advance(1)
		c = G.row(s)
		eq(s.DR.Due(c), 0, "nothing due")
		eq(c.guildHouse, true, "a guild ride")
		eq(s.DR.GuildHouseHint(c), nil, "no hint any more")
		eq(s.r.W.ride and s.r.W.ride.price, 0, "Dan's Wuber says so")
		s.w:advance(3)
		if s.w:player(DAN).pendingInvite then s.r.env.AcceptGroup() s.w:advance(2) end
		if at == "lead" or at == "invited" or at == "joined" then G.cast(s) end
		if at ~= "arrived" then G.land(s) end
		s.w:advance(30)
		eq(s.w.tradeOpens or 0, trades, "no trade after the booking")
		ok(not G.owed(s):find("pay", 1, true), "no reminder: " .. G.owed(s))
		G.leave(s)
		G.clean(s, at)
		local l = G.lines(s)
		eq(#l, 1, "one line")
		ok(l[1] and l[1]:find(",g,0$"), "a guild ride: " .. tostring(l[1]))
		T.clean(s.w)
	end)
end

for _, how in ipairs({ "paused", "last ride" }) do
	test("v3 guild rides: the booking of a guild member who is in the group already counts while the driver is " .. how .. "; a stranger's is as it was", function()
		for _, guild in ipairs({ G.OURS, G.OTHER }) do
			local s = whispered({ guild = guild }, "joined")
			if how == "paused" then s.DR.SetPaused(true) else s.DR.LastRide = function() return true end end -- stub: the last ride
			ok(s.r.W.RequestRide(G.key(G.LOCK)), "Dan's Wuber has not heard it yet")
			s.w:advance(4)
			local c = G.row(s)
			eq(s.DR.Due(c), guild == G.OURS and 0 or G.FARE, how .. ", " .. guild)
			eq(c.state, "joined", "still in the group")
			T.clean(s.w)
		end
	end)
end

test("v3 guild rides: a list that comes later frees a booking that came while the driver was paused", function()
	local s = whispered({ roster = "late" }, "joined")
	s.DR.SetPaused(true)
	s.r.W.RequestRide(G.key(G.LOCK))
	s.w:advance(3)
	eq(s.DR.Due(G.row(s)), G.FARE, "control: not known yet")
	s.load()
	eq(s.DR.Due(G.row(s)), 0, "known now")
	T.clean(s.w)
end)

test("v3 guild rides: part of the fare paid, then booked: the rest is let go, and the gold stays counted once", function()
	local s = whispered({}, "arrived")
	local p = s.w:player(DAN)
	if not p.trade then ok(s.w:openTrade(s.d.player, p), "a trade") end
	s.w:advance(1)
	s.w:tradeMoney(p, 2000)
	s.w:tradeAccept(s.d.player)
	s.w:tradeAccept(p)
	s.w:advance(4)
	eq(s.DR.Due(G.row(s)), G.FARE - 2000, "control: the rest is due")
	s.w:move(DAN, G.FAR)
	s.w:advance(2)
	ok(s.r.W.RequestRide(G.key(G.LOCK)), "booked")
	s.w:advance(2)
	eq(s.DR.Due(G.row(s)), 0, "nothing more")
	eq(s.r.W.ride and s.r.W.ride.price, 0, "Dan is told 0")
	s.w:advance(30)
	ok(not G.owed(s):find("short", 1, true) and not G.owed(s):find("pay", 1, true), "nobody asks: " .. G.owed(s))
	G.leave(s)
	G.clean(s, "left")
	eq(s.DR.Stats().copper, 2000, "20s")
	eq(#G.lines(s), 1, "one line")
	T.clean(s.w)
end)

test("v3 guild rides: the whole fare paid before the summon, then booked: nothing more is asked, the gold stays counted once", function()
	local s = whispered({}, "joined")
	s.DR.Do("PAID", DAN, G.FARE) -- (as the trade's end says it)
	s.w:advance(1)
	eq(s.DR.Due(G.row(s)), 0, "control: paid")
	eq(G.row(s).prepaid, true, "control: before the summon")
	eq(s.DR.GuildHouseHint(G.row(s)), nil, "no hint for one who has paid")
	ok(s.r.W.RequestRide(G.key(G.LOCK)), "booked")
	s.w:advance(3)
	eq(s.DR.Due(G.row(s)), 0, "nothing due")
	eq(s.r.W.ride and s.r.W.ride.price, 0, "and Dan is not asked for a fare")
	G.cast(s)
	s.w:move(DAN, HOME)
	s.w:advance(30)
	G.leave(s)
	G.clean(s, "left")
	eq(s.DR.Stats().copper, G.FARE, "one fare taken")
	eq(s.DR.Stats().rides, 1, "one ride")
	T.clean(s.w)
end)

test("v3 guild rides: no whisper tells a guild member about Wuber, and the hint goes with the setting", function()
	local s = whispered({}, "arrived")
	closeTrade(s)
	s.w:advance(30)
	eq(G.owed(s), "pay", "the usual reminder, no other whisper")
	ok(not s.DR.Text("pay", G.row(s)):find("free", 1, true), "which says nothing of a free ride: " .. s.DR.Text("pay", G.row(s)))
	eq(s.DR.GuildHouseHint(G.row(s)), HINT)
	s.DR.SetOpt("guildHouse", false)
	s.w:advance(1)
	eq(s.DR.GuildHouseHint(G.row(s)), nil, "off: no hint")
	eq(G.row(s).spared, nil)
	G.leave(s)
	ok(G.blocked(s), "off: blocked for the fare like anybody")
	T.clean(s.w)
end)

test("v3 guild rides: the driver's /reload keeps the hint, and that nobody is blocked by itself", function()
	local s = whispered({}, "arrived")
	closeTrade(s)
	s.d = s.w:reload(s.d)
	s.DR = s.d.W.Drive
	s.w:advance(3)
	eq(s.DR.GuildHouseHint(G.row(s)), HINT)
	G.leave(s)
	eq(G.blocked(s), nil, "not blocked")
	eq(#s.DR.LeftUnpaidList(), 1, "the row")
	T.clean(s.w)
end)

test("v3 guild rides: a booking called off before the summon is none: the whisper after it pays the fare", function()
	local s = G.scene({ wuber = true })
	G.join(s)
	s.r.W.CancelRide()
	s.w:advance(3)
	s.w:leave(DAN)
	s.w:advance(200)
	s.w:whisper(s.r, G.LOCK, "summon pls", "user")
	s.w:advance(6)
	local c = G.row(s)
	ok(c, "on the list")
	eq(c.guildHouse, nil, "not booked: " .. c.state)
	eq(s.DR.Due(c), G.FARE)
	T.clean(s.w)
end)
