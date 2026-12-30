-- Cases taken out of tests/round15_a.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local S = H.state
local ANITA, TESTCHAR, BOB = T.ANITA, T.TESTCHAR, T.BOB
local DRIVER_TIP = "Pioneer Driver: one of Wuber's first drivers"
local DAN, EVE, FARRA = "Dan Rider", "Eve Night", "Farra Way"

-- this client's fake lists (EU-PvE, the harness's ruleset); returns the restorer
local function fake(c, riders, drivers)
	local W = c.W
	local shipped = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = riders or {} }, drivers = { ["EU-PvE"] = drivers or {} } }
	return function() W.PIONEERS = shipped end
end

local function shown(f) return f ~= nil and H.visible(f) end

local function tipOf(c, f)
	local gt = c.env.GameTooltip
	S[gt].tipLines = {}
	local fn = S[f].scripts and S[f].scripts.OnEnter
	ok(fn, "the frame has a tooltip")
	fn(f)
	local out = {}
	for _, l in ipairs(S[gt].tipLines or {}) do out[#out + 1] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l) end
	return table.concat(out, "\n")
end

-- a driver (Bob) with the console open and a stubbed queue (as tests/ui/driver/customers_test.lua)
local function console(queue, before)
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local a = T.driver(w, BOB, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	if before then before(a) end
	DR.Sorted = function() return queue end
	DR.customers = {}
	for _, c in ipairs(queue) do DR.customers[c.key] = c end
	DR.IsOpen = function() return true end
	T.openDrive(a)
	if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("console") end
	w:advance(2)
	W.Driver.RefreshNow()
	w:advance(1)
	return w, a, W
end

local function rider(name, o)
	local c = { name = name, key = name:lower(), state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

test("r15 a: the driver's own console header shows his Pioneer Driver badge (with its tooltip); the status still lays out", function()
	local restore
	local w, a, W = console({ rider(DAN) }, function(c) restore = fake(c, {}, { BOB }) end)
	local s = W.Driver.ui.console.status
	ok(shown(s.pioneer), "the badge in the header")
	eq(s.pioneer.kind, "driver")
	ok(S[s.pioneer].mouse, "it has its own tooltip")
	ok(tipOf(a, s.pioneer):find(DRIVER_TIP, 1, true), "the tooltip")
	eq(s.pioneerShift, 20, "the dot moved right of it")
	ok(H.visible(s.word) or H.visible(W.Driver.ui.console.slot), "the state still shows: on the strip, or once on the big button")
	restore()
	W.Driver.RefreshNow()
	w:advance(1)
	ok(not s.pioneer:IsShown(), "lists empty: gone")
	eq(s.pioneerShift, 0, "the dot back")
	T.clean(w)
end)
