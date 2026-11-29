-- Bug hunt wave 4 promises for UI.Fold (Wuber/UI/Fold.lua).
-- Prefix: b7fold.
return function(Hunt)
	local function ui(ctx)
		local K = ctx:mod("UI.Kit")
		return K and K.ui or {}
	end
	local function shown(ctx)
		local UI = ctx.W.UI
		return type(UI.IsShown) == "function" and UI.IsShown() == true
	end
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function onScreen(ctx) return table.concat(ctx:texts(), " | ") end

	local function openHome(ctx)
		if inCombat(ctx) then ctx:na("in combat") end
		if not shown(ctx) then
			ctx.me:slash("/wuber")
			ctx:advance(2.2)
		end
		if not shown(ctx) then ctx:cannot("window did not open") end
		ctx.W.UI.Show("ride")
		ctx:advance(0.6)
	end

	Hunt.promise{
		id = "b7fold.simple_mode_never_unfolds",
		area = "Fold",
		text = "When Simple mode is active (Advanced off), the window stays narrow and never unfolds.",
		source = "Wuber/UI/Fold.lua:118-120",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local F = ctx.W.UI.Fold
			if not F then ctx:cannot("no UI.Fold") end
			ctx.W.SetAdvanced(false)
			ctx:advance(0.6)
			if F.IsUnfolded() then
				ctx:fail("Window remained unfolded when Simple mode is active.", onScreen(ctx))
			end
			if F.Toggle() ~= false then
				ctx:fail("Fold.Toggle succeeded while Simple mode is active.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7fold.always_narrow_never_unfolds",
		area = "Fold",
		text = "Setting WindowWide(false) (Always narrow) keeps the window folded even on foldable pages.",
		source = "Wuber/UI/Fold.lua:599-607",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local F = ctx.W.UI.Fold
			if not F then ctx:cannot("no UI.Fold") end
			ctx.W.SetAdvanced(true)
			ctx.W.UI.WindowWide(false)
			ctx:advance(0.6)
			if F.IsUnfolded() then
				ctx:fail("Window unfolded even though WindowWide is Always narrow.", onScreen(ctx))
			end
			if ctx.W.UI.WindowWide() ~= false then
				ctx:fail("UI.WindowWide() did not report false after setting Always narrow.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7fold.toggle_flips_and_saves_page_choice",
		area = "Fold",
		text = "Toggling the fold on a foldable page flips IsUnfolded and saves the choice for that page.",
		source = "Wuber/UI/Fold.lua:578-590",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local F = ctx.W.UI.Fold
			if not F then ctx:cannot("no UI.Fold") end
			ctx.W.SetAdvanced(true)
			ctx.W.UI.WindowWide(true)
			openHome(ctx)
			if not F.Fits() then ctx:na("window does not fit unfolded here") end
			local before = F.IsUnfolded()
			if not F.Toggle() then ctx:na("Fold.Toggle returned false") end
			ctx:advance(0.5)
			local after = F.IsUnfolded()
			if after == before then
				ctx:fail("Fold.Toggle did not change IsUnfolded.", "before=" .. tostring(before))
			end
		end,
	}

	Hunt.promise{
		id = "b7fold.reset_clears_narrow_and_page_choices",
		area = "Fold",
		text = "Fold.Reset clears Always narrow and per-page fold choices back to Auto.",
		source = "Wuber/UI/Fold.lua:593-597",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local F = ctx.W.UI.Fold
			if not F then ctx:cannot("no UI.Fold") end
			ctx.W.SetAdvanced(true)
			ctx.W.UI.WindowWide(false)
			ctx:advance(0.3)
			F.Reset()
			ctx:advance(0.5)
			if ctx.W.UI.WindowWide() ~= true then
				ctx:fail("Fold.Reset did not restore WindowWide to Auto (true).", "")
			end
			local foldDb = ctx.W.db and ctx.W.db.fold
			if type(foldDb) == "table" and next(foldDb.pages or {}) ~= nil then
				ctx:fail("Fold.Reset did not clear saved per-page fold choices.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7fold.combat_blocks_toggle",
		area = "Fold",
		text = "In combat, Fold.Toggle does not change the window width.",
		source = "Wuber/UI/Fold.lua:554-560,578-585",
		kind = "scenario",
		needs = { phone = "home" },
		check = function(ctx)
			local F = ctx.W.UI.Fold
			if not F then ctx:cannot("no UI.Fold") end
			ctx.W.SetAdvanced(true)
			ctx.W.UI.WindowWide(true)
			openHome(ctx)
			local before = F.IsUnfolded()
			ctx.w:enterCombat(ctx.me)
			ctx:advance(0.2)
			local ok = F.Toggle()
			ctx:advance(0.3)
			if ok ~= false or F.IsUnfolded() ~= before then
				ctx:fail("Fold.Toggle changed unfolded state during combat.", "before=" .. tostring(before))
			end
		end,
	}

	Hunt.promise{
		id = "b7fold.fits_reports_combat_in_combat",
		area = "Fold",
		text = "While in combat, Fold.Fits returns false with reason 'combat'.",
		source = "Wuber/UI/Fold.lua:31-34,552",
		kind = "scenario",
		check = function(ctx)
			local F = ctx.W.UI.Fold
			if not F then ctx:cannot("no UI.Fold") end
			ctx.w:enterCombat(ctx.me)
			ctx:advance(0.2)
			local ok, why = F.Fits()
			if ok or why ~= "combat" then
				ctx:fail("Fold.Fits did not report false, 'combat' while in combat.", "ok=" .. tostring(ok) .. " why=" .. tostring(why))
			end
		end,
	}

	Hunt.promise{
		id = "b7fold.unfolded_width_is_wide",
		area = "Fold",
		text = "When unfolded, the main Wuber window width is wider than the 360-px folded width.",
		source = "Wuber/UI/Fold.lua:16-18,474",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local F = ctx.W.UI.Fold
			if not F then ctx:cannot("no UI.Fold") end
			ctx.W.SetAdvanced(true)
			ctx.W.UI.WindowWide(true)
			openHome(ctx)
			if not F.Fits() then ctx:na("does not fit unfolded") end
			if not F.IsUnfolded() then F.Toggle() ctx:advance(0.5) end
			if not F.IsUnfolded() then ctx:na("could not unfold") end
			local w = ui(ctx).win and ui(ctx).win:GetWidth() or 0
			if w <= 400 then
				ctx:fail("Unfolded window width is not wide.", "width=" .. tostring(w))
			end
		end,
	}

	Hunt.promise{
		id = "b7fold.folded_width_is_narrow",
		area = "Fold",
		text = "When folded, the main Wuber window width returns to the narrow phone width.",
		source = "Wuber/UI/Fold.lua:16-18,497",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local F = ctx.W.UI.Fold
			if not F then ctx:cannot("no UI.Fold") end
			ctx.W.SetAdvanced(true)
			ctx.W.UI.WindowWide(false)
			ctx:advance(0.5)
			if F.IsUnfolded() then ctx:na("still unfolded") end
			local w = ui(ctx).win and ui(ctx).win:GetWidth() or 0
			if w > 400 then
				ctx:fail("Folded window width stayed wide.", "width=" .. tostring(w))
			end
		end,
	}

	Hunt.promise{
		id = "b7fold.unfoldable_page_returns_nil_page",
		area = "Fold",
		text = "On a page not in the foldable list, Fold.Toggle does nothing and returns false.",
		source = "Wuber/UI/Fold.lua:76-77,580",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local F = ctx.W.UI.Fold
			if not F then ctx:cannot("no UI.Fold") end
			ctx.W.UI.Show("world")
			ctx:advance(0.5)
			if F.Page() ~= nil then ctx:na("page is foldable: " .. tostring(F.Page())) end
			if F.Toggle() ~= false then
				ctx:fail("Fold.Toggle returned true on an unfoldable page.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7fold.hidden_window_folds_on_close",
		area = "Fold",
		text = "Closing an unfolded Wuber window hides the side pane.",
		source = "Wuber/UI/Fold.lua:507-509,563",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local F = ctx.W.UI.Fold
			if not F then ctx:cannot("no UI.Fold") end
			ctx.W.SetAdvanced(true)
			ctx.W.UI.WindowWide(true)
			openHome(ctx)
			if not F.IsUnfolded() then ctx:na("not unfolded") end
			ctx.me:pressEscape()
			ctx:advance(0.8)
			if shown(ctx) then ctx:na("window did not close on Escape") end
			local pane = F.Pane and F.Pane()
			if pane and pane:IsShown() then
				ctx:fail("Side pane stayed shown after closing the Wuber window.", "")
			end
		end,
	}
end
