-- GLOW UP (2.9.0): the driver's gold toast is never lost. While the realm-type question card holds the screen
-- (UI.Bird, rank 3: UI.MayOpen("milestone") says no), the tier-up moment waits and gives up after its 30 s
-- (FX.Moments GM.WAIT); the driver's gold toast ("GLOW UP: you're <tier>" and the progress line) is sent at once,
-- outside the moment, so it shows anyway, and exactly once. Loaded by tests/run.lua with its helper table T;
-- lua tests/run.lua "glow toast"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a client on a server whose realm type nobody knows (the game names no realm), its window open after the first minute:
-- the realm-type question card shows
local function asked(w)
	local c = w:addClient("Glowask Driver", { spot = "Orgrimmar", class = "WARLOCK", money = 100000, realm = "", allowMissing = true })
	local old = c.env.UnitGUID
	c.env.UnitGUID = function(unit)
		if unit == "player" then return "Player-" .. 7411 .. "-0A1B2C3D" end -- (as zero_setup_282_test.lua builds it)
		return old(unit)
	end
	T.settle(w)
	c.W.db.coach = true -- (the first-open tips were read)
	c.W.UI.Toggle(true)
	w:advance(65)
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

test("glow toast: the realm-type question is open: the moment gives up after 30 s, the driver's gold toast still shows", function()
	local w = T.newWorld({ realm = "" })
	local c = asked(w)
	local W, M = c.W, c.W.Mod("FX.Moments")
	local card = W.Mod("UI.Bird").RealmAskCard()
	ok(card and card:IsShown(), "control: the realm-type question shows")
	eq(W.UI.MayOpen("milestone"), false, "control: the question holds the screen (no milestone card over it)")
	local seen = toasts(W)
	W.Fire("DRIVE_GLOW", 2, 1, "tip")
	local n, last = golds(seen)
	eq(n, 1, "the gold toast shows at once, while the moment waits")
	ok(last and last.text:find(W.L["GLOWING"], 1, true), "it names the new tier: " .. tostring(last and last.text))
	eq(last and last.kind, "paid", "the gold toast's kind")
	ok(M.GlowPending(), "the moment waits behind the question")
	eq(M.GlowRun(), nil, "nothing plays over the question")
	w:advance(31)
	ok(card:IsShown(), "control: the question is still open")
	eq(M.GlowPending(), nil, "the moment gave up after 30 s")
	eq(M.GlowRun(), nil, "and never played")
	eq((golds(seen)), 1, "the gold toast was not lost with it, and not sent twice")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("glow toast: with nothing in the way the moment plays and the gold toast shows exactly once", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(30) -- past the login wait (UI.MayOpen)
	local W, M = d.W, d.W.Mod("FX.Moments")
	local seen = toasts(W)
	W.Fire("DRIVE_GLOW", 3, 2, "baller")
	ok(M.GlowRun() and M.GlowRun().info.side == "driver", "the driver's moment plays")
	w:advance(3)
	local n, last = golds(seen)
	eq(n, 1, "one gold toast")
	ok(last and last.text:find(W.L["BLAZING"], 1, true), "it names BLAZING: " .. tostring(last and last.text))
	-- a kept tier: no moment, no gold toast
	W.Fire("DRIVE_GLOW", 3, 3, "tip")
	w:advance(1)
	eq((golds(seen)), 1, "a kept tier sends no gold toast")
	T.clean(w)
end)
