-- (speed, 2.7.0, from the garage's search) The first-shift list is drawn on every console draw: its icon, colours,
-- heights, anchors and show/hide are written only when they change, and the widgets end up exactly as before.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Fit = dofile(T.dir .. "/lib/fit.lua")

local SETTERS = { "SetTexture", "SetTexCoord", "SetVertexColor", "SetTextColor", "SetHeight", "ClearAllPoints", "SetPoint", "Show", "Hide" }

-- counts the setters called on one widget; the widget still does what it did
local function watch(f, tally)
	if not f then return end
	for _, name in ipairs(SETTERS) do
		local raw = f[name]
		if type(raw) == "function" then
			f[name] = function(...)
				tally.n = tally.n + 1
				return raw(...)
			end
		end
	end
end

local function widgets(card, head, fn)
	fn(card)
	if head then fn(card.shiftHead) end
	for _, row in ipairs(card.shiftRows) do
		fn(row)
		fn(row.icon)
		fn(row.text)
	end
end

-- what the player sees of one row
local function state(a, row)
	local p, _, _, x, y = row:GetPoint(1)
	local ir, ig, ib = row.icon:GetVertexColor()
	local tr, tg, tb = row.text:GetTextColor()
	return table.concat({ tostring(row:IsShown()), tostring(p), tostring(x), tostring(y), tostring(row:GetHeight()),
		tostring(row.text:GetText()), ir, ig, ib, tr, tg, tb }, " ")
end

-- (3.0) what is done steps back, what comes next (the first one not done) stands out, the rest waits
local function wanted(a, ticks, i)
	local done, next = ticks[i].done, nil
	for k, t in ipairs(ticks) do if not t.done then next = next or k end end
	local r, g, b = a.W.Theme.RGB(done and "teal" or i == next and "accent" or "quiet")
	local tr, tg, tb = a.W.Theme.RGB(i == next and "white" or "quiet")
	return table.concat({ r, g, b, tr, tg, tb }, " ")
end

local function colours(row)
	local r, g, b = row.icon:GetVertexColor()
	local tr, tg, tb = row.text:GetTextColor()
	return table.concat({ r, g, b, tr, tg, tb }, " ")
end

test("garage270 first shift: an unchanged console draw writes nothing on the list; every change is still drawn", function()
	local w = Fit.freshWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	T.openDrive(a)
	DR.customers["bob rider"] = { name = "Bob Rider", key = "bob rider", state = "queued", source = "whisper" }
	D.RefreshNow()
	local v = D.ui.console
	local card = v.firstShift
	ok(card and card:IsShown(), "the first-shift card shows with a rider queued")
	eq(#card.shiftRows, 5, "five rows")

	local tally = { n = 0 }
	widgets(card, false, function(f) watch(f, tally) end)
	D.RefreshNow()
	tally.n = 0
	local before = {}
	for i, row in ipairs(card.shiftRows) do before[i] = state(a, row) end
	for _ = 1, 10 do D.RefreshNow() end
	eq(tally.n, 0, "setters on an unchanged list over ten draws (440 before)")
	for i, row in ipairs(card.shiftRows) do eq(state(a, row), before[i], "row " .. i .. " unchanged") end

	-- ticks change (the label of row 3 is done when driving is open): icon colour and words colour follow
	local real = DR.FirstShiftTicks
	local ticks = real()
	DR.FirstShiftTicks = function() return ticks end
	ticks[3].done = not ticks[3].done
	D.RefreshNow()
	for i, row in ipairs(card.shiftRows) do eq(colours(row), wanted(a, ticks, i), "a ticked row takes its new colours, and what comes next: row " .. i) end

	-- a theme switch: the rows end in the new theme's colours, and a switch back too
	for _, id in ipairs({ "daylight", "classic" }) do
		W.Theme.SetTheme(id)
		D.RefreshNow()
		for i, row in ipairs(card.shiftRows) do eq(colours(row), wanted(a, ticks, i), id .. " row " .. i) end
	end

	-- a taller line (longer words) moves the rows under it and grows the card
	local h, y3 = card:GetHeight(), select(5, card.shiftRows[3]:GetPoint(1))
	local row2 = card.shiftRows[2]
	local short, realH = ticks[2].label, row2.text.GetStringHeight
	row2.text.GetStringHeight = function() return 40 end -- stub: this fake game draws every label one line tall
	ticks[2].label = short .. ", in words that need a second line" -- (words are measured again when they are others)
	D.RefreshNow()
	Fit.expect(T, a, row2, { kinds = {}, growth = { frame = row2, content = 40, pad = 2 } })
	ok(select(5, card.shiftRows[3]:GetPoint(1)) < y3, "the row under it moved down")
	ok(card:GetHeight() > h, "the card grew")
	row2.text.GetStringHeight = realH
	ticks[2].label = short
	D.RefreshNow()
	eq(card:GetHeight(), h, "and back")

	-- fewer ticks, none, and all again
	local all = { ticks[1], ticks[2], ticks[3], ticks[4], ticks[5] }
	ticks[5], ticks[4] = nil, nil
	D.RefreshNow()
	ok(not card.shiftRows[4]:IsShown() and not card.shiftRows[5]:IsShown(), "spare rows hidden")
	DR.FirstShiftTicks = function() return nil end
	D.RefreshNow()
	ok(not card:IsShown(), "no ticks: no card")
	DR.FirstShiftTicks = function() return all end
	D.RefreshNow()
	ok(card:IsShown(), "the card is back")
	for i = 1, 5 do ok(card.shiftRows[i]:IsShown(), "row " .. i .. " is back") end

	DR.FirstShiftTicks = real
	T.clean(w)
end)
