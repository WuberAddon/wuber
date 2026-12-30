-- GLOW UP (2.9.0): the driver's gold toast is never lost. While a card of a higher rank holds the screen (UI.MayOpen("milestone") says
-- no), the driver's gold toast ("GLOW UP: you're <tier>", the payment and the progress line) is sent at once and exactly once. (3.0.0: it
-- is all the driver gets on the screen: the card that waited behind such a card and gave up after 30 s is the paying rider's alone.) (Until 3.0 the card here was the realm-type
-- question; that is a row on Ride home now, so it is the guide a player replays from Help.) lua tests/run.lua "glow toast"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a client with the guide open, as Help > Replay opens it
local function asked(w)
	local c = w:addClient("Glowask Driver", { spot = "Orgrimmar", class = "WARLOCK", money = 100000 })
	T.settle(w)
	w:advance(30)
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.ReplayCoach()
	w:advance(2)
	return c
end

local function toasts(W)
	local seen = {}
	local base = W.UI.Toast
	W.UI.Toast = function(text, kind, ...)
		seen[#seen + 1] = { text = tostring(text), kind = kind }
		return base(text, kind, ...)
	end
	return seen
end

local function golds(seen)
	local n, last = 0, nil
	for _, t in ipairs(seen) do
		if t.text:find("GLOW UP: you're ", 1, true) then n, last = n + 1, t end
	end
	return n, last
end

test("glow toast: the guide is open: the driver's gold toast shows at once, and no card waits behind it", function()
	local w = T.newWorld({ realm = "" })
	local c = asked(w)
	local W, M = c.W, c.W.Mod("FX.Moments")
	local card = rawget(c.env, "WuberGuideCard")
	ok(card and card:IsShown(), "control: the guide shows")
	eq(W.UI.MayOpen("milestone"), false, "control: the guide holds the screen")
	local seen = toasts(W)
	W.Fire("DRIVE_GLOW", 2, 1, "tip")
	local n, last = golds(seen)
	eq(n, 1, "the gold toast shows at once")
	ok(last and last.text:find(W.L["GLOWING"], 1, true), "it names the new tier: " .. tostring(last and last.text))
	eq(last and last.kind, "paid", "the gold toast's kind")
	eq(M.GlowPending(), nil, "no card waits behind the guide")
	eq(M.GlowRun(), nil, "and none plays over it")
	w:advance(31)
	ok(card:IsShown(), "control: the guide is still open")
	eq(M.GlowRun(), nil, "nor later")
	eq((golds(seen)), 1, "the gold toast is not sent twice")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("glow toast: with nothing in the way the gold toast shows exactly once, and no card", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(30) -- past the login wait (UI.MayOpen)
	local W, M = d.W, d.W.Mod("FX.Moments")
	local seen = toasts(W)
	W.Fire("DRIVE_GLOW", 3, 2, "baller")
	eq(M.GlowRun(), nil, "no card for the driver")
	w:advance(3)
	local n, last = golds(seen)
	eq(n, 1, "one gold toast")
	ok(last and last.text:find(W.L["BLAZING"], 1, true), "it names BLAZING: " .. tostring(last and last.text))
	-- a kept tier: no gold toast
	W.Fire("DRIVE_GLOW", 3, 3, "tip")
	w:advance(1)
	eq((golds(seen)), 1, "a kept tier sends no gold toast")
	T.clean(w)
end)
