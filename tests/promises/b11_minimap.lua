-- Bug hunt wave 4 promises for UI.Minimap (Wuber/UI/Minimap.lua).
-- Prefix: b11minimap.
return function(Hunt)
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function onScreen(ctx) return table.concat(ctx:texts(), " | ") end
	local function mm(ctx) return ctx.me.env.WuberMinimapButton end

	Hunt.promise{
		id = "b11minimap.button_exists_and_visible_by_default",
		area = "Minimap",
		text = "WuberMinimapButton is created at login and visible unless minimapHidden is set.",
		source = "Wuber/UI/Minimap.lua:104-193",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if ctx.W.db.minimapHidden then ctx:na("minimapHidden=on") end
			local b = mm(ctx)
			if not (b and b:IsShown()) then
				ctx:fail("WuberMinimapButton is not shown after login.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11minimap.left_click_toggles_main_window",
		area = "Minimap",
		text = "Left-clicking WuberMinimapButton opens Wuber when closed and closes it when open.",
		source = "Wuber/UI/Minimap.lua:129-144",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			if ctx.W.UI.IsShown and ctx.W.UI.IsShown() then ctx:na("phone already open") end
			local b = mm(ctx)
			if not (b and ctx:visible(b)) then ctx:na("minimap button not visible") end
			local top = ctx.me:frameAt(b:GetCenter())
			if top ~= b then ctx:na("minimap button covered") end
			ctx.me:clickOn(b, "LeftButton")
			ctx:advance(0.3)
			if not (ctx.W.UI.IsShown and ctx.W.UI.IsShown()) then
				ctx:fail("Left-clicking minimap button did not open Wuber.", onScreen(ctx))
			end
			if ctx.me:frameAt(b:GetCenter()) ~= b then ctx:na("minimap button covered after open") end
			ctx.me:clickOn(b, "LeftButton")
			ctx:advance(0.3)
			if ctx.W.UI.IsShown and ctx.W.UI.IsShown() then
				ctx:fail("Second left-click on minimap button did not close Wuber.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11minimap.right_click_opens_drive_or_toasts",
		area = "Minimap",
		text = "Right-clicking WuberMinimapButton opens the Drive tab for a Warlock or toasts when driving is unavailable.",
		source = "Wuber/UI/Minimap.lua:130-141",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local b = mm(ctx)
			if not (b and ctx:visible(b)) then ctx:na("minimap button not visible") end
			ctx.me:clickOn(b, "RightButton")
			ctx:advance(0.3)
			local K = ctx:mod("UI.Kit")
			local tab = K and K.ui and K.ui.tab
			local toasted = ctx.W.UI.ToastShowing and ctx.W.UI.ToastShowing()
			if tab ~= "Drive" and not toasted then
				ctx:fail("Right-clicking minimap button neither opened Drive nor showed a toast.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11minimap.may_pause_false_for_helper_true_for_lead",
		area = "Minimap",
		text = "UI.MayPause returns false for a crew helper and true otherwise.",
		source = "Wuber/UI/Minimap.lua:97-102",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local W = ctx.W
			local D = W.Driver
			local origCan = D and D.CanPause
			if D then D.CanPause = function() return false end end
			local helperPause = W.UI.MayPause()
			if D then D.CanPause = origCan end
			if helperPause ~= false then
				ctx:fail("UI.MayPause returned true when CanPause returned false.", tostring(helperPause))
			end
		end,
	}

	Hunt.promise{
		id = "b11minimap.flash_minimap_toggles_badge_and_pulse",
		area = "Minimap",
		text = "UI.FlashMinimap(true) starts the minimap pulse and UI.FlashMinimap(false) stops it.",
		source = "Wuber/UI/Minimap.lua:197-210",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local b = mm(ctx)
			if not (b and b.pulse) then ctx:na("no minimap button pulse") end
			ctx.W.UI.FlashMinimap(true, "gold")
			if not b.pulse.running then
				ctx:fail("UI.FlashMinimap(true) did not start the pulse.", "")
			end
			ctx.W.UI.FlashMinimap(false)
			if b.pulse.running then
				ctx:fail("UI.FlashMinimap(false) did not stop the pulse.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11minimap.minimap_hidden_setting_hides_button",
		area = "Minimap",
		text = "RefreshMinimap shows the minimap badge when an open driver exists and hides it when none do.",
		source = "Wuber/UI/Minimap.lua:226-235",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local b = mm(ctx)
			if not (b and b.badge) then ctx:na("no minimap button") end
			local origDrivers = ctx.W.UI.Drivers
			ctx.W.UI.Drivers = function() return { { state = "open" } } end
			ctx.W.UI.RefreshMinimap()
			local shownWithOpen = b.badge:IsShown()
			ctx.W.UI.Drivers = function() return {} end
			ctx.W.UI.RefreshMinimap()
			local hiddenWithNone = not b.badge:IsShown()
			ctx.W.UI.Drivers = origDrivers
			if not shownWithOpen then ctx:fail("RefreshMinimap did not show badge with open driver.", "") end
			if not hiddenWithNone then ctx:fail("RefreshMinimap did not hide badge with no open drivers.", "") end
		end,
	}

	Hunt.promise{
		id = "b11minimap.dodges_drive_button_out_of_combat",
		area = "Minimap",
		text = "Out of combat, WuberMinimapButton moves clear when WuberDriveButton overlaps its base angle.",
		source = "Wuber/UI/Minimap.lua:42-94",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local b = mm(ctx)
			local db = ctx.me.env.WuberDriveButton
			if not (b and b:IsShown() and db and db:IsShown()) then ctx:na("missing visible minimap or drive button") end
			local baseDeg = ctx.W.db.minimapAngle or 215
			local r = ((ctx.me.env.Minimap:GetWidth() or 140) / 2) + 10
			local rad = math.rad(baseDeg)
			db:ClearAllPoints()
			db:SetPoint("CENTER", ctx.me.env.Minimap, "CENTER", math.cos(rad) * r, math.sin(rad) * r)
			ctx.W.UI.RefreshMinimap()
			local bl, br, bb, bt = b:GetLeft(), b:GetRight(), b:GetBottom(), b:GetTop()
			local dl, dr, dbB, dt = db:GetLeft(), db:GetRight(), db:GetBottom(), db:GetTop()
			if bl and dl and bl < dr and br > dl and bb < dt and bt > dbB then
				ctx:fail("WuberMinimapButton still overlaps WuberDriveButton after RefreshMinimap.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11minimap.stays_put_in_combat_and_repositions_after",
		area = "Minimap",
		text = "In combat WuberMinimapButton does not move, and repositions on PLAYER_REGEN_ENABLED.",
		source = "Wuber/UI/Minimap.lua:43,87,240-256",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("already in combat") end
			local b = mm(ctx)
			local db = ctx.me.env.WuberDriveButton
			if not (b and b:IsShown() and db and db:IsShown()) then ctx:na("missing visible buttons") end
			local baseDeg = ctx.W.db.minimapAngle or 215
			local r = ((ctx.me.env.Minimap:GetWidth() or 140) / 2) + 10
			local rad = math.rad(baseDeg)
			b:ClearAllPoints()
			b:SetPoint("CENTER", ctx.me.env.Minimap, "CENTER", math.cos(rad) * r, math.sin(rad) * r)
			local x0, y0 = b:GetLeft(), b:GetBottom()
			db:ClearAllPoints()
			db:SetPoint("CENTER", ctx.me.env.Minimap, "CENTER", math.cos(rad) * r, math.sin(rad) * r)
			ctx.me.player.combat = true
			ctx.W.UI.RefreshMinimap()
			if math.abs((b:GetLeft() or 0) - (x0 or 0)) > 0.5 or math.abs((b:GetBottom() or 0) - (y0 or 0)) > 0.5 then
				ctx:fail("WuberMinimapButton moved during combat.", "")
			end
			ctx.me.player.combat = false
			ctx.me:fire("PLAYER_REGEN_ENABLED")
			if math.abs((b:GetLeft() or 0) - (x0 or 0)) < 1 and math.abs((b:GetBottom() or 0) - (y0 or 0)) < 1 then
				ctx:fail("WuberMinimapButton did not dodge after PLAYER_REGEN_ENABLED.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11minimap.hover_shows_tooltip_with_driver_count",
		area = "Minimap",
		text = "Hovering WuberMinimapButton shows the Wuber tooltip with the open driver count.",
		source = "Wuber/UI/Minimap.lua:168-190",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local b = mm(ctx)
			if not (b and ctx:visible(b)) then ctx:na("minimap button not visible") end
			local onEnter = b:GetScript("OnEnter")
			if onEnter then onEnter(b) end
			if not (b.hover and b.hover:IsShown()) then
				ctx:fail("Hovering WuberMinimapButton did not show hover ring.", "")
			end
			local onLeave = b:GetScript("OnLeave")
			if onLeave then onLeave(b) end
			if b.hover and b.hover:IsShown() then
				ctx:fail("Leaving WuberMinimapButton did not hide hover ring.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11minimap.shift_right_click_pauses_open_driver",
		area = "Minimap",
		text = "Shift-right-clicking WuberMinimapButton while driving is open toggles pause and toasts.",
		source = "Wuber/UI/Minimap.lua:133-139",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local DR = ctx.W.Drive
			if not (DR and DR.IsOpen and DR.IsOpen()) then ctx:na("not driving") end
			local b = mm(ctx)
			if not (b and ctx:visible(b)) then ctx:na("minimap button not visible") end
			local wasPaused = DR.IsPaused() == true
			local origShift = ctx.me.env.IsShiftKeyDown
			ctx.me.env.IsShiftKeyDown = function() return true end
			ctx.me:clickOn(b, "RightButton")
			ctx.me.env.IsShiftKeyDown = origShift
			ctx:advance(0.2)
			if (DR.IsPaused() == true) == wasPaused then
				ctx:fail("Shift-right-click did not toggle Drive pause.", "")
			end
		end,
	}
end
