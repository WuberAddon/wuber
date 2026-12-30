-- 3.0.0: two Warlocks press in the same moment, each for another rider, and too few are left to click both portals: one of them gives
-- way, also when the riders' rows name the place they go to, and that rider is to be summoned again in every window.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, BOB, FAY, GIL = "Ana Smith", "Bea Jones", "Bob Helper", "Fay Miller", "Gil Moss"
local SPOT, FAR = "Ratchet", "Orgrimmar"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function row(c, name) return c.W.Drive.customers[key(name)] end
local function press(c) return c:clickOn(c.env.WuberDriveButton) end

-- Ana leads, Bea is the other Warlock, Bob clicks. lat: s a message, or the sight of another's cast, takes. Both riders whispered Ana.
local function setup(lat)
	local w = H.NewWorld({ latency = lat })
	w.helperEvents = false
	local plain = w.unitEvent
	function w:unitEvent(...)
		local a = { ... }
		self:after(lat, function() plain(self, unpack(a)) end)
	end
	-- (and the game answers a key press as late: the other one's message may come in between)
	local cast = w.castBy
	function w:castBy(p, ...)
		local a, t = { ... }, p.target
		self:after(lat, function()
			local was = p.target
			p.target = t
			cast(self, p, unpack(a))
			p.target = was
		end)
	end
	local c = {}
	for i, me in ipairs({ ANA, BEA }) do
		c[i] = w:addClient(me, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [key(me)] = { wizard = true, price = 10000,
			captain = i == 1 and "" or ANA, crew = { { name = i == 1 and BEA or ANA, role = "lock", app = true }, { name = BOB, role = "helper", app = false } } } } } } })
	end
	w:addBot(BOB, { spot = SPOT, class = "MAGE" })
	w:group({ ANA, BEA, BOB })
	w:advance(2)
	c[1].W.Drive.SetOpen(true)
	w:advance(6)
	for _, n in ipairs({ FAY, GIL }) do
		w:addBot(n, { spot = FAR, class = "ROGUE", money = 90000 })
		w:botWhisper(n, c[1], "summon to ratchet pls")
		w:advance(8)
	end
	return w, c
end
local function portals(w)
	local n, one = 0, nil
	for _, r in pairs(w.rituals or {}) do n, one = n + 1, r.target.name end
	return n, one
end

for _, lat in ipairs({ 0.1, 0.3 }) do
	test(("v300 gave way: two keys within a second, messages take %.1f s: one portal, and the other rider is next again in both windows"):format(lat), function()
		local both = 0
		for gap = 0, 10 do for who = 1, 2 do
			local w, c = setup(lat)
			for _, n in ipairs({ FAY, GIL }) do ok(row(c[2], n) and row(c[1], n).station, n .. " is on both lists, with the place") end
			local first, second = c[who], c[3 - who]
			-- (each for another rider: Bea's list has them the other way round)
			row(c[2], GIL).priority = true
			c[2].W.Drive.Changed()
			w:advance(12)
			eq(c[1].W.Drive.Plan().title .. c[2].W.Drive.Plan().title, "Summon FaySummon Gil", "control")
			press(first)
			w:advance(gap * 0.05)
			press(second)
			w:advance(lat + 0.1)
			local up = portals(w)
			if up == 2 then both = both + 1 end
			w:advance(2 * lat + 1)
			local tag = ("gap %.2f, window %d first, %d casts: Ana %s/%s, Bea %s/%s"):format(gap * 0.05, who, up, row(c[1], FAY).state, row(c[1], GIL).state, row(c[2], FAY).state, row(c[2], GIL).state)
			local on = {}
			for i = 1, 2 do
				local n = 0
				for _, r in ipairs({ FAY, GIL }) do if row(c[i], r).state == "summoning" then n = n + 1 on[i] = r end end
				eq(n, 1, "one rider is being summoned, window " .. i .. ", " .. tag)
			end
			eq(on[1], on[2], "the same one, " .. tag)
			T.clean(w)
		end end
		ok(both > 0, "control: both cast at least once")
	end)
end
