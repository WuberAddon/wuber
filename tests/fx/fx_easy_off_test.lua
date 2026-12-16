-- Proof tests for Item 7 (Effects easy to turn down):
--   1. /wuber fx off | light | on | full sets the same W.db.fx setting, persists across /reload,
--      and stops/blocks full-screen FX.OnRide and FX.OnPaid moments.
--   2. Settings > This window has its own Effects row (st.controls.fxWindow) backed by the same
--      W.db.fx setting as Sound and effects (st.controls.fx), both staying in sync with each other
--      and with /wuber fx.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function capturePrints(W)
	local out = {}
	W.Print = function(t) out[#out + 1] = tostring(t) end
	return out
end

test("fx easy off: /wuber fx off blocks FX.OnRide and FX.OnPaid full-screen effects and persists", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	T.settle(w)

	local out = capturePrints(W)
	eq(W.FX.Mode(), "full", "default effects mode is full")
	r:slash("/wuber fx off")
	eq(W.db.fx, "off", "/wuber fx off saves W.db.fx = off")
	eq(W.FX.Mode(), "off", "FX.Mode() reads off")
	eq(W.Theme.FxLevel(), "off", "T.FxLevel() reads off")
	ok(table.concat(out, "\n"):find("Effects: off.", 1, true) ~= nil, "prints Effects: off.")

	W.FX.OnRide({ id = "fx-off-ride", state = "portal", driver = T.ANITA })
	eq(W.FX.Stats().playing, 0, "FX.OnRide plays nothing full-screen when fx is off")
	W.FX.OnPaid("fx-off-paid", T.TESTCHAR)
	eq(W.FX.Stats().playing, 0, "FX.OnPaid plays nothing full-screen when fx is off")

	-- saved value persists across a fresh load (/reload)
	local dbSaved = r.env.WuberDB
	eq(dbSaved and dbSaved.fx, "off", "WuberDB.fx saved as off")
	local w2 = T.newWorld()
	local r2 = T.rider(w2, T.TESTCHAR, { saved = { Wuber = dbSaved } })
	T.settle(w2)
	eq(r2.W.db.fx, "off", "W.db.fx persists as off after /reload")
	eq(r2.W.FX.Mode(), "off", "FX.Mode() stays off after /reload")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	eq(#w2.errors, 0, "no Lua errors after reload: " .. table.concat(w2.errors, "; "))
	T.clean(w2)
	T.clean(w)
end)

test("fx easy off: /wuber fx light stops running fullscreen and allows in-window; /wuber fx on restores full", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	T.settle(w)

	-- start a full-screen effect while full
	local h = W.FX.Fullscreen("portal_open", { loop = true, hold = 5 })
	ok(h ~= nil and h:IsPlaying(), "fullscreen effect starts in full mode")
	ok(W.FX.Stats().playing > 0, "at least one effect playing")

	-- /wuber fx light stops running fullscreen effects and blocks new fullscreen moments
	r:slash("/wuber fx light")
	eq(W.db.fx, "light", "/wuber fx light saves W.db.fx = light")
	eq(W.FX.Mode(), "light", "FX.Mode() reads light")
	eq(W.FX.Stats().playing, 0, "running fullscreen effect stopped on light")
	W.FX.OnRide({ id = "fx-light-ride", state = "portal", driver = T.ANITA })
	W.FX.OnPaid("fx-light-paid", T.TESTCHAR)
	eq(W.FX.Stats().playing, 0, "no fullscreen effect in light mode")

	-- in-window effect still plays in light mode
	local box = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	local inWin = W.FX.Play("paid", box)
	ok(inWin ~= nil and inWin:IsPlaying(), "in-window FX.Play still works in light mode")
	inWin:Stop(true)

	-- /wuber fx on restores full
	w:advance(6)
	r:slash("/wuber fx on")
	eq(W.db.fx, "full", "/wuber fx on saves W.db.fx = full")
	eq(W.FX.Mode(), "full", "FX.Mode() reads full")
	W.FX.OnPaid("fx-on-paid", T.TESTCHAR)
	ok(W.FX.Stats().playing > 0, "FX.OnPaid plays fullscreen again after /wuber fx on")

	-- /wuber fx alone prints current state without changing it; invalid arg leaves it unchanged
	local out = capturePrints(W)
	r:slash("/wuber fx")
	ok(table.concat(out, "\n"):find("Effects: full.", 1, true) ~= nil, "/wuber fx prints current setting")
	out = capturePrints(W)
	r:slash("/wuber fx bogus")
	eq(W.db.fx, "full", "invalid arg does not change W.db.fx")
	ok(table.concat(out, "\n"):find("/wuber fx off, light or on", 1, true) ~= nil, "invalid arg prints usage")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("fx easy off: Settings > This window has its own Effects row backed by the same W.db.fx setting", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	T.settle(w)

	W.UI.OpenSettings("window")
	w:advance(0.5)
	local st = W.UI.settings
	local fxWin = st and st.controls and st.controls.fxWindow
	local fxSound = st and st.controls and st.controls.fx
	ok(fxWin ~= nil, "This window has an Effects control (st.controls.fxWindow)")
	ok(fxSound ~= nil, "Sound and effects still has its Effects control (st.controls.fx)")
	eq(fxWin.value, "full", "fxWindow starts on full")
	eq(fxSound.value, "full", "fxSound starts on full")

	-- click Off in This window
	r:scrollIntoView(fxWin.buttons[3])
	r:clickOn(fxWin.buttons[3])
	w:advance(0.2)
	eq(W.db.fx, "off", "clicking Off in This window writes W.db.fx = off")
	eq(fxWin.value, "off", "fxWindow shows off")
	eq(fxSound.value, "off", "Sound and effects control syncs to off")

	-- /wuber fx light updates both Settings rows
	r:slash("/wuber fx light")
	w:advance(0.2)
	eq(W.db.fx, "light", "/wuber fx light updates W.db.fx")
	eq(fxWin.value, "light", "fxWindow syncs to light after /wuber fx light")
	eq(fxSound.value, "light", "fxSound syncs to light after /wuber fx light")

	-- click Full in Sound and effects updates This window too
	W.UI.OpenSettings("sound")
	w:advance(0.5)
	r:scrollIntoView(fxSound.buttons[1])
	r:clickOn(fxSound.buttons[1])
	w:advance(0.2)
	eq(W.db.fx, "full", "clicking Full in Sound and effects writes W.db.fx = full")
	eq(fxWin.value, "full", "fxWindow syncs to full")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
