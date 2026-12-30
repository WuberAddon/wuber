local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

test("r30 P HUNT-05: the passphrase line goes back up when the PvP warning card goes away", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	local ANA = "Ana Smith"
	r.W.ride = { id = "r30p", driver = ANA, driverKey = key(ANA), dest = "Ratchet", price = 5000, state = "ingroup", showPass = true,
		at = r.env.GetTime(), position = 2, eta = 50, ritual = { danger = 3 } }
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(3)
	local s = r.W.UI.state.screens.found
	ok(H.visible(s.alert) and H.visible(s.queue), "control: card and queue line both show")
	ok(H.visible(s.pass), "control: the passphrase line shows")
	-- (3.0.0: one column places them) what stands under the driver, in its order, nothing on anything
	local function under(a, b) return b:GetTop() <= a:GetBottom() + 0.5 end
	local function gap() return s.queue:GetBottom() - s.pass:GetTop() end
	ok(under(s.alert, s.card) and under(s.card, s.queue) and under(s.queue, s.pass), "card, driver, queue line, passphrase: one under the other")
	local was = gap()
	-- the danger goes away: the card hides, the queue line stays
	r.W.ride.ritual = { danger = 0 }
	r.W.Fire("RIDE")
	w:advance(3)
	ok(not H.visible(s.alert), "control: the card is gone")
	ok(H.visible(s.queue), "control: the queue line is still up")
	ok(under(s.queue, s.pass) and math.abs(gap() - was) < 0.6, "card gone: the passphrase line is still right under the queue line")
	local high = s.card:GetBottom() - s.pass:GetTop()
	-- card up, queue line gone
	r.W.ride.ritual = { danger = 3 }
	r.W.ride.position = nil
	r.W.Fire("RIDE")
	w:advance(3)
	ok(H.visible(s.alert), "control: the card is up again")
	ok(not H.visible(s.queue), "control: the queue line is gone")
	ok(under(s.card, s.pass) and s.card:GetBottom() - s.pass:GetTop() < high - 10, "no queue line: the passphrase line has moved up to the driver")
	T.clean(w)
end)
