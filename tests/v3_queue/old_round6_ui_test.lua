-- Cases taken out of tests/round6_ui.lua when version 3 was split up: they look at the screens of the part "queue" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, clean = T.newWorld, T.clean
local S = H.state

local MIA, BEA, DAN, GUS, SLY = "Mia Runner", "Bea Jones", "Dan Rider", "Gus Hill", "Sly Fox"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function texts(c) return list(c:visibleTexts(), " | ") end
local function has(c, pattern, plain) return #c:findText(pattern, false, plain) > 0 end

local function openTab(c, tab)
	c.W.db.coach = true
	c.W.UI.Toggle(true)
	c.world:advance(2.5)
	c:clickText(tab or "Drive")
	c.world:advance(1)
end

---------------------------------------------------------------------------
-- timers (#27): no idle OnUpdate on queue rows; the mini ticker only while floating
---------------------------------------------------------------------------

test("r6 ui: timers - queue rows run an OnUpdate only while pressed; the long press still opens the menu", function()
	local w = newWorld()
	local a = w:addClient(T.ANA, { spot = "Undercity", class = "WARLOCK" })
	w:advance(15)
	local DR = a.W.Drive
	a.W.Char().wizard = true
	local c = { name = DAN, key = key(DAN), state = "queued", at = a.env.GetTime(), source = "whisper" }
	DR.Sorted = function() return { c } end
	DR.customers = { [key(DAN)] = c }
	openTab(a)
	local v = a.W.Driver.ui.console
	local row = v.rows[1]
	ok(row:IsShown(), "a row")
	for i, r in ipairs(v.rows) do eq(S[r].scripts.OnUpdate, nil, "row " .. i .. " idle: no OnUpdate") end
	-- press and hold
	local menus = 0
	local open = a.W.Driver.OpenMenu
	a.W.Driver.OpenMenu = function(...) menus = menus + 1 end
	H.runScript(row, "OnMouseDown", "LeftButton")
	ok(S[row].scripts.OnUpdate ~= nil, "pressed: the hold timer runs")
	w:advance(0.6)
	eq(menus, 1, "the long press opened the menu")
	eq(S[row].scripts.OnUpdate, nil, "and the timer stopped")
	H.runScript(row, "OnMouseDown", "LeftButton")
	H.runScript(row, "OnMouseUp", "LeftButton")
	eq(S[row].scripts.OnUpdate, nil, "let go: stopped")
	H.runScript(row, "OnMouseDown", "LeftButton")
	H.runScript(row, "OnLeave")
	eq(S[row].scripts.OnUpdate, nil, "left: stopped")
	a.W.Driver.OpenMenu = open
	clean(w)
end)

---------------------------------------------------------------------------
-- repeat (#19): "3rd ride with you" on the queue row
---------------------------------------------------------------------------

test("r6 ui: repeat - a returning rider's row says '3rd ride with you'; a first ride says nothing", function()
	local w = newWorld()
	local a = w:addClient(T.ANA, { spot = "Undercity", class = "WARLOCK" })
	w:advance(15)
	local DR = a.W.Drive
	a.W.Char().wizard = true
	local t0 = a.env.GetTime()
	local cs = { { name = DAN, key = key(DAN), state = "queued", at = t0, source = "whisper" },
		{ name = GUS, key = key(GUS), state = "queued", at = t0, source = "wuber" } }
	DR.Sorted = function() return cs end
	DR.customers = { [key(DAN)] = cs[1], [key(GUS)] = cs[2] }
	local counts = { [DAN] = 2, [GUS] = 0 }
	DR.RideCount = function(name) return counts[name] or 0 end
	openTab(a)
	local v = a.W.Driver.ui.console
	ok(v.rows[1].again:IsShown(), "Dan's chip")
	ok(has(a, "3rd ride with you", true), texts(a))
	ok(not (v.rows[2].again and v.rows[2].again:IsShown()), "Gus: first ride, no chip")
	-- the count is cached until a payment
	counts[GUS] = 1
	a.W.Fire("DRIVE_PAID", GUS, 5000, 0, nil, true, "t", 5000)
	a.W.Driver.RefreshNow()
	w:advance(1)
	ok(has(a, "2nd ride with you", true), "after a payment: " .. texts(a))
	eq(a.W.Driver.RideCount("Nobody"), 0)
	clean(w)
end)
