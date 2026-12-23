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
	local w, a, W, DR, v = open({ page = "crew", crew = { { "Bea Jones", "helper", true } }, group = { "Bea Jones" }, before = function(W)
		W.Clickers.Built, W.Clickers.CanAsk = function() return true end, function() return true end
	end })
	local sent, pressed = asked(DR), 0
	W.Clickers.Ask = function() pressed = pressed + 1 return true end
	double(w, a, v.members.list[1].btn, 0.15)
	eq(crew(DR), "") eq(#sent, 0, "nobody is asked") eq(pressed, 0, "nor any clickers")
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

test("v3 crew double click: Add anyway adds one, on the crew page and in the setup", function()
	for _, page in ipairs({ "crew", "wizard" }) do
		local w, a, W, DR, v = open({ page = page, group = THREE })
		if page == "wizard" then a:clickOn(v.choices:Row("friends")) w:advance(0.5) a:clickOn(v.main) w:advance(1) end
		for _, n in ipairs(THREE) do DR.offers[C.key(n)] = { name = n, state = "noapp", at = 0 } end
		W.Driver.RefreshNow() w:advance(1)
		local row = (page == "crew" and v.others or v.people).list[2]
		local name = row.person.name
		eq(row.btn.label:GetText(), "Add anyway")
		double(w, a, row.btn, 0.15)
		eq(crew(DR), name, page .. ": one was added")
		done(w)
	end
end)

test("v3 crew double click: Send offers sends them and stays on the step that says who was asked", function()
	for _, gap in ipairs(GAPS) do
		local w, a, _, DR, v = open({ page = "wizard", group = { "Bea Jones", "Cal Brown" } })
		a:clickOn(v.choices:Row("friends")) w:advance(0.5) a:clickOn(v.main) w:advance(1)
		local sent = asked(DR)
		double(w, a, v.main, gap)
		eq(#sent, 2, "each was asked once") eq(v.step, 2, "still there at " .. gap)
		eq(v.main.label:GetText(), "Next")
		a:clickOn(v.main) w:advance(1)
		eq(v.step, 3, "a click on what can be read goes on")
		done(w)
	end
end)

test("v3 crew double click: Run the setup again opens its first step and stays there; Back goes one step", function()
	for _, gap in ipairs({ 0.05, 0.2, 0.4 }) do
		local w, a, W, _, v = open({ page = "crew", crew = { { "Bea Jones", "helper", true } }, group = { "Bea Jones", "Dan Pike" } })
		v.scroll:ScrollTo(9999, true) w:advance(0.5)
		double(w, a, v.wizard, gap)
		eq(W.Driver.CurrentScreen(), "wizard")
		local z = W.Driver.ui.subs.wizard
		eq(z.step, 1, "the first step can be read, at " .. gap) eq(z.choice, "friends", "with the pick it had")
		a:clickOn(z.main) w:advance(1) a:clickOn(z.second) w:advance(1)
		eq(z.step, 3)
		double(w, a, z.back, gap)
		eq(z.step, 2, "one step back")
		done(w)
	end
end)

test("v3 crew double click: Add asks a player once", function()
	local w, a, _, DR, v = open({ page = "crew", group = { "Bea Jones", "Dan Pike" } })
	local sent = asked(DR)
	local x, y = double(w, a, v.others.list[1].btn, 0.15)
	eq(#sent, 1, "one offer") eq(v.others.list[1].btn.label:GetText(), "Ask again")
	a:clickAt(x, y) w:advance(0.5)
	eq(#sent, 2, "Ask again, read and clicked, asks again") eq(sent[1], sent[2])
	done(w)
end)

test("v3 crew double click: Add to crew sends one player an offer, on the crew page and on the Clickers tab", function()
	for _, tab in ipairs({ false, true }) do
		local list = { { key = "dan pike", name = "Dan Pike", age = 20 }, { key = "eve moss", name = "Eve Moss", age = 60 } }
		local w, a, W, DR, v = open({ page = "crew", crew = { { "Bea Jones", "helper" } }, group = { "Bea Jones" }, before = function(W)
			local cl = W.Clickers
			cl.Built, cl.CanAsk, cl.Asking = function() return true end, function() return true end, function() return true end
			cl.Offers = function() return list end
			cl.DropOffer = function(k) for i, o in ipairs(list) do if o.key == k then table.remove(list, i) break end end end
		end })
		local sent = asked(DR)
		local card = v.clickersCard
		if tab then
			W.UI.SelectTab("Clickers") w:advance(1)
			card = W.UI.ClickersBoard.Board().need
		end
		local x, y = double(w, a, card.rows[1].btn, 0.15)
		eq(T.list(sent, ", "), "Dan Pike", "one was asked")
		eq(#list, 1, "the other offer waits")
		a:clickAt(x, y) w:advance(0.5)
		eq(T.list(sent, ", "), "Dan Pike, Eve Moss", "and is asked when it is meant")
		done(w)
	end
end)

test("v3 crew double click: on the Clickers tab the last offer goes and Clickers available comes up under the mouse: nobody there is asked", function()
	local list = { { key = "dan pike", name = "Dan Pike", age = 20 } }
	local w, a, W, DR = open({ page = "crew", crew = { { "Bea Jones", "helper" } }, group = { "Bea Jones" }, before = function(W)
		local cl = W.Clickers
		cl.Built, cl.CanAsk, cl.Asking = function() return true end, function() return true end, function() return true end
		cl.Offers = function() return list end
		cl.DropOffer = function() list[1] = nil end
		cl.AvailList = function()
			local out = {}
			for i, n in ipairs({ "Finn Oakley", "Ida Reed", "Hal Birch" }) do out[i] = { key = n:lower(), name = n, place = "Orgrimmar", mapID = 0, age = i, here = true } end
			return out
		end
	end })
	local sent = asked(DR)
	W.UI.SelectTab("Clickers") w:advance(1)
	local b = W.UI.ClickersBoard.Board()
	local x, y = double(w, a, b.need.rows[1].btn, 0.15)
	eq(T.list(sent, ", "), "Dan Pike", "one was asked")
	a:clickAt(x, y) w:advance(0.5)
	eq(#sent, 2, "control: a button of the list below did come up under the mouse")
	a:clickOn(b.avail.rows[3].button) w:advance(0.5)
	eq(sent[3], "Hal Birch", "a click that is meant asks")
	done(w)
end)

test("v3 crew double click: moving a caster later moves that one, not the one who came up", function()
	local w, a, _, _, v = open({ page = "wizard", arg = 3, crew = { { "Bea Jones", "lock", true }, { "Cal Brown", "lock", true } }, group = { "Bea Jones", "Cal Brown" },
		chr = { summoners = { "bea jones", "cal brown", T.ANITA:lower() } } })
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
