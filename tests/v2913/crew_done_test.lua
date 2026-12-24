-- 2.9.13: several Warlocks in one group. While one of them summons a rider, no other window offers that rider again, also when
-- the two are not in each other's crew (then no message of theirs counts) or the messages are lost. And after a summon that
-- brought nobody the rider is offered again. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, BOB, CAM = "Ana Smith", "Bea Jones", "Bob Helper", "Cam Helper"
local DAN, EVE = "Dan Miller", "Eve Moss"
local SPOT, FAR = "Undercity", "Orgrimmar"
local CASTS, SENT, BOX = "Ana summons Dan", "Summon sent to Dan", "Dan has a summon waiting"
local CLICK, ACCEPT, NONE = "click the portal here when it opens", "waiting for them to accept it", "no summon to send right now"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function row(c, name) return c.W.Drive.customers[key(name)] end

-- link: "own" (Bea is the captain of her own crew, Ana not in it), "half" (only Ana has the other one on her list), "none"
-- (nobody has the other one), "crew" (Bea in Ana's crew; whoever clicks). o.next: a second rider. o.lost: kinds of Ana's crew
-- messages that never arrive. The spell of another player's cast is hidden, as recorded in the game; o.shown: the client shows it.
local function world(o)
	local w = H.NewWorld({ senderFormat = o.sender })
	w.helperEvents = false -- (recorded in the game: a click on a portal sends no spell event to anybody)
	w.hideSpellIds = not o.shown and "others" or nil
	local function saved(me)
		local crew = {}
		local function add(n, role, app) crew[#crew + 1] = { name = n, role = role, app = app } end
		if o.link == "crew" then add(me == ANA and BEA or ANA, "lock", true)
		elseif o.link == "half" and me == ANA then add(BEA, "lock", true) end
		add(BOB, "helper", false)
		add(CAM, "helper", false)
		return { Wuber = { chars = { [key(me)] = { crew = crew, captain = o.link == "crew" and me == BEA and ANA or "", wizard = true,
			caster = o.link == "crew" and me == ANA and "-" or nil } } } }
	end
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = saved(ANA) })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = saved(BEA) })
	local all = { ANA, BEA, BOB, CAM, DAN, o.next and EVE or nil }
	for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = FAR, class = "ROGUE", money = 90000, acceptsSummon = false }) end
	w:group(all)
	w:advance(1)
	for _, c in ipairs({ ana, bea }) do
		if o.link ~= "crew" or c == ana then c.W.Drive.SetOpen(true) c.W.Drive.SetOpt("takeNextRider", true) end
	end
	w:advance(3)
	for _, c in ipairs({ ana, bea }) do
		if o.link ~= "crew" or c == ana then
			for i = 5, #all do c.W.Drive.Do("ADD", all[i]) w:advance(0.5) end
		end
	end
	w:advance(2)
	if o.lost then
		local real = w.sendAddon
		function w:sendAddon(client, prefix, text, ct, target)
			if prefix == "WUBERT" and client.player.name == ANA and (o.lost == true or o.lost[text:match("^([^~]*)")]) then return 0 end
			return real(self, client, prefix, text, ct, target)
		end
	end
	return w, ana, bea
end

-- Does this window's button cast on the rider now?
local function offers(c, name)
	local p = c.W.Drive.Plan()
	return tostring(p.macrotext or ""):find("/cast", 1, true) ~= nil and p.summon ~= nil and p.summon.name == (name or DAN)
end
local function says(c, title, sub, why)
	local p = c.W.Drive.Plan()
	eq(p.title, title, why)
	if sub then eq(p.sub, sub, why) end
	ok(not offers(c), tostring(why) .. ": no second summon on the button")
end
local function castOn(w, c, name) c:setTarget(w:player(name)) w:cast(c, w.ritualName) end
local function press(c) c.W.Drive.Button.Refresh() return c:clickOn(c.env.WuberDriveButton) end
local function clickers(w) w:clickPortal(BOB) w:clickPortal(CAM) end
local function summonsOf(w, name) local n = 0 for _, s in ipairs(w.summons) do if s.to == name then n = n + 1 end end return n end
-- Seconds until the rider is offered again (looked at every half second), or nil within `most`.
local function again(w, c, most)
	for i = 0, most * 2 do
		if offers(c) then return i / 2 end
		w:advance(0.5)
	end
	return nil
end
local function between(v, low, high, what) ok(v ~= nil and v >= low and v <= high, what .. ": " .. tostring(v) .. " s, not " .. low .. " to " .. high) end
-- Events of a kind that this window never gets for another unit (out of sight), or gets without...
local function deaf(c, event)
	local real = c.fire
	function c:fire(e, unit, ...)
		if e == event and unit ~= "player" then return end
		return real(self, e, unit, ...)
	end
end

---------------------------------------------------------------------------
-- From the cast to the landing
---------------------------------------------------------------------------

local LINKS = {
	{ "captain of her own crew", { link = "own" } },
	{ "only the first has her on the list", { link = "half" } },
	{ "neither has the other", { link = "none" } },
	{ "neither has the other, names with their world", { link = "none", sender = "realm" } },
	{ "one crew, no word of the cast arrives", { link = "crew", lost = { CAST = true, CU = true, END = true } } },
	{ "one crew, no message arrives", { link = "crew", lost = true } },
	{ "captain of her own crew, the client shows every spell", { link = "own", shown = true } },
	{ "one crew, no message arrives, the client shows every spell", { link = "crew", lost = true, shown = true } },
}
for _, l in ipairs(LINKS) do
	test("crew done: " .. l[1] .. ": the second window never offers a rider who is being summoned, and says why", function()
		local w, ana, bea = world(l[2])
		w.summonFar = 8
		ok(offers(bea) or l[2].link == "crew", "before: her button offers Dan")
		castOn(w, ana, DAN)
		w:advance(0.2)
		local linked = l[2].link == "crew"
		if not linked then says(bea, CASTS, CLICK, "the cast bar") else ok(not offers(bea), "the cast bar") end
		w:advance(3)
		if not linked then says(bea, CASTS, CLICK, "the portal is up") else ok(not offers(bea), "the portal is up") end
		clickers(w)
		says(bea, SENT, ACCEPT, "the portal closed this moment")
		w:advance(0.4)
		ok(not offers(bea), "before the look of the second")
		w:advance(1.2)
		says(bea, BOX, nil, "the box is up")
		w:advance(30)
		says(bea, BOX, nil, "the box is up for half a minute")
		w:answerSummon(DAN, true)
		w:advance(1.2)
		says(bea, SENT, NONE, "accepted")
		w:advance(5)
		says(bea, SENT, NONE, "in the loading screen")
		w:advance(4)
		eq(w:player(DAN).zone, SPOT, "Dan is here")
		ok(not offers(bea), "landed")
		w:advance(50)
		ok(not offers(bea), "landed a while ago, still in the group")
		eq(summonsOf(w, DAN), 1)
		T.clean(w)
	end)

	test("crew done: " .. l[1] .. ": pressed every second and a half until he lands: one summon, one fare", function()
		local w, ana, bea = world(l[2])
		w.summonFar = 6
		castOn(w, ana, DAN)
		w:advance(0.2)
		for i = 1, 40 do
			press(bea)
			if i == 5 then clickers(w) end
			if i == 25 then w:answerSummon(DAN, true) end
			w:advance(1.5)
		end
		eq(w.casts, 1, "one cast") eq(summonsOf(w, DAN), 1, "one summon") eq(w:player(BEA).shards, 10, "no Soul Shard of hers")
		ok(ana.W.Drive.Due(row(ana, DAN)) > 0, "Ana is owed the fare")
		local c = row(bea, DAN)
		if l[2].link ~= "crew" then ok(not c or c.walked or bea.W.Drive.Due(c) == 0, "Bea asks for none: " .. tostring(c and c.state)) end
		T.clean(w)
	end)
end

test("crew done: the next rider is offered at once, and the first one not again", function()
	for _, link in ipairs({ "own", "half", "none" }) do
		local w, ana, bea = world({ link = link, next = true })
		w.summonFar = 8
		ok(offers(bea), "before")
		castOn(w, ana, DAN)
		w:advance(0.2)
		ok(offers(bea, EVE), link .. ": the cast bar")
		w:advance(3)
		ok(offers(bea, EVE), link .. ": the portal is up")
		clickers(w)
		ok(offers(bea, EVE), link .. ": the portal closed")
		w:advance(5)
		w:answerSummon(DAN, true)
		w:advance(1.5)
		ok(offers(bea, EVE), link .. ": accepted")
		w:advance(8)
		ok(offers(bea, EVE), link .. ": landed")
		T.clean(w)
	end
end)

test("crew done: one crew and every word heard: as before", function()
	local w, ana, bea = world({ link = "crew" })
	castOn(w, ana, DAN)
	w:advance(3)
	says(bea, "Summoning Dan", nil, "the portal is up, two others click it")
	clickers(w)
	w:advance(1.5)
	says(bea, SENT, ACCEPT, "the box is up")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A summon that brought nobody: every sign ends
---------------------------------------------------------------------------

test("crew done: the cast is broken: offered again at once", function()
	for _, link in ipairs({ "own", "none" }) do
		local w, ana, bea = world({ link = link })
		castOn(w, ana, DAN)
		w:advance(0.3)
		ok(not offers(bea), "held")
		w:cancelRitual(ANA)
		between(again(w, bea, 5), 0, 0, link)
		T.clean(w)
	end
end)

test("crew done: the cast bar's end is never heard: offered again after 8 s", function()
	local w, ana, bea = world({ link = "own" })
	deaf(bea, "UNIT_SPELLCAST_INTERRUPTED")
	castOn(w, ana, DAN)
	w:advance(0.3)
	w:cancelRitual(ANA)
	between(again(w, bea, 20), 6.5, 8.5, "a cast without a portal")
	T.clean(w)
end)

test("crew done: the portal closes and no box comes: offered again within 4 s", function()
	for _, o in ipairs({ { link = "own" }, { link = "none" }, { link = "crew", lost = true } }) do
		local w, ana, bea = world(o)
		castOn(w, ana, DAN)
		w:advance(3)
		w:cancelRitual(ANA)
		ok(not offers(bea), "held for the look at the status")
		between(again(w, bea, 20), 2.5, o.link == "crew" and 7 or 4, o.link)
		T.clean(w)
	end
end)

test("crew done: one crew, the other Warlock says that nobody was summoned: no waiting for a box", function()
	local w, ana, bea = world({ link = "crew" })
	castOn(w, ana, DAN)
	w:advance(3)
	w:cancelRitual(ANA)
	w:advance(2)
	eq((bea.W.Drive.NextSummon() or {}).name, DAN)
	T.clean(w)
end)

test("crew done: the end of the portal is never heard: over when the game shows the channel no more, else after 2 minutes", function()
	local w, ana, bea = world({ link = "own", shown = true })
	deaf(bea, "UNIT_SPELLCAST_CHANNEL_STOP")
	castOn(w, ana, DAN)
	w:advance(150)
	ok(not offers(bea), "a portal that waits for its clickers for minutes is still a portal")
	w:cancelRitual(ANA)
	between(again(w, bea, 20), 2.5, 5, "the channel is gone")
	T.clean(w)

	w, ana, bea = world({ link = "own" })
	deaf(bea, "UNIT_SPELLCAST_CHANNEL_STOP")
	castOn(w, ana, DAN)
	w:advance(3)
	w:cancelRitual(ANA)
	between(again(w, bea, 200), 110, 122, "a client that hides the channels of others")
	T.clean(w)
end)

-- Where the client hides the spell, only a Warlock who casts on somebody of the group who is far away is summoning.
test("crew done: a hidden cast that cannot be a summon holds nobody", function()
	local WARREN = "Warren Vale"
	for _, link in ipairs({ "none", "crew" }) do
		local w, ana, bea = world({ link = link })
		w:addBot(WARREN, { spot = FAR, class = "WARLOCK", acceptsSummon = false })
		w:group({ ANA, BEA, BOB, CAM, DAN, WARREN })
		w:advance(3)
		if link == "crew" then bea.W.Drive.SetOpt("takeNextRider", true) w:advance(1) end
		local before = offers(bea)
		local function cast(who, target, what)
			local p = w:player(who)
			p.target = target and w:player(target) or nil
			w:unitEvent(p, "UNIT_SPELLCAST_START", "Cast-X", w:spellId(true))
			w:advance(0.2)
			eq(offers(bea), before, link .. ": " .. what .. ": the cast")
			w:advance(1)
			w:unitEvent(p, "UNIT_SPELLCAST_CHANNEL_START", "Cast-X", w:spellId(true))
			w:advance(1)
			eq(offers(bea), before, link .. ": " .. what .. ": a channel")
			eq(next(bea.W.db.drive.summonWay or {}), nil, link .. ": " .. what .. ": nothing is kept")
			w:unitEvent(p, "UNIT_SPELLCAST_CHANNEL_STOP", "Cast-X", w:spellId(true), "")
			w:advance(1)
		end
		cast(ANA, nil, "a Warlock with no target, or a monster")
		cast(ANA, BOB, "a Warlock who targets somebody here")
		cast(BOB, DAN, "no Warlock")
		cast(WARREN, DAN, "a Warlock who waits for a summon beside the rider")
		T.clean(w)
	end
end)

test("crew done: a Warlock casts something else with the rider still targeted: held 8 seconds at most", function()
	local w, ana, bea = world({ link = "own" })
	ok(offers(bea))
	ana:setTarget(w:player(DAN))
	w:unitEvent(w:player(ANA), "UNIT_SPELLCAST_START", "Cast-X", w:spellId(true))
	between(again(w, bea, 20), 0.5, 9.5, "a Healthstone, say")
	T.clean(w)
end)

test("crew done: the Warlock at the portal leaves the group: offered again within 5 s", function()
	local w, ana, bea = world({ link = "own" })
	deaf(bea, "UNIT_SPELLCAST_CHANNEL_STOP")
	castOn(w, ana, DAN)
	w:advance(3)
	w:leave(ANA)
	between(again(w, bea, 20), 0, 5, "gone with their portal")
	T.clean(w)
end)

test("crew done: declined: offered again within 2 s", function()
	for _, link in ipairs({ "own", "none" }) do
		local w, ana, bea = world({ link = link })
		castOn(w, ana, DAN)
		w:advance(3)
		clickers(w)
		w:advance(5)
		says(bea, BOX, nil, "the box is up")
		w:answerSummon(DAN, false)
		between(again(w, bea, 20), 0, 2, link)
		T.clean(w)
	end
end)

test("crew done: nobody answers: offered again when the box runs out", function()
	local w, ana, bea = world({ link = "own" })
	castOn(w, ana, DAN)
	w:advance(3)
	clickers(w)
	between(again(w, bea, 200), 119, 122, "2 minutes")
	T.clean(w)
end)

test("crew done: accepted and never landed: offered again after 45 s", function()
	for _, o in ipairs({ { link = "own" }, { link = "crew", lost = true } }) do
		local w, ana, bea = world(o)
		w.summonFar = 500
		castOn(w, ana, DAN)
		w:advance(3)
		clickers(w)
		w:advance(5)
		w:answerSummon(DAN, true)
		between(again(w, bea, 100), 44, 51, o.link)
		T.clean(w)
	end
end)

test("crew done: the box goes and the game shows no answer: held for 20 s, then offered again", function()
	local w, ana, bea = world({ link = "own" })
	castOn(w, ana, DAN)
	w:advance(3)
	clickers(w)
	w:advance(5)
	w:player(DAN).pendingSummon = nil
	w:advance(1.2)
	says(bea, SENT, NONE, "gone without an answer")
	between(again(w, bea, 100), 17, 21, "gone")
	T.clean(w)
end)

test("crew done: the game shows \"accepted\" for a moment only: still held for the landing", function()
	local w, ana, bea = world({ link = "own" })
	w.summonFar = 20
	castOn(w, ana, DAN)
	w:advance(3)
	clickers(w)
	w:advance(5)
	w:answerSummon(DAN, true)
	w:advance(1.5)
	w:player(DAN).summonAnswer = nil
	w:player(DAN).pendingSummon.hidden = true
	bea.env.C_IncomingSummon.IncomingSummonStatus = function() return 0 end
	w:advance(10)
	says(bea, SENT, NONE, "the status is back at 0")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A /reload of the second window
---------------------------------------------------------------------------

for _, l in ipairs({ LINKS[1], LINKS[3] }) do
	test("crew done: " .. l[1] .. ": a /reload in the middle forgets nothing", function()
		-- the portal is up
		local w, ana, bea = world(l[2])
		castOn(w, ana, DAN)
		w:advance(3)
		bea = w:reload(bea)
		w:advance(4)
		says(bea, CASTS, CLICK, "after the /reload the portal is still up")
		w:advance(20)
		says(bea, CASTS, CLICK, "and later")
		clickers(w)
		w:advance(2)
		says(bea, BOX, nil, "then the box")
		T.clean(w)
		-- the box opens while she reloads
		w, ana, bea = world(l[2])
		castOn(w, ana, DAN)
		w:advance(3)
		clickers(w)
		bea = w:reload(bea)
		w:advance(2)
		says(bea, BOX, nil, "a box that opened in between")
		w:advance(30)
		says(bea, BOX, nil, "and later")
		T.clean(w)
		-- the rider accepts while she reloads
		w, ana, bea = world(l[2])
		w.summonFar = 30
		castOn(w, ana, DAN)
		w:advance(3)
		clickers(w)
		w:advance(5)
		w:answerSummon(DAN, true)
		bea = w:reload(bea)
		w:advance(3)
		says(bea, SENT, NONE, "an answer given in between")
		T.clean(w)
		-- after the answer
		w, ana, bea = world(l[2])
		w.summonFar = 30
		castOn(w, ana, DAN)
		w:advance(3)
		clickers(w)
		w:advance(5)
		w:answerSummon(DAN, true)
		w:advance(2)
		bea = w:reload(bea)
		w:advance(3)
		says(bea, SENT, NONE, "an answer from before")
		T.clean(w)
	end)
end

test("crew done: the portal was dropped during her /reload: offered again within a few seconds", function()
	local w, ana, bea = world({ link = "own" })
	castOn(w, ana, DAN)
	w:advance(3)
	w:cancelRitual(ANA)
	deaf(bea, "UNIT_SPELLCAST_CHANNEL_STOP")
	bea = w:reload(bea)
	between(again(w, bea, 30), 0, 6, "after the /reload")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- What the game may hide
---------------------------------------------------------------------------

test("crew done: the other Warlock's target is hidden: nobody is held by the cast, the status holds the box", function()
	local w, ana, bea = world({ link = "own", next = true })
	local real = bea.env.UnitName
	bea.env.UnitName = function(unit) if tostring(unit):find("^%a+%d+target$") then return nil end return real(unit) end
	castOn(w, ana, DAN)
	w:advance(3)
	ok(offers(bea, DAN), "not known on whom: as before")
	clickers(w)
	w:advance(2)
	ok(offers(bea, EVE), "the box is up: Dan is passed over")
	T.clean(w)
end)

test("crew done: the new target reaches this window after the cast: the right rider is held, not the last one", function()
	local w, ana, bea = world({ link = "own", next = true })
	local real, late = bea.env.UnitName, true
	bea.env.UnitName = function(unit) if late and tostring(unit):find("^%a+%d+target$") then return EVE end return real(unit) end
	castOn(w, ana, DAN)
	w:advance(0.2)
	late = false
	w:advance(0.5)
	ok(offers(bea, EVE), "Dan is held, Eve is not")
	-- and a target taken later is not the rider
	ana:setTarget(w:player(EVE))
	w:advance(3)
	ok(offers(bea, EVE), "still Dan")
	T.clean(w)
end)

test("crew done: a group member's channel without a cast (a click on a portal) holds nobody", function()
	local w, ana, bea = world({ link = "own" })
	ana:setTarget(w:player(DAN))
	w:unitEvent(w:player(ANA), "UNIT_SPELLCAST_CHANNEL_START", "Help-1", w:spellId())
	w:advance(2)
	ok(offers(bea), "Dan is offered")
	w:unitEvent(w:player(ANA), "UNIT_SPELLCAST_CHANNEL_STOP", "Help-1", w:spellId(), "")
	w:advance(1)
	ok(offers(bea), "Dan is offered")
	T.clean(w)
end)

test("crew done: a rider put on the list while the box of a portal seen here is up is not offered", function()
	local w, ana, bea = world({ link = "own" })
	bea.W.Drive.Do("DROP", DAN)
	w:advance(1)
	castOn(w, ana, DAN)
	w:advance(3)
	clickers(w)
	w:advance(10)
	bea.W.Drive.Do("ADD", DAN)
	w:advance(1.5)
	ok(not offers(bea), "a second summon would take a Soul Shard for nothing")
	T.clean(w)
end)

test("crew done: a second ride soon after the landing is not held back by the first one's answer", function()
	local w, ana, bea = world({ link = "own" })
	castOn(w, ana, DAN)
	w:advance(3)
	clickers(w)
	w:advance(3)
	w:answerSummon(DAN, true)
	w:advance(8)
	for _, x in pairs(bea.W.db.drive.summonWay or {}) do ok(x.rider ~= key(DAN), "nothing kept of " .. tostring(x.kind)) end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Raid summons
---------------------------------------------------------------------------

test("crew done: raid summons: a raider another Warlock is casting on is not cast on again, and is offered when it broke", function()
	local DRU, WES, RA = "Dru Oak", "Wes Other", "Ra Raider"
	local w = H.NewWorld({})
	w.helperEvents = false
	local dru = w:addClient(DRU, { spot = SPOT, class = "DRUID", saved = { Wuber = { chars = { [key(DRU)] = {
		crew = { { name = BEA, role = "lock", app = true } }, captain = "", wizard = true, runner = true, summoners = { BEA } } } } } })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = { [key(BEA)] = {
		crew = { { name = DRU, role = "lock", app = true } }, captain = DRU, wizard = true } } } } })
	w:addBot("Rex Lead", { spot = SPOT, class = "WARRIOR" })
	w:addBot(CAM, { spot = SPOT })
	w:addBot(WES, { spot = SPOT, class = "WARLOCK", shards = 5 })
	w:addBot(RA, { spot = FAR, acceptsSummon = false })
	w:group({ "Rex Lead", DRU, BEA, CAM, WES, RA })
	w:setAssist(DRU, true)
	w:advance(5)
	ok(dru.W.Drive.SetMode("raid") ~= false, "raid mode")
	ok(dru.W.Drive.SetOpen(true) ~= false, "start")
	w:advance(5)
	w:groupSay(RA, "123")
	w:advance(3)
	local D = bea.W.Drive
	eq(D.Plan().title, "Summon Ra", "her button offers Ra")
	w:botCast(WES, RA)
	w:advance(3)
	eq(D.Plan().summon, nil, "not while Wes casts")
	eq(D.Plan().title, "Wes summons Ra")
	eq((D.RaidAssign()[1] or {}).row.name, RA, "Ra stays hers in every window")
	press(bea)
	w:advance(1)
	eq(w.casts, 1, "her click cast nothing")
	w:cancelRitual(WES)
	w:advance(5)
	eq(D.Plan().title, "Summon Ra", "it broke: offered again")
	T.clean(w)
end)
