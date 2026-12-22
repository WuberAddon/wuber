-- Cases taken out of tests/ui/window_test.lua when version 3 was split up: they look at the screens of the part "setrows" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

test("ui.kit: shared window height getter, SetWinH RESIZE event and no-op branches", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	W.db.coach = true
	local K = W.Mod("UI.Kit")
	local UI = W.UI

	-- Defaults and backwards-compatible constants
	eq(K.WinH(), 600, "default WinH is 600")
	eq(K.BodyH(), 544, "default BodyH is 544")
	eq(K.PhoneH(), 657, "default PhoneH is 657")
	eq(UI.PHONE.h, 657, "default UI.PHONE.h is 657")
	eq(K.WIN_H, 600, "WIN_H constant stays 600")
	eq(K.TOP_H, 56, "TOP_H constant stays 56")
	eq(K.BODY_H, 544, "BODY_H constant stays 544")
	eq(K.PHONE_H, 657, "PHONE_H constant stays 657")

	local events = {}
	W.Listen("RESIZE", function(newH, oldH)
		events[#events + 1] = {
			newH = newH, oldH = oldH,
			winH = K.WinH(), bodyH = K.BodyH(), phoneH = K.PhoneH(), phoneField = UI.PHONE.h,
		}
	end)

	-- Invalid / below-minimum / unchanged calls are no-ops
	eq(K.SetWinH(nil), false, "SetWinH(nil) is a no-op")
	eq(K.SetWinH("bad"), false, "SetWinH(string) is a no-op")
	eq(K.SetWinH(599), false, "SetWinH(599) below minimum is a no-op")
	eq(K.SetWinH(600), false, "SetWinH(600) unchanged is a no-op")
	eq(#events, 0, "no RESIZE fired for invalid or unchanged heights")
	eq(K.WinH(), 600, "WinH unchanged after no-ops")

	-- Changing height updates getters + UI.PHONE.h BEFORE firing RESIZE
	eq(K.SetWinH(720), true, "SetWinH(720) returns true")
	eq(#events, 1, "RESIZE fired once on height change")
	eq(events[1].newH, 720, "RESIZE reports new height")
	eq(events[1].oldH, 600, "RESIZE reports previous height")
	eq(events[1].winH, 720, "WinH already updated when RESIZE fires")
	eq(events[1].bodyH, 664, "BodyH already updated when RESIZE fires")
	eq(events[1].phoneH, 777, "PhoneH already updated when RESIZE fires")
	eq(events[1].phoneField, 777, "UI.PHONE.h already updated when RESIZE fires")
	eq(K.WIN_H, 600, "WIN_H constant unchanged after resize")
	eq(K.BODY_H, 544, "BODY_H constant unchanged after resize")

	-- Same height again is a no-op
	eq(K.SetWinH(720), false, "SetWinH(720) again is a no-op")
	eq(#events, 1, "no RESIZE fired when setting same height")

	-- Restoring to 600 fires RESIZE again and resets all getters
	eq(K.SetWinH(600), true, "SetWinH(600) back to normal returns true")
	eq(#events, 2, "RESIZE fired on return to 600")
	eq(events[2].newH, 600, "RESIZE reports 600")
	eq(events[2].oldH, 720, "RESIZE reports previous 720")
	eq(K.WinH(), 600, "WinH back to 600")
	eq(K.BodyH(), 544, "BodyH back to 544")
	eq(K.PhoneH(), 657, "PhoneH back to 657")
	eq(UI.PHONE.h, 657, "UI.PHONE.h back to 657")

	-- Updated UI modules read the shared height source cleanly at 600
	UI.Toggle(true)
	w:advance(1)
	local win = UI.state.win
	ok(win, "window built")
	eq(win:GetHeight(), 600, "window height matches K.WinH()")
	local rideBody = UI.GetTab("Ride")
	ok(rideBody, "Ride tab body built")
	eq(rideBody:GetHeight(), 544, "Ride tab body height matches K.BodyH()")
	local pane = UI.Fold and UI.Fold.Pane and UI.Fold.Pane()
	if pane then eq(pane:GetHeight(), 544, "Fold side pane height matches K.BodyH()") end
	UI.SelectTab("Trips")
	w:advance(1)
	UI.OpenSettings("window")
	w:advance(1)
	local rowsSt = W.Mod("UI.Settings.Rows").st
	ok(rowsSt and rowsSt.clip, "Settings clip built")
	eq(rowsSt.clip:GetHeight(), 544 - 48 - 6, "Settings clip height matches K.BodyH() - 48 - 6")
	UI.CloseSettings()
	T.openDrive(a)
	w:advance(1)
	eq(UI.state.tab, "Drive", "Drive tab opened cleanly")
	T.clean(w)
end)
