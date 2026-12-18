-- Tests of the 2.8.0 card pictures: each Wuber Eats card and the Mage tip shows its own painted picture (food card: hungry,
-- water card: thirsty, "Wuber Eats is here": here, the Mage's first look: mage, the Mage tip: magetip), the files are
-- 128 x 128 32-bit TGAs, and every card still fits its picture and words in every language at the smallest and largest window.
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "pictures 280"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA
local SIT = 4
local LOCALES = { "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
local SIZES = { { 1024, 768 }, { 2560, 1440 } }

local function texture(f, name)
	local found
	local function walk(x)
		if found or type(x) ~= "table" or type(x.GetRegions) ~= "function" or not H.visible(x) then return end
		for _, r in ipairs({ x:GetRegions() }) do
			local s = H.state[r]
			local p = s and s.texture
			if type(p) == "string" and H.visible(r) and p:gsub("\\", "/"):lower():find(name, 1, true) then found = r return end
		end
		for _, kid in ipairs({ x:GetChildren() }) do walk(kid) end
	end
	walk(f)
	return found
end

local function tga(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local h = f:read(18)
	f:close()
	if not h or #h < 18 then return nil end
	local function u16(i) return h:byte(i) + 256 * h:byte(i + 1) end
	return { kind = h:byte(3), w = u16(13), h = u16(15), bits = h:byte(17) }
end

local function overlaps(a, b)
	local al, ar, at, ab = a:GetLeft(), a:GetRight(), a:GetTop(), a:GetBottom()
	local bl, br, bt, bb = b:GetLeft(), b:GetRight(), b:GetTop(), b:GetBottom()
	if not (al and bl) then return false end
	return al < br and bl < ar and ab < bt and bb < at
end

-- a Mage who delivers and a buyer who has seen the hello card unless opts.hello
local function world(opts)
	opts = opts or {}
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = opts.class or "WARRIOR", locale = opts.locale, screenW = opts.screenW, screenH = opts.screenH })
	for _, c in ipairs({ m, b }) do if c.W.db then c.W.db.helperNudgeOff = true end end
	if not opts.hello then
		local d = b.W.Char()
		d.eatsOffer = d.eatsOffer or {}
		d.eatsOffer.bought = true
	end
	T.settle(w)
	if opts.water ~= false then m:setBag(5350, 40) end
	if opts.food ~= false then m:setBag(5349, 20) end
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(8)
	return w, m, b
end

local function offerCard(b) return b.W.Mod("UI.Eats.Offer").Card() end

test("pictures 280: the five card pictures are 128 x 128, 32-bit uncompressed TGAs", function()
	for _, n in ipairs({ "hungry", "thirsty", "here", "magetip", "mage" }) do
		local t = tga(H.root .. "/Wuber/Media/eats_pic_" .. n .. ".tga")
		ok(t ~= nil, "eats_pic_" .. n .. ".tga is in Wuber/Media")
		if t then
			eq(t.kind, 2, n .. ": uncompressed true colour")
			eq(t.bits, 32, n .. ": 32 bits")
			eq(t.w, 128, n .. ": width")
			eq(t.h, 128, n .. ": height")
		end
	end
end)

test("pictures 280: the food card shows the hungry picture, the water card the thirsty one", function()
	local w, m, b = world({ water = false })
	b:setBuffs({ { name = "Food", spellId = 433 } })
	w:advance(SIT + 1)
	local c = offerCard(b)
	ok(c and H.visible(c), "the food card shows")
	ok(c and texture(c, "media/eats_pic_hungry") ~= nil, "the hungry picture")
	ok(c and texture(c, "media/eats_gnome") == nil, "not the gnome")
	T.clean(w)
	local w2, m2, b2 = world({ food = false, class = "PRIEST" })
	b2:setBuffs({ { name = "Drink", spellId = 430 } })
	w2:advance(SIT + 1)
	local c2 = offerCard(b2)
	ok(c2 and H.visible(c2), "the water card shows")
	ok(c2 and texture(c2, "media/eats_pic_thirsty") ~= nil, "the thirsty picture")
	T.clean(w2)
	-- both kinds on offer: the here picture
	local w3, m3, b3 = world({ class = "PRIEST" })
	b3:setBuffs({ { name = "Food", spellId = 433 } })
	w3:advance(SIT + 1)
	local c3 = offerCard(b3)
	ok(c3 and texture(c3, "media/eats_pic_here") ~= nil, "both kinds: the here picture")
	T.clean(w3)
end)

test("pictures 280: the Wuber Eats is here card shows the here picture", function()
	local w, m, b = world({ hello = true })
	b.W.Mod("UI.Eats.Offer").Try("hello", true)
	local c = offerCard(b)
	ok(c and H.visible(c), "the hello card shows")
	ok(c and texture(c, "media/eats_pic_here") ~= nil, "the here picture")
	T.clean(w)
end)

test("pictures 280: the Mage tip shows the magetip picture", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { level = 60, spells = { 5504 } })
	if m.W.db then m.W.db.helperNudgeOff = true end
	T.settle(w)
	w:advance(130)
	local tip = m.W.Mod("UI.Bird").MageTipCard()
	ok(tip and H.visible(tip), "the Mage tip shows")
	ok(tip and texture(tip, "media/eats_pic_magetip") ~= nil, "the magetip picture")
	T.clean(w)
end)

test("pictures 280: the cards fit their picture and words in every language at the smallest and largest window", function()
	if not T.HAVE_UI then return end
	local function inside(c, parts, loc)
		local top, bottom = c:GetTop(), c:GetBottom()
		for _, part in ipairs(parts) do
			if part and H.visible(part) then
				ok(part:GetTop() <= top + 0.5 and part:GetBottom() >= bottom - 0.5, loc .. ": a part stays inside the card")
				ok(part:GetLeft() >= c:GetLeft() - 0.5 and part:GetRight() <= c:GetRight() + 0.5, loc .. ": inside the card's width")
			end
		end
	end
	for _, loc in ipairs(LOCALES) do
		for _, size in ipairs(SIZES) do
			for _, who in ipairs({ { "WARRIOR", "Food", false, true }, { "PRIEST", "Drink", true, false }, { "WARRIOR", "Food", true, true } }) do
				local w, m, b = world({ locale = loc, screenW = size[1], screenH = size[2], class = who[1], water = who[3], food = who[4] })
				b:setBuffs({ { name = who[2], spellId = (who[2] == "Drink") and 430 or 433 } })
				w:advance(SIT + 1)
				local c = offerCard(b)
				ok(c and H.visible(c), loc .. " card shown")
				if c then
					inside(c, { c.pic, c.brand, c.title, c.line, c.order, c.notNow, c.x }, loc)
					ok(not overlaps(c.pic, c.title) and not overlaps(c.pic, c.line), loc .. ": the picture clear of the words")
					ok(not overlaps(c.pic, c.order) and not overlaps(c.pic, c.notNow), loc .. ": the picture clear of the buttons")
					ok(c.order:GetTop() <= c.pic:GetBottom() + 0.5, loc .. ": the buttons under the picture")
				end
				T.clean(w)
			end
			local w = T.newWorld()
			local m = E.mage(w, MAGE, { level = 60, spells = { 5504 }, screenW = size[1], screenH = size[2], locale = loc })
			if m.W.db then m.W.db.helperNudgeOff = true end
			T.settle(w)
			w:advance(130)
			local tip = m.W.Mod("UI.Bird").MageTipCard()
			ok(tip and H.visible(tip), loc .. " Mage tip shown")
			if tip then
				m:clickOn(tip.how)
				w:advance(0.3)
				inside(tip, { tip.pic, tip.title, tip.line, tip.guide, tip.box, tip.setUp }, loc .. " tip")
				ok(not overlaps(tip.pic, tip.title) and not overlaps(tip.pic, tip.line), loc .. ": tip picture clear of the words")
				ok(not overlaps(tip.pic, tip.box) and not overlaps(tip.pic, tip.setUp), loc .. ": tip picture clear of the box and buttons")
			end
			T.clean(w)
		end
	end
end)
