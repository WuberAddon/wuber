-- Bug hunt wave 4 promises for UI.Driver.Mini (Wuber/UI/Driver/Mini.lua).
-- Prefix: b10mini.
return function(Hunt)
	local function D(ctx) return ctx.W.Driver end
	local function DR(ctx) return ctx.W.Drive end
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function onScreen(ctx) return table.concat(ctx:texts(), " | ") end

	local function getOfferCard(ctx)
		return ctx.me.env.WuberCrewOffer or (D(ctx) and D(ctx).kit and D(ctx).kit.offer)
	end
	local function getMini(ctx)
		return ctx.me.env.WuberDriveMini or (D(ctx) and D(ctx).kit and D(ctx).kit.mini)
	end

	Hunt.promise{
		id = "b10mini.crew_offer_shows_card_with_yes_no_hide",
		area = "DriverMini",
		text = "Showing a crew offer displays WuberCrewOffer with Yes, No thanks, and Hide them buttons.",
		source = "Wuber/UI/Driver/Mini.lua:46-110,150-210",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local UI = ctx.W.UI
			if not (UI and UI.CrewOffer) then ctx:cannot("no UI.CrewOffer") end
			local ok = UI.CrewOffer("Mia-Realm", "Dalaran")
			ctx:note("show crew offer from Mia-Realm")
			ctx:advance(0.3)
			local f = getOfferCard(ctx)
			if not ok or not (f and f:IsShown()) then
				ctx:fail("UI.CrewOffer did not show the crew offer card.", onScreen(ctx))
			end
			if not (f.yes:IsShown() and f.no:IsShown() and f.never:IsShown()) then
				ctx:fail("Crew offer card is missing Yes, No thanks, or Hide them.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b10mini.crew_offer_raid_uses_raid_copy",
		area = "DriverMini",
		text = "A raid summon offer shows 'Summon for <name>'s raid?' instead of crew offer wording.",
		source = "Wuber/UI/Driver/Mini.lua:158-163",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx.W.UI.CrewOffer("Mia-Realm", "raid")
			ctx:advance(0.3)
			local f = getOfferCard(ctx)
			if not (f and f:IsShown()) then ctx:fail("Raid crew offer card did not show.", onScreen(ctx)) end
			local title = f.title:GetText() or ""
			if not title:find("Summon for Mia's raid?", 1, true) then
				ctx:fail("Raid offer card did not show raid title.", "title=" .. title)
			end
		end,
	}

	Hunt.promise{
		id = "b10mini.crew_offer_no_thanks_dismisses_card",
		area = "DriverMini",
		text = "Clicking 'No thanks' on a crew offer dismisses the card without hiding the sender.",
		source = "Wuber/UI/Driver/Mini.lua:82-94",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx.W.UI.CrewOffer("Mia-Realm", "Dalaran")
			ctx:advance(0.3)
			local f = getOfferCard(ctx)
			if not (f and ctx:visible(f.no)) then ctx:na("No thanks button not visible") end
			ctx.me:clickOn(f.no)
			ctx:note("click No thanks on crew offer")
			ctx:advance(0.3)
			if f.from ~= nil then
				ctx:fail("Clicking No thanks did not clear the pending offer sender.", "from=" .. tostring(f.from))
			end
			local hidden = ctx.W.db and ctx.W.db.hidden
			if type(hidden) == "table" and hidden["mia-realm"] then
				ctx:fail("Clicking No thanks hid the sender in W.db.hidden.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b10mini.crew_offer_hide_them_marks_sender_hidden",
		area = "DriverMini",
		text = "Clicking 'Hide them' on a crew offer dismisses the card and adds the sender to W.db.hidden.",
		source = "Wuber/UI/Driver/Mini.lua:96-101",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx.W.UI.CrewOffer("Mia-Realm", "Dalaran")
			ctx:advance(0.3)
			local f = getOfferCard(ctx)
			if not (f and ctx:visible(f.never)) then ctx:na("Hide them button not visible") end
			ctx.me:clickOn(f.never)
			ctx:note("click Hide them on crew offer")
			ctx:advance(0.3)
			local k = ctx.W.Key("Mia-Realm")
			if not (ctx.W.db and type(ctx.W.db.hidden) == "table" and ctx.W.db.hidden[k]) then
				ctx:fail("Clicking Hide them did not add the sender to W.db.hidden.", "key=" .. tostring(k))
			end
		end,
	}

	Hunt.promise{
		id = "b10mini.crew_offer_expires_after_sixty_visible_seconds",
		area = "DriverMini",
		text = "An unanswered crew offer puts itself away after 60 visible seconds.",
		source = "Wuber/UI/Driver/Mini.lua:182-196",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx.W.UI.CrewOffer("Mia-Realm", "Dalaran")
			ctx:advance(0.3)
			local f = getOfferCard(ctx)
			if not (f and f:IsShown()) then ctx:na("offer card did not show") end
			ctx:advance(62)
			if f.from ~= nil or f:IsShown() then
				ctx:fail("Unanswered crew offer stayed open after 62 visible seconds.", "seen=" .. tostring(f.seen))
			end
		end,
	}

	Hunt.promise{
		id = "b10mini.show_drive_opens_drive_tab_and_screen",
		area = "DriverMini",
		text = "Calling UI.ShowDrive('messages') opens the Drive tab and switches to the Messages screen.",
		source = "Wuber/UI/Driver/Mini.lua:557-564",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			if not (ctx.W.UI.IsShown and ctx.W.UI.IsShown()) then
				ctx.W.UI.Toggle(true)
				ctx:advance(2.5)
			end
			local ok = ctx.W.UI.ShowDrive("messages")
			ctx:advance(0.5)
			if not ok or not ctx.W.UI.IsShown() then
				ctx:fail("UI.ShowDrive('messages') did not open the Wuber window.", "")
			end
			if D(ctx).CurrentScreen() ~= "messages" then
				ctx:fail("UI.ShowDrive('messages') did not switch to messages.", "screen=" .. tostring(D(ctx).CurrentScreen()))
			end
		end,
	}

	Hunt.promise{
		id = "b10mini.drive_summary_nil_when_locked_or_non_driver",
		area = "DriverMini",
		text = "UI.DriveSummary returns nil when the player is locked out of driving (e.g. a non-Warlock).",
		source = "Wuber/UI/Driver/Mini.lua:569-572",
		kind = "scenario",
		needs = { role = "rider" },
		check = function(ctx)
			if not DR(ctx).Lock() then ctx:na("rider is not locked out of driving") end
			local sum = ctx.W.UI.DriveSummary()
			if sum ~= nil then
				ctx:fail("UI.DriveSummary returned a summary for a non-driver.", "sum=" .. tostring(sum))
			end
		end,
	}

	Hunt.promise{
		id = "b10mini.drive_summary_reports_open_paused_closed",
		area = "DriverMini",
		text = "For a Warlock driver, UI.DriveSummary reflects Closed, Open, and Paused states.",
		source = "Wuber/UI/Driver/Mini.lua:569-587",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.group ~= "raid" end,
		check = function(ctx)
			if DR(ctx).Lock() then ctx:na("driving locked") end
			if not D(ctx).SetOnline(false) and DR(ctx).SetOpen then DR(ctx).SetOpen(false) end
			local sClosed = ctx.W.UI.DriveSummary()
			if not (type(sClosed) == "string" and sClosed:find("closed", 1, true) or (sClosed and sClosed:find("Closed", 1, true))) then
				ctx:fail("UI.DriveSummary did not report closed when offline.", "got=" .. tostring(sClosed))
			end
			D(ctx).SetOnline(true)
			D(ctx).SetPaused(false)
			local sOpen = ctx.W.UI.DriveSummary()
			if not (type(sOpen) == "string" and sOpen:find("Open", 1, true)) then
				ctx:fail("UI.DriveSummary did not report Open when online.", "got=" .. tostring(sOpen))
			end
			D(ctx).SetPaused(true)
			local sPaused = ctx.W.UI.DriveSummary()
			if not (type(sPaused) == "string" and sPaused:find("Paused", 1, true)) then
				ctx:fail("UI.DriveSummary did not report Paused when paused.", "got=" .. tostring(sPaused))
			end
		end,
	}

	Hunt.promise{
		id = "b10mini.drive_wants_click_false_when_paused",
		area = "DriverMini",
		text = "UI.DriveWantsClick returns false while the driver is paused.",
		source = "Wuber/UI/Driver/Mini.lua:590-595",
		kind = "scenario",
		needs = { role = "warlock" },
		check = function(ctx)
			if DR(ctx).Lock() then ctx:na("driving locked") end
			D(ctx).SetOnline(true)
			D(ctx).SetPaused(true)
			if ctx.W.UI.DriveWantsClick() then
				ctx:fail("UI.DriveWantsClick returned true while paused.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b10mini.mini_hides_when_world_map_opens",
		area = "DriverMini",
		text = "When the floating mini console is shown, opening WorldMapFrame hides it.",
		source = "Wuber/UI/Driver/Mini.lua:300-307,321-326,633-638",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			D(ctx).SetOnline(true)
			ctx:advance(0.6)
			local m = getMini(ctx)
			if not (m and m:IsShown()) then ctx:na("floating mini console not shown") end
			local wm = ctx.me.env.WorldMapFrame
			if not (wm and wm.Show) then ctx:na("no WorldMapFrame") end
			wm:Show()
			D(ctx).UpdateMini()
			if m:IsShown() then
				ctx:fail("Floating mini console stayed visible while WorldMapFrame was open.", "")
			end
			wm:Hide()
		end,
	}

	Hunt.promise{
		id = "b10mini.mini_pause_button_toggles_paused",
		area = "DriverMini",
		text = "Clicking Pause on the floating mini console pauses the driver and switches the button label to Resume.",
		source = "Wuber/UI/Driver/Mini.lua:231-237,354,438",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			D(ctx).SetOnline(true)
			D(ctx).SetPaused(false)
			ctx:advance(0.6)
			local m = getMini(ctx)
			if not (m and m:IsShown() and ctx:visible(m.pause)) then ctx:na("mini Pause button not visible") end
			ctx.me:clickOn(m.pause)
			ctx:note("click Pause on mini console")
			ctx:advance(0.4)
			if DR(ctx).IsPaused() ~= true then
				ctx:fail("Clicking Pause on the mini console did not pause the driver.", "")
			end
			local lbl = m.pause.label and m.pause.label:GetText() or ""
			if lbl ~= "Resume" then
				ctx:fail("Mini Pause button label did not change to Resume after pausing.", "label=" .. lbl)
			end
		end,
	}
end
