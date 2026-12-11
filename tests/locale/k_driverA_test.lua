-- Localisation of the driver's console words (Wuber/UI/Driver/Build, Draw, Mini, State, Console, Rows, Raid, Demand):
-- the sentences that were English pieces glued together are whole keys with places now. A made-up German pack marks
-- each key with "[de] " (its places filled in), and an English client reads the old English byte for byte.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local KEYS = {
	"You can advertise again in %d min", "Driving: %s · %s · %s today", "%d rider", "%d riders", "%d shard", "%d shards",
	"Soul Shards: you %s.", "Whisper word: %s · or the Wuber app", "owes %s", "paid %s", "summoning (%s)", "summon again (try %d)",
	"%s left without paying: blocked. Click to undo.", "%s is unblocked", "Couldn't offer a raincheck to %s",
	"No raincheck for this ride: only a ride paid by trade that failed before %s arrived",
	"Raiders (%d)", "Not here (%d)", "Summoned tonight: %s", "%d waiting", "Today's takings · %s", "Open", "Paused", "you",
	"Nobody at %s right now", "Blocked (%d)", "Blocked", "It can take a while. That is normal.",
}

local function germanPack(L) for _, k in ipairs(KEYS) do L[k] = "[de] " .. k end end

-- a driver, open, whose toasts are collected
local function setup()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	local toasts = {}
	d.W.UI.Toast = function(text) toasts[#toasts + 1] = tostring(text) end
	return w, d, toasts
end

local function seen(d) return table.concat(d:visibleTexts(), " | ") end
local function shows(d, text) return #d:findText(text, false, true) > 0 end

test("locale k driverA: words built from pieces read the client's language, places filled in", function()
	local w, d, toasts = setup()
	local W = d.W
	local D = W.Driver
	W.Locale.Use("deDE", germanPack)
	-- State
	eq(D.AdvertWhy("wait", 120), "[de] You can advertise again in 2 min", "State: the advert wait")
	-- Rows: the row's words and its right-hand text
	local what, right = D.Describe({ state = "arrived", price = 5000, paid = 2000 })
	eq(what, "[de] paid 20s", "Rows: the paid words")
	eq(right, "[de] owes 30s", "Rows: the owed words")
	eq((D.Describe({ state = "summoning", caster = W.myKey })), "[de] summoning ([de] you)", "Rows: who summons")
	eq((D.DescribeRaid({ state = "joined", tries = 1, key = "x y", name = "X Y" })), "[de] summon again (try 2)", "Rows: the raider's retry")
	D.GiveRaincheck({ name = "Bea Jones" })
	eq(toasts[#toasts], "[de] No raincheck for this ride: only a ride paid by trade that failed before Bea arrived", "Rows: the raincheck toast")
	-- Mini: the minimap line, the blocked toast
	eq(W.UI.DriveSummary(), "[de] Driving: [de] Open · [de] 0 riders · 0g today", "Mini: the summary")
	W.Fire("DRIVE_BLOCKED", "Bea Jones", nil, true)
	eq(toasts[#toasts], "[de] Bea left without paying: blocked. Click to undo.", "Mini: the blocked toast")
	-- Draw: the fuel tip, the shard words and the empty list on screen
	eq((select(3, D.FuelInfo())), "[de] Soul Shards: you 10. Each summon uses one.", "Draw: the fuel tip")
	T.openDrive(d)
	D.Refresh(true)
	w:advance(1)
	-- (2.6.0) the strip says the number and shows the soul shard picture; the translated count words are the gauge's tooltip
	local fuel = D.ui.console.status.fuel
	ok(shows(d, "10") and not shows(d, "[de] 10 shards"), "Draw: the shard count on the strip is the number alone (" .. seen(d) .. ")")
	eq(fuel.wuberTip.title(fuel), "[de] 10 shards", "Draw: the translated count words are the gauge's tooltip title")
	ok(shows(d, "[de] It can take a while. That is normal."), "Draw: the waiting room (" .. seen(d) .. ")")
	ok(shows(d, "[de] Blocked"), "Draw: the Blocked link (" .. seen(d) .. ")")
	local origRole = W.Drive.Role
	W.Drive.Role = function() return "helper" end
	D.Refresh(true)
	w:advance(1)
	ok(shows(d, "[de] Whisper word: summon · or the Wuber app"), "Draw: the waiting line (" .. seen(d) .. ")")
	W.Drive.Role = origRole
	T.clean(w)
end)

test("locale k driverA: the same words on an English client are the old English, byte for byte", function()
	local w, d, toasts = setup()
	local W = d.W
	local D = W.Driver
	eq(D.AdvertWhy("wait", 120), "You can advertise again in 2 min", "State: the advert wait")
	local what, right = D.Describe({ state = "arrived", price = 5000, paid = 2000 })
	eq(what, "paid 20s", "Rows: the paid words")
	eq(right, "owes 30s", "Rows: the owed words")
	eq((D.Describe({ state = "summoning", caster = W.myKey })), "summoning (you)", "Rows: who summons")
	eq((D.DescribeRaid({ state = "joined", tries = 1, key = "x y", name = "X Y" })), "summon again (try 2)", "Rows: the raider's retry")
	D.GiveRaincheck({ name = "Bea Jones" })
	eq(toasts[#toasts], "No raincheck for this ride: only a ride paid by trade that failed before Bea arrived", "Rows: the raincheck toast")
	eq(W.UI.DriveSummary(), "Driving: Open · 0 riders · 0g today", "Mini: the summary")
	W.Fire("DRIVE_BLOCKED", "Bea Jones", nil, true)
	eq(toasts[#toasts], "Bea left without paying: blocked. Click to undo.", "Mini: the blocked toast")
	eq((select(3, D.FuelInfo())), "Soul Shards: you 10. Each summon uses one.", "Draw: the fuel tip")
	T.openDrive(d)
	D.Refresh(true)
	w:advance(1)
	local fuel = D.ui.console.status.fuel
	ok(shows(d, "10") and not shows(d, "10 shards"), "Draw: the shard count is the number alone (" .. seen(d) .. ")")
	eq(fuel.wuberTip.title(fuel), "10 shards", "Draw: the count words are the gauge's tooltip title, the old English")
	ok(shows(d, "It can take a while. That is normal."), "Draw: the waiting room (" .. seen(d) .. ")")
	local origRole = W.Drive.Role
	W.Drive.Role = function() return "helper" end
	D.Refresh(true)
	w:advance(1)
	ok(shows(d, "Whisper word: summon · or the Wuber app"), "Draw: the waiting line (" .. seen(d) .. ")")
	W.Drive.Role = origRole
	D.Refresh(true)
	w:advance(1)
	ok(shows(d, "(0)"), "Build: the take's short count (" .. seen(d) .. ")")
	T.clean(w)
end)

-- raid mode: the Raid screen's headings (Raid.lua) are whole keys with the count or the number filled in
local function raidDriver(pack)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	if pack then d.W.Locale.Use("deDE", germanPack) end
	d.W.Drive.SetMode("raid")
	T.openDrive(d)
	d.W.Driver.Refresh(true)
	w:advance(2)
	return w, d
end

test("locale k driverA: the raid screen's headings read the client's language, count filled in", function()
	local w, d = raidDriver(true)
	ok(shows(d, "[de] Not here (0)"), "Raid: the Not here heading (" .. seen(d) .. ")")
	ok(shows(d, "[de] Summoned tonight: 0"), "Raid: the tonight line (" .. seen(d) .. ")")
	T.clean(w)
end)

test("locale k driverA: the raid screen's headings on an English client are the old English", function()
	local w, d = raidDriver(false)
	ok(shows(d, "Not here (0)"), "Raid: the Not here heading (" .. seen(d) .. ")")
	ok(shows(d, "Summoned tonight: 0"), "Raid: the tonight line (" .. seen(d) .. ")")
	T.clean(w)
end)
