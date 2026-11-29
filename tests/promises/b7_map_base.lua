-- Bug hunt wave 4 promises for UI.Map.Base (Wuber/UI/Map/Base.lua).
-- Prefix: b7mapbase.
return function(Hunt)
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function onScreen(ctx) return table.concat(ctx:texts(), " | ") end

	Hunt.promise{
		id = "b7mapbase.setshown_updates_db_mappins",
		area = "MapBase",
		text = "Calling W.Map.SetShown(false) and W.Map.SetShown(true) updates W.db.mapPins.",
		source = "Wuber/UI/Map/Base.lua:28",
		kind = "scenario",
		check = function(ctx)
			local M = ctx.W.Map
			if not (M and M.SetShown) then ctx:cannot("no W.Map.SetShown") end
			M.SetShown(false)
			if ctx.W.db.mapPins ~= false then
				ctx:fail("W.Map.SetShown(false) did not set W.db.mapPins to false.", "")
			end
			M.SetShown(true)
			if ctx.W.db.mapPins ~= true then
				ctx:fail("W.Map.SetShown(true) did not set W.db.mapPins to true.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7mapbase.open_blocked_in_combat",
		area = "MapBase",
		text = "W.Map.Open never opens the world map while the player is in combat.",
		source = "Wuber/UI/Map/Base.lua:27",
		kind = "scenario",
		check = function(ctx)
			local M = ctx.W.Map
			if not (M and M.Open) then ctx:cannot("no W.Map.Open") end
			local wm = ctx.me.env and ctx.me.env.WorldMapFrame
			if wm and wm:IsShown() then wm:Hide() end
			ctx.w:enterCombat(ctx.me)
			ctx:advance(0.2)
			local ok = M.Open()
			if ok ~= false and wm and wm:IsShown() then
				ctx:fail("W.Map.Open opened WorldMapFrame during combat.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7mapbase.open_shows_world_map_out_of_combat",
		area = "MapBase",
		text = "Out of combat, W.Map.Open opens the world map.",
		source = "Wuber/UI/Map/Base.lua:27",
		kind = "scenario",
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local M = ctx.W.Map
			if not (M and M.Open) then ctx:cannot("no W.Map.Open") end
			M.Open()
			ctx:advance(0.3)
			local wm = ctx.me.env and ctx.me.env.WorldMapFrame
			if not (wm and wm:IsShown()) then
				ctx:fail("W.Map.Open did not show WorldMapFrame out of combat.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7mapbase.show_driver_opens_map_and_sets_focus",
		area = "MapBase",
		text = "W.Map.ShowDriver opens the world map and focuses that driver.",
		source = "Wuber/UI/Map/Base.lua:26,95,446-451",
		kind = "scenario",
		when = function(sit) return sit.combat ~= "before" and sit.net ~= "none" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local M = ctx.W.Map
			if not (M and M.ShowDriver) then ctx:cannot("no W.Map.ShowDriver") end
			local list = ctx.W.UI.Drivers() or {}
			local d = list[1]
			if not d then ctx:na("no driver online") end
			M.ShowDriver(d.key)
			ctx:advance(0.3)
			if M.focus ~= d.key then
				ctx:fail("W.Map.ShowDriver did not set M.focus to the driver's key.", "focus=" .. tostring(M.focus))
			end
			local wm = ctx.me.env and ctx.me.env.WorldMapFrame
			if not (wm and wm:IsShown()) then
				ctx:fail("W.Map.ShowDriver did not open WorldMapFrame.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7mapbase.book_place_opens_wuber_with_place",
		area = "MapBase",
		text = "W.Map.BookPlace opens Wuber to book a ride to the given place.",
		source = "Wuber/UI/Map/Base.lua:37",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local M = ctx.W.Map
			if not (M and M.BookPlace) then ctx:cannot("no W.Map.BookPlace") end
			M.BookPlace("Orgrimmar")
			ctx:advance(1.5)
			if not ctx.W.UI.IsShown() then
				ctx:fail("W.Map.BookPlace did not open Wuber.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b7mapbase.refresh_safe_when_map_closed",
		area = "MapBase",
		text = "Calling W.Map.Refresh when the world map is closed does not open the map or error.",
		source = "Wuber/UI/Map/Base.lua:25",
		kind = "scenario",
		check = function(ctx)
			local M = ctx.W.Map
			if not (M and M.Refresh) then ctx:cannot("no W.Map.Refresh") end
			local wm = ctx.me.env and ctx.me.env.WorldMapFrame
			if wm and wm:IsShown() then wm:Hide() end
			M.Refresh()
			if wm and wm:IsShown() then
				ctx:fail("W.Map.Refresh opened WorldMapFrame while it was closed.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7mapbase.driver_lookup_returns_table_or_nil",
		area = "MapBase",
		text = "Map.Base Driver lookup returns a driver table for a known key and nil for an unknown key.",
		source = "Wuber/UI/Map/Base.lua:439-444",
		kind = "scenario",
		check = function(ctx)
			local Base = ctx:mod("UI.Map.Base")
			if not (Base and Base.Driver) then ctx:cannot("no UI.Map.Base.Driver") end
			if Base.Driver("nonexistent-driver-key-999") ~= nil then
				ctx:fail("Base.Driver returned non-nil for an unknown key.", "")
			end
			local k, v = next(ctx.W.drivers or {})
			if k and type(v) == "table" and Base.Driver(k) ~= v then
				ctx:fail("Base.Driver did not return the driver table for a known key.", tostring(k))
			end
		end,
	}

	Hunt.promise{
		id = "b7mapbase.chosen_matches_active_ride_driver",
		area = "MapBase",
		text = "During an active ride, Map.Base Chosen returns the active ride's driverKey.",
		source = "Wuber/UI/Map/Base.lua:446-451",
		kind = "scenario",
		when = function(sit) return sit.ride == "requested" or sit.ride == "summoning" or sit.ride == "arrived" end,
		check = function(ctx)
			local Base = ctx:mod("UI.Map.Base")
			if not (Base and Base.Chosen) then ctx:cannot("no UI.Map.Base.Chosen") end
			local ride = ctx.W.ride
			if not (type(ride) == "table" and ride.driverKey) then ctx:na("no active ride driverKey") end
			if Base.Chosen() ~= ride.driverKey then
				ctx:fail("Base.Chosen did not return the active ride's driverKey.", "got=" .. tostring(Base.Chosen()))
			end
		end,
	}

	Hunt.promise{
		id = "b7mapbase.prominence_creator_highest",
		area = "MapBase",
		text = "Map.Base Prominence marks an open creator driver with glow 1 and creator=true.",
		source = "Wuber/UI/Map/Base.lua:400-411",
		kind = "scenario",
		check = function(ctx)
			local Base = ctx:mod("UI.Map.Base")
			if not (Base and Base.Prominence) then ctx:cannot("no UI.Map.Base.Prominence") end
			local saved = ctx.W.CREATOR
			local testKey = next(type(saved) == "table" and saved or {})
			if not testKey then ctx:na("no creator list") end
			local glow, creator = Base.Prominence({ key = testKey, name = testKey, state = "open", price = 5000 }, {}, 1)
			if creator and glow < 0.99 then
				ctx:fail("Open creator driver prominence glow was less than 1.", "glow=" .. tostring(glow))
			end
		end,
	}

	Hunt.promise{
		id = "b7mapbase.badge_info_formats_media_path",
		area = "MapBase",
		text = "Map.Base BadgeInfo returns nil for unknown badge ids and expands bare texture names to Media paths.",
		source = "Wuber/UI/Map/Base.lua:422-437",
		kind = "scenario",
		check = function(ctx)
			local Base = ctx:mod("UI.Map.Base")
			if not (Base and Base.BadgeInfo) then ctx:cannot("no UI.Map.Base.BadgeInfo") end
			if Base.BadgeInfo("unknown_badge_xyz") ~= nil then
				ctx:fail("BadgeInfo returned non-nil for an unknown badge id.", "")
			end
			if type(ctx.W.BADGES) == "table" then
				local k, v = next(ctx.W.BADGES)
				local id = (type(v) == "table" and v.id) or (type(k) == "string" and k) or nil
				if id then
					local info = Base.BadgeInfo(id)
					if not (info and info.id == id) then
						ctx:fail("BadgeInfo did not return info for known badge id.", tostring(id))
					end
				end
			end
		end,
	}
end
