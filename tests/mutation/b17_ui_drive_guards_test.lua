-- Mutation run guards for Wuber/UI/WhatsNew.lua, Wuber/UI/Minimap.lua,
-- Wuber/UI/Bug.lua, Wuber/Drive/Rank.lua, and Wuber/Drive/Log.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local SRC = dofile(T.dir .. "/lib/srctext.lua") -- (anchors) the version from Wuber/Core/Base.lua, never a literal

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

---------------------------------------------------------------------------
-- UI.WhatsNew
---------------------------------------------------------------------------

-- guards Wuber/UI/WhatsNew.lua:79 (cmp ~=->==: already seen version does not re-queue on login)
test("mutation b17 whatsnew seen version is not queued again on login", function()
	local w, c, W = setupClient({ saved = { Wuber = { coach = true, newsSeen = SRC.release() } } })
	local Mod = W.Mod("UI.WhatsNew")
	eq(Mod.Pending(), nil, "already seen version is not pending")
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:83 (if cond negated: fresh install records newsSeen silently without showing card)
test("mutation b17 whatsnew fresh install records version silently without pending card", function()
	local w, c, W = setupClient({ saved = { Wuber = {} } })
	local Mod = W.Mod("UI.WhatsNew")
	eq(Mod.Pending(), nil, "fresh install has no pending card")
	ok(W.db.newsSeen ~= nil, "fresh install records newsSeen")
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:104 (cmp ==->~=: Block returns flight while on taxi)
test("mutation b17 whatsnew Block returns flight while on taxi", function()
	local w, c, W = setupClient()
	local Mod = W.Mod("UI.WhatsNew")
	w:advance(10)
	local orig = W.OnTaxi
	W.OnTaxi = function() return false end
	ok(Mod.Block() ~= "flight", "not blocked by flight when off taxi")
	W.OnTaxi = function() return true end
	eq(Mod.Block(), "flight", "blocked by flight when on taxi")
	W.OnTaxi = orig
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:105 (cmp ==->~=: Block returns toast while toast is showing)
test("mutation b17 whatsnew Block returns toast while toast is showing", function()
	local w, c, W, _, UI = setupClient()
	local Mod = W.Mod("UI.WhatsNew")
	w:advance(10)
	local orig = UI.ToastShowing
	UI.ToastShowing = function() return false end
	ok(Mod.Block() ~= "toast", "not blocked by toast when none showing")
	UI.ToastShowing = function() return true end
	eq(Mod.Block(), "toast", "blocked by toast when toast is showing")
	UI.ToastShowing = orig
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:129 (if cond negated: Why reports no room when Show failed for lack of room)
test("mutation b17 whatsnew Why reports no room when screen cannot fit card", function()
	local w, c, W = setupClient()
	local Mod = W.Mod("UI.WhatsNew")
	w:advance(10)
	local uiParent = c.env.UIParent
	local origW, origH = uiParent.GetWidth, uiParent.GetHeight
	uiParent.GetWidth = function() return 100 end
	uiParent.GetHeight = function() return 100 end
	eq(Mod.Show("2.4.7"), false, "Show returns false when screen too small")
	local why = Mod.Why()
	uiParent.GetWidth, uiParent.GetHeight = origW, origH
	ok(type(why) == "string" and why:find("no room", 1, true) ~= nil, "Why reports no room")
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:339 (if cond negated: Expand returns false when card is hidden)
test("mutation b17 whatsnew Expand returns false when card is hidden and true when shown", function()
	local w, c, W = setupClient()
	local Mod = W.Mod("UI.WhatsNew")
	Mod.Hide()
	eq(Mod.Expand(), false, "Expand returns false when hidden")
	ok(Mod.Show("2.4.7", false), "Show succeeds in collapsed mode")
	eq(Mod.Expand(), true, "Expand returns true when shown")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- UI.Minimap
---------------------------------------------------------------------------

-- guards Wuber/UI/Minimap.lua:89 (cmp ==->~=: placeMinimap does not move button in combat lockdown)
test("mutation b17 minimap placeMinimap does not move button during combat lockdown", function()
	local w, c, W = setupClient()
	local Mod = W.Mod("UI.Minimap")
	local b = c.env.WuberMinimapButton
	ok(b ~= nil, "minimap button exists")
	W.db.minimapAngle = 215
	Mod.placeMinimap(b)
	local _, _, _, x0, y0 = b:GetPoint(1)
	W.db.minimapAngle = 45
	local origCombat = c.env.InCombatLockdown
	c.env.InCombatLockdown = function() return true end
	Mod.placeMinimap(b)
	c.env.InCombatLockdown = origCombat
	local _, _, _, x1, y1 = b:GetPoint(1)
	eq(x1, x0, "x unchanged in combat")
	eq(y1, y0, "y unchanged in combat")
	T.clean(w)
end)

-- guards Wuber/UI/Minimap.lua:88 (cmp ~=->==: placeMinimap leaves button alone when reparented by collector)
test("mutation b17 minimap placeMinimap leaves reparented button untouched", function()
	local w, c, W = setupClient()
	local Mod = W.Mod("UI.Minimap")
	local b = c.env.WuberMinimapButton
	local collector = c.env.CreateFrame("Frame", "FakeMinimapCollector", c.env.UIParent)
	b:SetParent(collector)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", collector, "TOPLEFT", 12, -14)
	W.db.minimapAngle = 90
	Mod.placeMinimap(b)
	local p, rel, _, x, y = b:GetPoint(1)
	eq(p, "TOPLEFT", "point kept")
	eq(rel, collector, "parent anchor kept")
	eq(x, 12, "x kept")
	eq(y, -14, "y kept")
	T.clean(w)
end)

-- guards Wuber/UI/Minimap.lua:101 (cmp ~=->==: MayPause respects Driver.CanPause)
test("mutation b17 minimap MayPause respects Driver CanPause", function()
	local w, c, W, _, UI = setupClient()
	W.Driver = W.Driver or {}
	local orig = W.Driver.CanPause
	W.Driver.CanPause = function() return false end
	eq(UI.MayPause(), false, "MayPause is false when CanPause returns false")
	W.Driver.CanPause = function() return true end
	eq(UI.MayPause(), true, "MayPause is true when CanPause returns true")
	W.Driver.CanPause = orig
	T.clean(w)
end)

-- guards Wuber/UI/Minimap.lua:132 (cmp ==->~=: left-click toggles window rather than opening drive tab)
test("mutation b17 minimap left click toggles main window", function()
	local w, c, W, _, UI = setupClient()
	local b = c.env.WuberMinimapButton
	eq(UI.IsShown(), false, "window starts hidden")
	c:clickOn(b)
	eq(UI.IsShown(), true, "left-click opens main window")
	c:clickOn(b)
	w:advance(1)
	eq(UI.IsShown(), false, "second left-click closes main window")
	T.clean(w)
end)

-- guards Wuber/UI/Minimap.lua:204 (cmp ~=->==: FlashMinimap updates pulse colour when colour changes)
test("mutation b17 minimap FlashMinimap switches pulse colour from magenta to gold", function()
	local w, c, W, _, UI = setupClient()
	local b = c.env.WuberMinimapButton
	UI.FlashMinimap(true, "magenta")
	eq(b.pulseColour, "magenta", "pulse starts magenta")
	UI.FlashMinimap(true, "gold")
	eq(b.pulseColour, "gold", "pulse switches to gold")
	UI.FlashMinimap(false)
	T.clean(w)
end)

-- guards Wuber/UI/Minimap.lua:234 (cmp ==->~=: RefreshMinimap shows badge only when an open driver exists)
test("mutation b17 minimap RefreshMinimap shows badge only when a driver is open", function()
	local w, c, W, _, UI = setupClient()
	local b = c.env.WuberMinimapButton
	local origDrivers = UI.Drivers
	UI.Drivers = function() return { { state = "closed" } } end
	UI.RefreshMinimap()
	eq(b.badge:IsShown(), false, "badge hidden when no driver is open")
	UI.Drivers = function() return { { state = "open" } } end
	UI.RefreshMinimap()
	eq(b.badge:IsShown(), true, "badge shown when a driver is open")
	UI.Drivers = origDrivers
	T.clean(w)
end)

---------------------------------------------------------------------------
-- UI.Bug
---------------------------------------------------------------------------

-- guards Wuber/UI/Bug.lua:51 (cmp <->>=: plain ignores 1-char names and keeps 2+ char names)
test("mutation b17 bug anonymises known two-char name and ignores one-char name", function()
	local w, c, W, _, UI = setupClient()
	W.drivers = W.drivers or {}
	W.drivers["al"] = { name = "Al" }
	W.drivers["x"] = { name = "X" }
	local rep = UI.Bug.Report("Al and X tested this")
	ok(rep:find("player 1", 1, true) ~= nil, "two-char name Al is anonymised")
	ok(rep:find(" X ", 1, true) ~= nil, "one-char name X is not treated as a player name")
	T.clean(w)
end)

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
	ok(rep1:find("Service: not driving", 1, true) ~= nil, "rider reports not driving")
	local origRole, origBeacon = DR.Role, W.DriverBeacon
	DR.Role = function() return "driver" end
	W.DriverBeacon = function() return { state = "open" } end
	local rep2 = UI.Bug.Report("")
	DR.Role, W.DriverBeacon = origRole, origBeacon
	ok(rep2:find("Service: open", 1, true) ~= nil, "open driver reports open")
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

---------------------------------------------------------------------------
-- Drive.Rank
---------------------------------------------------------------------------

-- guards Wuber/Drive/Rank.lua:45 (cmp <->>=: ensureRank floors fractional rank count on increment)
test("mutation b17 rank floors fractional rank count when recording verified arrival", function()
	local w, c, W, DR = setupClient()
	local Mod = W.Mod("Drive.Rank")
	W.Char().rank = { n = 4.9, seen = {} }
	DR.customers = { ["bob"] = { key = "bob", wuberRide = "r-floor", tries = 1 } }
	eq(Mod.heard("Bob", "Bob", "bob", { "r-floor" }), true, "valid arrival counted")
	eq(DR.RankCount(), 5, "4.9 floored to 4 then incremented to 5")
	T.clean(w)
end)

-- guards Wuber/Drive/Rank.lua:97 (cmp ==->~=: heard rejects self-report and accepts other riders)
test("mutation b17 rank heard rejects self-report matching myKey", function()
	local w, c, W, DR = setupClient()
	local Mod = W.Mod("Drive.Rank")
	local me = W.myKey
	DR.customers = {
		[me] = { key = me, wuberRide = "r-self", tries = 1 },
		["bob"] = { key = "bob", wuberRide = "r-other-ok", tries = 1 },
	}
	eq(Mod.heard("Ana Smith", "Ana Smith", me, { "r-self" }), false, "self-report rejected")
	eq(Mod.heard("Bob", "Bob", "bob", { "r-other-ok" }), true, "other rider accepted")
	T.clean(w)
end)

-- guards Wuber/Drive/Rank.lua:100 (cmp >-><=: heard rejects ride id longer than 24 characters)
test("mutation b17 rank heard rejects ride id longer than 24 chars", function()
	local w, c, W, DR = setupClient()
	local Mod = W.Mod("Drive.Rank")
	local longId = string.rep("x", 25)
	DR.customers = { ["bob"] = { key = "bob", wuberRide = longId, tries = 1 } }
	eq(Mod.heard("Bob", "Bob", "bob", { longId }), false, "overlong ride id rejected")
	T.clean(w)
end)

-- guards Wuber/Drive/Rank.lua:101 (if cond negated: heard rejects duplicate ride id in same session)
test("mutation b17 rank heard rejects duplicate ride id across riders in same session", function()
	local w, c, W, DR = setupClient()
	local Mod = W.Mod("Drive.Rank")
	DR.customers = {
		["bob"] = { key = "bob", wuberRide = "r-dup", tries = 1 },
		["cal"] = { key = "cal", wuberRide = "r-dup", tries = 1 },
	}
	eq(Mod.heard("Bob", "Bob", "bob", { "r-dup" }), true, "first arrival with id accepted")
	eq(Mod.heard("Cal", "Cal", "cal", { "r-dup" }), false, "second arrival with same id rejected")
	T.clean(w)
end)

-- guards Wuber/Drive/Rank.lua:106 (cmp ~=->==: heard rejects mismatched wuberRide id)
test("mutation b17 rank heard rejects mismatched wuberRide id", function()
	local w, c, W, DR = setupClient()
	local Mod = W.Mod("Drive.Rank")
	DR.customers = { ["bob"] = { key = "bob", wuberRide = "r-expected", tries = 1 } }
	eq(Mod.heard("Bob", "Bob", "bob", { "r-other" }), false, "mismatched ride id rejected")
	T.clean(w)
end)

-- guards Wuber/Drive/Rank.lua:107 (cmp <->>=: heard rejects customer with zero summon tries)
test("mutation b17 rank heard rejects customer with zero summon tries", function()
	local w, c, W, DR = setupClient()
	local Mod = W.Mod("Drive.Rank")
	DR.customers = { ["bob"] = { key = "bob", wuberRide = "r-zero", tries = 0 } }
	eq(Mod.heard("Bob", "Bob", "bob", { "r-zero" }), false, "zero tries rejected")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Drive.Log
---------------------------------------------------------------------------

-- guards Wuber/Drive/Log.lua:140 (cmp <=->>: trim does not drop rides when under cap)
test("mutation b17 log LogRide keeps entries when under cap", function()
	local w, c, W, DR = setupClient()
	DR.LogRide(10000, "Bob", "t", 10000)
	eq(#DR.Log().rides, 1, "ride entry kept when under cap")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:211 (cmp >=-><: RaidCount includes only hours at or after since)
test("mutation b17 log RaidCount counts only hours from since onward", function()
	local w, c, W, DR = setupClient()
	local l = DR.Log()
	local now = c.env.time()
	local oldHk = c.env.date("%Y%m%d%H", now - 10 * 3600)
	local curHk = c.env.date("%Y%m%d%H", now)
	l.raid[oldHk] = 5
	l.raid[curHk] = 2
	eq(DR.RaidCount(now - 2 * 3600), 2, "only recent raid hour counted")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:231 (swap and->or: LogNet accepts both wreq and wdec)
test("mutation b17 log LogNet records both wreq and wdec", function()
	local w, c, W, DR = setupClient()
	DR.LogNet("wreq")
	DR.LogNet("wdec")
	local tot = DR.LogTotals(0)
	eq(tot.wreq, 1, "wreq incremented")
	eq(tot.wdec, 1, "wdec incremented")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:296 (cmp ~=->==: Rivals excludes self and counts other drivers)
test("mutation b17 log Rivals excludes self and counts other drivers", function()
	local w, c, W, DR = setupClient()
	local me = W.Key(W.Me())
	W.drivers = {
		[me] = { name = W.Me(), state = "open" },
		["rival one"] = { name = "Rival One", state = "open" },
		["rival two"] = { name = "Rival Two", state = "open" },
	}
	eq(DR.Rivals(), 2, "counts two rivals and excludes self")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:423 (cmp ~=->==: RestoreStats rejects non-table and restores table)
test("mutation b17 log RestoreStats rejects non-table and restores removed stats", function()
	local w, c, W, DR = setupClient()
	eq(DR.RestoreStats(nil), false, "nil returns false")
	W.db.drive.stats = { rides = 3, copper = 5000, tips = 500 }
	local removed = DR.ResetStats()
	local ever = DR.Stats()
	eq(ever.rides, 0, "reset cleared rides")
	eq(DR.RestoreStats(removed), true, "RestoreStats returns true")
	ever = DR.Stats()
	eq(ever.rides, 3, "rides restored")
	eq(ever.copper, 5000, "copper restored")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:600 (cmp <=->>: tipOf returns 0 when price is 0 and copper-price when price > 0)
test("mutation b17 log LogTotals computes tips only when price is positive", function()
	local w, c, W, DR = setupClient()
	DR.LogRide(15000, "Bob", "t", 10000)
	DR.LogRide(10000, "Cal", "t", 0)
	local tot = DR.LogTotals(0)
	eq(tot.tips, 5000, "tip is 5000 from priced ride and 0 from unpriced ride")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:953 (cmp <->>=: LogPrune drops hours older than 120 days and keeps current hour)
test("mutation b17 log LogPrune removes expired hour keys and keeps current hour", function()
	local w, c, W, DR = setupClient()
	local l = DR.Log()
	local now = c.env.time()
	local curHk = c.env.date("%Y%m%d%H", now)
	l.open["2020010100"] = 10
	l.open[curHk] = 15
	DR.LogPrune()
	eq(l.open["2020010100"], nil, "expired hour key pruned")
	eq(l.open[curHk], 15, "current hour key kept")
	T.clean(w)
end)
