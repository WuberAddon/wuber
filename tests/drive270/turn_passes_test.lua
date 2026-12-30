-- One player's crew of three Warlocks, a window each: who may press the big button.
-- The turn does not stay with a main caster the game says is dead, in a fight or logged out, and comes back when that is over;
-- and the list of who summons reaches every window whole, however many request words the driver has.
-- (3.0.0: a main caster and an order are there while "Choose who summons" is on.)
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL, BOB, CAM = "Ana Brightwater", "Bea Brightwater", "Cal Brightwater", "Bob Helper", "Cam Helper"
local LOCKS = { ANA, BEA, CAL }
local DAN = "Dan Miller"
local SPOT, FAR = "Undercity", "Orgrimmar"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- opts: ticked (names, in order), whoever, words (the captain's request words), captain (default Ana), caps (own captains: name = true)
local function setup(opts)
	local w = H.NewWorld({})
	w.helperEvents = false
	local captain = opts.captain or ANA
	local c = {}
	for i, me in ipairs(LOCKS) do
		local crew = {}
		for _, n in ipairs(LOCKS) do if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end end
		for _, n in ipairs({ BOB, CAM }) do crew[#crew + 1] = { name = n, role = "helper", app = false } end
		c[i] = w:addClient(me, { spot = SPOT, class = "WARLOCK", shards = 10,
			saved = { Wuber = { drive = { opts = { chooseCaster = not opts.whoever } }, chars = { [key(me)] = { crew = crew, captain = me == captain and "" or captain, wizard = true } } } } })
		if me == captain then c.cap = c[i] end
	end
	for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	w:addBot(DAN, { spot = FAR, class = "ROGUE" })
	w:group({ ANA, BEA, CAL, BOB, CAM, DAN })
	w:advance(1)
	local d = c.cap.W.Drive
	d.SetOpen(true)
	if opts.words then d.SetOpt("keywords", opts.words) end
	if opts.ticked then d.SetSummoners(opts.ticked) end
	if opts.whoever then d.SetCaster("-") end
	w:advance(3)
	c[1].W.Drive.Do("ADD", DAN)
	w:advance(2)
	return w, c
end

local function title(c) return c.W.Drive.Plan().title end
local function press(w, c)
	local before = w.casts
	c:clickOn(c.env.WuberDriveButton)
	w:advance(1)
	return w.casts - before
end

local HELD = {
	{ "dead", function(w, c) c.player.dead = true end, function(w, c) c.player.dead = false end },
	{ "in a fight", function(w, c) w:enterCombat(c) end, function(w, c) w:leaveCombat(c) end },
	{ "logged out", function(w, c) w:logout(c) end },
}
for _, h in ipairs(HELD) do
	test(("turn: the main caster is %s, so the next Warlock has it at once"):format(h[1]), function()
		local w, c = setup({ ticked = { BEA, ANA, CAL } })
		eq(title(c[1]), "Bea Brightwater's turn: Dan", "before: the first of the list has the turn")
		eq(press(w, c[1]), 0, "and nobody else's key casts")
		h[2](w, c[2])
		w:advance(1)
		eq(title(c[1]), "Summon Dan", "the second of the list may cast")
		eq(title(c[3]), "Ana Brightwater's turn: Dan", "the third window knows whose turn it is")
		if h[3] then
			h[3](w, c[2])
			w:advance(1)
			eq(title(c[1]), "Bea Brightwater's turn: Dan", "it is over: the turn is the main caster's again")
			eq(title(c[2]), "Summon Dan", "in their own window too")
			h[2](w, c[2])
			w:advance(1)
		end
		eq(press(w, c[3]), 0, "the third key does not cast")
		eq(press(w, c[1]), 1, "the second's does, once")
	end)
end

test("turn: nobody can (all in a fight): the turn is not given away for good", function()
	local w, c = setup({ ticked = { BEA, ANA, CAL } })
	for i = 1, 3 do w:enterCombat(c[i]) end
	w:advance(2)
	for i = 1, 3 do eq(press(w, c[i]), 0, "no key casts in a fight") end
	for i = 1, 3 do w:leaveCombat(c[i]) end
	w:advance(1)
	eq(title(c[1]) .. " | " .. title(c[2]) .. " | " .. title(c[3]), "Bea Brightwater's turn: Dan | Summon Dan | Bea Brightwater's turn: Dan", "as before the fight")
end)

-- lag: the game's own word about this player comes that much after its event (seconds)
for _, lag in ipairs({ 0, 0.5 }) do
	test(("turn: my own fight is over%s"):format(lag > 0 and ", and the game says so a moment late: my button offers the summon again within a second" or ": my button offers the summon again by itself, at once"), function()
		local w, c = setup({ ticked = { ANA, BEA, CAL } })
		local b = c[1].env.WuberDriveButton
		local function offers() return b.title:GetText() == "Summon Dan" and (b:GetAttribute("macrotext") or ""):find("/cast", 1, true) ~= nil end
		eq(offers(), true, "before the fight")
		w:enterCombat(c[1])
		w:advance(3)
		eq(offers(), false, "in it: nothing to cast")
		if lag > 0 then
			c[1]:fire("PLAYER_REGEN_ENABLED")
			w:advance(lag)
			c[1].player.combat = false
			w:advance(1.1) -- (the window looks once a second)
		else
			w:leaveCombat(c[1])
		end
		eq(offers(), true, "no click, no other event: the words and the cast are back")
		local before = w.casts
		c[1]:clickOn(b)
		eq(w.casts - before, 1, "and one click casts")
	end)
end

test("turn: many request words never push a Warlock off the list of who summons", function()
	local words = {}
	for i = 1, 20 do words[i] = ("rideword%02dxyz"):format(i) end -- (20 words, 259 letters: more than one message holds)
	local w, c = setup({ ticked = { ANA, BEA, CAL }, whoever = true, words = words })
	for i = 2, 3 do eq(table.concat(c[i].W.Drive.crewSummoners or {}, ","), "", "window " .. i .. ": nobody is chosen, so no list is sent (with the choice on: v300/every_warlock_test)") end
	for i = 1, 3 do eq(title(c[i]), "Summon Dan", "window " .. i .. " may cast") end
	eq(press(w, c[3]), 1, "the third key casts")
	local heard = c[3].W.Drive.opts().keywords
	ok(#heard >= 5 and heard[1] == words[1], "and the first request words came along: " .. #heard)
end)
