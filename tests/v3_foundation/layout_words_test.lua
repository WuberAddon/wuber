-- tests/v3_foundation/layout_words_test.lua: the measuring rule (Theme/Flow.lua) and T.Column (Theme/Stack.lua) with real words:
-- the shipped fonts' and the language fonts' real widths (tools/preview/textlayout.lua, the layout check's model), the nine
-- languages, a font that arrives late, another size of the window.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
-- runs fn with the real widths, every letter on whole screen pixels, and puts everything back whatever happens
local function real(loc, fn)
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics = TL
	TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = 1080 / 1082, "round", "round", 1
	if loc then TL.LF.installCaseModel() end
	local went, err = pcall(fn)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
	TL.LF.removeCaseModel()
	if not went then error(err, 0) end
end

local function world(loc, width, height, prepare)
	local w = T.newWorld()
	if loc then w:setLocale(loc) end
	if prepare then prepare(w) end
	local c = w:addClient("Flowa", { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = loc, languageOn = loc ~= nil,
		allowMissing = not T.HAVE_UI })
	if not prepare then T.settle(w) end
	local page = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	page:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 100, -20)
	page:SetSize(width or 360, height or 600)
	return w, c, c.W.Theme, page
end
local function words(Th, parent, size, text)
	local fs = Th.Text(parent, size, "white", "LEFT")
	fs:SetText(text)
	return fs
end
local function button(c, w, h)
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:SetSize(w, h)
	return f
end
local function lines(fs) return fs:GetNumLines() end

-- what is wrong with the words of these labels, placed under each other in this order: cut, wider than the room, over each other
local function faults(list, room, out)
	out = out or {}
	local before
	for _, fs in ipairs(list) do
		local r, text, e = H.rect(fs), tostring(fs:GetText()), H.effScale(fs)
		if text:find("%S") then
			if fs:IsTruncated() then out[#out + 1] = "cut at " .. room .. ": " .. text end
			if r.w > room * e + 0.01 then out[#out + 1] = "wider than its room: " .. text end
			local tall = (H.metricLayout(fs).height or 0) * e
			if tall > r.h + 0.51 then out[#out + 1] = ("%d lines are %.1f high in %.1f: %s"):format(lines(fs), tall, r.h, text) end
			if before and r.b + r.h > before.b + 0.01 then out[#out + 1] = "over the one above it: " .. text end
			before = r
		end
	end
	return out
end

-- how wide the longest word of a text is; part: what a word is here (Chinese and Korean lines break inside their own words, never inside
-- one of Latin letters, such as a chat command, nor before the marks that follow it, such as a bracket and a comma)
local function longest(Th, page, size, text, part)
	local fs, most = words(Th, page, size, ""), 0
	for word in text:gmatch(part or "%S+") do
		fs:SetText(word)
		most = math.max(most, H.metricLayout(fs).width)
	end
	fs:Hide()
	return most
end

-- every nth text of the client's own language, in a fixed order (fits: the next one that does, when that one does not)
local function sample(W, n, fits)
	local keys, list = {}, {}
	for k, v in pairs(W.L) do
		if type(k) == "string" and type(v) == "string" and v:find("%S") then keys[#keys + 1] = k end
	end
	table.sort(keys)
	for i = 1, #keys, n do
		local at = i
		while fits and keys[at + 1] and not fits(W.L[keys[at]]) do at = at + 1 end
		list[#list + 1] = W.L[keys[at]]
	end
	local own = 0
	for i = 1, #keys, n do if W.L[keys[i]] ~= keys[i] then own = own + 1 end end
	return list, #keys, own
end

for _, loc in ipairs({ "deDE", "ruRU", "frFR", "esES", "esMX", "ptBR", "koKR", "zhCN", "zhTW" }) do
	local spaced = not loc:find("^zh") and loc ~= "koKR" -- (Chinese and Korean lines break inside a word)
	test("v3 words: no text of this language is cut or lies over another in a column, wide or narrow: " .. loc, function()
		real(loc, function()
			local w, c, Th, page = world(loc)
			-- (no column can break a word: one longer than the narrowest column in these letters is tried in the next smaller ones,
			-- and one longer than it even in the smallest is not for such a column)
			local function fits(text, size) return longest(Th, page, size or "caption", text, not spaced and "[!-~]+[\227\239\128-\191]*" or nil) <= 144 end
			local texts, all, own = sample(c.W, 40, fits)
			ok(#texts >= 40 and own > #texts * 0.8, "enough texts, in this language: " .. own .. " of " .. #texts .. " of " .. all)
			local col = Th.Column(page, { scroll = true })
			local labels, sizes = {}, { "caption", "body", "heading", "title" }
			for i, text in ipairs(texts) do
				local at = i % 4 + 1
				while at > 1 and not fits(text, sizes[at]) do at = at - 1 end
				labels[i] = col:Add(words(Th, col.body, sizes[at], text))
			end
			local bad = {}
			for _, width in ipairs({ 360, 180, 520 }) do
				page:SetWidth(width)
				local _, full = col:Layout(width)
				faults(labels, width - 36, bad)
				local last = H.rect(labels[#labels])
				ok(math.abs((H.rect(col.body).b + H.rect(col.body).h - last.b) - (full - 18)) < 1, "the whole height is the words' own at " .. width)
			end
			eq(#bad, 0, table.concat(bad, "\n  "))
			T.clean(w)
		end)
	end)
end

test("v3 words: a German label wraps at its width and is as tall as its lines; the next part starts under them", function()
	real("deDE", function()
		local w, c, Th, page = world("deDE")
		local col = Th.Column(page)
		local fs = words(Th, col.body, "body", "Dein Fahrer wartet am Beschwörungsstein vor den Höhlen des Wehklagens auf dich und braucht noch zwei Helfer.")
		col:Add(fs)
		local under = col:Add(button(c, 10, 20))
		col:Layout(360)
		eq(lines(fs), 3, "three lines at 324")
		local tall = H.rect(fs).h
		ok(tall >= Th.TextHeight(fs, 3) and tall < Th.TextHeight(fs, 4), "as tall as three lines: " .. tall)
		eq(H.rect(fs).b - (H.rect(under).b + 20), 8, "the usual gap under the last line")
		col:Layout(600)
		eq(lines(fs), 2, "two at 564")
		ok(H.rect(fs).h < tall, "and lower")
		fs:SetText("Ja")
		col:Layout(600)
		eq(lines(fs), 1, "shorter words: one line")
		-- a label made for one line of a typed height, as the old pages have them
		local old = words(Th, col.body, "body", "Dein Fahrer wartet am Beschwörungsstein vor den Höhlen des Wehklagens auf dich und braucht noch zwei Helfer.")
		old:SetMaxLines(1)
		old:SetHeight(16)
		col:Add(old)
		col:Layout(360)
		eq(lines(old), 3, "it wraps like any other")
		eq(H.rect(old).h, tall, "and is as tall as its lines")
		eq(#faults({ old }, 324), 0, "nothing is cut")
		T.clean(w)
	end)
end)

test("v3 words: only a word wider than the whole room is drawn smaller, just enough, and gets its size back", function()
	real("deDE", function()
		local w, c, Th, page = world("deDE")
		local col = Th.Column(page, { pad = 0 })
		local fs = words(Th, col.body, "title", "Beschwörungsgeschwindigkeit")
		local base = fs.wuberBase
		col:Add(fs)
		col:Layout(400)
		eq(fs.wuberBase, base, "room enough: its own size")
		col:Layout(200)
		ok(fs.wuberBase < base, "too wide: smaller, " .. fs.wuberBase)
		eq(fs:IsTruncated(), false, "and whole")
		eq(lines(fs), 1, "on one line")
		local small = fs.wuberBase
		fs:SetText("Hallo Welt, das hier passt immer")
		col:Layout(200)
		eq(fs.wuberBase, base, "other words: its own size again, on more lines")
		ok(lines(fs) >= 2, "wrapped")
		fs:SetText("Beschwörungsgeschwindigkeit")
		col:Layout(200)
		eq(fs.wuberBase, small, "smaller again")
		c.W.Fire("FONT_READY")
		col:Layout(200)
		eq(fs.wuberBase, small, "the same after another measure, not smaller each time")
		col:Layout(400)
		eq(fs.wuberBase, base, "more room: its own size")
		-- a word no size makes fit breaks inside instead of ending in dots
		fs:SetText(("Donaudampfschifffahrt"):rep(3))
		local asked
		local was = fs.SetNonSpaceWrap
		fs.SetNonSpaceWrap = function(self, on) asked = on return was(self, on) end
		col:Layout(150)
		eq(asked, true, "the game may break it")
		T.clean(w)
	end)
end)

test("v3 words: a picture in the words is no word, and a line break in them is one", function()
	real(nil, function()
		local w, c, Th, page = world(nil)
		local col = Th.Column(page, { pad = 0 })
		local fs = words(Th, col.body, "body", "|TInterface\\Some Folder\\With A Very Long Name That Is Wider Than All Of The Room\\Coin:14|t |cffffd10012g|r")
		local base = fs.wuberBase
		col:Add(fs)
		col:Layout(100)
		eq(fs.wuberBase, base, "its own size")
		fs:SetText("|TInterface\\AVeryLongFolderNameThatIsWiderThanAllOfTheRoomThereIs\\Coin:14|t |cffffd10012g|r")
		eq(col:Layout(100), math.ceil(Th.TextHeight(fs, 1)), "one line")
		eq(fs.wuberBase, base, "at its own size")
		fs:SetText("One\nTwo|nThree")
		local row = col:Row({ fs, button(c, 20, 20) })
		col:Layout(300)
		ok(H.rect(fs).w < 60, "as wide as its widest line: " .. H.rect(fs).w)
		ok(row.height >= Th.TextHeight(fs, 2), "as tall as its lines")
		T.clean(w)
	end)
end)

test("v3 words: a row keeps price, words and button side by side while every word fits, then goes on to a next line", function()
	for _, case in ipairs({
		{ "deDE", "Beschwörung nach Sturmwind, Kathedralenplatz", "Anfragen" },
		{ "ruRU", "Призыв в Штормград, Соборная площадь", "Попросить" },
		{ "koKR", "스톰윈드 대성당 광장으로 소환", "요청" },
	}) do
		real(case[1], function()
			local w, c, Th, page = world(case[1])
			local col = Th.Column(page, { pad = 0 })
			local price, dest = words(Th, col.body, "heading", "12g 50s"), words(Th, col.body, "body", case[2])
			local b = Th.Pill(col.body, case[3], "primary", 96, 32)
			local row = col:Row({ price, dest, b }, { fill = dest })
			local seen = {}
			for width = 420, 160, -20 do
				col:Layout(width)
				local p, d, a, all = H.rect(price), H.rect(dest), H.rect(b), H.rect(row)
				local what = case[1] .. " at " .. width .. ": "
				ok(not price:IsTruncated() and not dest:IsTruncated(), what .. "no word is cut")
				eq(lines(price), 1, what .. "the price stays on one line")
				for name, r in pairs({ price = p, words = d, button = a }) do
					ok(r.l >= all.l - 0.01 and r.l + r.w <= all.l + all.w + 0.01, what .. name .. " inside the row")
					ok(r.b >= all.b - 0.01 and r.b + r.h <= all.b + all.h + 0.01, what .. name .. " no higher than the row")
				end
				local function apart(x, y) return x.l + x.w <= y.l + 0.01 or y.l + y.w <= x.l + 0.01 or x.b >= y.b + y.h - 0.01 or y.b >= x.b + x.h - 0.01 end
				ok(apart(p, d) and apart(d, a) and apart(p, a), what .. "nothing over another")
				seen[row.lines] = true
			end
			ok(seen[1] and seen[2], case[1] .. ": one line when wide, more when narrow")
			T.clean(w)
		end)
	end
end)

test("v3 words: a grid shows fewer cells when a German word would not fit its cell", function()
	real("deDE", function()
		local w, c, Th, page = world("deDE")
		local col = Th.Column(page, { pad = 0 })
		local cells = {}
		for i, text in ipairs({ "Fahrten", "Beschwörungen", "Trinkgeld", "Bewertung" }) do cells[i] = words(Th, col.body, "body", text) end
		local grid = col:Grid(cells, { cols = 4 })
		col:Layout(560)
		eq(grid.across, 4, "four in a wide page")
		col:Layout(324)
		eq(grid.across, 2, "two and two in the phone")
		col:Layout(120)
		eq(grid.across, 1, "one when it is narrow")
		eq(#faults(cells, 120), 0, "no word is cut")
		for _, fs in ipairs(cells) do eq(fs.wuberBase, cells[1].wuberBase, "and none is smaller than another") end
		T.clean(w)
	end)
end)

test("v3 words: the slot's button stands still while the German words above it grow, in a page and in a card that grows", function()
	real("deDE", function()
		local w, c, Th, page = world("deDE", 360, 420)
		local col = Th.Column(page, { scroll = true, foot = true })
		col:Add(words(Th, col.body, "title", "Wohin?"))
		local note, why = words(Th, col.foot, "caption", ""), words(Th, col.foot, "body", "")
		local b = Th.Pill(col.foot, "Anfragen", "primary", 100, 46)
		col:Foot(note)
		col:Foot(why)
		col:Foot(b)
		local card = Th.Column(page, { foot = true, maxHeight = 300, pad = "pad.card" })
		local cardNote = card:Add(words(Th, card.body, "body", ""))
		local cardButton = card:Foot(Th.Pill(card.foot, "Annehmen", "primary", 100, 46))
		col:Layout(360)
		card:Layout(360)
		local r, r2, top = H.rect(b), H.rect(cardButton), 0
		local text = ""
		for i = 1, 14 do
			text = text .. "Die Beschwörung kostet dich nichts, solange dein Fahrer nicht wirkt. "
			note:SetText(text)
			why:SetText(i % 3 == 0 and "Du bist im Kampf." or "")
			cardNote:SetText(text)
			if i == 7 then w:enterCombat(c) end
			col:Layout(360)
			card:Layout(360)
			local n, n2 = H.rect(b), H.rect(cardButton)
			ok(n.b == r.b and n.l == r.l and n.h == r.h, "the page's button, " .. i .. " sentences")
			ok(n2.b == r2.b and n2.l == r2.l and n2.h == r2.h, "the card's button, " .. i .. " sentences")
			ok(H.rect(note).b >= n.b + n.h, "the words end above it")
			ok(H.rect(card).h >= top, "the card grows")
			top = H.rect(card).h
			ok(not note:IsTruncated() and not cardNote:IsTruncated(), "nothing is cut")
		end
		eq(top, 300, "the card is as tall as it may be, and scrolls")
		ok(card.scroll.max > 0, "it scrolls")
		w:leaveCombat(c)
		T.clean(w)
	end)
end)

test("v3 words: a font that arrives late: the column stands with a guess, and is laid out again by itself when it is there", function()
	for _, loc in ipairs({ false, "deDE" }) do
		real(loc or nil, function()
			local w, c, Th, page = world(loc or nil, 360, 600, function(w) w.fontReadyAt = (w.time or 0) + 6 end)
			local col = Th.Column(page)
			local labels = {}
			for i = 1, 4 do
				labels[i] = col:Add(words(Th, col.body, i == 1 and "title" or "body",
					"A driver is waiting at the meeting stone in front of the Wailing Caverns and needs two more helpers for " .. i .. " gold."))
			end
			local card = col:Add(Th.Card(col.body, 10, 10))
			local inner = Th.Column(card)
			labels[5] = inner:Add(words(Th, inner.body, "caption", "The summon costs you nothing until your driver casts it, and you can say no."))
			local heights = {}
			function col.onHeight(shown) heights[#heights + 1] = shown end
			local first = col:Layout(360)
			ok(first > 200, "something to see before the font is there: " .. first)
			w:advance(12)
			eq(#faults({ labels[1], labels[2], labels[3], labels[4] }, 324), 0, "the words are whole and under each other")
			eq(#faults({ labels[5] }, 300), 0, "in the card too")
			local again = col:Layout(360)
			eq(heights[#heights], again, "it was laid out by itself, not at this call")
			-- as one that was made with the font there
			local other = Th.Column(button(c, 360, 600))
			for i = 1, 4 do other:Add(words(Th, other.body, i == 1 and "title" or "body", labels[i]:GetText())) end
			local card2 = other:Add(Th.Card(other.body, 10, 10))
			local inner2 = Th.Column(card2)
			inner2:Add(words(Th, inner2.body, "caption", labels[5]:GetText()))
			eq(other:Layout(360), again, "as tall as one made later")
			T.clean(w)
		end)
	end
end)

test("v3 words: another size of the window: the words are measured again as they are drawn there, without a call", function()
	real("deDE", function()
		local w, c, Th, page = world("deDE", 260, 600)
		local col = Th.Column(page)
		local labels = {}
		for i, size in ipairs({ "caption", "body", "heading", "title" }) do
			labels[i] = col:Add(words(Th, col.body, size, "Dein Fahrer wartet am Beschwörungsstein vor den Höhlen des Wehklagens auf dich."))
		end
		col:Layout(260)
		for _, scale in ipairs({ 0.6, 0.8, 1.25, 1.6, 1 }) do
			page:SetScale(scale)
			Th.Resized(page)
			w:advance(0.1)
			local bad = faults(labels, 224)
			eq(#bad, 0, "at " .. scale .. ": " .. table.concat(bad, "\n  "))
		end
		T.clean(w)
	end)
end)

test("v3 words: a paragraph (T.Para) in a column takes the column's width and its own height", function()
	real("ruRU", function()
		local w, c, Th, page = world("ruRU")
		local col = Th.Column(page)
		local p = Th.Para(col.body, "body", "muted", 100)
		p:SetPara("Водитель ждёт вас у камня встреч перед Пещерами Стенаний, и ему нужны ещё два помощника, чтобы вас призвать.")
		col:Add(p)
		local under = col:Add(button(c, 10, 20))
		col:Layout(360)
		eq(#faults({ p }, 324), 0, "whole")
		ok(H.rect(p).w > 300, "at the column's width")
		eq(H.rect(p).b - (H.rect(under).b + 20), 8, "the next part under it")
		T.clean(w)
	end)
end)

test("v3 words: a size its page picks stays, also when a long word had been drawn that small", function()
	real("deDE", function()
		local w, c, Th, page = world("deDE")
		local col = Th.Column(page, { pad = 0 })
		local fs = words(Th, col.body, "title", "Donaudampfschifffahrtsgesellschaft")
		local base = fs.wuberBase
		col:Add(fs)
		col:Layout(150)
		local small = fs.wuberBase
		ok(small < base, "drawn smaller: " .. small)
		Th.RefreshText() -- (all words are set again: that is no page's pick)
		fs:SetText("Kurz")
		col:Layout(150)
		eq(fs.wuberBase, base, "other words: its own size")
		fs:SetText("Donaudampfschifffahrtsgesellschaft")
		col:Layout(150)
		eq(fs.wuberBase, small, "smaller again")
		Th.SetFont(fs, small) -- (a title is bold, a size picked by its number or as a caption is not)
		fs:SetText("Kurz")
		col:Layout(150)
		eq(fs.wuberBase, small, "the page's own pick")
		col:Layout(400)
		eq(fs.wuberBase, small, "wherever there is room")
		Th.SetFont(fs, "title")
		col:Layout(400)
		eq(fs.wuberBase, base, "until it picks another")
		T.clean(w)
	end)
end)

test("v3 words: a page that picks the very size and weight a long word was drawn in keeps it, too", function()
	real("deDE", function()
		local w, c, Th, page = world("deDE")
		local col = Th.Column(page, { pad = 0 })
		local fs = words(Th, col.body, "title", "Donaudampfschifffahrtsgesellschaft")
		col:Add(fs)
		col:Layout(150)
		local small = fs.wuberBase
		Th.SetFont(fs, small, fs.wuberWeight)
		fs:SetText("Kurz")
		col:Layout(150)
		eq(fs.wuberBase, small, "its page's size now")
		T.clean(w)
	end)
end)
