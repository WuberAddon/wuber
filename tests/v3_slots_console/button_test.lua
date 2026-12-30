-- tests/v3_slots_console/button_test.lua: the big button on the Drive tab. It has one place, right where the page leaves room for it, and that
-- place never moves in a fight; the cast goes to the rider its words name; each of two Warlocks at two places summons their own riders.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local P, R = X.P, X.R
local DAN, EVE = "Dan Miller", "Eve Moss"

local function box(f)
	local r = H.rect(f)
	return ("%.1f %.1f %.1f %.1f"):format(r.l, r.b, r.w, r.h)
end
local function ritual(s, who)
	local r = s.w.rituals and s.w.rituals[who or s.d.player.name]
	return r and r.target and r.target.name or nil
end
-- the words on the big button
local function title(s) return P.plain(s:big().title:GetText() or "") end

---------------------------------------------------------------------------
-- Its place
---------------------------------------------------------------------------

local RIDER = X.scene.rider
local STATES = {
	{ "open", {} },
	{ "closed", { closed = true } },
	{ "paused", { paused = true } },
	{ "the longest fare", { price = 125000, dest = "Light's Hope Chapel", today = { 16, 1234500 } } },
	{ "Skip on the line", { next = RIDER(DAN, "joined"), plan = { title = "Summon %s", who = { "Dan" }, sub = "", color = "go" } } },
	{ "last ride", { last = 3, price = 15000 } },
	{ "WUBER HOUR", { hour = true, price = 6700, today = { 3, 15000 } } },
	{ "15 minutes after a raid", { left = 13 } },
	{ "two places", { places = 2, price = 15000 } },
	{ "a scroll warning", { warn = { X.scene.warning("casting", "Cora Frost") } } },
}

for _, view in ipairs({ { "narrow" }, { "wide", wide = true }, { "German", locale = "deDE" }, { "Russian", locale = "ruRU" } }) do
	test("slots-console: the big button lies on its place all over and takes the click there, in every state, " .. view[1], function()
		local s = X.drawn({}, { wide = view.wide, locale = view.locale })
		for _, st in ipairs(STATES) do
			s:draw(st[2])
			s:docked(st[1])
		end
		s:done()
	end)
end

test("slots-console: in a fight the page says other words and the big button's place does not move by a hair", function()
	for _, wide in ipairs({ false, true }) do
		local s = X.drawn({}, { wide = wide })
		s:docked("before the fight")
		local was, button = box(s:slot()), box(s:big())
		X.scene.fight(s.g)
		s:redraw(0.6)
		eq(box(s:slot()), was, "the fight begins: its place")
		for _, st in ipairs(STATES) do
			s:draw(st[2])
			eq(s:slot() and box(s:slot()), was, st[1] .. ": its place")
			eq(box(s:big()), button, st[1] .. ": the button")
		end
		s.w:leaveCombat(s.d)
		s.w:advance(1.5)
		s:docked("after the fight")
		s:done()
	end
end)

test("slots-console: the window dragged in a fight: the button's empty place says that it is paused", function()
	local s = X.drawn({ next = RIDER(DAN, "joined"), plan = { title = "Summon %s", who = { "Dan" }, sub = "", color = "go" } })
	X.scene.fight(s.g)
	local win = s.UI.state.win
	local l, t = win:GetLeft(), win:GetTop()
	win:ClearAllPoints()
	win:SetPoint("TOPLEFT", s.env.UIParent, "BOTTOMLEFT", l - 120, t - 40)
	s.w:advance(1.5)
	ok(not P.sees(s.d, "Summon Dan"), "control: no word promises a summon")
	ok(P.sees(s.d, "Paused during combat"), "the place says why no button is there")
	s:done()
end)

---------------------------------------------------------------------------
-- The cast goes to the rider that is shown
---------------------------------------------------------------------------

test("slots-console: the click on the big button casts on the rider its words name, one after the other", function()
	local s = X.console({ open = true })
	s:riders(DAN, EVE)
	T.openDrive(s.d)
	s.UI.ShowDrive("console")
	s.w:advance(1)
	for i = 1, 2 do
		R.wait(s.w, 40, "a summon is due", function() return title(s):find("^Summon ") and not title(s):find("sent") end)
		local who = title(s):match("^Summon (%S+)")
		ok(who == "Dan" or who == "Eve", "it names one of the two: " .. title(s))
		s:docked("summon " .. i)
		s.d:clickOn(s:slot())
		s.w:advance(0.2)
		local target = ritual(s)
		ok(target and target:find("^" .. who), "round " .. i .. ": the words said " .. who .. ", the cast is on " .. tostring(target))
		s.w:advance(1.5)
		R.portal(s.w, s.d.clickers[1], s.d.clickers[2])
		R.takeSummon(s.w, s.w:clientOf(target))
		R.pay(s.w, s.d, s.w:clientOf(target), 10000, true) -- (by hand: the button summons the next one first)
	end
	s:done()
end)

-- the rider on the button leaves the group; the click comes `wait` seconds later -> s, who left, the words at the click, who is cast on
local function lastMoment(wait)
	local s = X.console({ open = true })
	s:riders(DAN, EVE)
	T.openDrive(s.d)
	s.UI.ShowDrive("console")
	s.w:advance(1)
	local first
	R.wait(s.w, 40, "a summon is due", function() first = title(s):match("^Summon (%S+)$") return first end)
	local gone = first == "Dan" and DAN or EVE
	s.w:leave(gone)
	if wait > 0 then s.w:advance(wait) end
	local words = title(s)
	s.d:clickOn(s:slot())
	s.w:advance(0.2)
	return s, gone, words, ritual(s)
end

test("slots-console: the rider on the button leaves the group in the last moment: nobody who is gone is cast on", function()
	for _, wait in ipairs({ 0, 0.05, 1.2 }) do
		local s, gone, words, target = lastMoment(wait)
		ok(target ~= gone, wait .. " s later: no cast on somebody who is gone")
		if wait > 1 then ok(target and words:find("Summon " .. target:match("^%S+"), 1, true), "a second later the words name who is cast on: " .. words .. ", " .. tostring(target)) end
		s:done()
	end
end)

test("slots-console: the rider on the button leaves the group in the last moment: the click never casts on another one than the words named", function()
	local s, _, words, target = lastMoment(0)
	ok(target == nil or words:find("Summon " .. target:match("^%S+"), 1, true), "the words named one rider and the cast is on another: " .. words .. ", " .. tostring(target))
	s:done()
end)

test("slots-console: two Warlocks at two places: each button names and summons a rider of its own place", function()
	local w = T.newWorld()
	local CAP, BEA = R.DRIVER, R.SECOND
	local UC1, UC2, OG1, OG2 = "Cam Helper", "Dee Helper", "Ola Helper", "Pia Helper"
	local locks, helpers = { CAP, BEA }, { UC1, UC2, OG1, OG2 }
	local where = { [CAP] = "Undercity", [UC1] = "Undercity", [UC2] = "Undercity", [BEA] = "Orgrimmar", [OG1] = "Orgrimmar", [OG2] = "Orgrimmar" }
	local cs, names = {}, {}
	for i, list in ipairs({ locks, helpers }) do
		for _, n in ipairs(list) do
			names[#names + 1] = n
			cs[n] = w:addClient(n, { spot = where[n], class = i == 1 and "WARLOCK" or "MAGE", shards = i == 1 and 20 or 0, saved = R.crewSaved(n, locks, helpers, n == CAP and { caster = "-" } or nil) })
		end
	end
	w:group(names)
	T.settle(w)
	local cap, bea = cs[CAP], cs[BEA]
	ok(cap.W.Drive.SetOpen(true) ~= false, "open")
	w:advance(3)
	eq(#cap.W.Drive.Stations(), 2, "control: two places")
	local up, og = "Dan Miller", "Hal Reed"
	for name, place in pairs({ [up] = "Undercity", [og] = "Orgrimmar" }) do
		w:addBot(name, { spot = "Ratchet", class = "ROGUE" })
		w:botWhisper(name, cap, "summon to " .. place .. " pls")
		w:advance(1)
	end
	w:advance(6)
	for _, name in ipairs({ up, og }) do if not w:player(name).group then w:join(cap.player, w:player(name)) end end
	w:advance(8)
	for c, rider in pairs({ [cap] = up, [bea] = og }) do
		c.W.db.coach, c.W.db.sizeAsked = true, true
		T.openDrive(c)
		c.W.UI.ShowDrive("console")
		w:advance(1.5)
		local short = rider:match("^%S+")
		R.wait(w, 40, c.player.name .. ": a summon is due", function() return (P.plain(c.env.WuberDriveButton.title:GetText() or "")):find("^Summon ") end)
		eq(P.plain(c.env.WuberDriveButton.title:GetText()), "Summon " .. short, c.player.name .. ": the words")
		c:clickOn(c.W.UI.DriveSlot())
		w:advance(0.3)
		local r = w.rituals and w.rituals[c.player.name]
		eq(r and r.target.name, rider, c.player.name .. ": the cast")
	end
	T.clean(w)
end)
