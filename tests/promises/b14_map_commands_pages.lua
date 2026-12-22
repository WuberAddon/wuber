-- Bug hunt promises for Map (Route, Base), Commands, SeaRoute, HomeMap, and Settings Pages.
-- Prefixes: b14map., b14cmd., b14sea., b14home., b14pages.
return function(Hunt)
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function onScreen(ctx) return table.concat(ctx:texts(), " | ") end
	local function lastChat(ctx)
		local lines = ctx.me.chatLines or {}
		return tostring(lines[#lines] or "")
	end
	local function chatHas(ctx, fromIdx, pat)
		local lines = ctx.me.chatLines or {}
		for i = fromIdx + 1, #lines do
			if tostring(lines[i]):find(pat, 1, true) then return true end
		end
		return false
	end
	local function makePanel(ctx, w, h)
		local env = ctx.me.env
		local f = env.CreateFrame("Frame", nil, env.UIParent)
		f:SetSize(w or 240, h or 160)
		f:Show()
		return f
	end

	---------------------------------------------------------------------------
	-- Map Route & Map Base (b14map.)
	---------------------------------------------------------------------------

	Hunt.promise{
		id = "b14map.route_on_panel_clipped_hides_dest_ring",
		area = "MapRoute",
		text = "When a panel route's destination lies outside the panel bounds, the clipped route draws without showing the destination ring.",
		source = "Wuber/UI/Map/Route.lua:148-160,302-331",
		kind = "scenario",
		check = function(ctx)
			local M = ctx.W.Map
			if not (M and M.RouteOnPanel) then ctx:cannot("no W.Map.RouteOnPanel") end
			local f = makePanel(ctx, 200, 120)
			local h = M.RouteOnPanel(f, { 0.2, 0.5 }, { 1.4, 0.5 })
			if not (h and h.frame and h.frame:IsShown()) then
				ctx:fail("RouteOnPanel did not show the clipped segment inside the panel.", "")
			end
			for _, reg in ipairs({ h.frame:GetRegions() }) do
				if reg.IsShown and reg:IsShown() then
					local tex = reg.GetTexture and reg:GetTexture()
					if type(tex) == "string" and (tex:find("ring", 1, true) or tex:find("glow", 1, true)) then
						ctx:fail("RouteOnPanel showed the destination ring or glow even though the endpoint is outside the panel.", tex)
					end
				end
			end
		end,
	}

	Hunt.promise{
		id = "b14map.prominence_ranks_cheaper_open_driver_higher",
		area = "MapBase",
		text = "Map.Base Prominence gives a cheaper open driver a higher glow than a pricier open driver, and <= 0.15 to a paused non-creator.",
		source = "Wuber/UI/Map/Base.lua:381-411",
		kind = "scenario",
		check = function(ctx)
			local Base = ctx:mod("UI.Map.Base")
			if not (Base and Base.Prominence and Base.PriceRanks) then ctx:cannot("no UI.Map.Base.Prominence") end
			local W = ctx.W
			W.drivers = W.drivers or {}
			local cheap = { key = "b14-cheap-realm", name = "Cheap", state = "open", price = 100 }
			local pricey = { key = "b14-pricey-realm", name = "Pricey", state = "open", price = 99000 }
			local paused = { key = "b14-paused-realm", name = "Paused", state = "paused", price = 1000 }
			local prevC, prevP = W.drivers[cheap.key], W.drivers[pricey.key]
			W.drivers[cheap.key], W.drivers[pricey.key] = cheap, pricey
			local list = { cheap, pricey, paused }
			local ranks, n = Base.PriceRanks(list)
			local gCheap = Base.Prominence(cheap, ranks, n)
			local gPricey = Base.Prominence(pricey, ranks, n)
			local gPaused = Base.Prominence(paused, ranks, n)
			W.drivers[cheap.key], W.drivers[pricey.key] = prevC, prevP
			if gCheap <= gPricey then
				ctx:fail("Cheaper open driver did not receive a higher prominence glow than pricier open driver.",
					"cheap=" .. tostring(gCheap) .. " pricey=" .. tostring(gPricey))
			end
			if gPaused > 0.15 then
				ctx:fail("Paused non-creator driver received > 0.15 prominence glow.", "paused=" .. tostring(gPaused))
			end
		end,
	}

	Hunt.promise{
		id = "b14map.drivers_excludes_hidden_drivers",
		area = "MapBase",
		text = "Map.Base Drivers excludes any driver whose key is marked in W.db.hidden.",
		source = "Wuber/UI/Map/Base.lua:330-357",
		kind = "scenario",
		check = function(ctx)
			local Base = ctx:mod("UI.Map.Base")
			if not (Base and Base.Drivers) then ctx:cannot("no UI.Map.Base.Drivers") end
			local W = ctx.W
			W.drivers = W.drivers or {}
			W.db = W.db or W.InitDB()
			W.db.hidden = W.db.hidden or {}
			local key = "b14hidden-realm"
			local prevDriver = W.drivers[key]
			local prevHidden = W.db.hidden[key]
			W.drivers[key] = { key = key, name = "B14hidden", state = "open", price = 5000, dest = "Orgrimmar" }
			W.db.hidden[key] = true
			local list = Base.Drivers()
			W.drivers[key] = prevDriver
			W.db.hidden[key] = prevHidden
			for _, d in ipairs(list) do
				if d.key == key then
					ctx:fail("Map.Base Drivers included a driver marked in W.db.hidden.", key)
				end
			end
		end,
	}

	Hunt.promise{
		id = "b14map.chosen_falls_back_to_focus_when_idle",
		area = "MapBase",
		text = "When no ride is active, Map.Base Chosen returns M.focus only if that driver exists in W.drivers.",
		source = "Wuber/UI/Map/Base.lua:446-451",
		kind = "scenario",
		when = function(sit) return sit.ride == "none" end,
		check = function(ctx)
			local Base = ctx:mod("UI.Map.Base")
			if not (Base and Base.Chosen) then ctx:cannot("no UI.Map.Base.Chosen") end
			if ctx.W.ride ~= nil then ctx:na("active ride present") end
			local M = ctx.W.Map
			local prevFocus = M.focus
			local key = "b14focus-realm"
			ctx.W.drivers = ctx.W.drivers or {}
			local prevDriver = ctx.W.drivers[key]
			ctx.W.drivers[key] = { key = key, name = "B14focus", state = "open", price = 5000 }
			M.focus = key
			local gotKnown = Base.Chosen()
			M.focus = "b14nonexistent-realm"
			local gotUnknown = Base.Chosen()
			M.focus = prevFocus
			ctx.W.drivers[key] = prevDriver
			if gotKnown ~= key then
				ctx:fail("Map.Base Chosen did not return M.focus for a known driver.", "got=" .. tostring(gotKnown))
			end
			if gotUnknown ~= nil then
				ctx:fail("Map.Base Chosen returned a non-nil key for an unknown M.focus driver.", "got=" .. tostring(gotUnknown))
			end
		end,
	}

	---------------------------------------------------------------------------
	-- Commands (b14cmd.)
	---------------------------------------------------------------------------

	Hunt.promise{
		id = "b14cmd.price_sets_fare_and_prints_confirmation",
		area = "Commands",
		text = "Typing /wuber price <fare> updates your fare and prints the new price in chat.",
		source = "Wuber/UI/Commands.lua:137-167",
		kind = "scenario",
		check = function(ctx)
			if ctx.W.Provider() then ctx:na("external provider sets price") end
			local c = ctx.W.Char()
			local oldPrice = c.price
			local n = #(ctx.me.chatLines or {})
			ctx.me:slash("/wuber price 1g 75s")
			ctx:note("/wuber price 1g 75s")
			ctx:advance(0.2)
			local newPrice = c.price
			c.price = oldPrice
			if newPrice ~= 17500 then
				ctx:fail("Typing /wuber price 1g 75s did not update W.Char().price to 17500.", "got=" .. tostring(newPrice))
			end
			if not chatHas(ctx, n, "Your price is now ") then
				ctx:fail("Typing /wuber price 1g 75s did not print the new price confirmation.", lastChat(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b14cmd.price_without_arg_prints_current_fare",
		area = "Commands",
		text = "Typing /wuber price with no argument prints your current price without changing it.",
		source = "Wuber/UI/Commands.lua:144-147",
		kind = "scenario",
		check = function(ctx)
			if ctx.W.Provider() then ctx:na("external provider sets price") end
			local c = ctx.W.Char()
			local before = c.price
			local n = #(ctx.me.chatLines or {})
			ctx.me:slash("/wuber price")
			ctx:note("/wuber price")
			ctx:advance(0.2)
			if c.price ~= before then
				ctx:fail("Typing /wuber price without an argument changed the saved price.", "after=" .. tostring(c.price))
			end
			if not chatHas(ctx, n, "Your price is ") then
				ctx:fail("Typing /wuber price without an argument did not print the current price.", lastChat(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b14cmd.price_rejects_invalid_and_too_high",
		area = "Commands",
		text = "Typing /wuber price with invalid text or over the maximum fare rejects the input and keeps the current fare.",
		source = "Wuber/UI/Commands.lua:148-160",
		kind = "scenario",
		check = function(ctx)
			if ctx.W.Provider() then ctx:na("external provider sets price") end
			local c = ctx.W.Char()
			local before = c.price
			local n1 = #(ctx.me.chatLines or {})
			ctx.me:slash("/wuber price abc")
			ctx:advance(0.2)
			if c.price ~= before or not chatHas(ctx, n1, "That isn't a price.") then
				ctx:fail("Invalid /wuber price input was not rejected with the expected message.", lastChat(ctx))
			end
			local n2 = #(ctx.me.chatLines or {})
			ctx.me:slash("/wuber price 10000g")
			ctx:advance(0.2)
			if c.price ~= before or not chatHas(ctx, n2, "The highest fare on Wuber is ") then
				ctx:fail("Over-max /wuber price input was not rejected with the max fare message.", lastChat(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b14cmd.status_prints_summary_lines",
		area = "Commands",
		text = "Typing /wuber status prints version, driving state, and message counts in chat.",
		source = "Wuber/UI/Commands.lua:255-284",
		kind = "scenario",
		check = function(ctx)
			local n = #(ctx.me.chatLines or {})
			ctx.me:slash("/wuber status")
			ctx:note("/wuber status")
			ctx:advance(0.2)
			if not chatHas(ctx, n, "version ") or not chatHas(ctx, n, "Driving:") or not chatHas(ctx, n, "Messages:") then
				ctx:fail("Typing /wuber status did not print version, driving, and message summary lines.", lastChat(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b14cmd.ping_prints_result_or_cooldown",
		area = "Commands",
		text = "Typing /wuber ping reports either that drivers were pinged, offline status, or the remaining cooldown.",
		source = "Wuber/UI/Commands.lua:169-178",
		kind = "scenario",
		check = function(ctx)
			local n = #(ctx.me.chatLines or {})
			ctx.me:slash("/wuber ping")
			ctx:note("/wuber ping")
			ctx:advance(0.2)
			local ok = chatHas(ctx, n, "Drivers have been asked to check in.")
				or chatHas(ctx, n, "Wuber can't send messages right now.")
				or chatHas(ctx, n, "before asking again.")
			if not ok then
				ctx:fail("Typing /wuber ping did not print a known ping status line.", lastChat(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b14cmd.updates_without_arg_prints_without_changing",
		area = "Commands",
		text = "Typing /wuber updates with no argument prints the current Update notes state without toggling it.",
		source = "Wuber/UI/Commands.lua:208-216",
		kind = "scenario",
		check = function(ctx)
			local db = ctx.W.db or ctx.W.InitDB()
			local before = db.updateNotes ~= false
			local n = #(ctx.me.chatLines or {})
			ctx.me:slash("/wuber updates")
			ctx:note("/wuber updates")
			ctx:advance(0.2)
			local after = db.updateNotes ~= false
			if after ~= before then
				ctx:fail("Typing /wuber updates without an argument changed updateNotes.", "before=" .. tostring(before))
			end
			if not chatHas(ctx, n, "Update notes: " .. (after and "on" or "off") .. ".") then
				ctx:fail("Typing /wuber updates did not print the current Update notes state.", lastChat(ctx))
			end
		end,
	}

	---------------------------------------------------------------------------
	-- SeaRoute (b14sea.)
	---------------------------------------------------------------------------

	Hunt.promise{
		id = "b14sea.arrow_points_left_when_edge_left_of_start",
		area = "SeaRoute",
		text = "When the continent cut edge is to the left of the route start, SeaRoute.Arrow points left (dir = -1) with at least GAP length.",
		source = "Wuber/UI/Rider/SeaRoute.lua:56-71",
		kind = "scenario",
		check = function(ctx)
			local SR = ctx:mod("UI.Rider.SeaRoute")
			if not (SR and SR.Split and SR.Arrow) then ctx:cannot("no UI.Rider.SeaRoute") end
			local s = SR.Split({
				{ cont = 2, to = 1, kind = "boat", pts = { 120, 40, 20, 40 } },
			}, 2)
			local a = SR.Arrow(s, 118)
			if not (a and a.dir == -1 and a.x2 <= a.x1 - SR.GAP and a.label == "continues by boat") then
				ctx:fail("SeaRoute.Arrow did not point left with at least GAP length.", "dir=" .. tostring(a and a.dir))
			end
		end,
	}

	Hunt.promise{
		id = "b14sea.draw_below_anchors_label_under_arrow",
		area = "SeaRoute",
		text = "When spec.below is true, SeaRoute.Draw anchors the label below the arrow line instead of above it.",
		source = "Wuber/UI/Rider/SeaRoute.lua:124-130",
		kind = "scenario",
		check = function(ctx)
			local SR = ctx:mod("UI.Rider.SeaRoute")
			if not (SR and SR.Split and SR.Arrow and SR.Draw) then ctx:cannot("no UI.Rider.SeaRoute") end
			local parent = makePanel(ctx, 220, 140)
			local s = SR.Split({ { cont = 1, to = 2, kind = "zeppelin", pts = { 20, 60, 120, 60 } } }, 1)
			local spec = SR.Arrow(s, 90)
			spec.below = true
			local drawn = SR.Draw(parent, spec)
			if not (drawn and drawn.label) then ctx:fail("SeaRoute.Draw did not create a label.", "") end
			local pt, _, relPt, _, yOff = drawn.label:GetPoint(1)
			if not (pt and pt:find("^TOP") and relPt == "TOPLEFT" and yOff and yOff < -spec.y2) then
				ctx:fail("SeaRoute.Draw with spec.below did not anchor the label below the arrow.",
					tostring(pt) .. " yOff=" .. tostring(yOff))
			end
		end,
	}

	---------------------------------------------------------------------------
	-- HomeMap (b14home.)
	---------------------------------------------------------------------------

	Hunt.promise{
		id = "b14home.dock_and_undock_restore_panel_state",
		area = "HomeMap",
		text = "HomeMap.Dock moves a map panel into a side holder, and HomeMap.Undock restores its original parent, size, and shown state.",
		source = "Wuber/UI/Rider/HomeMap.lua:565-624",
		kind = "scenario",
		check = function(ctx)
			local HM = ctx:mod("UI.Rider.HomeMap")
			if not (HM and HM.buildMapPanel and HM.Dock and HM.Undock) then ctx:cannot("no UI.Rider.HomeMap") end
			local parent = makePanel(ctx, 360, 400)
			local holder = makePanel(ctx, 360, 560)
			local m = HM.buildMapPanel(parent)
			local origW, origH, origMapW, origMapH, origVisH = m:GetWidth(), m:GetHeight(), m.mapW, m.mapH, m.visH
			HM.Dock(m, holder, { w = 360, h = 500, vis = 500 })
			if m.docked ~= holder or m:GetParent() ~= holder or m.mapW ~= 360 or m.mapH ~= 500 then
				ctx:fail("HomeMap.Dock did not re-parent and resize the map panel.", "docked=" .. tostring(m.docked))
			end
			HM.Undock(m)
			if m.docked ~= nil or m:GetParent() ~= parent or m:GetWidth() ~= origW or m:GetHeight() ~= origH
				or m.mapW ~= origMapW or m.mapH ~= origMapH or m.visH ~= origVisH then
				ctx:fail("HomeMap.Undock did not restore the map panel's original parent and dimensions.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b14home.zone_pill_hides_while_raincheck_offer_shown",
		area = "HomeMap",
		text = "HomeMap.updateMap hides the zone pill while a raincheck offer sheet is shown.",
		source = "Wuber/UI/Rider/HomeMap.lua:426-431",
		kind = "scenario",
		check = function(ctx)
			local HM = ctx:mod("UI.Rider.HomeMap")
			local K = ctx:mod("UI.Kit")
			if not (HM and HM.buildMapPanel and HM.updateMap and K and K.ui) then ctx:cannot("no HomeMap or UI.Kit") end
			local parent = makePanel(ctx, 360, 400)
			local m = HM.buildMapPanel(parent)
			local prevOffer = K.ui.rcOffer
			local fakeOffer = makePanel(ctx, 200, 100)
			fakeOffer:Show()
			K.ui.rcOffer = fakeOffer
			HM.updateMap(m, {})
			local shownDuring = m.zone:IsShown()
			fakeOffer:Hide()
			HM.updateMap(m, {})
			local shownAfter = m.zone:IsShown()
			K.ui.rcOffer = prevOffer
			if shownDuring then
				ctx:fail("HomeMap.updateMap left the zone pill shown while rcOffer was visible.", "")
			end
			if not shownAfter then
				ctx:fail("HomeMap.updateMap did not show the zone pill again after rcOffer hid.", "")
			end
		end,
	}

	---------------------------------------------------------------------------
	-- Settings Pages (b14pages.)
	---------------------------------------------------------------------------

	Hunt.promise{
		id = "b14pages.time_format_rounds_copper_to_gold_per_hour",
		area = "SettingsPages",
		text = "Settings.Pages timeFormat rounds copper per hour to the nearest whole gold per hour.",
		source = "Wuber/UI/Settings/Pages.lua:31-33",
		kind = "scenario",
		check = function(ctx)
			local P = ctx:mod("UI.Settings.Pages")
			if not (P and P.timeFormat) then ctx:cannot("no UI.Settings.Pages.timeFormat") end
			if P.timeFormat(0) ~= "0g / hour" or P.timeFormat(15000) ~= "2g / hour" or P.timeFormat(123000) ~= "12g / hour" then
				ctx:fail("Settings.Pages.timeFormat did not round copper to whole gold per hour.",
					tostring(P.timeFormat(15000)))
			end
		end,
	}

	Hunt.promise{
		id = "b14pages.section_ranges_orders_visible_sections",
		area = "SettingsPages",
		text = "When Settings is open, Pages.sectionRanges lists visible sections in SECTIONS order with non-negative heights.",
		source = "Wuber/UI/Settings/Pages.lua:267-298",
		kind = "scenario",
		needs = { phone = "closed", tipsOn = "off" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local P = ctx:mod("UI.Settings.Pages")
			if not (P and P.sectionRanges and P.SECTIONS) then ctx:cannot("no UI.Settings.Pages.sectionRanges") end
			if not ctx.W.UI.OpenSettings then ctx:cannot("no UI.OpenSettings") end
			ctx.W.UI.OpenSettings()
			ctx:advance(0.6)
			local ranges = P.sectionRanges()
			if type(ranges) ~= "table" or #ranges == 0 then
				ctx:fail("Pages.sectionRanges returned no sections while Settings was open.", onScreen(ctx))
			end
			local order = {}
			for i, s in ipairs(P.SECTIONS) do order[s[1]] = i end
			local lastIdx = 0
			for _, r in ipairs(ranges) do
				local idx = order[r.key]
				if not idx or idx <= lastIdx then
					ctx:fail("Pages.sectionRanges returned sections out of SECTIONS order.", tostring(r.key))
				end
				lastIdx = idx
				if r.bottom < r.top then
					ctx:fail("Pages.sectionRanges returned a section with bottom < top.", tostring(r.key))
				end
			end
		end,
	}

	Hunt.promise{
		id = "b14pages.place_para_wraps_long_text_in_narrow_room",
		area = "SettingsPages",
		text = "Settings.Pages placePara wraps a long paragraph into multiple lines and sets its height to fit.",
		source = "Wuber/UI/Settings/Pages.lua:126-148,206-221",
		kind = "scenario",
		check = function(ctx)
			local P = ctx:mod("UI.Settings.Pages")
			if not (P and P.placePara and P.linesFor) then ctx:cannot("no UI.Settings.Pages.placePara") end
			local T = ctx.W.Theme
			local parent = makePanel(ctx, 200, 200)
			local text = "This is a long help paragraph that should wrap across more than one line inside a narrow room."
			local fs = T.Text(parent, "body", "white", "LEFT", "regular")
			fs:SetText(text)
			local e = { fs = fs, parent = parent, x = 0, text = text, pxName = "body" }
			local nextY = P.placePara(e, 10, 120)
			if not (e.lines and e.lines >= 2 and e.h and e.h > 0 and nextY == 10 + e.h) then
				ctx:fail("Pages.placePara did not wrap long text into multiple lines with matching height.",
					"lines=" .. tostring(e.lines) .. " h=" .. tostring(e.h))
			end
		end,
	}
end
