local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

test("r47 d6: C56r-2 the setup's big button saves a Warlock without Wuber as a helper, so 'Who summons?' cannot list him", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	w:addBot("Wanda Lock", { spot = "Ratchet", class = "WARLOCK" })
	w:addBot("Mia Mage", { spot = "Ratchet", class = "MAGE" })
	w:group({ T.ANITA, "Wanda Lock", "Mia Mage" })
	T.settle(w)
	T.openDrive(d)
	d.W.Driver.ShowScreen("wizard") w:advance(1)
	ok(#d:findText("Summons and clicks") > 0, "control: the row says Wanda summons and clicks (a Warlock)")
	d:clickText("^Start$", { pattern = true }) w:advance(1)
	local DR = d.W.Drive
	local m = DR.CrewEntry("wanda lock")
	ok(m, "control: Wanda is in the crew")
	eq(m.role, "lock", "a Warlock taken along is saved as a summoner, not a helper")
	eq(DR.CrewEntry("mia mage").role, "helper", "a Mage clicks")
	DR.SetOpt("chooseCaster", true)
	d.W.Driver.ShowScreen("wizard", 3) w:advance(1)
	ok(#d:findText("Who summons%?") > 0, "control: Who summons? is open")
	ok(#d:findText("no Wuber") > 0, "it lists Wanda as a summoner without Wuber: " .. T.list(d:visibleTexts()):sub(-250))
	T.clean(w)
end)

test("r47 d6: C56r-3 Crew screen 'Add' on a Warlock without Wuber saves a helper, so she cannot be a summoner", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	w:addBot("Wanda Lock", { spot = "Ratchet", class = "WARLOCK" })
	w:group({ T.ANITA, "Wanda Lock" })
	T.settle(w)
	T.openDrive(d)
	d.W.Driver.ShowScreen("crew") w:advance(1)
	ok(#d:findText("In your group") > 0, "control: Wanda is listed under IN YOUR GROUP: " .. T.list(d:visibleTexts()):sub(-200))
	local function topmost(pat)
		local best
		for _, fs in ipairs(d:findText(pat, true)) do
			if H.visible(fs) and (not best or fs:GetTop() > best:GetTop()) then best = fs end
		end
		return best
	end
	d:clickOn(topmost("^Add$")) w:advance(1)
	local DR = d.W.Drive
	local m
	for _, c in ipairs(DR.Crew()) do if not c.me then m = c end end
	ok(m, "control: Wanda is in the crew")
	eq(m.role, "lock", "Wanda is a Warlock: the crew keeps her as a helper, not a summoner")
	T.clean(w)
end)

-- (3.0.0: no toggles any more; a row's own button is there only for somebody who may be a rider, and must stay with that player)
test("r47 d6: C56r-8 a row's button sticks to the row frame, so it stands beside somebody else when the rows change places", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	w:addBot("Alder Mage", { spot = "Ratchet", class = "MAGE" })
	local birch = w:addClient("Birch Lock", { spot = "Ratchet", class = "WARLOCK", shards = 10, money = 100000 })
	w:addBot("Cedar Mage", { spot = "Ratchet", class = "MAGE" })
	T.settle(w)
	d.W.Drive.HeardClosed("alder mage", "wtb summon to org", false) -- Alder asked for a ride
	w:group({ T.ANITA, "Alder Mage", "Birch Lock", "Cedar Mage" })
	w:advance(2)
	T.openDrive(d)
	d.W.Driver.ShowScreen("wizard") w:advance(1)
	local pool = d.W.Driver.ui.subs.wizard.people
	local function rowOf(name)
		for i, r in ipairs(pool.list) do if r:IsShown() and r.person and r.person.name == name then return r, i end end
	end
	local function button(name) local r = rowOf(name) return r.btn ~= nil and r.btn:IsShown() end
	ok(button("Alder Mage") and not button("Birch Lock") and not button("Cedar Mage"), "control: only Alder has a button of their own")
	local _, before = rowOf("Birch Lock")
	ok(d.W.Drive.OfferCrew("Birch Lock")) w:advance(3)
	birch.W.Drive.AnswerOffer(T.ANITA, true) w:advance(4) -- Birch says Yes
	ok(d.W.Drive.CrewEntry("birch lock"), "control: Birch is in the crew")
	local _, after = rowOf("Birch Lock")
	ok(before and after, "control: Birch is still on the page")
	ok(button("Alder Mage"), "Alder still has it") ok(not button("Birch Lock") and not button("Cedar Mage"), "and nobody else")
	T.clean(w)
end)

test("r47 d6: C56r-9 typing your own name in 'Add by name' lists you as someone to add", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	w:addBot("Mia Mage", { spot = "Ratchet", class = "MAGE" })
	w:group({ T.ANITA, "Mia Mage" })
	T.settle(w)
	T.openDrive(d)
	d.W.Driver.ShowScreen("crew") w:advance(1)
	local sc = d.W.Driver.ui.subs.crew
	local function listed(name)
		for _, r in ipairs(sc.others.list) do if r:IsShown() and r.person and r.person.name == name then return r end end
	end
	ok(listed("Mia Mage"), "control: the groupmate is listed")
	d:type(sc.adder.field.edit, T.ANITA, false) -- (a name is two words now, so it reaches the offer, which refuses it; one send: the click)
	d:click(sc.adder.add) w:advance(1)
	ok(#d:findText("Couldn't send the offer") + #d:findText("isn't a player's name") > 0, "control: the offer to yourself is refused (toast)")
	local me = listed(T.ANITA)
	ok(me == nil, "the player typed their own name: the refused offer still puts '" .. T.ANITA .. "' in the list")
	T.clean(w)
end)

test("r47 d6: C56r-10 Crew 'Add by name' keeps a junk or refused name in IN YOUR GROUP for good", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	w:addBot("Mia Mage", { spot = "Ratchet", class = "MAGE" })
	w:group({ T.ANITA, "Mia Mage" })
	T.settle(w)
	T.openDrive(d)
	d.W.Driver.ShowScreen("crew") w:advance(1)
	local sc = d.W.Driver.ui.subs.crew
	ok(d.W.Key("Mia Mage") ~= nil, "control: a real name has a key")
	local function count()
		local n = 0
		for _, r in ipairs(sc.others.list) do if r:IsShown() and r.person then n = n + 1 end end
		return n
	end
	eq(count(), 1, "control: only the groupmate is under In your group")
	ok(d.W.Key("---") == nil, "control: the junk name '---' has no key")
	d:type(sc.adder.field.edit, "---")
	d:click(sc.adder.add) w:advance(1)
	ok(#d:findText("isn't a player's name") > 0, "control: the offer is refused (toast)")
	eq(count(), 1, "the player typed '---': the refused name now sits under IN YOUR GROUP as a second person (with an Add button) for the rest of the session")
	T.clean(w)
end)

