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
		ok(card and has(card, L["Thirsty? A Mage can bring it."]), tag .. ": the card's title")
		if loc then ok(card and not has(card, "Thirsty? A Mage can bring it."), tag .. ": translated") end
		if not (card and type(card.open) == "function") then ok(false, "card.open is there") return end
		card.open(true)
		w:advance(0.5)
		checkAll(card, tag .. " list")
		ok(card.shop and card.shop.rows and card.shop.rows[1] and H.visible(card.shop.rows[1]), tag .. ": the Mage's row")
		b:clickOn(card.shop.rows[1])
		w:advance(0.5)
		checkAll(card, tag .. " sheet")
		ok(has(card, L["Your Mage comes to you. Your spot is shared with them until the order ends."]), tag .. ": the promise line")
		ok(has(card, L["Up to 6 stacks (one trade)"]), tag .. ": the 6-stack cap is shown")
		for _ = 1, 8 do b:clickOn(card.shop.addWater) end
		eq(card.shop.total and card.shop.total(), 6, tag .. ": 6 stacks at most")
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
