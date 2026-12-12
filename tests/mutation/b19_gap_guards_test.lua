-- Mutation guard tests for Drive.LineTest, Drive.Trust, and UI.Notes.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function openDriver(spot)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = spot or "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	local o = DR.opts()
	o.autoInvite, o.watchPublic, o.autoPublic = true, true, true
	o.answerPortals, o.autoReply = true, true
	DR.char().price = 10000 -- 1g
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, a, DR
end

-- guards Wuber/Drive/LineTest.lua:34 (cmp ~=->==: empty reason from Careful falls back to "not clear enough")
test("mutation b19 gap linetest: empty Careful reason falls back to not clear enough", function()
	local w, a, DR = openDriver()
	local orig = DR.Careful
	DR.Careful = function() return "ignore", "" end
	local r = DR.WouldDo("lf summon to uc", "public")
	DR.Careful = orig
	eq(r.action, "ignore", "ignore verdict preserved")
	eq(r.reason, "not clear enough", "empty reason uses fallback phrase")
	T.clean(w)
end)

-- guards Wuber/Drive/LineTest.lua:45 (cmp ~=->==: non-string input is ignored as nothing typed)
test("mutation b19 gap linetest: non-string input is ignored as nothing typed", function()
	local w, a, DR = openDriver()
	local rNil = DR.WouldDo(nil, "public")
	eq(rNil.action, "ignore", "nil text ignored")
	eq(rNil.reason, "nothing typed", "nil text reason")
	local rNum = DR.WouldDo(42, "public")
	eq(rNum.action, "ignore", "number text ignored")
	eq(rNum.reason, "nothing typed", "number text reason")
	T.clean(w)
end)

-- guards Wuber/Drive/LineTest.lua:54 (negate if: game link in public chat is ignored)
test("mutation b19 gap linetest: game link in public chat is ignored", function()
	local w, a, DR = openDriver()
	local r = DR.WouldDo("|Hitem:1234:0|h[Sword]|h lf summon to uc", "public")
	eq(r.action, "ignore", "game link ignored")
	eq(r.reason, "a game link, not a request", "game link reason")
	T.clean(w)
end)

-- guards Wuber/Drive/LineTest.lua:64 (cmp ==->~=: unclear whisper held as lead)
test("mutation b19 gap linetest: unclear whisper is held as a lead", function()
	local w, a, DR = openDriver()
	local r = DR.WouldDo("hey are you around?", "whisper")
	eq(r.action, "lead", "other whisper held as lead")
	eq(r.reason, "not a clear request; waits for your click", "other whisper reason")
	T.clean(w)
end)

-- guards Wuber/Drive/LineTest.lua:65 (negate if: Wuber rider whisper line invites directly)
test("mutation b19 gap linetest: Wuber rider whisper line invites as a Wuber request", function()
	local w, a, DR = openDriver()
	local r = DR.WouldDo("WTB summon to Undercity for 1g", "whisper")
	eq(r.action, "invite", "Wuber whisper line invites")
	eq(r.reason, "a Wuber rider's request", "Wuber whisper reason")
	T.clean(w)
end)

-- guards Wuber/Drive/LineTest.lua:89 (cmp ~=->==: portal request not invited when answerPortals is off; invited when answerPortals is on even with autoReply off)
test("mutation b19 gap linetest: portal request in public chat respects answerPortals and autoReply", function()
	local w, a, DR = openDriver()
	DR.opts().answerPortals = false
	local r1 = DR.WouldDo("lf port uc", "public")
	eq(r1.action, "lead", "portal not invited when answerPortals is off")
	DR.opts().answerPortals = true
	DR.opts().autoReply = false
	local r2 = DR.WouldDo("lf port uc", "public")
	eq(r2.action, "invite", "portal still invited when answerPortals is on and autoReply is off")
	T.clean(w)
end)

-- guards Wuber/Drive/LineTest.lua:92 (cmp ==->~=: whisper for another place held as lead)
test("mutation b19 gap linetest: whisper asking for another place is held as a lead", function()
	local w, a, DR = openDriver("Undercity")
	local r = DR.WouldDo("summon to orgrimmar please", "whisper")
	eq(r.action, "lead", "whisper for another place held as lead")
	eq(r.reason, "asks for another place; waits for your click", "elsewhere whisper reason")
	T.clean(w)
end)

-- guards Wuber/Drive/LineTest.lua:106 (return nil: lead verdict from Careful returns lead result)
test("mutation b19 gap linetest: lead verdict from Careful returns lead action and reason", function()
	local w, a, DR = openDriver()
	local orig = DR.Careful
	DR.Careful = function() return "lead", "ambiguous wording" end
	local r = DR.WouldDo("summon to uc please", "whisper")
	DR.Careful = orig
	ok(type(r) == "table", "result table returned")
	eq(r.action, "lead", "lead action returned")
	eq(r.reason, "ambiguous wording", "lead reason preserved")
	T.clean(w)
end)

-- guards Wuber/Drive/Trust.lua:14 (nil local: Drive.Trust registers module with Net.Notes dependency)
test("mutation b19 gap trust: Drive.Trust registers in W.modules depending on Net.Notes", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(2)
	local m = r.W.modules and r.W.modules["Drive.Trust"]
	ok(m ~= nil, "Drive.Trust is registered")
	eq(m.deps[1], "Net.Notes", "Drive.Trust depends on Net.Notes")
	T.clean(w)
end)

-- guards Wuber/UI/Notes.lua:15 (nil local: UI.Notes registers module with Net.Notes dependency)
test("mutation b19 gap uinotes: UI.Notes registers in W.modules depending on Net.Notes", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(2)
	local m = r.W.modules and r.W.modules["UI.Notes"]
	ok(m ~= nil, "UI.Notes is registered")
	eq(m.deps[1], "Net.Notes", "UI.Notes depends on Net.Notes")
	T.clean(w)
end)
