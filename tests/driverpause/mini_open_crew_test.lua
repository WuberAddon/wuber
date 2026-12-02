-- (2.4.8 crew-ready rule) The floating mini console's Open pill follows the Drive screen's: while closed in sell
-- mode with fewer than 3 of the crew in the group, Open shows disabled and its tip says why and what to do (the
-- same line as the Drive screen's Open). Before, the mini console's Open looked live while every click was refused.
-- The console shows while closed when the driver keeps the floating button on screen while closed.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"
local LINE = "Open needs 2 others in your group to click the portal: invite them from Crew."

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function setup(group)
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK",
		saved = { Wuber = { chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } } } } })
	a.crewRule = true
	w:addBot(BEA, { spot = SPOT, class = "MAGE" })
	w:addBot(CAL, { spot = SPOT, class = "MAGE" })
	T.settle(w)
	if group then w:group(group) end
	w:advance(2)
	local DR = a.W.Drive
	-- the floating button (Settings: keep the button while closed), its console beside it
	DR.Button.Floating = function() return true end
	DR.Button.KeepClosed(true)
	w:advance(1)
	DR.button = DR.button or a.env.WuberDriveButton
	ok(DR.button and DR.button:IsShown(), "the floating button shows while closed (keep closed)")
	return w, a, DR
end

local function mini(a)
	local m0 = a.W.UI.drive and a.W.UI.drive.mini
	if m0 then m0.dirty = true end
	a.W.Driver.UpdateMini()
	return a.W.UI.drive.mini
end

local function tipText(b)
	local tip = b.wuberTip
	if not tip then return nil end
	if type(tip.text) == "function" then return tip.text() end
	return tip.text
end

test("mini open crew 1: closed with the crew short, the mini console's Open is disabled and its tip says why", function()
	local w, a, DR = setup(nil)
	eq(DR.CrewShort(), true, "solo: the crew is short")
	local m = mini(a)
	ok(m and m:IsShown(), "the mini console shows")
	eq(m.close.label:GetText(), "Open", "its pill says Open")
	eq(m.close.inactive, true, "Open is disabled, as on the Drive screen")
	eq(tipText(m.close), LINE, "the tip says why and what to do")
	-- a click still says why and changes nothing
	a:clickOn(m.close)
	w:advance(0.5)
	eq(DR.IsOpen(), false, "still closed")
	T.clean(w)
end)

test("mini open crew 2: the crew in the group, raid mode, or open: the mini console's pill is live", function()
	local w, a, DR = setup({ ANA, BEA, CAL })
	eq(DR.CrewShort(), false, "the crew is complete")
	local m = mini(a)
	ok(m and m:IsShown(), "the mini console shows")
	ok(not m.close.inactive, "complete crew: Open is live")
	ok(tipText(m.close) ~= LINE, "and its tip is the usual one")
	ok(DR.SetOpen(true), "open")
	w:advance(1)
	-- a crew member leaves while open: Close stays live (closing always works)
	w:leave(CAL)
	w:advance(1.5)
	eq(DR.AutoPauseReason(), "crew", "paused for the crew")
	m = mini(a)
	eq(m.close.label:GetText(), "Close", "the pill says Close")
	ok(not m.close.inactive, "Close is live while paused for the crew")
	DR.SetOpen(false)
	w:advance(0.5)
	m = mini(a)
	eq(m.close.label:GetText(), "Open", "closed again with the crew short: Open")
	eq(m.close.inactive, true, "and disabled again")
	w:join(w:player(ANA), w:player(CAL))
	w:advance(1.5)
	m = mini(a)
	ok(not m.close.inactive, "the crew is back: Open is live again")
	T.clean(w)
end)

test("mini open crew 3: raid mode has no crew rule: a solo raid captain's mini console pill is never disabled for the crew", function()
	local w, a, DR = setup(nil)
	ok(DR.SetMode("raid"), "raid mode")
	w:advance(1)
	eq(DR.CrewShort(), false, "no crew rule in raid mode")
	local m = mini(a)
	if m and m:IsShown() then
		ok(not m.close.inactive, "raid mode: the pill is not disabled for the crew")
		ok(tipText(m.close) ~= LINE, "and its tip is not the crew line")
	end
	T.clean(w)
end)
