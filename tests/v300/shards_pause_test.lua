-- 3.0.0 (as 2.9.26): a driver whose summoners have no Soul Shard left for one more rider takes nobody new (paused, "shards") and goes on by
-- itself when there are shards again. Riders already here are summoned as before.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function open(shards)
	local w = T.newWorld({ seed = 1 })
	local a = T.driver(w, T.ANITA, { spot = "Undercity", shards = shards })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite = true
	ok(DR.SetOpen(true), "open")
	w:advance(5)
	return w, a, DR
end
local function set(w, a, n)
	a.player.shards = n
	a:fire("BAG_UPDATE_DELAYED")
	w:advance(1)
end
local function put(DR, name, state)
	local c = { key = name:lower(), name = name, state = state, at = 0 }
	DR.customers[c.key] = c
	return c
end

test("v300 shards: none left pauses the service, one again and it goes on by itself", function()
	local w, a, DR = open(1)
	eq(DR.AutoPauseReason(), nil, "one shard, nobody here")
	set(w, a, 0)
	eq(DR.AutoPauseReason(), "shards", "none left")
	ok(DR.IsOpen(), "still open: a pause, not a close")
	eq(DR.AutoPauseLine(), "Paused: not enough Soul Shards", "the line")
	eq(DR.AdvertDue(), false, "no advert is due")
	set(w, a, 1)
	eq(DR.AutoPauseReason(), nil, "on again")
end)

test("v300 shards: the driver's own switches: needs no shard, or the away pause off", function()
	local _, _, DR = open(0)
	DR.opts().autoPause = false
	eq(DR.AutoPauseReason(), "shards", "whatever the away pause says")
	DR.opts().needShards = false
	eq(DR.AutoPauseReason(), nil, "casts without looking at shards: never paused for them")
end)

test("v300 shards: a rider in the group keeps the last one; their summon in progress is counted once", function()
	local _, a, DR = open(2)
	local c = put(DR, "Bo Rider", "joined")
	eq(DR.ShardsShort(), false, "two shards, one rider: room for one more")
	a.player.shards = 1 DR.ShardsChanged()
	eq(DR.ShardsShort(), true, "the last shard is that rider's")
	a.player.shards = 2 DR.ShardsChanged()
	c.state = "summoning"
	eq(DR.ShardsShort(), false, "summoning, the shard not gone yet")
	a.player.shards = 1 DR.ShardsChanged()
	eq(DR.ShardsShort(), false, "their shard is gone from the bags: the other one is free")
	c.state = "arrived"
	eq(DR.ShardsShort(), false, "landed")
	DR.customers[c.key] = nil
end)

test("v300 shards: another summoner's shards count; a count nobody can tell never pauses", function()
	local _, a, DR = open(0)
	local order, has, me = DR.CastOrder, DR.SummonerHasApp, a.W.myKey
	DR.CastOrder = function() return { me, "bea lock" } end
	DR.SummonerHasApp = function() return true end
	DR.peers["bea lock"] = { shards = 3 }
	eq(DR.ShardsShort(), false, "Bea has three")
	DR.peers["bea lock"].shards = 0
	eq(DR.ShardsShort(), true, "nobody has one")
	DR.peers["bea lock"].shards = -1
	eq(DR.ShardsShort(), false, "not told")
	DR.SummonerHasApp = function(k) return k == me end
	eq(DR.ShardsShort(), false, "without Wuber: cannot be told")
	DR.CastOrder, DR.SummonerHasApp, DR.peers["bea lock"] = order, has, nil
end)

test("v300 shards: with none left a rider who whispers is not invited; with shards again they are", function()
	local w, a, DR = open(0)
	w:addBot("Cy Rider", { spot = "Ratchet", acceptsInvites = false, faction = a.player.faction })
	local function invited()
		for _, i in ipairs(w.invites) do if i.to == "Cy Rider" then return true end end
		return false
	end
	w:chatFrom("Cy Rider", "summon to Undercity please", "WHISPER")
	w:advance(10)
	eq(invited(), false, "nobody could summon them")
	set(w, a, 5)
	w:advance(10)
	ok(invited(), "invited once there are shards")
end)

test("v300 shards: an invite the game turned away goes out again, but never while the driver is in an instance, however few shards", function()
	for _, c in ipairs({ { 1, false, 1 }, { 1, true, 0 }, { 5, true, 0 } }) do -- (shards, in an instance, invites that go out again)
		local w, a, DR = open(c[1])
		w:addBot(T.BOB, { spot = "Orgrimmar", acceptsInvites = false, faction = a.player.faction })
		w:inject(T.BOB, a.W.Encode("R", "AbCdEf", a.W.Char().dest, 10000, nil, nil, "3.0.0"), "WHISPER", a)
		w:advance(3)
		local row = DR.customers[a.W.Key(T.BOB)]
		eq(row and row.state, "invited", "setup: invited")
		local before, inside = #w.invites, a.W.InInstance
		a.W.InInstance = function() return c[2] end
		eq(DR.AutoPauseReason(), c[2] and "instance" or "shards", "why it pauses")
		ok(DR.TurnedAway(row), "setup: asked again soon")
		w:advance(6)
		eq(#w.invites - before, c[3], c[1] .. " shards, in an instance: " .. tostring(c[2]))
		a.W.InInstance = inside
		T.clean(w)
	end
end)

-- Bo is invited from a whisper and holds the last Soul Shard; then their Wuber asks for the ride
local function lastOne(shards)
	local w, a, DR = open(shards)
	w:addBot(T.BOB, { spot = "Orgrimmar", acceptsInvites = false, faction = a.player.faction })
	w:addBot(T.ANA, { spot = "Orgrimmar", acceptsInvites = false, faction = a.player.faction })
	w:chatFrom(T.BOB, "WTB summon to " .. a.W.Char().dest, "WHISPER")
	w:advance(1)
	local k = a.W.Key(T.BOB)
	eq(DR.customers[k] and DR.customers[k].state, "invited", "setup: invited from the whisper")
	local said = {}
	local real = a.env.C_ChatInfo.SendAddonMessage
	a.env.C_ChatInfo.SendAddonMessage = function(p, text, chan, to, ...)
		if chan == "WHISPER" and text:find("^[AN]~") then said[#said + 1] = tostring(to) .. " " .. text end
		return real(p, text, chan, to, ...)
	end
	local function ask(name, id)
		w:inject(name, a.W.Encode("R", id, a.W.Char().dest, 10000, nil, nil, "3.0.0"), "WHISPER", a)
		w:advance(4)
		return table.concat(said, "; ")
	end
	return w, a, DR, k, ask
end

test("v300 shards: the last shard is kept for an invited rider: their booking gets its yes; nobody new is let in by it", function()
	local w, a, DR, k, ask = lastOne(1)
	eq(DR.AutoPauseReason(), "shards", "setup: none for one more")
	eq(ask(T.BOB, "AbCdEf"):match("^%S+ %S+ A~1~AbCdEf~10000") ~= nil, true, "a yes at the fare")
	eq(DR.customers[k].wuberRide, "AbCdEf", "the row has the booking")
	eq(DR.customers[k].state, "invited", "and stays invited")
	eq(#w.invites, 1, "one invite in all")
	ok(ask(T.ANA, "BcDeFg"):find("N~1~BcDeFg~closed", 1, true), "somebody new hears no")
	eq(DR.customers[a.W.Key(T.ANA)], nil, "and is not listed")
	eq(DR.AutoPauseReason(), "shards", "still paused for the others")
	T.clean(w)
end)

test("v300 shards: any other reason to pause as well: the invited rider is kept and nothing is said, as before", function()
	for name, stop in pairs({
		instance = function(a) a.W.InInstance = function() return true end end,
		["by hand"] = function(_, DR) DR.SetPaused(true) end,
		["last ride"] = function(_, DR) DR.SetLastRide(true) end,
	}) do
		local w, a, DR, k, ask = lastOne(1)
		stop(a, DR)
		eq(ask(T.BOB, "AbCdEf"), "", name .. ": nothing is said")
		eq(DR.customers[k] and DR.customers[k].state, "invited", name .. ": still invited")
		eq(DR.customers[k].wuberRide, nil, name .. ": no booking on the row")
		T.clean(w)
	end
end)
