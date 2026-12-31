-- 3.0.4: "Clicker" on the row of somebody who came into the group by the driver's own invite and never asked for a ride: one click, and
-- they are off the rider list, owe nothing and are in the crew (DR.CanBeClicker, DR.MakeClicker, DR.UndoClicker in Drive/Service.lua; the
-- button in UI/Driver/Rows.lua). Never on a rider who asked, booked, paid or was summoned.
-- lua5.1 tests/run.lua --files=v304/clicker_button_test
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANA, BEA, BOB, DAN, EVE, FAY = "Ana Smith", "Bea Jones", "Bob Helper", "Dan Miller", "Eve Moss", "Fay Reed"
local SPOT, FAR = "Undercity", "Orgrimmar"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

-- Ana drives, Bob clicks. o.bea: Bea's window is in the crew too; o.wuber: Eve runs Wuber; o.class: Eve's; o.near: Eve stands beside Ana;
-- o.crew: more names on Ana's crew list; o.lead: Bea leads the group
local function start(o)
	o = o or {}
	local w = H.NewWorld({})
	w.helperEvents = false
	local function saved(me)
		local crew = { { name = BOB, role = "helper", app = false } }
		if o.bea then table.insert(crew, 1, { name = me == ANA and BEA or ANA, role = "lock", app = true }) end
		for _, n in ipairs(o.crew or {}) do crew[#crew + 1] = { name = n, role = "helper", app = false } end
		return { Wuber = { chars = { [key(me)] = { captain = me == ANA and "" or ANA, wizard = true, crew = crew } } } }
	end
	local function client(n) return w:addClient(n, { spot = SPOT, class = "WARLOCK", shards = 10, saved = saved(n) }) end
	local a = client(ANA)
	local b = o.bea and client(BEA) or nil
	w:addBot(BOB, { spot = SPOT, class = "MAGE" })
	if not o.bea then w:addBot("Cam Helper", { spot = SPOT, class = "MAGE" }) end
	local e
	if o.wuber then
		e = w:addClient(EVE, { spot = o.near and SPOT or FAR, class = o.class or "ROGUE" })
		e.W.Char().frontDoor = true
	else
		w:addBot(EVE, { spot = o.near and SPOT or FAR, class = o.class or "ROGUE", acceptsInvites = true, money = 1000000 })
	end
	for _, n in ipairs({ DAN, FAY }) do w:addBot(n, { spot = FAR, class = "ROGUE", acceptsInvites = true, money = 1000000 }) end
	if not o.bea then a.W.Char().crew[2] = { name = "Cam Helper", role = "helper", app = false } end
	w:group(o.bea and (o.lead and { BEA, ANA, BOB } or { ANA, BEA, BOB }) or { ANA, BOB, "Cam Helper" })
	w:advance(3)
	local s = { w = w, a = a, b = b, e = e, W = a.W, DR = a.W.Drive }
	a.W.db.holdTip = true
	a.W.SetAdvanced(o.advanced == true)
	ok(s.DR.SetOpen(true), "control: open")
	w:advance(5)
	a.W.UI.ShowDrive("console")
	w:advance(2)
	return s
end
-- a /reload of Ana's window ("a") or Bea's ("b")
local function reload(s, which)
	s[which] = s.w:reload(s[which])
	s.w:advance(8)
	s.W, s.DR = s.a.W, s.a.W.Drive
	s[which].W.UI.ShowDrive("console")
	s.w:advance(1)
end
local function cust(c, name) return c.W.Drive.customers[key(name)] end
-- the driver's own invite, by the game's menu
local function invite(s, name, from)
	s.w:invite(from or s.a, name)
	s.w:advance(1)
	if s.e and name == EVE then s.e.env.AcceptGroup() end
	s.w:advance(3)
	ok(s.w:player(name).group ~= nil, "control: " .. name .. " is in the group")
end
local function rowOf(s, name)
	s.W.Driver.RefreshNow()
	for _, r in ipairs(s.W.Driver.ui.console.rows) do
		if r:IsShown() and r.c and r.c.key == key(name) then return r end
	end
end
local function has(s, name)
	local r = rowOf(s, name)
	return r ~= nil and r.clickBtn ~= nil and H.visible(r.clickBtn)
end
local function press(s, name, button)
	local r = rowOf(s, name)
	ok(r, name .. " has a row")
	ok(r.clickBtn and H.visible(r.clickBtn), name .. "'s row has the button")
	if not s.a:onScreen(r.clickBtn) then s.a:scrollIntoView(r.clickBtn) end
	eq(s.a:topAt(r.clickBtn), r.clickBtn, "and nothing lies over it")
	s.w:advance(0.6) -- (read, then clicked)
	s.a:clickOn(r.clickBtn, button)
end
local function says(s)
	s.DR.Button.Refresh()
	return (tostring(s.a.env.WuberDriveButton.title:GetText()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
local function isClicker(s, name, what)
	eq(cust(s.a, name), nil, what .. ": off the rider list")
	ok(s.DR.CrewEntry(key(name)), what .. ": in the crew")
	eq(s.DR.CrewEntry(key(name)).role, "helper", what .. ": as a clicker")
	eq(s.DR.owing[key(name)], nil, what .. ": owes nothing")
	eq(rowOf(s, name), nil, what .. ": no row of theirs")
	eq(says(s):find(name:match("^%a+"), 1, true), nil, what .. ": the big button wants nothing of them: " .. says(s))
end
local function toast(s)
	for _, t in ipairs(s.W.UI.ToastFrames()) do if t.message:find("added as a clicker", 1, true) then return t end end
end
local function clean(s)
	eq(#(s.w.violations or {}), 0, "no rule of the game is broken: " .. tostring((s.w.violations or {})[1]))
	T.clean(s.w)
end

test("v304 clicker: invited by hand, in Simple: one click on the row, and they are a clicker who owes nothing", function()
	local s = start()
	invite(s, EVE)
	eq(cust(s.a, EVE).state, "joined", "control: listed as a rider")
	ok(cust(s.a, EVE).price > 0, "control: with a fare")
	local r = rowOf(s, EVE)
	ok(has(s, EVE), "the button is there")
	eq(r.clickBtn.label:GetText(), "Clicker")
	local menus, real = 0, s.W.Driver.OpenMenu
	s.W.Driver.OpenMenu = function(...) menus = menus + 1 return real(...) end -- stub: counted only
	press(s, EVE)
	isClicker(s, EVE, "at once")
	eq(menus, 0, "no menu and no question")
	local t = toast(s)
	ok(t and t.message == "Eve added as a clicker", "a line says so: " .. tostring(t and t.message))
	s.w:advance(90)
	isClicker(s, EVE, "later")
	eq(#s.w:whispersTo(EVE), 0, "they are told no price")
	s.w:leave(EVE)
	s.w:advance(5)
	invite(s, EVE)
	isClicker(s, EVE, "after they left and came back")
	clean(s)
end)

test("v304 clicker: standing by the portal already (\"is here\"): the button too", function()
	local s = start({ near = true })
	invite(s, EVE)
	s.w:advance(3)
	eq(cust(s.a, EVE).walked, true, "control: here, no ride")
	local before = s.DR.CrewHere()
	press(s, EVE)
	isClicker(s, EVE, "here")
	eq(s.DR.CrewHere(), before + 1, "and counts as one of the crew")
	clean(s)
end)

test("v304 clicker: they came with a rider: the button stands beside Add rider", function()
	local s = start()
	s.DR.Request(DAN, "manual")
	s.w:advance(8)
	eq(cust(s.a, DAN).state, "joined", "control: Dan waits")
	invite(s, EVE)
	eq(cust(s.a, EVE).cameWith, DAN, "control: came with Dan")
	ok(rowOf(s, EVE).addBtn:IsShown(), "Add rider is still there")
	press(s, EVE)
	isClicker(s, EVE, "a friend")
	eq(cust(s.a, DAN).state, "joined", "Dan is still a rider")
	ok(not has(s, DAN), "and has no such button")
	clean(s)
end)

test("v304 clicker: never on a rider who asked, whispered, was summoned, offers gold or was given the ride", function()
	local s = start()
	invite(s, EVE)
	local c, DR = cust(s.a, EVE), s.DR
	ok(has(s, EVE), "control: the button is there")
	-- one fact at a time
	local function with(field, v, what)
		local was = c[field]
		c[field] = v
		ok(not has(s, EVE), what)
		eq((DR.MakeClicker(c)), false, what .. ": nor by the click")
		ok(cust(s.a, EVE) == c, what .. ": still a rider")
		c[field] = was
		ok(has(s, EVE), "control: there again after " .. what)
	end
	with("wuberRide", "r1", "booked")
	with("paid", 100, "paid")
	with("prepaid", true, "paid before the summon")
	with("tries", 1, "a summon was cast")
	with("caster", key(ANA), "being summoned")
	with("calledAt", 1, "a Warlock was asked to summon them")
	with("gifted", true, "a gift")
	with("source", "whisper", "they whispered")
	with("source", "manual", "put on the list by the driver")
	with("state", "summoning", "on the way")
	with("state", "waiting", "with the summon on their screen")
	with("state", "arrived", "landed")
	with("byCrew", true, "a rider of another crew window")
	DR.trade = { key = c.key, rider = c.name, money = 5000 }
	ok(not has(s, EVE), "gold in the open trade")
	DR.trade = nil
	local mode = DR.Mode
	DR.Mode = function() return "raid" end -- stub: raid summons
	eq(DR.CanBeClicker(c), false, "raid summons")
	DR.Mode = mode
	clean(s)
end)

for _, words in ipairs({ "can I get a summon pls", "how much?", "uc" }) do
	test("v304 clicker: a whisper that asks takes the button away for good: " .. words, function()
		local s = start()
		invite(s, EVE)
		local r = rowOf(s, EVE)
		ok(has(s, EVE), "control: the button is there")
		s.w:advance(1)
		s.w:botWhisper(EVE, s.a, words)
		s.a:click(r.clickBtn) -- direct-click: in the same moment, on the row as it is still drawn, before anything is painted again
		s.w:advance(1)
		ok(cust(s.a, EVE), "a click in that moment takes nobody")
		ok(not has(s, EVE), "no button")
		s.w:botWhisper(EVE, s.a, "ty")
		s.w:advance(1)
		ok(not has(s, EVE), "nor after a word that asks nothing")
		reload(s, "a")
		ok(cust(s.a, EVE), "control: still a rider after a /reload")
		ok(not has(s, EVE), "nor after a /reload")
		eq(s.DR.CrewEntry(key(EVE)), nil, "nobody was taken")
		clean(s)
	end)
end

test("v304 clicker: a word that asks nothing leaves the button", function()
	local s = start()
	invite(s, EVE)
	s.w:botWhisper(EVE, s.a, "hi, where do you want me")
	s.w:advance(1)
	ok(has(s, EVE), "the button is there")
	press(s, EVE)
	isClicker(s, EVE, "after a hello")
	clean(s)
end)

test("v304 clicker: over a /reload they stay a clicker, and a rider invited by hand keeps the button", function()
	local s = start()
	invite(s, EVE)
	press(s, EVE)
	invite(s, FAY)
	ok(has(s, FAY), "control: Fay has the button")
	reload(s, "a")
	isClicker(s, EVE, "after the /reload")
	press(s, FAY)
	isClicker(s, FAY, "Fay")
	clean(s)
end)

test("v304 clicker: in a fight the click works, and the big button does not summon them after it", function()
	local s = start()
	invite(s, EVE)
	ok(says(s):find("Summon Eve", 1, true), "control: she would be summoned: " .. says(s))
	s.w:enterCombat(s.a)
	s.w:advance(1)
	press(s, EVE)
	eq(cust(s.a, EVE), nil, "off the list in the fight")
	ok(s.DR.CrewEntry(key(EVE)), "in the crew in the fight")
	local casts = s.w.casts
	s.a:clickOn(s.a.env.WuberDriveButton)
	s.w:advance(1)
	eq(s.w.casts, casts, "a click on the big button in the fight summons nobody")
	s.w:leaveCombat(s.a)
	s.w:advance(1)
	isClicker(s, EVE, "after the fight")
	s.a:clickOn(s.a.env.WuberDriveButton)
	s.w:advance(1)
	eq(#s.w:whispersTo(EVE), 0, "and greets her not")
	clean(s)
end)

for _, lead in ipairs({ false, true }) do
	test("v304 clicker: the crew's other window agrees" .. (lead and ", also when it leads the group" or ""), function()
		local s = start({ bea = true, lead = lead })
		s.b.W.UI.ShowDrive("console")
		invite(s, EVE, lead and s.b or s.a)
		s.w:advance(2)
		ok(cust(s.a, EVE), "control: a rider in Ana's window")
		if s.b.W.Drive.customers[key(EVE)] then eq(s.b.W.Drive.CanBeClicker(cust(s.b, EVE)), false, "the button is the captain's: a crew window has none") end
		press(s, EVE)
		s.w:advance(3)
		isClicker(s, EVE, "Ana")
		eq(cust(s.b, EVE), nil, "off Bea's list")
		ok(s.b.W.Drive.CrewEntry(key(EVE)), "and in the crew there")
		s.w:advance(60)
		eq(cust(s.b, EVE), nil, "and stays off it")
		eq(cust(s.a, EVE), nil, "on both")
		reload(s, "b")
		eq(cust(s.b, EVE), nil, "also after Bea's /reload")
		clean(s)
	end)
end

test("v304 clicker: a Warlock is taken by the rules for Warlocks", function()
	local s = start({ class = "WARLOCK" })
	invite(s, EVE)
	press(s, EVE)
	local m = s.DR.CrewEntry(key(EVE))
	ok(m and m.role == "lock", "in the crew as a Warlock")
	eq(cust(s.a, EVE), nil, "and no rider")
	-- the same as with the Crew page's own "Add"
	local s2 = start({ class = "WARLOCK" })
	invite(s2, EVE)
	ok(s2.DR.TakeHelper(key(EVE)), "control: taken on the Crew page")
	eq(table.concat(s.DR.CastOrder(), ","), table.concat(s2.DR.CastOrder(), ","), "the same turns to summon")
	eq(m.role, s2.DR.CrewEntry(key(EVE)).role, "the same place in the crew")
	eq(m.app, s2.DR.CrewEntry(key(EVE)).app, "the same standing")
	clean(s) clean(s2)
end)

test("v304 clicker: who has Wuber gets one Yes card by itself, and their Yes makes them a full member", function()
	local s = start({ wuber = true })
	invite(s, EVE)
	press(s, EVE)
	s.w:advance(3)
	local offers = 0
	for _ in pairs(s.e.W.Drive.pendingOffers) do offers = offers + 1 end
	eq(offers, 1, "one card")
	isClicker(s, EVE, "before their Yes")
	ok(s.e.W.Drive.AnswerOffer(ANA, true), "Eve says Yes")
	s.w:advance(3)
	eq(s.DR.CrewEntry(key(EVE)).app, true, "linked")
	isClicker(s, EVE, "after their Yes")
	clean(s)
end)

test("v304 clicker: a full crew makes room", function()
	local s = start({ crew = { "Ida One", "Ida Two", "Ida Three", "Ida Four", "Ida Five", "Ida Six", "Ida Seven" } })
	s.W.Char().crew[2] = { name = "Cam Helper", role = "helper", app = false }
	eq(#s.W.Char().crew, 8, "control: full")
	invite(s, EVE)
	press(s, EVE)
	isClicker(s, EVE, "full crew")
	eq(#s.W.Char().crew, 8, "still eight")
	ok(s.DR.CrewEntry(key(BOB)), "nobody who is here had to go")
	clean(s)
end)

test("v304 clicker: a wrong click: Undo makes them a rider with the fare again, in every crew window", function()
	local s = start({ bea = true })
	invite(s, EVE)
	s.w:advance(2)
	local price = cust(s.a, EVE).price
	press(s, EVE)
	s.w:advance(2)
	isClicker(s, EVE, "control")
	ok(toast(s), "control: the note is up")
	local undo
	for _, f in ipairs(s.a.frames) do
		local st = H.state[f]
		if st and st.otype == "Button" and H.visible(f) and f.label and f.label.GetText and f.label:GetText() == "Undo" then undo = f end
	end
	ok(undo, "the note has Undo")
	s.a:clickOn(undo)
	s.w:advance(2)
	local c = cust(s.a, EVE)
	eq(c and c.state, "joined", "a rider again")
	eq(c.price, price, "for the same fare")
	eq(s.DR.CrewEntry(key(EVE)), nil, "and not in the crew")
	eq(s.DR.WasCrew(key(EVE)), false, "nor remembered as one of it: who leaves without paying is no friend of the crew")
	eq(cust(s.b, EVE) and cust(s.b, EVE).state, "joined", "Bea's window lists her too")
	eq(s.b.W.Drive.CrewEntry(key(EVE)), nil, "and has her in the crew no more")
	ok(has(s, EVE), "the button is back")
	ok(says(s):find("Summon Eve", 1, true), "the big button offers her summon: " .. says(s))
	clean(s)
end)

test("v304 clicker: Undo puts back a friend who came along as one, and does nothing for who has left", function()
	local s = start()
	s.DR.Request(DAN, "manual")
	s.w:advance(8)
	invite(s, EVE)
	local c = cust(s.a, EVE)
	ok(s.DR.MakeClicker(c), "taken")
	eq(s.DR.UndoClicker(c), true, "taken back")
	eq(cust(s.a, EVE) and cust(s.a, EVE).cameWith, DAN, "came with Dan, as before")
	ok(s.DR.MakeClicker(cust(s.a, EVE)), "taken again")
	s.w:leave(EVE)
	s.w:advance(3)
	eq(s.DR.UndoClicker(c), true, "undone though they are gone")
	eq(s.DR.CrewEntry(key(EVE)), nil, "out of the crew")
	eq(cust(s.a, EVE), nil, "and no row for somebody who is not there")
	eq(s.DR.UndoClicker(c), false, "a second Undo does nothing")
	clean(s)
end)

test("v304 clicker: the Crew page's Remove is the way back later", function()
	local s = start()
	invite(s, EVE)
	press(s, EVE)
	s.w:advance(30)
	ok(s.W.Mod("UI.Driver.Crew").Acts.remove({ key = key(EVE), name = EVE }), "removed on the Crew page")
	s.w:advance(5)
	eq(cust(s.a, EVE) and cust(s.a, EVE).state, "joined", "a rider again")
	clean(s)
end)

test("v304 clicker: in the small console the button stands under Options, clear of the gift and of the words, in every language", function()
	for _, loc in ipairs({ "enUS", "deDE", "esES", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local w = H.NewWorld({})
		local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, locale = loc })
		w:advance(2)
		local D, DR = a.W.Driver, a.W.Drive
		DR.CanBeClicker = function() return true end -- stub: the look only
		DR.CanGift = DR.CanBeClicker -- stub: with the gift on the row
		local host = a.env.CreateFrame("Frame", nil, a.env.UIParent)
		host:SetSize(400, 100)
		host:SetPoint("CENTER")
		local r = D.Row(host, 284)
		r:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
		for _, state in ipairs({ "joined", "arrived" }) do
			D.PaintRow(r, { name = EVE, key = key(EVE), state = state, walked = state == "arrived" or nil, source = "group", at = 1, price = 10000, paid = 0, order = 1 })
			local what = loc .. ", " .. state
			ok(H.visible(r.clickBtn) and H.visible(r.give), what .. ": control: the button and the gift")
			local B, G, O, R = H.rect(r.clickBtn), H.rect(r.give), H.rect(r.more), H.rect(r)
			ok(math.abs(B.l + B.w - O.l - O.w) < 0.6, what .. ": it ends where Options ends")
			ok(B.b + B.h <= O.b, what .. ": under Options")
			ok(B.l >= G.l + G.w or B.b + B.h <= G.b, what .. ": clear of the gift")
			ok(B.b >= R.b + 1, what .. ": inside the row")
			ok(B.b + B.h <= H.rect(r.what).b or H.rect(r.what).l + r.what:GetStringWidth() <= B.l, what .. ": clear of the words")
			ok(not r.clickBtn.label:IsTruncated(), what .. ": its word is whole")
		end
	end
end)

test("v304 clicker: a double click takes one person, a right click nobody", function()
	local s = start()
	invite(s, EVE)
	invite(s, FAY)
	ok(has(s, EVE) and has(s, FAY), "control: both have the button")
	press(s, EVE, "RightButton")
	ok(cust(s.a, EVE), "a right click takes nobody")
	press(s, EVE)
	local b = H.rect(rowOf(s, FAY).clickBtn)
	s.a:clickAt(b.l + b.w / 2, b.b + b.h / 2) -- (the second click of the double click, wherever Fay stands now)
	eq(cust(s.a, EVE), nil, "Eve is taken")
	ok(cust(s.a, FAY), "Fay, who moved under the mouse, is not")
	clean(s)
end)
