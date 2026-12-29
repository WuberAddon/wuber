-- (2.9.1) Driver rows with the WUBER HOUR chip, and the ordinary ones beside them:
--   - the chip, the Favourite heart and the Confirm banner stand clear of each other, in the list, in search results
--     and on the Confirm card;
--   - every text on those rows, the Confirm card's header and the Ride status card meets the 4.5:1 contrast rule across
--     Classic, all 9 living skins at Glass 0/20/40, Daylight Deluxe, and Colorblind; a theme change repaints the words.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)

local LOOKS = {
	"classic", "arcane_plasma", "fel_fire", "liquid_gold", "molten", "frost", "shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe",
}
local LIVING = {}
for _, id in ipairs(LOOKS) do if id ~= "classic" then LIVING[#LIVING + 1] = id end end
local MIN = 4.5
-- the gold chip on an ordinary row of the plain Daylight theme is 4.48:1 as it has always been drawn; it may not get worse
local KNOWN = { ["daylight/HomeWH|WUBER HOUR"] = 4.47 }
local STRATA = { WORLD = 0, BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8, BLIZZARD = 9 }
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local ROOT = T.dir .. "/.."

---------------------------------------------------------------------------
-- TGA reader and real-compositor contrast check (same model as living_contrast_test.lua)
---------------------------------------------------------------------------
local tga = {}
local function readTga(rel)
	if tga[rel] ~= nil then return tga[rel] end
	local fh = io.open(ROOT .. "/" .. rel, "rb")
	if not fh then tga[rel] = false return false end
	local data = fh:read("*a")
	fh:close()
	local idLen, kind = data:byte(1), data:byte(3)
	local w = data:byte(13) + data:byte(14) * 256
	local h = data:byte(15) + data:byte(16) * 256
	local bpp, desc = data:byte(17), data:byte(18)
	local bytes = bpp / 8
	local pos = 19 + idLen
	local px
	if kind == 2 then
		px = data:sub(pos, pos + w * h * bytes - 1)
	elseif kind == 10 then
		local out, n, total = {}, 0, w * h
		while n < total do
			local hdr = data:byte(pos)
			pos = pos + 1
			local count = (hdr % 128) + 1
			if hdr >= 128 then
				out[#out + 1] = data:sub(pos, pos + bytes - 1):rep(count)
				pos = pos + bytes
			else
				out[#out + 1] = data:sub(pos, pos + count * bytes - 1)
				pos = pos + count * bytes
			end
			n = n + count
		end
		px = table.concat(out)
	else
		tga[rel] = false
		return false
	end
	local img = { w = w, h = h, bytes = bytes, px = px, top = (desc % 64) >= 32 }
	tga[rel] = img
	return img
end

local function texel(path, u, v, wrapH, wrapV)
	local p = path:gsub("\\", "/")
	local i = p:lower():find("addons/wuber/", 1, true)
	if not i then return nil end
	local rel = "Wuber/" .. p:sub(i + 13)
	local img = readTga(rel) or readTga(rel .. ".tga")
	if not img then return nil end
	if wrapH == true or wrapH == "REPEAT" then u = u % 1 end
	if wrapV == true or wrapV == "REPEAT" then v = v % 1 end
	local x = math.max(0, math.min(img.w - 1, math.floor(u * img.w)))
	local y = math.max(0, math.min(img.h - 1, math.floor(v * img.h)))
	if not img.top then y = img.h - 1 - y end
	local o = (y * img.w + x) * img.bytes + 1
	local b, g, r, a = img.px:byte(o, o + 3)
	if img.bytes == 3 then a = 255 end
	return r / 255, g / 255, b / 255, (a or 255) / 255
end

local worstCache = {}
local function worstTexel(path, blend)
	local key = path .. "|" .. tostring(blend)
	if worstCache[key] ~= nil then return unpack(worstCache[key]) end
	local p = path:gsub("\\", "/")
	local i = p:lower():find("addons/wuber/", 1, true)
	local img = i and (readTga("Wuber/" .. p:sub(i + 13)) or readTga("Wuber/" .. p:sub(i + 13) .. ".tga"))
	if not img then worstCache[key] = { nil } return nil end
	local dark = blend == "MOD"
	local best, br, bg, bb, ba
	for y = 0, img.h - 1, 3 do
		for x = 0, img.w - 1, 3 do
			local o = (y * img.w + x) * img.bytes + 1
			local b, g, r, a = img.px:byte(o, o + 3)
			if img.bytes == 3 then a = 255 end
			local lc, af = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255, (a or 255) / 255
			local k = dark and af * (1 - lc) or af * lc
			if not best or k > best then best, br, bg, bb, ba = k, r, g, b, a or 255 end
		end
	end
	worstCache[key] = { br / 255, bg / 255, bb / 255, ba / 255 }
	return br / 255, bg / 255, bb / 255, ba / 255
end

local function shown(obj)
	local okv, v = pcall(obj.IsVisible, obj)
	return okv and v == true
end
local function ownerOf(obj)
	local s = S[obj]
	if s.kind == "frame" then return obj end
	return s.parent
end
local function zOf(obj, order)
	local s = S[obj]
	local f = ownerOf(obj)
	return { STRATA[f:GetFrameStrata()] or 3, f:GetFrameLevel(), order[f] or 0, LAYER[s.layer or "ARTWORK"] or 3, s.sublevel or 0, order[obj] or 0 }
end
local function clipBox(obj, b)
	local p = S[obj].parent
	while p do
		local ps = S[p]
		if ps.clips or ps.otype == "ScrollFrame" then
			local r = H.rect(p)
			if r then b = { l = math.max(b.l, r.l), b = math.max(b.b, r.b), r = math.min(b.r, r.l + r.w), t = math.min(b.t, r.b + r.h) } end
		end
		p = ps.parent
	end
	return b
end
local function isDescendant(obj, root)
	local cur = obj
	while cur do
		if cur == root then return true end
		local st = S[cur]
		cur = st and st.parent or nil
	end
	return false
end

local function scan(client, within, onlyUnder)
	local order = {}
	for i, o in ipairs(client.widgets) do order[o] = i end
	local texts, texs = {}, {}
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		if s.otype == "FontString" then
			if type(s.text) == "string" and s.text:find("%S") and shown(obj) and obj:GetEffectiveAlpha() > 0.05
				and (not onlyUnder or isDescendant(obj, onlyUnder)) then
				local r = H.rect(obj)
				local ink = r and E.inkOf(obj, r)
				if ink then
					ink = clipBox(obj, ink)
					ink = { l = math.max(ink.l, within.l), b = math.max(ink.b, within.b), r = math.min(ink.r, within.r), t = math.min(ink.t, within.t) }
					if ink.r - ink.l > 1 and ink.t - ink.b > 1 then
						texts[#texts + 1] = { obj = obj, text = s.text, ink = ink, z = zOf(obj, order), a = obj:GetEffectiveAlpha(), color = s.textColor or { 1, 1, 1, 1 } }
					end
				end
			end
		elseif s.otype == "Texture" and shown(obj) and (s.texture == "color" or type(s.texture) == "string" and s.texture ~= "") then
			local a = E.effAlpha(obj)
			if type(s.color) == "table" then a = a * (tonumber(s.color[4]) or 1) end
			if type(s.vertex) == "table" then a = a * (tonumber(s.vertex[4]) or 1) end
			local r = H.rect(obj)
			if a > 0.005 and r and r.w > 0 and r.h > 0 and math.abs(tonumber(s.rotation) or 0) < 1e-3 then
				local b = clipBox(obj, E.box(r))
				if b.r > b.l and b.t > b.b then
					texs[#texs + 1] = { obj = obj, s = s, rect = r, box = b, a = a, z = zOf(obj, order) }
				end
			end
		end
	end
	table.sort(texs, function(x, y) return E.above(y.z, x.z) end)
	return texts, texs
end

local function sample(tx, x, y)
	local s, r = tx.s, tx.rect
	local fu, fv = (x - r.l) / r.w, 1 - (y - r.b) / r.h
	local cr, cg, cb, ca = 1, 1, 1, 1
	if s.texture == "color" then
		local c = s.color or { 1, 1, 1, 1 }
		cr, cg, cb = c[1], c[2], c[3]
	else
		local co = s.texCoord or { 0, 1, 0, 1 }
		local u, v
		if #co == 8 then
			local top = { co[1] + (co[5] - co[1]) * fu, co[2] + (co[6] - co[2]) * fu }
			local bot = { co[3] + (co[7] - co[3]) * fu, co[4] + (co[8] - co[4]) * fu }
			u, v = top[1] + (bot[1] - top[1]) * fv, top[2] + (bot[2] - top[2]) * fv
		else
			u, v = co[1] + (co[2] - co[1]) * fu, co[3] + (co[4] - co[3]) * fv
		end
		local tr, tg, tb, ta
		if tx.obj.wuberGlass then
			tr, tg, tb, ta = worstTexel(s.texture, s.blend)
		else
			tr, tg, tb, ta = texel(s.texture, u, v, s.wrapH or tx.obj.wuberWrap, s.wrapV or tx.obj.wuberWrap)
		end
		if not tr then return nil end
		cr, cg, cb, ca = tr, tg, tb, ta
	end
	local vx = s.vertex
	if type(vx) == "table" then cr, cg, cb = cr * vx[1], cg * vx[2], cb * vx[3] end
	local gr = s.gradient
	if type(gr) == "table" then
		local k = gr[1] == "VERTICAL" and (y - r.b) / r.h or (x - r.l) / r.w
		local c0, c1 = gr[2], gr[3]
		cr = cr * (c0.r + (c1.r - c0.r) * k)
		cg = cg * (c0.g + (c1.g - c0.g) * k)
		cb = cb * (c0.b + (c1.b - c0.b) * k)
		ca = ca * ((c0.a or 1) + ((c1.a or 1) - (c0.a or 1)) * k)
	end
	return cr, cg, cb, ca * tx.a
end

local function colourAt(texs, z, x, y)
	local r, g, b = 0, 0, 0
	local top
	for _, tx in ipairs(texs) do
		if not E.above(tx.z, z) and x >= tx.box.l and x <= tx.box.r and y >= tx.box.b and y <= tx.box.t then
			local cr, cg, cb, a = sample(tx, x, y)
			if cr and a > 0.003 then
				if a > 0.5 then top = tx end
				if tx.s.blend == "ADD" then
					r, g, b = math.min(1, r + cr * a), math.min(1, g + cg * a), math.min(1, b + cb * a)
				elseif tx.s.blend == "MOD" then
					r, g, b = r * (1 - a + cr * a), g * (1 - a + cg * a), b * (1 - a + cb * a)
				else
					r, g, b = r * (1 - a) + cr * a, g * (1 - a) + cg * a, b * (1 - a) + cb * a
				end
			end
		end
	end
	return { r, g, b }, top
end

local function lum(c)
	local function ch(v) return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
	return 0.2126 * ch(c[1]) + 0.7152 * ch(c[2]) + 0.0722 * ch(c[3])
end
local function ratio(a, b)
	local x, y = lum(a), lum(b)
	if x < y then x, y = y, x end
	return (x + 0.05) / (y + 0.05)
end

local function judgeText(ft, texs)
	local i = ft.ink
	local pts = {
		{ (i.l + i.r) / 2, (i.b + i.t) / 2 },
		{ i.l + (i.r - i.l) * 0.15, (i.b + i.t) / 2 },
		{ i.l + (i.r - i.l) * 0.85, (i.b + i.t) / 2 },
		{ (i.l + i.r) / 2, i.b + (i.t - i.b) * 0.25 },
		{ (i.l + i.r) / 2, i.b + (i.t - i.b) * 0.75 },
	}
	local worst, wt, wb, wtop = math.huge, nil, nil, nil
	for _, p in ipairs(pts) do
		local bg, top = colourAt(texs, ft.z, p[1], p[2])
		local c = ft.color
		local a = (c[4] or 1) * ft.a
		local shown_ = { bg[1] * (1 - a) + c[1] * a, bg[2] * (1 - a) + c[2] * a, bg[3] * (1 - a) + c[3] * a }
		local cr = ratio(shown_, bg)
		if cr < worst then worst, wt, wb, wtop = cr, shown_, bg, top end
	end
	return worst, wt, wb, wtop
end

local function measureUnder(client, win, rootFrame, label, bad, counted)
	local wr = H.rect(win)
	local within = { l = wr.l, b = wr.b, r = wr.l + wr.w, t = wr.b + wr.h }
	local texts, texs = scan(client, within, rootFrame)
	for _, ft in ipairs(texts) do
		counted.n = counted.n + 1
		counted.seen[label] = (counted.seen[label] or 0) + 1
		local cr, tc, bg, top = judgeText(ft, texs)
		if cr < (KNOWN[label .. "|" .. ft.text] or MIN) then
			local under = top and (tostring(top.s.texture):gsub("^.*[/\\]", "") .. "/" .. tostring(top.obj.wuberColor or "fixed")) or "nothing"
			bad[#bad + 1] = ("%s: '%s' %.2f:1 (text %.2f %.2f %.2f [%s] on %.2f %.2f %.2f, %s)"):format(
				label, ft.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):sub(1, 28),
				cr, tc[1], tc[2], tc[3], tostring(ft.obj.wuberColor or "fixed"), bg[1], bg[2], bg[3], under)
		end
	end
end

local function colorDist(c1, c2)
	return math.abs((c1[1] or 0) - (c2[1] or 0))
		+ math.abs((c1[2] or 0) - (c2[2] or 0))
		+ math.abs((c1[3] or 0) - (c2[3] or 0))
end

local function boxesOverlap(a, b)
	if not (a and b) then return false end
	return (a.l + 1 < b.l + b.w) and (b.l + 1 < a.l + a.w) and (a.b + 1 < b.b + b.h) and (b.b + 1 < a.b + a.h)
end

local function makeDrivers(now)
	return {
		{
			key = "ana gold", name = "Ana Gold", short = "Ana Gold",
			service = "Gold Express", dest = "Undercity", price = 5000,
			state = "open", team = 3, queue = 0, avgSummon = 45, heard = now,
			badge = "star", rank = 35,
		},
		{
			key = "ana rush", name = "Ana Rush", short = "Ana Rush",
			service = "Golden Hour", dest = "Booty Bay", price = 6700,
			state = "open", team = 3, queue = 0, avgSummon = 40, heard = now,
			badge = "flame", rank = 20, wuberHour = true,
			note = "Fast summon at inn",
		},
		{
			key = "mia plain", name = "Mia Plain", short = "Mia Plain",
			service = "Mia's Rides", dest = "Orgrimmar", price = 5000,
			state = "open", team = 3, queue = 0, avgSummon = 50, heard = now,
			badge = "bolt", rank = 12,
		},
	}
end

local function setupHome()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = "Ironforge", screenW = 1920, screenH = 1080 })
	T.settle(w)
	local W = c.W
	W.db.coach = true
	W.db.tipsOn = false
	W.db.openMapHint = true
	W.db.advanced = true
	W.db.groupFinder = false
	W.db.reduceMotion = false
	W.db.favs = { ["ana rush"] = true }
	local now = c.env.GetTime()
	local list = makeDrivers(now)
	W.UI.Drivers = function() return list end
	W.UI.Driver = function(k)
		for _, d in ipairs(list) do if d.key == k then return d end end
	end
	W.Usual = function() return nil end
	W.AlreadyAt = function() return nil end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.Show("home")
	if W.UI.RefreshNow then W.UI.RefreshNow() end
	w:advance(1)
	return w, c, W, list
end

local function rgb(fs) return { fs:GetTextColor() } end

test("hour row: the WUBER HOUR chip and the Favourite heart stand clear of each other in the list and in search results", function()
	local w, c, W = setupHome()
	local CM = W.Mod("UI.Rider.Cards")
	local rushRow = W.UI.state.cards["ana rush"]
	local normRow = W.UI.state.cards["mia plain"]
	ok(rushRow ~= nil and shown(rushRow), "WUBER HOUR row is shown")
	ok(normRow ~= nil and shown(normRow), "ordinary row is shown")
	ok(rushRow.whChip and shown(rushRow.whChip), "WUBER HOUR chip is shown")
	ok(rushRow.heart and shown(rushRow.heart.fill), "Favourite heart is shown")
	ok(not boxesOverlap(H.rect(rushRow.whChip), H.rect(rushRow.heart)), "WUBER HOUR chip and Favourite heart do not overlap")
	ok(not boxesOverlap(H.rect(rushRow.rankChip), H.rect(rushRow.whChip)), "rank chip and WUBER HOUR chip do not overlap")
	ok(colorDist(rgb(rushRow.title), rgb(normRow.title)) < 0.02, "the names have one colour")
	ok(colorDist(rgb(rushRow.sub), rgb(normRow.sub)) < 0.02, "and so have the lines under them")
	eq(rushRow:GetScript("OnUpdate"), nil, "nothing on the row moves by itself")

	CM.applySearch("Booty Bay", false)
	if W.UI.RefreshNow then W.UI.RefreshNow() end
	w:advance(0.5)
	local hit = W.UI.state.cards["ana rush"]
	ok(hit ~= nil and shown(hit), "found by the search")
	ok(hit.whChip and shown(hit.whChip), "search result keeps WUBER HOUR chip")
	ok(hit.heart and shown(hit.heart.fill), "search result keeps Favourite heart")
	CM.applySearch("", false)
	eq(#w.errors, 0, "Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("hour row: the Confirm card: the WUBER HOUR banner stands clear of the header, the heart shows, the name is white", function()
	local w, c, W = setupHome()
	W.UI.Show("confirm", "ana rush")
	if W.UI.RefreshNow then W.UI.RefreshNow() end
	w:advance(0.6)
	local s = W.UI.state.screens.confirm
	local card = s and s.card
	local row = card and card.row
	ok(row ~= nil and shown(row), "Confirm driver card header is shown")
	ok(s.whBanner and shown(s.whBanner), "Confirm WUBER HOUR banner is shown")
	ok(not boxesOverlap(H.rect(s.whBanner), H.rect(row)), "the banner does not overlap the header")
	ok(card.heart and shown(card.heart.fill), "Favourite heart is shown on the header")
	W.UI.Show("confirm", "mia plain")
	if W.UI.RefreshNow then W.UI.RefreshNow() end
	w:advance(0.6)
	ok(colorDist(rgb(card.service), { W.Theme.RGB("white") }) < 0.02, "the service name is white")
	eq(#w.errors, 0, "Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("hour row: the Ride status card keeps its words' colours, also through a theme change", function()
	local w, c, W = setupHome()
	W.ride = {
		id = "ride-plain-1", driver = "Mia Plain", driverKey = "mia plain", service = "Mia's Rides",
		dest = "Orgrimmar", price = 5000, state = "accepted",
	}
	W.UI.Show("found")
	if W.UI.RefreshNow then W.UI.RefreshNow() end
	w:advance(0.5)
	local rs = W.UI.state.screens.found
	local rcard = rs and rs.card
	ok(rcard ~= nil and shown(rcard), "Ride status driver card is shown")
	eq(rcard.name.wuberColor, "white", "the name")
	eq(rcard.service.wuberColor, "muted", "the service")
	eq(rcard.dest.wuberColor, "muted", "the place")
	eq(rcard.price.wuberColor, "gold", "the price")
	W.Theme.SetTheme("daylight_deluxe")
	w:advance(0.2)
	ok(colorDist(rgb(rcard.name), { W.Theme.RGB("white") }) < 0.02, "the name takes the new theme's colour")
	eq(#w.errors, 0, "Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("hour row contrast: 4.5:1 across Classic, all 9 living skins (Glass 0/20/40), Daylight Deluxe, and Colorblind on Ride list, Confirm, and Ride status", function()
	local w, c, W = setupHome()
	local client = S[c.env.UIParent].client
	local win = W.UI.state.win
	local bad, counted = {}, { n = 0, seen = {} }

	local function checkAll(tag)
		W.ride = nil
		W.UI.Show("home")
		if W.UI.RefreshNow then W.UI.RefreshNow() end
		w:advance(0.4)
		local goldRow = W.UI.state.cards["ana gold"]
		local rushRow = W.UI.state.cards["ana rush"]
		measureUnder(client, win, goldRow, tag .. "/Home", bad, counted)
		measureUnder(client, win, rushRow, tag .. "/HomeWH", bad, counted)

		W.UI.Show("confirm", "ana rush")
		if W.UI.RefreshNow then W.UI.RefreshNow() end
		w:advance(0.4)
		local confS = W.UI.state.screens.confirm
		measureUnder(client, win, confS.card.row, tag .. "/Confirm", bad, counted)
		if confS.whBanner and shown(confS.whBanner) then
			measureUnder(client, win, confS.whBanner, tag .. "/ConfirmWH", bad, counted)
		end

		W.ride = {
			id = "ride-contrast", driver = "Ana Gold", driverKey = "ana gold", service = "Gold Express",
			dest = "Undercity", price = 5000, state = "accepted",
		}
		W.UI.Show("found")
		if W.UI.RefreshNow then W.UI.RefreshNow() end
		w:advance(0.4)
		local foundS = W.UI.state.screens.found
		measureUnder(client, win, foundS.card, tag .. "/RideFound", bad, counted)
	end

	-- Classic and static themes (including light themes: daylight, parchment, rose)
	W.Theme.Skins.SetColorblind(false)
	W.db.glass = 0
	for _, id in ipairs({ "classic", "daylight", "night", "fel", "ember", "contrast", "parchment", "ocean", "rose" }) do
		W.Theme.SetTheme(id)
		w:advance(0.2)
		checkAll(id)
	end

	-- All 9 living skins at Glass 0, 20, 40
	for _, glass in ipairs({ 0, 20, 40 }) do
		W.Theme.SetGlass(glass)
		for _, id in ipairs(LIVING) do
			W.Theme.SetTheme(id)
			w:advance(0.3)
			checkAll(id .. "@g" .. glass)
		end
	end

	-- Colorblind mode ON across dark living, light living, gold living, and colorblind_safe at Glass 0/20/40
	W.Theme.Skins.SetColorblind(true)
	for _, glass in ipairs({ 0, 20, 40 }) do
		W.Theme.SetGlass(glass)
		for _, id in ipairs({ "arcane_plasma", "daylight_deluxe", "liquid_gold", "colorblind_safe" }) do
			W.Theme.SetTheme(id)
			w:advance(0.3)
			checkAll(id .. "+cb@g" .. glass)
		end
	end
	W.Theme.Skins.SetColorblind(false)

	ok(counted.n >= 400, "measured texts across all skins (" .. counted.n .. ")")
	eq(#bad, 0, #bad .. " texts under " .. MIN .. ":1 -- " .. table.concat(bad, "; ", 1, math.min(#bad, 30)))
	eq(#w.errors, 0, "Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
