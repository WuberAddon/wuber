-- Promises about first-run setup (3.0.0: the crew setup, one page, is the Drive tab until there is a crew) and the driver screen switcher.
-- Covers Wuber/UI/Driver/Wizard.lua, Build.lua, Screens.lua, State.lua (and Console.lua switcher).
return function(Hunt)
	local function DR(ctx) return ctx.W.Drive end
	local function D(ctx) return ctx.W.Driver end
	local function UI(ctx) return ctx.W.UI end

	local function noCombat(ctx)
		if ctx.me and ctx.me.player and ctx.me.player.combat then ctx:na("in combat") end
	end

	local function hasText(ctx, pat)
		for _, t in ipairs(ctx:texts()) do
			if t:find(pat) then return t end
		end
		return nil
	end

	local function findTabButton(ctx, name)
		local s = UI(ctx) and UI(ctx).state
		for _, tab in ipairs(s and s.tabs or {}) do
			if tab.name == name and tab.button then return tab.button end
		end
		return nil
	end

	local function openDrive(ctx)
		local u = UI(ctx)
		if not u then ctx:cannot("no W.UI") end
		if u.Bug and u.Bug.Shown and u.Bug.Shown() and u.Bug.Close then
			u.Bug.Close()
			ctx:advance(0.5)
		end
		if u.state and u.state.settingsOpen and u.CloseSettings then
			u.CloseSettings()
			ctx:advance(0.4)
		end
		if not (u.IsShown and u.IsShown()) then
			u.Toggle(true)
			ctx:note("open the phone")
			ctx:advance(3)
		else
			ctx:advance(4)
		end
		local drvBtn = findTabButton(ctx, "Drive")
		if drvBtn and ctx:visible(drvBtn) then
			ctx.me:clickOn(drvBtn)
			ctx:note("click the Drive tab")
			ctx:advance(0.8)
		end
		local s = u.state
		if not s or s.tab ~= "Drive" then
			if u.SelectTab then
				u.SelectTab("Drive")
				ctx:advance(0.8)
			end
		end
		if not (D(ctx) and D(ctx).ui) then ctx:cannot("Drive tab did not build") end
		if D(ctx).Mode and D(ctx).Mode() == "provider" then ctx:na("another addon drives") end
	end

	local function ensureBase(ctx)
		local drv = D(ctx)
		if drv.SheetOpen and drv.SheetOpen() then
			ctx.me:pressEscape()
			ctx:advance(0.6)
		end
		if drv.CurrentScreen and drv.CurrentScreen() ~= "console" then
			drv.ShowScreen("console")
			ctx:advance(0.6)
		end
	end

	local function clickObj(ctx, obj, label)
		if not (obj and ctx:visible(obj)) then
			ctx:cannot("target not visible: " .. tostring(label))
		end
		ctx.me:clickOn(obj)
		ctx:note("click " .. tostring(label))
		ctx:advance(0.6)
	end

	local function openWizard(ctx)
		openDrive(ctx)
		ensureBase(ctx)
		local drv = D(ctx)
		if drv.Mode() ~= "setup" then
			drv.ShowScreen("wizard")
			ctx:note("open wizard screen")
			ctx:advance(0.6)
		end
		local w = drv.ui and drv.ui.subs and drv.ui.subs.wizard
		if not (w and w.frame and w.frame:IsShown()) then
			ctx:cannot("wizard did not open")
		end
		return w
	end

	-- "Who summons?" is there only while the captain chooses it (Settings, Advanced)
	local function chooseCaster(ctx)
		DR(ctx).SetOpt("chooseCaster", true)
		ctx:note("Settings: Choose who summons, on")
	end

	-- the name box is on the Crew page
	local function openCrew(ctx)
		openDrive(ctx)
		ensureBase(ctx)
		D(ctx).ShowScreen("crew")
		ctx:note("open the Crew page")
		ctx:advance(0.8)
		local c = D(ctx).ui and D(ctx).ui.subs and D(ctx).ui.subs.crew
		if not (c and c.frame and c.frame:IsShown() and c.adder) then ctx:cannot("the Crew page did not open") end
		return c
	end
	local function addByName(ctx, c, name, label)
		if c.column and c.column.Reveal then c.column:Reveal(c.adder) ctx:advance(0.5) end
		c.adder.field:SetText(name)
		clickObj(ctx, c.adder.add, label)
	end

	local function freshCanWelcome(sit)
		return sit.saved == nil or sit.saved == "fresh"
	end

	-- 1. Non-Warlock first run
	Hunt.promise{
		id = "b4setup.first_page_non_warlock",
		area = "DriverSetup",
		text = "A non-Warlock who is not set up sees one page: with nobody there it says that a Warlock is needed, its button fills in /invite, and the page is still there afterwards.",
		source = "Wuber/UI/Driver/State.lua (D.Mode); Wuber/UI/Driver/Wizard.lua (the setup, one page)",
		kind = "scenario",
		needs = { role = "rider", group = "solo" },
		when = freshCanWelcome,
		check = function(ctx)
			noCombat(ctx)
			if ctx.me.player.class == "WARLOCK" then ctx:na("a Warlock") end
			openDrive(ctx)
			ensureBase(ctx)
			local drv = D(ctx)
			if drv.Mode() ~= "setup" then
				ctx:fail("A non-Warlock without a driver setup did not land on the setup.", "mode=" .. tostring(drv.Mode()))
			end
			if not (drv.ui.setup and drv.ui.setup:IsShown()) then
				ctx:fail("The setup is not shown on the Drive tab.")
			end
			if not hasText(ctx, "You need a Warlock") then
				ctx:fail("The setup does not tell a non-Warlock that a Warlock is needed.")
			end
			clickObj(ctx, drv.ui.subs.wizard.main, "Invite a friend")
			if UI(ctx).state.tab ~= "Drive" then
				ctx:fail("'Invite a friend' left the Drive tab.", "tab=" .. tostring(UI(ctx).state.tab))
			end
			if drv.Mode() ~= "setup" or not drv.ui.setup:IsShown() then
				ctx:fail("After 'Invite a friend' the setup is gone.")
			end
		end,
	}

	-- 2. Warlock first run in Advanced mode: the way back to the console
	Hunt.promise{
		id = "b4setup.first_page_warlock_back",
		area = "DriverSetup",
		text = "A fresh Warlock in Advanced mode sees 'You need 2 clickers', and clicking Back marks welcomed and opens the console.",
		source = "Wuber/UI/Driver/State.lua (D.Mode); Wuber/UI/Driver/Wizard.lua (Back)",
		kind = "scenario",
		needs = { role = "warlock", saved = "fresh", group = "solo", ride = "none" },
		check = function(ctx)
			noCombat(ctx)
			if ctx.W.SetAdvanced then ctx.W.SetAdvanced(true) end
			local c = ctx.W.Char and ctx.W.Char()
			if not c then ctx:cannot("no character table") end
			c.wizard = nil
			c.welcomed = nil
			if DR(ctx).IsOpen() then
				DR(ctx).SetOpen(false)
				ctx:advance(0.5)
			end
			openDrive(ctx)
			ensureBase(ctx)
			local drv = D(ctx)
			if drv.Mode() ~= "setup" then
				ctx:fail("A fresh Warlock in Advanced mode did not see the setup.", "mode=" .. tostring(drv.Mode()))
			end
			if not hasText(ctx, "You need 2 clickers") then
				ctx:fail("The setup does not tell a Warlock on their own that two clickers are needed.")
			end
			clickObj(ctx, drv.ui.subs.wizard.back, "Back")
			if c.welcomed ~= true then
				ctx:fail("Clicking Back did not mark the character as welcomed.")
			end
			if drv.Mode() ~= "console" or not (drv.ui.console and drv.ui.console:IsShown()) then
				ctx:fail("Clicking Back did not switch to the Drive console.")
			end
		end,
	}

	-- 3. Nobody without a Warlock can start
	Hunt.promise{
		id = "b4setup.non_warlock_never_starts_alone",
		area = "DriverSetup",
		text = "On the setup a non-Warlock with nobody there has no Start, and its button does not open the driver.",
		source = "Wuber/UI/Driver/Wizard.lua (the one button)",
		kind = "scenario",
		needs = { role = "rider", group = "solo" },
		when = freshCanWelcome,
		check = function(ctx)
			noCombat(ctx)
			if ctx.me.player.class == "WARLOCK" then ctx:na("a Warlock") end
			local w = openWizard(ctx)
			if hasText(ctx, "^Start$") then
				ctx:fail("A non-Warlock without a Warlock sees Start.")
			end
			clickObj(ctx, w.main, "the setup's button")
			if DR(ctx).IsOpen() then
				ctx:fail("The setup's button opened a driver who has nobody who can summon.")
			end
		end,
	}

	-- 4. A Warlock alone: one button, and it does not open them without helpers
	Hunt.promise{
		id = "b4setup.warlock_alone_finds_helpers",
		area = "DriverSetup",
		text = "On the setup a Warlock on their own has one button, 'Invite a friend', and nothing to choose: it fills in /invite and opens nobody.",
		source = "Wuber/UI/Driver/Wizard.lua (the one button)",
		kind = "scenario",
		needs = { role = "warlock", saved = "fresh", group = "solo", ride = "none" },
		check = function(ctx)
			noCombat(ctx)
			local w = openWizard(ctx)
			if hasText(ctx, "Who summons") then
				ctx:fail("The setup asks a Warlock who summons.")
			end
			if not hasText(ctx, "^Invite a friend$") then
				ctx:fail("The setup of a Warlock on their own has no 'Invite a friend'.")
			end
			clickObj(ctx, w.main, "Invite a friend")
			if UI(ctx).state.tab ~= "Drive" or DR(ctx).IsOpen() then
				ctx:fail("'Invite a friend' left the setup or opened the driver.", "tab=" .. tostring(UI(ctx).state.tab))
			end
		end,
	}

	-- 5. Back from the setup opened again
	Hunt.promise{
		id = "b4setup.wizard_back_leaves",
		area = "DriverSetup",
		text = "Run the setup again: it is one page, and Back leaves it for the console.",
		source = "Wuber/UI/Driver/Wizard.lua (Back)",
		kind = "scenario",
		needs = { role = "warlock" },
		check = function(ctx)
			noCombat(ctx)
			if ctx.W.SetAdvanced then ctx.W.SetAdvanced(true) end
			local w = openWizard(ctx)
			if w.step ~= 1 then
				ctx:fail("The setup did not open on its one page.", "step=" .. tostring(w.step))
			end
			clickObj(ctx, w.back, "Back")
			if D(ctx).CurrentScreen() ~= "console" or D(ctx).Mode() ~= "console" then
				ctx:fail("Clicking Back did not leave the setup.", "screen=" .. tostring(D(ctx).CurrentScreen()))
			end
		end,
	}

	-- 6. Crew page: Add by name refuses an empty or invalid name
	Hunt.promise{
		id = "b4setup.bad_name_refused",
		area = "DriverSetup",
		text = "On the Crew page, submitting an empty or invalid name in Add by name does not send an offer or list the name.",
		source = "Wuber/UI/Driver/Wizard.lua (AddTyped); Wuber/UI/Driver/Crew.lua",
		kind = "scenario",
		needs = { role = "warlock" },
		check = function(ctx)
			noCombat(ctx)
			local c = openCrew(ctx)
			local function count() local n = 0 for _ in pairs(DR(ctx).offers or {}) do n = n + 1 end return n end
			local before = count()
			addByName(ctx, c, "", "Add (empty)")
			if count() ~= before then
				ctx:fail("Submitting an empty name sent a crew offer.")
			end
			addByName(ctx, c, "123", "Add (invalid '123')")
			if count() ~= before or DR(ctx).offers and DR(ctx).offers["123"] then
				ctx:fail("An invalid name ('123') created a crew offer.")
			end
		end,
	}

	-- 7. Crew page: Add by name with a valid player sends an offer
	Hunt.promise{
		id = "b4setup.add_by_name_sends_offer",
		area = "DriverSetup",
		text = "On the Crew page, adding a valid player name sends a crew offer and shows 'Waiting' under the name.",
		source = "Wuber/UI/Driver/Wizard.lua (AddTyped, Person); Wuber/UI/Driver/Crew.lua",
		kind = "scenario",
		needs = { role = "warlock" },
		check = function(ctx)
			noCombat(ctx)
			local targetName = "Bea Jones"
			if not ctx.w:player(targetName) then
				ctx.w:addBot(targetName, { class = "MAGE", online = true })
			end
			local c = openCrew(ctx)
			addByName(ctx, c, targetName, "Add " .. targetName)
			local key = ctx.W.Key(targetName)
			if not (DR(ctx).offers and DR(ctx).offers[key]) then
				ctx:fail("Adding a valid player name did not record a crew offer.")
			end
			if not hasText(ctx, "^Waiting$") then
				ctx:fail("The Crew page does not say 'Waiting' after adding Bea Jones.")
			end
		end,
	}

	-- 8. The setup takes nobody and opens nobody while helpers are missing
	Hunt.promise{
		id = "b4setup.no_start_with_nobody",
		area = "DriverSetup",
		text = "On the setup with nobody in the group there is no Start, and its button takes nobody into the crew: riders see nothing until the helpers are there.",
		source = "Wuber/UI/Driver/Wizard.lua (the one button)",
		kind = "scenario",
		needs = { role = "warlock", saved = "fresh", group = "solo", ride = "none" },
		check = function(ctx)
			noCombat(ctx)
			local w = openWizard(ctx)
			if hasText(ctx, "^Start$") then
				ctx:fail("A Warlock with nobody in the group sees Start.")
			end
			local before = #DR(ctx).Crew()
			clickObj(ctx, w.main, "the setup's button")
			if #DR(ctx).Crew() ~= before then
				ctx:fail("The setup's button took somebody into the crew with nobody in the group.")
			end
			-- (a test build may drive alone: W.LabPrivate)
			if DR(ctx).IsOpen() and not DR(ctx).CrewStops() and not ctx.W.LabPrivate() then
				ctx:fail("The setup's button opened a driver without helpers for riders.")
			end
		end,
	}

	-- 9. Start marks the setup complete, opens the console, and persists across reload
	Hunt.promise{
		id = "b4setup.start_saves_and_persists",
		area = "DriverSetup",
		text = "Clicking Start with two friends in the group marks the setup complete, the player can summon, the console is there, and it is still there after /reload.",
		source = "Wuber/UI/Driver/Wizard.lua (Start); Wuber/UI/Driver/State.lua (D.Mode)",
		kind = "scenario",
		needs = { role = "warlock", saved = "fresh", group = "solo", ride = "none" },
		check = function(ctx)
			noCombat(ctx)
			local names = { "Wiz Friend", "Wiz Mate" }
			for _, n in ipairs(names) do
				if not ctx.w:player(n) then ctx.w:addBot(n, { spot = ctx.me.player.spot, class = "MAGE" }) end
			end
			ctx.w:group({ ctx.name, names[1], names[2] })
			ctx:advance(2)
			if DR(ctx).IsOpen() then DR(ctx).SetOpen(false) ctx:advance(1) end
			local w = openWizard(ctx)
			if not hasText(ctx, "^Start$") then ctx:cannot("no Start with two friends in the group") end
			clickObj(ctx, w.main, "Start")
			ctx:advance(1)
			local c = ctx.W.Char and ctx.W.Char()
			if not (c and c.wizard == true) then
				ctx:fail("Clicking Start did not save wizard = true.")
			end
			if D(ctx).CurrentScreen() ~= "console" or D(ctx).Mode() ~= "console" then
				ctx:fail("Clicking Start did not lead to the Drive console.", "screen=" .. tostring(D(ctx).CurrentScreen()))
			end
			local can, why = DR(ctx).CanCast(ctx.W.myKey)
			if ctx.me.player.shards and ctx.me.player.shards > 0 and not can then
				ctx:fail("After Start the Warlock can't summon.", tostring(why))
			end
			ctx:reload()
			ctx:advance(2)
			openDrive(ctx)
			if D(ctx).Mode() ~= "console" then
				ctx:fail("After /reload, a driver who pressed Start was sent back to the setup.", "mode=" .. tostring(D(ctx).Mode()))
			end
		end,
	}

	-- 10. Wizard Step 3: Reordering two Warlock summoners and toggling "Whoever clicks first"
	Hunt.promise{
		id = "b4setup.wizard_step3_reorder_and_whoever_first",
		area = "DriverSetup",
		text = "With 'Choose who summons' on, on Step 3 with two Warlocks in the crew, the up/down arrows reorder main caster and 'Whoever clicks first' toggles caster mode.",
		source = "Wuber/UI/Driver/Wizard.lua:548-576,638-685",
		kind = "scenario",
		needs = { role = "warlock", saved = "fresh" },
		check = function(ctx)
			noCombat(ctx)
			local allyName = "Cal Brown"
			if not ctx.w:player(allyName) then
				ctx.w:addBot(allyName, { class = "WARLOCK", online = true })
			end
			local allyKey = ctx.W.Key(allyName)
			DR(ctx).AddPlainHelper(allyName, "lock")
			chooseCaster(ctx)
			ctx:advance(0.5)
			local w = openWizard(ctx)
			D(ctx).ShowScreen("wizard", 3)
			ctx:advance(0.6)
			if w.step ~= 3 then ctx:cannot("did not reach Step 3") end
			-- Tick all Warlocks if not already ticked
			local foundSecond = false
			for _, r in ipairs(w.summoners.list) do
				if r:IsShown() and r.p then
					if r.p.key == allyKey then foundSecond = true end
					if r.toggle and not r.toggle.on then
						clickObj(ctx, r.toggle, "tick summoner " .. tostring(r.p.key))
					end
				end
			end
			if not foundSecond then
				ctx:fail("The Warlock crewmate did not appear in Step 3's summoner list.")
			end
			if #w.order < 2 then
				ctx:fail("Expected 2 Warlocks in summoner order after ticking both.", "count=" .. tostring(#w.order))
			end
			local firstBefore = w.order[1]
			-- Click down arrow on the first row
			local firstRow = w.summoners.list[1]
			if not (firstRow and firstRow:IsShown() and firstRow.down and firstRow.down:IsShown()) then
				ctx:fail("The first summoner row does not show a down arrow when two Warlocks are ticked.")
			end
			clickObj(ctx, firstRow.down, "move first summoner down")
			if w.order[1] == firstBefore then
				ctx:fail("Clicking the down arrow did not swap the first summoner with the second.")
			end
			-- "Whoever clicks first" should be visible with 2+ ticked
			if not (w.any and w.any:IsShown()) then
				ctx:fail("'Whoever clicks first' is hidden when two Warlocks are ticked.")
			end
			-- (it is on to begin with: nothing changes until the driver chooses)
			local c = ctx.W.Char and ctx.W.Char()
			for _, want in ipairs(c.caster == "-" and { false, true, false } or { true, false }) do
				clickObj(ctx, w.any, "Whoever clicks first (" .. (want and "on" or "off") .. ")")
				if (c.caster == "-") ~= want then
					ctx:fail("Clicking 'Whoever clicks first' did not switch it " .. (want and "on." or "off."), "caster=" .. tostring(c.caster))
				end
			end
		end,
	}

	-- 11. Wizard direct entry to Step 3 via D.ShowScreen("wizard", 3)
	Hunt.promise{
		id = "b4setup.wizard_enter_step3_direct",
		area = "DriverSetup",
		text = "With 'Choose who summons' on, opening the wizard with step 3 lands directly on Step 3 ('Who summons?') with CurrentScreen() == 'wizard'.",
		source = "Wuber/UI/Driver/Wizard.lua:863-878",
		kind = "scenario",
		needs = { role = "warlock" },
		check = function(ctx)
			noCombat(ctx)
			openDrive(ctx)
			ensureBase(ctx)
			chooseCaster(ctx)
			D(ctx).ShowScreen("wizard", 3)
			ctx:advance(0.6)
			if D(ctx).CurrentScreen() ~= "wizard" then
				ctx:fail("CurrentScreen() is not 'wizard' after ShowScreen('wizard', 3).", "screen=" .. tostring(D(ctx).CurrentScreen()))
			end
			local w = D(ctx).ui and D(ctx).ui.subs and D(ctx).ui.subs.wizard
			if not (w and w.step == 3) then
				ctx:fail("ShowScreen('wizard', 3) did not open on Step 3.", "step=" .. tostring(w and w.step))
			end
			if not hasText(ctx, "Who summons%?") then
				ctx:fail("Direct Step 3 entry does not display 'Who summons?'.")
			end
		end,
	}

	-- 12. Driver screen switcher: Your business rows -> sub-screens -> Back to console
	Hunt.promise{
		id = "b4setup.switcher_business_rows_and_back",
		area = "DriverSetup",
		text = "Clicking each 'Your business' row on the console opens its screen and clicking Back returns to the console.",
		source = "Wuber/UI/Driver/Build.lua:589-594; Wuber/UI/Driver/Console.lua:79-138; Wuber/UI/Driver/Screens.lua:148-151",
		kind = "scenario",
		needs = { role = "warlock" },
		check = function(ctx)
			noCombat(ctx)
			openDrive(ctx)
			ensureBase(ctx)
			local drv = D(ctx)
			if drv.Mode() ~= "console" then ctx:na("not on console mode") end
			local con = drv.ui.console
			local checks = {
				{ key = "crew", screen = "crew" },
				{ key = "blocked", screen = "blocked" },
				{ key = "earnings", screen = "earnings" },
				{ key = "customers", screen = "customers" },
			}
			checks[#checks + 1] = { key = "messages", screen = "messages" }
			for _, item in ipairs(checks) do
				if con.scroll and con.scroll.ScrollTo then
					con.scroll:ScrollTo(9999, true)
					ctx:advance(0.2)
				end
				local row = con.links[item.key]
				if not (row and row:IsShown()) then
					ctx:fail("Your business row '" .. item.key .. "' is not shown on the console.")
				end
				clickObj(ctx, row, "Your business: " .. item.key)
				if drv.CurrentScreen() ~= item.screen then
					ctx:fail("Clicking '" .. item.key .. "' did not switch to '" .. item.screen .. "'.", "got=" .. tostring(drv.CurrentScreen()))
				end
				local scr = drv.ui.subs and drv.ui.subs[item.screen]
				if not (scr and scr.frame and scr.frame:IsShown()) then
					ctx:fail("Screen frame for '" .. item.screen .. "' is not shown after clicking '" .. item.key .. "'.")
				end
				clickObj(ctx, scr.back, "Back from " .. item.screen)
				if drv.CurrentScreen() ~= "console" then
					ctx:fail("Clicking Back on '" .. item.screen .. "' did not return to 'console'.", "got=" .. tostring(drv.CurrentScreen()))
				end
			end
		end,
	}

	-- 13. Driver mode bar: switching between Sell summons and Raid summons
	Hunt.promise{
		id = "b4setup.switcher_mode_bar_sell_and_raid",
		area = "DriverSetup",
		text = "Clicking 'Raid summons' and 'Sell summons' on the mode bar switches DR.Mode() between 'raid' and 'sell'.",
		source = "Wuber/UI/Driver/Build.lua:628-638,705-713; Wuber/UI/Driver/Draw.lua:237-240",
		kind = "scenario",
		needs = { role = "warlock" },
		check = function(ctx)
			noCombat(ctx)
			if ctx.W.SetAdvanced then ctx.W.SetAdvanced(true) end
			openDrive(ctx)
			ensureBase(ctx)
			local drv = D(ctx)
			if drv.Mode() ~= "console" then ctx:na("not on console mode") end
			local seg = drv.ui.console and drv.ui.console.modeBar
			if not (seg and seg:IsShown() and seg.buttons and #seg.buttons >= 2) then
				ctx:na("mode bar not shown")
			end
			local sellBtn, raidBtn = seg.buttons[1], seg.buttons[2]
			clickObj(ctx, raidBtn, "Raid summons")
			if DR(ctx).Mode() ~= "raid" then
				ctx:fail("Clicking 'Raid summons' did not switch DR.Mode() to 'raid'.", "mode=" .. tostring(DR(ctx).Mode()))
			end
			clickObj(ctx, sellBtn, "Sell summons")
			if DR(ctx).Mode() ~= "sell" then
				ctx:fail("Clicking 'Sell summons' did not switch DR.Mode() back to 'sell'.", "mode=" .. tostring(DR(ctx).Mode()))
			end
		end,
	}
end
