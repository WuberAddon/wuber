-- Version 3: a Warlock's first steps are one page in the Drive tab with one gold button: "Start" with two friends in the group, else
-- (24 Dec) "Invite a friend", which fills in /invite. No page before it, no way in a circle, no questions before the first Open. And the danger of it: a helper never
-- pays, so "Start" takes only who stands in the group and is no rider. Clicks are the player's own, on what is on the screen.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BOB, CAM = "Ana Smith", "Bob Helper", "Cam Helper"
local MORE = { "Dee White", "Eve Stone", "Fay Green", "Gil Brown", "Hal Black", "Ida Grey" }
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- opts: wuber (Bob and Cam have Wuber), group (who stands in Ana's group; default Bob and Cam), class (Ana's), advanced
local function setup(opts)
	opts = opts or {}
	local w = H.NewWorld({})
	w.helperEvents = false
	-- (crewRule, youDecide: the real rules, which most tests of this suite switch off)
	local a = w:addClient(ANA, { spot = SPOT, class = opts.class or "WARLOCK", shards = 10, simple = true, youDecide = true, crewRule = true,
		saved = opts.class and { Wuber = { chars = { [key(ANA)] = { driveTab = true } } } } or nil })
	local friends = {}
	for i, n in ipairs({ BOB, CAM }) do
		if opts.wuber then friends[i] = w:addClient(n, { spot = SPOT, class = i == 1 and opts.bobClass or "MAGE", simple = true, shards = 5 })
		else w:addBot(n, { spot = SPOT, class = i == 1 and opts.bob or "MAGE" }) end
	end
	for _, n in ipairs(MORE) do w:addBot(n, { spot = SPOT, class = "ROGUE" }) end
	w:advance(20)
	if opts.advanced then a.W.SetAdvanced(true) end
	if opts.before then opts.before(w, a) end
	local group = { ANA }
	for _, n in ipairs(opts.group or { BOB, CAM }) do group[#group + 1] = n end
	if #group > 1 then w:group(group) end
	w:advance(2)
	return w, a, a.W.Drive, friends
end

local function drive(w, a)
	if not a.W.UI.IsShown() then a.W.UI.Toggle(true) w:advance(3) end
	a:clickText("Drive")
	w:advance(1)
end
local function page(a) return a.W.Mod("UI.Driver.Wizard").view end
-- what the one big button says, on the screen
local function gold(a)
	local v = page(a)
	ok(v and v.main:IsVisible() and a:onScreen(v.main), "the page with its big button is on the screen")
	return v.main.label:GetText()
end
local function row(a, name)
	for _, r in ipairs(page(a).people.order) do if r:IsVisible() and r.p.name == name then return r end end
end
local function crew(DR)
	local out = {}
	for i, m in ipairs(DR.char().crew) do out[i] = m.name .. (m.app and " (Wuber)" or "") end
	table.sort(out)
	return table.concat(out, ", ")
end

for _, wuber in ipairs({ false, true }) do
	test("start page: two friends " .. (wuber and "with" or "without") .. " Wuber in the group: the Drive tab and Start, and Ana is open", function()
		local w, a, DR, friends = setup({ wuber = wuber })
		local W = a.W
		W.UI.Toggle(true)
		w:advance(3)
		local clicks = 0
		local function click(what) a:clickOn(what) clicks = clicks + 1 w:advance(1) end
		a:clickText("Drive")
		clicks = clicks + 1
		w:advance(1)
		eq(gold(a), "Start", "one button")
		ok(page(a).second == nil or not page(a).second:IsShown(), "and no second one beside it")
		ok(not page(a).back:IsShown(), "nor a way back to nowhere")
		eq(#a:findText("Wuber invites and whispers riders for you.", false, true), 1, "it says what opening does")
		click(page(a).main)
		eq(clicks, 2, "two clicks from the window to open")
		eq(DR.IsOpen(), true, "open")
		eq(DR.AutoPauseReason(), nil, "and not paused")
		eq(W.Driver.SetupShown(), false, "no question came up")
		eq(W.Driver.Mode(), "console", "the console is there")
		eq(DR.CrewHere(), 3, "three can click")
		if wuber then
			w:advance(5)
			for _, f in ipairs(friends) do
				eq(f.W.Drive.pendingOffers[key(ANA)] ~= nil, true, "a friend with Wuber has the one card")
				f.W.Drive.AnswerOffer(ANA, true)
			end
			w:advance(3)
			eq(crew(DR), "Bob Helper (Wuber), Cam Helper (Wuber)", "one Yes each, and they are crew with their Wuber")
			eq(DR.IsOpen(), true, "still open")
		else
			eq(crew(DR), "Bob Helper, Cam Helper", "both are helpers, at once")
		end
		-- a helper is no rider: riders come, the friends are never on the list
		w:advance(30)
		eq(DR.customers[key(BOB)], nil, "Bob is no rider")
		eq(DR.customers[key(CAM)], nil, "nor is Cam")
		T.clean(w)
	end)
end

test("start page: nobody there: the button fills in /invite, asks nobody by itself, and there is always a way on", function()
	local w, a, DR = setup({ group = {} })
	drive(w, a)
	eq(gold(a), "Invite a friend", "one button")
	eq(#a:findText("You need 2 clickers", false, true), 1, "and over it what is missing")
	local sent, invited = #w.addonLog, #(w.invites or {})
	a:clickOn(page(a).main)
	w:advance(1)
	eq(a.chatBox, "/invite ", "the name is the player's to type")
	eq(#(w.invites or {}), invited, "nobody is invited without them")
	for i = sent + 1, #w.addonLog do ok(not w.addonLog[i].text:match("^H~"), "and no stranger is asked") end
	eq(DR.IsOpen(), false, "not open: no rider is kept waiting")
	eq(gold(a), "Invite a friend", "the page stands as it was")
	-- the two friends come: the same page takes them
	w:join(a.player, w:player(BOB))
	w:join(a.player, w:player(CAM))
	w:advance(2)
	eq(gold(a), "Start")
	a:clickOn(page(a).main)
	w:advance(1)
	eq(DR.IsOpen(), true)
	eq(a.W.Driver.Mode(), "console")
	T.clean(w)
end)

test("start page: one friend there: one is missing, and whoever comes next counts only when Ana says so", function()
	local w, a, DR = setup({ group = { BOB } })
	drive(w, a)
	eq(#a:findText("You need 1 clicker", false, true), 1, "one to go")
	eq(gold(a), "Invite a friend")
	a:clickOn(page(a).main)
	w:advance(1)
	eq(crew(DR), "", "nobody is taken by that button")
	w:join(w:player(ANA), w:player(CAM))
	w:advance(2)
	eq(crew(DR), "", "somebody new in the group counts only when Ana says so")
	eq(gold(a), "Start")
	T.clean(w)
end)

-- the names on the page that have a button of their own
local function buttons(a)
	local out = {}
	for _, r in ipairs(page(a).people.order) do if r:IsVisible() and r.btn and r.btn:IsVisible() then out[#out + 1] = r.p.name end end
	return table.concat(out, ", ")
end

test("start page: whom the big button takes along has no button beside it; only who may be a rider, or said no, has one", function()
	local w, a, DR, friends = setup({ wuber = true, group = { BOB, CAM, MORE[1] } })
	drive(w, a)
	eq(buttons(a), "", "three friends: nothing to press but Start")
	eq(table.concat(page(a).data.main.arg, ", "), key(BOB) .. ", " .. key(CAM) .. ", " .. key(MORE[1]), "and Start takes all three")
	w:botWhisper(MORE[1], a, "summon please")
	w:advance(1)
	a.W.Driver.RefreshNow()
	w:advance(1)
	eq(buttons(a), MORE[1], "one asks for a ride: only they have Add")
	eq(#page(a).data.main.arg, 2, "and Start leaves them out")
	a:clickOn(row(a, MORE[1]).btn)
	w:advance(1)
	eq(crew(DR), MORE[1], "one click, no wait")
	eq(gold(a), "Start", "the page is still there")
	eq(row(a, MORE[1]).sub:GetText(), "Joined", "with them on it")
	eq(buttons(a), "", "and no button is left")
	-- Bob is asked and waits: nothing to press; he says no: Add
	DR.OfferCrew(BOB)
	w:advance(3)
	eq(row(a, BOB).sub:GetText(), "Waiting")
	eq(buttons(a), "", "Waiting: no button")
	friends[1].W.Drive.AnswerOffer(ANA, false)
	w:advance(3)
	eq(row(a, BOB).sub:GetText(), "Said no")
	eq(buttons(a), BOB, "Said no: Add")
	eq(table.concat(page(a).data.main.arg, ", "), key(CAM), "Start takes Cam alone")
	a:clickOn(page(a).main)
	w:advance(1)
	eq(DR.IsOpen(), true, "open")
	eq(DR.CrewEntry(key(BOB)), nil, "without Bob")
	a.W.Driver.SetOnline(false)
	w:advance(1)
	eq(a.W.Driver.Mode(), "console", "with a crew, a closed driver has the console")
	ok(a.W.Driver.ui.console.open:IsVisible(), "and Open on it")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A helper never pays: who may not become one by "Start"
---------------------------------------------------------------------------

-- Cam may be a rider: "Start" is not there, Cam is on the page as "Rider?", and only a click on their own name makes them a helper.
local function maybe(w, a, DR, why)
	drive(w, a)
	eq(gold(a), "Invite a friend", why .. ": no Start")
	eq(#a:findText("You need 1 clicker", false, true), 1, why .. ": Cam does not count")
	eq(row(a, CAM).sub:GetText(), "Rider?", why .. ": and the page says so")
	for _, p in ipairs(DR.HelpersHere()) do ok(p.name ~= CAM, why .. ": not taken along") end
	eq(DR.TakeHelpers({ key(BOB), key(CAM) }), false, why .. ": nor by a click made for both")
	eq(#DR.char().crew, 0, why .. ": nobody was taken")
	a:clickOn(page(a).main)
	w:advance(1)
	eq(crew(DR), "", why .. ": the big button takes nobody")
end

for _, words in ipairs({ "summon to org pls", "how much to uc?", "inv", "hey" }) do
	test("start page: Cam whispered \"" .. words .. "\" and was invited by hand: a rider, not a helper", function()
		local w, a, DR = setup({ before = function(w, a) w:botWhisper(CAM, a, words) w:advance(5) end })
		maybe(w, a, DR, "whispered")
		T.clean(w)
	end)
end

test("start page: the whisper is remembered over a /reload, and for an hour", function()
	local w, a = setup({ before = function(w, a) w:botWhisper(CAM, a, "can i get a summon?") w:advance(5) end })
	a = w:reload(a) or a
	w:advance(5)
	eq(a.W.Drive.IsRider(key(CAM)), "maybe", "after the /reload")
	eq(a.W.Drive.IsRider(key(BOB)), nil, "Bob never asked")
	w:advance(3700)
	eq(a.W.Drive.IsRider(key(CAM)), nil, "an hour later Cam is somebody like any other")
	T.clean(w)
end)

test("start page: Cam asked in public, in Wuber, or rides with another driver: a rider, not a helper", function()
	for what, ask in pairs({
		public = function(w) w:chatFrom(CAM, "LF summon to org, paying 1g", "SAY") end,
		wuber = function(_, a) a.W.Mod("Net.Requests").heardRequest(CAM, CAM, key(CAM), { "abcdef", "Orgrimmar", "10000", "0", "3", "2.9.12" }) end,
		booked = function(_, a) a.W.Fire("RIDER_ASKED", key(CAM)) end,
	}) do
		local w, a, DR = setup({ before = function(w, a) ask(w, a) w:advance(5) end })
		maybe(w, a, DR, what)
		T.clean(w)
	end
end)

test("start page: a rider on the list is not on the page and is never taken, by any button", function()
	local w, a, DR = setup()
	local c = { key = key(CAM), name = CAM, state = "joined", source = "whisper", at = a.env.GetTime(), order = 1, price = 10000, paid = 0 }
	DR.customers[c.key] = c
	eq(DR.IsRider(key(CAM)), "rider", "a rider")
	eq(#DR.HelpersHere(), 1, "Bob alone may be taken")
	eq(DR.TakeHelper(key(CAM)), false, "not by a button of their own")
	eq(DR.TakeHelpers({ key(BOB), key(CAM) }), false, "nor by a click for both")
	eq(#DR.char().crew, 0, "nobody was taken")
	eq(DR.customers[key(CAM)], c, "and the ride is still on the list")
	for _, p in ipairs(a.W.Mod("UI.Driver.Wizard").Data({}).people) do ok(p.name ~= CAM, "the page does not offer them") end
	-- somebody who rode a moment ago
	DR.Remove(c, "left")
	eq(DR.IsRider(key(CAM)), "maybe", "rode with her a moment ago")
	eq(#DR.HelpersHere(), 1, "still not taken along")
	T.clean(w)
end)

test("start page: the click counts for exactly the people the button was drawn for", function()
	local w, a, DR = setup()
	drive(w, a)
	local drawn = { unpack(page(a).data.keys) }
	eq(#drawn, 2, "drawn for two")
	w:join(w:player(ANA), w:player(MORE[1]))
	eq(DR.TakeHelpers(drawn), false, "a third came in: nothing happens")
	w:advance(2)
	eq(#page(a).data.keys, 3, "the page is drawn again")
	w:leave(CAM)
	w:leave(MORE[1])
	eq(DR.TakeHelpers(drawn), false, "one left: nothing either")
	eq(#DR.char().crew, 0, "nobody was taken")
	T.clean(w)
end)

test("start page: more than four others, as in a raid: no button takes them all, or makes riders of them", function()
	for _, class in ipairs({ "WARLOCK", "WARRIOR" }) do
		local w, a, DR = setup({ class = class ~= "WARLOCK" and class or nil, bob = "WARLOCK", group = { BOB, CAM, unpack(MORE) } })
		drive(w, a)
		eq(#DR.HelpersHere(), 8, "eight others")
		eq(gold(a), "Raid summons", "neither Start nor Find: opening would put all eight on the list as riders")
		local keys = {}
		for i, p in ipairs(DR.HelpersHere()) do keys[i] = p.key end
		eq(DR.TakeHelpers(keys), false, "and a click for eight takes nobody")
		eq(#DR.char().crew, 0, "nobody")
		-- two of them, by their own button
		for _, n in ipairs({ BOB, CAM }) do
			local r = row(a, n)
			ok(r and r.btn:IsVisible(), "Add stands beside " .. n)
			a:clickOn(r.btn)
			w:advance(1)
		end
		eq(crew(DR), "Bob Helper, Cam Helper") eq(DR.IsOpen(), false, "adding opens nothing")
		eq(gold(a), "Raid summons", "still: the other six would be riders in a full car")
		eq(#page(a).data.keys, 0, "and it takes no more of them")
		T.clean(w)
		-- or the raid's own summons
		w, a, DR = setup({ class = class ~= "WARLOCK" and class or nil, bob = "WARLOCK", group = { BOB, CAM, unpack(MORE) } })
		drive(w, a)
		a:clickOn(page(a).main)
		w:advance(1)
		eq(DR.Mode(), "raid", "the raid's own summons") eq(DR.IsOpen(), false, "not started by it")
		eq(next(DR.customers), nil, "nobody became a rider")
		eq(a.W.Driver.Mode(), "console", "and the console with its Start is there")
		T.clean(w)
	end
end)

test("start page: a list full of old helpers does not stop Start: whoever has been on it longest and is not here makes room", function()
	local w, a, DR = setup({ group = { BOB, CAM }, wizard = true })
	for i = 1, DR.CREW_MAX do ok(DR.SetCrewMember("Old " .. string.char(96 + i) .. "xy", "helper", i <= 6), "control: helper " .. i) end
	a.W.Char().wizard = nil
	drive(w, a)
	a.W.Driver.ShowScreen("wizard")
	w:advance(1)
	eq(gold(a), "Start")
	a:clickOn(page(a).main)
	w:advance(1)
	eq(DR.IsOpen(), true, "one click, and open")
	ok(DR.CrewEntry(key(BOB)) and DR.CrewEntry(key(CAM)), "both count")
	eq(#DR.char().crew, DR.CREW_MAX)
	eq(DR.CrewEntry("old gxy"), nil, "the two without Wuber went") eq(DR.CrewEntry("old hxy"), nil)
	ok(DR.CrewEntry("old axy"), "friends who said Yes stay as long as there is somebody else")
	T.clean(w)
end)

test("start page: a friend's Yes while the page is up does not take it away: it says what is missing now", function()
	for _, advanced in ipairs({ false, true }) do
		local w, a, DR = setup({ group = {}, advanced = advanced })
		drive(w, a)
		eq(gold(a), "Invite a friend")
		eq(#a:findText("You need 2 clickers", false, true), 1)
		w:join(a.player, w:player(BOB))
		w:advance(2)
		eq(DR.SetCrewMember(BOB, "helper", true) ~= false, true) -- (what their Yes does)
		w:advance(2)
		eq(a.W.Driver.CrewCount(), 1, "control: one in the crew")
		eq(#a:findText("You need 1 clicker", false, true), 1, "the same page, one step on")
		eq(gold(a), "Invite a friend")
		w:join(a.player, w:player(CAM))
		w:advance(2)
		a:clickOn(page(a).main)
		w:advance(1)
		eq(DR.IsOpen(), true, "Start opens")
		eq(a.W.Driver.Mode(), "console")
		a.W.Driver.SetOnline(false, true)
		w:advance(1)
		eq(a.W.Driver.Mode(), "console", "closed again: the console, the setup is over")
		T.clean(w)
	end
end)

-- (the Clickers tab said this number until 24 Dec; the page is the only place that says it now)
test("start page: the page counts what is really missing, while people come and go", function()
	local w, a, DR = setup({ group = {} })
	drive(w, a)
	local function says(text, what) eq(#a:findText(text, false, true), 1, what) end
	says("You need 2 clickers", "nobody is there")
	w:group({ ANA, BOB })
	w:advance(2)
	says("You need 1 clicker", "Bob came")
	w:group({ ANA, BOB, CAM })
	w:advance(2)
	eq(gold(a), "Start", "Cam came as well: nothing is missing")
	w:group({ ANA, CAM })
	w:advance(2)
	says("You need 1 clicker", "Bob left again")
	eq(#a:findText("You need 2 clickers", false, true), 0, "and only one number stands there")
	eq(crew(DR), "", "nobody was taken by all this")
	T.clean(w)
end)

test("start page: saved crew who are not here: the button invites them", function()
	local w, a, DR = setup({ group = {} })
	DR.SetCrewMember(BOB, "helper", false)
	drive(w, a)
	a.W.UI.ShowDrive("wizard")
	w:advance(1)
	eq(gold(a), "Invite my crew")
	a:clickOn(page(a).main)
	w:advance(1)
	eq(w.invites[1] and w.invites[1].to, BOB, "the click itself invites")
	eq(#w.invites, 1)
	eq(a.chatBox, nil, "nothing to type")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The first Open
---------------------------------------------------------------------------

test("start page: the first Open asks nothing, and what was never asked is safe as it stands", function()
	local w, a, DR = setup()
	local W = a.W
	eq(W.Driver.SetupDue(), true, "control: this driver never saw the questions")
	DR.TakeHelpers({ key(BOB), key(CAM) })
	eq(W.Driver.SetOnline(true), true, "Open opens")
	eq(W.Driver.SetupShown(), false, "no page of questions")
	local o = DR.opts()
	eq(DR.char().price >= W.MIN_PRICE, true, "1g or more")
	eq(o.autoPublic, false, "nobody is invited for a line in public chat")
	eq(o.skipLowOffers, true, "offers under the price are skipped")
	eq(o.tellBlocked, false, "a rider who left without paying is blocked without a word")
	eq(o.clickersOffline == true, false, "without two clickers she waits")
	-- (these two write: the page's line over "Start" says so)
	eq(o.autoInvite, true, "who whispers for a ride is invited")
	eq(o.autoReply, true, "and who asks in public for her place gets one whisper")
	ok(W.Driver.ShowSetup("again"), "the questions are still there, from Settings")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Any other class: the same page
---------------------------------------------------------------------------

for _, case in ipairs({ { "alone", {} }, { "with two friends, no Warlock among them", { BOB, CAM } } }) do
	for _, advanced in ipairs({ false, true }) do
		test("start page: a Warrior " .. case[1] .. (advanced and " (Advanced mode)" or "") .. ": \"You need a Warlock\", and the button invites one", function()
			local w, a, DR = setup({ class = "WARRIOR", group = case[2], advanced = advanced })
			drive(w, a)
			eq(gold(a), "Invite a friend", "one gold button")
			ok(not page(a).main.inactive, "and it can be pressed")
			ok(not page(a).second:IsShown() and not page(a).back:IsShown(), "no other button")
			eq(#a:findText("You need a Warlock", false, true), 1, "it says what is missing")
			eq(#a:findText("Invite a Warlock to your group.", false, true), 1, "and what to do")
			for _, r in ipairs(page(a).people.order) do ok(not (r:IsVisible() and r.btn and r.btn:IsVisible()), "no button beside a friend") end
			a:clickOn(page(a).main)
			w:advance(1)
			eq(a.chatBox, "/invite ")
			eq(#DR.char().crew, 0, "nobody was taken") eq(DR.IsOpen(), false)
			eq(gold(a), "Invite a friend", "still there")
			T.clean(w)
		end)
	end
end

test("start page: a Warrior whose Warlock friend and another friend are here: Start, and they are open, in two clicks", function()
	for _, advanced in ipairs({ false, true }) do
		local w, a, DR = setup({ class = "WARRIOR", bob = "WARLOCK", advanced = advanced })
		a.W.UI.Toggle(true)
		w:advance(3)
		a:clickText("Drive")
		w:advance(1)
		eq(gold(a), "Start", "a Warlock friend is here")
		a:clickOn(page(a).main)
		w:advance(1)
		eq(DR.IsOpen(), true, "open") eq(DR.AutoPauseReason(), nil, "and not paused")
		eq(crew(DR), "Bob Helper, Cam Helper")
		eq(DR.Summoners()[1], key(BOB), "Bob summons")
		eq(DR.Role(), "driver", "this Warrior runs the service")
		eq(a.W.Driver.Mode(), "console")
		T.clean(w)
	end
end)

test("start page: a Warrior with the Warlock friend alone: one clicker is missing, and with them it is Start", function()
	for _, wuber in ipairs({ false, true }) do
		local w, a, DR = setup({ class = "WARRIOR", bob = "WARLOCK", bobClass = "WARLOCK", group = { BOB }, wuber = wuber })
		drive(w, a)
		eq(gold(a), "Invite a friend")
		eq(#a:findText("You need 1 clicker", false, true), 1)
		-- the missing one comes
		w:join(w:player(ANA), w:player(CAM))
		w:advance(2)
		eq(gold(a), "Start")
		a:clickOn(page(a).main)
		w:advance(1)
		eq(DR.Role(), "driver", "this Warrior drives, they are not Bob's clicker")
		eq(DR.IsOpen(), true, "open") eq(DR.AutoPauseReason(), nil, "complete: riders may come")
		T.clean(w)
	end
end)

test("start page: a Warlock too low for the summoning spell is no Warlock to drive with: the page still says one is needed", function()
	local w, a = setup({ class = "WARRIOR", bob = "WARLOCK", before = function(w) w:player(BOB).level = 12 end })
	drive(w, a)
	eq(#a:findText("You need a Warlock", false, true), 1)
	eq(gold(a), "Invite a friend")
	T.clean(w)
end)

test("start page: any other class who types /wuber open without a crew lands on the page, not on a line that goes away", function()
	local w, a, DR = setup({ class = "WARRIOR", group = {} })
	a.W.UI.Toggle(true)
	w:advance(3)
	eq(a.W.Driver.SetOnline(true), false, "not open")
	w:advance(1)
	eq(DR.IsOpen(), false)
	eq(gold(a), "Invite a friend")
	eq(#a:findText("You need a Warlock", false, true), 1)
	T.clean(w)
end)
