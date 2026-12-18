-- Tests for UI helpers that had no test of their own. Loaded by tests/run.lua (this folder is found by itself).

do
-- Tests of W.UI.FlightMap.Yield: hides and clears the flight row, re-anchors gfFirst
-- either below flightPrev or onto content (with or without gfBlockH), and shifts the
-- Rider Home listTop/preGfTop/preGfUnder state by flightH.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

local function world()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	return w, c
end

test("flightmap yield: with flightPrev, hides row and anchors gfFirst under flightPrev", function()
	local w, c = world()
	local CreateFrame = c.env.CreateFrame
	local content = CreateFrame("Frame")
	local row = CreateFrame("Frame", nil, content)
	row:Show()
	local prev = CreateFrame("Frame", nil, content)
	local gfFirst = CreateFrame("Frame", nil, content)
	gfFirst:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 0, -8)

	local s = {
		flightH = 36,
		flightRow = row,
		flightPrev = prev,
		gfFirst = gfFirst,
		listTop = -100,
		preGfTop = -120,
		preGfUnder = row,
	}

	c.W.UI.FlightMap.Yield(s, content, 14)

	ok(not row:IsShown(), "flightRow is hidden")
	eq(s.flightRow, nil, "flightRow reference is cleared")
	local p, rel, rp, x, y = gfFirst:GetPoint(1)
	eq(p, "TOPLEFT", "gfFirst point")
	eq(rel, prev, "gfFirst anchored to flightPrev")
	eq(rp, "BOTTOMLEFT", "gfFirst relative point")
	eq(x, 0, "gfFirst x offset")
	eq(y, -8, "gfFirst y offset")
	eq(s.listTop, -136, "listTop shifted by flightH")
	eq(s.preGfTop, -156, "preGfTop shifted by flightH")
	eq(s.preGfUnder, prev, "preGfUnder updated to flightPrev")
	T.clean(w)
end)

test("flightmap yield: without flightPrev, anchors gfFirst to content and defaults nil gfBlockH", function()
	local w, c = world()
	local CreateFrame = c.env.CreateFrame
	local content = CreateFrame("Frame")
	local row = CreateFrame("Frame", nil, content)
	row:Show()
	local gfFirst = CreateFrame("Frame", nil, content)

	local s = {
		flightH = 40,
		flightRow = row,
		flightPrev = nil,
		gfBlockH = nil,
		gfFirst = gfFirst,
		listTop = -100,
		preGfTop = -120,
		preGfUnder = row,
	}

	c.W.UI.FlightMap.Yield(s, content, 14)

	ok(not row:IsShown(), "flightRow is hidden")
	eq(s.flightRow, nil, "flightRow reference is cleared")
	local p, rel, rp, x, y = gfFirst:GetPoint(1)
	eq(p, "TOPLEFT", "gfFirst point")
	eq(rel, content, "gfFirst anchored to content")
	eq(rp, "TOPLEFT", "gfFirst relative point")
	eq(x, 14, "gfFirst x offset equals pad")
	eq(y, 148, "gfFirst y offset accounts for nil gfBlockH")
	eq(s.listTop, -140, "listTop shifted by flightH")
	eq(s.preGfTop, -160, "preGfTop shifted by flightH")
	eq(s.preGfUnder, nil, "preGfUnder cleared when flightPrev is nil")

	local row2 = CreateFrame("Frame", nil, content)
	row2:Show()
	s.flightRow = row2
	s.gfBlockH = 24
	s.listTop = -100
	s.preGfTop = -120

	c.W.UI.FlightMap.Yield(s, content, 14)

	local _, rel2, _, x2, y2 = gfFirst:GetPoint(1)
	eq(rel2, content, "gfFirst still anchored to content")
	eq(x2, 14, "gfFirst x offset equals pad with gfBlockH")
	eq(y2, 172, "gfFirst y offset includes gfBlockH")
	T.clean(w)
end)
end

do
-- Tests of UI.Settings.Pages Mod.creditsInfo. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(1)
	local W = c.W
	return w, W, W.Mod("UI.Settings.Pages")
end

test("creditsInfo: drivers and riders with singular and plural counts", function()
	local w, W, Mod = setup()
	W.PioneerNames = function()
		return { drivers = { "Anita Lift" }, riders = { "Testchar", "Bea Jones" } }
	end
	local info = Mod.creditsInfo()
	ok(type(info) == "table", "returns info table")
	ok(info.head:find("Thanks to our first riders and drivers", 1, true), "head includes thanks text")
	eq(info.head:sub(-2), "|r", "head closes color code")
	eq(info.count, "1 Pioneer Driver", "singular driver count")
	eq(info.body, "Drivers: Anita Lift\nRiders: Testchar, Bea Jones", "body lists drivers then riders")

	W.PioneerNames = function()
		return { drivers = { "Anita Lift", "Mia Runner" }, riders = { "Testchar" } }
	end
	info = Mod.creditsInfo()
	eq(info.count, "2 Pioneer Drivers", "plural driver count")
	eq(info.body, "Drivers: Anita Lift, Mia Runner\nRiders: Testchar", "body with multiple drivers and one rider")
	T.clean(w)
end)

test("creditsInfo: drivers only or riders only", function()
	local w, W, Mod = setup()
	W.PioneerNames = function()
		return { drivers = { "Anita Lift" } }
	end
	local info = Mod.creditsInfo()
	eq(info.count, "1 Pioneer Driver", "count present when drivers exist")
	eq(info.body, "Drivers: Anita Lift", "body has only drivers line")

	W.PioneerNames = function()
		return { drivers = {}, riders = { "Testchar" } }
	end
	info = Mod.creditsInfo()
	eq(info.count, nil, "count is nil when there are no drivers")
	eq(info.body, "Riders: Testchar", "body has only riders line")
	T.clean(w)
end)

test("creditsInfo: returns nil when PioneerNames is missing, non-table, or empty", function()
	local w, W, Mod = setup()
	W.PioneerNames = nil
	eq(Mod.creditsInfo(), nil, "nil when PioneerNames is missing")

	W.PioneerNames = function() return nil end
	eq(Mod.creditsInfo(), nil, "nil when PioneerNames returns nil")

	W.PioneerNames = function() return {} end
	eq(Mod.creditsInfo(), nil, "nil when PioneerNames returns empty table")

	W.PioneerNames = function() return { drivers = {}, riders = {} } end
	eq(Mod.creditsInfo(), nil, "nil when drivers and riders are both empty")
	T.clean(w)
end)
end

do
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("CopyName: returns nil for nil, non-table, or empty name", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local D = c.W.Driver

	eq(D.CopyName(nil), nil, "nil input returns nil")
	eq(D.CopyName("Anita Lift"), nil, "non-table input returns nil")
	eq(D.CopyName({}), nil, "missing name returns nil")
	eq(D.CopyName({ name = "" }), nil, "empty name returns nil")

	T.clean(w)
end)

test("CopyName: shows copy frame with rider name and updates on reuse", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local D = c.W.Driver

	local f = D.CopyName({ name = "Anita Lift" })
	ok(f ~= nil, "returns copy frame")
	eq(f.copyText, "Anita Lift", "sets copyText to rider name")
	eq(f.edit:GetText(), "Anita Lift", "sets edit box text to rider name")
	ok(f:IsShown(), "shows copy frame")

	local f2 = D.CopyName({ name = "Testchar" })
	eq(f2, f, "reuses the same copy frame")
	eq(f2.copyText, "Testchar", "updates copyText on reuse")
	eq(f2.edit:GetText(), "Testchar", "updates edit box text on reuse")

	T.clean(w)
end)

test("CopyName: returns nil when streaming mode is active", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local D = c.W.Driver

	c.W.StreamOn = function() return true end
	eq(D.CopyName({ name = "Anita Lift" }), nil, "returns nil while StreamOn is true")

	T.clean(w)
end)
end

do
-- UI.CountFlightSaved: counts each completed, paid, quoted ride once into db.uiFlightSaved.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup(quoteFn)
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(3)
	c.W.UI.FlightQuote = quoteFn
	return w, c.W
end

test("CountFlightSaved: counts a done ride once and accumulates distinct rides", function()
	local quotes = { r1 = 1500, r2 = 2500 }
	local w, W = setup(function(rv) return quotes[rv.id], true end)
	W.db.uiFlightSaved = nil

	local r1 = { id = "r1", state = "done" }
	ok(W.UI.CountFlightSaved(r1), "first done ride is counted")
	eq(W.db.uiFlightSaved.copper, 1500, "copper equals first quote")
	ok(W.db.uiFlightSaved.ids.r1, "first ride id is recorded")

	eq(W.UI.CountFlightSaved(r1), false, "same ride id is not counted twice")
	eq(W.db.uiFlightSaved.copper, 1500, "copper unchanged on duplicate")

	local r2 = { id = "r2", state = "done" }
	ok(W.UI.CountFlightSaved(r2), "second distinct ride is counted")
	eq(W.db.uiFlightSaved.copper, 4000, "copper accumulates across rides")
	ok(W.db.uiFlightSaved.ids.r2, "second ride id is recorded")

	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("CountFlightSaved: ignores nil, non-done, unpaid, and unquoted rides", function()
	local w, W = setup(function(rv)
		if rv.id == "noquote" then return nil end
		return 1200, true
	end)
	W.db.uiFlightSaved = nil

	eq(W.UI.CountFlightSaved(nil), false, "nil ride returns false")
	eq(W.UI.CountFlightSaved({}), false, "empty ride without state returns false")
	eq(W.UI.CountFlightSaved({ id = "r1", state = "riding" }), false, "non-done ride returns false")
	eq(W.UI.CountFlightSaved({ id = "r2", state = "done", raw = { unpaid = true } }), false, "unpaid ride returns false")
	eq(W.UI.CountFlightSaved({ id = "noquote", state = "done" }), false, "unquoted ride returns false")
	eq(W.db.uiFlightSaved, nil, "rejected rides do not initialize uiFlightSaved")

	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("CountFlightSaved: recovers from malformed uiFlightSaved fields", function()
	local w, W = setup(function() return 800, true end)
	W.db.uiFlightSaved = { copper = "bad", ids = "bad" }

	ok(W.UI.CountFlightSaved({ id = "r1", state = "done" }), "counts ride despite malformed saved table")
	eq(W.db.uiFlightSaved.copper, 800, "copper resets to valid number plus cost")
	ok(W.db.uiFlightSaved.ids.r1, "ids table is repaired and records ride")

	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)
end
