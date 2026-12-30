-- "Can riders see you?" is about a driver who is open for riders: its sheet closes when the driver closes or goes over to raid summons, and
-- the five second look behind it ends with the shift, whether the window shows or not.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function scene()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	for _, n in ipairs({ "Cam Helper", "Dee Helper" }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) DR.AddPlainHelper(n) end
	w:group({ T.ANITA, "Cam Helper", "Dee Helper" })
	w:advance(1)
	ok(DR.SetOpen(true) ~= false, "control: open")
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(2)
	eq(D.ReachTicking(), true, "control: the look runs")
	return w, a, W, DR, D
end

for _, how in ipairs({ "closes", "goes over to raid summons" }) do
	test("v300 reach sheet: it closes when the driver " .. how, function()
		local w, a, W, DR, D = scene()
		ok(D.ShowSheet("reach"), "control: the sheet opens")
		w:advance(1)
		eq(D.ReachSheetUp(), true, "control: and stays")
		if how == "closes" then DR.SetOpen(false) else DR.SetMode("raid") end
		w:advance(6)
		eq(D.ReachSheetUp(), false, "closed by itself")
		eq(D.SheetOpen() and true or false, false, "and nothing is left over the page")
		eq(D.ReachTicking(), false, "the look has ended")
		eq(#w.errors, 0, tostring(w.errors[1]))
		T.clean(w)
	end)
end

test("v300 reach sheet: with the window shut the look ends too when the driver goes over to raid summons and opens there", function()
	local w, a, W, DR, D = scene()
	W.UI.Toggle(false)
	w:advance(1)
	eq(D.ReachTicking(), true, "control: still looking")
	DR.SetMode("raid")
	DR.IsOpen = function() return true end -- stub: raid summons are on
	w:advance(6)
	eq(DR.Mode(), "raid", "control: raid summons")
	eq(D.ReachTicking(), false, "ended")
	T.clean(w)
end)
