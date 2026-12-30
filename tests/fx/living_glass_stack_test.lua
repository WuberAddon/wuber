-- tests/fx/living_glass_stack_test.lua: Part B (2.9.1) — living glass backdrop stacking order.
-- Proves the 3 drifting material layers sit strictly ABOVE the phone's opaque screen fill (win)
-- and strictly BELOW the 2 px living inner edge, every tab page, every card fill, and the scroll area,
-- across all 9 living skins, cold-start theme pick (before tabbar exists), Where to? tiles, Wide window,
-- Glass 0 solid cards, Daylight Deluxe MOD blend, and Reduce Motion / Effects: Light still-not-hidden.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state

local SKINS = {
	"arcane_plasma", "fel_fire", "liquid_gold", "molten",
	"frost", "shadow", "midnight_neon", "daylight_deluxe", "colorblind_safe",
}

local function shown(obj)
	if not obj then return false end
	local okv, v = pcall(obj.IsVisible, obj)
	return okv and v == true
end

local function covers(outer, inner, slop)
	slop = slop or 1
	return outer and inner
		and outer.l <= inner.l + slop
		and outer.b <= inner.b + slop
		and outer.l + outer.w >= inner.l + inner.w - slop
		and outer.b + outer.h >= inner.b + inner.h - slop
end

local function coordStr(tex)
	local co = S[tex] and S[tex].texCoord or { 0, 1, 0, 1 }
	return ("%.5f,%.5f,%.5f,%.5f"):format(co[1] or 0, co[2] or 0, co[3] or 0, co[4] or 0)
end

local function midAlpha(slice)
	local m = slice and slice.parts and slice.parts.M
	local v = m and S[m] and S[m].vertex
	return v and v[4] or 1
end

local function openWorld(opts)
	opts = opts or {}
	local w = T.newWorld({ frameStep = 1 / 60 })
	local r = T.rider(w, T.TESTCHAR, { screenW = opts.screenW or 1920, screenH = opts.screenH or 1080 })
	local W = r.W
	W.Theme.PICTURES = nil -- the 2.9 handset (a /reload straight after the update); the glass: tests/v3_shell
	T.settle(w)
	W.db = W.db or {}
	W.db.reduceMotion = false
	W.db.fx = "full"
	W.db.particleIntensity = "medium"
	W.db.glass = opts.glass ~= nil and opts.glass or 20
	return W, w, r
end

-- 3.0.0: Ride home has no solid sheet any more. Such a sheet is a shared tool other pages still use: the cases below lay one on Home
-- themselves, over the whole list.
local function homeSheet(W, r)
	local home = W.UI.state.screens.home
	local sheet = W.Theme.Card(home.clip:GetParent())
	sheet:SetAllPoints(home.clip)
	sheet:SetFrameLevel(math.max(1, home.clip:GetFrameLevel() - 1))
	W.FX.Motion.GlassBed("test_sheet", sheet)
	return sheet
end

test("LivingGlassStack: backdrop level is strictly above win screen fill and below edge, pages, cards, and covers scroll area", function()
	-- Pick arcane_plasma BEFORE opening the window (cold start: tabbar does not exist yet)
	local W, w, r = openWorld({ glass = 20 })
	W.Theme.SetTheme("arcane_plasma")
	W.UI.Toggle(true)
	w:advance(1.5)

	local win = W.UI.state.win
	local art = win and win.wuberPhoneArt
	local gf = art and art.glassFrame
	local tabbar = W.UI.state.tabbar
	local home = W.UI.state.screens and W.UI.state.screens.home
	local rideTab = W.UI.state.tabs and W.UI.state.tabs[1]
	local rideBody = rideTab and rideTab.body

	ok(gf ~= nil and shown(gf), "glassFrame created and visible under arcane_plasma + Glass 20")
	ok(art.glassBase ~= nil and shown(art.glassBase), "glassBase visible")
	ok(tabbar ~= nil and shown(tabbar), "tabbar exists and is shown")
	ok(rideBody ~= nil, "Ride tab body exists")

	-- Frame level ordering: win (screen fill) < glassFrame < art.holder (2px edge) < tab.body < cards
	local winLvl = win:GetFrameLevel()
	local gfLvl = gf:GetFrameLevel()
	local edgeLvl = art.holder:GetFrameLevel()
	local bodyLvl = rideBody:GetFrameLevel()
	ok(gfLvl > winLvl, "glassFrame level (" .. gfLvl .. ") must be strictly above win screen fill level (" .. winLvl .. ")")
	ok(gfLvl < edgeLvl, "glassFrame level (" .. gfLvl .. ") must be strictly below living edge level (" .. edgeLvl .. ")")
	ok(gfLvl < bodyLvl, "glassFrame level (" .. gfLvl .. ") must be strictly below Ride tab body level (" .. bodyLvl .. ")")

	-- Layer textures: 3 shown REPEAT layers above glassBase
	local baseSub = (S[art.glassBase] and S[art.glassBase].sublevel) or 0
	for k = 1, 3 do
		local lt = art.glassLayers and art.glassLayers[k]
		ok(lt ~= nil and shown(lt), "glassLayer " .. k .. " is shown")
		eq(lt.wuberWrap, "REPEAT", "glassLayer " .. k .. " uses REPEAT wrap")
		local lsub = (S[lt] and S[lt].sublevel) or 0
		ok(lsub > baseSub, "glassLayer " .. k .. " sublevel (" .. lsub .. ") > glassBase (" .. baseSub .. ")")
		ok(S[lt].texture and S[lt].texture:find("layer_arcane_plasma_" .. k, 1, true) ~= nil,
			"glassLayer " .. k .. " bound to layer_arcane_plasma_" .. k)
	end

	-- Bottom stops at tabbar top (never spills behind bottom rounded bezel), even after cold-start theme pick
	local gRect = H.rect(gf)
	local bRect = H.rect(tabbar)
	ok(gRect and bRect, "glassFrame and tabbar have layout rects")
	ok(math.abs(gRect.b - (bRect.b + bRect.h)) <= 1,
		"glassFrame bottom (" .. ("%.1f"):format(gRect.b) .. ") stops at tabbar top (" .. ("%.1f"):format(bRect.b + bRect.h) .. ")")

	-- Covers the Home scroll area (home.clip) and sheet card area
	ok(home and home.clip, "Home's scroll clip exists")
	local sheet = homeSheet(W, r)
	local clipRect = H.rect(home.clip)
	local sheetRect = H.rect(sheet)
	ok(covers(gRect, clipRect), "glassFrame covers Home scroll clip area")
	ok(covers(gRect, sheetRect), "glassFrame covers Home sheet area")
	ok(gfLvl < sheet:GetFrameLevel(), "glassFrame is strictly below Home sheet")
	ok(gfLvl < home.clip:GetFrameLevel(), "glassFrame is strictly below Home scroll clip")

	-- Where to? tiles (when shown) must be Glass-marked and go see-through at Glass 20
	if home.where and home.where.tiles and home.where.tiles[1] then
		local t1 = home.where.tiles[1]
		ok(t1.bg and t1.bg.glass == true, "Where to? tile 1 fill is marked Glass")
		ok(math.abs(midAlpha(t1.bg) - 0.80) < 0.02, "Where to? tile 1 alpha is 0.80 at Glass 20 (got " .. midAlpha(t1.bg) .. ")")
	end

	-- Every living skin keeps valid stacking; Daylight Deluxe uses MOD
	for _, id in ipairs(SKINS) do
		W.Theme.SetTheme(id)
		w:advance(0.4)
		ok(shown(gf), id .. ": glassFrame shown at Glass 20")
		ok(gf:GetFrameLevel() > win:GetFrameLevel() and gf:GetFrameLevel() < rideBody:GetFrameLevel(),
			id .. ": glassFrame strictly between win and Ride body")
		if id == "daylight_deluxe" then
			for k = 1, 3 do
				eq(S[art.glassLayers[k]].blend, "MOD", "daylight_deluxe glassLayer " .. k .. " uses MOD")
			end
		end
	end

	-- Settings > This window: glassFrame is below Settings panel & covers Settings scroll clip
	W.Theme.SetTheme("arcane_plasma")
	W.UI.OpenSettings("window")
	w:advance(0.5)
	local st = W.UI.settings
	if st and st.panel and st.clip then
		ok(gfLvl < st.panel:GetFrameLevel(), "glassFrame is strictly below Settings panel")
		ok(covers(H.rect(gf), H.rect(st.clip)), "glassFrame covers Settings scroll clip area")
	end
	if W.UI.CloseSettings then W.UI.CloseSettings(true) end
	w:advance(0.2)

	-- Phone bottom sheetEnd stays solid (matches Home's solid sheet with no alpha step)
	local ph = W.Mod("UI.Kit").ui.phone
	if ph and ph.sheetEnd then
		ok(not ph.sheetEnd.glass, "Phone sheetEnd stays solid (matches Home's solid sheet)")
	end

	-- Glass 0: glassFrame hidden and Where to? / sheet fills are solid 1.00
	W.Theme.SetGlass(0)
	w:advance(0.3)
	ok(not shown(gf), "Glass 0 hides glassFrame")
	ok(math.abs(midAlpha(sheet.bg) - 1.00) < 0.01, "Glass 0 keeps Home sheet fill solid (1.00)")
	if home.where and home.where.tiles and home.where.tiles[1] then
		ok(math.abs(midAlpha(home.where.tiles[1].bg) - 1.00) < 0.01, "Glass 0 keeps Where to? tile solid (1.00)")
	end

	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("LivingGlassStack: Reduce Motion and Effects Light keep glass layers shown and still (not hidden)", function()
	local W, w = openWorld({ glass = 20 })
	W.UI.Toggle(true)
	w:advance(1.0)
	W.Theme.SetTheme("arcane_plasma")
	w:advance(0.5)

	local gf = W.UI.state.win.wuberPhoneArt.glassFrame
	local layers = W.UI.state.win.wuberPhoneArt.glassLayers

	for _, case in ipairs({
		{ name = "reduceMotion", on = function() W.db.reduceMotion = true W.Fire("SETTINGS", "reduceMotion") end,
			off = function() W.db.reduceMotion = false W.Fire("SETTINGS", "reduceMotion") end },
		{ name = "fx_light", on = function() W.db.fx = "light" W.Fire("SETTINGS", "fx") end,
			off = function() W.db.fx = "full" W.Fire("SETTINGS", "fx") end },
	}) do
		case.on()
		w:advance(0.2)
		ok(shown(gf), case.name .. ": glassFrame stays shown")
		local snap = {}
		for k = 1, 3 do
			ok(shown(layers[k]), case.name .. ": glassLayer " .. k .. " stays shown")
			snap[k] = coordStr(layers[k])
		end
		w:advance(1.5)
		for k = 1, 3 do
			ok(shown(layers[k]), case.name .. ": glassLayer " .. k .. " still shown after 1.5s")
			eq(coordStr(layers[k]), snap[k], case.name .. ": glassLayer " .. k .. " does not drift")
		end
		case.off()
		w:advance(1.0)
	end

	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("LivingGlassStack: Wide window stretches glassFrame across both panes", function()
	local W, w = openWorld({ glass = 20, screenW = 2560, screenH = 1440 })
	W.UI.Toggle(true)
	w:advance(1.5)
	W.Theme.SetTheme("arcane_plasma")
	w:advance(0.5)

	local win = W.UI.state.win
	local gf = win.wuberPhoneArt.glassFrame
	local fits = W.UI.Fold and W.UI.Fold.Fits and W.UI.Fold.Fits()
	if fits and W.UI.Fold.Toggle and not W.UI.Fold.IsUnfolded() then
		W.UI.Fold.Toggle()
		w:advance(1.0)
	end
	if W.UI.Fold and W.UI.Fold.IsUnfolded and W.UI.Fold.IsUnfolded() then
		local wr = H.rect(win)
		local gr = H.rect(gf)
		ok(wr.w >= 700, "window unfolded wide (" .. wr.w .. ")")
		ok(math.abs(gr.w - wr.w) <= 1, "glassFrame spans full wide window (" .. gr.w .. " vs " .. wr.w .. ")")
	else
		-- Verify explicitly via resize callback when Fold can't auto-open in test layout
		win:SetWidth(720)
		w:advance(0.3)
		local gr = H.rect(gf)
		ok(math.abs(gr.w - 720) <= 1, "glassFrame spans resized 720 wide window (got " .. gr.w .. ")")
	end
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("LivingGlassStack: Simple-mode Where to? tiles are cards of the look, as see-through as the look says", function()
	local W, w = openWorld({ glass = 20 })
	W.SetAdvanced(false)
	local kitUi = W.Mod("UI.Kit").ui
	if kitUi then kitUi.homeList = false; kitUi.filter = nil end
	if W.Booking then W.Booking.ON = true end
	W.Theme.SetTheme("arcane_plasma")
	W.UI.Toggle(true)
	w:advance(1.5)
	if W.UI.SelectTab then pcall(W.UI.SelectTab, "Ride") end
	if W.UI.RefreshNow then W.UI.RefreshNow() end
	w:advance(0.5)

	local home = W.UI.state.screens and W.UI.state.screens.home
	local wr = home and home.where
	ok(wr ~= nil and wr.tiles and wr.tiles[1] ~= nil,
		"Where to? tiles built in Simple mode (adv=" .. tostring(W.Advanced())
		.. " book=" .. tostring(W.Booking and W.Booking.ON)
		.. " list=" .. tostring(kitUi and kitUi.homeList)
		.. " filt=" .. tostring(kitUi and kitUi.filter)
		.. " raid=" .. tostring(W.UI.RaidHere and W.UI.RaidHere()) .. ")")
	for i = 1, 4 do
		local t = wr.tiles[i]
		-- (3.0.0: a card of the look, which says how much shows through it, as with every other card)
		ok(t.surface and t.surface.frame == t and (t.surface.kind == "plain" or t.surface.kind == "picked"), "Where to? tile " .. i .. " is a card of the look")
		ok(math.abs(midAlpha(t.bg) - W.Theme.Look(t.surface.kind .. ".alpha")) < 0.02, "Where to? tile " .. i .. " has the look's strength: " .. midAlpha(t.bg))
	end
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)
