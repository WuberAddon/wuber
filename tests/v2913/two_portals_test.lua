-- 2.9.13: a crew of exactly three Warlocks, "whoever clicks first". Two press a moment apart with two riders waiting: only one portal
-- opens, for a second one would leave a single Warlock to click both, and neither could finish.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL, DAN, EVE = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Miller", "Eve Moss"
local LOCKS = { ANA, BEA, CAL }
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function press(c) c.W.Drive.Button.Refresh() return c:clickOn(c.env.WuberDriveButton) end
local function portals(w) local n = 0 for _ in pairs(w.rituals or {}) do n = n + 1 end return n end

-- bots: that many more clickers of the crew at the stone
local function setup(bots)
	local w, cs, names = H.NewWorld(), {}, { ANA, BEA, CAL }
	for i = 1, bots do names[#names + 1] = i == 1 and "Bob Helper" or "Cam Helper" end
	for _, me in ipairs(LOCKS) do
		local crew = {}
		for i, n in ipairs(names) do if n ~= me then crew[#crew + 1] = { name = n, role = i <= 3 and "lock" or "helper", app = i <= 3 } end end
		cs[#cs + 1] = w:addClient(me, { spot = "Ratchet", class = "WARLOCK", shards = 20, saved = { Wuber = { chars = { [key(me)] = {
			captain = me == ANA and "" or ANA, wizard = true, price = 10000, crew = crew, caster = me == ANA and "-" or nil } } } } })
	end
	for i = 4, #names do w:addBot(names[i], { spot = "Ratchet", class = "MAGE" }) end
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = "Orgrimmar", class = "ROGUE", acceptsSummon = false }) names[#names + 1] = n end
	w:group(names)
	w:advance(1)
	cs[1].W.Drive.SetOpen(true)
	cs[1].W.Drive.SetOpt("takeNextRider", true)
	w:advance(3)
	for _, n in ipairs({ DAN, EVE }) do cs[1].W.Drive.Do("ADD", n) w:advance(0.5) end
	w:advance(10)
	return w, cs
end

test("three Warlocks and nobody else: two who press a moment apart open one portal, and both riders come", function()
	local w, cs = setup(0)
	for _, gap in ipairs({ 0.02, 0.06, 0.1, 0.3 }) do
		local x = gap == 0.02 and w or nil
		if not x then x, cs = setup(0) end
		eq(cs[1].W.Drive.Plan().title, "Summon Dan")
		press(cs[1])
		x:advance(gap)
		press(cs[2])
		x:advance(3)
		eq(portals(x), 1, "one portal, " .. gap .. " s apart")
		for _, name in ipairs({ DAN, EVE }) do
			for _ = 1, 60 do
				local by
				for l, r in pairs(x.rituals) do if r.target.name == name then by = l end end
				if by then for _, c in ipairs(cs) do if c.player.name ~= by then x:clickPortal(c) x:advance(0.5) end end end
				if x:player(name).pendingSummon then break end
				if portals(x) == 0 then for _, c in ipairs(cs) do press(c) x:advance(0.4) end end
				x:advance(0.5)
			end
			ok(x:player(name).pendingSummon, name .. " got the summon box, " .. gap .. " s apart")
		end
		T.clean(x)
	end
end)

test("three Warlocks and two clickers: the second portal still opens at once", function()
	local w, cs = setup(2)
	press(cs[1])
	w:advance(0.1)
	press(cs[2])
	w:advance(3)
	press(cs[2])
	w:advance(1)
	eq(portals(w), 2, "two portals, one for each rider")
	T.clean(w)
end)
