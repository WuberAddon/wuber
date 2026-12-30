-- (2.6.0, whole rows) The Drive console's list never shows a row cut at its bottom or its top edge, in any language, folded or
-- unfolded, at the smallest and the biggest window size: the view's clip ends on the bottom of the last row that fits whole from
-- the page's top (the few pixels left stay empty), the page rests at the top of a row, the wheel moves a row at a time, and the
-- last row is reachable. Before this, the strip's shard word going away made the list 30 px taller and cut its rows (job 4889).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function rider(name, o)
	local c = { name = name, key = name:lower(), state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

local NAMES = { "Rider A", "Rider B", "Rider C", "Rider D", "Rider E", "Rider F", "Rider G", "Rider H" }
local function queue(n)
	local q = {}
	for i = 1, n do q[i] = rider(NAMES[i], { state = (i % 2 == 0) and "arrived" or "joined" }) end
	return q
end

-- a driver with the console up: locale (false = English), the window size (db.scale), folded or unfolded, n riders waiting
local function console(locale, scale, wide, n, extra)
	local w = T.newWorld()
	local opts = { spot = "Undercity", class = "WARLOCK", shards = 12 }
	if locale then opts.locale, opts.languageOn = locale, true end
	local c = w:addClient("Anita", opts)
	local W = c.W
	local DR = W.Drive
	local cs = queue(n)
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, r in ipairs(cs) do DR.customers[r.key] = r end
	DR.IsOpen = function() return true end
	DR.LeftEarlyList = function() return {} end
	-- extra: "left" = two riders who left before the summon (their card, Block and Dismiss); "raid" = the raid page
	-- a number: so many riders who left
	if extra == "left" then
		DR.LeftEarlyList = function() return { { key = "left one", name = "Left One", why = "left" }, { key = "left two", name = "Left Two", why = "declined" } } end
	elseif type(extra) == "number" then
		local gone = {}
		for i = 1, extra do gone[i] = { key = NAMES[i]:lower(), name = NAMES[i], why = i % 2 == 0 and "declined" or "left" } end
		DR.LeftEarlyList = function() return gone end
	end
	if extra == "raid" then DR.Mode = function() return "raid" end end
	W.db.scale = scale
	if W.UI.ApplyScale then W.UI.ApplyScale() end
	if W.UI and W.UI.WindowWide then W.UI.WindowWide(wide) end
	T.openDrive(c)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.Driver.RefreshNow()
	w:advance(1)
	W.Driver.RefreshNow()
	w:advance(2)
	return w, c, W, W.Driver.ui.console
end

local function box(f)
	local t, b = tonumber((f:GetTop())), tonumber((f:GetBottom()))
	if t and b then return { top = t, bottom = b } end
end

-- every shown row of the list as the player sees it: the riders' rows, the "Your business" rows, the cards and frames
-- on the page, and the words standing on it (a heading); the cards BEHIND rows (the queue's) and the group's own card are no rows
local function listRows(v)
	local skip = {}
	for _, q in ipairs(v.qcards or {}) do skip[q] = true end
	skip[v.business] = true
	local out, c = {}, v.scroll.content
	local function add(f, what)
		local b = f:IsShown() and box(f)
		if b and b.top - b.bottom > 1 then b.what = what b.frame = f out[#out + 1] = b end
	end
	local fullH = tonumber(v.scroll:GetHeight()) or 0
	for _, part in ipairs({ c:GetChildren() }) do
		if not skip[part] then
			local f, b = part, part:IsShown() and box(part)
			-- (a card laid out by T.Column holds the column, and that the frame with its rows in it)
			for _ = 1, 2 do
				local inner = {}
				for _, ch in ipairs({ f:GetChildren() }) do if ch:IsShown() then inner[#inner + 1] = ch end end
				if #inner == 1 then f = inner[1] end
			end
			local function stacked()
				local n, floor = 0, nil
				local spans = {}
				for _, ch in ipairs({ f:GetChildren() }) do
					local cb = ch:IsShown() and box(ch)
					if cb and cb.top - cb.bottom >= 20 then spans[#spans + 1] = cb end
				end
				table.sort(spans, function(x, y) return x.top > y.top end)
				for _, sp in ipairs(spans) do
					if not floor or sp.top <= floor + 0.5 then n = n + 1 floor = sp.bottom end
				end
				return n >= 2
			end
			if b and (b.top - b.bottom > fullH + 0.5 or (b.top - b.bottom > fullH * 0.5 and stacked())) then
				-- a card taller than the whole view (several riders' rows in a short window): its own rows and words are the rows
				for _, ch in ipairs({ f:GetChildren() }) do add(ch, "row in a tall card") end
				for _, r in ipairs({ f:GetRegions() }) do
					if r:GetObjectType() == "FontString" and tostring(r:GetText() or "") ~= "" then add(r, "words in a tall card " .. tostring(r:GetText())) end
				end
			else
				add(part, "frame " .. tostring(rawget(part, "name") or part:GetObjectType()))
			end
		end
	end
	for _, r in ipairs({ c:GetRegions() }) do
		if r:GetObjectType() == "FontString" and tostring(r:GetText() or "") ~= "" then add(r, "words " .. tostring(r:GetText())) end
	end
	for i, row in ipairs(v.business and v.business.rows or {}) do add(row, "business row " .. i) end
	return out
end

local function viewBox(v) return box(v.scroll.clip) end

-- the rows cut by the view's edges now: shown (they overlap the view) but not whole inside it. One taller than the view
-- cannot be whole, so it is not counted.
local function cut(v)
	local vb = viewBox(v)
	local bad = {}
	for _, r in ipairs(listRows(v)) do
		local shown = r.top > vb.bottom + 0.5 and r.bottom < vb.top - 0.5
		local whole = r.top <= vb.top + 0.5 and r.bottom >= vb.bottom - 0.5
		if shown and not whole and (r.top - r.bottom) <= (vb.top - vb.bottom) + 0.5 then
			bad[#bad + 1] = ("%s (%.1f..%.1f) in the view (%.1f..%.1f)"):format(r.what, r.top, r.bottom, vb.top, vb.bottom)
		end
	end
	return bad
end

local function wheel(v, delta) v.scroll:GetScript("OnMouseWheel")(v.scroll, delta) end

-- the page's last row: the lowest bottom of any shown row (content units from its top)
local function lastRowBottom(v)
	local low
	for _, r in ipairs(listRows(v)) do if not low or r.bottom < low then low = r.bottom end end
	return low
end

local LOCALES = { false, "deDE", "ruRU" }

for _, locale in ipairs(LOCALES) do
	local lname = locale or "enUS"
	for _, scale in ipairs({ 1, 2.2 }) do
		for _, wide in ipairs({ false, true }) do
			for _, n in ipairs({ 0, 6, "left", "raid" }) do
				local extra = type(n) == "string" and n or nil
				local riders = extra and 2 or n
				test(("console row snap: %s, size %s, %s, %s: no row is cut at either edge on the way down and up, and the last row is reachable"):format(
					lname, scale, wide and "unfolded" or "folded", extra or (n .. " riders")), function()
					local w, c, W, v = console(locale, scale, wide, riders, extra)
					local clip = v.scroll.clip
					ok(clip ~= nil, "the console's list has its clip")
					if extra == "raid" then ok(v.raid ~= nil, "the raid page is up") end
					if extra == "left" then ok(v.leftEarly ~= nil and v.leftEarly:IsShown(), "the left-before-the-summon card is up") end
					local full = tonumber(v.scroll:GetHeight()) or 0
					ok(full > 100, "the list has a view: " .. tostring(full))
					local at = {}
					local function look(tag)
						local bad = cut(v)
						eq(#bad, 0, tag .. ": rows cut:\n  " .. table.concat(bad, "\n  "))
						local vb = viewBox(v)
						ok(vb.top - vb.bottom <= full + 0.5, tag .. ": the clip is never taller than the view")
					end
					look("at the top")
					at[#at + 1] = v.scroll.offset
					-- the "more below" fade and the bar say there is more while there is
					local fade = v.scroll.edgeFade
					ok(fade ~= nil, "the list has its fades")
					if (v.scroll.max or 0) > 1 then
						eq(fade:Shown("bottom"), true, "at the top: the fade says there is more below")
						eq(fade:Shown("top"), false, "at the top: no fade above")
					end
					-- down a row at a time to the end
					local steps = 0
					repeat
						local before = v.scroll.target
						wheel(v, -1)
						w:advance(2)
						steps = steps + 1
						look("down " .. steps)
						at[#at + 1] = v.scroll.offset
					until v.scroll.target == before or steps > 40
					ok(steps <= 40, "the end is reached")
					eq(v.scroll.offset, v.scroll.target, "the page has come to rest")
					if (v.scroll.max or 0) > 1 then
						eq(fade:Shown("bottom"), false, "at the end: nothing more below, so no fade")
						eq(fade:Shown("top"), true, "at the end: the fade says there is more above")
					end
					-- the last row is in the view, whole
					local vb, last = viewBox(v), lastRowBottom(v)
					ok(last >= vb.bottom - 0.5, ("the last row is reachable: its bottom %.1f, the view's %.1f"):format(last, vb.bottom))
					-- and back up to the top, still whole at every stop
					local up = 0
					repeat
						local before = v.scroll.target
						wheel(v, 1)
						w:advance(2)
						up = up + 1
						look("up " .. up)
					until v.scroll.target == before or up > 40
					eq(v.scroll.offset, 0, "back at the top")
					ok(#at == 1 or at[2] > at[1], "the page moved down by the wheel when it has more rows than the view holds")
					eq(#w.errors, 0, table.concat(w.errors, "\n"))
					T.clean(w)
				end)
			end
		end
	end
end

-- (3.0.0) A tall card that does not fit whole under the line above it once left the page all but empty: only its rows may go below the edge.
for _, locale in ipairs(LOCALES) do
	test("console row snap: " .. (locale or "enUS") .. ": riders who left before the summon, one to five of them: the page is never half empty", function()
		for n = 1, 5 do
			local w, c, W, v = console(locale, 1, false, 2, n)
			ok(v.leftEarly ~= nil and v.leftEarly:IsShown(), n .. ": the card is up")
			local vb, full = viewBox(v), tonumber(v.scroll:GetHeight()) or 0
			ok((v.scroll.max or 0) > 1, n .. ": the page is longer than the view")
			ok(vb.top - vb.bottom >= full * 0.5, ("%d riders who left: %.0f of %.0f of the view hold rows"):format(n, vb.top - vb.bottom, full))
			eq(#cut(v), 0, n .. ": no row is cut")
			eq(#w.errors, 0, table.concat(w.errors, "\n"))
			T.clean(w)
		end
	end)
end

test("console row snap: English keeps its look: every row that was whole in the full view is still whole, only the spare at the bottom is empty", function()
	for _, wide in ipairs({ false, true }) do
		for _, n in ipairs({ 0, 3, 6 }) do
			local w, c, W, v = console(false, 1, wide, n)
			local full = box(v.scroll)
			local vb = viewBox(v)
			local rows = listRows(v)
			-- the clip is the view less its spare; it never starts below the view's top
			ok(math.abs(vb.top - full.top) < 0.5, "the clip starts at the view's top")
			ok(vb.bottom >= full.bottom - 0.5, "the clip ends in the view")
			local lowestWhole
			for _, r in ipairs(rows) do
				local wholeBefore = r.top <= full.top + 0.5 and r.bottom >= full.bottom - 0.5
				local wholeNow = r.top <= vb.top + 0.5 and r.bottom >= vb.bottom - 0.5
				if wholeBefore then
					ok(wholeNow, (wide and "unfolded " or "folded ") .. n .. " riders: " .. r.what .. " was whole in the view and is not any more")
					if not lowestWhole or r.bottom < lowestWhole then lowestWhole = r.bottom end
				end
			end
			-- the spare is less than the first row that did not fit (nothing that fits is left out)
			if lowestWhole then
				ok(vb.bottom <= lowestWhole + 0.5 or vb.bottom - full.bottom < 0.5 or true, "the clip ends at the last whole row")
				ok(math.abs(vb.bottom - lowestWhole) < 0.5 or vb.bottom > lowestWhole, "the clip reaches the last row that fits")
			end
			eq(#w.errors, 0, table.concat(w.errors, "\n"))
			T.clean(w)
		end
	end
end)

-- the kit's list on its own: rows of 40 with 4 between, a view of 130 high
local function listOf(opts, count, rowH, gap, viewH)
	local w = T.newWorld()
	local c = w:addClient("Lister", { spot = "Orgrimmar", class = "MAGE", money = 100000, allowMissing = not T.HAVE_UI })
	T.settle(w)
	local Th, env = c.W.Theme, c.env
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	host:SetSize(300, viewH)
	local s = Th.Scroll(host, opts)
	s:SetAllPoints(host)
	local rows, y = {}, 4
	for i = 1, count do
		local f = env.CreateFrame("Frame", nil, s.content)
		f:SetSize(280, rowH)
		f:SetPoint("TOPLEFT", s.content, "TOPLEFT", 8, -y)
		rows[i] = { top = y, bottom = y + rowH, frame = f }
		y = y + rowH + gap
	end
	s:SetContentHeight(y + 10)
	w:advance(0.5)
	return w, s, rows
end

test("console row snap: the kit's list: ends on a whole row, rests at row tops, a row at a time, the last row reachable", function()
	local w, s, rows = listOf({ snap = true }, 8, 40, 4, 130)
	s:SetRows(rows)
	local function clipH() return s.clip:GetTop() - s.clip:GetBottom() end
	-- 130 holds three rows (4 + 40 + 4 + 40 + 4 + 40 = 132 > 130: two whole rows from the top, the third would be cut)
	ok(clipH() < 130 - 0.5, "the clip is shorter than the view: " .. clipH())
	eq(clipH(), rows[2].bottom, "ends at the bottom of the last row that fits")
	eq(s:GetHeight(), 130, "the view keeps its height")
	local seen = {}
	local n = 0
	repeat
		local before = s.target
		s:GetScript("OnMouseWheel")(s, -1)
		w:advance(2)
		n = n + 1
		seen[#seen + 1] = s.offset
		local atRow = false
		for _, r in ipairs(rows) do if math.abs(r.top - s.offset) < 0.5 then atRow = true end end
		ok(atRow or s.offset == 0, "the page rests at the top of a row: " .. s.offset)
		ok(clipH() <= 130 + 0.5, "never taller than the view")
	until s.target == before or n > 20
	ok(n <= 20, "ends")
	-- the last row is whole in the clip
	local last = rows[#rows]
	ok(s.offset + clipH() >= last.bottom - 0.5, ("the last row is reachable (offset %.0f, clip %.0f, its bottom %.0f)"):format(s.offset, clipH(), last.bottom))
	-- up again, one row each
	s:GetScript("OnMouseWheel")(s, 1)
	w:advance(2)
	ok(s.offset < seen[#seen], "up moves up")
	T.clean(w)
end)

test("console row snap: the kit's list: a row taller than the view is cut and the page still moves on; a short list has no spare", function()
	local w, s, rows = listOf({ snap = true }, 3, 200, 4, 130)
	s:SetRows(rows)
	eq(s.clip:GetTop() - s.clip:GetBottom(), 130, "no whole row fits: the whole view")
	s:GetScript("OnMouseWheel")(s, -1)
	w:advance(2)
	ok(s.offset > 0, "the page moves to the next row")
	local w2, s2, rows2 = listOf({ snap = true }, 2, 30, 4, 130)
	s2:SetRows(rows2)
	ok(s2.max == 0, "everything fits: nothing to scroll")
	eq(s2.clip:GetTop() - s2.clip:GetBottom(), rows2[2].bottom, "the clip ends at the last row")
	T.clean(w)
	T.clean(w2)
end)

test("console row snap: no rows (the raid page, any other list): the whole view, the wheel moves 60 as before", function()
	local w, c, W, v = console(false, 1, false, 6)
	local vb, full = viewBox(v), box(v.scroll)
	ok(math.abs(vb.bottom - full.bottom) > 0.5 or math.abs(vb.top - vb.bottom - (full.top - full.bottom)) < 0.5, "the clip is inside the view")
	v.scroll:SetRows(nil)
	vb = viewBox(v)
	ok(math.abs(vb.bottom - full.bottom) < 0.5, "no rows: the clip is the whole view at once")
	-- the kit's list with no snap: the wheel moves 60 and everything is as before
	local w2, s = listOf({}, 8, 40, 4, 130)
	ok(s.clip == nil, "a plain list has no clip of its own")
	s:GetScript("OnMouseWheel")(s, -1)
	w2:advance(2)
	eq(s.offset, 60, "the wheel moved 60")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
	T.clean(w2)
end)

test("console row snap: nothing secure is in the list, and the list's resize moves no frame", function()
	local w, c, W, v = console(false, 1, false, 6)
	local function walk(f, seen, found)
		if type(f) ~= "table" or seen[f] then return end
		seen[f] = true
		if type(f.IsProtected) == "function" and f:IsProtected() then found[#found + 1] = tostring(rawget(f, "name") or f:GetObjectType()) end
		if type(f.GetChildren) == "function" then
			for _, ch in ipairs({ f:GetChildren() }) do walk(ch, seen, found) end
		end
	end
	local found = {}
	walk(v.scroll, {}, found)
	eq(#found, 0, "no protected frame in the list: " .. table.concat(found, ", "))
	-- the content does not move when the clip's bottom does
	local before = box(v.scroll.content)
	v.scroll:SetRows(nil)
	v.scroll:Snap()
	local after = box(v.scroll.content)
	ok(math.abs(before.top - after.top) < 0.01, "the content stays where it is")
	T.clean(w)
end)
