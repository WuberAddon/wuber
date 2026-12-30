local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v292 pi Eats.Mage: heardAsk does not consume answer gap when beacon send fails", function()
	local w = T.newWorld()
	local m = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "MAGE" })
	local b = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(5)

	T.settle(w)

	local Em = m.W.Eats
	local realSend = Em.SendBeacon
	local allowSend = true
	local attempts = 0
	local sent = 0
	Em.SendBeacon = function(payload)
		if payload.on then
			attempts = attempts + 1
			if not allowSend then return false end
		end
		local okSend = realSend(payload)
		if payload.on and okSend then sent = sent + 1 end
		return okSend
	end

	ok(Em.SignUp(), "mage signs up")
	ok(Em.SetDelivering(true), "mage starts delivering")
	eq(attempts, 1, "initial beacon sent")
	w:advance(Em.EATS.ASK_ANSWER_GAP + 1) -- (3.0.0: the gap counts from her last word on the channel, whatever it was for)

	local mod = m.W.Mod("Eats.Mage")
	local ask = { faction = m.W.Faction() }
	local sender = { key = b.W.Key("Testchar"), name = "Testchar" }

	-- First ask arrives while beacon sending fails (off-network)
	allowSend = false
	attempts, sent = 0, 0
	mod.heardAsk(ask, sender)
	eq(attempts, 1, "mage attempted to answer the first ask")
	eq(sent, 0, "first ask beacon failed to send")

	-- Beacon sending recovers inside ASK_ANSWER_GAP; second ask arrives
	allowSend = true
	attempts, sent = 0, 0
	mod.heardAsk(ask, sender)
	eq(attempts, 1, "mage answers the second ask since the first beacon failed to send")
	eq(sent, 1, "second ask beacon succeeded")

	-- Successful answer now consumes ASK_ANSWER_GAP
	attempts, sent = 0, 0
	mod.heardAsk(ask, sender)
	eq(attempts, 0, "third ask inside ASK_ANSWER_GAP is suppressed after a successful answer")
	T.clean(w)
end)
