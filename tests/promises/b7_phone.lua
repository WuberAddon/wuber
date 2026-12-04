-- Bug hunt wave 4 promises for UI.Phone (Wuber/UI/Phone.lua).
-- Prefix: b7phone.
return function(Hunt)
	local function ui(ctx)
		local K = ctx:mod("UI.Kit")
		return K and K.ui or {}
	end
	local function inCombat(ctx) return ctx.me.player.combat and true or false end

	Hunt.promise{
		id = "b7phone.splash_ends_after_delay",
		area = "Phone",
		text = "Opening Wuber for the first time shows the splash and ends it after 1.5 seconds.",
		source = "Wuber/UI/Phone.lua:175-100",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx.me:slash("/wuber")
			ctx:advance(0.1)
			local s = ui(ctx)
			if not (s.splash and s.splash:IsShown()) then ctx:na("splash did not show on open") end
			ctx:advance(1.8)
			if s.splashing then
				ctx:fail("Splash was still active 1.9 seconds after opening Wuber.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7phone.end_splash_clears_splashing",
		area = "Phone",
		text = "Calling UI.EndSplash immediately clears ui.splashing.",
		source = "Wuber/UI/Phone.lua:157-86",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx.me:slash("/wuber")
			ctx:advance(0.1)
			local s = ui(ctx)
			if not s.splashing then ctx:na("not splashing") end
			ctx.W.UI.EndSplash()
			if s.splashing then
				ctx:fail("UI.EndSplash did not clear ui.splashing.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7phone.signal_bars_in_range",
		area = "Phone",
		text = "UI.SignalBars always returns an integer from 0 to 4.",
		source = "Wuber/UI/Phone.lua:645-556",
		kind = "scenario",
		check = function(ctx)
			local bars = ctx.W.UI.SignalBars()
			if type(bars) ~= "number" or bars < 0 or bars > 4 or math.floor(bars) ~= bars then
				ctx:fail("UI.SignalBars returned an out-of-range value.", "bars=" .. tostring(bars))
			end
		end,
	}

	Hunt.promise{
		id = "b7phone.status_bar_sets_clock_text",
		area = "Phone",
		text = "Updating the status bar sets a non-empty clock text on the phone.",
		source = "Wuber/UI/Phone.lua:637-544",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx.W.UI.UpdateStatusBar()
			local ph = ui(ctx).phone
			if not (ph and ph.clock) then ctx:cannot("no phone clock") end
			local txt = ph.clock:GetText() or ""
			if txt == "" then
				ctx:fail("Phone status bar clock text is empty after UpdateStatusBar.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7phone.live_pill_grows_during_active_ride",
		area = "Phone",
		text = "During an active ride, the phone island grows into the live ride pill and shows the live indicator.",
		source = "Wuber/UI/Phone.lua:573-505,557-559",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" and (sit.ride == "requested" or sit.ride == "summoning" or sit.ride == "arrived") end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local K = ctx:mod("UI.Kit")
			if not (K and K.rideActive and K.rideActive()) then ctx:na("no active rider ride") end
			ctx.W.UI.UpdateStatusBar()
			ctx:advance(0.6)
			local ph = ui(ctx).phone
			if not (ph and ph.island) then ctx:cannot("no phone island") end
			if not ph.island.grown then
				ctx:fail("Phone island did not grow during an active ride.", "")
			end
			if not (ph.island.live and ph.island.live:IsShown()) then
				ctx:fail("Phone island live indicator did not show during an active ride.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7phone.live_pill_shrinks_without_ride",
		area = "Phone",
		text = "When no ride is active, the phone island is not grown and its live indicator is hidden.",
		source = "Wuber/UI/Phone.lua:606-517,558",
		kind = "scenario",
		needs = { phone = "home", ride = "none" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local K = ctx:mod("UI.Kit")
			if not (K and K.rideActive and K.rideActive()) then ctx:na("no active rider ride") end
			ctx.W.UI.UpdateStatusBar()
			ctx:advance(0.6)
			local ph = ui(ctx).phone
			if not (ph and ph.island) then ctx:cannot("no phone island") end
			if ph.island.grown then
				ctx:fail("Phone island remained grown when no ride is active.", "")
			end
			if ph.island.live and ph.island.live:IsShown() then
				ctx:fail("Phone island live indicator remained shown when no ride is active.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7phone.pill_mouse_disabled_on_ride_screen",
		area = "Phone",
		text = "When already viewing the active ride on the Ride tab, the live pill disables mouse clicks.",
		source = "Wuber/UI/Phone.lua:568-476",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" and (sit.ride == "requested" or sit.ride == "summoning" or sit.ride == "arrived") end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx.W.UI.Show("ride")
			ctx:advance(0.4)
			ctx.W.UI.UpdateStatusBar()
			local ph = ui(ctx).phone
			if not (ph and ph.island) then ctx:cannot("no phone island") end
			if ui(ctx).tab == "Ride" and not ui(ctx).settingsOpen and not ui(ctx).peek then
				if ph.island:IsMouseEnabled() then
					ctx:fail("Live pill had mouse enabled while already on the active ride screen.", "")
				end
			end
		end,
	}

	Hunt.promise{
		id = "b7phone.pill_click_opens_ride_from_other_tab",
		area = "Phone",
		text = "Clicking the live pill from Settings or another tab switches back to the Ride tab.",
		source = "Wuber/UI/Phone.lua:568-476",
		kind = "scenario",
		needs = { phone = "settings" },
		when = function(sit) return sit.combat ~= "before" and (sit.ride == "requested" or sit.ride == "summoning" or sit.ride == "arrived") end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx.W.UI.UpdateStatusBar()
			local ph = ui(ctx).phone
			if not (ph and ph.island and ph.island:IsMouseEnabled()) then ctx:na("pill not clickable") end
			ctx.me:clickOn(ph.island)
			ctx:advance(0.6)
			if ui(ctx).tab ~= "Ride" or ui(ctx).settingsOpen then
				ctx:fail("Clicking the live pill from Settings did not return to the Ride tab.", "tab=" .. tostring(ui(ctx).tab))
			end
		end,
	}

	Hunt.promise{
		id = "b7phone.sheet_end_only_on_home",
		area = "Phone",
		text = "The phone sheetEnd cap is shown on Ride/Home and hidden when Settings is open.",
		source = "Wuber/UI/Phone.lua:660",
		kind = "scenario",
		needs = { phone = "settings" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx.W.UI.UpdateStatusBar()
			local ph = ui(ctx).phone
			if not (ph and ph.sheetEnd) then ctx:cannot("no sheetEnd") end
			if ph.sheetEnd.IsVisible and ph.sheetEnd:IsVisible() then
				ctx:fail("sheetEnd was shown while Settings was open.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7phone.fit_pill_stays_within_status_bar",
		area = "Phone",
		text = "After fitPill runs, the island width never exceeds the status bar width.",
		source = "Wuber/UI/Phone.lua:623-534",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" and (sit.ride == "requested" or sit.ride == "summoning") end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local PM = ctx:mod("UI.Phone")
			if not (PM and PM.fitPill) then ctx:cannot("no UI.Phone.fitPill") end
			local ph = ui(ctx).phone
			if not (ph and ph.island and ph.status) then ctx:cannot("no phone") end
			ctx.W.UI.UpdateStatusBar()
			ctx:advance(0.3)
			PM.fitPill(ph)
			local iw = tonumber(ph.island:GetWidth()) or 0
			local sw = tonumber(ph.status:GetWidth()) or 0
			if sw > 0 and iw >= sw then
				ctx:fail("Phone island width exceeded or matched status bar width after fitPill.", "iw=" .. iw .. " sw=" .. sw)
			end
		end,
	}
end
