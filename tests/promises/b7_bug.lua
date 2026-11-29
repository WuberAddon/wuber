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
		text = "Typing /wuber bug when Wuber is closed opens the Wuber window and shows the Report a bug sheet.",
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
		text = "Pressing Escape while the Report a bug sheet is open closes the sheet.",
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
				ctx:fail("You press Escape while Report a bug is open and the sheet stays open.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b7bug.close_button_closes",
		area = "Bug",
		text = "Clicking the close button on the Report a bug sheet closes the sheet.",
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
				ctx:fail("You click the close button on Report a bug and the sheet stays open.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b7bug.tab_click_closes",
		area = "Bug",
		text = "Clicking another tab while the Report a bug sheet is open closes the sheet.",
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
				ctx:fail("You click another tab while Report a bug is open and the sheet stays open.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b7bug.note_updates_report",
		area = "Bug",
		text = "Typing a description into the What happened box updates Your report to include that description.",
		source = "Wuber/UI/Bug.lua:600-601,676-678",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local f = openBug(ctx)
			if not (f and f.note and f.note.edit and f.copy and f.copy.edit) then ctx:cannot("missing note or copy box") end
			local marker = "summon button froze after flight"
			ctx.me:type(f.note.edit, marker, false)
			ctx:note("type note into bug report")
			ctx:advance(0.5)
			local text = f.copy.edit:GetText() or ""
			if not text:find(marker, 1, true) then
				ctx:fail("You type a note into Report a bug and the report text does not include it.", text:sub(1, 300))
			end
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
		id = "b7bug.select_all_keeps_open",
		area = "Bug",
		text = "Clicking Select all on the Report a bug sheet keeps the sheet open with the report text intact.",
		source = "Wuber/UI/Bug.lua:530-535,691-692",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local f = openBug(ctx)
			if not (f and f.select and f.copy and f.copy.edit) then ctx:cannot("missing Select all button") end
			local before = f.copy.edit:GetText() or ""
			ctx.me:clickOn(f.select)
			ctx:note("click Select all")
			ctx:advance(0.4)
			if not ctx.W.UI.Bug.Shown() then
				ctx:fail("Clicking Select all closed the Report a bug sheet.", onScreen(ctx))
			end
			if (f.copy.edit:GetText() or "") ~= before then
				ctx:fail("Clicking Select all changed the report text.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7bug.report_starts_with_version",
		area = "Bug",
		text = "The generated bug report begins with Wuber and the addon version.",
		source = "Wuber/UI/Bug.lua:519-523",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local f = openBug(ctx)
			local text = f and f.copy and f.copy.edit and f.copy.edit:GetText() or ""
			local ver = tostring(ctx.W.VERSION or "")
			if ver == "" then ctx:cannot("no W.VERSION") end
			if not text:find("Wuber " .. ver, 1, true) then
				ctx:fail("The generated bug report does not show Wuber " .. ver .. ".", text:sub(1, 200))
			end
		end,
	}

	Hunt.promise{
		id = "b7bug.report_anonymises_own_name",
		area = "Bug",
		text = "Typing your own character name into the bug report note replaces it with me in the generated report.",
		source = "Wuber/UI/Bug.lua:133,158-160",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local f = openBug(ctx)
			if not (f and f.note and f.note.edit and f.copy and f.copy.edit) then ctx:cannot("missing boxes") end
			ctx.me:type(f.note.edit, "Player " .. ctx.name .. " clicked request", false)
			ctx:advance(0.4)
			local text = f.copy.edit:GetText() or ""
			if text:find(ctx.name, 1, true) then
				ctx:fail("Your own character name appears unmasked in the bug report.", text:sub(1, 250))
			end
		end,
	}

	Hunt.promise{
		id = "b7bug.reopen_clears_previous_note",
		area = "Bug",
		text = "Closing and reopening the Report a bug sheet clears the previous note.",
		source = "Wuber/UI/Bug.lua:704",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local f = openBug(ctx)
			if not (f and f.note and f.note.edit) then ctx:cannot("missing note box") end
			ctx.me:type(f.note.edit, "old note text", false)
			ctx:advance(0.3)
			ctx.W.UI.Bug.Close()
			ctx:advance(0.5)
			f = openBug(ctx)
			if (f.note.edit:GetText() or "") ~= "" then
				ctx:fail("Reopening Report a bug kept the previous note text.", f.note.edit:GetText() or "")
			end
		end,
	}
end
