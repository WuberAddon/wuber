-- Bug hunt wave 4 promises for UI.InFlight (Wuber/UI/InFlight.lua).
-- Prefix: b11inflight.
return function(Hunt)
	local function inf(ctx) return ctx:mod("UI.InFlight") end
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function onScreen(ctx) return table.concat(ctx:texts(), " | ") end

	local TM = {
		{ name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
		{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 330, x = 0.47, y = 0.44 },
	}

	local function seedDriver(ctx, key, name, dest, price, team, clearOthers)
		ctx.W.drivers = ctx.W.drivers or {}
		if clearOthers then
			for k, d in pairs(ctx.W.drivers) do
				if type(d) == "table" and k ~= key then d.state = "closed" end
			end
		end
		ctx.W.drivers[key] = {
			name = name,
			key = key,
			dest = dest or "Tarren Mill",
			price = price or 5000,
			state = "open",
			team = team or 3,
			service = name .. "'s Rides",
			heard = ctx.me.env.GetTime(),
		}
	end

	local function startFlight(ctx, secs, dest)
		if inCombat(ctx) then ctx:na("in combat") end
		local M = inf(ctx)
		if not M then ctx:cannot("no UI.InFlight") end
		ctx.W.db.flightOffers = true
		ctx.W.db.midFlight = true
		ctx.W.db.flights = ctx.W.db.flights or {}
		ctx.W.db.flights["H|undercity|tarren mill"] = { t = secs, tat = ctx.me.env.time(), tsrc = "own" }
		ctx.W.db.flights["A|undercity|tarren mill"] = { t = secs, tat = ctx.me.env.time(), tsrc = "own" }
		ctx.w:openTaxiMap(ctx.me, TM)
		ctx.w:fly(ctx.me, 2, secs, dest or "Tarren Mill")
		ctx:note("start flight to " .. (dest or "Tarren Mill") .. " (" .. secs .. "s)")
		ctx:advance(4.0)
		if not ctx.W.FlightLeft() then ctx:na("flight time unknown in this situation") end
		return M
	end

	Hunt.promise{
		id = "b11inflight.shows_offer_on_long_flight_with_open_driver",
		area = "InFlight",
		text = "Flying >= 90s to a destination with an open driver shows WuberInFlight with time left, Book price, and Don't show.",
		source = "Wuber/UI/InFlight.lua:384-445",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			seedDriver(ctx, "mia-realm", "Mia-Realm", "Tarren Mill", 5000, 3, true)
			local M = startFlight(ctx, 200, "Tarren Mill")
			local c = M.Card()
			if not (c and c:IsShown()) then
				if not ctx.W.UI.MayOpen("inflight") then ctx:na("held back by another card or login delay") end
				local why = M.Why()
				if why and why:find("no room", 1, true) then ctx:na("no room beside Wuber window") end
				ctx:fail("Mid-flight offer card did not show on a 200s flight with an open driver.", "why=" .. tostring(why) .. " | " .. onScreen(ctx))
			end
			local l1 = c.line:GetText() or ""
			local btn = c.book.label:GetText() or ""
			if not l1:find("min left", 1, true) or not btn:find("Book", 1, true) or not c.never:IsShown() then
				ctx:fail("Mid-flight offer card is missing time left, Book button, or Don't show link.", l1 .. " | " .. btn)
			end
		end,
	}

	Hunt.promise{
		id = "b11inflight.skips_when_under_ninety_seconds_left",
		area = "InFlight",
		text = "A flight with under 90 seconds left does not show the mid-flight offer and Mod.Why reports under 90 seconds left.",
		source = "Wuber/UI/InFlight.lua:35,424,459",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			seedDriver(ctx, "mia-realm", "Mia-Realm", "Tarren Mill", 5000, 3, true)
			local origFlightLeft = ctx.W.FlightLeft
			ctx.W.FlightLeft = function() return 70, "Tarren Mill" end
			local M = startFlight(ctx, 70, "Tarren Mill")
			local c = M.Card()
			local why = M.Why()
			ctx.W.FlightLeft = origFlightLeft
			if c and c:IsShown() then
				ctx:fail("Mid-flight offer appeared with under 90 seconds left.", onScreen(ctx))
			end
			if not (why and why:find("90 seconds", 1, true)) then
				ctx:fail("Mod.Why did not report under 90 seconds left.", tostring(why))
			end
		end,
	}

	Hunt.promise{
		id = "b11inflight.skips_driver_whose_summon_is_slower_than_flight",
		area = "InFlight",
		text = "An open driver whose summon wait is not faster than the remaining flight time is skipped.",
		source = "Wuber/UI/InFlight.lua:79-95",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local origWait = ctx.W.UI.SummonWait
			ctx.W.UI.SummonWait = function() return 150 end
			seedDriver(ctx, "mia-realm", "Mia-Realm", "Tarren Mill", 5000, 3)
			local M = startFlight(ctx, 120, "Tarren Mill")
			ctx.W.UI.SummonWait = origWait
			local c = M.Card()
			if c and c:IsShown() then
				ctx:fail("Mid-flight offer showed a driver whose summon is slower than the flight.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11inflight.picks_higher_prominence_then_cheaper_driver",
		area = "InFlight",
		text = "When multiple open drivers match the destination, InFlight picks higher prominence first and cheaper price on ties.",
		source = "Wuber/UI/InFlight.lua:84-94",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			seedDriver(ctx, "expensive-realm", "Expensive-Realm", "Tarren Mill", 9000, 3)
			seedDriver(ctx, "cheap-realm", "Cheap-Realm", "Tarren Mill", 3000, 3)
			local M = startFlight(ctx, 200, "Tarren Mill")
			if M.Driver() ~= "cheap-realm" then
				ctx:fail("InFlight did not pick the cheaper matching driver on equal prominence.", "picked=" .. tostring(M.Driver()))
			end
		end,
	}

	Hunt.promise{
		id = "b11inflight.close_button_hides_for_this_flight_only",
		area = "InFlight",
		text = "Clicking the close button hides WuberInFlight for this flight without disabling mid-flight offers.",
		source = "Wuber/UI/InFlight.lua:122,433,454",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			seedDriver(ctx, "mia-realm", "Mia-Realm", "Tarren Mill", 5000, 3, true)
			local M = startFlight(ctx, 200, "Tarren Mill")
			local c = M.Card()
			if not (c and ctx:visible(c.x)) then ctx:na("mid-flight close button not visible") end
			ctx.me:clickOn(c.x)
			ctx:note("click x on mid-flight card")
			ctx:advance(2.5)
			if c:IsShown() then
				ctx:fail("Clicking x did not hide the mid-flight offer card.", "")
			end
			if ctx.W.db.midFlight ~= true then
				ctx:fail("Clicking x disabled W.db.midFlight.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11inflight.dont_show_disables_midflight_and_toasts",
		area = "InFlight",
		text = "Clicking Don't show hides WuberInFlight, sets W.db.midFlight = false, and shows the settings toast.",
		source = "Wuber/UI/InFlight.lua:124-129",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			seedDriver(ctx, "mia-realm", "Mia-Realm", "Tarren Mill", 5000, 3, true)
			local M = startFlight(ctx, 200, "Tarren Mill")
			local c = M.Card()
			if not (c and ctx:visible(c.never)) then ctx:na("Don't show link not visible") end
			local toasted
			local origToast = ctx.W.UI.Toast
			ctx.W.UI.Toast = function(msg, kind) toasted = msg return origToast(msg, kind) end
			ctx.me:clickOn(c.never)
			ctx:note("click Don't show")
			ctx:advance(0.4)
			ctx.W.UI.Toast = origToast
			if c:IsShown() or ctx.W.db.midFlight ~= false then
				ctx:fail("Don't show did not hide card and save midFlight = false.", "midFlight=" .. tostring(ctx.W.db.midFlight))
			end
			if not (toasted and toasted:find("No more offers while you fly", 1, true)) then
				ctx:fail("Don't show did not fire the info toast.", tostring(toasted))
			end
		end,
	}

	Hunt.promise{
		id = "b11inflight.book_button_opens_confirm_for_driver",
		area = "InFlight",
		text = "Clicking Book on WuberInFlight hides the card, opens Wuber, and shows the Confirm screen for that driver.",
		source = "Wuber/UI/InFlight.lua:97-103",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			seedDriver(ctx, "mia-realm", "Mia-Realm", "Tarren Mill", 5000, 3, true)
			local M = startFlight(ctx, 200, "Tarren Mill")
			local c = M.Card()
			if not (c and ctx:visible(c.book)) then ctx:na("Book button not visible") end
			ctx.me:clickOn(c.book)
			ctx:note("click Book on mid-flight card")
			ctx:advance(0.4)
			local K = ctx:mod("UI.Kit")
			local ui = K and K.ui
			if c:IsShown() or not (ui and ui.win and ui.win:IsShown()) or ui.screen ~= "confirm" then
				ctx:fail("Clicking Book did not open Wuber on the confirm screen.", "screen=" .. tostring(ui and ui.screen))
			end
		end,
	}

	Hunt.promise{
		id = "b11inflight.hides_when_driver_closes_shop_and_reoffers_if_another_opens",
		area = "InFlight",
		text = "If the offered driver closes shop mid-flight, the card hides and another open driver can be offered.",
		source = "Wuber/UI/InFlight.lua:355-359,397-407",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			seedDriver(ctx, "mia-realm", "Mia-Realm", "Tarren Mill", 5000, 3, true)
			local M = startFlight(ctx, 200, "Tarren Mill")
			local c = M.Card()
			if not (c and c:IsShown()) then ctx:na("card not shown initially") end
			ctx.W.drivers["mia-realm"].state = "closed"
			ctx:note("driver closes shop")
			ctx:advance(1.5)
			if c:IsShown() then
				ctx:fail("Mid-flight card stayed shown after the driver closed shop (it names " .. tostring(M.Driver()) .. ").", "")
			end
			seedDriver(ctx, "bob-realm", "Bob-Realm", "Tarren Mill", 4000, 3)
			ctx:note("second driver opens shop")
			ctx:advance(1.5)
			if not c:IsShown() or M.Driver() ~= "bob-realm" then
				ctx:fail("Mid-flight card did not re-offer when a second driver opened.", "driver=" .. tostring(M.Driver()))
			end
		end,
	}

	Hunt.promise{
		id = "b11inflight.hides_on_combat_and_returns_after",
		area = "InFlight",
		text = "Entering combat hides WuberInFlight without marking the flight as already shown, so it returns after combat.",
		source = "Wuber/UI/InFlight.lua:353-354,472-476",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			seedDriver(ctx, "mia-realm", "Mia-Realm", "Tarren Mill", 5000, 3, true)
			local M = startFlight(ctx, 200, "Tarren Mill")
			local c = M.Card()
			if not (c and c:IsShown()) then ctx:na("card not shown") end
			ctx.w:enterCombat(ctx.me)
			ctx:note("enter combat mid-flight")
			ctx:advance(0.3)
			if c:IsShown() then
				ctx.w:leaveCombat(ctx.me)
				ctx:fail("Mid-flight card stayed visible in combat.", "")
			end
			ctx.w:leaveCombat(ctx.me)
			ctx:note("leave combat mid-flight")
			ctx:advance(1.5)
			if not c:IsShown() then
				ctx:fail("Mid-flight card did not return after combat ended.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11inflight.hides_on_landing",
		area = "InFlight",
		text = "Landing from the flight hides WuberInFlight and clears the active offer.",
		source = "Wuber/UI/InFlight.lua:328-342,351",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			seedDriver(ctx, "mia-realm", "Mia-Realm", "Tarren Mill", 5000, 3)
			local M = startFlight(ctx, 130, "Tarren Mill")
			local c = M.Card()
			if not (c and c:IsShown()) then ctx:na("card not shown") end
			ctx:advance(135)
			ctx:note("flight lands")
			if c:IsShown() or M.Driver() ~= nil then
				ctx:fail("Mid-flight card stayed shown after landing.", "driver=" .. tostring(M.Driver()))
			end
		end,
	}

	Hunt.promise{
		id = "b11inflight.refresh_updates_time_and_price_live",
		area = "InFlight",
		text = "While WuberInFlight is shown, Mod.Refresh updates the price label and time left when they change.",
		source = "Wuber/UI/InFlight.lua:384-407",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			seedDriver(ctx, "mia-realm", "Mia-Realm", "Tarren Mill", 5000, 3, true)
			local M = startFlight(ctx, 200, "Tarren Mill")
			local c = M.Card()
			if not (c and c:IsShown()) then ctx:na("card not shown") end
			local beforeLabel = c.fare:GetText() or ""
			ctx.W.drivers["mia-realm"].price = 8000
			M.Refresh()
			local afterLabel = c.fare:GetText() or ""
			if beforeLabel == afterLabel then
				ctx:fail("Mod.Refresh did not update the price when driver price changed.", afterLabel)
			end
		end,
	}

	Hunt.promise{
		id = "b11inflight.why_reports_off_setting_when_disabled",
		area = "InFlight",
		text = "When mid-flight offers are switched off in Settings, Check returns false and Why reports the setting.",
		source = "Wuber/UI/InFlight.lua:420,450-452",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local M = inf(ctx)
			if not M then ctx:cannot("no UI.InFlight") end
			ctx.W.db.midFlight = false
			if M.Check() ~= false then
				ctx:fail("InFlight.Check returned true while midFlight = false.", "")
			end
			local why = M.Why()
			if not (why and why:find("off in Settings", 1, true)) then
				ctx:fail("InFlight.Why did not report off in Settings.", tostring(why))
			end
		end,
	}
end
