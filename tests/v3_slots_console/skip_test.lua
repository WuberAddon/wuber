-- tests/v3_slots_console/skip_test.lua: Skip and Gift ride beside the big button. Each is about the rider the page names, one click does one
-- thing to one rider, and it works in a fight. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local P, R = X.P, X.R
local DAN, EVE = "Dan Miller", "Eve Moss"

local function scene(...)
	local s = X.console({ open = true })
	s:riders(...)
	T.openDrive(s.d)
	s.UI.ShowDrive("console")
	s.w:advance(1.5)
	return s
end
-- on the driver's list and not on their way out
local function listed(s, name)
	local c = s:row(name)
	return c ~= nil and c.state ~= "done" and c.state ~= "lead"
end
-- the rider the tooltip names
local function named(s, b)
	s.d:hoverOn(b)
	local tip = {}
	for _, l in ipairs(H.state[s.env.GameTooltip].tipLines or {}) do tip[#tip + 1] = P.plain(l) end
	local text = table.concat(tip, " | ")
	return text:find("Dan", 1, true) and DAN or text:find("Eve", 1, true) and EVE or nil, text
end

-- the names the button shows when there are several riders: each a button of its own
local function names(s)
	local f, out = s.env.WuberNames, {}
	for _, r in ipairs(f and f:IsVisible() and f.rows or {}) do if r:IsVisible() then out[#out + 1] = r end end
	return out
end

test("slots-console: Skip takes the rider its tooltip names off the list, says so, whispers nobody and leaves the other", function()
	local s = scene(DAN, EVE)
	s.d:clickOn(s:need(s:button("Skip"), "Skip"))
	s.w:advance(0.3)
	eq(listed(s, DAN) and listed(s, EVE), true, "two riders: the click skips nobody, it shows their names")
	eq(#names(s), 2, "both names")
	local b = names(s)[2]
	local who, tip = named(s, b)
	ok(who, "the tooltip names the rider: " .. tip)
	ok(P.plain(b.label:GetText()):find(who:match("^%S+"), 1, true), "the one on the button: " .. b.label:GetText())
	local other = who == DAN and EVE or DAN
	local whispers = #s.w.whispers
	local said = s:toasts(function() s.d:clickOn(b) end)
	s.w:advance(0.5)
	eq(listed(s, who), false, who .. " is off the list")
	eq(listed(s, other), true, other .. " is still on it")
	eq(s:blockedName(who), false, "nobody is blocked by a plain click")
	ok(said:find(who:match("^%S+"), 1, true), "the screen says who: " .. said)
	eq(#s.w.whispers - whispers, 0, "nothing is whispered")
	s:done()
end)

test("slots-console: Skip works in a fight, without anything the game blocks", function()
	local s = scene(DAN)
	s.w:enterCombat(s.d)
	s.w:advance(1)
	s.d:clickOn(s:need(s:button("Skip"), "Skip"))
	s.w:advance(1)
	eq(listed(s, DAN), false, "off the list")
	s:done()
end)

test("slots-console: Shift-click on Skip blocks too, and only then does the screen say so", function()
	local s = scene(DAN)
	s.env.IsShiftKeyDown = function() return true end
	local said = s:toasts(function() s.d:clickOn(s:need(s:button("Skip"), "Skip")) end)
	s.w:advance(0.5)
	eq(s:blockedName(DAN), true, "blocked")
	ok(said:find("blocked", 1, true), "and says so: " .. said)
	s:done()
end)

test("slots-console: right after the summon went out the button is Gift ride", function()
	local s = scene(DAN)
	R.cast(s.w, s.d, DAN)
	R.portal(s.w, s.d.clickers[1], s.d.clickers[2])
	s.w:advance(1.5)
	eq(s:button("Skip"), nil, "no Skip any more")
	s:need(s:button("Gift ride"), "Gift ride")
	s:done()
end)

test("slots-console: a rider who has been summoned once can be given the ride: no fare for them, and it is offered once", function()
	local s = scene(DAN)
	R.cast(s.w, s.d, DAN)
	R.portal(s.w, s.d.clickers[1], s.d.clickers[2])
	-- (Dan lets the summon run out: the driver may summon again)
	R.wait(s.w, 240, "Gift ride is offered", function() return s:button("Gift ride") end)
	eq(s:button("Skip"), nil, "no Skip any more")
	s.d:clickOn(s:need(s:button("Gift ride"), "Gift ride"))
	s.w:advance(1.5)
	eq(s:row(DAN).gifted, true, "a gift")
	eq(s:button("Gift ride"), nil, "not offered twice")
	eq(#s:buttons("Skip"), 0, "and no Skip in its place")
	s:done()
end)

test("slots-console: a double click on Skip skips one rider, not the next one too", function()
	local s = scene(DAN, EVE)
	s:twice(s:need(s:button("Skip"), "Skip"), 0.15)
	s.w:advance(0.5)
	eq(listed(s, DAN) and listed(s, EVE), true, "two riders: it shows their names, and skips neither")
	eq(#names(s), 2, "the list stays open")
	s:twice(names(s)[1], 0.15)
	s.w:advance(0.5)
	ok(listed(s, DAN) ~= listed(s, EVE), "a double click on a name: one of the two is still on the list")
	s:done()
end)

test("slots-console: the rider Skip was drawn for leaves the group in the last moment: the click skips nobody else", function()
	local s = scene(DAN, EVE)
	local eve = s:row(EVE)
	eve.state = "paid" -- (Eve waits for nothing yet: the button is about Dan alone)
	s:redraw(1)
	local b = s:need(s:button("Skip"), "Skip")
	local who, tip = named(s, b)
	eq(who, DAN, "control: the tooltip names the rider: " .. tip)
	local other = EVE
	eve.state = "joined"
	s.DR.Do("DROP", who) -- (another window of the crew skipped them)
	s.w:advance(0.1)
	s.d:clickOn(b) -- (a tenth of a second is no time to read the next name)
	s.w:advance(0.5)
	eq(listed(s, other), true, "the other one is still on the list")
	s:done()
end)

test("slots-console: a rider whose name is on the open list leaves the group in the last moment: the click skips nobody else", function()
	local s = scene(DAN, EVE)
	s.d:clickOn(s:need(s:button("Skip"), "Skip"))
	s.w:advance(0.3)
	local b = names(s)[1]
	local who = named(s, b)
	local other = who == DAN and EVE or DAN
	s.DR.Do("DROP", who)
	s.w:advance(0.1)
	local said = s:toasts(function() s.d:clickOn(b) end)
	s.w:advance(0.5)
	eq(listed(s, other), true, "the other one is still on the list")
	ok(said:find("That has just changed. Look again.", 1, true), "and it says so: " .. said)
	s:done()
end)
