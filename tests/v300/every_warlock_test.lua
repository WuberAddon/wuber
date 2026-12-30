-- Version 3: every Warlock of a crew summons. Nothing to tick, no main caster, no turns: whoever presses the big button casts on the
-- next rider nobody is summoning yet, and the others' buttons go on to the next rider or say "CLICK THE PORTAL". One key on three
-- windows, pressed at once or one after another, never brings two portals for one rider, nor two portals that wait for each other.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Old = dofile(T.dir .. "/lib/old_ways.lua")

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local LOCKS, HELPERS, RIDERS = { ANA, BEA, CAL }, { "Bob Helper", "Cam Helper", "Dee Helper" }, { "Fay Miller", "Gil Moss", "Hal Reed" }
local SPOT, FAR = "Undercity", "Orgrimmar"
local CLICK = "CLICK THE PORTAL"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)

-- o: lat (s a message, or the sight of another's cast, takes), riders, helpers (how many), next (false: the captain has an older Wuber with "Take the next rider" off),
-- saved (more of each Warlock's saved settings, by name), can (false by name: does not know the spell), shards (by name), old (true by
-- number: that window has Wuber 2.9.12)
local function setup(o)
	local w = H.NewWorld({ latency = o.lat })
	w.helperEvents = false
	if o.lat then
		local plain = w.unitEvent
		function w:unitEvent(...)
			local a = { ... }
			self:after(o.lat, function() plain(self, unpack(a)) end)
		end
	end
	local c, all = {}, {}
	for i, me in ipairs(LOCKS) do
		local crew = {}
		for _, n in ipairs(LOCKS) do if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end end
		for k = 1, o.helpers or 0 do crew[#crew + 1] = { name = HELPERS[k], role = "helper", app = false } end
		local char = { crew = crew, captain = i == 1 and "" or ANA, wizard = true }
		for k, v in pairs(o.saved and o.saved[me] or {}) do char[k] = v end
		c[i] = w:addClient(me, { spot = SPOT, class = "WARLOCK", shards = o.shards and o.shards[me] or 10,
			addonDirs = o.old and o.old[i] and { Wuber = assert(release("v2.9.12")) } or nil,
			knowsRitual = not (o.can and o.can[me] == false), saved = { Wuber = { chars = { [key(me)] = char } } } })
		all[i] = me
	end
	for k = 1, o.helpers or 0 do w:addBot(HELPERS[k], { spot = SPOT, class = "MAGE" }) all[#all + 1] = HELPERS[k] end
	for k = 1, o.riders do w:addBot(RIDERS[k], { spot = FAR, class = "ROGUE" }) all[#all + 1] = RIDERS[k] end
	w:group(all)
	w:advance(1)
	local d = c[1].W.Drive
	d.SetOpen(true)
	if o.next == false then Old.switch(c[1], false) end
	w:advance(3)
	for k = 1, o.riders do d.Do("ADD", RIDERS[k]) w:advance(1.5) end
	w:advance(4)
	return w, c
end

local function plan(c) return c.W.Drive.Plan() end
local function title(c) return plan(c).title end
local function titles(c) return title(c[1]) .. " | " .. title(c[2]) .. " | " .. title(c[3]) end
-- whom this window's key would cast on now, or nil
local function casts(c)
	local p = plan(c)
	return p.macrotext and p.macrotext:find("/cast", 1, true) and p.title or nil
end
local function press(c) return c:clickOn(c.env.WuberDriveButton) end
-- the portals up now: "Ana>Fay Bea>Gil"
local function portals(w)
	local out = {}
	for _, n in ipairs(LOCKS) do
		local r = (w.rituals or {})[n]
		if r then out[#out + 1] = n:match("^%S+") .. ">" .. r.target.name:match("^%S+") end
	end
	return table.concat(out, " ")
end

---------------------------------------------------------------------------
-- Everybody can, and what 2.9 saved rules nothing
---------------------------------------------------------------------------

local OLD = {
	{ "a list with one ticked", { [ANA] = { summoners = { BEA } } } },
	{ "the captain alone ticked", { [ANA] = { summoners = { ANA } } } },
	{ "a main caster", { [ANA] = { summoners = { BEA, ANA }, caster = BEA } } },
	{ "\"Take turns\"", { [ANA] = { summoners = { ANA, BEA, CAL }, opts = { takeTurns = true } } } },
	{ "nothing", {} },
}
for _, o in ipairs(OLD) do
	test("every Warlock: saved by 2.9: " .. o[1] .. ": all three windows can summon, any of them does", function()
		for i = 1, 3 do
			local w, c = setup({ riders = 1, helpers = 2, saved = o[2] })
			eq(titles(c), "Summon Fay | Summon Fay | Summon Fay", "each window offers the rider")
			press(c[i])
			w:advance(1)
			eq(portals(w), LOCKS[i]:match("^%S+") .. ">Fay", "the one who pressed casts")
			for k = 1, 3 do if k ~= i then eq(casts(c[k]), nil, "nobody else's key casts on that rider") end end
			T.clean(w)
		end
	end)
end

---------------------------------------------------------------------------
-- One key on three windows
---------------------------------------------------------------------------

for _, lat in ipairs({ 0.1, 0.3 }) do
	for _, helpers in ipairs({ 0, 2, 3 }) do
		for riders = 1, 3 do
			for _, takeNext in ipairs({ true, false }) do
				test(("every Warlock: one key on three windows, messages take %.1f s, %d riders, %d helpers, next rider %s"):format(lat, riders, helpers, takeNext and "on" or "off"), function()
					for _, gap in ipairs({ 0, 0.1, 0.5, 2 }) do
						local w, c = setup({ lat = lat, riders = riders, helpers = helpers, next = takeNext })
						local trail = {}
						local function note(what) trail[#trail + 1] = ("%.2f %s: %s {%s}"):format(w.time, what, titles(c), portals(w)) end
						local function hint(words) return ("gap %.1f: %s\n        %s"):format(gap, words, table.concat(trail, "\n        ")) end
						note("before")
						for i = 1, 3 do
							press(c[i])
							note("key " .. i)
							if gap > 0 and i < 3 then w:advance(gap) end
						end
						-- the time a message takes, and one redraw: from then on nobody's key casts on a rider who is being summoned
						w:advance(lat + 0.1)
						note("told")
						local taken = {}
						for _, r in pairs(w.rituals or {}) do taken["Summon " .. r.target.name:match("^%S+")] = true end
						for i = 1, 3 do ok(not taken[casts(c[i]) or ""], hint("window " .. i .. " would cast on a rider who is being summoned")) end
						-- the key once more, in every window
						for i = 1, 3 do press(c[i]) end
						w:advance(lat + 0.1)
						note("again")
						local n, per = 0, {}
						for _, r in pairs(w.rituals or {}) do
							n = n + 1
							per[r.target.name] = (per[r.target.name] or 0) + 1
							eq(per[r.target.name], 1, hint("one portal for one rider"))
						end
						ok(n >= 1, hint("a portal is up"))
						-- a portal takes two who are casting none; with fewer the portals would wait for each other for ever
						ok(3 + helpers - n >= 2, hint(n .. " portals and " .. (3 + helpers - n) .. " to click"))
						if not takeNext then eq(n, 1, hint("one at a time")) end
						-- one payee for each rider, the same in every window
						for _, r in pairs(w.rituals or {}) do
							local who = {}
							for i = 1, 3 do
								local x = c[i].W.Drive.customers[key(r.target.name)]
								who[x and x.caster or "nobody"] = true
							end
							local first = next(who)
							eq(next(who, first), nil, hint("every window names the same Warlock for " .. r.target.name))
						end
						T.clean(w)
					end
				end)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Some windows still have Wuber 2.9.12
---------------------------------------------------------------------------

-- An old window reads "nobody chose" as it always did ("-", whoever clicks), so its button offers the rider too; one that follows an old
-- captain names the captain. It knows nothing of giving way: when its key comes in the same moment as another's (closer than a message
-- takes), both cast on the rider, as in 2.9.12 itself, and only the new windows stop. So the same moment is asked here only where every
-- window that has to give way is a new one.
local MIXED = {
	{ "the captain's window is old", { true }, "Summon Fay | Summon Fay | Summon Fay", { 0, 0.1, 0.5, 2 } },
	{ "one crew window is old", { false, true }, "Summon Fay | Summon Fay | Summon Fay", { 0.5, 2 } },
	{ "the captain's and one more are old", { true, true }, "Summon Fay | Ana Smith summons Fay | Summon Fay", { 0, 0.1, 0.5, 2 } },
	{ "both crew windows are old", { false, true, true }, "Summon Fay | Summon Fay | Summon Fay", { 0.5, 2 } },
}
for _, m in ipairs(MIXED) do
	test("every Warlock: a crew with 2.9.12: " .. m[1] .. ": one portal for one rider, enough to click it, and each window knows whose it is", function()
		local dir, why = release("v2.9.12")
		if not dir then print("SKIP every Warlock beside 2.9.12: " .. tostring(why)) return end
		for _, lat in ipairs({ 0.1, 0.3 }) do for _, helpers in ipairs({ 0, 2 }) do for riders = 1, 2 do for _, gap in ipairs(m[4]) do
			local w, c = setup({ lat = lat, riders = riders, helpers = helpers, old = m[2] })
			eq(titles(c), m[3], "what the three windows show before anybody pressed")
			for i = 1, 3 do press(c[i]) if gap > 0 and i < 3 then w:advance(gap) end end
			w:advance(lat + 0.1)
			for i = 1, 3 do press(c[i]) end -- (and once more)
			w:advance(lat + 0.1)
			local tag = ("%.1f s a message, %d helpers, %d riders, keys %.1f s apart: %s {%s}"):format(lat, helpers, riders, gap, titles(c), portals(w))
			local n, per = 0, {}
			for caster, r in pairs(w.rituals or {}) do
				local rider = r.target.name
				n = n + 1
				ok(not per[rider], "one portal for one rider, " .. tag)
				per[rider] = true
				for i = 1, 3 do eq((c[i].W.Drive.customers[key(rider)] or {}).caster, key(caster), "window " .. i .. " names the Warlock, " .. tag) end
			end
			ok(n >= 1, "a portal is up, " .. tag)
			ok(3 + helpers - n >= 2, "enough to click, " .. tag)
			T.clean(w)
		end end end end
	end)
end

test("every Warlock: a crew with 2.9.12: a main caster chosen in the old captain's window rules only the old windows", function()
	local dir, why = release("v2.9.12")
	if not dir then print("SKIP every Warlock beside 2.9.12: " .. tostring(why)) return end
	local w, c = setup({ riders = 1, helpers = 2, old = { true }, saved = { [ANA] = { summoners = { BEA }, caster = BEA } } })
	eq(titles(c), "Bea Jones summons Fay | Summon Fay | Summon Fay", "the old window waits for Bea; the new ones can both summon")
	press(c[3])
	w:advance(1)
	eq(portals(w), "Cal>Fay", "Cal casts")
	press(c[1])
	press(c[2])
	w:advance(1)
	eq(portals(w), "Cal>Fay", "and nobody else on that rider")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Who cannot summon is left out by Wuber itself, and the button says why
---------------------------------------------------------------------------

test("every Warlock: no summoning spell, or no Soul Shards: that button says so, the others go on", function()
	local w, c = setup({ riders = 1, helpers = 2, can = { [BEA] = false }, shards = { [CAL] = 0 } })
	eq(titles(c), "Summon Fay | No summoning spell on this Warlock | No Soul Shards on this Warlock", "each window's own reason")
	eq(plan(c[2]).sub, "click the portal when it opens", "what Bea can do")
	eq(plan(c[3]).sub, "summon Fay from another window", "Cal's rider can be summoned elsewhere")
	for i = 2, 3 do press(c[i]) end
	eq(portals(w), "", "their keys cast nothing")
	press(c[1])
	w:advance(1)
	eq(titles(c), "Summoning Fay | CLICK THE PORTAL | CLICK THE PORTAL", "Ana casts, and they click")
	T.clean(w)
end)

test("every Warlock: nobody has a Soul Shard: the button says where one comes from", function()
	local w, c = setup({ riders = 1, helpers = 2, shards = { [ANA] = 0, [BEA] = 0, [CAL] = 0 } })
	for i = 1, 3 do
		eq(title(c[i]), "You need a Soul Shard", "window " .. i)
		eq(plan(c[i]).sub, "Drain Soul a mob as it dies to make more.", "no other window to go to")
	end
	T.clean(w)
end)

-- Bea and Cal are in the crew with shards in their bags, but nobody can be sent to their windows
for _, how in ipairs({ "not in the group", "in another town", "offline" }) do
	test("every Warlock: my shards are gone and the other Warlocks are " .. how .. ": the button says what I need, not to use their window", function()
		local w, c = setup({ riders = 1, helpers = 3, shards = { [ANA] = 0 } })
		eq(title(c[1]), "No Soul Shards on this Warlock", "control: they are here")
		eq(plan(c[1]).sub, "summon Fay from another window")
		for _, n in ipairs({ BEA, CAL }) do
			if how == "not in the group" then w:leave(n)
			elseif how == "in another town" then w:move(n, FAR)
			else w:closeClient(n == BEA and c[2] or c[3], true) end
		end
		w:advance(40) -- (their windows say where they are now and then)
		ok(c[1].W.Drive.CrewEntry(key(BEA)), "control: still in the crew")
		eq(title(c[1]), "You need a Soul Shard")
		eq(plan(c[1]).sub, "Drain Soul a mob as it dies to make more.")
		T.clean(w)
	end)
end

---------------------------------------------------------------------------
-- A portal that is up comes before every word about the next rider
---------------------------------------------------------------------------

-- the Ready list's line that has these words: its ok (true, false), or nil when there is none
local function ready(c, words)
	for _, line in ipairs(c.W.Drive.Readiness()) do if line.text:find(words, 1, true) then return line.ok, line.text end end
	return nil
end

test("every Warlock: the Ready list names nobody while one of them can summon, and says so when none can; in a raid it names the main caster", function()
	local w, c = setup({ riders = 0, helpers = 2 })
	for i = 1, 3 do
		eq(ready(c[i], "summons first"), nil, "window " .. i) eq(ready(c[i], "Nobody can summon now"), nil, "window " .. i)
	end
	for i = 1, 3 do
		w:player(LOCKS[i]).shards = 0
		c[i]:fire("BAG_UPDATE_DELAYED")
		w:advance(3)
		eq(tostring(ready(c[1], "Nobody can summon now")), i == 3 and "false" or "nil", i .. " without a Soul Shard")
	end
	for i = 1, 3 do w:player(LOCKS[i]).shards = 5 c[i]:fire("BAG_UPDATE_DELAYED") end
	w:advance(3)
	eq(ready(c[1], "Nobody can summon now"), nil, "with shards again")
	c[1].W.Drive.SetMode("raid")
	c[1].W.Drive.SetCaster(BEA)
	w:advance(3)
	eq(ready(c[1], "Bea Jones summons first."), true, "raid summons have one")
	T.clean(w)
end)

test("every Warlock: a window that follows another one's choice says whose it is and has nothing to tick", function()
	local w, c = setup({ riders = 0, helpers = 2 })
	c[1].W.Drive.SetOpt("chooseCaster", true)
	w:advance(3)
	for i, two in ipairs({ c[1], c[2] }) do
		two.W.UI.Toggle(true) w:advance(1)
		two.W.UI.ShowDrive("wizard", 3) w:advance(1)
		local v = two.W.Mod("UI.Driver.Wizard").view
		eq(H.visible(v.frame) and #(v.data.summoners or {}) or 0, i == 1 and 3 or 0, "Warlocks to tick in window " .. i)
	end
	T.clean(w)
end)

test("every Warlock: a portal is up and needs my click: that is what the button says, also when the caster's message is lost", function()
	for _, lost in ipairs({ false, true }) do
		for _, takeNext in ipairs({ true, false }) do
			local w, c = setup({ riders = 3, helpers = 0, next = takeNext })
			if lost then
				-- (the crew's messages from Ana's window go nowhere; the game still shows her cast)
				c[1].W.Drive.Send = function() return true end -- stub: a message the game dropped
			end
			press(c[1])
			w:advance(1)
			for i = 2, 3 do
				eq(title(c[i]), CLICK, "window " .. i .. (lost and ", its message lost" or "") .. ", next rider " .. tostring(takeNext))
				eq(casts(c[i]), nil, "and its key casts nothing")
				press(c[i])
			end
			w:advance(1)
			eq(portals(w), "Ana>Fay", "one portal")
			T.clean(w)
		end
	end
end)

---------------------------------------------------------------------------
-- One Yes each, and all of them know each other
---------------------------------------------------------------------------

test("every Warlock: Cal still follows Bea from an earlier crew: the first hello in the group clears it, one Yes and all three are one crew", function()
	-- Cal was logged out when Bea said Yes to Ana: Bea's list is empty since, Cal's window still names Bea
	local w, c = setup({ riders = 1, helpers = 0, saved = {
		[ANA] = { crew = { { name = BEA, role = "lock", app = true } } },
		[BEA] = { crew = {}, captain = ANA },
		[CAL] = { crew = { { name = BEA, role = "lock", app = true } }, captain = BEA },
	} })
	local a, cal = c[1].W.Drive, c[3].W.Drive
	eq(cal.char().captain, "", "Cal's window no longer follows Bea")
	eq(a.CrewEntry(key(CAL)), nil, "control: Ana does not have Cal yet")
	eq(a.TakeHelper(key(CAL)), true, "Ana adds who stands there")
	w:advance(5)
	ok(cal.pendingOffers[key(ANA)] ~= nil, "Cal has the card")
	cal.AnswerOffer(ANA, true)
	w:advance(3)
	for i = 1, 3 do
		for k = 1, 3 do
			if i ~= k then ok(c[i].W.Drive.CrewEntry(key(LOCKS[k])) ~= nil or c[i].W.Drive.CaptainKey() == key(LOCKS[k]), LOCKS[i] .. " knows " .. LOCKS[k]) end
		end
	end
	eq(titles(c), "Summon Fay | Summon Fay | Summon Fay", "and each of them can summon")
	press(c[1])
	w:advance(1)
	eq(titles(c), "Summoning Fay | CLICK THE PORTAL | CLICK THE PORTAL", "Ana casts: the third window says click too")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- "Choose who summons" (Advanced mode, off by default): the list, its order and its words are back
---------------------------------------------------------------------------

test("every Warlock: with Choose who summons on, the first of the list casts and the others say whose turn it is", function()
	local w, c = setup({ riders = 1, helpers = 2 })
	local a = c[1].W.Drive
	a.SetOpt("chooseCaster", true)
	w:advance(2)
	eq(table.concat(a.Summoners(), ","), key(ANA) .. "," .. key(BEA) .. "," .. key(CAL), "it starts with everybody")
	eq(titles(c), "Summon Fay | Summon Fay | Summon Fay", "whoever clicks, as before")
	a.SetSummoners({ BEA, ANA })
	a.SetCaster(BEA)
	w:advance(2)
	eq(titles(c), "Bea Jones's turn: Fay | Summon Fay | Bea Jones's turn: Fay", "nobody casts yet: a turn, not a summon")
	press(c[1])
	eq(portals(w), "", "Ana's key casts nothing")
	press(c[2])
	w:advance(1)
	eq(portals(w), "Bea>Fay", "Bea casts")
	a.SetOpt("chooseCaster", false)
	w:cancelRitual(BEA)
	w:advance(10)
	eq(casts(c[3]), "Summon Fay", "off again: Cal can too")
	T.clean(w)
end)

test("every Warlock: twenty request words and three names: every window has the names", function()
	local w, c = setup({ riders = 1, helpers = 2 })
	local words = {}
	for i = 1, 20 do words[i] = ("rideword%02dxyz"):format(i) end
	local a = c[1].W.Drive
	a.SetOpt("chooseCaster", true)
	a.SetOpt("keywords", words)
	w:advance(3)
	for i = 2, 3 do eq(#(c[i].W.Drive.crewSummoners or {}), 3, "window " .. i) end
	T.clean(w)
end)
