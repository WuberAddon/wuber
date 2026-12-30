-- Bug hunt wave 4 promises for UI.Bug (Wuber/UI/Bug.lua).
-- Prefix: b7bug.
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

	local function openBug(ctx)
		if inCombat(ctx) then ctx:na("in combat") end
		local UI = ctx.W.UI
		if not (UI.Bug and UI.Bug.Open and UI.Bug.Shown) then ctx:cannot("no UI.Bug") end
		ctx.me:slash("/wuber bug")
		ctx:note("/wuber bug")
		ctx:advance(1.5)
		if not UI.Bug.Shown() then ctx:fail("You type /wuber bug and the bug report sheet does not open.", onScreen(ctx)) end
		return UI.Bug.frame
	end

	Hunt.promise{
		id = "b7bug.open_from_closed",
		area = "Bug",
		text = "Typing /wuber bug when Wuber is closed opens the Wuber window and shows the Bug report sheet.",
		source = "Wuber/UI/Bug.lua:699-714",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local f = openBug(ctx)
			if not shown(ctx) then
				ctx:fail("Typing /wuber bug from closed opens the sheet without showing the Wuber window.", onScreen(ctx))
			end
			if not (f and f.holder and f.holder:IsShown()) then
				ctx:fail("The bug report holder WuberBug is not shown after /wuber bug.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b7bug.escape_closes_sheet",
		area = "Bug",
		text = "Pressing Escape while the Bug report sheet is open closes the sheet.",
		source = "Wuber/UI/Bug.lua:667,716-722",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			openBug(ctx)
			ctx.me:pressEscape()
			ctx:note("press Escape")
			ctx:advance(0.8)
			if ctx.W.UI.Bug.Shown() then
				ctx:fail("You press Escape while Bug report is open and the sheet stays open.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b7bug.close_button_closes",
		area = "Bug",
		text = "Clicking the close button on the Bug report sheet closes the sheet.",
		source = "Wuber/UI/Bug.lua:646,666,716-722",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local f = openBug(ctx)
			if not (f and f.close) then ctx:cannot("bug sheet has no close button") end
			ctx.me:clickOn(f.close)
			ctx:note("click bug sheet close button")
			ctx:advance(0.6)
			if ctx.W.UI.Bug.Shown() then
				ctx:fail("You click the close button on Bug report and the sheet stays open.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b7bug.tab_click_closes",
		area = "Bug",
		text = "Clicking another tab while the Bug report sheet is open closes the sheet.",
		source = "Wuber/UI/Bug.lua:652-658",
		kind = "scenario",
		needs = { phone = "home" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			openBug(ctx)
			local s = ui(ctx)
			local target
			for _, tab in ipairs(s.tabs or {}) do
				if tab.name ~= s.tab and tab.button and tab.button:IsVisible() then
					target = tab
					break
				end
			end
			if not target then ctx:na("no other visible tab to click") end
			ctx.me:clickOn(target.button)
			ctx:note("click tab " .. tostring(target.name))
			ctx:advance(0.8)
			if ctx.W.UI.Bug.Shown() then
				ctx:fail("You click another tab while Bug report is open and the sheet stays open.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b7bug.copy_ticks",
		area = "Bug",
		text = "Pressing Ctrl+C on the selected report shows a tick at step 1, and the text stays as it is.",
		source = "Wuber/UI/Bug.lua: reportSheet (key)",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local f = openBug(ctx)
			if not (f and f.copy and f.copy.edit and f.tick) then ctx:cannot("missing copy box or tick") end
			local before = f.copy.edit:GetText() or ""
			local env = ctx.me.env
			local real = env.IsControlKeyDown
			env.IsControlKeyDown = function() return true end
			local press = f.copy.edit:GetScript("OnKeyDown")
			if type(press) == "function" then press(f.copy.edit, "C") end
			env.IsControlKeyDown = real
			ctx:note("press Ctrl+C in the report's box")
			ctx:advance(0.5)
			if not f.tick:IsShown() then ctx:fail("You press Ctrl+C on the report and no tick shows.", onScreen(ctx)) end
			if f.copy.edit:GetText() ~= before then ctx:fail("You press Ctrl+C and the report's text changes.", (f.copy.edit:GetText() or ""):sub(1, 300)) end
		end,
	}

	Hunt.promise{
		id = "b7bug.report_readonly_reverts",
		area = "Bug",
		text = "Typing into the read-only Your report box restores the generated bug report instead of keeping typed edits.",
		source = "Wuber/UI/Bug.lua:684-685",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local f = openBug(ctx)
			if not (f and f.copy and f.copy.edit) then ctx:cannot("missing copy box") end
			local before = f.copy.edit:GetText() or ""
			if before == "" then ctx:cannot("empty report") end
			ctx.me:type(f.copy.edit, "tampered text", false)
			ctx:note("type into read-only report box")
			ctx:advance(0.4)
			local after = f.copy.edit:GetText() or ""
			if after ~= before then
				ctx:fail("Typing into the read-only report box altered the generated report.", "after=" .. after:sub(1, 120))
			end
		end,
	}

	Hunt.promise{
		id = "b7bug.click_in_box_keeps_selection",
		area = "Bug",
		text = "A click in the report's box selects all of it again and keeps the sheet open with the text intact.",
		source = "Wuber/UI/Bug.lua: reportSheet (whole)",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local f = openBug(ctx)
			if not (f and f.copy and f.copy.edit) then ctx:cannot("missing the report's box") end
			local before = f.copy.edit:GetText() or ""
			local all, real = false, f.copy.edit.HighlightText
			f.copy.edit.HighlightText = function(self, ...) if select("#", ...) == 0 then all = true end return real(self, ...) end
			ctx.me:clickOn(f.copy.edit)
			ctx:note("click in the report's box")
			ctx:advance(0.4)
			f.copy.edit.HighlightText = real
			if not ctx.W.UI.Bug.Shown() then ctx:fail("A click in the report's box closed the Bug report sheet.", onScreen(ctx)) end
			if not all then ctx:fail("You click in the report's box and the text is not selected any more: Ctrl+C copies nothing.") end
			if (f.copy.edit:GetText() or "") ~= before then ctx:fail("A click in the report's box changed the report's text.", "") end
		end,
	}

	Hunt.promise{
		id = "b7bug.report_starts_with_version",
		area = "Bug",
		text = "The generated bug report begins with its name and the addon version.",
		source = "Wuber/UI/Bug.lua:519-523",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local f = openBug(ctx)
			local text = f and f.copy and f.copy.edit and f.copy.edit:GetText() or ""
			local ver = tostring(ctx.W.VERSION or "")
			if ver == "" then ctx:cannot("no W.VERSION") end
			if text:sub(1, #ver + 24) ~= "Wuber bug report\nWuber " .. ver .. "\n" then
				ctx:fail("The generated bug report does not show Wuber " .. ver .. ".", text:sub(1, 200))
			end
		end,
	}

	Hunt.promise{
		id = "b7bug.report_anonymises_own_name",
		area = "Bug",
		text = "Your own character name in an error is me in the generated report.",
		source = "Wuber/UI/Bug.lua:133,158-160",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local log = ctx.W.errorLog
			if type(log) ~= "table" then ctx:cannot("no error log") end
			log[#log + 1] = { at = 0, where = "hunt", text = "Player " .. ctx.name .. " clicked request", n = 1 }
			local f = openBug(ctx)
			log[#log] = nil
			if not (f and f.copy and f.copy.edit) then ctx:cannot("missing the report's box") end
			local text = f.copy.edit:GetText() or ""
			if text:find(ctx.name, 1, true) then
				ctx:fail("Your own character name appears unmasked in the bug report.", text:sub(1, 250))
			end
			if not text:find("Player me clicked request", 1, true) then ctx:fail("Your own name in an error is not changed to me.", text:sub(1, 600)) end
		end,
	}

	Hunt.promise{
		id = "b7bug.reopen_makes_it_again",
		area = "Bug",
		text = "Closing and reopening the Bug report sheet makes the report again and takes the tick away.",
		source = "Wuber/UI/Bug.lua: open",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local f = openBug(ctx)
			if not (f and f.copy and f.tick) then ctx:cannot("missing the report's box or tick") end
			ctx.W.UI.Bug.Close()
			ctx:advance(0.5)
			local log = ctx.W.errorLog
			if type(log) ~= "table" then ctx:cannot("no error log") end
			log[#log + 1] = { at = 0, where = "hunt", text = "something newer", n = 1 }
			f = openBug(ctx)
			log[#log] = nil
			if not (f.copy.edit:GetText() or ""):find("something newer", 1, true) then ctx:fail("Reopening Bug report shows the text of before.") end
			if f.tick:IsShown() then ctx:fail("Reopening Bug report shows the tick of the last copy.") end
		end,
	}
end
