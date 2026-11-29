local T = ...
local test, ok, eq = T.test, T.ok, T.eq

-- H245-03: on folded (narrow) Trips a row's sub line ("with Scrolllock · 17 Nov · saved 5 min") is cut short by the game
-- ("...") when it is wider than its 190 px. The words stay whole: the line wraps (or fits), it is never cut.
local function trips(narrow, driver, saved)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	local oct = os.time({ year = 2026, month = 11, day = 17, hour = 12, min = 0, sec = 0 })
	W.db.rides = {}
	for i = 1, 3 do
		W.db.rides[i] = { at = oct + i * 3600, dest = "Ratchet", driver = driver, driverKey = driver:lower(), price = 10000, saved = saved }
	end
	W.db.fold = { v = 1, pages = {}, narrow = narrow }
	W.RebuildTotals()
	W.UI.Toggle(true) w:advance(1)
	W.UI.SelectTab("Trips") w:advance(1)
	return w, W.Mod("UI.Rider.Trips")
end

for _, narrow in ipairs({ true, false }) do
	for _, who in ipairs({ "Scrolllock", "Scrolllockwarlock-Mirage" }) do
		test("h245-03 trips sub line is never cut with '...' (narrow=" .. tostring(narrow) .. ", " .. who .. ")", function()
			local w, M = trips(narrow, who, 300)
			local tr = M.view()
			local n = 0
			for _, r in ipairs(tr.rows) do
				if r.live then
					n = n + 1
					ok(r.sub:GetText():find("saved", 1, true), "the whole line is set: " .. tostring(r.sub:GetText()))
					ok(r.sub:IsTruncated() ~= true, "row " .. n .. " sub line is not cut: " .. tostring(r.sub:GetText()))
					-- and the row still holds it: the sub line ends inside the row card
					local top, h = r.sub:GetTop(), r.sub:GetStringHeight()
					ok(top and h and top - h >= r:GetBottom() - 0.5, "row " .. n .. " sub line sits inside its row")
				end
			end
			ok(n >= 3, "control: the rows show")
			T.clean(w)
		end)
	end
end
