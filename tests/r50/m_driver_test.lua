-- r50 group M: Blocked row fits its reason, minimap shows 0g, Close ignores a rider who paid and left.
local T = ...
local test = T.test
local eq, ok = T.eq, T.ok
local H = T.H
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- the promise: every Blocked row is as tall as its reason needs, and rows never overlap
-- with the letters' real widths, so the words wrap as in the game
local function realWidths(fn)
	local TL = dofile("tools/preview/textlayout.lua")
	local was = T.H.textMetrics
	T.H.textMetrics = TL
	local good, err = pcall(fn)
	T.H.textMetrics = was
	if not good then error(err, 0) end
end

test("r50 M: a long auto-block reason wraps and the row grows, the next row sits below it", function() realWidths(function()
	local w = T.newWorld()
	local a = w:addClient(T.ANITA, { spot = "Undercity", class = "WARLOCK", allowMissing = true })
	local DR, D = a.W.Drive, a.W.Driver
	DR.SetOpt("autoBlock", true)
	pcall(T.openDrive, a)
	local c = { name = "Dan Rider", key = "dan rider", state = "arrived", price = 5000, paid = 0, at = 0, tries = 1, caster = a.W.myKey }
	DR.NonPayer(c)
	DR.Blacklist("Eve Short", "rude") -- a short reason on the same list
	w:advance(1)
	D.ShowScreen("blocked") w:advance(1)
	local s = a.W.UI.drive.screens.blocked
	local longRow, shortRow
	for _, r in ipairs(s.rows.list) do
		if r:IsShown() then
			if r.why:GetText():find("pay", 1, true) then longRow = r else shortRow = r end
		end
	end
	ok(longRow, "setup: the owing rider's row is listed")
	ok(H.truncation(longRow.why) == nil, "reason cut: " .. tostring(longRow.why:GetText()))
	ok(longRow.why:GetBottom() >= longRow:GetBottom() + 2 and longRow.why:GetHeight() >= longRow.why:GetStringHeight() - 0.5, "row holds the text")
	if shortRow then
		-- guard: a one-line reason keeps the usual row
		eq(shortRow:GetHeight(), a.W.Theme.ROW.two, "short row height")
		ok(longRow:GetHeight() > shortRow:GetHeight(), "long row is taller: " .. longRow:GetHeight())
		local up, low = longRow, shortRow
		if low:GetTop() > up:GetTop() then up, low = low, up end
		ok(low:GetTop() <= up:GetBottom(), "the next row sits below it")
	end
	T.clean(w)
end) end)

-- guard: a rider who is still with the driver (joined) makes the switch to raid summons ask (3.0.3: Stop asks nothing); paid is finished even before leaving
test("r50 M: the switch to raid summons still asks about a rider in the group, and does not ask about one who already paid", function()
	for _, paid in ipairs({ false, true }) do
		local w = T.newWorld()
		local d = T.driver(w, T.ANITA)
		local r = T.rider(w, T.TESTCHAR)
		T.settle(w)
		T.goOnline(d)
		T.requestVia(r, "anita lift")
		w:advance(8)
		local DR = d.W.Drive
		local c = DR.customers[key(T.TESTCHAR)]
		ok(c and c.state == "joined", "setup: joined")
		if paid then DR.SetState(c, "paid") c.gone = false end
		d.W.Driver.SetMode("raid")
		w:advance(1)
		local shown = d.env.StaticPopup_FindVisible and d.env.StaticPopup_FindVisible("WUBER_CLOSE_RIDERS")
		if shown then d.env.StaticPopup_Hide("WUBER_CLOSE_RIDERS") end
		if paid then
			ok(not shown, "no ask when paid (even before leaving)")
		else
			ok(shown, "asked when joined")
		end
		T.clean(w)
	end
end)

-- guard: the minimap still shows the amount once the driver has earned something
test("r50 M: the minimap line says 0g with nothing earned and the amount once earned", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	T.requestVia(r, "anita lift")
	w:advance(8)
	local line = d.W.UI.DriveSummary()
	ok(line:find("0g today", 1, true), line)
	local old = d.W.Driver.Today
	d.W.Driver.Today = function() return 1, 15000 end
	local line2 = d.W.UI.DriveSummary()
	d.W.Driver.Today = old
	ok(line2:find("1g 50s today", 1, true), line2)
	T.clean(w)
end)

-- a Today() with no copper (unknown) must not error and reads 0g
test("r50 M: the minimap line shows 0g when Today gives no copper", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	T.requestVia(r, "anita lift")
	w:advance(8)
	local old = d.W.Driver.Today
	d.W.Driver.Today = function() return 1, nil end
	local okc, line = pcall(d.W.UI.DriveSummary)
	d.W.Driver.Today = old
	ok(okc, "errored: " .. tostring(line))
	ok(line:find("0g today", 1, true), tostring(line))
	T.clean(w)
end)
