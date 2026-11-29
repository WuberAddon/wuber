-- Bug hunt wave 4 promises for UI.Coach (Wuber/UI/Coach.lua).
-- Prefix: b11coach.
return function(Hunt)
	local function ui(ctx)
		local K = ctx:mod("UI.Kit")
		return K and K.ui or {}
	end
	local function coachMod(ctx) return ctx:mod("UI.Coach") end
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function onScreen(ctx) return table.concat(ctx:texts(), " | ") end

	local function waitForCoach(ctx, maxSecs)
		local step = 0.25
		local n = math.ceil((maxSecs or 6) / step)
		for _ = 1, n do
			local u = ui(ctx)
			if u.coach and u.coach:IsShown() then return u.coach end
			ctx:advance(step)
		end
		return nil
	end

	local function openHomeFreshCoach(ctx)
		if inCombat(ctx) then ctx:na("in combat") end
		local W = ctx.W
		if not (W and W.UI and W.db) then ctx:cannot("no W.UI or W.db") end
		W.db.coach = false
		local u = ui(ctx)
		u.coachTried, u.coachStep, u.coaching = false, nil, false
		if not (W.UI.IsShown and W.UI.IsShown()) then
			W.UI.Toggle(true)
			ctx:advance(0.2)
		end
		if u.tab ~= "Ride" and W.UI.SelectTab then W.UI.SelectTab("Ride") end
		if u.screen ~= "home" then W.UI.Show("home") end
		W.UI.MaybeCoach()
		ctx:note("open Home with coach marks pending")
		local b = waitForCoach(ctx, 6)
		if not b then
			local M = coachMod(ctx)
			local why = M and M.Why and M.Why()
			if why and (why:find("card on screen", 1, true) or why:find("tip card", 1, true) or why:find("after login", 1, true)) then
				ctx:na("coach held back by another card or login delay: " .. why)
			end
			ctx:fail("First-open coach mark did not appear on Home.", onScreen(ctx))
		end
		return b
	end

	Hunt.promise{
		id = "b11coach.first_open_home_starts_tip_one",
		area = "Coach",
		text = "Opening Wuber to Home with coach marks not done shows Tip 1 with Next and Skip tips buttons.",
		source = "Wuber/UI/Coach.lua:37-91,219-248",
		kind = "scenario",
		needs = { phone = "closed", coach = "not_done" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local b = openHomeFreshCoach(ctx)
			local step = b.step:GetText() or ""
			local title = b.title:GetText() or ""
			if not step:find("Tip 1 of ", 1, true) then
				ctx:fail("First coach mark did not show Tip 1 of M.", "step=" .. step)
			end
			if title ~= "Where to?" then
				ctx:fail("First coach mark title is not 'Where to?'.", "title=" .. title)
			end
			if not (b.next:IsShown() and b.skip:IsShown()) then
				ctx:fail("First coach mark is missing Next or Skip tips button.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11coach.step_counter_and_ring_update_on_next",
		area = "Coach",
		text = "Clicking Next advances the coach mark counter, title, and highlight ring to the next visible target.",
		source = "Wuber/UI/Coach.lua:86-89,145-206",
		kind = "scenario",
		needs = { phone = "closed", coach = "not_done" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local b = openHomeFreshCoach(ctx)
			local firstStep = b.step:GetText() or ""
			local firstTitle = b.title:GetText() or ""
			if not ctx:visible(b.next) then ctx:na("Next button not visible") end
			ctx.me:clickOn(b.next)
			ctx:note("click Next on Tip 1")
			ctx:advance(0.3)
			local secondStep = b.step:GetText() or ""
			local secondTitle = b.title:GetText() or ""
			if not secondStep:find("Tip 2 of ", 1, true) or secondTitle == firstTitle then
				ctx:fail("Clicking Next did not advance to Tip 2.", firstStep .. " -> " .. secondStep)
			end
			if not (b.ring and b.ring:IsShown()) then
				ctx:fail("Coach highlight ring is not shown on Tip 2.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11coach.last_step_shows_got_it_and_completes",
		area = "Coach",
		text = "Stepping to the final coach mark changes Next to Got it, and clicking Got it finishes and saves coach = true.",
		source = "Wuber/UI/Coach.lua:86-89,116-132,178",
		kind = "scenario",
		needs = { phone = "closed", coach = "not_done" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local b = openHomeFreshCoach(ctx)
			local u = ui(ctx)
			for _ = 1, 6 do
				if not u.coaching then break end
				if (b.next.label:GetText() or "") == "Got it" then break end
				if not ctx:visible(b.next) then ctx:na("Next button not visible") end
				ctx.me:clickOn(b.next)
				ctx:advance(0.25)
			end
			if (b.next.label:GetText() or "") ~= "Got it" then
				ctx:fail("Final coach mark did not label the primary button 'Got it'.", tostring(b.next.label:GetText()))
			end
			ctx.me:clickOn(b.next)
			ctx:note("click Got it on final coach mark")
			ctx:advance(0.4)
			if u.coaching or ctx.W.db.coach ~= true then
				ctx:fail("Clicking Got it did not finish and save W.db.coach.", "coaching=" .. tostring(u.coaching))
			end
		end,
	}

	Hunt.promise{
		id = "b11coach.skip_tips_saves_done_and_hides",
		area = "Coach",
		text = "Clicking Skip tips hides the coach mark and highlight ring and saves W.db.coach = true.",
		source = "Wuber/UI/Coach.lua:90,116-132",
		kind = "scenario",
		needs = { phone = "closed", coach = "not_done" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local b = openHomeFreshCoach(ctx)
			if not ctx:visible(b.skip) then ctx:na("Skip tips button not visible") end
			ctx.me:clickOn(b.skip)
			ctx:note("click Skip tips")
			ctx:advance(0.4)
			local u = ui(ctx)
			if u.coaching or b:IsShown() or b.ring:IsShown() then
				ctx:fail("Skip tips did not hide the coach mark and ring.", "")
			end
			if ctx.W.db.coach ~= true then
				ctx:fail("Skip tips did not mark W.db.coach = true.", "coach=" .. tostring(ctx.W.db.coach))
			end
		end,
	}

	Hunt.promise{
		id = "b11coach.replay_coach_resets_and_shows_home",
		area = "Coach",
		text = "Calling UI.ReplayCoach resets W.db.coach, closes Settings, switches to Ride Home, and starts Tip 1.",
		source = "Wuber/UI/Coach.lua:135-143",
		kind = "scenario",
		needs = { phone = "closed", coach = "done" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local W = ctx.W
			if not (W.UI.IsShown and W.UI.IsShown()) then
				W.UI.Toggle(true)
				ctx:advance(2.5)
			end
			if W.UI.OpenSettings then
				W.UI.OpenSettings("Riding")
				ctx:advance(0.2)
			end
			W.UI.ReplayCoach()
			ctx:note("call UI.ReplayCoach")
			local b = waitForCoach(ctx, 5)
			local u = ui(ctx)
			if not b or u.settingsOpen or u.tab ~= "Ride" or u.screen ~= "home" then
				ctx:fail("ReplayCoach did not return to Ride > Home and show Tip 1.", onScreen(ctx))
			end
			if not (b.step:GetText() or ""):find("Tip 1 of ", 1, true) then
				ctx:fail("ReplayCoach did not restart at Tip 1.", tostring(b.step:GetText()))
			end
		end,
	}

	Hunt.promise{
		id = "b11coach.closing_window_mid_guide_does_not_mark_done",
		area = "Coach",
		text = "Closing Wuber mid-guide hides the coach mark without marking it done, and reopening resumes it.",
		source = "Wuber/UI/Coach.lua:116-130,252-258",
		kind = "scenario",
		needs = { phone = "closed", coach = "not_done" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local b = openHomeFreshCoach(ctx)
			ctx.me:clickOn(b.next)
			ctx:advance(0.25)
			ctx.W.UI.Toggle(false)
			ctx:note("close Wuber mid-guide")
			ctx:advance(0.3)
			if ctx.W.db.coach == true then
				ctx:fail("Closing Wuber mid-guide marked W.db.coach = true.", "")
			end
			ctx.W.UI.Toggle(true)
			ctx:note("reopen Wuber")
			local b2 = waitForCoach(ctx, 5)
			if not b2 then
				ctx:fail("Reopening Wuber after closing mid-guide did not resume the coach marks.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11coach.switching_to_drive_tab_pauses_without_completing",
		area = "Coach",
		text = "Switching to the Drive tab hides the active coach mark without completing it, and returning to Ride resumes it.",
		source = "Wuber/UI/Coach.lua:222,252-258",
		kind = "scenario",
		needs = { phone = "closed", coach = "not_done", role = "warlock" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local b = openHomeFreshCoach(ctx)
			local u = ui(ctx)
			if not (u.tabs and ctx.W.UI.SelectTab) then ctx:cannot("no tabs") end
			ctx.W.UI.SelectTab("Drive")
			ctx:note("switch to Drive tab")
			ctx:advance(0.3)
			if b:IsShown() or ctx.W.db.coach == true then
				ctx:fail("Switching to Drive tab left coach visible or marked it done.", "")
			end
			ctx.W.UI.SelectTab("Ride")
			ctx:note("switch back to Ride tab")
			local b2 = waitForCoach(ctx, 5)
			if not b2 then
				ctx:fail("Returning to Ride > Home did not resume the coach marks.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11coach.hidden_target_skips_to_next_visible_step",
		area = "Coach",
		text = "CoachStep skips any step whose target is hidden and counts only visible targets in Tip N of M.",
		source = "Wuber/UI/Coach.lua:159-175",
		kind = "scenario",
		needs = { phone = "closed", coach = "not_done" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local b = openHomeFreshCoach(ctx)
			local expectedTotal = 0
			for _, entry in ipairs(ctx.W.UI.COACH) do
				local t = entry.target()
				if t and t:IsVisible() then expectedTotal = expectedTotal + 1 end
			end
			local step = b.step:GetText() or ""
			if not step:find("of " .. expectedTotal, 1, true) then
				ctx:fail("Coach step total did not match visible target count.", "step=" .. step .. " expectedTotal=" .. expectedTotal)
			end
		end,
	}

	Hunt.promise{
		id = "b11coach.long_text_grows_card_height_above_base",
		area = "Coach",
		text = "A coach mark with more than two lines of text grows taller than 126 px instead of clipping.",
		source = "Wuber/UI/Coach.lua:54-57,179-183",
		kind = "scenario",
		needs = { phone = "closed", coach = "not_done" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local b = openHomeFreshCoach(ctx)
			local orig = ctx.W.UI.COACH[1].text
			ctx.W.UI.COACH[1].text = "First line of a much longer coach mark explanation. Second line continues explaining. Third line ensures the card grows taller."
			ctx.W.UI.CoachStep(1)
			ctx:advance(0.1)
			local h = b:GetHeight() or 0
			ctx.W.UI.COACH[1].text = orig
			if h <= 126 then
				ctx:fail("Coach card height did not grow for long wrapped text.", "height=" .. tostring(h))
			end
		end,
	}

	Hunt.promise{
		id = "b11coach.why_reports_reason_when_held_or_closed",
		area = "Coach",
		text = "UI.Coach Mod.Why returns a clear explanation when closed or blocked, and returns nil while coaching or once done.",
		source = "Wuber/UI/Coach.lua:268-290",
		kind = "scenario",
		needs = { phone = "closed", coach = "not_done" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local M = coachMod(ctx)
			if not (M and M.Why) then ctx:cannot("no UI.Coach Mod.Why") end
			local closedWhy = M.Why()
			if type(closedWhy) ~= "string" or not closedWhy:find("First-open guide:", 1, true) then
				ctx:fail("Mod.Why did not explain why the guide is waiting while closed.", tostring(closedWhy))
			end
			local b = openHomeFreshCoach(ctx)
			if M.Why() ~= nil then
				ctx:fail("Mod.Why did not return nil while coaching.", tostring(M.Why()))
			end
			ctx.me:clickOn(b.skip)
			ctx:advance(0.3)
			if M.Why() ~= nil then
				ctx:fail("Mod.Why did not return nil after Skip tips.", tostring(M.Why()))
			end
		end,
	}

	Hunt.promise{
		id = "b11coach.cinematic_hides_guide_and_resumes_after",
		area = "Coach",
		text = "A cinematic hides the active coach mark without marking it done, and it resumes once the cinematic clears.",
		source = "Wuber/UI/Coach.lua:261-265",
		kind = "scenario",
		needs = { phone = "closed", coach = "not_done" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local b = openHomeFreshCoach(ctx)
			local u = ui(ctx)
			local origCinematic = ctx.me.env.InCinematic
			ctx.me.env.InCinematic = function() return true end
			ctx.me:fire("CINEMATIC_START")
			ctx:note("start cinematic")
			ctx:advance(0.2)
			if u.coaching or b:IsShown() or ctx.W.db.coach == true then
				ctx.me.env.InCinematic = origCinematic
				ctx:fail("Cinematic did not pause the coach mark without marking it done.", "")
			end
			ctx.me.env.InCinematic = function() return false end
			ctx.me:fire("CINEMATIC_STOP")
			ctx:note("stop cinematic")
			local b2 = waitForCoach(ctx, 5)
			ctx.me.env.InCinematic = origCinematic
			if not b2 then
				ctx:fail("Coach mark did not resume after cinematic ended.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11coach.positions_above_tabs_for_top_target_and_below_header_for_bottom",
		area = "Coach",
		text = "Coach marks anchor above the tab bar for top-half targets and below the header row for bottom-half targets.",
		source = "Wuber/UI/Coach.lua:187-195",
		kind = "scenario",
		needs = { phone = "closed", coach = "not_done" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local b = openHomeFreshCoach(ctx)
			local u = ui(ctx)
			if not (u.win and u.tabs and #u.tabs > 0) then ctx:na("missing window or tabs") end
			local ptTop = select(1, b:GetPoint(1))
			-- Tip 1 targets search (top half -> anchored at BOTTOM above tabs)
			if ptTop ~= "BOTTOM" then
				ctx:fail("Tip 1 for top-half search did not anchor at BOTTOM.", "point=" .. tostring(ptTop))
			end
			-- Step 4 or 5: find a bottom-half target (Drive tab or Ride tab)
			local driveIdx
			for idx, entry in ipairs(ctx.W.UI.COACH) do
				if entry.title == "Sell summons too" then driveIdx = idx break end
			end
			if driveIdx then
				local tgt = ctx.W.UI.COACH[driveIdx].target()
				if tgt and tgt:IsVisible() then
					ctx.W.UI.CoachStep(driveIdx)
					ctx:advance(0.1)
					local ptBot = select(1, b:GetPoint(1))
					if ptBot ~= "TOP" then
						ctx:fail("Coach mark for bottom-half tab button did not anchor at TOP.", "point=" .. tostring(ptBot))
					end
				end
			end
		end,
	}
end
