-- Cases taken out of tests/net/baller_mode_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, S = T.test, T.eq, T.ok, T.S
local TESTCHAR, BOB = T.TESTCHAR, T.BOB
local Drawn = assert(loadfile(T.dir .. "/lib/drawn_contrast.lua"))(T)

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

test("baller mode: real parent state button visible, topmost, clickable, and <2s calm animation (as drawn)", function()
	local w = T.newWorld()
	T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)

	local W = rider.W
	local UI = W.UI
	setupArrivedRide(rider, BOB, 5000)

	-- Open the real rider phone window on the "found" (pay) screen
	UI.Show("found")
	UI.Refresh(true)
	w:advance(0.1)

	local s = UI.found or (UI.screens and UI.screens.found) or (W.Mod("UI.Kit").ui and W.Mod("UI.Kit").ui.screens and W.Mod("UI.Kit").ui.screens.found)
	ok(type(s) == "table", "found screen exists")
	ok(s.pay and s.pay:IsShown(), "pay card is shown in real parent state")
	ok(s.ballerBtn, "BALLER MODE button exists")
	ok(s.ballerBtn:IsShown(), "BALLER MODE button is shown")
	ok(s.ballerBtn:IsVisible(), "BALLER MODE button is visible in real parent hierarchy")
	ok(s.ballerBtn:IsMouseEnabled(), "BALLER MODE button accepts mouse clicks")
	ok(s.ballerBtn:GetFrameLevel() > s.pay:GetFrameLevel(), "BALLER MODE button is above pay card")
	ok(not (s.pay.dim and s.pay.dim:IsShown()), "stranger dim overlay is hidden")
	ok(s.ballerBtn.label and s.ballerBtn.label:GetText() == "BALLER MODE", "button label is BALLER MODE")

	-- Proof #1: button style/contrast when OFF vs ON, edge below fill, and survives OnEnter/OnLeave
	eq(s.ballerBtn.style, "dark", "BALLER MODE button uses dark style when OFF")
	local gr, gg, gb = W.Theme.RGB("gold")
	-- (3.0.0) the gold edge is a line with nothing filled in. It was a filled shape under the button's fill, and that fill lets the glass
	-- through now: the gold words stood on brown, 2.1 to 1.
	local lines = 0
	for _, t in pairs(s.ballerBtn.edge and s.ballerBtn.edge.parts or {}) do
		lines = lines + 1
		ok(tostring(S[t].texture):gsub("\\", "/"):find("/v3/edge"), "BALLER MODE gold edge is drawn with the line's picture: " .. tostring(S[t].texture))
		local er, eg, eb = t:GetVertexColor()
		ok(math.abs(er - gr) < 0.02 and math.abs(eg - gg) < 0.02 and math.abs(eb - gb) < 0.02, "BALLER MODE edge is gold")
		eq((t:GetDrawLayer()), "BACKGROUND", "BALLER MODE gold edge lies under the words")
	end
	ok(lines > 0, "BALLER MODE gold edge exists")
	local ir, ig, ib = W.Theme.RGB("ink")
	gr, gg, gb = W.Theme.RGB("fare") -- (3.0.0: the look's gold for words, which it makes readable on its own glass)
	local lr, lg, lb = s.ballerBtn.label:GetTextColor()
	ok(math.abs(lr - gr) < 0.02 and math.abs(lg - gg) < 0.02 and math.abs(lb - gb) < 0.02, "label is gold when OFF")
	local offEnter = s.ballerBtn:GetScript("OnEnter")
	local offLeave = s.ballerBtn:GetScript("OnLeave")
	if offEnter then offEnter(s.ballerBtn) end
	eq(s.ballerBtn.style, "dark", "OFF button keeps dark style on hover")
	local lrH, lgH, lbH = s.ballerBtn.label:GetTextColor()
	ok(math.abs(lrH - gr) < 0.02 and math.abs(lgH - gg) < 0.02 and math.abs(lbH - gb) < 0.02, "label stays gold on hover when OFF")
	if offLeave then offLeave(s.ballerBtn) end
	eq(s.ballerBtn.style, "dark", "OFF button keeps dark style after leave")

	-- Click the real button via Client:clickOn
	rider:clickOn(s.ballerBtn)
	w:advance(0.05)

	eq(W.BallerOn(), true, "clicking real button enables BALLER MODE")
	eq(s.ballerBtn.style, "primary", "BALLER MODE button uses primary (gold) style when ON")
	local lrOn, lgOn, lbOn = s.ballerBtn.label:GetTextColor()
	ok(math.abs(lrOn - ir) < 0.02 and math.abs(lgOn - ig) < 0.02 and math.abs(lbOn - ib) < 0.02, "label is ink on gold when ON")
	if offEnter then offEnter(s.ballerBtn) end
	eq(s.ballerBtn.style, "primary", "ON button keeps primary style on hover")
	if offLeave then offLeave(s.ballerBtn) end
	local lrOnL, lgOnL, lbOnL = s.ballerBtn.label:GetTextColor()
	ok(math.abs(lrOnL - ir) < 0.02 and math.abs(lgOnL - ig) < 0.02 and math.abs(lbOnL - ib) < 0.02, "label stays ink after leave when ON")
	ok(tostring(s.pay.big:GetText()):find("5g", 1, true), "pay card big amount shows 5g+")
	ok(tostring(s.pay.sub:GetText()):find("5g", 1, true), "pay card sub line mentions 5g tip")

	-- Verify <2s gold/swagger animation: calm-audit rules (no text, no Scale, mouse-off, <2s)
	ok(s.ballerFx, "ballerFx overlay exists")
	ok(s.ballerFx.lastPlayed ~= nil, "animation played on BALLER MODE press")
	ok(s.ballerFx.dur > 0 and s.ballerFx.dur < 2.0, "animation duration is strictly under 2 seconds")
	eq(s.ballerFx:IsMouseEnabled(), false, "animation overlay never blocks clicks")
	ok(not W.Theme.HasText(s.ballerFx), "animation frame holds no text")
	local ag = s.ballerFx.wuberBallerAg
	ok(ag ~= nil, "animation group created")
	if ag and type(ag.GetAnimations) == "function" then
		for _, a in ipairs({ ag:GetAnimations() }) do
			ok(a:GetObjectType() ~= "Scale", "no Scale animation on ballerFx")
		end
	end

	-- Clicking again undoes BALLER MODE
	rider:clickOn(s.ballerBtn)
	w:advance(0.05)
	eq(W.BallerOn(), false, "second click undoes BALLER MODE")
	ok(tostring(s.pay.big:GetText()):find("50s", 1, true), "pay card big amount reverts to 50s")

	-- (3.0.0) no ghost: the words are 4.5 to 1 on what is really drawn behind them, off and on, in every look and theme, over snow and over night
	local bad = {}
	ok(Drawn.everywhere(rider, s.ballerBtn, "off", bad) >= 144, "the words were measured in four looks and 18 themes")
	rider:clickOn(s.ballerBtn)
	w:advance(3)
	eq(W.BallerOn(), true, "on once more")
	ok(Drawn.everywhere(rider, s.ballerBtn, "on", bad) >= 144, "and measured again while it is on")
	eq(#bad, 0, #bad .. " times the words do not read: " .. table.concat(bad, "; ", 1, math.min(#bad, 30)))
	T.clean(w)
end)
