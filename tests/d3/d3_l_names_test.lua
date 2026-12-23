-- Design round 3, group L: no number is a text size any more. The big per-hour figure steps hero, display, title as its
-- text grows (and fits its 160 px room); a pill's label is named by its height; opts.size callers draw what they drew.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	T.settle(w)
	return w, r, r.W.Theme
end
local function sizeOf(fs)
	local _, size = fs:GetFont()
	return size
end

test("d3 l: the Earnings big number is the hero size while it is short, never bigger as its text grows, and always fits its room", function()
	-- (3.0.0) the page's own label takes its size from its room (Mod.figureSize is gone), so the drawn page is asked
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = d.W, d.W.Drive
	local Th = W.Theme
	T.openDrive(d)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	local s = W.UI.drive.screens.earnings
	local copper = 0
	DR.LogTotals = function() return { copper = copper, tips = 0, rides = 3, asks = 0, match = 0, open = 60, wreq = 0, wdec = 0, rivals = 0 } end
	local last, first, before = nil, nil, ""
	for n = 1, 14 do
		copper = tonumber(("8"):rep(n)) * 10000
		s.update()
		local text, size = s.per:GetText(), sizeOf(s.per)
		ok(#text > #before, "the figure grows: " .. text)
		before = text
		if n == 1 then
			first = size
			eq(size, Th.SIZE.hero, "a short figure is hero")
		end
		ok(not last or size <= last, "a longer figure never gets a bigger size (" .. n .. " digits: " .. tostring(last) .. ", " .. size .. ")")
		last = size
		ok(not T.H.truncation(s.per), text .. " is whole at " .. size)
		ok(Th.MeasureText(text, size, "bold") <= s.per:GetWidth() + 0.5, text .. " at " .. size .. " fits its " .. s.per:GetWidth())
		ok(s.per:GetLeft() >= s.hero:GetLeft() - 0.5 and s.per:GetRight() <= s.hero:GetRight() + 0.5, text .. " stays inside the page")
	end
	ok(last < first, "the longest is smaller than the shortest: " .. last .. " and " .. first)
	eq(#w.errors, 0, "no Lua errors")
end)

test("d3 l: a pill's label is named by its height: 50 high heading, 40 high body, 30 high sub", function()
	local _, r, Th = rider()
	local P = r.env.UIParent
	for h, want in pairs({ [50] = "heading", [40] = "body", [30] = "sub" }) do
		local b = Th.Pill(P, "Go", "dark", 160, h)
		eq(sizeOf(b.label), Th.SIZE[want], h .. " high: " .. want)
		eq(b.label.wuberPx, Th.SIZE[want], h .. " high: remembered as " .. want)
	end
end)

test("d3 l: opts.size callers draw what they drew (a tag, a field, a paragraph) and names work as numbers did", function()
	local _, r, Th = rider()
	local P = r.env.UIParent
	local tag = Th.Tag(P, "Time saved", { size = "sub" })
	eq(sizeOf(tag.label), 12, "tag sub")
	local small = Th.Tag(P, "You", { size = "caption" })
	eq(sizeOf(small.label), 11, "tag caption (10 drew 11)")
	local plain = Th.Tag(P, "Plain", {})
	eq(sizeOf(plain.label), 12, "a tag with no size is sub")
	local f = Th.Field(P, 200, 30, { size = "caption" })
	eq(sizeOf(f.edit), 11, "field caption")
	local g = Th.Field(P, 200, 30, {})
	eq(sizeOf(g.edit), 14, "a field with no size is body")
	local p = Th.Para(P, "body", "muted", 200)
	eq(sizeOf(p), 14, "paragraph body")
	local h = p:SetPara("one two three")
	ok(type(h) == "number" and h > 0, "a paragraph's height is a number")
	eq(Th.ROW.title, "body", "a row's title is body")
	eq(Th.ROW.sub, "caption", "a row's sub is caption")
end)
