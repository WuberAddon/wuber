-- Cases taken out of tests/net/baller_mode_test.lua when version 3 was split up: they look at the screens of the part "moments" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, S = T.test, T.eq, T.ok, T.S
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

local function setupArrivedRide(rider, driverName, price)
	price = price or 5000
	local W = rider.W
	W.db.tipPct = 0
	local wall = (rider.env.time and rider.env.time()) or W.Now()
	W.ride = {
		id = "balAbc",
		driver = driverName,
		addr = driverName,
		driverKey = W.Key(driverName),
		service = driverName,
		dest = "Undercity",
		price = price,
		state = "arrived",
		at = wall,
		acceptedAt = wall - 60,
		arrivedAt = wall - 5,
	}
	W.Fire("RIDE", W.ride)
	return W.ride
end

test("baller mode: VIG-style FX.OnBaller celebration, undo stop, combat/world stop, ReduceMotion frame 0, OnUpdate cleanup (as drawn)", function()
	local w = T.newWorld()
	T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)

	local W = rider.W
	local UI, FX = W.UI, W.FX
	local Moments = W.Mod("FX.Moments")
	eq(type(FX.OnBaller), "function", "FX.OnBaller exists")
	eq(type(Moments.StopBaller), "function", "Mod.StopBaller exists")

	setupArrivedRide(rider, BOB, 5000)
	UI.Show("found")
	UI.Refresh(true)
	w:advance(0.6) -- (3.0.0: for the first half second the page takes no click, nobody has read it yet)

	local s = UI.found or (UI.screens and UI.screens.found) or (W.Mod("UI.Kit").ui and W.Mod("UI.Kit").ui.screens and W.Mod("UI.Kit").ui.screens.found)
	ok(s and s.ballerBtn, "found screen and BALLER button exist")

	-- Wrap FX.OnBaller to verify toggling ON calls it and toggling OFF does not
	local calls = 0
	local origOnBaller = FX.OnBaller
	FX.OnBaller = function(...)
		calls = calls + 1
		return origOnBaller(...)
	end

	-- 1) Toggling BALLER ON triggers FX.OnBaller() and shows reusable full-screen celebration card
	rider:clickOn(s.ballerBtn)
	w:advance(0.7)
	rider:clickOn(s.ballerBtn) -- (3.0.0: the first click asks)
	w:advance(0.1)
	eq(calls, 1, "toggling BALLER ON triggers FX.OnBaller()")
	local card = Moments.BallerCard()
	ok(card ~= nil, "baller celebration card built")
	ok(card:IsShown(), "baller celebration card is shown")
	eq(card:IsMouseEnabled(), false, "baller celebration card is mouse-off")
	ok(card:GetScript("OnUpdate") ~= nil, "baller celebration card sets OnUpdate while playing")
	eq(S[card.shades].texture, W.BALLER_SHADES_TEX, "celebration uses 32-frame Gold Aviator Shades texture")
	eq(card.kicker:GetText(), W.L["BALLER MODE"], "kicker text is BALLER MODE")
	eq(card.subline:GetText(), "+5g", "subline text is +5g")
	ok(FX.Stats().playing > 0, "full mode plays golden vig fullscreen burst")

	-- Verify 3D rotating shades advance through distinct 8x4 UV frames and no Scale on text/ancestors
	local seen = {}
	for _ = 1, 6 do
		w:advance(0.12)
		local u0, u1, v0, v1 = card.shades:GetTexCoord()
		ok(math.abs((u1 - u0) - 0.125) < 0.001, "celebration shades cell width is 1/8")
		ok(math.abs((v1 - v0) - 0.25) < 0.001, "celebration shades cell height is 1/4")
		seen[string.format("%.3f,%.3f", u0, v0)] = true
	end
	local distinct = 0
	for _ in pairs(seen) do distinct = distinct + 1 end
	ok(distinct >= 4, "celebration shades rotate through multiple 3D frames (got " .. tostring(distinct) .. ")")
	eq(card:GetScale() or 1, 1, "celebration card holding text is never scaled")

	-- 2) Toggling OFF (undo) does NOT trigger FX.OnBaller() and stops it immediately while playing
	rider:clickOn(s.ballerBtn)
	w:advance(0.05)
	eq(calls, 1, "toggling BALLER OFF (undo) does not trigger FX.OnBaller()")
	eq(card:IsShown(), false, "toggling BALLER OFF stops celebration card immediately")
	eq(card:GetScript("OnUpdate"), nil, "toggling BALLER OFF clears OnUpdate")
	eq(Moments.BallerRun(), nil, "toggling BALLER OFF clears active run")
	eq(FX.Stats().playing, 0, "toggling BALLER OFF stops fullscreen golden burst")

	-- 3) Re-triggering reuses the exact same card (zero per-click frame leaks) and cleans up OnUpdate when finished
	w:advance(0.4) -- (3.0.0: the button has to say that it is off first)
	rider:clickOn(s.ballerBtn)
	w:advance(0.7)
	rider:clickOn(s.ballerBtn) -- (3.0.0: the first click asks)
	w:advance(0.1)
	eq(calls, 2, "second toggle ON triggers FX.OnBaller()")
	eq(Moments.BallerCard(), card, "celebration card is reused across clicks (no leak)")
	ok(card:IsShown(), "celebration card shown on replay")
	w:advance(2.3) -- past 2.2s full duration
	eq(card:IsShown(), false, "celebration card hides after finishing (~2.2s)")
	eq(card:GetScript("OnUpdate"), nil, "OnUpdate is cleared when celebration finishes")
	eq(Moments.BallerRun(), nil, "run state cleared when celebration finishes")
	eq(FX.Stats().playing, 0, "fullscreen burst stopped when celebration finishes")

	-- 4) PLAYER_REGEN_DISABLED stops celebration immediately; skips while in combat
	FX.OnBaller()
	w:advance(0.2)
	ok(card:IsShown(), "celebration playing before combat")
	rider.player.combat = true
	rider:fire("PLAYER_REGEN_DISABLED")
	eq(card:IsShown(), false, "PLAYER_REGEN_DISABLED stops celebration immediately")
	eq(card:GetScript("OnUpdate"), nil, "PLAYER_REGEN_DISABLED clears OnUpdate")
	eq(Moments.BallerRun(), nil, "PLAYER_REGEN_DISABLED clears run")
	FX.OnBaller()
	eq(card:IsShown(), false, "FX.OnBaller skips while in combat")
	rider.player.combat = false
	rider:fire("PLAYER_REGEN_ENABLED")

	-- 5) PLAYER_ENTERING_WORLD stops celebration immediately
	FX.OnBaller()
	w:advance(0.2)
	ok(card:IsShown(), "celebration playing before zone load")
	rider:fire("PLAYER_ENTERING_WORLD")
	eq(card:IsShown(), false, "PLAYER_ENTERING_WORLD stops celebration immediately")
	eq(card:GetScript("OnUpdate"), nil, "PLAYER_ENTERING_WORLD clears OnUpdate")

	-- 6) FX.Mode() == "off" (W.db.fx = "off") skips celebration
	W.db.fx = "off"
	FX.OnBaller()
	eq(card:IsShown(), false, "FX.Mode() == off skips celebration")
	W.db.fx = "full"

	-- 7) ReduceMotion shows a still card for 3 s (0.6 s before 3.0.0: too short to read) holding frame 0 with no fullscreen burst
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	FX.OnBaller()
	w:advance(0.15)
	ok(card:IsShown(), "ReduceMotion plays calm fade card")
	eq(FX.Stats().playing, 0, "ReduceMotion starts no fullscreen burst")
	local ru0, ru1, rv0, rv1 = card.shades:GetTexCoord()
	ok(math.abs(ru0) < 0.001 and math.abs(ru1 - 0.125) < 0.001 and math.abs(rv0) < 0.001 and math.abs(rv1 - 0.25) < 0.001,
		"ReduceMotion holds frame 0 at 0.15s")
	w:advance(0.25) -- 0.40s
	local ru0b, ru1b, rv0b, rv1b = card.shades:GetTexCoord()
	ok(math.abs(ru0b) < 0.001 and math.abs(ru1b - 0.125) < 0.001 and math.abs(rv0b) < 0.001 and math.abs(rv1b - 0.25) < 0.001,
		"ReduceMotion still holds frame 0 at 0.40s")
	w:advance(2.30) -- 2.70s
	ok(card:IsShown() and card:GetAlpha() > 0.99, "ReduceMotion: still there to be read at 2.70s")
	w:advance(0.40) -- 3.10s > 3.0s calm duration
	eq(card:IsShown(), false, "ReduceMotion calm card is gone by 3.0s")
	eq(card:GetScript("OnUpdate"), nil, "ReduceMotion clears OnUpdate when finished")
	W.db.reduceMotion = false
	W.Fire("SETTINGS", "reduceMotion")

	FX.OnBaller = origOnBaller
	T.clean(w)
end)
