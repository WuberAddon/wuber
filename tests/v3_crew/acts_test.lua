-- Version 3, what a click on the crew page and in the setup wizard does (Mod.Acts), clicked with the argument the data gave it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)

local function data(Mod) return Mod.Data({ page = Mod.page }) end
local function last(seen) return seen[#seen] end

-- two real windows: Ana (captain) and Bea, a Warlock in her crew
local function pair()
	local w = T.newWorld()
	local a = w:addClient(T.ANA, { spot = "Orgrimmar", class = "WARLOCK" })
	local b = w:addClient(T.BEA, { spot = "Orgrimmar", class = "WARLOCK" })
	w:group({ T.ANA, T.BEA })
	T.settle(w)
	return w, a, b
end

test("v3 crew acts: Add sends the offer; her Yes makes her a member; Remove takes her out on both windows", function()
	local w, a, b = pair()
	local Mod, seen = C.crewMod(a), C.toasts(a)
	eq(C.click(Mod, data(Mod).others[1].offer), true)
	eq(last(seen), "Crew offer sent to Bea Jones")
	w:advance(3)
	eq(data(Mod).others[1].sub, "Waiting for Bea Jones to tap Yes")
	b.W.Drive.AnswerOffer(T.ANA, true)
	w:advance(5)
	local d = data(Mod)
	eq(#d.others, 0) eq(d.members[1].title, T.BEA)
	local remove = C.copy(d.members[1].offer)
	eq(C.click(Mod, remove), true)
	eq(last(seen), "Bea Jones is out of your crew")
	w:advance(3)
	eq(b.W.Drive.char().captain, "", "Bea's window was told")
	local n, sent = #seen, #w.addonLog
	local yes, why = C.click(Mod, remove)
	eq(yes, false) eq(why, "changed") eq(#seen, n, "the same button a second time says and sends nothing") eq(#w.addonLog, sent)
	T.clean(w)
end)

test("v3 crew acts: Add anyway only while there is no answer; a Yes that came in since stays a real member", function()
	local w, a, b = pair()
	local Mod, DR = C.crewMod(a), a.W.Drive
	DR.offers["bea jones"] = { name = T.BEA, at = 0, state = "noapp" }
	local btn = C.copy(data(Mod).others[1].offer)
	eq(btn.act, "addAnyway") eq(btn.arg.role, "lock")
	DR.SetCrewMember(T.BEA, "lock", true)
	local yes, why = C.click(Mod, btn)
	eq(yes, false) eq(why, "changed")
	eq(DR.CrewEntry("bea jones").app, true, "still a member with Wuber")
	DR.DropCrewMember("bea jones")
	DR.offers["bea jones"] = { name = T.BEA, at = 0, state = "noapp" }
	local seen = C.toasts(a)
	eq(C.click(Mod, btn), true)
	eq(last(seen), "Bea Jones added as a helper (without Wuber)")
	eq(DR.CrewEntry("bea jones").app, false) eq(DR.CrewEntry("bea jones").role, "lock")
	T.clean(w)
end)

test("v3 crew acts: Add anyway into a full crew says so", function()
	local crew = {}
	for _, n in ipairs({ "Ben", "Cal", "Dan", "Eve", "Fay", "Gus", "Hal", "Ida" }) do crew[#crew + 1] = { n .. " Oak" } end
	local w, a, W, DR = C.driver({ crew = crew, group = { "Moe Hill" } })
	local Mod, seen = C.crewMod(a), C.toasts(a)
	DR.offers["moe hill"] = { name = "Moe Hill", at = 0, state = "noapp" }
	local yes, why = C.click(Mod, data(Mod).others[1].offer)
	eq(yes, false) eq(why, "full") eq(last(seen), "Crew is full (8 players)")
	T.clean(w)
end)

test("v3 crew acts: a typed name: empty and no name are refused in words, a good one is offered and listed once", function()
	local w, a = C.driver()
	for _, Mod in ipairs({ C.crewMod(a), C.wizardMod(a) }) do
		Mod.Acts.open()
		local seen = C.toasts(a)
		local yes, why = Mod.Acts.add("  ")
		eq(yes, false) eq(why, "empty") eq(last(seen), "Type a name first")
		yes, why = Mod.Acts.add("Cal  Brown")
		eq(yes, false) eq(why, "badname") ok(last(seen):find("^That isn't a player's name"))
		eq(#Mod.page.extra, 0, "a refused name is not listed")
		eq(Mod.Acts.add(" Cal Brown "), true) eq(Mod.Acts.add("Cal Brown"), true)
		eq(#Mod.page.extra, 1) eq(Mod.page.extra[1].name, "Cal Brown")
		w:advance(2)
	end
	eq(C.find(data(C.crewMod(a)).others, "cal brown").title, "Cal Brown")
	eq(C.wizardMod(a).page.sent, true, "the wizard counts it as an offer sent")
	C.crewMod(a).Acts.open()
	eq(#C.crewMod(a).page.extra, 1, "still listed when the page opens again")
	T.clean(w)
end)

test("v3 crew acts: a member can't add; Leave tells the captain; a captain's crew is never broken up by it", function()
	local w, a, b = pair()
	a.W.Drive.OfferCrew(T.BEA) w:advance(3)
	b.W.Drive.AnswerOffer(T.ANA, true) w:advance(5)
	local Mod, seen = C.crewMod(b), C.toasts(b)
	local yes, why = Mod.Acts.add("Cal Brown")
	eq(yes, false) eq(why, "member") eq(last(seen), "Only your crew's captain can add people")
	local leave = C.copy(data(Mod).leave)
	yes, why = C.click(C.crewMod(a), leave)
	eq(yes, false) eq(why, "changed") eq(#a.W.Drive.char().crew, 1, "Ana's crew stands")
	C.click(Mod, leave)
	eq(last(seen), "You left the crew") eq(b.W.Drive.char().captain, "")
	w:advance(3)
	eq(#a.W.Drive.char().crew, 0, "Ana's window let her go")
	T.clean(w)
end)

test("v3 crew acts: Leave is for the crew it was drawn for: in another captain's crew by then, she stays there", function()
	local w, a, b = pair()
	local c = w:addClient(T.CAL, { spot = "Orgrimmar", class = "WARLOCK" })
	w:group({ T.ANA, T.BEA, T.CAL })
	T.settle(w)
	local function joins(captain, name)
		captain.W.Drive.OfferCrew(T.BEA) w:advance(3)
		b.W.Drive.AnswerOffer(name, true) w:advance(5)
	end
	joins(a, T.ANA)
	local Mod = C.crewMod(b)
	local leave = C.copy(data(Mod).leave)
	joins(c, T.CAL)
	eq(b.W.Drive.char().captain, T.CAL)
	local n = #w.addonLog
	local yes, why = C.click(Mod, leave)
	eq(yes, false) eq(why, "changed") eq(b.W.Drive.char().captain, T.CAL, "still in Cal's crew") eq(#w.addonLog, n, "nothing sent")
	ok(data(Mod).leave.arg ~= leave.arg, "another crew is another button: a first click does not count for it")
	C.click(Mod, data(Mod).leave)
	eq(b.W.Drive.char().captain, "")
	T.clean(w)
end)

test("v3 crew acts: a Remove drawn while I was captain does nothing once I am in somebody's crew", function()
	local w, a, W, DR = C.driver({ crew = { { T.BEA, "lock" }, { T.CAL } }, group = { T.BEA, T.CAL } })
	local Mod, seen = C.crewMod(a), C.toasts(a)
	local remove = C.copy(C.find(data(Mod).members, "cal brown").offer)
	W.Char().captain = T.BEA
	local yes, why = C.click(Mod, remove)
	eq(yes, false) eq(why, "changed") eq(#seen, 0) ok(DR.CrewEntry("cal brown"), "Cal still stands in Bea's crew")
	T.clean(w)
end)

test("v3 crew acts: a station's switch, my window, and the split are saved and said", function()
	local w, a, W, DR = C.driver({ crew = { { T.BEA, "lock" } }, group = { T.BEA } })
	W.SetAdvanced(true)
	local Mod, seen = C.crewMod(a), C.toasts(a)
	local list = { { place = "Orgrimmar", open = true, summoners = {}, helpers = {} }, { place = "Undercity", open = false, off = true, summoners = {}, helpers = {} } }
	DR.Stations = function() return list end
	local st = data(Mod).stations.list
	eq(C.click(Mod, st[1].switch), true) eq(last(seen), "No more riders for Orgrimmar") eq(DR.char().stations.Orgrimmar, false)
	eq(C.click(Mod, st[2].switch), true) eq(last(seen), "Summoning at Undercity again") eq(DR.char().stations.Undercity, nil)
	local own = C.copy(data(Mod).members[1].own)
	eq(C.click(Mod, own), true) eq(DR.BookOwn("bea jones"), true) eq(last(seen), "Notes go to Bea Jones once it marks this window too")
	eq(C.click(Mod, own), false, "the same switch again changes nothing")
	eq(C.click(Mod, data(Mod).members[1].own), true) eq(DR.BookOwn("bea jones"), false) eq(last(seen), "Notes no longer go to Bea Jones")
	eq(Mod.Acts.splitRule("equal"), true) eq(DR.opts().cutRule, "equal")
	eq(Mod.Acts.casterPart(65), true) eq(DR.opts().cutCaster, 65)
	-- a member may not switch the captain's stations
	W.Char().captain = T.BEA
	local yes, why = Mod.Acts.station({ place = "Orgrimmar", on = true })
	eq(yes, false) eq(why, "changed")
	T.clean(w)
end)

test("v3 crew acts: the ways to the other pages", function()
	local w, a, W = C.driver()
	local went = {}
	W.Driver.ShowScreen = function(name) went[#went + 1] = name return true end
	W.UI.SelectTab = function(name) went[#went + 1] = name end
	W.UI.OpenSettings = function(name) went[#went + 1] = name end
	local Crew, Wiz = C.crewMod(a), C.wizardMod(a)
	C.click(Crew, data(Crew).setup) C.click(Crew, data(Crew).back)
	Wiz.Acts.open() w:advance(1) C.click(Wiz, data(Wiz).back)
	Wiz.page.step, Wiz.page.choice = 2, "solo"
	C.click(Wiz, data(Wiz).findClickers)
	Wiz.Acts.open(3) C.click(Wiz, data(Wiz).alert)
	eq(T.list(went, ","), "wizard,console,console,Clickers,bell")
	T.clean(w)
end)

test("v3 wizard acts: through the three steps with a friend: pick, offers to the ticked only, order, Done", function()
	local w, a, b = pair()
	local Mod, W, DR = C.wizardMod(a), a.W, a.W.Drive
	Mod.Acts.open()
	local d = data(Mod)
	local yes, why = Mod.Acts.next(1)
	eq(yes, false) eq(why, "soon", "the double click that opened the setup presses nothing in it")
	w:advance(1)
	yes, why = Mod.Acts.next(1)
	eq(yes, false) eq(why, "choice")
	C.click(Mod, d.choices[2].offer) eq(Mod.page.choice, "friends")
	local next1 = C.copy(data(Mod).main)
	eq(C.click(Mod, next1), true) eq(Mod.page.step, 2)
	eq(C.click(Mod, next1), false, "a second click on the same Next does not skip a step") eq(Mod.page.step, 2)
	eq(C.click(Mod, data(Mod).main), false, "nor does it land on Send offers") eq(Mod.page.sent, nil)
	w:advance(1)
	-- unticked: nobody to ask; ticked again: she gets the card
	C.click(Mod, data(Mod).people[1].switch)
	d = data(Mod)
	eq(d.people[1].switch.on, false) eq(d.main.off, "Pick someone first, or add a name")
	eq(Mod.Acts.sendOffers({}), false) eq(Mod.page.sent, nil)
	C.click(Mod, d.people[1].switch)
	eq(C.click(Mod, data(Mod).main), true)
	yes, why = C.click(Mod, data(Mod).main)
	eq(yes, false) eq(why, "soon", "the same button says Next now: a double click does not press it") eq(Mod.page.step, 2)
	w:advance(3)
	ok(b.W.Drive.pendingOffers["ana smith"], "Bea has the card")
	eq(data(Mod).main.label, "Next")
	-- she says Yes: a stale "Send offers again" asks nobody twice
	local again = C.copy(data(Mod).second)
	b.W.Drive.AnswerOffer(T.ANA, true) w:advance(4)
	yes, why = C.click(Mod, again)
	eq(yes, false) eq(why, "nobody")
	C.click(Mod, data(Mod).main) eq(Mod.page.step, 3)
	eq(C.titles(data(Mod).summoners), "You (Ana Smith), Bea Jones")
	C.click(Mod, data(Mod).summoners[2].up)
	eq(T.list(DR.Summoners(), ","), "bea jones,ana smith", "saved at once")
	C.click(Mod, data(Mod).anyone) eq(W.Char().caster, "-")
	C.click(Mod, data(Mod).anyone) eq(W.Char().caster, "Bea Jones", "back to the first in the order")
	C.click(Mod, data(Mod).summoners[2].switch)
	eq(T.list(DR.Summoners(), ","), "bea jones", "my own tick is off")
	W.Char().wizard = nil
	w:advance(1)
	local seen = C.toasts(a)
	C.click(Mod, data(Mod).main)
	eq(W.Char().wizard, true) eq(last(seen), "You're set up. Press Open when you're ready.")
	eq(T.list(DR.Summoners(), ","), "bea jones")
	T.clean(w)
end)

test("v3 wizard acts: Done and Whoever clicks first save the order that was drawn, or nothing", function()
	local w, a, b = pair()
	local Mod, W, DR = C.wizardMod(a), a.W, a.W.Drive
	Mod.Acts.open(3)
	W.Char().wizard = nil
	local d = data(Mod)
	eq(C.titles(d.summoners), "You (Ana Smith)")
	local done, off = C.copy(d.main), C.copy(d.summoners[1].switch)
	DR.OfferCrew(T.BEA) w:advance(3)
	b.W.Drive.AnswerOffer(T.ANA, true) w:advance(5)
	-- Bea is ticked as well now, but the page with these buttons did not show her
	for _, btn in ipairs({ done, off }) do
		local yes, why = C.click(Mod, btn)
		eq(yes, false, btn.act) eq(why, "changed") eq(#DR.Summoners(), 0, btn.act .. " saved nobody") ok(not W.Char().wizard, "not set up yet")
	end
	d = data(Mod)
	eq(C.titles(d.summoners), "You (Ana Smith), Bea Jones")
	-- "Whoever clicks first" off again makes the first one drawn the main caster
	C.click(Mod, d.anyone)
	local back = C.copy(data(Mod).anyone)
	C.click(Mod, data(Mod).summoners[2].up)
	local caster = W.Char().caster
	local yes, why = C.click(Mod, back)
	eq(yes, false) eq(why, "changed") eq(W.Char().caster, caster)
	C.click(Mod, data(Mod).main)
	eq(T.list(DR.Summoners(), ","), "bea jones,ana smith") eq(W.Char().wizard, true)
	T.clean(w)
end)

test("v3 wizard acts: Find two clickers: one who said Yes has no button left; one who does not answer has", function()
	local w, a, b = pair()
	local Mod, DR = C.wizardMod(a), a.W.Drive
	a.W.Clickers.AvailList = function() return { { key = "bea jones", name = T.BEA } } end
	Mod.Acts.open()
	Mod.page.step, Mod.page.choice = 2, "solo"
	eq(C.click(Mod, data(Mod).people[1].offer), true)
	w:advance(3)
	local again = C.copy(data(Mod).people[1].offer)
	eq(again.label, "Ask again")
	b.W.Drive.AnswerOffer(T.ANA, true) w:advance(5)
	local it = data(Mod).people[1]
	eq(it.sub, "Bea Jones joined") eq(it.offer, nil, "nothing left to ask her")
	local yes, why = C.click(Mod, again)
	eq(yes, false) eq(why, "changed")
	-- taken without Wuber, she can still be asked: her Yes makes her a member with it
	DR.CrewEntry("bea jones").app = false
	eq(C.click(Mod, data(Mod).people[1].offer), true)
	T.clean(w)
end)

test("v3 wizard acts: back goes one step; opening again starts over and keeps the names added", function()
	local w, a = C.driver()
	local Mod = C.wizardMod(a)
	Mod.Acts.open(3)
	Mod.page.extra[1] = { name = "Cal Brown", key = "cal brown" }
	w:advance(1)
	local back = C.copy(data(Mod).back)
	eq(C.click(Mod, back), true) eq(Mod.page.step, 2)
	eq(C.click(Mod, back), false, "a stale Back") eq(Mod.page.step, 2)
	eq(C.click(Mod, data(Mod).back), false, "a double click goes one step") eq(Mod.page.step, 2)
	Mod.page.sent, Mod.page.picked = true, { x = false }
	Mod.Acts.open()
	eq(Mod.page.step, 1) eq(Mod.page.sent, nil) eq(next(Mod.page.picked), nil) eq(#Mod.page.extra, 1)
	T.clean(w)
end)

test("v3 wizard acts: a move or a tick that no longer fits changes nothing", function()
	local w, a, W, DR = C.driver({ crew = { { T.BEA, "lock" }, { T.CAL, "lock" } }, group = { T.BEA, T.CAL },
		classes = { [T.BEA] = "WARLOCK", [T.CAL] = "WARLOCK" } })
	local Mod = C.wizardMod(a)
	DR.SetSummoners({ W.myKey, "bea jones", "cal brown" })
	Mod.Acts.open(3)
	local up = C.copy(data(Mod).summoners[3].up)
	local tick = C.copy(data(Mod).summoners[3].switch)
	DR.RemoveCrew(T.BEA)
	local yes, why = C.click(Mod, up)
	eq(yes, false) eq(why, "changed") eq(T.list(DR.Summoners(), ","), W.myKey .. ",cal brown")
	yes, why = C.click(Mod, tick)
	eq(yes, false, "Cal's tick was drawn with Bea above him") eq(why, "changed") eq(T.list(DR.Summoners(), ","), W.myKey .. ",cal brown")
	eq(C.click(Mod, data(Mod).summoners[2].switch), true) eq(T.list(DR.Summoners(), ","), W.myKey)
	local on = C.copy(data(Mod).summoners[2].switch)
	DR.RemoveCrew(T.CAL)
	yes, why = C.click(Mod, on)
	eq(yes, false) eq(why, "changed") eq(T.list(DR.Summoners(), ","), W.myKey)
	T.clean(w)
end)

test("v3 wizard acts: Just me: Done clears the caster and a lone Warlock casts; another class can't pick it", function()
	local w, a, W, DR = C.driver()
	local Mod = C.wizardMod(a)
	W.Char().caster = "-"
	Mod.Acts.open() w:advance(1)
	C.click(Mod, data(Mod).choices[1].offer)
	Mod.Acts.next(1) w:advance(1) Mod.Acts.next(2) w:advance(1)
	eq(Mod.page.step, 3)
	C.click(Mod, data(Mod).summoners[1].switch)
	eq(#DR.Summoners(), 0)
	C.click(Mod, data(Mod).main)
	eq(W.Char().caster, "") eq(T.list(DR.Summoners(), ","), W.myKey)
	T.clean(w)
	w, a = C.driver({ class = "MAGE" })
	eq((C.wizardMod(a).Acts.choose("solo")), false) eq(C.wizardMod(a).page and C.wizardMod(a).page.choice, nil)
	T.clean(w)
end)

test("v3 wizard acts: Invite my crew fills in /invite for who is missing, and is false when nobody is", function()
	local w, a = C.driver({ crew = { { T.BEA } } })
	local Mod = C.wizardMod(a)
	Mod.Acts.open()
	Mod.page.step, Mod.page.choice = 2, "solo"
	eq(C.click(Mod, data(Mod).inviteCrew), true)
	w:advance(0.1)
	eq(a.chatBox, "/invite " .. T.BEA)
	w:addBot(T.BEA, { spot = "Orgrimmar", class = "MAGE" })
	w:group({ T.ANITA, T.BEA })
	w:advance(1)
	eq((C.click(Mod, data(Mod).inviteCrew)), false)
	T.clean(w)
end)
