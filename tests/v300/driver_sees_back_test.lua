-- 3.0.0: a driver whose line drops again and again, seen by another driver who is open and has the window shown: back on the list as
-- soon as for a rider (Net/Beacons.lua, Reach.out). It took half an hour, and was kept over a login.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local MINE = 7401
local CODE = { ["EU-PvE"] = "A", ["EU-RPPvP"] = "D" }
-- One rider; type: the server type they picked (nil: never asked, not known). The game's "No player named" takes its way to the server.
-- helper: what the servers table of the Wuber Helper says about the rider's server (an old file may be wrong).
local function rider(pick, helper)
	local w = T.newWorld({ seed = 1, realm = "" })
	w.serverNo = MINE
	local function server(env)
		local real = env.UnitGUID
		env.UnitGUID = function(u) if u == "player" then return "Player-" .. w.serverNo .. "-0A1B2C3D" end return real(u) end
		if helper then env.WuberHelperData = { v = 1, servers = { [MINE] = helper } } end
	end
	local add = w.addClient -- (a /reload makes the client anew: on the same server)
	function w.addClient(self, name, o)
		if name == T.TESTCHAR then o.prepare = server end
		return add(self, name, o)
	end
	-- the game's answer to a whisper to nobody comes after its way to the server and back, not inside the click
	local say = w.whisper
	function w.whisper(self, client, target, text, how)
		local p = self:player(target)
		if p and p.online then return say(self, client, target, text, how) end
		self:after(self:whisperDelay(), function() client:chatEvent("CHAT_MSG_SYSTEM", ("No player named '%s' is currently playing."):format(target)) end, client, "whisper bounce")
		return false
	end
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance", realm = "", money = 9000000 })
	T.settle(w)
	if pick then ok(r.W.SetRuleset(pick), "setup: picked") end
	eq(r.W.Ruleset(), pick or helper, "setup: the rider's type")
	return w, r
end
-- A driver's word on the channel. o: price, type, server (as they travel; nil: not said)
local function say(w, r, name, o)
	o = o or {}
	local f = { "Ratchet", "1413", "620", "380", tostring(o.price or 10000), "", "open", "1", "3", "A", "2.9.11", "", "0", "0", "", "1" }
	for i = 17, 32 do f[i] = "" end
	local code = o.type and CODE[o.type]
	f[29] = code or ""
	f[32] = code and o.server and code .. o.server or ""
	w:inject(name, "D~1~" .. table.concat(f, "~"), "CHANNEL", r, "WUBER", r.W.CHANNEL)
end
local function row(r, name) return r.W.drivers[r.W.Key(name)] end

test("driver sees them back: a driver whose line drops again and again is back on an open driver's list as soon as on a rider's", function()
	for _, open in ipairs({ false, true }) do
		local w, r = rider("EU-RPPvP")
		local n = "Near Aa"
		local p = w:addBot(n, { faction = "Alliance" })
		if open then
			r.W.SetLocalDriver(function() return { dest = "Ratchet", mapID = 1413, x = 0.6, y = 0.4, price = 20000, service = r.W.Me(), state = "open", team = 3, seats = 4 } end)
		end
		r.W.UI.Toggle(true)
		eq(r.W.DriverBeacon() ~= nil and r.W.DriverBeacon() ~= false, open, "setup: open")
		say(w, r, n) w:advance(5)
		for time = 1, 5 do
			ok(row(r, n), "setup: listed, " .. time .. (open and ", driving" or ""))
			p.online = false
			r.W.SendTo(n, "Q", "1") w:advance(30)
			eq(row(r, n), nil, "setup: gone, " .. time)
			p.online = true
			say(w, r, n) w:advance(20)
			ok(row(r, n), "listed again, time " .. time .. (open and ", driving" or ""))
			w:advance(8)
		end
		T.clean(w)
	end
end)
