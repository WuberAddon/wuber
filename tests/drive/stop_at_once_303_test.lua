-- 3.0.3: Stop closes at that click, with no question. Who only waits (in the queue, or invited and not in the group) goes in every window
-- of the crew and their Wuber hears that the driver closed; who is in the group or has paid still gets the ride; an invite that is
-- still open and taken after the Stop is finished at its fare; and opening again invites nobody who was turned away.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local SPOT, FAR = "Ratchet", "Orgrimmar"
local IVY, QUIN, GUS, CHAD, CORA, NED = "Ivy Invited", "Quin Queued", "Gus Grouped", "Chad Chatty", "Cora Chatty", "Ned Newer"
local ANA, BEA, DEE = "Ana Smith", "Bea Jones", "Dee Ward"

local function dir(version) return version and { Wuber = assert(release("v" .. version)) } or nil end
local function k(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function row(c, name) return c.W.Drive.customers[k(name)] end
local function state(c, name) return row(c, name) and row(c, name).state end
local function invites(w, name, since)
	local n = 0
	for i = since + 1, #w.invites do if k(w.invites[i].to) == k(name) then n = n + 1 end end
	return n
end
-- the driver's words to one player: Wuber's messages of a kind, or chat lines (kind nil)
local function words(w, from, to, kind, since)
	local n = 0
	for i = since + 1, #(kind and w.addonLog or w.chatLog or {}) do
		local e = (kind and w.addonLog or w.chatLog)[i]
		if e.from == from and e.chatType == "WHISPER" and k(tostring(e.target)) == k(to) and (not kind or e.text:match("^%w+") == kind) then n = n + 1 end
	end
	return n
end
local function pay(w, from, to, copper)
	w:move(from, SPOT)
	ok(w:openTrade(w:player(from), w:player(to)), "control: a trade with " .. to) w:advance(1)
	w:tradeMoney(w:player(from), copper) w:advance(1)
	w:tradeAccept(w:player(from)) w:tradeAccept(w:player(to)) w:advance(1)
end
local function stop(d)
	d.popups.WUBER_CLOSE_RIDERS = nil
	eq(d.W.Driver.SetOnline(false), true, "Stop")
	eq(d.popups.WUBER_CLOSE_RIDERS, nil, "no question")
	eq(d.W.Drive.IsOpen(), false, "closed at the click")
end

-- A driver alone with a group of three at most: Gus is in it, Ivy (Wuber) or Chad (no Wuber) is invited, Quin and Cora wait
local function scene(o)
	o = o or {}
	local s = { w = T.newWorld({ seed = 3 }) }
	s.d = T.driver(s.w, T.ANITA, { spot = SPOT, shards = 9 })
	s.quin = T.rider(s.w, QUIN, { spot = FAR })
	s.ivy = T.rider(s.w, IVY, { spot = FAR, addonDirs = dir(o.rider) })
	s.quin.W.db.autoAccept, s.ivy.W.db.autoAccept = false, false
	for _, n in ipairs({ GUS, CHAD, CORA }) do s.w:addBot(n, { spot = FAR, class = "ROGUE", money = 900000, acceptsInvites = n == GUS }) end
	T.settle(s.w)
	s.DR = s.d.W.Drive
	s.DR.opts().maxGroup = 3
	T.goOnline(s.d, { price = 16000 })
	s.w:advance(20)
	s.w:botWhisper(GUS, T.ANITA, "summon to ratchet pls") s.w:advance(6)
	if not s.w:player(GUS).group then s.w:join(s.d.player, s.w:player(GUS)) end
	s.w:advance(4)
	eq(state(s.d, GUS), "joined", "control: in the group")
	local function books(r) ok(r.W.RequestRide(k(T.ANITA)), "control: booked") s.w:advance(6) end
	if o.chat then s.w:botWhisper(CHAD, T.ANITA, "summon to ratchet pls") s.w:advance(6) else books(s.ivy) end
	s.first = o.chat and CHAD or IVY
	eq(state(s.d, s.first), "invited", "control: invited")
	books(s.quin)
	s.w:botWhisper(CORA, T.ANITA, "summon to ratchet pls") s.w:advance(6)
	eq(state(s.d, QUIN), "queued", "control: waits") eq(state(s.d, CORA), "queued", "control: waits too")
	s.from, s.said, s.chat = #s.w.invites, #s.w.addonLog, #(s.w.chatLog or {})
	return s
end

test("stop 303: Stop closes at the click: who waits goes and hears it, who is in the group stays", function()
	local s = scene()
	stop(s.d)
	for _, n in ipairs({ IVY, QUIN, CORA }) do eq(state(s.d, n), nil, n .. " is off the list") end
	eq(state(s.d, GUS), "joined", "in the group: stays")
	s.w:advance(2)
	for _, r in ipairs({ s.ivy, s.quin }) do
		eq(r.W.ride.state, "declined", r.player.name .. ": the ride is over")
		eq(r.W.ride.reason, "closed", r.player.name .. ": the driver closed")
		eq(r.W.drivers[k(T.ANITA)], nil, r.player.name .. ": and is not offered")
	end
	eq(words(s.w, T.ANITA, IVY, "N", s.said), 1, "said once")
	eq(s.ivy.player.pendingInvite, nil, "their Wuber turned the open invite down: the next driver's can come")
	s.w:advance(150)
	eq(#s.w.invites, s.from, "nobody is invited after the Stop")
	eq(words(s.w, T.ANITA, CORA, nil, s.chat), 0, "no whisper to a rider without Wuber")
	eq(state(s.d, GUS), "joined", "and the one in the group is still there")
	T.clean(s.w)
end)

test("stop 303: a rider who was invited can book somebody else at once", function()
	local s = scene()
	local n = T.driver(s.w, NED, { spot = SPOT, shards = 9 })
	T.goOnline(n, { price = 16000 })
	s.w:advance(20)
	stop(s.d)
	s.w:advance(2)
	eq(s.ivy.W.RideActive(), false, "free")
	s.ivy.W.ClearRide()
	s.ivy.W.db.autoAccept = true
	ok(s.ivy.W.RequestRide(k(NED)), "booked")
	s.w:advance(10)
	eq(s.ivy.W.ride.state, "ingroup", "and in the other driver's group")
	eq(state(n, IVY), "joined", "on their list")
	T.clean(s.w)
end)

test("stop 303: opening again starts clean: nobody who was turned away is invited by itself", function()
	for _, wait in ipairs({ 1, 20, 60 }) do
		local s = scene()
		stop(s.d)
		s.w:advance(wait)
		ok(s.d.W.Driver.SetOnline(true) ~= false, "control: open again")
		s.w:advance(120)
		eq(#s.w.invites, s.from, "opened " .. wait .. " s later: no invite")
		s.w:botWhisper(CORA, T.ANITA, "summon to ratchet pls")
		s.w:advance(8)
		ok(row(s.d, CORA), "who asks again is a rider")
		T.clean(s.w)
	end
end)

-- The invite of before the Stop, taken after it
for _, again in ipairs({ false, true }) do
	test("stop 303: a late yes to the open invite is finished at its fare" .. (again and ", also when the driver is open again and dearer" or ""), function()
		local s = scene({ chat = true })
		stop(s.d)
		s.w:advance(20)
		if again then
			ok(s.d.W.Driver.SetOnline(true) ~= false, "control: open again")
			s.DR.SetPrice(30000)
			s.w:advance(5)
		end
		s.w:join(s.d.player, s.w:player(CHAD))
		s.w:advance(4)
		eq(state(s.d, CHAD), "joined", "a rider again")
		eq(s.DR.Due(row(s.d, CHAD)), 16000, "at the fare of then")
		pay(s.w, CHAD, T.ANITA, 16000)
		eq(row(s.d, CHAD).paid, 16000, "the gold counts")
		T.clean(s.w)
	end)
end

test("stop 303: an invite older than a minute is no more: whoever joins a closed driver long after is no rider", function()
	local s = scene({ chat = true })
	stop(s.d)
	s.w:advance(90)
	s.w:join(s.d.player, s.w:player(CHAD))
	s.w:advance(4)
	eq(state(s.d, CHAD), nil, "as ever")
	T.clean(s.w)
end)

test("stop 303: a rider with Wuber whose yes crossed the Stop keeps the ride on both sides", function()
	local s = scene()
	stop(s.d)
	s.w:join(s.d.player, s.ivy.player) -- (the server had their yes already)
	s.w:advance(4)
	eq(state(s.d, IVY), "joined", "the driver's list")
	eq(s.ivy.W.ride.state, "ingroup", "the rider's page")
	eq(s.DR.Due(row(s.d, IVY)), 16000, "the fare")
	T.clean(s.w)
end)

test("stop 303: who asks anew after the Stop and then cancels is no rider by the old invite", function()
	local s = scene()
	stop(s.d)
	s.w:advance(3)
	ok(s.d.W.Driver.SetOnline(true) ~= false, "control: open again")
	s.w:advance(10)
	s.ivy.W.ClearRide()
	ok(s.ivy.W.RequestRide(k(T.ANITA)), "control: booked again")
	s.w:advance(5)
	eq(state(s.d, IVY), "invited", "control: invited again")
	s.ivy.W.CancelRide()
	s.w:advance(3)
	eq(state(s.d, IVY), nil, "control: cancelled")
	s.w:join(s.d.player, s.ivy.player)
	for _ = 1, 8 do s.w:advance(0.5) eq(state(s.d, IVY), nil, "no rider") end
	T.clean(s.w)
end)

test("stop 303: a rider on 2.9.31 who was invited is free too, and a late yes of theirs is a ride", function()
	local s = scene({ rider = "2.9.31" })
	stop(s.d)
	s.w:advance(2)
	eq(s.ivy.W.ride.state, "declined", "the ride is over there")
	eq(s.ivy.W.drivers[k(T.ANITA)], nil, "and the driver is off their list")
	s.w:advance(10)
	if not s.ivy.player.group then s.w:join(s.d.player, s.ivy.player) end
	s.w:advance(4)
	eq(state(s.d, IVY), "joined", "a rider again")
	eq(s.DR.Due(row(s.d, IVY)), 16000, "the fare")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- Gold
---------------------------------------------------------------------------

test("stop 303: a rider in the group who pays a second before the Stop keeps the ride", function()
	local s = scene({ chat = true })
	pay(s.w, GUS, T.ANITA, 16000)
	stop(s.d)
	eq(row(s.d, GUS) and row(s.d, GUS).paid, 16000, "the gold counts")
	s.w:advance(5)
	ok(s.w:player(GUS).group, "and they are in the group")
	T.clean(s.w)
end)

-- Paid the captain before a summon, lost their place, and asked again: the gold is noted for half an hour
for _, who in ipairs({ CHAD, CORA }) do
	test("stop 303: a rider who had paid keeps the place and the gold: " .. (who == CHAD and "invited" or "waiting, invited though the driver is closed"), function()
		local s = scene({ chat = true })
		s.d.W.db.drive.paidEarly = { [k(who)] = { paid = 16000, at = s.d.env.time() } }
		stop(s.d)
		ok(row(s.d, who), who .. " stays on the list")
		s.w:player(who).acceptsInvites = true
		if who == CHAD then s.w:join(s.d.player, s.w:player(who)) end
		s.w:advance(12)
		eq(invites(s.w, who, s.from), who == CORA and 1 or 0, "their invites")
		eq(#s.w.invites - s.from, who == CORA and 1 or 0, "and nobody else's")
		eq(state(s.d, who), "joined", who .. " is in the group")
		eq(row(s.d, who).paid, 16000, "with the gold")
		eq(s.DR.Due(row(s.d, who)), 0, "nothing is due")
		T.clean(s.w)
	end)
end

test("stop 303: a paid rider's own Wuber hears of no end, and the ride goes on after the Stop", function()
	local s = scene()
	s.d.W.db.drive.paidEarly = { [k(QUIN)] = { paid = 16000, at = s.d.env.time() } }
	s.quin.W.db.autoAccept = true
	stop(s.d)
	s.w:advance(12)
	eq(words(s.w, T.ANITA, QUIN, "N", s.said), 0, "no refusal")
	eq(state(s.d, QUIN), "joined", "invited and in the group")
	eq(s.quin.W.ride.state, "ingroup", "and the rider's ride runs")
	T.clean(s.w)
end)

test("stop 303: a rider who gave a part and never takes the invite after the Stop has that gold kept for their next ride", function()
	local s = scene({ chat = true })
	pay(s.w, CHAD, T.ANITA, 6000)
	stop(s.d)
	eq(state(s.d, CHAD), "invited", "stays on the list")
	s.w:advance(130)
	eq(state(s.d, CHAD), nil, "control: the invite ran out")
	eq(s.DR.EarlyPaid(k(CHAD)), 6000, "the gold is noted")
	T.clean(s.w)
end)

-- The rest of the ride, by the big button alone: summoned, landed, paid, thanked, out of the group
test("stop 303: a rider in the group gets the whole ride after the Stop: summon, clicks, trade, thank-you, uninvite", function()
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = "Orgrimmar", class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [k(ANA)] = {
		crew = { { name = BEA, role = "helper" }, { name = DEE, role = "helper" } }, captain = "", wizard = true, price = 16000 } } } } })
	for _, n in ipairs({ BEA, DEE }) do w:addBot(n, { spot = "Orgrimmar", class = "PRIEST" }) end
	w:addBot(GUS, { spot = "Thunder Bluff", acceptsInvites = true, money = 900000 })
	w:group({ ANA, BEA, DEE })
	w:advance(15)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().kickNow = true, true
	ok(DR.SetOpen(true), "control: open")
	w:advance(2)
	w:botWhisper(GUS, a, "summon pls") w:advance(4)
	eq(state(a, GUS), "joined", "control: in the group")
	stop(a)
	w:advance(3)
	local b, thanks = a.env.WuberDriveButton, 0
	local function press() if b and H.visible(b) then a:clickOn(b) end w:advance(2) end
	for _ = 1, 4 do if not w.ritual then press() end end
	if not w.ritual then a:setTarget(w:player(GUS)) w:cast(a, w.ritualName) w:advance(2) end
	w:clickPortal(BEA) w:clickPortal(DEE) w:advance(4)
	if w:player(GUS).pendingSummon then w:answerSummon(GUS, true) end
	w:advance(6)
	eq(state(a, GUS), "arrived", "summoned and landed")
	ok(w:openTrade(w:player(GUS), a), "a trade") w:advance(0.5)
	w:tradeMoney(w:player(GUS), DR.Due(row(a, GUS))) w:tradeAccept(w:player(GUS)) w:advance(0.5)
	w:tradeAccept(a.player) w:advance(3)
	eq(state(a, GUS), "paid", "paid")
	local before = #w:whispersTo(GUS)
	for _ = 1, 4 do press() w:advance(6) end
	thanks = #w:whispersTo(GUS) - before
	eq(thanks, 1, "one thank-you")
	eq(w:player(GUS).group, nil, "out of the group")
	eq(row(a, GUS), nil, "and off the list")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A crew of two Warlocks and a clicker
---------------------------------------------------------------------------
local function crew(lead, vers)
	local s = { w = H.NewWorld({}), cl = {} }
	local class = { [ANA] = "WARLOCK", [BEA] = "WARLOCK", [DEE] = "MAGE" }
	for _, n in ipairs({ ANA, BEA, DEE }) do
		local mates = {}
		for _, m in ipairs({ ANA, BEA, DEE }) do
			if m ~= n then mates[#mates + 1] = { name = m, role = class[m] == "WARLOCK" and "lock" or "helper", app = true } end
		end
		s.cl[n] = s.w:addClient(n, { spot = SPOT, class = class[n], shards = 10, saved = { Wuber = { chars = { [k(n)] = {
			crew = mates, captain = n == ANA and "" or ANA, wizard = true, price = 16000 } } } }, addonDirs = vers and dir(vers[n]) or nil })
	end
	for _, n in ipairs({ CHAD, CORA, GUS }) do s.w:addBot(n, { spot = FAR, class = "ROGUE", money = 900000, acceptsInvites = n == GUS }) end
	local all = { lead }
	for _, n in ipairs({ ANA, BEA, DEE }) do if n ~= lead then all[#all + 1] = n end end
	s.w:group(all)
	s.w:advance(20)
	for _, n in ipairs({ ANA, BEA, DEE }) do s.cl[n].W.Drive.opts().maxGroup = 5 end
	ok(s.cl[ANA].W.Drive.SetOpen(true), "control: open")
	s.w:advance(8)
	s.w:botWhisper(GUS, lead, "summon to ratchet pls") s.w:advance(6)
	if not s.w:player(GUS).group then s.w:join(s.w:player(lead), s.w:player(GUS)) end
	s.w:advance(4)
	for _, n in ipairs({ CHAD, CORA }) do s.w:botWhisper(n, lead, "summon to ratchet pls") s.w:advance(6) end
	eq(state(s.cl[lead], CHAD), "invited", "control: invited")
	eq(state(s.cl[lead], CORA), "queued", "control: waits")
	s.from = #s.w.invites
	return s
end
local function everywhere(s, name, want, tag)
	for _, n in ipairs({ ANA, BEA, DEE }) do eq(state(s.cl[n], name), want, tag .. ": " .. name .. " in the window of " .. n) end
end

for _, lead in ipairs({ ANA, BEA }) do
	test("stop 303: two Warlocks, " .. lead .. " leads: the captain's Stop counts in every window, and nobody is invited after it", function()
		local s = crew(lead)
		stop(s.cl[ANA])
		s.w:advance(4)
		eq(s.cl[BEA].W.Drive.IsOpen(), false, "the other Warlock is closed")
		everywhere(s, CHAD, nil, "turned away")
		everywhere(s, CORA, nil, "turned away")
		everywhere(s, GUS, "joined", "in the group")
		s.w:advance(20)
		eq(#s.w.invites, s.from, "no invite")
		s.w:join(s.w:player(lead), s.w:player(CHAD))
		s.w:advance(5)
		everywhere(s, CHAD, "joined", "took the open invite")
		ok(s.cl[ANA].W.Drive.SetOpen(true), "control: open again")
		s.w:advance(30)
		eq(invites(s.w, CORA, s.from), 0, "nobody turned away is invited")
		T.clean(s.w)
	end)

	test("stop 303: two Warlocks, " .. lead .. " leads: gold given to the other Warlock a second before the Stop, or as it is pressed", function()
		for _, crossed in ipairs({ false, true }) do
			local s = crew(lead)
			s.w:move(CHAD, SPOT)
			ok(s.w:openTrade(s.w:player(CHAD), s.w:player(BEA)), "control: a trade") s.w:advance(1)
			s.w:tradeMoney(s.w:player(CHAD), 16000) s.w:advance(1)
			s.w:tradeAccept(s.w:player(CHAD)) s.w:tradeAccept(s.w:player(BEA))
			if not crossed then s.w:advance(1) end
			stop(s.cl[ANA])
			s.w:advance(5)
			local tag = crossed and "crossed" or "before"
			for _, n in ipairs({ ANA, BEA, DEE }) do
				ok(row(s.cl[n], CHAD), tag .. ": still listed in the window of " .. n)
				eq(row(s.cl[n], CHAD).paid, 16000, tag .. ": the gold in the window of " .. n)
			end
			everywhere(s, CORA, nil, tag)
			T.clean(s.w)
		end
	end)
end

test("stop 303: two Warlocks: a rider whom only the other window knows goes with the captain's Stop too", function()
	local s = crew(BEA)
	for _, n in ipairs({ CHAD, CORA }) do s.cl[ANA].W.Drive.customers[k(n)] = nil end
	stop(s.cl[ANA])
	s.w:advance(4)
	for _, n in ipairs({ CHAD, CORA }) do eq(state(s.cl[BEA], n), nil, n .. " in the window that invites") end
	T.clean(s.w)
end)

test("stop 303: a crew Warlock's own Stop is as it was: the crew closes, and the invited rider keeps the ride", function()
	local s = crew(ANA)
	stop(s.cl[BEA])
	s.w:advance(4)
	eq(s.cl[ANA].W.Drive.IsOpen(), false, "the captain is closed too")
	eq(state(s.cl[ANA], CHAD), "invited", "still invited")
	T.clean(s.w)
end)

test("stop 303: Last ride, set by the engine, still takes nobody new, finishes who is listed and then closes by itself", function()
	local s = scene({ chat = true })
	eq(s.DR.SetLastRide(true), true, "on")
	s.w:advance(2)
	eq(s.DR.IsOpen(), true, "not closed: riders are listed")
	for _, n in ipairs({ CHAD, CORA }) do ok(row(s.d, n), n .. " keeps the place") end
	for _, n in ipairs({ CHAD, CORA, GUS }) do s.DR.Remove(row(s.d, n), "drop") end
	s.DR.Remove(row(s.d, QUIN), "drop")
	s.w:advance(5)
	eq(s.DR.IsOpen(), false, "closed by itself")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- (review) A /reload after the Stop, a trade that is open at the click, and an older window that leads
---------------------------------------------------------------------------

test("stop 303: a /reload after the Stop keeps the open invite's ride: who takes it and pays is a rider with that gold", function()
	local s = scene({ chat = true })
	stop(s.d)
	s.w:advance(5)
	s.d = s.w:reload(s.d)
	s.w:advance(8)
	eq(state(s.d, CHAD), nil, "control: off the list")
	s.w:join(s.d.player, s.w:player(CHAD))
	s.w:advance(4)
	eq(state(s.d, CHAD), "joined", "a rider again")
	eq(s.d.W.Drive.Due(row(s.d, CHAD)), 16000, "at the fare of then")
	pay(s.w, CHAD, T.ANITA, 16000)
	eq(row(s.d, CHAD).paid, 16000, "the gold counts")
	T.clean(s.w)
end)

test("stop 303: a /reload after the Stop does not make the open invite last longer than it does", function()
	local s = scene({ chat = true })
	stop(s.d)
	s.w:advance(40)
	s.d = s.w:reload(s.d)
	s.w:advance(40)
	s.w:join(s.d.player, s.w:player(CHAD))
	s.w:advance(4)
	eq(state(s.d, CHAD), nil, "no rider, as without the /reload")
	eq(#s.w.invites, s.from, "and nobody was invited")
	T.clean(s.w)
end)

test("stop 303: gold in a trade that a waiting rider had open at the Stop counts: listed again as paid, like any rider who pays beside the driver", function()
	local s = scene({ chat = true })
	s.w:move(CORA, SPOT)
	ok(s.w:openTrade(s.w:player(CORA), s.w:player(T.ANITA)), "control: a trade") s.w:advance(1)
	s.w:tradeMoney(s.w:player(CORA), 16000) s.w:advance(1)
	stop(s.d)
	s.w:advance(2)
	eq(state(s.d, CORA), nil, "control: turned away")
	s.w:tradeAccept(s.w:player(CORA)) s.w:tradeAccept(s.w:player(T.ANITA)) s.w:advance(3)
	ok(row(s.d, CORA), "listed again")
	eq(row(s.d, CORA) and row(s.d, CORA).paid, 16000, "with the gold")
	eq(state(s.d, CORA), "paid", "paid in full beside the driver")
	eq(s.DR.session.copper, 16000, "and in the takings")
	s.w:advance(12)
	eq(#s.w.invites, s.from, "nobody is invited")
	T.clean(s.w)
end)

test("stop 303: the other Warlock leads on 3.0.2: who takes the open invite after the captain's Stop is a rider in that window too", function()
	local s = crew(BEA, { [BEA] = "3.0.2" })
	stop(s.cl[ANA])
	s.w:advance(10)
	everywhere(s, CHAD, nil, "turned away")
	s.w:join(s.w:player(BEA), s.w:player(CHAD))
	s.w:advance(5)
	everywhere(s, CHAD, "joined", "took the open invite")
	T.clean(s.w)
end)
