-- Wuber Lab (developer only, never ship): the Auto check prints the text fit report after its summary (AutoCheck.lua,
-- L.AutoFitLines): the count of Wuber.Theme.FitReport() and its first lines; a Wuber without the report says
-- "fit report: n/a". The lines are in the log (kind "auto") and in the saved run (WuberLabDB autoCheck.fit).
-- Skipped with one passing note when the Lab isn't there. Loaded by tests/run.lua; lua tests/run.lua "lab auto fit"
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle = T.newWorld, T.settle

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/AutoCheck.lua") then
	test("lab auto fit: AutoCheck.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local function client(w)
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	return c
end

test("lab auto fit: the lines are the report's count and its first five; no report is 'fit report: n/a'", function()
	local w = newWorld()
	local c = client(w)
	local L = c.ns.WuberLab
	ok(type(L.AutoFitLines) == "function", "L.AutoFitLines")
	eq(L.AutoFitLines(nil)[1], "fit report: n/a", "no Wuber")
	eq(L.AutoFitLines({ Theme = {} })[1], "fit report: n/a", "a Wuber without FitReport")
	eq(#L.AutoFitLines({ Theme = {} }), 1, "and nothing more")
	eq(L.AutoFitLines({ Theme = { FitReport = function() error("boom") end } })[1], "fit report: n/a", "a report that throws")
	eq(L.AutoFitLines({ Theme = { FitReport = function() return {} end } })[1], "fit report: 0 labels not fitted", "an empty report")
	local seven = {}
	for i = 1, 7 do seven[i] = { text = "Wort " .. i, need = 100 + i, room = 60 } end
	local lines = L.AutoFitLines({ Theme = { FitReport = function() return seven end } })
	eq(lines[1], "fit report: 7 labels not fitted", "the count")
	eq(lines[2], "  'Wort 1' needs 101, room 60", "the first line")
	eq(lines[6], "  'Wort 5' needs 105, room 60", "the fifth line")
	eq(lines[7], "  ... and 2 more", "the rest, counted")
	eq(#lines, 7, "five lines and the count of the rest")
	eq(L.AutoFitLines({ Theme = { FitReport = function() return { { text = "a", need = 9, room = 5 } } end } })[1],
		"fit report: 1 label not fitted", "one label")
	T.clean(w)
end)

test("lab auto fit: a finished Auto check logs the fit report right after its summary and saves it", function()
	local w = newWorld()
	local c = client(w)
	local L = c.ns.WuberLab
	local Wu = c.W
	ok(Wu and Wu.Theme and type(Wu.Theme.FitReport) == "function", "this Wuber has the report")
	local logged = {}
	L.listeners[#L.listeners + 1] = function(kind, text) if kind == "auto" then logged[#logged + 1] = text end end
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	local started, why = L.AutoStart({ words = { "home" } })
	ok(started, "the Auto check started: " .. tostring(why))
	for i = 1, 6000 do
		if not L.AutoRunning() then break end
		if i >= 3000 then L.AutoStop("test") break end
		w:advance(1)
	end
	ok(not L.AutoRunning(), "the Auto check ended")
	local at
	for i, t in ipairs(logged) do if t:find("^Auto check") then at = i end end
	ok(at, "the summary line: " .. table.concat(logged, " | "))
	local n = #Wu.Theme.FitReport()
	eq(logged[at + 1], ("fit report: %d %s not fitted"):format(n, n == 1 and "label" or "labels"), "the count, right after the summary")
	local saved = L.lastAuto or {}
	ok(type(saved.fit) == "table" and saved.fit[1] == logged[at + 1], "saved with the run")
	T.clean(w)
end)
