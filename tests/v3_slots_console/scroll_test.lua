-- tests/v3_slots_console/scroll_test.lua: the warnings about a Scroll of Liminal Passage on the Drive tab. Kick & Block hits the player the
-- screen names, never one who took their place under the mouse; the other answers hit their own warning; nothing is said in chat.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local P = X.P
local CORA, DORA, EDDA = "Cora", "Dora", "Edda"

-- an open driver whose group holds these Mages, each with a warning: { kind, name }, ...
local function scene(...)
	local s = X.console({ open = true })
	local names = {}
	for i, x in ipairs({ ... }) do names[i] = x[2] end
	s:guests(unpack(names))
	for _, x in ipairs({ ... }) do s:warn(x[1], x[2]) end
	s:redraw(1.2)
	s.start = { posts = s:posts(), whispers = #s.w.whispers, lines = #(s.w.groupPosts or {}) }
	return s
end
local function quiet(s)
	eq(s:posts() - s.start.posts, 0, "public lines")
	eq(#s.w.whispers - s.start.whispers, 0, "whispers")
	eq(#(s.w.groupPosts or {}) - s.start.lines, 0, "group lines")
	s:done()
end

test("slots-console: Kick & Block takes the Mage the screen names out of the group and blocks them, and nobody else", function()
	local s = scene({ "casting", CORA })
	local other = "Hal Reed"
	ok(P.sees(s.d, "Cora"), "the warning names them")
	local b = s:need(s:kick(), "Kick & Block")
	eq(s.d:clickOn(b), s.env.WuberScrollKickButton, "the click goes to the invisible button")
	s.w:advance(1)
	eq(s:inGroup(CORA), false, "out of the group")
	ok(s:blockedName(CORA), "and blocked")
	ok(s:inGroup(s.d.clickers[1]) and s:inGroup(s.d.clickers[2]), "the crew is still there")
	ok(not s:blockedName(other), "nobody else blocked")
	eq(s:kick(), nil, "no kick button is left")
	quiet(s)
end)

-- What the click hands to the game is one line: the command and the name as Drive/Plan.lua's own kicks write it, with the space.
-- (The fake game would also take "Cora-Frost", so the line itself is compared. Only the real game can prove which one it takes.)
for _, name in ipairs({ "Cora Frost", CORA }) do
	test("slots-console: Kick & Block on " .. name .. " sends \"/uninvite " .. name .. "\", and they are out and blocked", function()
		local s = scene({ "casting", name })
		eq(s.d:clickOn(s:need(s:kick(), "Kick & Block")), s.env.WuberScrollKickButton, "the click goes to the invisible button")
		s.w:advance(1)
		eq(#s.w.macros, 1, "one click, one macro")
		eq(s.w.macros[1].text, "/uninvite " .. name, "the line")
		eq(s:inGroup(name), false, "out of the group")
		eq(s:blockedName(name), true, "and blocked")
		quiet(s)
	end)
end

test("slots-console: Kick & Block hands the game nothing but a name, and says so when it sends nothing", function()
	for _, name in ipairs({ "Cora;Dora", "Cora/say hi", "[@party1] Cora", "Cora|cff00ff00", "Cora\n/say hi", "Cora  Frost", "Cora 5", "%t" }) do
		local s = scene({ "casting", CORA })
		s:warn("casting", CORA)
		s.DR.scrollAbuse[X.R.key(CORA)].name = name
		s:redraw(1.2)
		s.W.InGroupWith = function() return true end
		local said = s:toasts(function()
			s.d:clickOn(s:need(s:kick(), "Kick & Block for " .. name))
			s.w:advance(1)
		end)
		eq(#s.w.macros, 0, name .. ": nothing is sent")
		eq(s:inGroup(CORA), true, name .. ": nobody is taken out")
		ok(said ~= "", name .. ": the click says something")
		s:done()
	end
end)

test("slots-console: a kick that the game did not carry out is never written down as done, and the driver hears it", function()
	local s = scene({ "casting", CORA })
	s.w.uninvite = function() end
	local said = s:toasts(function()
		s.d:clickOn(s:need(s:kick(), "Kick & Block"))
		s.w:advance(3)
	end)
	eq(s:inGroup(CORA), true, "control: still in the group")
	ok(said:find("Cora is still in the group. Right-click their portrait to remove them.", 1, true), "it says that they are still there: " .. said)
	eq(s:blockedName(CORA), false, "not blocked behind the driver's back")
	ok(not P.sees(s.d, "Auto-kicked"), "the warning does not say that they were kicked")
	ok(s:kick(), "and the button is still there")
	quiet(s)
end)

test("slots-console: the group answers a second late: the Mage is blocked then, not before", function()
	local s = scene({ "casting", CORA })
	local w, uninvite = s.w, s.w.uninvite
	w.uninvite = function(self, ...)
		local a = { ... }
		self:after(1, function() uninvite(self, unpack(a)) end)
	end
	s.d:clickOn(s:need(s:kick(), "Kick & Block"))
	w:advance(0.5)
	eq(s:blockedName(CORA), false, "still in the group: not blocked yet")
	w:advance(1.5)
	eq(s:inGroup(CORA), false, "out")
	eq(s:blockedName(CORA), true, "and blocked")
	quiet(s)
end)

test("slots-console: in a fight Kick & Block kicks nobody and says why", function()
	local s = scene({ "casting", CORA })
	s.w:enterCombat(s.d)
	s.w:advance(1)
	local b = s:kick()
	if b then
		local said = s:toasts(function() s.d:clickOn(b) end)
		ok(said:lower():find("combat", 1, true) or said:lower():find("fight", 1, true), "it says that a fight is on: " .. said)
	else
		ok(P.sees(s.d, "Cora"), "the warning stays")
	end
	eq(s:inGroup(CORA), true, "still in the group")
	eq(s:blockedName(CORA), false, "not blocked")
	eq(s.D.ui.console.kickBar.kick.inactive, true, "in the fight the button is dimmed")
	s.w:leaveCombat(s.d)
	s.w:advance(2)
	eq(s.D.ui.console.kickBar.kick.inactive or false, false, "after the fight it is not")
	s.d:clickOn(s:need(s:kick(), "Kick & Block after the fight"))
	s.w:advance(1)
	eq(s:inGroup(CORA), false, "after the fight the click takes the Mage out")
	eq(s:blockedName(CORA), true, "and blocks them")
end)

test("slots-console: Block, Unblock and Dismiss each answer the warning they stand in", function()
	local s = scene({ "early", CORA }, { "autokick", DORA }, { "hopped", EDDA })
	s.DR.Blacklist(DORA, "test", false, nil, false)
	s:redraw(1)
	-- (the warnings stand from A to Z)
	local function press(b)
		ok(s.d:scrollIntoView(b), "the button can be reached")
		s.w:advance(0.8)
		s.d:clickOn(b)
		s.w:advance(0.8)
	end
	press(s:need(s:buttons("Unblock")[1], "Unblock"))
	eq(s:blockedName(DORA), false, "Unblock: Dora is off the list")
	press(s:need(s:buttons("Block")[1], "Block"))
	eq(s:blockedName(CORA), true, "Block: Cora is on it")
	eq(s:blockedName(EDDA), false, "and Edda is not")
	eq(s:inGroup(CORA), true, "Block takes nobody out of the group")
	ok(P.sees(s.d, "Edda"), "Edda's warning is still there")
	quiet(s)
end)

test("slots-console: Dismiss puts the warning away for good, and says nothing to anybody", function()
	local s = scene({ "hopped", CORA })
	s.d:clickOn(s:need(s:buttons("Dismiss")[1], "Dismiss"))
	s.w:advance(1)
	eq(#s:buttons("Dismiss"), 0, "gone")
	X.R.idle(s.w, 60)
	eq(#s:buttons("Dismiss"), 0, "and it stays gone")
	eq(s:blockedName(CORA), false, "not blocked")
	eq(s:inGroup(CORA), true, "still in the group")
	quiet(s)
end)

test("slots-console: a Mage who only arrived early is never offered for a kick, nor blocked by itself", function()
	local s = scene({ "early", CORA })
	eq(s:kick(), nil, "no kick button")
	eq(s.UI.SlotButtons().kick, nil, "and no invisible one")
	X.R.idle(s.w, 120)
	eq(s:blockedName(CORA), false, "not blocked")
	eq(s:inGroup(CORA), true, "still in the group")
	quiet(s)
end)

test("slots-console: with a page, a sheet or another tab over the warning the invisible kick is gone at once", function()
	local s = scene({ "casting", CORA })
	local kick = s.env.WuberScrollKickButton
	ok(kick and H.visible(kick), "control: it is up")
	local x, y = s:middle(s:kick())
	for _, way in ipairs({ { "the page Crew", function() s.UI.ShowDrive("crew") end, function() s.UI.ShowDrive("console") end },
		{ "the price sheet", function() s.D.ShowSheet("sheet") end, function() for _, sh in pairs(s.D.ui.sheets) do sh.frame:Close() end end },
		{ "the tab Ride", function() s.UI.SelectTab("Ride") end, function() s.UI.SelectTab("Drive") end } }) do
		way[2]()
		ok(not H.visible(kick), way[1] .. ": gone at once")
		s.w:advance(0.4)
		local before = s:state()
		if s.d:frameAt(x, y) == kick then s.d:clickAt(x, y) end
		eq(s:state(), before, way[1] .. ": a click there kicks nobody")
		way[3]()
		s.w:advance(1.5)
		ok(H.visible(kick), way[1] .. " put away: it is back")
	end
	eq(s:inGroup(CORA), true, "still in the group")
	quiet(s)
end)

---------------------------------------------------------------------------
-- One pinned Kick & Block, and pages that move under the mouse
---------------------------------------------------------------------------

test("slots-console: another Mage's warning that takes the place under the mouse is not kicked by the click already on its way", function()
	local s = scene({ "casting", DORA }, { "autokick", EDDA })
	s:guests(CORA, DORA)
	s:redraw(1)
	local x, y = s:middle(s:need(s:kick(), "Kick & Block"))
	s:warn("casting", CORA) -- (from A to Z she comes first)
	s.D.RefreshNow()
	s.w:advance(0.05)
	s.d:clickAt(x, y)
	s.w:advance(1)
	eq(s:inGroup(CORA), true, "Cora, whose name the player had no time to read, is still in the group")
	quiet(s)
end)

test("slots-console: two Mages cast: one Kick & Block stands at the page's foot and names who it takes out, then the next one", function()
	local s = scene({ "casting", CORA }, { "casting", DORA })
	for i, name in ipairs({ CORA, DORA }) do
		local all = s:buttons("Kick & Block")
		eq(#all, 1, "round " .. i .. ": one button")
		eq(s.d:topAt(all[1]), s.env.WuberScrollKickButton, "round " .. i .. ": its invisible button lies on it")
		local bar = H.rect(all[1])
		local beside
		for _, f in ipairs(s.d:findText(name)) do
			local r = H.rect(f)
			if P.plain(f:GetText()) == name and math.abs(r.b - bar.b) < 40 then beside = f end
		end
		ok(beside, "round " .. i .. ": " .. name .. " stands beside it")
		s.d:clickOn(all[1])
		s.w:advance(1.5)
		eq(s:inGroup(name), false, "round " .. i .. ": " .. name .. " is out")
		eq(s:blockedName(name), true, "round " .. i .. ": and blocked")
	end
	eq(s:kick(), nil, "nobody casts any more: no button")
	quiet(s)
end)

test("slots-console: a click already on its way kicks nobody when the button has only just come, and presses nothing when it has just gone", function()
	local s = scene()
	s:guests(CORA)
	s:warn("casting", CORA)
	s.D.RefreshNow()
	s.w:advance(0.1)
	local b = s:need(s:buttons("Kick & Block")[1], "Kick & Block")
	local x, y = s:middle(b)
	s.d:clickAt(x, y)
	s.w:advance(0.4)
	eq(#s.w.macros, 0, "a tenth of a second after it came: nothing is sent")
	eq(s:inGroup(CORA), true, "Cora is still there")
	s.w:advance(0.6)
	eq(s.d:topAt(b), s.env.WuberScrollKickButton, "half a second later it can be pressed")
	-- it goes: whatever comes to lie there takes no click for as long
	s.DR.ScrollDismiss(X.R.key(CORA))
	s.D.RefreshNow()
	eq(#s:buttons("Kick & Block"), 0, "gone")
	s.w:advance(0.1)
	local before = s:state()
	s.d:clickAt(x, y)
	s.w:advance(0.4)
	eq(s:state(), before, "a click on its old place does nothing")
	ok(not s.D.sub and not s.D.SheetOpen(), "and opens nothing")
	quiet(s)
end)

test("slots-console: a driver who does not lead the group: Kick & Block is off and says why, and has no invisible button", function()
	local s = scene({ "casting", CORA })
	s.DR.IsLeader = function() return false end
	s:redraw(1.2)
	eq(s:kick(), nil or s:buttons("Kick & Block")[1], "control: it is drawn")
	eq(s.UI.SlotButtons().kick, nil, "no invisible button")
	local said = s:toasts(function() s.d:clickOn(s:need(s:buttons("Kick & Block")[1], "Kick & Block")) end)
	ok(said:find("not the group's leader", 1, true), "the click says why: " .. said)
	eq(s:inGroup(CORA), true, "still in the group")
	quiet(s)
end)

test("slots-console: a double click on Kick & Block kicks and blocks one Mage, and takes nothing of it back", function()
	local s = scene({ "casting", CORA }, { "casting", DORA })
	s:twice(s:need(s:kick(), "Kick & Block"), 0.3)
	s.w:advance(1)
	eq(s:inGroup(CORA), false, "control: Cora is out")
	eq(s:inGroup(DORA), true, "Dora is still in the group")
	eq(s:blockedName(CORA), true, "Cora is blocked after a double click")
	quiet(s)
end)

for _, c in ipairs({ { "Dismiss", "early" }, { "Block", "early" }, { "Dismiss", "hopped" } }) do
	local label, kind = c[1], c[2]
	test("slots-console: a double click on " .. label .. " (" .. kind .. ") answers one warning, not the next one that moves up", function()
		local s = scene({ kind, CORA }, { kind, DORA })
		s:twice(s:need(s:buttons(label)[1], label), 0.3)
		s.w:advance(1)
		ok(#s:buttons("Dismiss") <= 1, "control: Cora's warning went")
		eq(#s:buttons("Dismiss"), 1, "Dora's warning is still there after a double click")
		eq(s:blockedName(DORA), false, "Dora is not blocked")
		quiet(s)
	end)
end
