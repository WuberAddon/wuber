local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- 20261219-150156-H-Wuber-UI-Map-Pins-lua.lua
local D = { key = "zed", name = "Zed", service = "Zed Rides", state = "open", price = 5000, dest = "Ratchet", team = 1, seats = 4 }

test("v292 pi UI.Map.Pins: pin ring stops on broadcast SETTINGS when Reduce motion is on", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local Mod = r.W.Mod("UI.Map.Pins")
	local parent = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	parent:SetSize(1000, 600)
	local pin = Mod.NewPin(parent)
	pin.key, pin.nx, pin.ny = "zed", 0.5, 0.5

	Mod.Paint(pin, D, true, 0, false)
	ok(pin.pulseAnim:IsPlaying(), "control: ring plays before Reduce motion")

	r.W.db.reduceMotion = true
	r.W.Fire("SETTINGS")
	ok(not pin.pulseAnim:IsPlaying(), "broadcast SETTINGS stops the ring when Reduce motion is on")
	ok(not pin.pulse:IsShown(), "broadcast SETTINGS hides the ring when Reduce motion is on")
	T.clean(w)
end)
