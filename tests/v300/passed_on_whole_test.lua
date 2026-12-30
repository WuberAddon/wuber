-- What a client passes on to others arrives whole: the drivers named in a beacon for the other channel name (a text field of a message
-- holds 60 bytes; who does not fit has their turn in the next one), and the names a rider tells the next one, long Russian ones too.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)

local function chan(c) return c.W.Mod("Net.Channels") end
local function scale(c) return c.W.Mod("Net.ChannelScale") end
local function place(c) return chan(c).indexOf(c.W.CHANNEL) end
local function til(w, limit, fn)
	for _ = 1, limit do
		if fn() then return true end
		w:advance(1)
	end
	return false
end

-- A driver on the first name of the walk and one on the second, who cannot use the first; each knows of the other
local function twoNames()
	local w, out = T.newWorld({ seed = 1, frameStep = 1 }), {}
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local function seat(client)
		for _, e in ipairs(client.player.channels) do
			if out[client] and not e.pending and e.name:lower() == chan(client).Name(1):lower() then
				e.deaf = true
				if w.channels[e.name:lower()] then w.channels[e.name:lower()].members[client] = nil end
			end
		end
	end
	local join, send = w.joinChannel, w.sendAddon
	function w.joinChannel(self, client, name)
		local a, b = join(self, client, name)
		self:after(self.joinDelay + 0.001, function() seat(client) end, client, "seat")
		return a, b
	end
	function w.sendAddon(self, client, ...) seat(client) return send(self, client, ...) end
	local function driver(name)
		local c = Swarm.addClient(w, name .. " Test", { light = true, driver = true })
		c.W.SetLocalDriver(function()
			if c.W.Char().drive ~= true then return nil end
			return { dest = "Orgrimmar", mapID = c.env.C_Map.GetBestMapForUnit("player"), x = 0.5, y = 0.5, price = 10000,
				service = c.W.Me(), state = "open", team = 3, seats = 4 }
		end)
		return c
	end
	local near, far = driver("Near"), driver("Far")
	local r1, r2 = Swarm.addClient(w, "One Test", { light = true }), Swarm.addClient(w, "Two Test", { light = true })
	out[far], out[r2] = true, true
	w:advance(20)
	near.W.SetDriving(true) far.W.SetDriving(true)
	ok(til(w, 400, function() return place(near) == 1 and place(far) == 2 end), "control: a driver on each name")
	Swarm.setWindow(r1, true) Swarm.setWindow(r2, true)
	ok(til(w, 400, function() return place(r1) == 1 and place(r2) == 2 end), "control: a rider on each name")
	w:advance(60)
	return w, near
end

test("v300 passed on whole: every driver passed on arrives with name and place, and who had no room is named in the next one", function()
	local w, near = twoNames()
	local W, S = near.W, scale(near)
	local one, two = chan(near).Name(1):lower(), chan(near).Name(2):lower()
	W.drivers = {}
	local want = {}
	for i, name in ipairs({ "Annabella Ashvalewood", "Bernadetta Brightmoor", "Constantin Coldwater", "Dominicana Duskwood" }) do
		local k, now = W.Key(name), near.env.GetTime()
		want[k] = true
		W.drivers[k] = { key = k, name = name, dest = "Blackrock Mountain", state = "open", price = 12300 + i, at = now, chanOn = { [two] = { at = now } } }
	end
	local got, said = {}, 0
	for _ = 1, 4 do
		local text = S.passField(one, 200)
		if not text then break end
		said = said + 1
		local f = {}
		for i = 1, 34 do f[i] = "" end
		f[35] = text
		local _, _, fields = W.Decode(W.Encode("D", unpack(f, 1, 35)))
		eq(fields[35], text, "nothing of it is cut")
		for _, row in ipairs(S.passRead(fields[35])) do
			eq(row.place, "Blackrock Mountain", "the whole place")
			got[W.Key(row.name)] = true
		end
	end
	ok(said >= 1, "control: there is something to pass on")
	for k in pairs(want) do ok(got[k], k .. " was passed on") end
	T.clean(w)
end)

test("v300 passed on whole: the names a rider tells another are whole, however long, as many as one message holds", function()
	local w = T.newWorld({ seed = 5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local r = T.rider(w)
	T.settle(w)
	r.W.UI.Show("home")
	ok(til(w, 120, function() return r.W.OnNetwork() end), "control: on the network")
	local W, Spread = r.W, r.W.Mod("Net.ChannelSpread")
	-- eight Russian names of 46 bytes, all met on a stop
	local names, met = {}, nil
	for i = 1, 8 do names[i] = "\208" .. string.char(143 + i) .. ("\208\176"):rep(10) .. " \208" .. string.char(143 + i) .. ("\208\190"):rep(11) end
	for i = 1, 60 do
		local n, v = debug.getupvalue(Spread.asked, i)
		if n == "S" then met = v.met end
	end
	ok(met, "control: whom she met")
	local real = W.drivers
	local function meet()
		for _, name in ipairs(names) do
			local k = W.Key(name)
			met[k] = r.env.GetTime()
			real[k] = { key = k, name = name, dest = "Ratchet", state = "open", price = 10000, at = r.env.GetTime() }
		end
	end
	w:addBot("Bea Newer", { spot = "Orgrimmar", class = "MAGE" })
	meet()
	local mark = #w.addonLog
	w:inject("Bea Newer", "Q~1~~~~~~~" .. W.VERSION .. "~ab12", "CHANNEL", r, nil, W.CHANNEL)
	for _ = 1, 40 do w:advance(0.2) meet() end -- (the made-up rows are still there at that moment)
	local told
	for i = mark + 1, #w.addonLog do local m = w.addonLog[i] if m.from == r.player.name and m.chatType == "WHISPER" and m.text:find("^K~") then told = m.text end end
	ok(told, "control: she told the new one")
	local isName, n = {}, 0
	for _, name in ipairs(names) do isName[name] = true end
	for name in told:gmatch("~([^~%d][^~]*)") do
		n = n + 1
		ok(isName[name], "a whole name: " .. name)
	end
	ok(n >= 4 and #told <= 250, "as many as fit: " .. n)
	T.clean(w)
end)
