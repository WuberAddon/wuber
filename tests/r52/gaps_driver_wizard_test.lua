-- Adopted from the fable-2411 draft in r52 (job 2706).
-- Final home: tests/ui/driver/wizard_test.lua; add it to the per-module list in tests/run.lua.
-- (3.0.0) The setup is one page: these tests ask the same of it. Who summons with you, "Just me", "My friends help" and the ticks beside
-- each friend are gone: the page shows who stands here, and one big button takes them along, or finds more.
-- Pins: the page's words for a Warlock and for any other class (a Warlock is missing: Start waits and says why), for every number of friends.
-- Pins: the way back, the double click, Start saves wizard = true and opens; a Warlock alone is who casts, with no named caster.
-- Pins: only who is on the button is taken; Add by name (the Crew page) rejects empty and bad names.
-- Pins: "Who summons?" (ticks, arrows, saved at once, main caster / casts second words), Whoever clicks first, D.SaveSummoners copies its list.
-- Pins: a person row's words and button by offer state (waiting, no answer, said no, joined) and mode (add, mine, member).
-- Why it matters to a player: this is the first thing a new driver does. If it broke they could not get open, or people they did not mean would
-- be in their crew, or the wrong Warlock would cast first.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function has(c, text) return #c:findText(text, false, true) > 0 end -- a visible text holding it (plain)

-- a Warlock driver at Ratchet; opts.bots = { { name, class }, ... } are grouped with it; opts.fresh: the wizard never done
local function setup(opts)
	opts = opts or {}
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local names = { T.ANITA }
	for _, b in ipairs(opts.bots or {}) do
		w:addBot(b[1], { spot = "Ratchet", class = b[2] })
		names[#names + 1] = b[1]
	end
	if #names > 1 then w:group(names) end
	T.settle(w)
	d.W.db.sizeAsked = true -- (2.9.0) the size card is answered: it has a Done of its own, and these tests click the setup's
	T.openDrive(d)
	local W = d.W
	if opts.fresh then W.Char().wizard = nil end
	return w, d, W, W.Driver, W.Drive
end

-- opens the wizard page (step 1, or step 3 straight with arg 3) and returns its screen table
local function wiz(w, d, arg)
	d.W.Driver.ShowScreen("wizard", arg) w:advance(1)
	return d.W.Driver.ui.subs.wizard
end

local function rowIn(list, pat)
	for _, r in ipairs(list) do
		if r:IsShown() and r.person and tostring(r.person.name):find(pat, 1, true) then return r end
	end
end

local function summonerRow(wz, key)
	for _, r in ipairs(wz.summoners.list) do
		if r:IsShown() and r.p and r.p.key == key then return r end
	end
end

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: contract; classRole, ROLE_TEXT and indexOf", function()
	local W, w, r, Mod = T.contract("UI.Driver.Wizard", "tests/v300/start_page_test.lua, tests/v3_crew/wizard_data_test.lua, tests/v3_crew/acts_test.lua", {
		["D.SaveSummoners"] = "function", ["D.screens.wizard"] = "function",
		["Mod.classRole"] = "function", ["Mod.indexOf"] = "function", ["Mod.saveOrder"] = "function",
		["Mod.rosterNotCrew"] = "function", ["Mod.Person"] = "function", ["Mod.People"] = "function",
		["Mod.AddTyped"] = "function", ["Mod.isWarlock"] = "function", ["Mod.ROLE_TEXT"] = "table",
	})
	eq(Mod.classRole("WARLOCK"), "lock", "a Warlock summons and clicks") -- Wizard.lua:63
	eq(Mod.classRole("MAGE"), "helper", "any other class clicks")
	eq(Mod.classRole(nil), "helper", "an unknown class is a helper")
	eq(Mod.ROLE_TEXT.lock, "Summons and clicks", "the Warlock's line") -- Wizard.lua:67
	eq(Mod.ROLE_TEXT.helper, "Clicks the portal", "the helper's line")
	eq(Mod.indexOf({ "a", "b", "c" }, "c"), 3, "found at its place")
	eq(Mod.indexOf({ "a" }, "z"), nil, "missing is nil")
	eq(Mod.indexOf({}, "a"), nil, "empty list")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: the page says what is missing or that all is ready, with one big button for it", function()
	for n, want in pairs({ [0] = { "You need 2 clickers", "Invite a friend" }, { "You need 1 clicker", "Invite a friend" }, { "You're ready to drive!", "Start" } }) do
		local w, d = setup({ bots = ({ [0] = {}, { { "Mia Mage", "MAGE" } }, { { "Mia Mage", "MAGE" }, { "Wanda Lock", "WARLOCK" } } })[n] })
		local wz = wiz(w, d)
		eq(wz.step, 1, "opens on the page")
		for _, t in ipairs(want) do ok(has(d, t), n .. " friends: " .. t .. ": " .. T.list(d:visibleTexts()):sub(1, 300)) end
		ok(not wz.second:IsShown(), "and no second button")
		T.clean(w)
	end
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: who is on it when it opens: nobody for a Warlock alone, set up or not; the crew once there is one", function()
	local w, d, W, D, DR = setup()
	local wz = wiz(w, d)
	eq(#wz.people.list, 0, "set up and alone: nobody")
	D.ShowScreen("console") w:advance(1.5)
	W.Char().wizard = nil
	wz = wiz(w, d)
	eq(#wz.people.list, 0, "never set up: nobody either")
	D.ShowScreen("console") w:advance(1.5)
	ok(DR.AddPlainHelper("Mia Mage", nil), "control: a helper joined the crew")
	wz = wiz(w, d)
	local mia = rowIn(wz.people.list, "Mia")
	ok(mia, "someone in the crew: on the page")
	eq(plain(mia.sub:GetText()), "Joined")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: a double click on what opened it presses nothing; the big button with nobody there fills in /invite; back leaves it", function()
	local w, d, W, _, DR = setup({ fresh = true })
	d.W.Driver.ShowScreen("wizard")
	local wz = d.W.Driver.ui.subs.wizard
	d:clickOn(wz.next)
	eq(DR.IsOpen(), false, "too soon to be meant")
	w:advance(1)
	eq((DR.MayCast()), true, "a Warlock alone is the caster")
	eq(wz.onBack(), true, "the chevron goes back") w:advance(1.5)
	eq(d.W.Driver.CurrentScreen(), "console", "to the console")
	wz = wiz(w, d)
	d:clickText("^Invite a friend$", { pattern = true }) w:advance(1)
	eq(W.UI.state.tab, "Drive", "the page stays")
	eq(d.chatBox, "/invite ", "the name is typed by the player")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: Start marks the wizard done, opens with no named caster, and goes to the console", function()
	local w, d, W, D, DR = setup({ fresh = true, bots = { { "Mia Mage", "MAGE" }, { "Wanda Lock", "WARLOCK" } } })
	wiz(w, d)
	d:clickText("^Start$", { pattern = true }) w:advance(1.5)
	eq(W.Char().wizard, true, "set up is saved")
	eq(D.CurrentScreen(), "console", "on the console")
	eq(DR.IsOpen(), true, "and open: nothing more to press")
	eq(DR.MainCaster(), nil, "no named caster")
	eq((DR.MayCast()), true, "I can summon")
	ok(DR.CrewEntry("mia mage") and DR.CrewEntry("wanda lock"), "both friends are crew")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: a non-Warlock needs a Warlock: Start waits and says so, and works once one is there", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR) -- a Mage
	w:advance(15)
	T.openDrive(r)
	local D, DR = r.W.Driver, r.W.Drive
	D.ShowScreen("wizard") w:advance(1)
	local wz = D.ui.subs.wizard
	ok(has(r, "You need a Warlock"), "what a class that cannot summon is missing: " .. T.list(r:visibleTexts()):sub(1, 300))
	ok(has(r, "Invite a Warlock to your group."), "and what to do")
	r:clickOn(wz.next) w:advance(1)
	eq(DR.IsOpen(), false, "without a Warlock the button never opens")
	eq(r.chatBox, "/invite ", "it fills in /invite")
	eq(D.Mode(), "setup", "and the page waits on the Drive tab")
	w:addBot("Wanda Lock", { spot = "Orgrimmar", class = "WARLOCK" })
	w:addBot("Mia Mage", { spot = "Orgrimmar", class = "MAGE" })
	w:group({ T.TESTCHAR, "Wanda Lock", "Mia Mage" }) w:advance(2)
	r:clickText("Drive") w:advance(1)
	ok(has(r, "You're ready to drive!"), "a Warlock came: ready")
	r:clickOn(wz.next) w:advance(1.5)
	eq(DR.IsOpen(), true, "and Start opens")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: it lists the group with their roles; Start asks exactly them", function()
	local w, d, W, D, DR = setup({ bots = { { "Mia Mage", "MAGE" }, { "Wanda Lock", "WARLOCK" } } })
	w:addBot("Zoe Mage", { spot = "Ratchet", class = "MAGE" }) -- (stands here, in no group of mine)
	local wz = wiz(w, d)
	local mia, wanda = rowIn(wz.people.list, "Mia"), rowIn(wz.people.list, "Wanda")
	ok(mia and wanda, "both group members are listed: " .. T.list(d:visibleTexts()):sub(1, 300))
	eq(#wz.people.list, 2, "and nobody else")
	eq(plain(wanda.sub:GetText()), "Summons and clicks", "a Warlock's line")
	eq(plain(mia.sub:GetText()), "Clicks the portal", "any other class")
	ok(not (wanda.btn and wanda.btn:IsShown()) and not (mia.btn and mia.btn:IsShown()), "nothing to press beside them: the big button takes both")
	d:clickText("^Start$", { pattern = true }) w:advance(1)
	eq(DR.CrewEntry(wanda.person.key).role, "lock", "Wanda is in, as a Warlock")
	eq(DR.CrewEntry(mia.person.key).role, "helper", "Mia too, as a helper")
	eq(#DR.char().crew, 2, "and nobody else")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: a big button drawn for others than who is here now takes nobody", function()
	local w, d, W, D, DR = setup({ bots = { { "Mia Mage", "MAGE" }, { "Wanda Lock", "WARLOCK" } } })
	local wz = wiz(w, d)
	local arg = wz.data.main.arg
	eq(#arg, 2, "control: made for two")
	w:addBot("Zoe Mage", { spot = "Ratchet", class = "MAGE" })
	w:group({ T.ANITA, "Mia Mage", "Zoe Mage" }) w:advance(2)
	eq((W.UI.Act(W.Mod("UI.Driver.Wizard"), "start", { "mia mage", "wanda lock" })), false, "Wanda is gone, Zoe came")
	eq(#DR.char().crew, 0, "nobody was taken")
	eq(DR.IsOpen(), false, "and I am not open")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: Add by name (the Crew page) refuses an empty field and a name that is not a player's", function()
	local w, d, W, D, DR = setup()
	D.ShowScreen("crew") w:advance(1)
	local wz = D.ui.subs.crew
	wz.column:Reveal(wz.adder) w:advance(1)
	d:clickOn(wz.adder.add) w:advance(0.3)
	ok(has(d, "Type a name first"), "empty: asks for a name") -- Wizard.lua:201
	d:type(wz.adder.field.edit, "x", false)
	d:clickOn(wz.adder.add) w:advance(0.3)
	ok(has(d, "That isn't a player's name. Type the name as the game shows it (each part 2 to 12 letters), with -Realm for another realm."), "one letter is not a name") -- Wizard.lua:203, Team.lua:ValidName
	eq(next(DR.offers), nil, "no offer was sent")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: step 3 order: ticks and arrows reorder the summoners, saved at once, with the main caster named", function()
	local w, d, W, D, DR = setup()
	DR.SetOpt("chooseCaster", true)
	W.Char().caster = ""
	ok(DR.AddPlainHelper("Zed Lock", "lock"), "control: a Warlock without Wuber joined the crew")
	local zk = W.Key("Zed Lock")
	D.SaveSummoners({ W.myKey, zk })
	eq(DR.Summoners()[1], W.myKey, "saved order: me first")
	eq(DR.Summoners()[2], zk, "then Zed")
	local wz = wiz(w, d, 3)
	eq(wz.step, 3, "ShowScreen('wizard', 3) opens straight on who summons") -- Wizard.lua:868
	eq(wz.order[1], W.myKey, "the page starts from the saved order")
	eq(wz.order[2], zk, "both ticked")
	local me, zed = summonerRow(wz, W.myKey), summonerRow(wz, zk)
	ok(me and zed, "both Warlocks are rows")
	ok(plain(me.sub:GetText()):find("summons first", 1, true), "I am the main caster: " .. plain(me.sub:GetText())) -- Wizard.lua:640
	eq(plain(zed.sub:GetText()), "summons second · no Wuber", "Zed casts second, and nobody sees his shards") -- Wizard.lua:640-644
	ok(not (me.up and me.up:IsShown()) and me.down:IsShown(), "the first has only Down") -- Wizard.lua:649-650
	ok(zed.up:IsShown() and not (zed.down and zed.down:IsShown()), "the last has only Up")
	d:clickOn(zed.up) w:advance(0.5)
	eq(DR.Summoners()[1], zk, "Up: Zed is saved as the main caster at once") -- Wizard.lua:547-548
	eq(DR.Summoners()[2], W.myKey, "and I am second")
	zed = summonerRow(wz, zk)
	ok(plain(zed.sub:GetText()):find("summons first", 1, true), "his row says so")
	d:clickOn(zed.toggle) w:advance(0.5)
	eq(#DR.Summoners(), 1, "unticked: only one summoner left") -- Wizard.lua:540
	eq(DR.Summoners()[1], W.myKey, "me")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: 'Whoever clicks first' shows with two ticked Warlocks and toggles the caster", function()
	local w, d, W, D, DR = setup()
	DR.SetOpt("chooseCaster", true)
	W.Char().caster = ""
	ok(DR.AddPlainHelper("Zed Lock", "lock"), "control: a second Warlock")
	D.SaveSummoners({ W.myKey, W.Key("Zed Lock") })
	local wz = wiz(w, d, 3)
	ok(wz.any:IsShown(), "two ticked: the row shows") -- Wizard.lua:671
	d:clickOn(wz.any) w:advance(0.5)
	eq(W.Char().caster, "-", "no main caster: whoever clicks first") -- Wizard.lua:562
	d:clickOn(wz.any) w:advance(0.5)
	eq(W.Char().caster, "", "clicked again: back to the order, and the first is me so no name") -- Wizard.lua:560
	local zed = summonerRow(wz, W.Key("Zed Lock"))
	d:clickOn(zed.toggle) w:advance(0.5)
	ok(not wz.any:IsShown(), "one ticked: the row is gone") -- Wizard.lua:679
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: a non-Warlock with no Warlock in the crew is warned on Who summons? and may still leave it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	r.W.db.sizeAsked = true -- (2.9.0) the size card is answered: it has a Done of its own
	T.openDrive(r)
	local W, D = r.W, r.W.Driver
	W.Drive.SetOpt("chooseCaster", true)
	D.ShowScreen("wizard", 3) w:advance(1)
	local wz = D.ui.subs.wizard
	eq(wz.step, 3, "straight to who summons")
	ok(has(r, "No Warlock in your crew yet. Go Back and add your Warlock friend (or your own Warlock), then tick them here."), "the warning: " .. T.list(r:visibleTexts()):sub(1, 300)) -- Wizard.lua:662
	r:clickText("^Done$", { pattern = true }) w:advance(1)
	eq(#W.Drive.Summoners(), 0, "with nobody to summon")
	eq(D.CurrentScreen(), "console", "and leaves")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: SaveSummoners keeps a copy of the list it is given", function()
	local w, d, W, D, DR = setup()
	DR.SetOpt("chooseCaster", true)
	local order = { W.myKey }
	D.SaveSummoners(order)
	order[1] = "someone else"
	order[2] = "another"
	eq(#DR.Summoners(), 1, "the saved order has one") -- Wizard.lua:457-459
	eq(DR.Summoners()[1], W.myKey, "and it is still me")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.driver.wizard: a person row says what the offer is doing and offers the right button", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	local W = r.W
	local Mod, DR = W.Mod("UI.Driver.Wizard"), W.Drive
	local modes = {}
	for _, mode in ipairs({ "add", "mine", "member" }) do modes[mode] = Mod.People(r.env.UIParent, Mod, { "button", "switch" }) end
	local row
	local key = W.Key("Wanda Lock")
	local p = { name = "Wanda Lock", key = key, role = "lock" }
	local function paint(mode)
		local it = Mod.Person({ id = key }, p, mode, {})
		if mode == "member" then it.offer = Mod.Button(nil, "Remove", "remove") end -- (as the crew page has it)
		modes[mode]:Set({ it })
		row = modes[mode].list[1]
		return plain(row.sub:GetText()), row.btn and plain(row.btn.label:GetText())
	end
	DR.offers[key] = nil
	local sub, btn = paint("add")
	eq(sub, "Summons and clicks", "no offer: the role line") -- Wizard.lua:159
	eq(btn, "Add", "and Add") -- Wizard.lua:182
	DR.offers[key] = { name = "Wanda Lock", at = r.env.GetTime(), state = "waiting" }
	sub, btn = paint("add")
	eq(sub, "Waiting", "waiting") -- Wizard.lua:108
	eq(btn, "Ask again", "Ask again")
	DR.offers[key].state = "noapp"
	sub, btn = paint("add")
	eq(sub, "No answer? Press Add anyway.", "no answer names the button") -- Wizard.lua:106
	eq(btn, "Add anyway", "Add anyway")
	DR.offers[key].state = "no"
	sub = paint("add")
	eq(sub, "Said no", "said no") -- Wizard.lua:105
	DR.offers[key].state = "yes"
	sub = paint("add")
	eq(sub, "Joined", "joined") -- Wizard.lua:107
	DR.offers[key] = nil
	sub, btn = paint("member")
	eq(btn, "Remove", "a crew member's row offers Remove") -- Wizard.lua:185
	-- whom the page's big button takes along: words, and never a button or a tick beside them
	for _, state in ipairs({ "none", "waiting", "no", "noapp" }) do
		DR.offers[key] = state ~= "none" and { name = "Wanda Lock", at = r.env.GetTime(), state = state } or nil
		paint("mine")
		ok(not (row.toggle and row.toggle:IsShown()) and not (row.btn and row.btn:IsShown()), state .. ": neither a tick nor a button")
	end
	DR.offers[key] = nil
	T.clean(w)
end)
