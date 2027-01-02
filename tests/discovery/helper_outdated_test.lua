-- Proof tests for 2.6.4 step 07h: "Your Wuber Helper is out of date: wuber.io/helper"
-- (4.2.1) The Helper is retired and that line is gone: W.HelperOutdated still says what the Helper's file says, and Settings shows no
-- such line in any of these cases.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses
local newWorld, clean = T.newWorld, T.clean

local OUTDATED_LINE = "Your Wuber Helper is out of date: wuber.io/helper"

local function helperClient(w, name, opts)
	opts = opts or {}
	local c = w:addClient(name or "Rider One", {
		spot = "Orgrimmar",
		class = "WARLOCK",
		faction = opts.faction or "Horde",
		realm = opts.realm or "CAMWOW US4 Realm 1 PvE",
		allowMissing = true,
		saved = opts.db and { Wuber = opts.db } or nil,
	})
	if opts.isMac then
		c.env.IsMacClient = function() return true end
	end
	if opts.helperData ~= nil then
		c.env.WuberHelperData = opts.helperData
		c.W.Mod("Net.Discovery").loadHelperList()
	end
	return c
end

local function openDrivingSettings(w, c)
	c.W.UI.Toggle("settings")
	w:advance(0.1)
	if c.W.UI.OpenSettings then
		c.W.UI.OpenSettings("driving")
		w:advance(0.1)
	end
	w:advance(3) -- (Settings draws one card after the other)
	return c
end

-- what Settings, Driving says about the Helper, and how often Wuber says that it is out of date or where to get it: in anything it
-- made, on show or not
local function starterNoteText(c) return P.words(c) end
local function countOutdatedInSettings(c)
	return #c:findText(OUTDATED_LINE, true, true) + #c:findText("Helper is out of date", true, true) + #c:findText("wuber.io/helper", true, true)
end

test("helper outdated: no WuberHelperData or v ~= 1 -> false, no line", function()
	local w = newWorld({ realm = "CAMWOW US4 Realm 1 PvE" })
	local cNone = helperClient(w, "No Helper")
	local cBadV = helperClient(w, "Bad Version", {
		helperData = { v = 2, made = 1765093320 },
	})
	w:advance(1)
	eq(type(cNone.W.HelperOutdated), "function", "W.HelperOutdated exists")
	eq(cNone.W.HelperOutdated(), false, "no WuberHelperData -> false")
	eq(cBadV.W.HelperOutdated(), false, "v ~= 1 -> false")

	local rowsNone = openDrivingSettings(w, cNone)
	eq(countOutdatedInSettings(rowsNone), 0, "no WuberHelperData -> no line in Settings")
	local rowsBadV = openDrivingSettings(w, cBadV)
	eq(countOutdatedInSettings(rowsBadV), 0, "v ~= 1 -> no line in Settings")
	clean(w)
end)

test("helper outdated: missing helper field or 1.0.6 -> true; 1.0.7 and 1.0.10 -> false; no line for any, the list line stays", function()
	local w = newWorld({ realm = "CAMWOW US4 Realm 1 PvE" })
	local base = {
		v = 1,
		made = 1765093320,
		["US-PvE"] = { H = { "Mia Farwalker|d|1765091400|3" } },
	}
	local function copyWith(helperVer)
		local d = { v = base.v, made = base.made, ["US-PvE"] = base["US-PvE"], helper = helperVer }
		return d
	end

	local cNoField = helperClient(w, "No Field", { helperData = copyWith(nil) })
	local c106 = helperClient(w, "Old OneOhSix", { helperData = copyWith("1.0.6") })
	local c107 = helperClient(w, "Cur OneOhSeven", { helperData = copyWith("1.0.7") })
	local c1010 = helperClient(w, "New OneOhTen", { helperData = copyWith("1.0.10") })
	w:advance(1)

	eq(cNoField.W.HelperOutdated(), true, "missing helper field -> outdated")
	eq(c106.W.HelperOutdated(), true, "1.0.6 -> outdated")
	eq(c107.W.HelperOutdated(), false, "1.0.7 -> not outdated")
	eq(c1010.W.HelperOutdated(), false, "1.0.10 -> not outdated")

	local rNoField = openDrivingSettings(w, cNoField)
	eq(countOutdatedInSettings(rNoField), 0, "missing helper field -> no outdated line")
	ok(starterNoteText(rNoField):find("1 names from the Wuber Helper", 1, true), "missing helper field keeps the list line")

	local r106 = openDrivingSettings(w, c106)
	eq(countOutdatedInSettings(r106), 0, "1.0.6 -> no outdated line")
	ok(starterNoteText(r106):find("1 names from the Wuber Helper", 1, true), "1.0.6 keeps the list line")

	local r107 = openDrivingSettings(w, c107)
	eq(countOutdatedInSettings(r107), 0, "1.0.7 -> no outdated line")

	local r1010 = openDrivingSettings(w, c1010)
	eq(countOutdatedInSettings(r1010), 0, "1.0.10 -> no outdated line")

	clean(w)
end)

test("helper outdated: junk helper field -> false, no line", function()
	local w = newWorld({ realm = "CAMWOW US4 Realm 1 PvE" })
	local junkValues = { 106, "", "1.0.7-beta", "1..7", ".1.0", "1.0.", true, { "1.0.6" } }
	for i, val in ipairs(junkValues) do
		local c = helperClient(w, "Junk " .. i, {
			helperData = { v = 1, made = 1765093320, helper = val },
		})
		eq(c.W.HelperOutdated(), false, "junk helper value #" .. i .. " -> false")
		local rows = openDrivingSettings(w, c)
		eq(countOutdatedInSettings(rows), 0, "junk helper value #" .. i .. " -> no line")
	end
	clean(w)
end)

test("helper outdated: Mac client with old data file -> false, no line", function()
	local w = newWorld({ realm = "CAMWOW US4 Realm 1 PvE" })
	local c = helperClient(w, "Mac Client", {
		isMac = true,
		helperData = {
			v = 1,
			made = 1765093320,
			helper = "1.0.6",
			["US-PvE"] = { H = { "Mia Farwalker|d|1765091400|3" } },
		},
	})
	w:advance(1)
	eq(c.W.HelperOutdated(), false, "Mac client -> false even with 1.0.6")
	local rows = openDrivingSettings(w, c)
	eq(countOutdatedInSettings(rows), 0, "Mac client -> no outdated line")
	clean(w)
end)

test("helper outdated: unknown realm type: still outdated, and neither an outdated line nor a list line", function()
	local w = newWorld({ realm = "Unknown Custom Realm" })
	local c = helperClient(w, "Unknown Realm", {
		realm = "Unknown Custom Realm",
		helperData = { v = 1, made = 1765093320, helper = "1.0.6" },
	})
	w:advance(1)
	eq(c.W.HelperListInfo(), nil, "unknown realm type -> HelperListInfo is nil")
	eq(c.W.HelperOutdated(), true, "unknown realm type -> HelperOutdated still true")

	local rows = openDrivingSettings(w, c)
	eq(countOutdatedInSettings(rows), 0, "unknown realm type -> no outdated line")
	ok(not starterNoteText(rows):find("names from the Wuber Helper", 1, true), "and no list line")
	clean(w)
end)

test("helper outdated: no toast and no chat line at login; no line in Settings, across close and reopen", function()
	local w = newWorld({ realm = "CAMWOW US4 Realm 1 PvE" })
	local c = helperClient(w, "Quiet Login", {
		helperData = { v = 1, made = 1765093320, helper = "1.0.6" },
	})
	w:advance(2)

	for _, line in ipairs(c.chatLines or {}) do
		ok(not line:find("out of date", 1, true), "no chat line at login for outdated helper")
		ok(not line:find("wuber.io/helper", 1, true), "no helper URL in chat at login")
	end
	local toast = c.W.UI and c.W.UI.state and c.W.UI.state.toast
	if toast and toast.IsShown and toast:IsShown() then
		local ttxt = toast.text and toast.text.GetText and toast.text:GetText() or ""
		ok(not ttxt:find("out of date", 1, true), "no toast for outdated helper")
	end

	local rows = openDrivingSettings(w, c)
	eq(countOutdatedInSettings(rows), 0, "none on first open")

	-- Close and reopen Settings
	c.W.UI.Toggle("settings")
	w:advance(0.1)
	local rows2 = openDrivingSettings(w, c)
	eq(countOutdatedInSettings(rows2), 0, "none after close and reopen")
	clean(w)
end)

test("helper outdated: Simple mode, Advanced mode and non-Warlock riders: no outdated line under the starter list's row or Check my game", function()
	local w = newWorld({ realm = "CAMWOW US4 Realm 1 PvE" })
	local c = helperClient(w, "Simple Mode", {
		helperData = { v = 1, made = 1765093320, helper = "1.0.6" },
	})
	c.W.SetAdvanced(false)
	w:advance(1)
	local rows = openDrivingSettings(w, c)
	c.W.UI.OpenSettings("window") -- (one section is on show at a time: the line stood under Check my game)
	w:advance(3)
	eq(countOutdatedInSettings(rows), 0, "Simple mode: no outdated line")

	c.W.SetAdvanced(true)
	w:advance(0.1)
	openDrivingSettings(w, c) -- (there it stood in the Driving section)
	eq(countOutdatedInSettings(rows), 0, "Advanced mode: no outdated line")

	local cRider = w:addClient("Non Warlock", {
		spot = "Orgrimmar",
		class = "MAGE",
		faction = "Horde",
		realm = "CAMWOW US4 Realm 1 PvE",
		allowMissing = true,
	})
	cRider.env.WuberHelperData = { v = 1, made = 1765093320, helper = "1.0.6" }
	cRider.W.Mod("Net.Discovery").loadHelperList()
	cRider.W.SetAdvanced(true)
	w:advance(1)
	cRider.W.UI.OpenSettings("window")
	w:advance(1)
	eq(countOutdatedInSettings(cRider), 0, "non-Warlock rider: no outdated line")
	clean(w)
end)
