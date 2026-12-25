-- (2.9.15) Clickers on trial accounts: their Wuber hears every message, and nothing they send ever leaves. The crew offer gets no
-- answer, the row names the button that takes them in, and one press of it is enough: they count as clickers, and the row never asks
-- for them again, also after a /reload of either window. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BOB, CAM = "Ana Smith", "Bob Helper", "Cam Helper"
local SPOT = "Undercity"
local LINE = "No answer. Trial account? Press Add anyway."

local function world()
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
	local bob = w:addClient(BOB, { spot = SPOT, class = "MAGE" })
	local cam = w:addClient(CAM, { spot = SPOT, class = "ROGUE" })
	w:group({ ANA, BOB, CAM })
	T.settle(w)
	T.openDrive(ana)
	ana.W.Driver.ShowScreen("crew")
	w:advance(1)
	return w, ana, bob, cam, lost
end

-- the Crew page's row of that name: its line and its button's word
local function row(c, name)
	local s = c.W.Driver.ui.subs.crew
	for _, list in pairs(s) do
		if type(list) == "table" and type(list.list) == "table" then
			for _, r in ipairs(list.list) do
				if type(r) == "table" and r.sub and r.btn and r.person and r.person.key == c.W.Key(name) and H.visible(r) then
					return r, r.sub:GetText(), H.visible(r.btn) and r.btn.label:GetText() or nil
				end
			end
		end
	end
end

local function settled(w, c, when)
	c.W.Driver.ShowScreen("crew")
	w:advance(1)
	for _, n in ipairs({ BOB, CAM }) do
		local r, line, btn = row(c, n)
		ok(r, when .. ": " .. n .. " has a row")
		eq(btn, "Remove", when .. ": " .. n .. "'s button")
		ok(not line:find("not linked", 1, true) and not line:find("No answer", 1, true), when .. ": " .. n .. "'s line says: " .. line)
		eq(c.W.Drive.NotLinked(c.W.Key(n)), false, when .. ": " .. n .. " is not one who is not linked")
	end
	eq(#c:findText("Ask again"), 0, when .. ": nothing asks again")
end

test("trial clicker: no answer comes, the row names Add anyway, one press each takes both in and they count", function()
	local w, ana, bob, cam, lost = world()
	local D = ana.W.Drive
	for _, n in ipairs({ BOB, CAM }) do
		ana:clickOn((row(ana, n)).btn)
		w:advance(1)
	end
	eq(D.offers[ana.W.Key(BOB)].state, "waiting", "Bob is asked")
	ok(bob.W.Drive.pendingOffers and next(bob.W.Drive.pendingOffers), "Bob's window heard the offer")
	for _, c in ipairs({ bob, cam }) do c.W.Drive.AnswerOffer(ANA, true) end
	ok(lost.n > 0, "setup: their answers are lost")
	w:advance(15)
	local _, line, btn = row(ana, BOB)
	eq(btn, "Ask again", "before the 20 s: " .. line)
	w:advance(10)
	for _, n in ipairs({ BOB, CAM }) do
		_, line, btn = row(ana, n)
		eq(line, LINE, n)
		eq(btn, "Add anyway", n)
	end
	ok(D.CrewShort(), "nobody is in yet: too few to open")
	local opened, why = D.SetOpen(true)
	eq(opened, false, "Open is refused")
	eq(why, "crew", "for the crew")
	for _, n in ipairs({ BOB, CAM }) do
		ana:clickOn((row(ana, n)).btn)
		w:advance(1)
		eq(D.CrewEntry(ana.W.Key(n)).role, "helper", n .. " is in as a clicker")
	end
	ok(not D.CrewShort(), "the two count for the clickers a summon needs")
	eq(D.PortalClickers(ana.W.myKey), 2, "both stand at the portal's place")
	eq(D.SetOpen(true) ~= false, true, "it opens")
	w:advance(2)
	ok(D.IsOpen(), "and is open")
	settled(w, ana, "at once")
	w:advance(400)
	settled(w, ana, "after 400 s")
	ana = w:reload(ana)
	ana.crewRule = true
	w:advance(30)
	T.openDrive(ana)
	settled(w, ana, "after the driver's /reload")
	ok(not ana.W.Drive.CrewShort(), "they still count after the /reload")
	bob = w:reload(bob)
	w:advance(400)
	settled(w, ana, "after a clicker's /reload")
	ok(not ana.W.Drive.CrewShort(), "and still count")
	T.clean(w)
end)
