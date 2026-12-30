-- Cases taken out of tests/mutation/b17_ui_drive_guards_test.lua when version 3 was split up: they look at the screens of the part "commands" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	opts = opts or {}
	local c = w:addClient(opts.name or "Ana Smith", {
		spot = opts.spot or "Orgrimmar",
		class = opts.class or "WARLOCK",
		faction = opts.faction or "Horde",
		saved = opts.saved,
	})
	w:advance(2)
	return w, c, c.W, c.W.Drive, c.W.UI
end

-- guards Wuber/UI/Bug.lua:223 (cmp <->>=: ago formats under 60s as seconds and >= 60s as minutes)
test("mutation b17 bug formats recent error age in seconds and older in minutes", function()
	local w, c, W, _, UI = setupClient()
	local now = c.env.GetTime()
	W.errorLog = {
		{ at = now - 20, where = "test", text = "recent err", n = 1 },
		{ at = now - 180, where = "test", text = "older err", n = 1 },
	}
	local rep = UI.Bug.Report("")
	ok(rep:find("20 s ago", 1, true) ~= nil, "20s error formatted in seconds")
	ok(rep:find("3 min ago", 1, true) ~= nil, "180s error formatted in minutes")
	T.clean(w)
end)

-- guards Wuber/UI/Bug.lua:224 (cmp <->>=: ago formats >= 3600s as hours)
test("mutation b17 bug formats hour-old error age in hours", function()
	local w, c, W, _, UI = setupClient()
	w:advance(7200)
	local now = c.env.GetTime()
	W.errorLog = { { at = now - 7200, where = "test", text = "ancient err", n = 1 } }
	local rep = UI.Bug.Report("")
	ok(rep:find("2 h ago", 1, true) ~= nil, "7200s error formatted in hours")
	T.clean(w)
end)

-- guards Wuber/UI/Bug.lua:231 (cmp >-><=: long error line over 200 chars is truncated with ellipsis)
test("mutation b17 bug truncates error lines longer than 200 characters", function()
	local w, c, W, _, UI = setupClient()
	local now = c.env.GetTime()
	W.errorLog = { { at = now, where = "test", text = string.rep("a", 240), n = 1 } }
	local rep = UI.Bug.Report("")
	ok(rep:find("%.%.%.") ~= nil, "long error line truncated with ellipsis")
	ok(rep:find(string.rep("a", 220), 1, true) == nil, "full 220-char run is not present")
	T.clean(w)
end)

-- guards Wuber/UI/Bug.lua:239 (if cond negated: event named RITUAL is shown as SUMMON PORTAL)
test("mutation b17 bug rewrites RITUAL event name as SUMMON PORTAL", function()
	local w, c, W, _, UI = setupClient()
	local now = c.env.GetTime()
	W.eventLog = { { at = now, name = "RITUAL", n = 1 } }
	local rep = UI.Bug.Report("")
	ok(rep:find("SUMMON PORTAL", 1, true) ~= nil, "RITUAL shown as SUMMON PORTAL")
	T.clean(w)
end)

-- guards Wuber/UI/Bug.lua:280 (swap and->or: service reports not driving for rider and open for open driver)
test("mutation b17 bug reports Service not driving for rider and open for open driver", function()
	local w, c, W, DR, UI = setupClient({ class = "MAGE" })
	local rep1 = UI.Bug.Report("")
	ok(rep1:find("\nRole: rider, ", 1, true) ~= nil, "rider reports not driving")
	local origRole, origOpen = DR.Role, DR.IsOpen
	DR.Role = function() return "driver" end
	DR.IsOpen = function() return true end
	local rep2 = UI.Bug.Report("")
	DR.IsOpen = function() return false end
	local rep3 = UI.Bug.Report("")
	DR.Role, DR.IsOpen = origRole, origOpen
	ok(rep2:find("\nRole: driver, open, ", 1, true) ~= nil, "open driver reports open")
	ok(rep3:find("\nRole: driver, closed, ", 1, true) ~= nil, "closed driver reports closed")
	T.clean(w)
end)

-- guards Wuber/UI/Bug.lua:342 (cmp ~=->==: addonNames excludes Wuber and Blizzard_* and includes third-party addons)
test("mutation b17 bug lists loaded third-party addons and excludes Wuber and Blizzard addons", function()
	local w, c, W, _, UI = setupClient()
	local origC = c.env.C_AddOns
	local addons = { "Wuber", "Blizzard_CombatLog", "Bagnon" }
	c.env.C_AddOns = {
		GetNumAddOns = function() return #addons end,
		GetAddOnInfo = function(i) return addons[i] end,
		IsAddOnLoaded = function() return true end,
	}
	local rep = UI.Bug.Report("")
	c.env.C_AddOns = origC
	ok(rep:find("Other addons: 1 loaded", 1, true) ~= nil, "only 1 third-party addon counted")
	ok(rep:find("Bagnon", 1, true) ~= nil, "third-party addon listed")
	ok(rep:find("Blizzard_CombatLog", 1, true) == nil, "Blizzard addon excluded")
	T.clean(w)
end)
