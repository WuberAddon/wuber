-- Clicker toast (2.6.4 step 05d): a player who pressed "I can click" in the last 30 minutes gets one quiet toast
-- when a Warlock's ask for clickers is heard: "Mia needs a clicker. [Click for her]". Limits: at most once in 10
-- minutes and three an hour (saved across /reload); never in a fight, an instance or on a ride.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local MIA, BEA, CAL, DAN = "Mia Warlock", "Bea Jones", "Cal Brown", "Dan Clicker"
local ZOE, EVA, FAY = "Zoe Lock", "Eva Lock", "Fay Lock"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function makeWarlock(w, name)
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local chars = { [key(name)] = { captain = "", wizard = true, crew = crew } }
	local c = w:addClient(name, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } } })
	c.crewRule = true
	return c
end

local function setup(opts)
	opts = opts or {}
	local w = T.newWorld()
	local mia = makeWarlock(w, MIA)
	local locks = { mia }
	for _, n in ipairs(opts.extraLocks or {}) do
		locks[#locks + 1] = makeWarlock(w, n)
	end
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group({ MIA, BEA })
	w:advance(2)
	-- Capture any shown toast frame so the test can inspect it and click its real button with d:clickOn().
	local captured = {}
	local origToast = d.W.UI.Toast
	d.W.UI.Toast = function(text, kind, onClick, direct, button)
		local t = origToast(text, kind, onClick, direct, button)
		if t then captured[#captured + 1] = { text = text, kind = kind, frame = t } end
		return t
	end
	return w, mia, d, captured, locks
end

local function offersSent(w, from, to)
	local out = {}
	for _, e in ipairs(T.msgs(w, "H", from, "WHISPER")) do
		local f = T.fields(e)
		if f[3] == "O" and (not to or e.target == to) then out[#out + 1] = f end
	end
	return out
end

test("clicker toast: I can click hears ask, shows quiet toast, and Click for her sends offer", function()
	local w, mia, d, captured = setup()
	eq(d.W.Clickers.Available(true), true, "Dan says I can click")
	w:advance(1)
	mia.W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 1, "one toast shown")
	eq(captured[1].kind, "ask", "quiet ask toast kind")
	eq(captured[1].text, "Mia needs a clicker.", "toast text names the Warlock")
	ok(d.W.UI.ToastShowing(), "toast is on screen")
	local t = captured[1].frame
	ok(t and t.action and t.action:IsShown(), "Click for her button is shown")
	eq(t.action.label:GetText(), "Click for her", "button label")
	d:clickOn(t.action)
	w:advance(2)
	eq(#offersSent(w, DAN), 1, "clicking Click for her sends the offer whisper")
	eq(#mia.W.Clickers.Offers(), 1, "the Warlock has it")
	eq(d.W.Clickers.Offered(key(MIA)), true, "Warlock marked offered")
	local texts = H.drawnTextSet and H.drawnTextSet(d) or {}
	ok(texts["Offer sent. If they add you, accept the crew offer in your Wuber."], "shows the page offer confirmation")
	T.clean(w)
end)

test("clicker toast: never without I can click, and at most once per ask", function()
	local w, mia, d, captured, locks = setup({ extraLocks = { ZOE } })
	-- Without I can click: no toast
	mia.W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 0, "no toast when I can click is off")

	-- Turn I can click on, then Zoe asks
	eq(d.W.Clickers.Available(true), true, "Dan says I can click")
	w:advance(1)
	locks[2].W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 1, "toast shows for Zoe's ask")

	-- Same ask refreshes after 11 minutes (past 10-min cooldown, still same ask): no second toast
	w:advance(660)
	eq(#captured, 1, "once per ask: no second toast on repeat broadcast of same ask")
	T.clean(w)
end)

test("clicker toast: limits are once in 10 minutes and three an hour, saved across /reload", function()
	local w, mia, d, captured, locks = setup({ extraLocks = { ZOE, EVA, FAY } })
	eq(d.W.Clickers.Available(true), true, "Dan says I can click")
	w:advance(1)

	-- 1st toast at t=0
	mia.W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 1, "1st toast shows")

	-- 2nd Warlock asks 5 min later: blocked by 10-minute cooldown
	w:advance(300)
	locks[2].W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 1, "2nd ask within 10 minutes does not toast")

	-- /reload within 10 minutes: cooldown is saved, so 3rd Warlock still blocked
	d = w:reload(d)
	local capAfterReload = {}
	local orig2 = d.W.UI.Toast
	d.W.UI.Toast = function(text, kind, onClick, direct, button)
		local t = orig2(text, kind, onClick, direct, button)
		capAfterReload[#capAfterReload + 1] = { text = text, kind = kind, frame = t }
		return t
	end
	eq(d.W.Clickers.Available(true), true, "Dan says I can click again after reload")
	w:advance(1)
	locks[3].W.Clickers.Ask(true)
	w:advance(2)
	eq(#capAfterReload, 0, "10-minute limit survives /reload")

	-- Advance past 10 minutes from 1st toast -> 2nd toast allowed (Fay)
	w:advance(360)
	locks[4].W.Clickers.Ask(true)
	w:advance(2)
	eq(#capAfterReload, 1, "2nd toast allowed after 10 minutes")

	-- Advance 11 minutes -> Mia ends & starts a new ask -> 3rd toast allowed
	mia.W.Clickers.Ask(false)
	w:advance(660)
	mia.W.Clickers.Ask(true)
	w:advance(2)
	eq(#capAfterReload, 2, "3rd toast allowed after 10 minutes")

	-- /reload and advance 11 minutes (still < 1 hour since 1st toast): 4th toast blocked by 3-an-hour cap
	d = w:reload(d)
	local capAfterReload2 = {}
	local orig3 = d.W.UI.Toast
	d.W.UI.Toast = function(text, kind, onClick, direct, button)
		local t = orig3(text, kind, onClick, direct, button)
		capAfterReload2[#capAfterReload2 + 1] = { text = text, kind = kind, frame = t }
		return t
	end
	eq(d.W.Clickers.Available(true), true, "Dan says I can click again after 2nd reload")
	locks[2].W.Clickers.Ask(false)
	w:advance(660)
	locks[2].W.Clickers.Ask(true)
	w:advance(2)
	eq(#capAfterReload2, 0, "3-an-hour limit survives /reload")

	-- Advance past 1 hour from 1st toast -> 4th toast allowed (refresh I can click since 30 min expired)
	locks[3].W.Clickers.Ask(false)
	w:advance(2100)
	eq(d.W.Clickers.Available(true), true, "Dan refreshes I can click after 30 min expiry")
	w:advance(1)
	locks[3].W.Clickers.Ask(true)
	w:advance(2)
	eq(#capAfterReload2, 1, "toast allowed again once oldest slot is over 1 hour old")
	T.clean(w)
end)

test("clicker toast: never in a fight, an instance, or on a ride (each both ways)", function()
	local w, mia, d, captured, locks = setup({ extraLocks = { ZOE, EVA, FAY } })
	eq(d.W.Clickers.Available(true), true, "Dan says I can click")
	w:advance(1)

	-- 1. In a fight -> no toast, and does not consume limit
	w:enterCombat(d)
	mia.W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 0, "never in a fight")
	w:leaveCombat(d)
	w:advance(3)
	eq(#captured, 0, "not held until after fight either")

	-- Outside fight -> toasts
	locks[2].W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 1, "toasts when not in a fight")

	-- Advance 11 minutes
	w:advance(660)

	-- 2. In an instance -> no toast
	d.env.IsInInstance = function() return true, "party" end
	locks[3].W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 1, "never in an instance")

	-- Outside instance -> toasts
	d.env.IsInInstance = function() return false, "none" end
	locks[4].W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 2, "toasts when not in an instance")

	-- Advance 11 minutes
	w:advance(660)

	-- 3. On a ride -> no toast
	d.W.ride = { state = "requested", driverKey = "other lock", eta = 9999999999 }
	mia.W.Clickers.Ask(false)
	w:advance(65)
	mia.W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 2, "never on a ride")

	-- Not on a ride -> toasts
	d.W.ride = nil
	locks[2].W.Clickers.Ask(false)
	w:advance(65)
	locks[2].W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 3, "toasts when not on a ride")
	T.clean(w)
end)

test("clicker toast: never when MayOpen(toast) is false, and does not spend a limit slot", function()
	local w, mia, d, captured, locks = setup({ extraLocks = { ZOE } })
	eq(d.W.Clickers.Available(true), true, "Dan says I can click")
	w:advance(1)
	local origMay = d.W.UI.MayOpen
	d.W.UI.MayOpen = function(what)
		if what == "toast" then return false, "map" end
		return origMay(what)
	end
	mia.W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 0, "no toast when MayOpen(toast) is false")

	-- Unblock UI.MayOpen("toast") -> another ask still toasts immediately (no 10-min slot spent)
	d.W.UI.MayOpen = origMay
	locks[2].W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 1, "slot was not spent while MayOpen(toast) was false")
	T.clean(w)
end)

test("clicker toast: sticky portal toast suppresses it without spending a limit slot", function()
	local w, mia, d, captured, locks = setup({ extraLocks = { ZOE } })
	eq(d.W.Clickers.Available(true), true, "Dan says I can click")
	w:advance(1)

	-- Show a sticky portal toast: UI.Toast(..., "ask", ...) returns nil while portal is showing
	local portal = d.W.UI.Toast("Click the portal", "portal", function() end)
	ok(portal ~= nil, "portal toast is showing")
	mia.W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 1, "only the portal toast was shown (clicker toast suppressed)")
	eq(#(d.W.db.clicker and d.W.db.clicker.toastAt or {}), 0, "suppressed ask toast did not record toastAt")

	-- Dismiss the portal toast -> another ask still toasts immediately (no 10-min slot spent)
	d:clickOn(portal)
	w:advance(1)
	locks[2].W.Clickers.Ask(true)
	w:advance(2)
	eq(#captured, 2, "slot was not spent while sticky portal toast was showing")
	eq(captured[2].text, "Zoe needs a clicker.", "second Warlock's clicker toast shows")
	T.clean(w)
end)
