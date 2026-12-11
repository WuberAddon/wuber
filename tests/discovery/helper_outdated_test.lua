-- Proof tests for 2.6.4 step 07h: "Your Wuber Helper is out of date: wuber.io/helper"
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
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
	return c.W.Mod("UI.Settings.Rows")
end

local function starterNoteText(rowsMod)
	local note = rowsMod and rowsMod.st and rowsMod.st.notes
		and (rowsMod.st.notes.helperOutdated or rowsMod.st.notes.helperList)
	if note and note.text and note.text.GetText then
		return note.text:GetText() or ""
	end
	return ""
end

local function countOutdatedInSettings(rowsMod)
	local count = 0
	local notes = rowsMod and rowsMod.st and rowsMod.st.notes or {}
	local seen = {}
	for _, n in pairs(notes) do
		if type(n) == "table" and not seen[n] and n.text and n.text.GetText then
			seen[n] = true
			local txt = n.text:GetText() or ""
			if txt:find(OUTDATED_LINE, 1, true) then
				count = count + 1
			end
		end
	end
	return count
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

test("helper outdated: missing helper field or 1.0.6 -> true, line shown; 1.0.7 and 1.0.10 -> false", function()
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
	ok(starterNoteText(rNoField):find(OUTDATED_LINE, 1, true), "missing helper field shows outdated line")
	ok(starterNoteText(rNoField):find("1 names from the Wuber Helper", 1, true), "missing helper field keeps list line too")

	local r106 = openDrivingSettings(w, c106)
	ok(starterNoteText(r106):find(OUTDATED_LINE, 1, true), "1.0.6 shows outdated line")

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

test("helper outdated: unknown realm type still shows outdated line without list line", function()
	local w = newWorld({ realm = "Unknown Custom Realm" })
	local c = helperClient(w, "Unknown Realm", {
		realm = "Unknown Custom Realm",
		helperData = { v = 1, made = 1765093320, helper = "1.0.6" },
	})
	w:advance(1)
	eq(c.W.HelperListInfo(), nil, "unknown realm type -> HelperListInfo is nil")
	eq(c.W.HelperOutdated(), true, "unknown realm type -> HelperOutdated still true")

	local rows = openDrivingSettings(w, c)
	eq(countOutdatedInSettings(rows), 1, "unknown realm type still shows outdated line once")
	ok(starterNoteText(rows):find(OUTDATED_LINE, 1, true), "outdated line text matches")
	clean(w)
end)

test("helper outdated: no toast and no chat line at login; shown once across close and reopen", function()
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
	eq(countOutdatedInSettings(rows), 1, "shown once on first open")

	-- Close and reopen Settings
	c.W.UI.Toggle("settings")
	w:advance(0.1)
	local rows2 = openDrivingSettings(w, c)
	eq(countOutdatedInSettings(rows2), 1, "still shown once after close and reopen")
	clean(w)
end)

test("helper outdated: Simple mode and non-Warlock riders show outdated line; Advanced Warlock moves it to starter", function()
	local w = newWorld({ realm = "CAMWOW US4 Realm 1 PvE" })
	local c = helperClient(w, "Simple Mode", {
		helperData = { v = 1, made = 1765093320, helper = "1.0.6" },
	})
	c.W.SetAdvanced(false)
	w:advance(1)
	local rows = openDrivingSettings(w, c)
	local noteSimple = rows and rows.st and rows.st.notes and rows.st.notes.helperOutdated
	ok(noteSimple ~= nil, "helperOutdated note exists in Simple mode")
	ok(noteSimple:IsVisible(), "Simple mode shows outdated note")
	ok((noteSimple.text:GetText() or ""):find(OUTDATED_LINE, 1, true), "Simple mode shows exact outdated text")
	eq(countOutdatedInSettings(rows), 1, "Simple mode shows outdated line once")

	c.W.SetAdvanced(true)
	w:advance(0.1)
	local noteAdv = rows and rows.st and rows.st.notes and rows.st.notes.helperOutdated
	ok(noteAdv ~= nil and noteAdv:IsVisible(), "Advanced mode shows outdated note")
	ok((noteAdv.text:GetText() or ""):find(OUTDATED_LINE, 1, true), "Advanced mode shows exact outdated text")
	eq(countOutdatedInSettings(rows), 1, "Advanced mode shows outdated line once")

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
	w:advance(0.1)
	local rowsRider = cRider.W.Mod("UI.Settings.Rows")
	local noteRider = rowsRider and rowsRider.st and rowsRider.st.notes and rowsRider.st.notes.helperOutdated
	ok(noteRider ~= nil and noteRider:IsVisible(), "non-Warlock rider shows outdated note")
	ok((noteRider.text:GetText() or ""):find(OUTDATED_LINE, 1, true), "non-Warlock rider shows exact outdated text")
	clean(w)
end)

test("helper outdated: UI.UpdateSettings shifts sections below starter when note is added and cleared", function()
	local w = newWorld({ realm = "CAMWOW US4 Realm 1 PvE" })
	local c = helperClient(w, "Dynamic Update")
	w:advance(1)
	local rows = openDrivingSettings(w, c)
	eq(countOutdatedInSettings(rows), 0, "initially no outdated note")

	local starterGroup = rows.st.controls["starter"].row.group
	local belowGroup
	for _, g in ipairs(rows.st.groups or {}) do
		if g:GetParent() == rows.st.driveAdv and g.topY and g.topY > starterGroup.topY then
			belowGroup = g
			break
		end
	end
	ok(belowGroup ~= nil, "found a group below starter in driveAdv")
	local yBefore = belowGroup.topY

	c.W.HelperOutdated = function() return true end
	c.W.UI.UpdateSettings()
	eq(countOutdatedInSettings(rows), 1, "UpdateSettings adds outdated note after build")
	ok(starterNoteText(rows):find(OUTDATED_LINE, 1, true), "dynamic note has exact text")
	ok(belowGroup.topY > yBefore, "group below starter shifted down when note was added")

	c.W.HelperOutdated = function() return false end
	c.W.UI.UpdateSettings()
	eq(countOutdatedInSettings(rows), 0, "UpdateSettings clears outdated note when false")
	eq(belowGroup.topY, yBefore, "group below starter returned to original Y when note cleared")
	clean(w)
end)
