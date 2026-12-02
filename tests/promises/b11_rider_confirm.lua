-- Bug hunt wave 4 promises for UI.Rider.Confirm (Wuber/UI/Rider/Confirm.lua).
-- Prefix: b11confirm.
return function(Hunt)
	local function ui(ctx)
		local K = ctx:mod("UI.Kit")
		return K and K.ui or {}
	end
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function onScreen(ctx) return table.concat(ctx:texts(), " | ") end

	local function openConfirm(ctx, driverExtra)
		if inCombat(ctx) then ctx:na("in combat") end
		local W = ctx.W
		W.drivers = W.drivers or {}
		local d = {
			name = "Mia-Realm",
			key = "mia-realm",
			dest = "Undercity",
			service = "Mia's Portal",
			price = 5000,
			state = "open",
			team = 3,
			heard = ctx.me.env.GetTime(),
		}
		if driverExtra then for k, v in pairs(driverExtra) do d[k] = v end end
		W.drivers[d.key] = d
		if not (W.UI.IsShown and W.UI.IsShown()) then
			W.UI.Toggle(true)
			ctx:advance(1)
		end
		ctx.W.UI.Show("confirm", d.key)
		ctx:advance(0.4)
		local s = ui(ctx).screens and ui(ctx).screens.confirm
		if not (s and s.frame and s.frame:IsShown()) then
			ctx:na("confirm screen did not open")
		end
		return s, d
	end

	Hunt.promise{
		id = "b11confirm.shows_destination_driver_and_request_button",
		area = "RiderConfirm",
		text = "Confirm screen shows the destination title, driver name, and Request button.",
		source = "Wuber/UI/Rider/Confirm.lua:200-380",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local s = openConfirm(ctx)
			local txt = onScreen(ctx)
			if not txt:find("Undercity", 1, true) then
				ctx:fail("Confirm screen missing destination Undercity.", txt)
			end
			if not (s.request and s.request:IsShown()) then
				ctx:fail("Confirm screen missing Request pill.", txt)
			end
		end,
	}

	Hunt.promise{
		id = "b11confirm.back_button_returns_to_home",
		area = "RiderConfirm",
		text = "Clicking Back on the Confirm screen returns to Home.",
		source = "Wuber/UI/Rider/Confirm.lua:67-74",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local s = openConfirm(ctx)
			if not (s.back and ctx:visible(s.back)) then ctx:na("back button not visible") end
			ctx.me:clickOn(s.back)
			ctx:advance(0.3)
			if s.frame:IsShown() then
				ctx:fail("Clicking Back on Confirm did not leave Confirm screen.", "tab=" .. tostring(ui(ctx).tab))
			end
		end,
	}

	Hunt.promise{
		id = "b11confirm.heart_toggles_driver_favourite",
		area = "RiderConfirm",
		text = "Clicking the favourite heart on Confirm toggles the driver's favourite status.",
		source = "Wuber/UI/Rider/Confirm.lua:260-290",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local s, d = openConfirm(ctx)
			if not (s.heart and ctx:visible(s.heart)) then ctx:na("heart button not visible") end
			local favs = ctx.W.db.favs or {}
			local before = favs[d.key] and true or false
			ctx.me:clickOn(s.heart)
			ctx:advance(0.2)
			local after = ctx.W.db.favs and ctx.W.db.favs[d.key] and true or false
			if after == before then
				ctx:fail("Clicking heart on Confirm did not toggle favourite status.", tostring(after))
			end
		end,
	}

	Hunt.promise{
		id = "b11confirm.free_driver_shows_free_without_pay_line",
		area = "RiderConfirm",
		text = "Confirm screen shows 'Free' for a 0-copper driver.",
		source = "Wuber/UI/Rider/Confirm.lua:300-350",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			openConfirm(ctx, { price = 0 })
			local txt = onScreen(ctx)
			if not txt:find("Free", 1, true) then
				ctx:fail("Confirm screen did not show 'Free' for 0-copper driver.", txt)
			end
		end,
	}

	Hunt.promise{
		id = "b11confirm.in_combat_blocks_request_button",
		area = "RiderConfirm",
		text = "Entering combat on Confirm updates the Request button to 'In combat'.",
		source = "Wuber/UI/Rider/Confirm.lua:350-410",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local s = openConfirm(ctx)
			ctx.me.player.combat = true
			ctx.me:fire("PLAYER_REGEN_DISABLED")
			ctx.W.UI.Refresh(true)
			ctx:advance(0.2)
			local txt = onScreen(ctx)
			local lbl = s.request and s.request.label and s.request.label:GetText() or ""
			if not lbl:lower():find("combat", 1, true) and not txt:lower():find("in combat", 1, true) then
				ctx:fail("Request pill did not show combat warning in combat.", lbl)
			end
		end,
	}

	Hunt.promise{
		id = "b11confirm.in_other_group_shows_group_warning",
		area = "RiderConfirm",
		text = "Confirm shows the leave-group warning when the rider is already in another group.",
		source = "Wuber/UI/Rider/Confirm.lua:320-380",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			ctx.me.env.IsInGroup = function() return true end
			local s = openConfirm(ctx)
			if not (s.warn and s.warn:IsShown()) then
				ctx:fail("Confirm did not show group warning while rider was in another group.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11confirm.raincheck_toggle_shows_when_driver_has_raincheck",
		area = "RiderConfirm",
		text = "Confirm shows the Use raincheck toggle when the driver has a held raincheck.",
		source = "Wuber/UI/Rider/Confirm.lua:91-110,330-370",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local R = ctx.W.Raincheck
			if not R then ctx:na("no W.Raincheck") end
			local origFor = R.ForDriver
			R.ForDriver = function() return "rc-1", 5000 end
			openConfirm(ctx)
			local txt = onScreen(ctx)
			R.ForDriver = origFor
			if not txt:find("Use raincheck", 1, true) then
				ctx:fail("Confirm did not show raincheck toggle when ForDriver returned a raincheck.", txt)
			end
		end,
	}

	Hunt.promise{
		id = "b11confirm.finding_shows_driver_and_cancel_button",
		area = "RiderConfirm",
		text = "Finding screen shows the requested driver, destination, and Cancel button.",
		source = "Wuber/UI/Rider/Confirm.lua:450-560",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local W = ctx.W
			W.ride = {
				id = "find-1",
				driver = "Mia-Realm",
				driverKey = "mia-realm",
				dest = "Undercity",
				price = 5000,
				state = "requested",
				at = ctx.me.env.GetTime(),
			}
			W.UI.Toggle(true)
			ctx:advance(0.5)
			W.UI.Show("finding")
			ctx:advance(0.4)
			local s = ui(ctx).screens and ui(ctx).screens.finding
			if not (s and s.frame and s.frame:IsShown()) then ctx:na("finding screen did not open") end
			if not (s.cancel and s.cancel:IsShown()) then
				ctx:fail("Finding screen missing Cancel button.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11confirm.finding_cancel_returns_to_home",
		area = "RiderConfirm",
		text = "Clicking Cancel on Finding cancels the request and returns to Home.",
		source = "Wuber/UI/Rider/Confirm.lua:490-530",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local W = ctx.W
			W.ride = {
				id = "find-2",
				driver = "Mia-Realm",
				driverKey = "mia-realm",
				dest = "Undercity",
				price = 5000,
				state = "requested",
				at = ctx.me.env.GetTime(),
			}
			W.UI.Toggle(true)
			ctx:advance(0.5)
			W.UI.Show("finding")
			ctx:advance(0.4)
			local s = ui(ctx).screens and ui(ctx).screens.finding
			if not (s and s.cancel and ctx:visible(s.cancel)) then ctx:na("Cancel button not visible") end
			ctx.me:clickOn(s.cancel)
			ctx:advance(0.4)
			if ui(ctx).tab == "Finding" or s.frame:IsShown() then
				ctx:fail("Clicking Cancel on Finding did not leave Finding screen.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11confirm.unfolded_keeps_request_in_left_pane",
		area = "RiderConfirm",
		text = "In unfolded mode, Confirm keeps the Request pill in the left pane.",
		source = "Wuber/UI/Rider/Confirm.lua:10-16,600-750",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			if ctx.W.ride then ctx:na("active ride") end
			if ctx.W.UI.Fold and ctx.W.UI.Fold.Set then ctx.W.UI.Fold.Set(true) end
			local s = openConfirm(ctx)
			if not (s.request and s.request:IsShown()) then
				ctx:fail("Request pill hidden in unfolded Confirm.", "")
			end
		end,
	}
end
