-- The shell of Settings and Help: they come and go as pages, one at a time on the glass.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function open(opts)
	opts = opts or {}
	local w = T.newWorld()
	local c = (opts.driver and T.driver or T.rider)(w, opts.driver and T.BOB or T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	T.settle(w)
	c.W.db.coach = true
	if opts.wide then c.wide = true end
	c.W.db.fold = { v = 1, pages = {}, narrow = not opts.wide }
	c.W.UI.Toggle(true)
	w:advance(3)
	return w, c, c.W.UI, c.W.Mod("UI.Settings.Panel")
end
local function near(a, b) return math.abs(a - b) <= 0.6 end

-- Closing and opening in the same moment left the page hidden every second time.
test("setshell: Settings and Help, closed and opened again in the same moment, are there each time", function()
	for _, wide in ipairs({ false, true }) do
		local w, c, UI = open({ wide = wide })
		local how = wide and " (wide)" or " (narrow)"
		for _, page in ipairs({ "Settings", "Help" }) do
			local function panel() return page == "Help" and UI.settings.help.panel or UI.settings.panel end
			UI["Open" .. page]()
			w:advance(1)
			for i = 1, 4 do
				UI["Close" .. page]()
				UI["Open" .. page]()
				ok(UI[page .. "Shown"](), page .. how .. ": it says so at once, time " .. i)
				w:advance(1)
				ok(H.visible(panel()) and near(panel():GetAlpha(), 1), page .. how .. ": on screen, time " .. i)
				ok(near(panel():GetLeft(), UI.state.win:GetLeft()), page .. how .. ": in its place, time " .. i)
				ok(UI.state.settingsOpen, page .. how .. ": the window knows, time " .. i)
				ok(not H.visible(UI.GetTab("Ride")), page .. how .. ": nothing of the tab under it, time " .. i)
			end
			-- and the other way round: opened and closed in the same moment it is gone
			UI["Close" .. page]()
			w:advance(1)
			UI["Open" .. page]()
			UI["Close" .. page]()
			w:advance(1)
			ok(not H.visible(panel()) and not UI[page .. "Shown"](), page .. how .. ": opened and closed at once, it is gone")
			ok(H.visible(UI.GetTab("Ride")) and near(UI.GetTab("Ride"):GetLeft(), UI.state.win:GetLeft()), page .. how .. ": and the tab is back in its place")
		end
		eq(#w.errors, 0, table.concat(w.errors, "; "))
		T.clean(w)
	end
end)
