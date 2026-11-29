-- Bug hunt wave 4 promises for UI.Toasts (Wuber/UI/Toasts.lua).
-- Prefix: b11toasts.
return function(Hunt)
	local function inCombat(ctx) return ctx.me.player.combat and true or false end

	Hunt.promise{
		id = "b11toasts.toast_shows_and_hides_after_duration",
		area = "Toasts",
		text = "UI.Toast shows WuberToast and UI.ToastShowing becomes false after it finishes.",
		source = "Wuber/UI/Toasts.lua:340-460",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local UI = ctx.W.UI
			UI.Toast("Hello Wuber", "info")
			ctx:advance(0.1)
			if not UI.ToastShowing() then
				ctx:fail("UI.ToastShowing() was false right after UI.Toast.", "")
			end
			ctx:advance(8)
			if UI.ToastShowing() then
				ctx:fail("UI.ToastShowing() stayed true after toast duration.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11toasts.multiple_toasts_queue_sequentially",
		area = "Toasts",
		text = "Multiple UI.Toast calls queue and display one after another.",
		source = "Wuber/UI/Toasts.lua:340-460",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local UI = ctx.W.UI
			if UI.ToastShowing() or not UI.MayOpen("toastnow") then ctx:na("toast busy or blocked") end
			local t1 = UI.Toast("First toast msg", "info")
			local t2 = UI.Toast("Second toast msg", "info")
			ctx:advance(0.1)
			if not (t1 and UI.ToastShowing()) then ctx:fail("First toast did not show.", "") end
			ctx:advance(4.5)
			if not (t2 and UI.ToastShowing()) then
				ctx:fail("Second queued toast did not stay showing after first finished.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11toasts.undo_toast_sets_pending_and_invokes_on_click",
		area = "Toasts",
		text = "UI.UndoToast sets UI.UndoPending() and clicking Undo runs the callback and clears pending.",
		source = "Wuber/UI/Toasts.lua:470-570",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local UI = ctx.W.UI
			local undone = false
			UI.UndoToast("Reset layout", function() undone = true end)
			ctx:advance(0.2)
			if not UI.UndoPending() then
				ctx:fail("UI.UndoPending() was false while UndoToast was active.", "")
			end
			local f = ctx.me.env.WuberToast
			local btn = f and f.undo
			if not (btn and ctx:visible(btn)) then ctx:na("undo button not visible") end
			ctx.me:clickOn(btn)
			ctx:advance(0.2)
			if not undone then
				ctx:fail("Clicking Undo button did not invoke the undo callback.", "")
			end
			if UI.UndoPending() then
				ctx:fail("UI.UndoPending() stayed true after clicking Undo.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11toasts.undo_toast_expires_after_10s_without_running_undo",
		area = "Toasts",
		text = "UI.UndoToast clears UI.UndoPending() after 10 seconds without invoking undo if unclicked.",
		source = "Wuber/UI/Toasts.lua:470-570",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local UI = ctx.W.UI
			local undone = false
			UI.UndoToast("Reset layout", function() undone = true end)
			ctx:advance(0.2)
			if not UI.UndoPending() then ctx:fail("UndoPending not true initially.", "") end
			ctx:advance(11)
			if UI.UndoPending() then
				ctx:fail("UndoPending stayed true after 11 seconds.", "")
			end
			if undone then
				ctx:fail("Undo callback ran automatically on expiry.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11toasts.chat_box_nil_when_hidden_and_returns_box_when_shown",
		area = "Toasts",
		text = "UI.ChatBox returns nil when DEFAULT_CHAT_FRAME is hidden and a 4-number box when visible.",
		source = "Wuber/UI/Toasts.lua:67-79",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local UI = ctx.W.UI
			local cf = ctx.me.env.DEFAULT_CHAT_FRAME
			if not cf then ctx:na("no DEFAULT_CHAT_FRAME") end
			cf:Hide()
			if UI.ChatBox() ~= nil then
				ctx:fail("UI.ChatBox() did not return nil when chat frame was hidden.", "")
			end
			cf:SetSize(300, 150)
			cf:SetPoint("BOTTOMLEFT", ctx.me.env.UIParent, "BOTTOMLEFT", 20, 20)
			cf:Show()
			local b = UI.ChatBox()
			if type(b) ~= "table" or not (b[1] and b[2] and b[3] and b[4]) then
				ctx:fail("UI.ChatBox() did not return a 4-element box when shown.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11toasts.clear_of_chat_unchanged_when_already_clear",
		area = "Toasts",
		text = "UI.ClearOfChat returns the input coordinates and false when already clear of chat.",
		source = "Wuber/UI/Toasts.lua:90-109",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local UI = ctx.W.UI
			local cf = ctx.me.env.DEFAULT_CHAT_FRAME
			if cf then cf:Hide() end
			local x, y, moved = UI.ClearOfChat(400, 400, 100, 40)
			if x ~= 400 or y ~= 400 or moved ~= false then
				ctx:fail("ClearOfChat moved a box when chat was hidden.", tostring(moved))
			end
		end,
	}

	Hunt.promise{
		id = "b11toasts.clear_of_chat_moves_overlapping_box",
		area = "Toasts",
		text = "UI.ClearOfChat moves a box that overlaps DEFAULT_CHAT_FRAME to a clear spot.",
		source = "Wuber/UI/Toasts.lua:90-109",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local UI = ctx.W.UI
			local cf = ctx.me.env.DEFAULT_CHAT_FRAME
			if not cf then ctx:na("no DEFAULT_CHAT_FRAME") end
			cf:Show()
			local cb = UI.ChatBox()
			if not cb then ctx:na("no ChatBox") end
			local x, y, moved = UI.ClearOfChat(cb[1] + 5, cb[3] + 5, 80, 40)
			if not moved then
				ctx:fail("ClearOfChat did not move a box overlapping the chat frame.", "")
			end
			if x < cb[2] and x + 80 > cb[1] and y < cb[4] and y + 40 > cb[3] then
				ctx:fail("ClearOfChat returned a spot that still overlaps ChatBox.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11toasts.hud_boxes_ignores_huge_holder_frames",
		area = "Toasts",
		text = "UI.HudBoxes collects visible HUD bars and ignores frames covering >40% of the screen.",
		source = "Wuber/UI/Toasts.lua:136-147",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local UI = ctx.W.UI
			local sw = ctx.me.env.UIParent:GetWidth()
			local sh = ctx.me.env.UIParent:GetHeight()
			local bar = ctx.me.env.CreateFrame("Frame", "MultiBarBottomLeft", ctx.me.env.UIParent)
			bar:SetSize(sw, sh)
			bar:SetPoint("BOTTOMLEFT", ctx.me.env.UIParent, "BOTTOMLEFT", 0, 0)
			bar:Show()
			for _, b in ipairs(UI.HudBoxes()) do
				if (b[2] - b[1]) * (b[4] - b[3]) > 0.4 * sw * sh then
					ctx:fail("HudBoxes included a full-screen holder frame.", "")
				end
			end
		end,
	}

	Hunt.promise{
		id = "b11toasts.clear_of_hud_moves_box_off_hud_bar",
		area = "Toasts",
		text = "UI.ClearOfHud moves a box away from a visible action bar.",
		source = "Wuber/UI/Toasts.lua:179-240",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local UI = ctx.W.UI
			local bar = ctx.me.env.CreateFrame("Frame", "MainActionBar", ctx.me.env.UIParent)
			bar:SetSize(400, 48)
			bar:SetPoint("BOTTOM", ctx.me.env.UIParent, "BOTTOM", 0, 0)
			bar:Show()
			local l, b = bar:GetLeft() or 300, bar:GetBottom() or 0
			local x, y, moved = UI.ClearOfHud(l + 10, b + 5, 100, 40)
			if not moved then
				ctx:fail("ClearOfHud did not move a box overlapping MainActionBar.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11toasts.toast_place_sets_anchor",
		area = "Toasts",
		text = "UI.ToastPlace positions WuberToast without errors.",
		source = "Wuber/UI/Toasts.lua:290-339",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local UI = ctx.W.UI
			UI.Toast("Placement check", "info")
			ctx:advance(0.1)
			local tx, ty = UI.ToastPlace()
			if type(tx) ~= "number" or type(ty) ~= "number" then
				ctx:fail("UI.ToastPlace() did not return numeric coordinates.", tostring(tx) .. "," .. tostring(ty))
			end
		end,
	}
end
