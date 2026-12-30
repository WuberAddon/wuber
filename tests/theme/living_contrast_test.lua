-- Every text on the phone is readable in every look (2.9.0; the maintainer always plays with Daylight UI): each text
-- against what is really drawn under it, at least 4.5:1, for the default look and the nine living skins, on Ride (with
-- the tip card and the search), Drive and Settings.
-- What is under a text is worked out like the game draws it (tests/lib/drawn_contrast.lua), so painted skin art under a text counts as it looks.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)

local LOOKS = {
	"classic", "arcane_plasma", "fel_fire", "liquid_gold", "molten", "frost", "shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe",
}
local MIN = 4.5
local Drawn = assert(loadfile(T.dir .. "/lib/drawn_contrast.lua"))(T) -- (how it is measured)
local measure, shown, clipBox, zOf, lum = Drawn.measure, Drawn.shown, Drawn.clipBox, Drawn.zOf, Drawn.lum

-- drivers: two open drivers, so Home lists their rows (a see-through card over the sheet's Glass layers)
-- old: the 2.9 handset (a /reload straight after the update), which has the Glass slider's 0 to 40 percent for the living themes'
-- cards and the drifting layers at the back; the glass of 3.0 is one glass, tests/v3_shell and tests/v3_foundation
local function open(drivers, old)
	local w = T.newWorld()
	local d1 = drivers and T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	local d2 = drivers and T.driver(w, T.BOB, { spot = "Undercity" })
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	if old then c.W.Theme.PICTURES = nil end
	T.settle(w)
	if drivers then
		pcall(d1.W.Drive.SetOpen, true)
		pcall(d2.W.Drive.SetOpen, true)
		w:advance(5)
	end
	local W = c.W
	W.db.reduceMotion = false
	W.db.particleIntensity = "medium"
	W.UI.Toggle(true)
	w:advance(2)
	return W, w, c
end

-- the screens of the shots: Ride (with the guide's first card and the search; 3.0.0 has no zone pill there), Drive, and Settings
local SCREENS = {
	{ "Ride", function(W) W.UI.SelectTab("Ride") if not W.UI.state.coaching then W.UI.ReplayCoach() end end }, -- (3.0.0: the guide is asked for)
	{ "Drive", function(W) W.UI.SelectTab("Drive") end },
	{ "Settings", function(W) W.UI.SelectTab("Ride") W.UI.OpenSettings() end, function(W) if W.UI.CloseSettings then W.UI.CloseSettings() end end },
}

-- the look chosen before the window is first built (a player who logs in with it, as the maintainer does with Daylight)
test("living contrast: with the look picked before the window first opens, Ride and Drive keep 4.5:1, every look", function()
	local bad, counted = {}, { n = 0, seen = {} }
	for _, id in ipairs(LOOKS) do
		local w = T.newWorld()
		local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
		T.settle(w)
		local W = c.W
		W.db.reduceMotion = false
		W.db.particleIntensity = "medium"
		W.Theme.SetTheme(id)
		W.UI.Toggle(true)
		w:advance(2)
		local client = S[c.env.UIParent].client
		for _, sc in ipairs({ SCREENS[1], SCREENS[2] }) do
			pcall(sc[2], W)
			w:advance(1)
			measure(client, W.UI.state.win, id .. " first/" .. sc[1], bad, counted)
		end
		eq(#w.errors, 0, id .. ": Lua errors (" .. table.concat(w.errors, "; ") .. ")")
		T.clean(w)
	end
	ok(counted.n > #LOOKS * 17, "texts measured (" .. counted.n .. ")") -- (the tab of Wuber Eats is a painted sign: one text less a look; 3.0.0: Home has no OpenMap line and no "looking for drivers" line: two less)
	eq(#bad, 0, #bad .. " texts under " .. MIN .. ":1 -- " .. table.concat(bad, "; ", 1, math.min(#bad, 40)))
end)

test("living contrast: every text on Ride (tip card, search), Drive and Settings has 4.5:1 against what is drawn under it, every look", function()
	local W, w, c = open()
	local client = S[c.env.UIParent].client
	local win = W.UI.state.win
	local bad, counted = {}, { n = 0, seen = {} }
	local tipSeen, searchSeen = 0, 0
	for _, id in ipairs(LOOKS) do
		W.Theme.SetTheme(id)
		w:advance(0.5)
		eq(W.Theme.activeTheme, id, id .. " applied")
		for _, sc in ipairs(SCREENS) do
			pcall(sc[2], W)
			w:advance(1)
			measure(client, win, id .. "/" .. sc[1], bad, counted)
			if sc[1] == "Ride" then
				local searchHere = false
				for _, obj in ipairs(client.widgets) do
					local s = S[obj]
					if s.otype == "FontString" and shown(obj) and type(s.text) == "string" then
						if s.text:find("^Tip %d+ of %d+") then tipSeen = tipSeen + 1 end
						if s.text == "Where to?" then searchHere = true end
					end
				end
				if searchHere then searchSeen = searchSeen + 1 end
			end
			if sc[3] then pcall(sc[3], W) w:advance(0.5) end
		end
	end
	eq(tipSeen, #LOOKS, "the tip card was on Ride in every look")
	eq(searchSeen, #LOOKS, "the search was on Ride in every look")
	for _, id in ipairs(LOOKS) do
		for _, sc in ipairs(SCREENS) do
			ok((counted.seen[id .. "/" .. sc[1]] or 0) >= 5, id .. "/" .. sc[1] .. ": texts measured (" .. tostring(counted.seen[id .. "/" .. sc[1]]) .. ")")
		end
	end
	eq(#bad, 0, #bad .. " texts under " .. MIN .. ":1 -- " .. table.concat(bad, "; ", 1, math.min(#bad, 40)))
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- (3.0.0) The screens of 2.9 inside the glass window, until each is built again: every word on every tab and in Settings, in all 18
-- themes and in each look, over pure night and over pure snow.
test("living contrast: the old screens read on the glass of 3.0, every theme and look, over night and over snow", function()
	local Wear = dofile(T.dir .. "/gallery/wear.lua")
	local W, w, c = open(true)
	local client = S[c.env.UIParent].client
	local win = W.UI.state.win
	eq(W.Theme.GlassWindow(), true, "control: the glass window")
	local screens = { SCREENS[1], { "Trips", function() W.UI.SelectTab("Trips") end }, SCREENS[2],
		{ "Clickers", function() W.UI.SelectTab("Clickers") end }, SCREENS[3] }
	local bad, counted = {}, { n = 0, seen = {} }
	for _, look in ipairs({ "glass", "mix", "slab", "phone" }) do
		W.Theme.SetLook(look)
		for _, id in ipairs(Wear.themes(W)) do
			W.Theme.SetTheme(id)
			w:advance(0.2)
			for _, sc in ipairs(screens) do
				sc[2](W)
				w:advance(0.6)
				local label = look .. "/" .. id .. "/" .. sc[1]
				for behind = 0, 1 do
					Drawn.behind(behind)
					measure(client, win, label .. "/" .. (behind == 1 and "snow" or "night"), bad, counted)
					Drawn.behind(0)
				end
				if sc[3] then sc[3](W) w:advance(0.5) end
			end
		end
	end
	ok(counted.n > 5000, "texts measured (" .. counted.n .. ")")
	eq(#bad, 0, #bad .. " texts under " .. MIN .. ":1 -- " .. table.concat(bad, "; ", 1, math.min(#bad, 40)))
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- (2.9.1) Glass: at 0 and at 40 percent (the slider's two ends) every text on Ride, Drive and Settings keeps 4.5:1 in
-- every living skin, its card's fill now see-through over the skin's drifting backdrop (composited above: each
-- texture's colour alpha mixes it into what is under it, a REPEAT layer's window wrapping round). The default look
-- keeps its cards solid whatever the setting.
local LIVING = {}
for _, id in ipairs(LOOKS) do if id ~= "classic" then LIVING[#LIVING + 1] = id end end

-- the vertex alpha of a glass card fill now shown in the window (the first one found), and its card, or nil. (2.9.1 RC)
-- Any slice marked glass that a frame holds (a card's .bg, a list's row group, a Pill3's .rect): Home's sheet is solid now, its cards are glass.
local function glassAlpha(client, W)
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		if s.otype == "Texture" and shown(obj) and type(s.vertex) == "table" and type(s.texture) == "string" and s.texture:find("rounded$") then
			local owner = s.parent
			if owner then
				for _, v in pairs(owner) do
					if type(v) == "table" and rawget(v, "glass") then
						local parts = rawget(v, "parts")
						if type(parts) == "table" and parts.M == obj then
							return tonumber(s.vertex[4]) or 1, owner, v
						end
						local rect = rawget(v, "rect")
						if type(rect) == "table" and type(rawget(rect, "parts")) == "table" and rect.parts.M == obj then
							return tonumber(s.vertex[4]) or 1, owner, v
						end
					end
				end
			end
		end
	end
	return nil
end

test("living contrast: Glass 0 and 40 percent keep every text on Ride, Drive and Settings at 4.5:1, every living skin", function()
	local W, w, c = open(true, true)
	local client = S[c.env.UIParent].client
	local win = W.UI.state.win
	local bad, counted = {}, { n = 0, seen = {} }
	eq(#LIVING, 9, "nine living skins")
	for _, glass in ipairs({ 0, 40 }) do
		W.db.glass = glass
		for _, id in ipairs(LIVING) do
			W.Theme.SetTheme(id)
			w:advance(0.5)
			eq(W.Theme.GlassPercent(), glass, id .. ": Glass " .. glass)
			local art = win.wuberPhoneArt
			ok(art ~= nil, id .. ": the phone art is made")
			local gf = art and art.glassFrame
			if glass > 0 then
				ok(gf ~= nil and gf:IsShown(), id .. ": the drifting backdrop is painted behind the pages at Glass " .. glass)
				if gf then
					local rideBody = W.UI.GetTab("Ride")
					ok(gf:GetFrameLevel() > W.UI.state.win:GetFrameLevel(), id .. ": the backdrop is above the screen fill")
					ok(rideBody and gf:GetFrameLevel() < rideBody:GetFrameLevel(), id .. ": the backdrop is under every page")
					local layers = 0
					for _, lt in ipairs(art.glassLayers) do if lt:IsShown() and lt.wuberWrap == "REPEAT" then layers = layers + 1 end end
					eq(layers, 3, id .. ": the skin's three repeating material layers drift on the backdrop")
				end
			else
				ok(not (gf and gf:IsShown()), id .. ": no backdrop at Glass 0")
			end
			for _, sc in ipairs(SCREENS) do
				pcall(sc[2], W)
				w:advance(1)
				measure(client, win, id .. "@" .. glass .. "/" .. sc[1], bad, counted)
				if sc[1] == "Ride" then
					local a, owner, slice = glassAlpha(client, W)
					ok(a ~= nil, id .. "@" .. glass .. ": a glass card on Ride")
					if a then
						local _, _, _, base = W.Theme.RGB(slice.colour, slice.alpha)
						local want = (tonumber(base) or 1) * (1 - glass / 100)
						ok(math.abs(a - want) < 0.01, id .. "@" .. glass .. ": the card's fill alpha carries the Glass (" .. a .. ", want " .. want .. ")")
						eq(owner:GetAlpha(), 1, id .. "@" .. glass .. ": the card itself is never faded (its words stay whole)")
					end
				end
				if sc[3] then pcall(sc[3], W) w:advance(0.5) end
			end
		end
	end
	for _, glass in ipairs({ 0, 40 }) do
		for _, id in ipairs(LIVING) do
			for _, sc in ipairs(SCREENS) do
				local key = id .. "@" .. glass .. "/" .. sc[1]
				ok((counted.seen[key] or 0) >= 5, key .. ": texts measured (" .. tostring(counted.seen[key]) .. ")")
			end
		end
	end
	eq(#bad, 0, #bad .. " texts under " .. MIN .. ":1 -- " .. table.concat(bad, "; ", 1, math.min(#bad, 40)))
	-- the default look: the setting is kept, but nothing is see-through and no backdrop is drawn
	W.db.glass = 40
	W.Theme.SetTheme("classic")
	w:advance(0.5)
	eq(W.Theme.GlassPercent(), 0, "classic: Glass has no effect")
	eq(W.Theme.glassK, 1, "classic: card fills stay solid")
	local art = win.wuberPhoneArt
	ok(not (art and art.glassFrame and art.glassFrame:IsShown()), "classic: no drifting backdrop")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("living glass: slider rules (named Glass, 0-40%, default 20, no tooltip/sub, living-only), slice-only alpha, light/dark backdrop, and live Settings reveal", function()
	local W, w, c = open(false, true)
	local TH = W.Theme
	eq(W.db.glass, 20, "default glass is 20%")
	eq(TH.GlassPercent(), 0, "classic theme: 0% glass effect")
	eq(TH.glassK, 1, "classic theme: glassK is 1")

	-- Open Settings > This window on classic: Glass row hidden
	W.UI.OpenSettings("window")
	w:advance(0.3)
	local st = W.UI.settings
	local gs = st and st.controls and st.controls.glass
	ok(gs ~= nil, "Glass slider control exists")
	local gr = W.UI.ThemePicker.GlassRow()
	ok(gr ~= nil, "Glass slider row exists")
	eq(gr.titleText, "Glass", "slider row named exactly 'Glass'")
	eq(gr.subText, "", "no explaining text on Glass row")
	ok(gr.wuberTip == nil, "no tooltip on Glass row")
	ok(gs.wuberTip == nil, "no tooltip on Glass slider")
	eq(gr:IsShown(), false, "Glass row hidden on classic")

	-- Static theme (daylight): still 0% effect and hidden
	TH.SetTheme("daylight")
	w:advance(0.2)
	eq(TH.GlassPercent(), 0, "static theme daylight: 0% glass effect")
	eq(gr:IsShown(), false, "Glass row hidden on static theme daylight")

	-- Card / RowGroup / FlatCard slice-only alpha vs opts.solid
	local host = c.env.UIParent
	local glassCard = TH.Card(host, 100, 40, { colour = "card" })
	local solidCard = TH.Card(host, 100, 40, { colour = "card", solid = true })
	local group = TH.RowGroup(host, 100)
	local flat = TH.FlatCard(TH.Card(host, 100, 40, { colour = "panel" }), nil, { surface = "panel" })
	local flatSolid = TH.FlatCard(TH.Card(host, 100, 40, { colour = "panel" }), nil, { surface = "panel", solid = true })
	local txt = TH.Text(glassCard, "body", "white")
	txt:SetText("Hi")

	local function midAlpha(slice)
		local m = slice and slice.parts and slice.parts.M
		local v = m and S[m] and S[m].vertex
		return v and v[4] or 1
	end

	-- On living skin daylight_deluxe (light base)
	TH.SetGlass(20)
	TH.SetTheme("daylight_deluxe")
	w:advance(0.3)
	eq(TH.GlassPercent(), 20, "living skin: GlassPercent is 20")
	eq(gr:IsShown(), true, "Glass row shown on living skin")
	ok(math.abs(midAlpha(glassCard.bg) - 0.8) < 0.01, "T.Card bg alpha multiplied to 0.80")
	ok(math.abs(midAlpha(group.bg) - 0.8) < 0.01, "T.RowGroup bg alpha multiplied to 0.80")
	ok(math.abs(midAlpha(flat.bg) - 0.8) < 0.01, "T.FlatCard fill alpha multiplied to 0.80")
	ok(math.abs(midAlpha(solidCard.bg) - 1.0) < 0.01, "opts.solid T.Card stays opaque")
	ok(math.abs(midAlpha(flatSolid.bg) - 1.0) < 0.01, "opts.solid T.FlatCard stays opaque")
	eq(glassCard:GetAlpha(), 1, "card frame alpha is never lowered")
	eq(txt:GetEffectiveAlpha(), 1, "child text alpha stays 1.0")
	local art = W.UI.state.win.wuberPhoneArt
	local dlGrad = art and art.glassBase and S[art.glassBase] and S[art.glassBase].gradient
	ok(dlGrad ~= nil, "daylight_deluxe glassBase has gradient")
	if dlGrad then
		local lBot = lum({ dlGrad[2].r, dlGrad[2].g, dlGrad[2].b })
		ok(lBot > 0.7, "daylight_deluxe backdrop uses light base (lum=" .. ("%.2f"):format(lBot) .. ")")
	end

	-- Dark living skin arcane_plasma (dark base) and Glass = 40%
	TH.SetGlass(40)
	TH.SetTheme("arcane_plasma")
	w:advance(0.3)
	eq(TH.GlassPercent(), 40, "GlassPercent is 40")
	ok(math.abs(midAlpha(glassCard.bg) - 0.6) < 0.01, "T.Card bg alpha multiplied to 0.60 at 40%")
	local apGrad = art and art.glassBase and S[art.glassBase] and S[art.glassBase].gradient
	ok(apGrad ~= nil, "arcane_plasma glassBase has gradient")
	if apGrad then
		local lBot = lum({ apGrad[2].r, apGrad[2].g, apGrad[2].b })
		ok(lBot < 0.2, "arcane_plasma backdrop uses dark base (lum=" .. ("%.2f"):format(lBot) .. ")")
	end

	-- Clamping via T.SetGlass
	TH.SetGlass(99)
	eq(W.db.glass, 40, "T.SetGlass clamps above 40")
	TH.SetGlass(-5)
	eq(W.db.glass, 0, "T.SetGlass clamps below 0")
	TH.SetGlass(20)

	-- Back to classic: Glass returns to 0% effect and row hides
	TH.SetTheme("classic")
	w:advance(0.2)
	eq(TH.GlassPercent(), 0, "back to classic: 0% glass effect")
	ok(math.abs(midAlpha(glassCard.bg) - 1.0) < 0.01, "back to classic: card bg restored to 1.0")
	eq(gr:IsShown(), false, "back to classic: Glass row hidden")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- (2.9.1) Glass: a living skin's drifting layers lie DIRECTLY under the cards, over the page's own fill (the Home
-- sheet's "panel", the booking sheet, the map), across the whole screen and its scroll area.
-- Judged like the game draws it (strata, frame level, frame order, draw layer, sublevel): under the middle of every
-- see-through card, and down the middle of Home's list, the first thing that is a drifting Glass layer must come
-- before any solid fill (a normal-blend texture at half alpha or more that is not itself glass).
do
local function glassParts(client)
	local set = {}
	for _, obj in ipairs(client.widgets) do
		if S[obj].kind == "frame" then
			for _, v in pairs(obj) do
				if type(v) == "table" and rawget(v, "glass") then
					local parts = rawget(v, "parts")
					if type(parts) == "table" then
						for _, p in pairs(parts) do set[p] = true end
					end
					local rect = rawget(v, "rect")
					if type(rect) == "table" and type(rawget(rect, "parts")) == "table" then
						for _, p in pairs(rect.parts) do set[p] = true end
					end
				end
			end
		end
	end
	return set
end

local function drawn(client)
	local order = {}
	for i, o in ipairs(client.widgets) do order[o] = i end
	local glassPart = glassParts(client)
	local list = {}
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		if s.otype == "Texture" and shown(obj) and (s.texture == "color" or type(s.texture) == "string" and s.texture ~= "") then
			local a = E.effAlpha(obj)
			if type(s.color) == "table" then a = a * (tonumber(s.color[4]) or 1) end
			if type(s.vertex) == "table" then a = a * (tonumber(s.vertex[4]) or 1) end
			local r = H.rect(obj)
			if a > 0.005 and r and r.w > 0 and r.h > 0 then
				local b = clipBox(obj, E.box(r))
				if b.r > b.l and b.t > b.b then
					list[#list + 1] = { obj = obj, s = s, box = b, whole = E.box(r), a = a, z = zOf(obj, order), glass = glassPart[obj] == true }
				end
			end
		end
	end
	table.sort(list, function(x, y) return E.above(y.z, x.z) end)
	return list
end

local function texName(tx)
	local o = tx.obj
	return tostring(tx.s.texture):gsub("^.*[/\\]", "") .. "/" .. tostring(o.wuberColor or (o:GetParent() and o:GetParent().bg and o:GetParent().bg.colour) or "fixed")
		.. "@L" .. tostring(tx.z[2]) .. "/" .. tostring(tx.s.layer) .. tostring(tx.s.sublevel or 0)
end

-- how solid a fill is at one point: a soft edge (a gradient) fades from one end to the other, as the game draws it
local function solidAt(tx, x, y)
	local g = tx.s.gradient
	if type(g) ~= "table" then return tx.a end
	local b, across = tx.whole, g[1] == "HORIZONTAL"
	local part = across and (x - b.l) / (b.r - b.l) or not across and (y - b.b) / (b.t - b.b)
	local a0, a1 = g[2].a or 1, g[3].a or 1
	return tx.a * (a0 + (a1 - a0) * part)
end

local function under(list, z, x, y, top)
	for i = #list, 1, -1 do
		local tx = list[i]
		if E.above(z, tx.z) and tx.z[2] < top and x >= tx.box.l and x <= tx.box.r and y >= tx.box.b and y <= tx.box.t then
			if tx.obj.wuberGlass then return "layer" end
			local blend = tx.s.blend
			if blend ~= "ADD" and blend ~= "MOD" and solidAt(tx, x, y) >= 0.5 then return texName(tx) end
		end
	end
	return "nothing"
end

local function openStack(skin, glass)
	local w = T.newWorld()
	local d1 = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	local d2 = T.driver(w, T.BOB, { spot = "Undercity" })
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	c.W.Theme.PICTURES = nil -- (the 2.9 handset, as above)
	T.settle(w)
	pcall(d1.W.Drive.SetOpen, true)
	pcall(d2.W.Drive.SetOpen, true)
	w:advance(5)
	local W = c.W
	W.db.reduceMotion = false
	W.db.particleIntensity = "medium"
	W.db.glass = glass
	W.Theme.SetTheme(skin)
	W.UI.Toggle(true)
	w:advance(2)
	return W, w, c
end

local function checkStack(W, c, label, bad, seen)
	local client = S[c.env.UIParent].client
	local win = W.UI.state.win
	local wr = H.rect(win)
	local list = drawn(client)
	local top = win:GetFrameLevel() + 80
	local n = 0
	for _, tx in ipairs(list) do
		if tx.glass and tx.box.r - tx.box.l > 40 and tx.box.t - tx.box.b > 16 and tx.box.l >= wr.l and tx.box.r <= wr.l + wr.w then
			local x, y = (tx.box.l + tx.box.r) / 2, (tx.box.b + tx.box.t) / 2
			local u = under(list, tx.z, x, y, top)
			n = n + 1
			if u ~= "layer" then bad[#bad + 1] = label .. ": card " .. texName(tx) .. " over " .. u end
		end
	end
	local home = W.UI.state.screens and rawget(W.UI.state.screens, "home")
	local clip = home and home.clip
	if clip and shown(clip) then
		local r = H.rect(clip)
		local z = { 99, 0, 0, 0, 0, 0 }
		for k = 1, 5 do
			local x, y = r.l + 8, r.b + r.h * k / 6
			local u = under(list, z, x, y, top)
			n = n + 1
			if u ~= "layer" then bad[#bad + 1] = label .. ": Home's list at y " .. math.floor(y - r.b) .. " over " .. u end
		end
	end
	seen[label] = n
end

local SKINS = { "arcane_plasma", "daylight_deluxe", "molten" }

test("living glass stack: the drifting layers lie right under the see-through cards and over every page fill, Ride and Drive, folded and Wide", function()
	local bad, seen = {}, {}
	for _, skin in ipairs(SKINS) do
		for _, glass in ipairs({ 20, 40 }) do
			local W, w, c = openStack(skin, glass)
			for _, wide in ipairs({ false, true }) do
				W.UI.WindowWide(wide) w:advance(1)
				local tag = skin .. "@" .. glass .. (wide and "/wide" or "")
				W.UI.SelectTab("Ride") w:advance(1)
				checkStack(W, c, tag .. "/Ride", bad, seen)
				W.UI.SelectTab("Drive") w:advance(1)
				checkStack(W, c, tag .. "/Drive", bad, seen)
				W.UI.SelectTab("Ride") w:advance(0.5)
			end
			ok((seen[skin .. "@" .. glass .. "/Ride"] or 0) >= 3, skin .. "@" .. glass .. ": see-through cards found on Ride (" .. tostring(seen[skin .. "@" .. glass .. "/Ride"]) .. ")")
			eq(#w.errors, 0, skin .. ": Lua errors (" .. table.concat(w.errors, "; ") .. ")")
			T.clean(w)
		end
	end
	eq(#bad, 0, #bad .. " places where the moving art is hidden under a solid fill -- " .. table.concat(bad, "; ", 1, math.min(#bad, 30)))
end)

test("living glass stack: Glass 0 draws no layers and keeps every card solid; Reduce motion keeps the layers shown and still", function()
	local W, w, c = openStack("arcane_plasma", 0)
	local client = S[c.env.UIParent].client
	local layers = 0
	for _, obj in ipairs(client.widgets) do
		if obj.wuberGlass and shown(obj) then layers = layers + 1 end
	end
	eq(layers, 0, "Glass 0: no drifting layer is shown")
	eq(W.Theme.glassK, 1, "Glass 0: card fills solid")
	T.clean(w)
	W, w, c = openStack("arcane_plasma", 20)
	W.db.reduceMotion = true
	if W.Fire then W.Fire("SETTINGS", "reduceMotion") end
	w:advance(1)
	client = S[c.env.UIParent].client
	local list, coords = {}, {}
	for _, obj in ipairs(client.widgets) do
		if obj.wuberGlass and shown(obj) then list[#list + 1] = obj coords[obj] = table.concat(S[obj].texCoord or {}, ",") end
	end
	ok(#list >= 3, "Reduce motion: the layers stay shown (" .. #list .. ")")
	w:advance(2)
	local moved = 0
	for _, obj in ipairs(list) do if table.concat(S[obj].texCoord or {}, ",") ~= coords[obj] then moved = moved + 1 end end
	eq(moved, 0, "Reduce motion: the layers do not move")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

local function enc(v)
	local t = type(v)
	if t == "number" then return ("%.4f"):format(v) end
	if t == "boolean" then return tostring(v) end
	if t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(ch) return ("\\u%04x"):format(ch:byte()) end) .. '"'
	end
	if t == "table" then
		local o = {}
		if #v > 0 or next(v) == nil then
			for i = 1, #v do o[i] = enc(v[i]) end
			return "[" .. table.concat(o, ",") .. "]"
		end
		for k, x in pairs(v) do o[#o + 1] = enc(tostring(k)) .. ":" .. enc(x) end
		return "{" .. table.concat(o, ",") .. "}"
	end
	return "null"
end

local function phoneScene(W, client, pr, id)
	local order = {}
	for i, o in ipairs(client.widgets) do order[o] = i end
	local items = {}
	local crop = { pr.l - 30, pr.b - 30, pr.l + pr.w + 30, pr.b + pr.h + 30 }
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		if shown(obj) and (s.otype == "Texture" or (s.otype == "FontString" and type(s.text) == "string" and s.text ~= "")) then
			local r = H.rect(obj)
			if r and r.w > 0 and r.h > 0 and r.l < crop[3] and r.l + r.w > crop[1] and r.b < crop[4] and r.b + r.h > crop[2] then
				local z = zOf(obj, order)
				local a = E.effAlpha(obj)
				if s.otype == "Texture" then
					if type(s.color) == "table" then a = a * (tonumber(s.color[4]) or 1) end
					if type(s.vertex) == "table" then a = a * (tonumber(s.vertex[4]) or 1) end
					items[#items + 1] = { k = "tex", z = z, box = { r.l, r.b, r.l + r.w, r.b + r.h }, a = a,
						path = type(s.texture) == "string" and s.texture or "", color = s.color, vertex = s.vertex,
						blend = s.blend, coord = s.texCoord, rot = tonumber(s.rotation) or 0,
						gradDir = type(s.gradient) == "table" and s.gradient[1] or nil,
						grad = (type(s.gradient) == "table" and (s.gradient[1] == "VERTICAL" or s.gradient[1] == "HORIZONTAL")) and {
							{ s.gradient[2].r, s.gradient[2].g, s.gradient[2].b, s.gradient[2].a or 1 },
							{ s.gradient[3].r, s.gradient[3].g, s.gradient[3].b, s.gradient[3].a or 1 } } or nil }
				else
					local ink = E.inkOf(obj, r) or { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h }
					items[#items + 1] = { k = "text", z = z, box = { ink.l, ink.b, ink.r, ink.t }, a = obj:GetEffectiveAlpha(),
						text = s.text, color = s.textColor, size = s.font and s.font.size, font = s.font and s.font.path,
						rect = { r.l, r.b, r.l + r.w, r.b + r.h }, justify = s.justifyH or "CENTER", justifyV = s.justifyV or "MIDDLE",
						wrap = s.wrap ~= false and (s.w ~= nil or #(s.points or {}) >= 2), scale = H.effScale(obj) }
				end
			end
		end
	end
	local wr = H.rect(W.UI.state.win)
	return { skin = id, crop = crop, items = items, win = wr and { wr.l, wr.b, wr.l + wr.w, wr.b + wr.h } or nil }
end

test("living glass stack: shots of Home at Glass 0, 20 and 40 in two skins are written for the picture tool", function()
	local dir = os.getenv("WUBER_SHOTS_DIR")
	local written = 0
	for _, skin in ipairs({ "arcane_plasma", "daylight_deluxe" }) do
		for _, glass in ipairs({ 0, 20, 40 }) do
			if dir == nil and written > 0 then break end
			local W, w, c = openStack(skin, glass)
			W.UI.WindowWide(false)
			W.UI.SelectTab("Ride")
			w:advance(1)
			local ph = W.Mod("UI.Kit").ui.phone
			local pr = ph and H.rect(ph)
			ok(pr ~= nil, "the handset has a box")
			if dir and pr then
				local fh = assert(io.open(dir .. "/glass_home__" .. skin .. "_" .. glass .. ".json", "w"))
				fh:write(enc(phoneScene(W, S[c.env.UIParent].client, pr, skin .. " Glass " .. glass)))
				fh:close()
			end
			written = written + 1
			T.clean(w)
		end
	end
	ok(written > 0, "scenes: " .. written)
end)
end
