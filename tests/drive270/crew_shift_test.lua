-- Two Warlocks in one crew, whole shifts with real addon copies (tests/lib/crew_shift.lua): a few seeds in every game the real one
-- could be. The big run is tools/crew-shift.lua. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Shift = dofile(T.H.root .. "/tests/lib/crew_shift.lua")(T.H)

local function kept(o)
	if o.next == nil then o.next = true end
	local s = Shift.run(o)
	eq(Shift.problemText(s), "", Shift.line(s))
	return s
end

local function fact(s, i, name) return (s.facts(i))[name] or 0 end

test("crew shift: two Warlocks, two clickers, six riders: the idle Warlock takes the next rider instead of reading CLICK THE PORTAL", function()
	local s = kept({ seed = 1, game = "both", faults = false })
	ok((s.overlaps or 0) > 0, "two portals were up at once")
	ok(fact(s, 1, "beside") + fact(s, 2, "beside") > 0, "the count says a cast went through beside an open portal")
	eq(fact(s, 1, "refused") + fact(s, 2, "refused"), 0)
	for i = 1, 4 do eq(select(2, s.facts(i)).W.Drive.OnePortal(), false) end
end)

test("crew shift: the game refuses a second portal: two tries, then one at a time in every window, nobody lost", function()
	local s = kept({ seed = 1, game = "refused", faults = false, mayTry = 2 })
	eq(s.refusedCasts, 2)
	eq(fact(s, 1, "refused") + fact(s, 2, "refused"), 2)
	for i = 1, 2 do eq(select(2, s.facts(i)).W.Drive.OnePortal(), true, "window " .. i) end
	eq(#s.served, 6)
end)

test("crew shift: a second portal ends the first: seen, one at a time from then on, the rider is summoned again", function()
	local s = kept({ seed = 2, game = "ends", faults = true })
	ok(s.endedPortals > 0, "it happened")
	ok(fact(s, 1, "ended") + fact(s, 2, "ended") > 0, "the count has it")
	eq(select(2, s.facts(1)).W.Drive.OnePortal(), true)
end)

test("crew shift: messages late and lost, riders who decline, leave, go offline, a raid: every promise holds", function()
	for seed = 3, 4 do kept({ seed = seed, game = "both", soon = seed == 4 }) end
end)

test("crew shift: a /reload in the middle and both Warlocks pressing in the same moment", function()
	kept({ seed = 5, game = "both", reload = true, press = true })
end)

test("crew shift: whoever clicks first, both at once: one gives way, the rider gets one summon", function()
	kept({ seed = 23, game = "both", caster = "-", heard = true })
end)

test("crew shift: two Warlocks and one clicker (three people)", function() kept({ seed = 25, game = "both", clickers = 1 }) end)

test("crew shift: two Warlocks and four clickers", function() kept({ seed = 24, game = "both", clickers = 4, riders = 8 }) end)

test("crew shift: one Warlock with the setting on: the counts answer for a lone Warlock too", function()
	local s = kept({ seed = 24, game = "both", soon = true, locks = 1 })
	ok(fact(s, 1, "sum") >= 6, "summons counted")
	ok(fact(s, 1, "next") > 0, "a cast right after the last portal")
	ok(fact(s, 1, "nextGot") > 0, "and the rider before still got theirs")
	eq(fact(s, 1, "two"), 0)
end)

test("crew shift: one Warlock, an older Wuber without the next rider: no new message, no count", function()
	local s = Shift.run({ seed = 1, game = "both", locks = 1, next = false, faults = false })
	eq(Shift.problemText(s), "", Shift.line(s))
	for _, e in ipairs(s.w.addonLog) do ok(not (e.prefix == "WUBERT" and (e.text:find("^CU~") or e.text:find("~r$"))), e.text) end
	eq(next((s.facts(1))), nil, "nothing is counted")
end)

test("/wuber debug: what the game did with two portals, as counts, no name in it", function()
	local s = Shift.run({ seed = 1, game = "both", next = true, faults = false })
	local _, c = s.facts(1)
	local lines = table.concat(c.W.Drive.PortalFactLines(), "\n")
	ok(lines:find("Cast beside another portal: %d+ went through, 0 refused%."), lines)
	ok(lines:find("Two portals open at once: %d+, both riders got a summon: %d+%. First one ended by the second: 0%."), lines)
	ok(lines:find("Summon box shown before my portal closed: 0 of %d"), lines)
	for _, n in ipairs({ "Rider", "Smith", "Jones", "Brown", "Green" }) do ok(not lines:find(n), n) end
	for k, v in pairs((s.facts(1))) do eq(type(v), "number", tostring(k)) end
	local before = #c.chatLines
	c.W.SlashCommand("debug")
	ok(lines:find("Crew clickers counted here: %d+%. Why click and not the next rider: "), lines)
	eq(#c.chatLines - before, 6, "six lines in chat")
end)
