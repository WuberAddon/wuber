-- Wuber Eats E3, the buyer's screens on the Ride home card (Wuber/UI/Eats/Card.lua working state, Wuber/UI/Eats/Shop.lua):
-- the card ("Thirsty? A Mage can bring it."), the Mage list, the order sheet (6 stacks at most, one trade; the cap is
-- shown) and the order status, in English and the nine other languages, through the layout check's text model (as
-- tests/eats/card_states_test.lua): every shown line wraps inside the card, none is cut, none runs out of the card.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats shop layout"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

local NINE = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
local WIDTH = 300 -- the narrow window's card

local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
local FitKnown = assert(loadfile(H.root .. "/tools/layout-check.lua"))("--fit-lib")
local function sweepText(loc)
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics = TL
	TL.PX = 1080 / 768
	TL.SNAP, TL.SIZE_SNAP = "round", "round"
	TL.STRETCH = loc and FitKnown.STRETCH[loc] and (1 + FitKnown.STRETCH[loc] / 100) or 1
	if loc then TL.LF.installCaseModel() end
	return function()
		H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
		TL.LF.removeCaseModel()
	end
end

local function opts(loc)
	local o = { class = "WARRIOR", saved = { Wuber = {} }, screenW = 1920 / 1080 * 768, screenH = 768, physW = 1920, physH = 1080 }
	if loc then
		o.locale = loc
		o.saved.Wuber.languageTest = true
		o.prepare = function(env) env.GetLocale = function() return loc end end
	end
	return o
end

-- every shown font string under f (pill labels too)
local function strings(f, out)
	if type(f) ~= "table" or type(f.GetRegions) ~= "function" then return out end
	for _, r in ipairs({ f:GetRegions() }) do
		if type(r.GetText) == "function" and H.visible(r) and E.text(r) ~= "" then out[#out + 1] = r end
	end
	for _, kid in ipairs({ f:GetChildren() }) do strings(kid, out) end
	return out
end

local function checkAll(card, what)
	ok(card and H.visible(card), what .. ": the card shows")
	if not card then return 0 end
	local cr = H.rect(card)
	local list = strings(card, {})
	for _, fs in ipairs(list) do
		local okT, isT = pcall(fs.IsTruncated, fs)
		local tr = H.truncation(fs)
		local cut = (tr and tr.stale) or (okT and isT and not rawget(fs, "wuberEllipsis"))
		ok(not cut, what .. ": cut: " .. E.text(fs) .. " [" .. (tr and tr.stale and "stale " or "") .. "lines "
			.. tostring(fs.paraLines) .. ", height " .. tostring(fs:GetHeight()) .. ", game lines " .. tostring(fs:GetNumLines())
			.. ", room " .. tostring(H.textRoom(fs)) .. ", truncated " .. tostring(isT) .. "]")
		local r = H.rect(fs)
		ok(r and cr and r.l >= cr.l - 0.5 and r.l + r.w <= cr.l + cr.w + 0.5, what .. ": inside the card's sides: " .. E.text(fs))
		ok(r and cr and r.b >= cr.b - 0.5, what .. ": above the card's bottom: " .. E.text(fs))
	end
	return #list
end

local function has(card, text)
	for _, fs in ipairs(strings(card, {})) do if E.text(fs) == text then return true end end
	return false
end

local function screens(loc)
	if not T.HAVE_UI then return end
	local restore = sweepText(loc)
	local okRun, err = pcall(function()
		local w = T.newWorld()
		if loc then w:setLocale(loc) end
		local m = E.mage(w, MAGE)
		local b = T.rider(w, BUYER, opts(loc))
		T.settle(w)
		m:setBag(5350, 200)
		m:setBag(5349, 200)
		local Em, Eb = m.W.Eats, b.W.Eats
		if not (type(Em) == "table" and type(Em.SignUp) == "function") then ok(false, "Eats is there") return end
		Em.SignUp()
		Em.SetDelivering(true)
		w:advance(3)
		local L = b.W.L
		local card = E.card(b, WIDTH)
		w:advance(0.5)
		local tag = tostring(loc)
		checkAll(card, tag .. " card")
		-- (2.8.0, the V4 design) the card's line is "A Mage can bring you food and water." beside the gnome
		ok(card and has(card, L["A Mage can bring you food and water."]), tag .. ": the card's line")
		if loc then ok(card and not has(card, "A Mage can bring you food and water."), tag .. ": translated") end
		if not (card and type(card.open) == "function") then ok(false, "card.open is there") return end
		card.open(true)
		w:advance(0.5)
		checkAll(card, tag .. " list")
		ok(card.shop and card.shop.rows and card.shop.rows[1] and H.visible(card.shop.rows[1]), tag .. ": the Mage's row")
		b:clickOn(card.shop.rows[1])
		w:advance(0.5)
		checkAll(card, tag .. " sheet")
		ok(has(card, L["Your Mage comes to you. Your spot is shared with them until the order ends."]), tag .. ": the promise line")
		for _ = 1, 8 do b:clickOn(card.shop.addWater) end
		eq(card.shop.total and card.shop.total(), 6, tag .. ": 6 stacks at most")
		ok(has(card, L["Up to 6 stacks (one trade)"]), tag .. ": the 6-stack cap is shown once + stops (2.8.0: only then)")
		checkAll(card, tag .. " sheet full")
		b:clickOn(card.shop.order)
		w:advance(1)
		checkAll(card, tag .. " status")
		ok(Eb.MyOrder() and has(card, Eb.StatusText(Eb.MyOrder())), tag .. ": the status line")
		ok(card.shop.cancel and H.visible(card.shop.cancel), tag .. ": Cancel shows")
		b:clickOn(card.shop.cancel)
		w:advance(1)
		eq((Eb.MyOrder() or {}).state, "cancelled", tag .. ": cancelled by the click")
		checkAll(card, tag .. " cancelled")
		T.clean(w)
	end)
	restore()
	if not okRun then error(err, 0) end
end

test("eats shop layout: the card, list, sheet and status in English wrap inside the card", function() screens(nil) end)
for _, loc in ipairs(NINE) do
	test("eats shop layout: the card, list, sheet and status in " .. loc .. " are translated and never cut", function() screens(loc) end)
end

test("eats shop layout: every button refuses in combat ('After combat')", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, opts(nil))
	T.settle(w)
	m:setBag(5350, 40)
	local Em, Eb = m.W.Eats, b.W.Eats
	if not (type(Em) == "table" and type(Em.SignUp) == "function") then ok(false, "Eats is there") T.clean(w) return end
	Em.SignUp()
	Em.SetDelivering(true)
	w:advance(3)
	local card = E.card(b, WIDTH)
	if not (card and type(card.open) == "function") then ok(false, "card.open is there") T.clean(w) return end
	card.open(true)
	w:advance(0.5)
	b:clickOn(card.shop.rows[1])
	b:clickOn(card.shop.addWater)
	w:enterCombat(b)
	b:clickOn(card.shop.order)
	w:advance(1)
	eq(Eb.MyOrder(), nil, "no order in combat")
	ok(has(card, b.W.L["After combat"]), "After combat")
	w:leaveCombat(b)
	w:advance(1)
	b:clickOn(card.shop.order)
	w:advance(1)
	ok(Eb.MyOrder() ~= nil, "after combat the order goes")
	T.clean(w)
end)

test("eats shop picker: levels 10, 37, 60 with 2.6.1 Mage, Stronger/Weaker, stepper and PlaceOrder ids", function()
	if not T.HAVE_UI then return end
	local cases = {
		{ lv = 10, bestW = 2288, bestWMin = 5, weakerW = 5350, bestF = 1113, bestFMin = 5 },
		{ lv = 37, bestW = 8077, bestWMin = 35, weakerW = 3772, bestF = 8075, bestFMin = 35 },
		{ lv = 60, bestW = 8079, bestWMin = 55, weakerW = 8078, bestF = 22895, bestFMin = 55 },
	}
	for _, tc in ipairs(cases) do
		local w = T.newWorld()
		local m = E.mage(w, MAGE, { level = 60, spells = { 10140, 28612 } })
		local b = T.rider(w, BUYER, { class = "PRIEST", prepare = function(env) env.UnitLevel = function() return tc.lv end end })
		T.settle(w)
		-- D3: Mage has empty bags (Made to order) for food, and ready stack for bestW
		m:setBag(tc.bestW, 20)
		m.W.Eats.SignUp()
		m.W.Eats.SetDelivering(true)
		w:advance(3)
		local card = E.card(b, WIDTH)
		card.open(true)
		w:advance(0.5)
		ok(card.shop.rows[1] and H.visible(card.shop.rows[1]), "L" .. tc.lv .. ": Mage listed")
		b:clickOn(card.shop.rows[1])
		w:advance(0.5)
		local words = table.concat(E.words(card), "\n")
		ok(words:find("level " .. tc.bestWMin .. "+", 1, true) ~= nil, "L" .. tc.lv .. ": best water level shown")
		ok(words:find("Best for your level", 1, true) ~= nil, "L" .. tc.lv .. ": Best for your level shown")
		ok(words:find("Ready now", 1, true) ~= nil, "L" .. tc.lv .. ": Ready now shown for stocked rank")
		ok(words:find("Made to order", 1, true) ~= nil, "L" .. tc.lv .. ": Made to order shown for unstocked food")
		-- step weaker once on water ((2.8.0, the V4 design) Stronger / Weaker wait behind More)
		b:clickOn(card.shop.more)
		w:advance(0.2)
		ok(card.shop.waterWeaker and H.visible(card.shop.waterWeaker), "L" .. tc.lv .. ": Weaker button visible")
		b:clickOn(card.shop.waterWeaker) -- (3.0.0: one stack of water is chosen from the start)
		b:clickOn(card.shop.addFood)
		b:clickOn(card.shop.order)
		w:advance(1)
		local o = b.W.Eats.MyOrder()
		ok(o ~= nil, "L" .. tc.lv .. ": order placed")
		if o then
			eq(o.rows[1] and o.rows[1].item, tc.weakerW, "L" .. tc.lv .. ": PlaceOrder received weaker water id")
			eq(o.rows[1] and o.rows[1].stacks, 1, "L" .. tc.lv .. ": 1 stack water")
			eq(o.rows[2] and o.rows[2].item, tc.bestF, "L" .. tc.lv .. ": PlaceOrder received best food id")
			eq(o.rows[2] and o.rows[2].stacks, 1, "L" .. tc.lv .. ": 1 stack food")
		end
		T.clean(w)
	end
end)

test("eats shop picker: lower Mage shows 'This Mage's best'; 2.6.0 Mage shows note; never above buyer level", function()
	if not T.HAVE_UI then return end
	-- Lower Mage (level 32 -> maxWater 4 = Spring Water 25+) for a level 60 buyer
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { level = 32, spells = { 6127, 6129 } })
	local b = T.rider(w, BUYER, { class = "WARRIOR", prepare = function(env) env.UnitLevel = function() return 60 end end })
	T.settle(w)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	-- D3: empty-bag 2.6.1 Mage is counted on card and listed
	local card = E.card(b, WIDTH)
	ok(card and H.visible(card), "empty-bag 2.6.1 Mage shows the card (D3)")
	card.open(true)
	w:advance(0.5)
	b:clickOn(card.shop.rows[1])
	w:advance(0.5)
	local words = table.concat(E.words(card), "\n")
	ok(words:find("level 25+", 1, true) ~= nil, "lower Mage offers level 25+ (rank 4)")
	ok(words:find("This Mage's best", 1, true) ~= nil, "lower Mage subline says This Mage's best")
	-- Clicking Stronger at Mage's max does not go above rank 4 ((2.8.0) Stronger waits behind More)
	b:clickOn(card.shop.more)
	w:advance(0.2)
	if card.shop.waterStronger then b:clickOn(card.shop.waterStronger) end
	b:clickOn(card.shop.addWater)
	b:clickOn(card.shop.order)
	w:advance(1)
	local o = b.W.Eats.MyOrder()
	eq(o and o.rows[1] and o.rows[1].item, 3772, "lower Mage caps at rank 4 (3772)")
	T.clean(w)

	-- 2.6.0 Mage (no maxWater/maxFood in beacon) for a level 37 buyer
	local w2 = T.newWorld()
	local b2 = T.rider(w2, BUYER, { class = "WARRIOR", prepare = function(env) env.UnitLevel = function() return 37 end end })
	T.settle(w2)
	-- inject a 2.6.0 beacon (8 fields only)
	local mapID = b2.env.C_Map.GetBestMapForUnit("player")
	b2:fire("CHAT_MSG_ADDON", b2.W.PREFIX, "E~1~e1~1~H~40~20~5000~" .. tostring(mapID) .. "~0", "CHANNEL", MAGE)
	w2:advance(1)
	local card2 = E.card(b2, WIDTH)
	card2.open(true)
	w2:advance(0.5)
	b2:clickOn(card2.shop.rows[1])
	w2:advance(0.5)
	local words2 = table.concat(E.words(card2), "\n")
	ok(words2:find("level 35+", 1, true) ~= nil, "2.6.0 Mage picks level 35+ for L37 buyer")
	ok(words2:find("This Mage hasn't said what they can make.", 1, true) ~= nil, "2.6.0 Mage note shown")
	-- Clicking Stronger never offers a rank above buyer's level (45+ or 55+) ((2.8.0) Stronger waits behind More)
	b2:clickOn(card2.shop.more)
	w2:advance(0.2)
	if card2.shop.waterStronger and H.visible(card2.shop.waterStronger) then b2:clickOn(card2.shop.waterStronger) end
	local wordsAfter = table.concat(E.words(card2), "\n")
	ok(wordsAfter:find("level 45+", 1, true) == nil and wordsAfter:find("level 55+", 1, true) == nil, "never offers rank above buyer level")
	T.clean(w2)
end)

test("eats shop picker: unknown buyer level shows no picker and sends w/f", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { level = 60 })
	local b = T.rider(w, BUYER, { class = "WARRIOR", prepare = function(env) env.UnitLevel = function() return nil end end })
	T.settle(w)
	m:setBag(8079, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	local card = E.card(b, WIDTH)
	card.open(true)
	w:advance(0.5)
	b:clickOn(card.shop.rows[1])
	w:advance(0.5)
	local words = table.concat(E.words(card), "\n")
	ok(words:find("level ", 1, true) == nil, "no rank picker when buyer level is unknown")
	b:clickOn(card.shop.addWater)
	b:clickOn(card.shop.order)
	w:advance(1)
	local o = b.W.Eats.MyOrder()
	eq(o and o.rows[1] and o.rows[1].item, "w", "unknown level sends 'w'")
	T.clean(w)
end)

test("eats shop picker: Mage list order (same zone first, then best, then lower fee)", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR", level = 60 })
	T.settle(w)
	local here = b.env.C_Map.GetBestMapForUnit("player")
	local other = here == 1453 and 1454 or 1453
	-- LowMage: same zone, cheap, but max 4/4 (cannot make L60 best)
	b:fire("CHAT_MSG_ADDON", b.W.PREFIX, "E~1~e1~1~H~40~40~1000~" .. tostring(here) .. "~0~44~8~8", "CHANNEL", "Lowmage")
	w:advance(1)
	-- FarBest: other zone, cheap, max 7/7
	b:fire("CHAT_MSG_ADDON", b.W.PREFIX, "E~1~e1~1~H~40~40~1000~" .. tostring(other) .. "~0~77~64~64", "CHANNEL", "Farbest")
	w:advance(1)
	-- NearExpensive: same zone, 90s, max 7/7
	b:fire("CHAT_MSG_ADDON", b.W.PREFIX, "E~1~e1~1~H~40~40~9000~" .. tostring(here) .. "~0~77~64~64", "CHANNEL", "Nearexp")
	w:advance(1)
	-- NearCheap: same zone, 20s, max 7/7
	b:fire("CHAT_MSG_ADDON", b.W.PREFIX, "E~1~e1~1~H~40~40~2000~" .. tostring(here) .. "~0~77~64~64", "CHANNEL", "Nearcheap")
	w:advance(1)
	local card = E.card(b, WIDTH)
	card.open(true)
	w:advance(0.5)
	-- (3.0.0: the zone counts before the strength: the Mage has to walk to the buyer)
	eq(card.shop.shownMages[1] and card.shop.shownMages[1].name, "Nearcheap", "1st: same zone + best + cheaper")
	eq(card.shop.shownMages[2] and card.shop.shownMages[2].name, "Nearexp", "2nd: same zone + best + pricier")
	eq(card.shop.shownMages[3] and card.shop.shownMages[3].name, "Lowmage", "3rd: same zone, cannot make buyer's best")
	eq(card.shop.shownMages[4] and card.shop.shownMages[4].name, "Farbest", "4th: other zone")
	T.clean(w)
end)
