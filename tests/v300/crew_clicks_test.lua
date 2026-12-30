-- 2.9.13 and 3.0.0: who helped at a portal is counted. As recorded in the game, a click on a portal sends no event to anybody, and no window sees
-- which spell another player casts (hideSpellIds = "others"). So the window of the caster names the helpers after the summon.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, BOB, CAM, CAL = "Ana Smith", "Bea Jones", "Bob Helper", "Cam Helper", "Cal Brown"
local DAN, EVE, WES = "Dan Miller", "Eve Moss", "Wes Other"
local SPOT, FAR = "Undercity", "Orgrimmar"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function row(c, name) return c.W.Drive.customers[key(name)] end

-- o.crew: who is linked by the Crew page of Ana's window: { { name, class, how } }; how: "yes" (has Wuber and says Yes), "mute" (has
-- Wuber, and nothing it sends ever arrives, as on a trial account: taken with "Add anyway"), "plain" (no Wuber: "Add anyway").
-- o.others: names in the group at the spot who are not in the crew. o.riders: who is summoned (Dan). o.events: the game tells of a click.
local function world(o)
	local w = H.NewWorld({ senderFormat = o.sender })
	w.hideSpellIds, w.helperEvents = "others", o.events == true
	local mute = {}
	local real = w.sendAddon
	function w:sendAddon(client, ...)
		if mute[client.player.name] then return 0 end
		return real(self, client, ...)
	end
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10 })
	local clients, all = { [ANA] = ana }, { ANA }
	for _, m in ipairs(o.crew or {}) do
		if m[3] == "plain" then w:addBot(m[1], { spot = SPOT, class = m[2], shards = m[2] == "WARLOCK" and 5 or nil })
		else clients[m[1]] = w:addClient(m[1], { spot = SPOT, class = m[2], shards = m[2] == "WARLOCK" and 5 or nil }) end
		mute[m[1]] = m[3] == "mute"
		all[#all + 1] = m[1]
	end
	for _, n in ipairs(o.others or {}) do w:addBot(n, { spot = SPOT, class = "MAGE" }) all[#all + 1] = n end
	local riders = o.riders or { DAN }
	for _, n in ipairs(riders) do w:addBot(n, { spot = FAR, class = "ROGUE", money = 90000 }) end
	w:advance(1)
	local D = ana.W.Drive
	for _, m in ipairs(o.crew or {}) do
		if m[3] ~= "plain" then D.OfferCrew(m[1]) end
		w:advance(1)
		if m[3] ~= "plain" then clients[m[1]].W.Drive.AnswerOffer(ANA, true) end
		w:advance(1)
		if m[3] ~= "yes" then D[m[2] == "WARLOCK" and "AddPlainSummoner" or "AddPlainHelper"](m[1]) end
	end
	for _, n in ipairs(riders) do all[#all + 1] = n end
	w:group(all)
	w:advance(2)
	D.SetOpen(true)
	w:advance(3)
	for _, n in ipairs(riders) do D.Do("ADD", n) w:advance(0.5) end
	w:advance(2)
	return w, ana, clients
end

local function summon(w, c, name, a, b)
	c:setTarget(w:player(name))
	w:cast(c, w.ritualName)
	w:advance(3)
	w:clickPortal(a)
	w:advance(0.5)
	if b then w:clickPortal(b) w:advance(6) end
end
-- "Ana 1/0, Bob 0/1": casts and clicks of everybody in this window's split
local function split(c)
	local out = {}
	for _, r in ipairs((c.W.Drive.Cut())) do
		if r.casts + r.clicks > 0 then out[#out + 1] = r.name:match("^%S+") .. " " .. r.casts .. "/" .. r.clicks end
	end
	table.sort(out)
	return table.concat(out, ", ")
end
local function paid(w, c, name) return (row(c, name) or {}).state end

for _, k in ipairs({
	{ "trial accounts whose messages never arrive", "mute", "MAGE" },
	{ "a trial account that is a Warlock", "mute", "WARLOCK" },
	{ "helpers who have Wuber", "yes", "MAGE" },
	{ "a Warlock of the crew who has Wuber", "yes", "WARLOCK" },
	{ "helpers without Wuber", "plain", "MAGE" },
	{ "a Warlock without Wuber", "plain", "WARLOCK" },
}) do
	for _, sender in ipairs({ "space", "realm" }) do
		test("crew clicks: " .. k[1] .. (sender == "realm" and ", names with their world" or "") .. ": both who clicked are counted, once each", function()
			local w, ana, clients = world({ crew = { { BOB, k[3], k[2] }, { CAM, "MAGE", k[2] } }, sender = sender })
			eq(split(ana), "")
			summon(w, ana, DAN, clients[BOB] or BOB, clients[CAM] or CAM)
			eq(split(ana), "Ana 1/0, Bob 0/1, Cam 0/1")
			eq(row(ana, DAN).state, "arrived")
			ok(ana.W.Drive.Due(row(ana, DAN)) > 0, "the fare is asked for as ever")
			w:advance(20)
			eq(split(ana), "Ana 1/0, Bob 0/1, Cam 0/1", "and no more later")
			if clients[BOB] and k[2] == "yes" then eq(split(clients[BOB]), "Ana 1/0, Bob 0/1, Cam 0/1", "the same in Bob's window") end
			T.clean(w)
		end)
	end
end

test("crew clicks: a client that does tell of a click: still once each", function()
	local w, ana, clients = world({ crew = { { BOB, "MAGE", "yes" }, { CAM, "MAGE", "yes" } }, events = true })
	summon(w, ana, DAN, clients[BOB], clients[CAM])
	eq(split(ana), "Ana 1/0, Bob 0/1, Cam 0/1")
	eq(split(clients[BOB]), "Ana 1/0, Bob 0/1, Cam 0/1")
	T.clean(w)
end)

test("crew clicks: two summons, three clickers: everybody who stands there, once a summon; not the rider who has landed", function()
	local w, ana, clients = world({ crew = { { BOB, "MAGE", "mute" }, { CAM, "MAGE", "plain" }, { CAL, "PRIEST", "yes" } }, riders = { DAN } })
	summon(w, ana, DAN, clients[BOB], CAM)
	eq(split(ana), "Ana 1/0, Bob 0/1, Cal 0/1, Cam 0/1")
	w:addBot(EVE, { spot = FAR, class = "ROGUE", money = 90000 })
	w:group({ ANA, BOB, CAM, CAL, DAN, EVE })
	w:advance(2)
	ana.W.Drive.Do("ADD", EVE)
	w:advance(1)
	summon(w, ana, EVE, CAM, clients[CAL])
	eq(split(ana), "Ana 2/0, Bob 0/2, Cal 0/2, Cam 0/2")
	T.clean(w)
end)

test("crew clicks: who is away, offline or dead did not click", function()
	for _, how in ipairs({ "away", "offline", "dead" }) do
		local w, ana = world({ crew = { { BOB, "MAGE", "plain" }, { CAM, "MAGE", "plain" }, { CAL, "MAGE", "plain" } } })
		local cal = w:player(CAL)
		if how == "away" then w:move(CAL, FAR) elseif how == "offline" then cal.online = false else cal.dead = true end
		w:advance(2)
		summon(w, ana, DAN, BOB, CAM)
		eq(split(ana), "Ana 1/0, Bob 0/1, Cam 0/1", how)
		T.clean(w)
	end
end)

test("crew clicks: nobody in the crew: the two of the group at the spot clicked, with three nobody can tell", function()
	local w, ana = world({ others = { BOB, CAM } })
	summon(w, ana, DAN, BOB, CAM)
	eq(split(ana), "Ana 1/0, Bob 0/1, Cam 0/1")
	T.clean(w)
	w, ana = world({ others = { BOB, CAM, CAL } })
	summon(w, ana, DAN, BOB, CAM)
	eq(split(ana), "Ana 1/0")
	T.clean(w)
end)

test("crew clicks: one of the crew and one other: both; one of the crew and two others: only the one of the crew is known", function()
	local w, ana = world({ crew = { { BOB, "MAGE", "plain" } }, others = { CAM } })
	summon(w, ana, DAN, BOB, CAM)
	eq(split(ana), "Ana 1/0, Bob 0/1, Cam 0/1")
	T.clean(w)
	w, ana = world({ crew = { { BOB, "MAGE", "plain" } }, others = { CAM, CAL } })
	summon(w, ana, DAN, BOB, CAM)
	eq(split(ana), "Ana 1/0, Bob 0/1")
	T.clean(w)
end)

test("crew clicks: a rider who was summoned a moment ago and clicks is never one of the crew", function()
	local w, ana = world({ others = { BOB, CAM }, riders = { DAN, EVE } })
	summon(w, ana, DAN, BOB, CAM)
	w:addBot(WES, { spot = FAR })
	w:group({ ANA, BOB, DAN, EVE })
	w:advance(2)
	summon(w, ana, EVE, BOB, DAN)
	eq(split(ana), "Ana 2/0, Bob 0/2, Cam 0/1", "Bob and Dan clicked for Eve, and Dan is a rider")
	T.clean(w)
end)

test("crew clicks: a Warlock at a summon of their own did not click", function()
	local w, ana, clients = world({ crew = { { BEA, "WARLOCK", "yes" }, { BOB, "MAGE", "plain" }, { CAM, "MAGE", "plain" } }, riders = { DAN, EVE } })
	local bea = clients[BEA]
	ana:setTarget(w:player(DAN))
	w:cast(ana, w.ritualName)
	w:advance(2)
	bea:setTarget(w:player(EVE))
	w:cast(bea, w.ritualName)
	w:advance(2)
	-- both portals are up; the two clickers close Ana's, then Bea's
	local rit = w.rituals
	eq((rit[ANA] and 1 or 0) + (rit[BEA] and 1 or 0), 2, "two portals")
	w:clickPortal(BOB) w:clickPortal(CAM)
	w:advance(0.5)
	w:clickPortal(BOB) w:clickPortal(CAM)
	w:advance(8)
	local s = split(ana)
	eq(s, "Ana 1/0, Bea 1/0, Bob 0/2, Cam 0/2")
	eq(split(bea), s, "the same in Bea's window")
	T.clean(w)
end)

test("crew clicks: a summon by another Warlock of the crew: their window names who helped, the captain too", function()
	local w, ana, clients = world({ crew = { { BEA, "WARLOCK", "yes" }, { BOB, "MAGE", "mute" } } })
	summon(w, clients[BEA], DAN, clients[BOB], ana)
	eq(split(ana), "Ana 0/1, Bea 1/0, Bob 0/1")
	eq(split(clients[BEA]), "Ana 0/1, Bea 1/0, Bob 0/1")
	T.clean(w)
end)

test("crew clicks: a summon by a Warlock without Wuber: the driver's window names who helped, itself too", function()
	local w, ana = world({ crew = { { WES, "WARLOCK", "plain" }, { BOB, "MAGE", "plain" } } })
	w:botCast(WES, DAN)
	w:advance(4)
	w:clickPortal(ana)
	w:clickPortal(BOB)
	w:advance(6)
	eq(split(ana), "Ana 0/1, Bob 0/1, Wes 1/0")
	T.clean(w)
end)

test("crew clicks: a portal nobody came through counts for nobody", function()
	local w, ana = world({ crew = { { BOB, "MAGE", "plain" }, { CAM, "MAGE", "plain" } } })
	summon(w, ana, DAN, BOB)
	w:cancelRitual(ANA)
	w:advance(4)
	eq(split(ana), "")
	T.clean(w)
end)

test("crew clicks: the END goes first on the crew's line, the names after it", function()
	local w, ana = world({ crew = { { BOB, "MAGE", "plain" }, { CAM, "MAGE", "plain" }, { BEA, "WARLOCK", "yes" } } })
	local kinds = {}
	local real = w.sendAddon
	function w:sendAddon(client, prefix, text, ...)
		local k = text:match("^(%u+)~")
		if prefix == "WUBERT" and client == ana and (k == "END" or k == "HELP") then kinds[#kinds + 1] = k end
		return real(self, client, prefix, text, ...)
	end
	summon(w, ana, DAN, BOB, CAM)
	w:advance(5)
	eq(kinds[1], "END")
	local n = 0
	for _, k in ipairs(kinds) do if k == "HELP" then n = n + 1 end end
	eq(n, 3, "one HELP for each who stands there")
	T.clean(w)
end)

test("crew clicks: with no other window of the crew in the group the names are not sent, and they count here", function()
	local w, ana = world({ crew = { { BOB, "MAGE", "plain" }, { CAM, "MAGE", "plain" } } })
	local sent = 0
	local real = w.sendAddon
	function w:sendAddon(client, prefix, text, ...)
		if prefix == "WUBERT" and text:match("^HELP~") then sent = sent + 1 end
		return real(self, client, prefix, text, ...)
	end
	summon(w, ana, DAN, BOB, CAM)
	eq(split(ana), "Ana 1/0, Bob 0/1, Cam 0/1")
	eq(sent, 0)
	T.clean(w)
end)
