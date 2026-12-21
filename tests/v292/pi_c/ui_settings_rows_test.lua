local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- 20261219-184246-H-Wuber-UI-Settings-Rows-lua.lua
test("v292 pi UI.Settings.Rows: reused extra check line clears stale detail", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(5)
	local W = c.W
	W.UI.Toggle(true)
	w:advance(1)
	if type(W.UI.OpenSettings) == "function" then W.UI.OpenSettings() end
	w:advance(1)

	local Rows = W.Mod("UI.Settings.Rows")
	local st = Rows.st
	ok(st and st.controls and st.controls.check, "Check my game button exists")
	ok(type(Rows.runCheck) == "function", "Check my game runCheck exists")

	W.SelfTest = function()
		return {
			{ name = "Check A", ok = true },
			{ name = "Check B", ok = false, detail = "stale detail" },
		}
	end
	Rows.runCheck()
	local reused = st.results and st.results.lines and st.results.lines[2]
	ok(reused, "second result line was created")
	eq(reused.detail, "stale detail", "control: initial run sets detail")

	W.SelfTest = function()
		return {
			{ name = "Check A", ok = true },
		}
	end
	if type(W.Drive) == "table" then
		W.Drive.Readiness = function() return {} end
		W.Drive.comm = { sent = 1, failed = 1, heard = 0 }
	end
	Rows.runCheck()

	eq(reused:IsShown(), true, "control: hidden line 2 was reused by extra check")
	eq(reused.ok, false, "control: reused crew messages line failed")
	eq(reused.detail, nil, "reused extra check line must not keep stale detail")
	eq(reused.extra, true, "reused line switches to extra tooltip mode")
	T.clean(w)
end)
