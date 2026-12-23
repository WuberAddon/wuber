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
local function top(r) return r.b + r.h end
local function choice(v, id) return v.choices:Row(id) end
local function offers(DR) local n = 0 for _ in pairs(DR.offers) do n = n + 1 end return n end

test("v3 crew pages: a double click on Next does not press the next step's button: no offer goes out, nothing is saved unseen", function()
	local w, a, W, DR, v = open({ page = "wizard", group = { "Bea Jones", "Cal Brown" } })
	a:clickOn(choice(v, "friends")) w:advance(0.5)
	a:clickOn(v.main)
	eq(v.step, 2, "the first click goes on")
	a:clickOn(v.main) w:advance(0.2) a:clickOn(v.main)
	eq(offers(DR), 0, "the second and third send no offer to anybody")
	eq(v.sent, nil)
	w:advance(1)
	a:clickOn(v.main) w:advance(1)
	eq(offers(DR), 2, "a click on what can be read does")
	W.Char().wizard = nil
	a:clickOn(v.main) a:clickOn(v.main) w:advance(0.3)
	eq(v.step, 3) ok(not W.Char().wizard, "Done is not pressed by the click that opened its step")
	w:advance(1)
	a:clickOn(v.main) w:advance(1)
	eq(W.Char().wizard, true) eq(W.Driver.CurrentScreen(), "console")
	done(w)
end)

test("v3 crew pages: Ask my guild stands in the pinned foot of Just me alone, and never where the button of the step before was", function()
	local w, a, W, _, v = open({ page = "wizard" })
	a.env.IsInGuild = function() return true end
	a:clickOn(choice(v, "friends")) w:advance(0.5)
	ok(not v.askGuild:IsShown(), "not on step 1")
	local was = H.rect(v.main)
	a:clickOn(v.main) w:advance(1)
	ok(not v.askGuild:IsShown(), "not for friends")
	a:clickOn(v.back) w:advance(1)
	eq(v.step, 1)
	a:clickOn(choice(v, "solo")) w:advance(0.5)
	a:clickOn(v.main) w:advance(1)
	ok(v.askGuild:IsShown(), "Just me, in a guild: it shows")
	local guild, main = H.rect(v.askGuild), H.rect(v.main)
	ok(guild.b >= top(was) - 0.5, "it stands above where Next was")
	ok(math.abs(main.b - was.b) < 0.5 and math.abs(main.h - was.h) < 0.5, "and Next stays where it was")
	eq(v.askGuild:GetParent(), v.main:GetParent(), "both in the foot, which does not scroll")
	a:clickOn(v.main) w:advance(1)
	eq(v.step, 3) ok(not v.askGuild:IsShown(), "gone on step 3")
	W.Driver.ShowScreen("console") w:advance(1.5)
	ok(not H.visible(v.askGuild), "and with the page")
	done(w)
end)

test("v3 crew pages: back goes step by step and then to the console; the setup opens at its first step again", function()
	local w, a, W, _, v = open({ page = "wizard" })
	a:clickOn(choice(v, "friends")) w:advance(0.5)
	a:clickOn(v.main) w:advance(1)
	a:clickOn(v.second) w:advance(1)
	eq(v.step, 3, "Skip for now goes on")
	a:clickOn(v.back) w:advance(1) eq(v.step, 2)
	a:clickOn(v.back) w:advance(1) eq(v.step, 1)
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
