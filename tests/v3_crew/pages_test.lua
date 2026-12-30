-- Version 3, the crew page and the setup as a driver uses them: every click is a click on the drawn button. What the pages say in each
-- state is checked in crew_data_test and wizard_data_test, how it looks in tests/gallery/screens/crew*.lua. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)

-- one driver with the page open; o as C.driver's, and page = "crew" or "wizard", arg
local function open(o)
	local w, a, W, DR = C.driver(o)
	W.db.coach, W.db.sizeAsked = true, true
	T.openDrive(a)
	W.Driver.ShowScreen(o.page, o.arg)
	w:advance(1.5)
	return w, a, W, DR, W.Driver.ui.subs[o.page]
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
local function offers(DR) local n = 0 for _ in pairs(DR.offers) do n = n + 1 end return n end

test("v3 crew pages: a click on what nobody has read yet does nothing: no offer goes out, nothing is saved unseen", function()
	local w, a, W, DR, v = open({ page = "wizard", group = { "Bea Jones" } })
	eq(v.main.label:GetText(), "Invite a friend")
	W.Char().wizard = nil
	w:addBot("Cal Brown", { spot = "Orgrimmar", class = "MAGE" })
	w:join(a.player, w:player("Cal Brown"))
	local said
	for _ = 1, 60 do -- (until the button says something else)
		w:advance(0.05)
		said = v.main.label:GetText()
		if said == "Start" then break end
	end
	eq(said, "Start", "somebody came: the same button does something else")
	a:clickOn(v.main) w:advance(0.1)
	eq(#DR.char().crew, 0, "the click meant for the invitation takes nobody") eq(offers(DR), 0) eq(DR.IsOpen(), false) ok(not W.Char().wizard)
	w:advance(1)
	a:clickOn(v.main) w:advance(1)
	eq(#DR.char().crew, 2, "a click on what can be read does") eq(DR.IsOpen(), true)
	eq(W.Char().wizard, true) eq(W.Driver.CurrentScreen(), "console")
	done(w)
end)

test("v3 crew pages: back from the setup and from Who summons? goes to the console; it opens as the setup again", function()
	local w, a, W, DR, v = open({ page = "wizard", crew = { { "Bea Jones", "lock", true } } })
	a:clickOn(v.back) w:advance(1.5) eq(W.Driver.CurrentScreen(), "console")
	DR.SetOpt("chooseCaster", true)
	W.Driver.ShowScreen("wizard", 3) w:advance(1.5)
	eq(v.step, 3)
	a:clickOn(v.back) w:advance(1.5) eq(W.Driver.CurrentScreen(), "console")
	W.Driver.ShowScreen("wizard") w:advance(1.5)
	eq(v.step, 1)
	done(w)
end)

test("v3 crew pages: the portal has a lit dot for each clicker in the group and the words count the same", function()
	local w, _, W, DR, v = open({ page = "crew", crew = { { "Bea Jones", "helper", true }, { "Cal Brown", "helper", true } } })
	local here = 1
	DR.CrewHere = function() return here end
	local says = { "2 clickers to go", "1 clicker to go", "Crew ready" }
	for n = 1, 3 do
		here = n
		W.Driver.RefreshNow() w:advance(1)
		eq(v.state:GetText(), says[n])
		eq(v.hero.portal.t.dots, n - 1, "dots lit")
	end
	done(w)
end)

test("v3 crew pages: a redraw each second moves nothing under the player's hand: the scroll, a half typed name, a slider being dragged", function()
	local w, a, W, DR, v = open({ page = "crew", crew = { { "Bea Jones", "lock", true }, { "Cal Brown", "helper", true }, { "Dan Pike", "helper", true } } })
	W.SetAdvanced(true) w:advance(1)
	v.column:Reveal(v.split) w:advance(1)
	local at = v.scroll.offset
	ok(at > 0, "control: the page is scrolled")
	a:type(v.adder.field.edit, "Eve Mo", false)
	W.Driver.RefreshNow() w:advance(3)
	eq(v.scroll.offset, at, "the scroll stays")
	eq(v.adder.field:Text(), "Eve Mo", "the name stays")
	local s = v.split.slider
	s.pending = true
	DR.opts().cutCaster = 70
	W.Driver.RefreshNow() w:advance(0.1)
	ok(s.value ~= 70, "the hand has the slider")
	s.pending = nil
	W.Driver.RefreshNow() w:advance(1)
	eq(s.value, 70, "let go: it shows what is saved")
	done(w)
end)

test("v3 crew pages: the split rule and the casters' part are saved by the drawn controls", function()
	local w, a, W, DR, v = open({ page = "crew", crew = { { "Bea Jones", "lock", true } } })
	W.SetAdvanced(true) w:advance(1)
	ok(v.split:IsShown() and v.split.slider.holder:IsShown(), "By clicks, with the casters' part")
	v.column:Reveal(v.split) w:advance(1)
	a:clickOn(v.split.seg.buttons[2]) w:advance(1)
	eq(DR.opts().cutRule, "equal")
	ok(not v.split.slider.holder:IsShown(), "Equal has no casters' part")
	W.SetAdvanced(false) w:advance(1)
	ok(not v.split:IsShown() and not v.split.seg:IsVisible(), "the simple view has no split")
	done(w)
end)

test("v3 crew pages: nobody's card keeps a switch or a button of the one drawn there before", function()
	local w, _, W, DR, v = open({ page = "crew" })
	DR.BookShareOn = function() return true end
	C.stubCrew(_, { { name = "Bea Jones", role = "lock" }, { name = "Cal Brown", role = "helper" } })
	W.Driver.RefreshNow() w:advance(1)
	ok(v.members.list[1].btn:IsShown() and v.members.list[1].own:IsShown(), "control: Remove and the switch")
	C.stubCrew(_, {})
	W.Driver.RefreshNow() w:advance(1)
	local row = v.members.list[1]
	eq(row.name:GetText(), "Just you")
	ok(not (row.btn and row.btn:IsShown()) and not (row.own and row.own:IsShown()), "Just you has neither")
	done(w)
end)

test("v3 crew pages: the setup is what the Drive tab shows first: the cog stands in the header and opens Settings; with a way back it steps aside", function()
	for _, class in ipairs({ "WARLOCK", "MAGE" }) do
		local w = T.newWorld()
		local a = w:addClient(T.ANITA, { spot = "Orgrimmar", class = class, saved = { Wuber = { coach = true, sizeAsked = true } } })
		w:advance(8)
		local W, UI = a.W, a.W.UI
		W.SetAdvanced(false)
		local c = W.Char()
		c.wizard, c.welcomed, c.drive, c.crew, c.driveTab = false, false, false, {}, true
		UI.Toggle(true) UI.SelectTab("Drive") w:advance(2)
		local v, cog = W.Driver.ui.subs.wizard, UI.state.gear
		ok(v and H.visible(v.frame), class .. ": the setup is up") eq(v.back:IsShown(), false, class .. ": no way back")
		eq(H.visible(cog), true, class .. ": the cog shows")
		eq(a:clickOn(cog) == cog, true, class .. ": the click lands on it") w:advance(1.5)
		eq(UI.SettingsShown(), true, class .. ": Settings opens") eq(cog:IsShown(), false, class .. ": over Settings it steps aside")
		UI.CloseSettings() w:advance(1.5)
		ok(H.visible(v.frame), class .. ": the setup again") eq(cog:IsShown(), true, class .. ": and the cog")
		done(w)
	end
	local w, _, W, _, v = open({ page = "wizard", crew = { { "Bea Jones", "lock", true } } })
	eq(v.back:IsShown(), true) eq(W.UI.state.gear:IsShown(), false, "with a way back: chevron, title and x")
	done(w)
end)

test("v3 crew pages: the line for the driver's own character has as much air over its switch as under it", function()
	local w, _, _, _, v = open({ page = "crew", crew = { { "Bea Jones", "lock", true }, { "Cal Brown", "helper", true } } })
	local row
	for _, r in ipairs(v.members.list) do if r.own and r.own:IsVisible() then row = r break end end
	ok(row, "control: somebody has the line")
	local line, toggle = H.rect(row.below), H.rect(row.own)
	local over, under = line.b + line.h - toggle.b - toggle.h, toggle.b - line.b
	ok(math.abs(over - under) <= 0.6, ("%.1f over it, %.1f under it"):format(over, under))
	done(w)
end)

test("v3 crew pages: Who summons? - 'Whoever clicks first' is as tall as the people over it", function()
	local w, _, W, DR, v = open({ page = "crew", crew = { { "Bea Jones", "lock", true } } })
	DR.SetOpt("chooseCaster", true)
	W.Driver.ShowScreen("wizard", 3) w:advance(1.5)
	v = W.Driver.ui.subs.wizard
	ok(v.any and v.any:IsVisible(), "control: it is there")
	local person = H.rect(v.summoners.list[1])
	ok(math.abs(H.rect(v.any).h - person.h) <= 1, ("%.1f beside %.1f"):format(H.rect(v.any).h, person.h))
	v.any.air, v.any.layout = 11, v.any.layout + 1 -- (its first look)
	eq(v.any:Fit(v.any:GetWidth()), math.floor(person.h + 0.5), "in one go")
	done(w)
end)
