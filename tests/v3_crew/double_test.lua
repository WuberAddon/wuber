-- Version 3, the crew page, the setup and "Ask for clickers": a double click never does a second thing. Not to the next player, who
-- moves under the mouse as a row goes; not a step on; and not out of a crew. Every click is two clicks at one place of the screen, as a
-- hand makes them. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)
local GAPS = { 0.05, 0.15, 0.3, 0.45 }

local function open(o)
	local w, a, W, DR = C.driver(o)
	W.db.coach, W.db.sizeAsked = true, true
	T.openDrive(a)
	if o.before then o.before(W, DR) end
	W.Driver.ShowScreen(o.page, o.arg)
	w:advance(1.5)
	return w, a, W, DR, W.Driver.ui.subs[o.page]
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
local function mid(f) local r = H.rect(f) return r.l + r.w / 2, r.b + r.h / 2 end
-- a double click on a button: the second one goes to whatever lies there by then (nothing there: that is fine too)
local function double(w, a, f, gap)
	if not H.visible(f) or a:scrollIntoView(f) then w:advance(0.6) end
	local x, y = mid(f)
	a:clickAt(x, y) w:advance(gap)
	pcall(a.clickAt, a, x, y) w:advance(1)
	return x, y
end
local function crew(DR) local n = {} for _, m in ipairs(DR.Crew()) do if not m.me then n[#n + 1] = m.name end end return T.list(n, ", ") end
local function asked(DR)
	local sent, orig = {}, DR.OfferCrew
	DR.OfferCrew = function(n, ...) sent[#sent + 1] = n return orig(n, ...) end
	return sent
end
local THREE = { "Bea Jones", "Cal Brown", "Dan Pike" }
local function helpers() local l = {} for i, n in ipairs(THREE) do l[i] = { n, "helper", true } end return l end

test("v3 crew double click: Remove takes one out, however fast; the next one goes when it is meant", function()
	for _, gap in ipairs(GAPS) do
		local w, a, _, DR, v = open({ page = "crew", crew = helpers(), group = THREE })
		local x, y = double(w, a, v.members.list[1].btn, gap)
		eq(crew(DR), "Cal Brown, Dan Pike", "one is out at " .. gap)
		a:clickAt(x, y) w:advance(0.5)
		eq(crew(DR), "Dan Pike", "a click on what can be read takes the next")
		done(w)
	end
end)

test("v3 crew double click: Remove on the last one presses nothing that moves up under the mouse", function()
	local w, a, W, DR, v = open({ page = "crew", crew = { { "Bea Jones", "helper", true } }, group = { "Bea Jones" } })
	local sent = asked(DR)
	double(w, a, v.members.list[1].btn, 0.15)
	eq(crew(DR), "") eq(#sent, 0, "nobody is asked")
	done(w)
end)

test("v3 crew double click: Leave this crew asks, and a double click is no answer", function()
	for _, gap in ipairs({ 0.05, 0.15, 0.3 }) do
		local w, a, W, DR, v = open({ page = "crew", captain = "Bea Jones", group = { "Bea Jones" } })
		local x, y = double(w, a, v.leave, gap)
		eq(DR.CaptainKey(), "bea jones", "still in the crew at " .. gap)
		eq(v.leave.label:GetText(), "Click again to leave", "the question stands")
		a:clickAt(x, y) w:advance(1)
		eq(DR.IsCaptain(), true, "the answer leaves") eq(W.Driver.CurrentScreen(), "console")
		done(w)
	end
end)

-- names typed on the Crew page: they are not in the group
local function typed(a, names)
	for i, n in ipairs(names) do C.crewMod(a).page.extra[i] = { name = n, key = C.key(n), role = "helper" } end
end

test("v3 crew double click: Add takes one who stands here, on the crew page and in the setup; Add anyway, for a typed name, too", function()
	for _, case in ipairs({ { "crew", "noapp", "Add" }, { "wizard", "no", "Add" }, { "crew", "noapp", "Add anyway", true } }) do
		local page, state, label, away = unpack(case)
		local w, a, W, DR, v = open({ page = page, group = not away and THREE or { "Eve Moss" } })
		if away then typed(a, THREE) end
		for _, n in ipairs(THREE) do DR.offers[C.key(n)] = { name = n, state = state, at = 0 } end
		W.Driver.RefreshNow() w:advance(1)
		local row
		for _, r in ipairs((page == "crew" and v.others or v.people).list) do if r.person.key == "cal brown" then row = r end end
		eq(row.btn.label:GetText(), label)
		double(w, a, row.btn, 0.15)
		eq(crew(DR), "Cal Brown", page .. ", " .. label .. ": one was added")
		done(w)
	end
end)

test("v3 crew double click: Start takes the two who stand there and opens; the second click presses nothing on the console", function()
	for _, gap in ipairs(GAPS) do
		local w, a, W, DR, v = open({ page = "wizard", group = { "Bea Jones", "Cal Brown" } })
		eq(v.main.label:GetText(), "Start")
		double(w, a, v.main, gap)
		eq(crew(DR), "Bea Jones, Cal Brown", "both are in, once") eq(#DR.char().crew, 2)
		eq(DR.IsOpen(), true, "open, and still open at " .. gap) eq(DR.IsPaused(), false, "and not paused")
		eq(W.Driver.CurrentScreen(), "console")
		done(w)
	end
end)

test("v3 crew double click: Invite a friend fills in /invite, and a second click presses nothing else", function()
	for _, gap in ipairs(GAPS) do
		local w, a, W, DR, v = open({ page = "wizard" })
		a.crewRule = true
		w:advance(1)
		double(w, a, v.main, gap)
		eq(a.chatBox, "/invite ", "at " .. gap)
		eq(W.UI.state.tab, "Drive") eq(DR.IsOpen(), false)
		done(w)
	end
end)

test("v3 crew double click: Run the setup again opens the setup and presses nothing in it; Back goes back once", function()
	for _, gap in ipairs({ 0.05, 0.2, 0.4 }) do
		local w, a, W, DR, v = open({ page = "crew", crew = { { "Bea Jones", "helper", true } }, group = { "Bea Jones", "Dan Pike" } })
		v.scroll:ScrollTo(9999, true) w:advance(0.5)
		double(w, a, v.wizard, gap)
		eq(W.Driver.CurrentScreen(), "wizard")
		local z = W.Driver.ui.subs.wizard
		eq(z.step, 1, "the setup can be read, at " .. gap)
		eq(crew(DR), "Bea Jones", "Dan was not taken unread") eq(DR.IsOpen(), false, "nor was Start pressed")
		double(w, a, z.back, gap)
		eq(W.Driver.CurrentScreen(), "console", "back, once") eq(DR.IsOpen(), false)
		done(w)
	end
end)

test("v3 crew double click: Add asks a typed player once", function()
	local w, a, W, DR, v = open({ page = "crew", group = { "Eve Moss" } })
	for _, n in ipairs({ "Bea Jones", "Dan Pike" }) do w:addBot(n, { spot = "Orgrimmar", class = "MAGE" }) end
	typed(a, { "Bea Jones", "Dan Pike" })
	W.Driver.RefreshNow() w:advance(1)
	local function bea() for _, r in ipairs(v.others.list) do if r.person.key == "bea jones" then return r end end end
	local row = bea()
	local sent = asked(DR)
	local x, y = double(w, a, row.btn, 0.15)
	row = bea()
	eq(#sent, 1, "one offer") eq(row.btn.label:GetText(), "Ask again")
	a:clickAt(x, y) w:advance(0.5)
	eq(#sent, 2, "Ask again, read and clicked, asks again") eq(sent[1], sent[2])
	done(w)
end)

test("v3 crew double click: Add takes one player, not the next who comes up under the mouse", function()
	local w, a, _, DR, v = open({ page = "crew", group = { "Bea Jones", "Dan Pike" } })
	local sent = asked(DR)
	local first = v.others.list[1].person.name
	double(w, a, v.others.list[1].btn, 0.15)
	eq(crew(DR), first, "one is in")
	ok(#sent <= 1, "and asked once at most")
	eq(#v.others.list, 1, "the other one still stands there")
	a:clickOn(v.others.list[1].btn) w:advance(0.5)
	eq(crew(DR), "Bea Jones, Dan Pike", "Add, read and clicked, takes the other")
	done(w)
end)

test("v3 crew double click: moving a caster later moves that one, not the one who came up", function()
	local w, a, _, _, v = open({ page = "wizard", arg = 3, crew = { { "Bea Jones", "lock", true }, { "Cal Brown", "lock", true } }, group = { "Bea Jones", "Cal Brown" },
		chr = { summoners = { "bea jones", "cal brown", T.ANITA:lower() } }, before = function(_, DR) DR.SetOpt("chooseCaster", true) end })
	eq(v.order[1], "bea jones", "control")
	double(w, a, v.summoners.order[1].down, 0.15)
	eq(v.order[1], "cal brown", "moved once, not back again") eq(v.order[2], "bea jones")
	done(w)
end)

test("v3 UI.Still: no act for half a second after a row went, moved, came in between or says something else; a switch may turn at once", function()
	local w, a, W = C.driver()
	local did = {}
	local mod = { Acts = { go = function(x) did[#did + 1] = x return true end } }
	local still = W.UI.Still(mod)
	local function click(x) return W.UI.Act(still, "go", x) end
	local function row(id, label, on) return { id = id, offer = { label = label or "Go" }, switch = { on = on } } end
	still:Drawn({ row("a"), row("b") }) w:advance(0.6)
	eq(click(1), true, "it stands")
	still:Drawn({ row("a"), row("b") })
	eq(click(2), true, "drawn again as it was")
	still:Drawn({ row("a", nil, true), row("b") })
	eq(click(3), true, "a switch turned")
	for _, now in ipairs({ { row("b") }, { row("c"), row("b") }, { row("b"), row("c") }, { row("b", "Again"), row("c") } }) do
		still:Drawn(now)
		local yes, why = click(0)
		eq(yes, false) eq(why, "soon")
		w:advance(0.55)
		eq(click(4), true, "and then it does")
	end
	local other = W.UI.Still({ Acts = { go = function() return "other" end } }, still)
	eq(W.UI.Act(other, "go"), "other")
	still:Moved()
	eq(W.UI.Act(other, "go"), false, "two on one page wait together")
	eq(#did, 7)
	eq(rawequal(still.Acts.nothing, nil), true, "an act nobody made is still unknown")
	done(w)
end)
