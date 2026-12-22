-- The offer card (UI.Bird): the flight, boat and zeppelin offers have no "Don't show again" link. A player who pressed it
-- lost every offer for good, so the card now has the Book pill alone and the x, and the offers are switched off in Settings,
-- Riding, only. The big round Wuber button (the driver's WuberDriveButton, and its console) never lies over the card, wherever
-- the player has dragged it. Loaded by tests/run.lua with its helper table T; lua tests/run.lua "offer card"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local NINE = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
local NODES = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 580, x = 0.47, y = 0.44 } }
local X_TIP = "Closes this card. You can turn these off in Settings, Riding."

local function overlaps(a, b)
	return not (a.l + a.w <= b.l + 0.5 or b.l + b.w <= a.l + 0.5 or a.b + a.h <= b.b + 0.5 or b.b + b.h <= a.b + 0.5)
end

-- a rider with one open driver and a flight worth skipping; loc: a language pack (nil = English)
local function setup(loc, scale)
	local w = T.newWorld()
	local opts = { screenW = 1365, screenH = 768 }
	if loc then
		w:setLocale(loc)
		opts.locale = loc
		opts.saved = { Wuber = { languageTest = true } }
		opts.prepare = function(env) env.GetLocale = function() return loc end end
	end
	local r = loc and w:addClient(T.TESTCHAR, opts) or T.rider(w, T.TESTCHAR, opts)
	if loc then T.settle(w) end
	w:advance(15)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Tarren Mill", price = 5000, state = "open", team = 3,
		service = "Mia", heard = r.env.GetTime() }
	W.FlightCost = function() return 2300, 1 end -- stub: a known flight price, so the summon beats flying
	W.FlightTime = function() return 540, "est" end -- stub: a known flight time (9 min), so the summon beats flying
	if scale then r.env.UIParent:SetScale(scale) end
	return w, r, W, W.Mod("UI.Bird")
end

-- the big button, as the driver's console builds it (264 x 60), or the one the client already has
local function bigButton(r, name)
	-- (a new frame under the same name: the one the client built is the real secure button, which its own watch keeps placing)
	local f = r.env.CreateFrame("Frame", name or "WuberDriveButton", r.env.UIParent)
	f:SetSize(264, 60)
	f:Show()
	return f
end
local function putAt(f, l, b)
	f:ClearAllPoints()
	f:SetPoint("BOTTOMLEFT", f:GetParent(), "BOTTOMLEFT", l, b)
end

local function countText(root, text)
	local n = 0
	local function walk(f, depth)
		if depth > 8 or not f then return end
		for _, rg in ipairs({ f:GetRegions() }) do
			if rg.GetText and tostring(rg:GetText() or ""):find(text, 1, true) then n = n + 1 end
		end
		for _, ch in ipairs({ f:GetChildren() }) do walk(ch, depth + 1) end
	end
	walk(root, 0)
	return n
end

local function inside(a, b) return a.l >= b.l - 0.5 and a.b >= b.b - 0.5 and a.l + a.w <= b.l + b.w + 0.5 and a.b + a.h <= b.b + b.h + 0.5 end

test("offer card: the flight card has no Don't show again link; the x closes this card only and the offers stay on", function()
	local w, r, W, Mod = setup()
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	local c = Mod.Card()
	ok(c and H.visible(c), "the card shows")
	eq(c.never, nil, "no link on the card")
	eq(countText(c, "Don't show again"), 0, "no such words anywhere on the card")
	ok(H.visible(c.open) and H.visible(c.x), "the pill and the x are there")
	r:clickOn(c.x)
	w:advance(0.5)
	ok(not H.visible(c), "the x closes this card")
	ok(W.db.birdTip ~= false, "and the offers stay on")
	w:closeTaxiMap(r)
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	ok(H.visible(c), "the next flight map shows the offer again")
	T.clean(w)
end)

test("offer card: the x's tooltip says where to switch the offers off", function()
	local w, r, W, Mod = setup()
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	local c = Mod.Card()
	local st = H.state[c.x]
	ok(st and st.scripts and st.scripts.OnEnter, "the x has a tooltip")
	st.scripts.OnEnter(c.x)
	ok(#r:findText(X_TIP, nil, true) > 0, "it names Settings, Riding")
	if st.scripts.OnLeave then st.scripts.OnLeave(c.x) end
	T.clean(w)
end)

test("offer card: a player who switched the offers off keeps them off; Settings, Riding turns them back on", function()
	local w, r, W, Mod = setup()
	W.db.birdTip = false
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "off stays off")
	W.db.birdTip = true
	w:closeTaxiMap(r)
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	ok(Mod.Card() and H.visible(Mod.Card()), "on again")
	T.clean(w)
end)

test("offer card: the Book pill stands alone, inside the card, clear of the words and the x, at every UI scale", function()
	for _, sc in ipairs({ 0.64, 0.8, 1, 1.2, 1.4 }) do
		local w, r, W, Mod = setup(nil, sc)
		w:openTaxiMap(r, NODES)
		w:advance(0.5)
		local c = Mod.Card()
		ok(c and H.visible(c), "shown at scale " .. sc)
		local cr, pr, xr = H.rect(c), H.rect(c.book), H.rect(c.x)
		ok(inside(pr, cr), "the pill is inside the card at " .. sc)
		ok(inside(xr, cr), "the x is inside the card at " .. sc)
		ok(not overlaps(pr, xr), "pill and x apart at " .. sc)
		ok(not overlaps(pr, H.rect(c.text)) and not overlaps(pr, H.rect(c.sub)), "the words end above the pill at " .. sc)
		ok(not overlaps(xr, H.rect(c.text)), "the words end before the x at " .. sc)
		eq(math.floor(select(1, Mod.Layout(c)) + 0.5), 258, "the plain width, nothing reserved for a link")
		eq(select(3, Mod.Layout(c)), nil, "no stacked row any more")
		ok(pr.b - cr.b < 20 and cr.w - pr.w < 40, "Book has the last row to itself")
		T.clean(w)
	end
end)

-- the nine other languages: the card is whole, the Book pill alone
for _, loc in ipairs(NINE) do
	test("offer card: in " .. loc .. " the Book pill stands alone and the card is whole (no link, no second row)", function()
		local w, r, W, Mod = setup(loc)
		eq(W.Locale.Code(), loc, "the language Wuber shows")
		w:openTaxiMap(r, NODES)
		w:advance(0.5)
		local c = Mod.Card()
		ok(c and H.visible(c), "the card shows")
		eq(c.never, nil, "no link")
		local cr, pr, xr = H.rect(c), H.rect(c.book), H.rect(c.x)
		ok(inside(pr, cr) and inside(xr, cr), "pill and x inside the card")
		ok(not overlaps(pr, H.rect(c.text)) and not overlaps(pr, H.rect(c.sub)), "the words end above the pill")
		ok(cr.h < 143 + 20, "no second row: the card is " .. cr.h .. " high") -- (143: its usual height in English)
		ok(pr.b - cr.b < 20 and cr.w - pr.w < 40, "no second row: Book is the last thing on the card, and as wide as it")
		local st = H.state[c.x]
		st.scripts.OnEnter(c.x)
		local tip = W.L[X_TIP]
		ok(tip and tip ~= X_TIP, "the x's tooltip is translated")
		ok(#r:findText(tip, nil, true) > 0, "and shown")
		T.clean(w)
	end)
end

-- the new words, by hand, above the marker in all nine files; the words nothing uses any more are gone
test("offer card: the x's sentence is in all nine languages above the marker; the link's words are gone", function()
	local function read(p)
		local f = assert(io.open(H.root .. "/" .. p, "rb"))
		local s = f:read("*a")
		f:close()
		return s
	end
	local gone = { "No more flight master tips. Turn them back on in Settings > Riding > Flight offers.",
		"No more of these tips. Turn them back on in Settings > Riding > Flight offers.", "Hide this tip." }
	for _, loc in ipairs(NINE) do
		local s = read("Wuber/Locales/" .. loc .. ".lua")
		local at = s:find('L["' .. X_TIP .. '"] = "', 1, true)
		ok(at, loc .. " has the sentence")
		local marker = s:find("-- No longer in the code", 1, true)
		ok(at and marker and at < marker, loc .. ": above the marker")
		local line = s:match('L%["' .. X_TIP:gsub("%p", "%%%0") .. '"%] = "([^\n]*)"')
		ok(line and line ~= "" and line ~= X_TIP, loc .. ": translated")
		for _, g in ipairs(gone) do ok(not s:find('L["' .. g .. '"]', 1, true), loc .. ": no line for '" .. g .. "'") end
	end
	local bird = read("Wuber/UI/Bird.lua")
	ok(not bird:find("birdTip = false", 1, true), "Bird.lua no longer switches the offers off")
	ok(not bird:find("LABEL_MIN", 1, true), "and keeps no width for the link")
end)

-- the big round button never covers the card
local function noBigButtonOver(c, btns, what)
	local cr = H.rect(c)
	for _, b in ipairs(btns) do
		ok(not overlaps(cr, H.rect(b)), what .. ": the big button is off the card")
	end
	ok(cr.l >= -0.5 and cr.b >= -0.5 and cr.l + cr.w <= 1365.5 and cr.b + cr.h <= 768.5, what .. ": on screen")
end

test("offer card: the big button dragged over the card from each side: the card moves clear of it", function()
	local w, r, W, Mod = setup()
	local btn = bigButton(r)
	putAt(btn, 0, 0)
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	local c = Mod.Card()
	ok(c and H.visible(c), "the card shows")
	local mr = H.rect(r.env.TaxiFrame)
	for _, side in ipairs({ "right", "left", "above", "below", "over" }) do
		local cr = H.rect(c)
		local l, b
		if side == "right" then l, b = cr.l + cr.w - 7, cr.b + cr.h / 2 - 30
		elseif side == "left" then l, b = cr.l - 264 + 7, cr.b + cr.h / 2 - 30
		elseif side == "above" then l, b = cr.l + cr.w / 2 - 132, cr.b + cr.h - 7
		elseif side == "below" then l, b = cr.l + cr.w / 2 - 132, cr.b - 60 + 7
		else l, b = cr.l + cr.w / 2 - 132, cr.b + cr.h / 2 - 30 end
		putAt(btn, math.max(0, math.min(l, 1365 - 264)), math.max(0, math.min(b, 768 - 60)))
		ok(overlaps(H.rect(btn), H.rect(c)) or side ~= "over", side .. ": the button is on the card")
		w:advance(1.5)
		ok(H.visible(c), side .. ": the card is still up")
		noBigButtonOver(c, { btn }, "dragged " .. side)
		ok(not overlaps(H.rect(c), mr), side .. ": and still not over the map")
		putAt(btn, 0, 0)
		w:advance(1.5)
	end
	T.clean(w)
end)

test("offer card: wherever the big button and its console sit when the flight map opens, the card is clear of them", function()
	local w, r, W, Mod = setup()
	local btn = bigButton(r)
	local mini = bigButton(r, "WuberDriveMini")
	mini:SetSize(300, 102)
	local tried = 0
	for _, gx in ipairs({ 0, 200, 450, 700, 950, 1101 }) do
		for _, gy in ipairs({ 0, 120, 260, 400, 520, 708 }) do
			putAt(btn, gx, gy)
			putAt(mini, math.min(gx + 40, 1065), math.min(gy + 70, 666))
			w:openTaxiMap(r, NODES)
			w:advance(0.5)
			local c = Mod.Card()
			ok(c and H.visible(c), "the card shows with the button at " .. gx .. "," .. gy)
			if c and H.visible(c) then
				noBigButtonOver(c, { btn, mini }, "button at " .. gx .. "," .. gy)
				tried = tried + 1
			end
			w:closeTaxiMap(r)
			w:advance(0.3)
		end
	end
	eq(tried, 36, "every place tried")
	T.clean(w)
end)

test("offer card: the x is never under the big button (the maintainer's game: 22 x 7 of its 22 x 22 were covered)", function()
	local w, r, W, Mod = setup()
	local btn = bigButton(r)
	putAt(btn, 0, 0)
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	local c = Mod.Card()
	local xr = H.rect(c.x)
	-- the button's corner on the x, as in the game: 7 px of the x's height under it
	putAt(btn, xr.l - 100, xr.b + xr.h - 7)
	w:advance(1.5)
	local xr2 = H.rect(c.x)
	ok(not overlaps(xr2, H.rect(btn)), "no part of the x is under the big button")
	ok(not overlaps(H.rect(c.book), H.rect(btn)), "nor the pill")
	T.clean(w)
end)

-- the boat and zeppelin card, at the dock
local function dockSetup()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Undercity", price = 10000, state = "open", team = 3,
		service = "Mia", heard = r.env.GetTime() }
	r.player.mapID, r.player.x, r.player.y, r.player.subzone, r.player.zone = 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar"
	return w, r, W, W.Mod("UI.Bird")
end

test("offer card: the zeppelin card has no Don't show again link, its x closes it, the offers stay on", function()
	local w, r, W, Mod = dockSetup()
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	local c = Mod.Card()
	ok(c and H.visible(c), "the zeppelin card shows")
	eq(c.never, nil, "no link")
	eq(countText(c, "Don't show again"), 0, "no such words on it")
	r:clickOn(c.x)
	w:advance(0.5)
	ok(not H.visible(c), "the x closes it")
	ok(W.db.birdTip ~= false, "the offers stay on")
	T.clean(w)
end)

test("offer card: the big button over the zeppelin card moves the card clear of it", function()
	local w, r, W, Mod = dockSetup()
	local btn = bigButton(r)
	local c
	-- before it shows: the button right where the card goes (top middle)
	putAt(btn, 1365 / 2 - 132, 768 - 140 - 60)
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	c = Mod.Card()
	ok(c and H.visible(c), "the card shows")
	noBigButtonOver(c, { btn }, "button where the card goes")
	-- dragged over it while it is up, from each side
	for _, side in ipairs({ "right", "left", "above", "below" }) do
		local cr = H.rect(c)
		local l, b
		if side == "right" then l, b = cr.l + cr.w - 7, cr.b
		elseif side == "left" then l, b = cr.l - 264 + 7, cr.b
		elseif side == "above" then l, b = cr.l, cr.b + cr.h - 7
		else l, b = cr.l, cr.b - 60 + 7 end
		putAt(btn, math.max(0, math.min(l, 1365 - 264)), math.max(0, math.min(b, 768 - 60)))
		w:advance(1.5)
		ok(H.visible(c), side .. ": still up")
		noBigButtonOver(c, { btn }, "dragged " .. side)
	end
	T.clean(w)
end)
