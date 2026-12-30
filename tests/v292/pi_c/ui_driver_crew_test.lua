local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- 20261220-235910-H-Wuber-UI-Driver-Crew-lua.lua
local function screen(c) return c.W.Mod("UI.Driver.Screens").st.screens.crew end

test("v292 pi UI.Driver.Crew: leave confirmation timer from an earlier click does not cancel a new one", function()
	local w = T.newWorld()
	local ana = w:addClient(T.ANA, { spot = "Orgrimmar", class = "WARLOCK" })
	local bea = w:addClient(T.BEA, { spot = "Orgrimmar", class = "WARLOCK" })
	w:group({ T.ANA, T.BEA })
	T.settle(w)
	ok(ana.W.Drive.OfferCrew(T.BEA), "setup: crew offer")
	w:advance(3)
	bea.W.Drive.AnswerOffer(T.ANA, true)
	w:advance(5)
	T.openDrive(bea)
	bea.W.Driver.ShowScreen("crew")
	w:advance(1)
	local sb = screen(bea)

	-- First Leave attempt at t=0 starts a 4 s timer, then confirms at t=0.5.
	bea:clickOn(sb.leave)
	w:advance(0.5)
	eq(sb.leave.label:GetText(), "Click again to leave", "first click arms Leave")
	bea:clickOn(sb.leave)
	w:advance(0.5)
	eq(bea.W.Drive.char().captain, "", "second click leaves the crew")

	-- Rejoin and arm Leave again before the old 4 s timer expires.
	ok(ana.W.Drive.OfferCrew(T.BEA), "rejoin: crew offer")
	w:advance(0.5)
	bea.W.Drive.AnswerOffer(T.ANA, true)
	w:advance(0.5)
	ok(bea.W.Drive.char().captain ~= "", "rejoin: Bea is back in Ana's crew")
	bea.W.Driver.ShowScreen("crew")
	w:advance(0.5)
	bea:clickOn(sb.leave)
	eq(sb.leave.label:GetText(), "Click again to leave", "new first click arms Leave")

	-- Only 2 s have passed since the new click, but the stale timer from t=0 fires at t=4.
	w:advance(2)
	eq(sb.leave.label:GetText(), "Click again to leave", "stale timer must not disarm the new confirmation")
	w:advance(2.5)
	eq(sb.leave.label:GetText(), "Leave this crew", "new 4 s timer still disarms confirmation on expiry")
	T.clean(w)
end)

-- 20261219-111132-H-Wuber-UI-Driver-Crew-lua.lua
test("v292 pi UI.Driver.Crew: Warlocks' part slider syncs quietly when drive.cutCaster changes", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	W.db.advanced = true
	W.Drive.opts().cutRule = "clicks"
	W.Drive.opts().cutCaster = 40
	T.openDrive(a)
	W.Driver.ShowScreen("crew")
	w:advance(2)
	local s = screen(a)
	ok(s and s.split.slider, "the Warlocks' part slider exists")
	eq(s.split.slider:GetValue(), 40, "starts at 40%")
	local reentries = 0
	local origFire = W.Fire
	W.Fire = function(ev, key, ...)
		if ev == "SETTINGS" and key == "drive.cutCaster" then reentries = reentries + 1 end
		return origFire(ev, key, ...)
	end
	W.Drive.opts().cutCaster = 65
	W.Fire("SETTINGS", "drive.cutCaster")
	w:advance(0.5)
	W.Fire = origFire
	eq(s.split.slider:GetValue(), 65, "slider updates when drive.cutCaster changes")
	eq(reentries, 1, "quiet Set does not re-fire drive.cutCaster SETTINGS")
	T.clean(w)
end)
