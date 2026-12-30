-- Cases taken out of tests/mutation/b5_ui_driver_rows_draw_wizard_demand_guards_test.lua when version 3 was split up: they look at the screens of the part "sheets" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function setupDriver(opts)
	opts = opts or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = opts.spot or "Orgrimmar", class = opts.class or "WARLOCK" })
	T.settle(w)
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	a.W.Driver.RefreshNow()
	local lastToast
	local origToast = a.W.UI.Toast
	a.W.UI.Toast = function(msg, kind, onClick)
		lastToast = msg
		if origToast then return origToast(msg, kind, onClick) end
	end
	return w, a, a.W, a.W.Driver, a.W.Drive, function() return lastToast end
end

-- guards Wuber/UI/Driver/Draw.lua:915 (drop statement: rr lock view omits old addon title)
test("mutation b5 ui driver draw: rr lock view shows old addon title", function()
	local w, a, W, D, DR = setupDriver()
	local origLock, origRetire, origDretire = DR.Lock, D.screens.retire, D.retire
	DR.Lock = function() return "rr" end
	D.retire = nil
	D.screens.retire = function() error({ update = function() return false end }) end
	D.RefreshNow()
	local pv = D.ui.provider
	ok(pv and pv:IsShown(), "provider view shown")
	eq(pv.title:GetText(), "Your old addon is driving", "rr lock title shown")
	eq(D.retire, nil, "D.retire stays nil when retire builder errors with table")
	DR.Lock, D.screens.retire, D.retire = origLock, origRetire, origDretire
	T.clean(w)
end)
