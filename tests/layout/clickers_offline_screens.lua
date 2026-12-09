-- Layout scenes for the 2.5.1 Drive console lines (the close-window line under "Waiting for riders", the parked line of
-- "Keep driving with clickers offline" and the relog wait line on the big button). Installed by tests/layout/extra_screens.lua
-- (X.install calls this file's install), so the scenes work alone (--screen console_close_line,console_close_keep) and
-- inside a whole sweep; their words are then drawn in the sweep (tests/locale/fit_coverage.txt).
--   console_close_line  the console open with nobody waiting: "You can close this window. The big button stays on screen
--                       and keeps hosting." under the empty card; the big button: "Clickers offline: log in <names> to summon riders."
--   console_close_keep  the same with "Big button on screen: Only in Wuber": "Keep this window open to summon. The big button is
--                       set to show only in Wuber."; the big button: "Waiting for <name> to come back online: driving goes on by itself."
-- They build on the lab's console_closed (an empty queue); the stubs are the tour's own shot stubs (L.PhotoKit), which
-- L.PhotoReset puts back before the next screen.
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

-- (crew names as the other console scenes use them: the line's own words are what is checked, not a stress name)
X.NAMES = "Cal"
X.NAME = "Cal"

function X.install(L, W)
	local added = {}
	local DR, D = W.Drive, W.Driver
	if not (type(DR) == "table" and type(D) == "table" and type(DR.CrewParkedLine) == "function") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local function screen(id)
		for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s, i end end
	end
	-- right after the lab's screen it builds on (tests/layout/f3_e_screens.lua says why)
	local function addAfter(base, s)
		local _, at = screen(base)
		table.insert(L.PHOTO_SCREENS, (at or #L.PHOTO_SCREENS) + 1, s)
		added[#added + 1] = s.id
	end
	local base = screen("console_closed")
	if not (base and type(base.run) == "function") then return added end
	-- the console open, not paused, nobody waiting; the big button's line; keep: "Big button on screen: Only in Wuber"
	local function dress(w, sub, keep)
		local dr = w.Drive
		if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "IsPaused", function() return false end)
		shotStub(dr, "CrewParked", function() return true end)
		shotStub(dr, "Plan", function() return { marks = {}, color = "wait", title = w.L["Open · waiting for riders"], sub = sub } end)
		local db = w.db and w.db.drive
		if keep then
			if not (type(db) == "table" and type(db.button) == "table") then return "no saved big button settings" end
			shotStub(db.button, "shown", false)
		end
		if type(dr.Button) == "table" and type(dr.Button.Refresh) == "function" then dr.Button.Refresh() end
		local d = w.Driver
		if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
		-- the scene checks itself: the close line is up with the right words (a shot without it would prove nothing)
		local v = type(d.ui) == "table" and d.ui.console
		local tip = type(v) == "table" and v.closeTip
		if not (tip and tip:IsShown()) then return "the console shows no close-window line" end
		local want = keep and w.L["Keep this window open to summon. The big button is set to show only in Wuber."]
			or w.L["You can close this window. The big button stays on screen and keeps hosting."]
		if tip:GetText() ~= want then return "the close-window line reads: " .. tostring(tip:GetText()) end
		return true
	end
	-- (the second is added first, so the two end up in this order after console_closed)
	for _, s in ipairs({
		{ "console_close_keep", true, "Driver console: open, nobody waiting, the big button only in Wuber (keep this window open); a clicker relogs" },
		{ "console_close_line", false, "Driver console: open, nobody waiting (you can close this window); clickers offline, whom to log in" } }) do
		addAfter("console_closed", { id = s[1], side = "driver", unfold = true, title = s[3],
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				local sub = s[2] and w.Lf("Waiting for %s to come back online: driving goes on by itself.", X.NAME)
					or w.Lf("Clickers offline: log in %s to summon riders.", X.NAMES)
				return dress(w, sub, s[2])
			end })
	end
	return added
end

return X
