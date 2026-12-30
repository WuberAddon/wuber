-- Cases taken out of tests/discovery/helper_outdated_test.lua when version 3 was split up: they look at the screens of the part "setrows" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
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
