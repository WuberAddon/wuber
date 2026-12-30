-- 2.9.6: two Warlocks in one group who are each the captain of their own crew. One window has the "Summon" button: the one of the
-- Warlock who leads, who said so (DR.LeadCasts in Drive.Service). The other window's settings stay its own. When the leader's window
-- can't summon, is closed, offline or somewhere else, or in any doubt, the other one keeps its button: two are better than none.
-- (3.0.0) That holds while both choose who summons (Settings, Advanced: "Choose who summons"), which these cases switch on. Off, as it
-- is by default, both have the button and whoever presses it casts: the last cases (o.everyone).
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 two captains"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, CAL, BOB = "Ana Smith", "Bea Jones", "Cal Brown", "Bob Helper"
local DAN, EVE = "Dan Miller", "Eve Moss"
local SPOT = "Undercity"
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- a copy of the project without the released version (a shallow clone) can not run the cases beside it: said, as the others of its kind do
local function no295(what)
	local dir, why = release("v2.9.5")
	if not dir then print("SKIP 296 two captains, " .. what .. ": " .. tostring(why)) end
	return not dir
end

-- Ana leads the group, Bea is in it, Cal and Bob click (no Wuber). o.a, o.b: "old" is Wuber 2.9.5; o.riders: who is in the group too.
-- o.everyone: "Choose who summons" stays off.
local function two(o)
	o = o or {}
	local w, c = H.NewWorld({}), {}
	w.helperEvents = false
	for _, n in ipairs({ CAL, BOB }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	for _, me in ipairs({ ANA, BEA }) do
		local other = me == ANA and BEA or ANA
		local old = (me == ANA and o.a or me == BEA and o.b) == "old"
		c[me] = w:addClient(me, { spot = SPOT, class = "WARLOCK", shards = 10, addonDirs = old and { Wuber = assert(release("v2.9.5")) } or nil,
			saved = { Wuber = { chars = { [key(me)] = { crew = { { name = other, role = "lock", app = true }, { name = CAL, role = "helper", app = false },
				{ name = BOB, role = "helper", app = false } }, captain = "", wizard = true, price = me == ANA and 50000 or 60000 } } } } })
	end
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = "Orgrimmar", class = "ROGUE" }) end
	w:group({ ANA, BEA, CAL, BOB })
	w:advance(3)
	for _, n in ipairs({ ANA, BEA }) do
		ok(c[n].W.Drive.SetOpen(true), "setup: " .. n .. " opens")
		c[n].W.Drive.SetOpt("takeNextRider", true) -- (2.9.5 has a setting for it; version 3 always does)
		if not o.everyone and c[n].W.Drive.ChoosesCaster then
			c[n].W.Drive.SetOpt("chooseCaster", true)
			c[n].W.Char().summoners = {}
			c[n].W.Drive.SetCaster("") -- (the driver themselves, as in 2.9)
		end
	end
	w:advance(15)
	for _, n in ipairs(o.riders or { DAN }) do
		w:join(w:player(ANA), w:player(n))
		w:advance(3)
	end
	return w, c, c[ANA].W.Drive, c[BEA].W.Drive
end

-- whose window has the button for this rider now
local function has(c, rider)
	local out = {}
	for _, n in ipairs({ ANA, BEA }) do
		if c[n].alive and c[n].W.Drive.Plan().title == "Summon " .. rider:match("^%S+") then out[#out + 1] = n:match("^%S+") end
	end
	return table.concat(out, "+")
end
local function seen(c)
	local out = {}
	for _, n in ipairs({ ANA, BEA }) do if c[n].alive then out[#out + 1] = tostring(c[n].W.Drive.Plan().title) end end
	return " (" .. table.concat(out, " / ") .. ")"
end
local function lead(w, c, from, to)
	c[from].env.C_PartyInfo.PromoteToLeader(to)
	w:advance(0.5)
end

test("296 two captains: the leader's window has the button, the other one names them; its settings stay its own", function()
	local w, c, A, B = two()
	eq(has(c, DAN), "Ana", "one window" .. seen(c))
	eq(B.Plan().title, "Ana Smith's turn: Dan", "Bea's")
	eq(B.Payee(DAN), key(ANA), "and who is paid is the same in both")
	eq(A.Payee(DAN), key(ANA))
	eq(B.char().caster or "", "", "Bea's own choice of a summoner")
	eq(B.char().price, 60000, "her fare")
	ok(B.char().service ~= A.char().service or B.char().service == nil or B.char().service == "", "her service's name")
	T.clean(w)
end)

test("296 two captains: one window on 2.9.5 beside one on 2.9.6: one button, whoever has which", function()
	if no295("one window on 2.9.5 beside one on 2.9.6") then return end
	for _, p in ipairs({ { a = "old" }, { b = "old" } }) do
		local w, c = two(p)
		eq(has(c, DAN), "Ana", (p.a and "Ana" or "Bea") .. " on 2.9.5" .. seen(c))
		T.clean(w)
	end
end)

test("296 two captains: the lead passes to the other one, and back: the button goes with it, and is never nowhere", function()
	local w, c = two()
	for _, step in ipairs({ { ANA, BEA, "Bea" }, { BEA, ANA, "Ana" } }) do
		lead(w, c, step[1], step[2])
		for i = 1, 20 do
			ok(has(c, DAN) ~= "", step[3] .. " leads, +" .. i * 0.5 .. " s: somebody has it" .. seen(c))
			w:advance(0.5)
		end
		eq(has(c, DAN), step[3], step[3] .. " leads" .. seen(c))
	end
	-- a rider who joins after the change has a button too
	lead(w, c, ANA, BEA)
	w:advance(5)
	c[BEA].W.Drive.Remove(c[BEA].W.Drive.customers[key(DAN)], "drop")
	w:leave(DAN)
	w:advance(2)
	w:join(w:player(BEA), w:player(EVE))
	w:advance(3)
	eq(has(c, EVE), "Bea", "the next rider" .. seen(c))
	T.clean(w)
end)

test("296 two captains: the lead passes between 2.9.5 and 2.9.6: somebody always has the button", function()
	if no295("the lead passes between 2.9.5 and 2.9.6") then return end
	for _, p in ipairs({ { a = "old" }, { b = "old" } }) do
		local w, c = two(p)
		local tag = (p.a and "Ana" or "Bea") .. " on 2.9.5, "
		for _, step in ipairs({ { ANA, BEA }, { BEA, ANA } }) do
			lead(w, c, step[1], step[2])
			for i = 1, 24 do
				ok(has(c, DAN) ~= "", tag .. step[2] .. " leads, +" .. i * 0.5 .. " s" .. seen(c))
				w:advance(0.5)
			end
			-- the new leader says the settings again, as when somebody asks for them
			c[step[2]].W.Drive.SyncNow()
			w:advance(3)
			ok(has(c, DAN) ~= "", tag .. step[2] .. " leads and said the settings" .. seen(c))
		end
		T.clean(w)
	end
end)

-- what the leader's window is in when Bea keeps the button for herself
local ALONE = {
	{ "Ana has no Soul Shard", function(w, _, A) w:player(ANA).shards = 0 A.Hello() end },
	{ "Ana closes", function(_, _, A) A.SetOpen(false) end, both = true },
	{ "Ana logs off", function(w, c) w:logout(c[ANA]) end },
	{ "Ana leaves the group", function(w) w:leave(ANA) end },
	{ "Ana stands somewhere else", function(w, _, A) w:placePlayer(w:player(ANA), "Orgrimmar") A.Hello() end, both = true },
	{ "Ana's crew takes turns by shards", function(_, _, A) A.SetOpt("takeTurns", true) end, both = true },
}
test("296 two captains: the leader can't summon, is closed, gone or somewhere else: the other window has the button", function()
	for _, s in ipairs(ALONE) do
		local w, c, A, B = two()
		eq(has(c, DAN), "Ana", s[1] .. ": setup" .. seen(c))
		s[2](w, c, A)
		w:advance(3)
		if c[BEA].W.Drive.Mode() == "sell" and not B.IsOpen() then B.SetOpen(true) w:advance(1) end
		local who = has(c, DAN)
		ok(who == "Bea" or s.both and who == "Ana+Bea", s[1] .. ": " .. who .. seen(c))
		T.clean(w)
	end
end)

test("296 two captains: while the leader casts, the other one goes on with the next rider when two others click", function()
	local w, c, A, B = two({ riders = { DAN, EVE } })
	A.Do("ADD", EVE) -- (she came along with Dan: a rider by the driver's word)
	w:advance(1)
	eq(has(c, DAN), "Ana", "setup: Dan is next" .. seen(c))
	A.Button.Refresh()
	c[ANA]:clickOn(c[ANA].env.WuberDriveButton)
	w:advance(2)
	eq(A.customers[key(DAN)].state, "summoning", "setup: Ana casts")
	eq(A.Plan().title, "Summoning Dan")
	eq(has(c, EVE), "Bea", "Bea takes Eve" .. seen(c))
	eq(B.customers[key(DAN)].caster, key(ANA), "and knows that Dan is Ana's")
	T.clean(w)
end)

test("296 two captains: a rider Bea puts on the list by hand is offered by the leader's window", function()
	for _, riders in ipairs({ { DAN, EVE }, { EVE } }) do
		local w, c, A, B = two({ riders = riders })
		for _, n in ipairs(riders) do A.Do("DROP", n) end
		w:advance(3)
		eq(has(c, EVE), "", "setup: nobody is on the list" .. seen(c))
		B.Do("ADD", EVE)
		w:advance(3)
		eq(has(c, EVE), "Ana", "one window" .. seen(c))
		T.clean(w)
	end
end)

test("296 two captains: Bea chose \"whoever clicks\" herself: her own choice stays", function()
	local w, c, _, B = two()
	B.SetCaster("-")
	w:advance(1)
	ok(has(c, DAN) == "Ana+Bea", "whoever clicks" .. seen(c))
	B.SetCaster("")
	w:advance(1)
	eq(has(c, DAN), "Ana", "and back to the default" .. seen(c))
	T.clean(w)
end)

test("296 two captains: 3.0.0, nobody chooses: both have the button, also beside 2.9.5, whoever leads and when one of them stops", function()
	local pairsOf = { {} }
	if not no295("3.0.0 beside it") then pairsOf = { {}, { a = "old" }, { b = "old" } } end
	for _, p in ipairs(pairsOf) do
		local tag = p.a and "Ana on 2.9.5, " or p.b and "Bea on 2.9.5, " or ""
		p.everyone = true
		local w, c = two(p)
		-- (a 2.9.5 window that does not lead goes by its own rule: it may name the leader)
		local function both() local h = has(c, DAN) return h == "Ana+Bea" or p.a and h == "Bea" or p.b and h == "Ana" end
		ok(both(), tag .. "both" .. seen(c))
		for _, step in ipairs({ { ANA, BEA }, { BEA, ANA } }) do
			lead(w, c, step[1], step[2])
			for i = 1, 20 do ok(has(c, DAN) ~= "", tag .. step[2] .. " leads, +" .. i * 0.5 .. " s: somebody has it" .. seen(c)) w:advance(0.5) end
			ok(both(), tag .. step[2] .. " leads" .. seen(c))
		end
		w:logout(c[ANA])
		w:advance(3)
		eq(has(c, DAN), "Bea", tag .. "Ana logs off" .. seen(c))
		T.clean(w)
	end
end)

test("296 two captains: 3.0.0, nobody chooses: one casts, the other goes on with the next rider, never the same", function()
	local w, c, A, B = two({ riders = { DAN, EVE }, everyone = true })
	A.Do("ADD", EVE)
	w:advance(1)
	eq(has(c, DAN), "Ana+Bea", "setup: Dan is next in both" .. seen(c))
	B.Button.Refresh()
	c[BEA]:clickOn(c[BEA].env.WuberDriveButton)
	w:advance(2)
	eq(B.customers[key(DAN)].state, "summoning", "Bea casts, and she does not lead")
	eq(A.customers[key(DAN)].caster, key(BEA), "Ana's window knows")
	eq(has(c, DAN), "", "nobody is offered Dan any more" .. seen(c))
	eq(has(c, EVE), "Ana", "Ana takes Eve" .. seen(c))
	T.clean(w)
end)
