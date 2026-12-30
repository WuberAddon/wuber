-- (2.9.15, 3.0.0) Clickers on trial accounts: their Wuber hears every message, and nothing they send ever leaves. Whoever stands in the
-- group is taken with one press and never asked again. One who is asked (by name, or an old crew member) gives no answer: the row
-- names the button that takes them in, that button stands beside it, and one press of it is enough: they count as clickers, and
-- nothing asks for them again, also after a /reload of either window. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BOB, CAM = "Ana Smith", "Bob Helper", "Cam Helper"
local SPOT = "Undercity"
local LINE = "No answer? Press Add anyway."

-- o.crew: who is on Ana's list from an evening before; o.later: they join the group only with w:group; o.page: "crew" or "wizard"
local function world(o)
	local w = T.newWorld()
	local mute = { [BOB] = true, [CAM] = true }
	local real = w.sendAddon
	local lost = { n = 0 }
	function w:sendAddon(client, ...)
		if mute[client.player.name] then lost.n = lost.n + 1 return 0 end
		return real(self, client, ...)
	end
	local ana = T.driver(w, ANA, { spot = SPOT })
	ana.crewRule = true -- (the harness: Open needs its three people, as in the game)
	for _, n in ipairs(o.crew or {}) do ana.W.Drive.SetCrewMember(n, "helper", true) end
	local bob = w:addClient(BOB, { spot = SPOT, class = "MAGE" })
	local cam = w:addClient(CAM, { spot = SPOT, class = "ROGUE" })
	if not o.later then w:group({ ANA, BOB, CAM }) end
	T.settle(w)
	T.openDrive(ana)
	ana.W.Driver.ShowScreen(o.page or "crew")
	w:advance(1)
	return w, ana, bob, cam, lost
end

-- that player's row on the open page: the row, its line, and the words of its buttons ("Remove" left out)
local function row(c, name)
	local s = c.W.Driver.ui.subs[c.W.Driver.CurrentScreen()]
	for _, list in ipairs({ s.members or false, s.others or false, s.people or false }) do
		for _, r in ipairs(list and list.list or {}) do
			if r:IsShown() and r.person and r.person.key == c.W.Key(name) and H.visible(r) then
				local words, press = {}, nil
				for _, b in ipairs({ r.again or false, r.btn or false }) do
					if b and H.visible(b) and b.label:GetText() ~= "Remove" then
						words[#words + 1] = b.label:GetText()
						press = press or b
					end
				end
				return r, r.sub:GetText(), table.concat(words, "+"), press
			end
		end
	end
end
local function press(w, c, name)
	local _, line, word, b = row(c, name)
	ok(b, name .. " has a button: " .. tostring(line) .. " " .. tostring(word))
	if b then c:clickOn(b) end
	w:advance(1)
end

local function settled(w, c, when)
	for _, page in ipairs({ "crew", "wizard" }) do
		c.W.Driver.ShowScreen(page)
		w:advance(1)
		for _, n in ipairs({ BOB, CAM }) do
			local r, line, word = row(c, n)
			ok(r, when .. ", " .. page .. ": " .. n .. " has a row")
			eq(word, "", when .. ", " .. page .. ": nothing left to press for " .. n)
			line = tostring(line)
			ok(not line:find("not linked", 1, true) and not line:find("No answer", 1, true), when .. ", " .. page .. ": " .. n .. "'s line says: " .. line)
		end
		eq(#c:findText("^Ask again$"), 0, when .. ", " .. page .. ": nothing asks again")
	end
	local D = c.W.Drive
	for _, n in ipairs({ BOB, CAM }) do eq(D.Unlinked(c.W.Key(n)), false, when .. ": " .. n .. " is not one who is not linked") end
	ok(not D.CrewShort(), when .. ": the two count for the clickers a summon needs")
end

-- from here on they are in: open, wait, reload both sides
local function staysSo(w, ana, bob)
	local D = ana.W.Drive
	for _, n in ipairs({ BOB, CAM }) do eq(D.CrewEntry(ana.W.Key(n)).role, "helper", n .. " is in as a clicker") end
	eq(D.PortalClickers(ana.W.myKey), 2, "both stand at the portal's place")
	settled(w, ana, "at once")
	eq(D.SetOpen(true) ~= false, true, "it opens")
	w:advance(2)
	ok(D.IsOpen(), "and is open")
	w:advance(400)
	settled(w, ana, "after 400 s")
	ana = w:reload(ana)
	ana.crewRule = true
	w:advance(30)
	T.openDrive(ana)
	settled(w, ana, "after the driver's /reload")
	bob = w:reload(bob)
	w:advance(400)
	settled(w, ana, "after a clicker's /reload")
end

test("trial clicker: two who stand in the group: one press each takes them in, whatever their game cannot send", function()
	local w, ana, bob, cam, lost = world({})
	local D = ana.W.Drive
	local opened, why = D.SetOpen(true)
	eq(opened, false, "nobody is in yet: Open is refused") eq(why, "crew", "for the crew")
	for _, n in ipairs({ BOB, CAM }) do
		local _, _, word = row(ana, n)
		eq(word, "Add", n)
		press(w, ana, n)
	end
	w:advance(3)
	ok(next(bob.W.Drive.pendingOffers), "Bob's window heard the question")
	for _, c in ipairs({ bob, cam }) do c.W.Drive.AnswerOffer(ANA, true) end
	w:advance(1)
	ok(lost.n > 0, "setup: their answers are lost")
	staysSo(w, ana, bob)
	T.clean(w)
end)

for _, page in ipairs({ "crew", "wizard" }) do
	test("trial clicker: two of an old crew who give no answer: the row names Add anyway, and one press of it takes each in (" .. page .. ")", function()
		local w, ana, bob, cam, lost = world({ crew = { BOB, CAM }, page = page })
		local D = ana.W.Drive
		ok(D.Unlinked(ana.W.Key(BOB)), "not a word from Bob: not linked")
		if page == "crew" then
			press(w, ana, BOB) press(w, ana, CAM)
		else -- (the setup's one button asks both, and opens: they count as before)
			ana:clickText("^Start$", { pattern = true })
			w:advance(1)
			ana.W.Driver.ShowScreen("wizard")
			w:advance(1)
		end
		for _, n in ipairs({ BOB, CAM }) do eq((D.offers[ana.W.Key(n)] or {}).state, "waiting", n .. " is asked") end
		for _, c in ipairs({ bob, cam }) do c.W.Drive.AnswerOffer(ANA, true) end
		ok(lost.n > 0, "setup: their answers are lost")
		w:advance(25)
		for _, n in ipairs({ BOB, CAM }) do
			local _, line, word = row(ana, n)
			eq(line, LINE, n)
			eq(word, "Add anyway", n .. ": the button the line names, and no other")
		end
		eq(#ana:findText("^Ask again$"), 0, "nothing offers to ask them again")
		local asked = D.offers[ana.W.Key(BOB)].at
		for _, n in ipairs({ BOB, CAM }) do press(w, ana, n) end
		eq(D.offers[ana.W.Key(BOB)].at, asked, "the press sends no other offer")
		staysSo(w, ana, bob)
		T.clean(w)
	end)
end

test("trial clicker: asked by name before they joined: the line names Add anyway only where that button is; in the group one press of Add takes them in", function()
	local w, ana, bob = world({ later = true })
	local D = ana.W.Drive
	local s = ana.W.Driver.ui.subs.crew
	for _, n in ipairs({ BOB, CAM }) do
		s.column:Reveal(s.adder)
		w:advance(0.5)
		ana:type(s.adder.field.edit, n, false)
		ana:clickOn(s.adder.add)
		w:advance(1)
	end
	w:advance(25)
	for _, n in ipairs({ BOB, CAM }) do
		local _, line, word = row(ana, n)
		eq(line, LINE, n .. ", not in the group") eq(word, "Add anyway", n)
	end
	w:group({ ANA, BOB, CAM })
	w:advance(3)
	-- in the group: the setup's big button takes both along, and on the Crew page they have "Add" like everybody who stands here
	ana.W.Driver.ShowScreen("wizard")
	w:advance(1)
	for _, n in ipairs({ BOB, CAM }) do
		local _, line, word = row(ana, n)
		eq(line, "No Wuber?", n .. ", in the setup") eq(word, "", n)
	end
	ana.W.Driver.ShowScreen("crew")
	w:advance(1)
	for _, n in ipairs({ BOB, CAM }) do
		local _, line, word = row(ana, n)
		eq(line, "No Wuber?", n .. ", in the group") eq(word, "Add", n)
		press(w, ana, n)
	end
	staysSo(w, ana, bob)
	T.clean(w)
end)

test("trial clicker: one whose Wuber is heard after all is asked, not taken for somebody without it", function()
	local w, ana = world({ crew = { BOB, CAM } })
	local D, k = ana.W.Drive, ana.W.Key(BOB)
	ana:clickText("^Ask again$", { pattern = true })
	w:advance(25)
	local _, line, word = row(ana, BOB)
	if word ~= "Add anyway" then _, line, word = row(ana, CAM) k = ana.W.Key(CAM) end
	eq(word, "Add anyway", "no answer: " .. tostring(line))
	D.apps[k] = { name = D.CrewEntry(k).name, version = "3.0.0", at = ana.env.GetTime() }
	D.Changed()
	ana.W.Driver.RefreshNow()
	w:advance(1)
	_, line, word = row(ana, D.CrewEntry(k).name)
	eq(line, "not linked yet") eq(word, "Ask again")
	T.clean(w)
end)
