-- tests/v3_foundation/item_words_test.lua (3.0.0): the words of a row and of a paragraph in lines (Theme/Forms.lua). A line made of parts
-- ("12 shards \194\183 not in your group") that needs more than one line breaks between two parts; one sentence gets lines about even; a paragraph on a
-- page is as tall as the lines the game draws, not as the lines that were worked out.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local DOT = " \194\183 "

local function world()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local page = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	page:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 100, -20)
	page:SetSize(320, 600)
	return w, c.W.Theme, page
end

test("v3 item words: parts joined by a dot stay whole: the line breaks between two of them, and the dot there goes", function()
	local w, Th, page = world()
	local fs = Th.Text(page, "sub", "white", "LEFT", "regular")
	local parts = { "12 Soul Shards", "not in your group", "third in the queue" }
	local line = table.concat(parts, DOT)
	eq(Th.AtDots(fs, line, 2000), line, "room for all: as given")
	local two = Th.FitWidth(fs, parts[1] .. DOT .. parts[2])
	eq(Th.AtDots(fs, line, two + 1), parts[1] .. DOT .. parts[2] .. "\n" .. parts[3], "two parts and one")
	eq(Th.AtDots(fs, line, 1), table.concat(parts, "\n"), "no room for two: each on its own")
	local one = "A sentence without any dot in the middle."
	eq(Th.AtDots(fs, one, 1), one, "one sentence is left to the game")
	-- (the raid's row on Ride home: "Ana runs summons \194\183 2 Warlocks", and under it that it costs nothing)
	local own = parts[1] .. DOT .. parts[2] .. "\n" .. parts[1] .. DOT .. parts[2]
	eq(Th.AtDots(fs, own, two + 1), own, "words with a break of their own: a line that fits keeps its dot")
	eq(Th.AtDots(fs, own, 1), (own:gsub(DOT, "\n")), "and each line breaks by itself")
	T.clean(w)
end)

test("v3 item words: a row breaks its second line at the dots, keeps the words it was given, and has no word alone on the last line", function()
	local w, Th, page = world()
	local row = Th.ItemRow(page, { right = {} })
	local parts = { "12 Soul Shards", "not in your group", "third in the queue", "asked two minutes ago" }
	local line = table.concat(parts, DOT)
	row:Set({ title = "Mia", sub = line })
	row:Fit(240)
	local said = row.sub.wuberText
	ok(said:find("\n", 1, true), "more than one line: " .. said)
	eq(said:gsub("\n", DOT), line, "the same parts, in the same order")
	for one in (said .. "\n"):gmatch("([^\n]*)\n") do ok(Th.FitWidth(row.sub, one) <= row.sub:GetWidth() + 1, "a line is whole: " .. one) end
	row:Fit(2000)
	eq(row.sub.wuberText, line, "with room again it is one line")
	-- one sentence: no line is much shorter than the others
	row:Set({ title = "Mia", sub = "They asked for a summon to Ratchet and wait at the bank there" })
	row:Fit(300)
	local narrow = row.sub:GetWidth()
	local h = row:GetHeight()
	row:Fit(300)
	eq(row:GetHeight(), h, "asked again: the same height")
	ok(narrow < 300, "the words are drawn no wider than they need: " .. narrow)
	T.clean(w)
end)

test("v3 item words: a paragraph that is held tight is as tall as the lines the game draws", function()
	local w, Th, page = world()
	local fs = Th.Para(page, "sub", "white", 200, "regular")
	fs:SetText("Two lines of words that the game draws in fewer lines than were worked out for them.")
	local drawn = 2
	fs.GetNumLines = function() return drawn end
	fs.IsTruncated = function(self) return self:GetHeight() < drawn * 10 end
	local function high(n) return n * 10 end
	eq(Th.ParaFit(fs, 4, high), 4, "as it was: the lines worked out")
	local n, h = Th.ParaFit(fs, 4, high, true)
	eq(n, 2) eq(h, 20)
	eq(fs:GetHeight(), 20)
	-- a font whose lines stand further apart: the few pixels it needs, not an empty line
	fs.IsTruncated = function(self) return self:GetHeight() < 24 end
	n, h = Th.ParaFit(fs, 4, high, true)
	eq(n, 2) eq(h, 25)
	n, h = Th.ParaFit(fs, 2, high, true)
	eq(n, 2, "also when the lines were worked out right") eq(h, 25)
	eq(select(2, Th.ParaFit(fs, 2, high)), 30, "any other paragraph: whole lines, as it was")
	-- the game's own answer is wrong (it is cut at that height): the lines worked out stand
	fs.IsTruncated = function(self) return self:GetHeight() < 40 end
	eq(Th.ParaFit(fs, 4, high, true), 4)
	eq(fs:GetHeight(), 40)
	T.clean(w)
end)
