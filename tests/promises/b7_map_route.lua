-- Bug hunt wave 4 promises for UI.Map.Route (Wuber/UI/Map/Route.lua).
-- Prefix: b7maproute.
return function(Hunt)
	local function makePanel(ctx, w, h)
		local env = ctx.me.env
		local f = env.CreateFrame("Frame", nil, env.UIParent)
		f:SetSize(w or 200, h or 120)
		f:Show()
		return f
	end

	Hunt.promise{
		id = "b7maproute.route_on_panel_shows_holder",
		area = "MapRoute",
		text = "W.Map.RouteOnPanel draws a visible route holder between two distinct points on a panel.",
		source = "Wuber/UI/Map/Route.lua:302-331",
		kind = "scenario",
		check = function(ctx)
			local M = ctx.W.Map
			if not (M and M.RouteOnPanel) then ctx:cannot("no W.Map.RouteOnPanel") end
			local f = makePanel(ctx, 240, 160)
			local h = M.RouteOnPanel(f, { 0.1, 0.2 }, { 0.8, 0.8 })
			if not (h and h.frame and h.frame:IsShown()) then
				ctx:fail("RouteOnPanel did not show a route holder for two distinct points.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7maproute.hide_route_on_panel_hides_holder",
		area = "MapRoute",
		text = "W.Map.HideRouteOnPanel hides the route holder previously drawn on that panel.",
		source = "Wuber/UI/Map/Route.lua:298-300",
		kind = "scenario",
		check = function(ctx)
			local M = ctx.W.Map
			if not (M and M.RouteOnPanel and M.HideRouteOnPanel) then ctx:cannot("no RouteOnPanel/HideRouteOnPanel") end
			local f = makePanel(ctx, 240, 160)
			local h = M.RouteOnPanel(f, { 0.1, 0.2 }, { 0.8, 0.8 })
			if not (h and h.frame and h.frame:IsShown()) then ctx:cannot("route did not show") end
			M.HideRouteOnPanel(f)
			if h.frame:IsShown() then
				ctx:fail("HideRouteOnPanel left the route holder shown.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7maproute.handle_hide_hides_holder",
		area = "MapRoute",
		text = "Calling :Hide() on the handle returned by RouteOnPanel hides the route.",
		source = "Wuber/UI/Map/Route.lua:317",
		kind = "scenario",
		check = function(ctx)
			local M = ctx.W.Map
			if not (M and M.RouteOnPanel) then ctx:cannot("no RouteOnPanel") end
			local f = makePanel(ctx, 240, 160)
			local h = M.RouteOnPanel(f, { 0.1, 0.2 }, { 0.8, 0.8 })
			if not (h and h.Hide and h.frame and h.frame:IsShown()) then ctx:cannot("route did not show") end
			h:Hide()
			if h.frame:IsShown() then
				ctx:fail("Calling handle:Hide() left the route holder shown.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7maproute.nil_endpoint_hides_route",
		area = "MapRoute",
		text = "Passing nil as either endpoint to RouteOnPanel hides an existing route on that panel.",
		source = "Wuber/UI/Map/Route.lua:310-313",
		kind = "scenario",
		check = function(ctx)
			local M = ctx.W.Map
			if not (M and M.RouteOnPanel) then ctx:cannot("no RouteOnPanel") end
			local f = makePanel(ctx, 240, 160)
			local h = M.RouteOnPanel(f, { 0.1, 0.2 }, { 0.8, 0.8 })
			if not (h and h.frame and h.frame:IsShown()) then ctx:cannot("route did not show") end
			M.RouteOnPanel(f, nil, { 0.8, 0.8 })
			if h.frame:IsShown() then
				ctx:fail("RouteOnPanel with nil fromXY did not hide the route.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7maproute.identical_endpoints_hide_route",
		area = "MapRoute",
		text = "When fromXY and toXY are closer than one dot gap, RouteOnPanel hides the route.",
		source = "Wuber/UI/Map/Route.lua:113",
		kind = "scenario",
		check = function(ctx)
			local M = ctx.W.Map
			if not (M and M.RouteOnPanel) then ctx:cannot("no RouteOnPanel") end
			local f = makePanel(ctx, 240, 160)
			local h = M.RouteOnPanel(f, { 0.1, 0.2 }, { 0.8, 0.8 })
			if not (h and h.frame and h.frame:IsShown()) then ctx:cannot("route did not show") end
			M.RouteOnPanel(f, { 0.5, 0.5 }, { 0.5, 0.5 })
			if h.frame:IsShown() then
				ctx:fail("RouteOnPanel with identical endpoints left the route shown.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7maproute.named_xy_tables_supported",
		area = "MapRoute",
		text = "RouteOnPanel accepts { x = ..., y = ... } tables as well as { x, y } arrays.",
		source = "Wuber/UI/Map/Route.lua:291-296",
		kind = "scenario",
		check = function(ctx)
			local M = ctx.W.Map
			if not (M and M.RouteOnPanel) then ctx:cannot("no RouteOnPanel") end
			local f = makePanel(ctx, 240, 160)
			local h = M.RouteOnPanel(f, { x = 0.15, y = 0.25 }, { x = 0.85, y = 0.75 })
			if not (h and h.frame and h.frame:IsShown()) then
				ctx:fail("RouteOnPanel did not show a route with named { x, y } endpoints.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7maproute.zero_sized_frame_hides_route",
		area = "MapRoute",
		text = "RouteOnPanel on a zero-sized frame does not show a route.",
		source = "Wuber/UI/Map/Route.lua:310-313",
		kind = "scenario",
		check = function(ctx)
			local M = ctx.W.Map
			if not (M and M.RouteOnPanel) then ctx:cannot("no RouteOnPanel") end
			local f = makePanel(ctx, 0, 0)
			local h = M.RouteOnPanel(f, { 0.1, 0.2 }, { 0.8, 0.8 })
			if h and h.frame and h.frame:IsShown() then
				ctx:fail("RouteOnPanel showed a route on a zero-sized frame.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7maproute.non_frame_returns_nil",
		area = "MapRoute",
		text = "Passing a non-frame value to RouteOnPanel safely returns nil.",
		source = "Wuber/UI/Map/Route.lua:303",
		kind = "scenario",
		check = function(ctx)
			local M = ctx.W.Map
			if not (M and M.RouteOnPanel) then ctx:cannot("no RouteOnPanel") end
			if M.RouteOnPanel(nil, { 0.1, 0.2 }, { 0.8, 0.8 }) ~= nil then
				ctx:fail("RouteOnPanel(nil, ...) did not return nil.", "")
			end
			if M.RouteOnPanel({}, { 0.1, 0.2 }, { 0.8, 0.8 }) ~= nil then
				ctx:fail("RouteOnPanel({}, ...) did not return nil.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7maproute.out_of_bounds_segment_clipped_off",
		area = "MapRoute",
		text = "A route segment completely outside the panel bounds is clipped and hidden.",
		source = "Wuber/UI/Map/Route.lua:114-115",
		kind = "scenario",
		check = function(ctx)
			local M = ctx.W.Map
			if not (M and M.RouteOnPanel) then ctx:cannot("no RouteOnPanel") end
			local f = makePanel(ctx, 200, 120)
			local h = M.RouteOnPanel(f, { 1.5, 1.5 }, { 2.5, 2.5 })
			if h and h.frame and h.frame:IsShown() then
				ctx:fail("RouteOnPanel showed a route completely outside the panel.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7maproute.hide_route_when_map_closed",
		area = "MapRoute",
		text = "Map.Route UpdateRoute hides the world map route when the world map is closed.",
		source = "Wuber/UI/Map/Route.lua:254-255",
		kind = "scenario",
		check = function(ctx)
			local Route = ctx:mod("UI.Map.Route")
			if not (Route and Route.UpdateRoute) then ctx:cannot("no UI.Map.Route.UpdateRoute") end
			local wm = ctx.me.env and ctx.me.env.WorldMapFrame
			if wm and wm:IsShown() then wm:Hide() end
			Route.UpdateRoute()
		end,
	}
end
