-- (4.2.1) Every open driver is heard for itself, on the first channel name too. Drivers tell riders on which name they speak, and a rider goes where
-- most of them are. But most drivers open on the first name, and a rider taken to a later one did not hear them: who had just come back knew nothing
-- of them for half a minute or more, who sat there for minutes. So while fewer than five drivers name the first name (Net/ChannelSlots.lua)
--   asks first  nobody's word takes the rider off it before the drivers there have had time to answer one question (firstStays); there is no such
--               wait on a name that gives nothing back
-- lua5.1 tests/run.lua --files=v421/first_name_test
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local RIDER = "Look Rider"

local function slots(c) return c.W.Mod("Net.ChannelSlots") end
local function place(c) return slots(c).placeOf(c.W.CHANNEL) end
local function heard(r, d)
	local x = r.W.drivers[d.W.Key(d.player.name)]
	return x ~= nil and not x.told and x.state == "open"
end
-- seconds until fn says yes (nil: not within the limit)
local function til(w, limit, fn)
	for s = 0, limit do
		if fn() then return s end
		w:advance(1)
	end
	return nil
end
local function window(c, open)
	c.W.UI = c.W.UI or {}
	c.W.UI.IsShown = function() return c.swarmWindow == true end
	Swarm.setWindow(c, open)
end

-- An evening: the first two names were full when n drivers opened, so they speak on a later one; a rider has met them there. By now the first names
-- let people in again, and one more driver (v.new) opens
local function evening(seed, n)
	local w = T.newWorld({ seed = seed, frameStep = 1 })
	w.channelCycle, w.channelSlots, w.channelLimit, w.numberEarly = true, true, 20, true
	local v = { w = w, ds = {}, late = {} }
	for i = 1, n do
		v.ds[i] = Swarm.addClient(w, "Late " .. string.char(64 + i) .. "x", { driver = true, light = true })
		v.late[v.ds[i]] = true
	end
	v.new = Swarm.addClient(w, "New Lock", { driver = true, light = true })
	v.r = Swarm.addClient(w, RIDER, { light = true })
	local C = v.r.W.Mod("Net.Channels")
	v.one = C.Name(1):lower()
	for i = 1, 2 do w:disableChannel(C.Name(i), function(c) return v.late[c] == true end) end
	T.settle(w, 40)
	for _, d in ipairs(v.ds) do d.W.SetDriving(true) end
	w:advance(60)
	for _, d in ipairs(v.ds) do ok(place(d) >= 3, "setup: the drivers of the evening speak on a later name") end
	window(v.r, true)
	ok(til(w, 200, function()
		for _, d in ipairs(v.ds) do if not heard(v.r, d) then return false end end
		return true
	end), "setup: the rider has met them")
	w:advance(20)
	return v
end
-- From now on the first name is full for the rider: it takes her in and gives her nothing, not even her own words
local function silent(v)
	local join = v.w.joinChannel
	function v.w.joinChannel(self, c, name, ...)
		local a, b = join(self, c, name, ...)
		if c == v.r and name:lower() == v.one then
			self:after(self.joinDelay + 0.001, function()
				for _, e in ipairs(c.player.channels) do
					if e.name:lower() == v.one and not e.pending then
						e.deaf = true
						if self.channels[v.one] then self.channels[v.one].members[c] = nil end
					end
				end
			end, c, "seat")
		end
		return a, b
	end
end
-- the rider is back after a /reload, a while later; before(v): what happens meanwhile
local function back(v, before)
	local w = v.w
	window(v.r, false)
	w:advance(200)
	before(v)
	w:advance(60)
	v.r = w:reload(v.r)
	w:advance(5)
	window(v.r, true)
end
-- n open drivers whom the rider knows say that they speak on the third name (the word of a driver whom she asked by whisper, Net.Inbox)
local function elsewhere(w, r, n)
	for i = 1, n do
		local name = "Else " .. string.char(64 + i) .. "x"
		if not w:player(name) then w:addBot(name, { class = "WARLOCK" }) end
		local f = {}
		for k = 1, 29 do f[k] = "" end
		f[1], f[2], f[3], f[4], f[5], f[6], f[7] = "Ratchet", "1413", "500", "500", "20000", "", "open"
		f[8], f[9], f[11], f[13], f[14], f[16] = "3", "9", "4.2.1", "0", "1", "1"
		w:inject(name, "D~1~" .. table.concat(f, "~"), "CHANNEL", nil, nil, r.W.Mod("Net.Channels").Name(1))
		slots(r).noteNamed(r.W.Key(name), 3)
	end
end
-- another rider's question, heard on the first name
local function asks(w, r)
	w:addBot("Other Rider", { class = "MAGE" })
	w:inject("Other Rider", "Q~1~1~~~~~~4.2.1~0001", "CHANNEL", nil, nil, r.W.Mod("Net.Channels").Name(1))
end
-- (two drivers on the later name, and more of them than a rider needs to have heard)
local SCENES = { { 1, 2 }, { 2, 2 }, { 3, 2 }, { 1, 6 }, { 2, 6 } }

test("421 first name: a rider asks there before the others' word leads to a later one", function()
	for _, sc in ipairs(SCENES) do
		local w = T.newWorld({ seed = sc[1], frameStep = 1 })
		w.channelCycle, w.channelSlots, w.channelLimit, w.numberEarly = true, true, 20, true
		local d = Swarm.addClient(w, "New Lock", { driver = true, light = true })
		local r = Swarm.addClient(w, RIDER, { light = true })
		T.settle(w, 40)
		d.W.SetDriving(true)
		w:advance(60)
		eq(place(d), 1, "setup: an open driver speaks on the first name")
		window(r, true)
		ok(til(w, 10, function() return slots(r).inFirst() end), "setup: the rider is in the first name")
		ok(not heard(r, d), "setup: and does not know that driver yet")
		elsewhere(w, r, sc[2])
		asks(w, r) -- (so her own question waits a few seconds: the answers to another rider's serve her too)
		local s = til(w, 120, function() return heard(r, d) end)
		ok(s and s <= 15, ("seed %d, %d drivers elsewhere: the one on the first name is known after %s s"):format(sc[1], sc[2], tostring(s)))
		local m = til(w, 30, function() return place(r) == 3 end)
		ok(m and s + m <= 30, "then she goes where most of them are")
		T.clean(w)
	end
end)

test("421 first name: one that takes the rider in and gives nothing back holds her up for no more than two seconds", function()
	for seed = 1, 3 do
		local v = evening(seed, 2)
		back(v, function()
			v.late = { [v.new] = true, [v.ds[1]] = true, [v.ds[2]] = true }
			silent(v)
			v.new.W.SetDriving(true)
		end)
		ok(place(v.new) >= 3, "setup: the new driver speaks on a later name")
		local s = til(v.w, 60, function() return heard(v.r, v.new) end)
		ok(s and s <= 6, ("seed %d: the new driver is known after %s s"):format(seed, tostring(s)))
		T.clean(v.w)
	end
end)
