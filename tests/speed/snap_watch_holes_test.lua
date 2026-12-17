-- tests/speed/snap_watch_holes_test.lua: holes in the snap list's layout watch (Theme/Forms.lua newWatch, layoutChanged).
-- A text's mark (how tall its words are drawn) is asked again only when its own words, width or font change. A text whose
-- width comes from its anchors (left and right on its row) wraps to another number of lines when the row or the window
-- changes width: the rows are read again then, but the mark kept is the old one. A later change of words back to that old
-- height is then taken for no change, and the list keeps rows from the lines before.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local TL = dofile(T.dir .. "/../tools/preview/textlayout.lua")

local function list(t)
	if not t then return "nil" end
	local out = {}
	for _, v in ipairs(t) do out[#out + 1] = tostring(v.top) .. "-" .. tostring(v.bottom) end
	return table.concat(out, ",")
end

-- the rows the list rests on now must be the ones a reading forced at this moment gives
local function heldToFresh(s, what)
	local rows = list(s:Rows())
	s:LayoutChanged()
	s:Snap()
	eq(rows, list(s:Rows()), what .. ": the rows the list rests on are the ones a fresh reading gives")
end

local LONG = "Rider asking for a summon to Stormwind" -- (one line at 560 and at 600, several at 120 and 140)

local function scene(widthOf)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(5)
	local env, Th = c.env, c.W.Theme
	H.textMetrics = TL -- the shipped fonts' widths: words wrap by width as in game
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(600, 200)
	host:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	local s = Th.Scroll(host, { snap = true })
	s:SetAllPoints(host)
	local ct = s.content
	local rows = {}
	for i = 1, 6 do
		local row = env.CreateFrame("Frame", nil, ct)
		row:SetHeight(20)
		row:SetPoint("TOPLEFT", ct, "TOPLEFT", 0, -(i - 1) * 60)
		widthOf(row, ct)
		rows[i] = row
	end
	-- a plain text on the first row, anchored left and right: its width is the row's
	local fs = rows[1]:CreateFontString(nil, "OVERLAY")
	Th.SetFont(fs, "body", "regular")
	fs:SetWordWrap(true)
	fs:SetJustifyH("LEFT")
	fs:SetPoint("TOPLEFT", rows[1], "TOPLEFT", 0, 0)
	fs:SetPoint("TOPRIGHT", rows[1], "TOPRIGHT", 0, 0)
	fs:SetText(LONG)
	s:SetContentHeight(6 * 60)
	for _ = 1, 2 do s:Snap() end
	return w, s, fs, rows, host
end

local function done(w)
	H.textMetrics = nil
	T.clean(w)
end

test("speed: (snap watch) a text that wrapped to more lines when its row narrowed, then set to one line, is read again", function()
	local w, s, fs, rows = scene(function(row) row:SetWidth(560) end)
	local oneLine = fs:GetStringHeight()
	heldToFresh(s, "at the start")
	-- the row narrows: the long words now take several lines (the list reads its rows: the row's width changed)
	rows[1]:SetWidth(120)
	s:Snap()
	ok(fs:GetStringHeight() > oneLine + 1, "control: the long words wrap to more lines at the narrow width")
	heldToFresh(s, "after the row narrowed")
	-- short words: one line again, as tall as the mark the watch kept from before the row narrowed
	fs:SetText("Short")
	eq(fs:GetStringHeight(), oneLine, "control: the short words are one line")
	local rowsNow = list(s:Rows())
	s:Snap()
	local afterSnap = list(s:Rows())
	s:LayoutChanged()
	s:Snap()
	eq(afterSnap, list(s:Rows()), "the words went back to one line: the rows the list rests on are the ones a fresh reading gives")
	ok(rowsNow ~= list(s:Rows()), "control: one line gives other rows than several")
	done(w)
end)

test("speed: (snap watch) after the window narrows and its texts wrap, a text set back to one line is read again", function()
	local w, s, fs, rows, host = scene(function(row, ct)
		row:SetPoint("TOPRIGHT", ct, "TOPRIGHT", 0, 0) -- (the rows are as wide as the list)
	end)
	local oneLine = fs:GetStringHeight()
	heldToFresh(s, "at the start")
	-- the player makes the window narrower: the list reads its rows (the view's width changed)
	host:SetWidth(140)
	s:Snap()
	ok(fs:GetStringHeight() > oneLine + 1, "control: the long words wrap to more lines in the narrow window")
	heldToFresh(s, "after the window narrowed")
	fs:SetText("Short")
	s:Snap()
	local afterSnap = list(s:Rows())
	s:LayoutChanged()
	s:Snap()
	eq(afterSnap, list(s:Rows()), "the words went back to one line: the rows the list rests on are the ones a fresh reading gives")
	done(w)
end)
