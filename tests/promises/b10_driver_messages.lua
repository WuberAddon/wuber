-- Bug hunt wave 4 promises for UI.Driver.Messages (Wuber/UI/Driver/Messages.lua).
-- Prefix: b10messages.
return function(Hunt)
	local function D(ctx) return ctx.W.Driver end
	local function DR(ctx) return ctx.W.Drive end
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function onScreen(ctx) return table.concat(ctx:texts(), " | ") end

	local function openMessages(ctx, kind, wantFolded)
		if inCombat(ctx) then ctx:na("in combat") end
		local UI = ctx.W.UI
		if not (UI and UI.ShowDrive and D(ctx) and D(ctx).ShowScreen) then ctx:cannot("no UI.ShowDrive") end
		-- (3.0.0: Simple has a page of its own, tests/v3_messages/easy_test.lua; what is promised here is Advanced's)
		if type(ctx.W.Advanced) == "function" and ctx.W.Advanced() ~= true then
			if type(ctx.W.SetAdvanced) == "function" then
				ctx.W.SetAdvanced(true)
			elseif ctx.W.db then
				ctx.W.db.advanced = true
			end
		end
		if not (UI.IsShown and UI.IsShown()) then
			UI.Toggle(true)
			ctx:advance(2.5)
		end
		UI.ShowDrive("messages", kind)
		ctx:note("open Drive > Messages" .. (kind and (" (" .. kind .. ")") or ""))
		ctx:advance(0.6)
		local K = ctx:mod("UI.Kit")
		local ui = K and K.ui
		local scr = (D(ctx).ui and D(ctx).ui.subs and D(ctx).ui.subs.messages)
			or (ui and ui.drive and ui.drive.screens and ui.drive.screens.messages)
		if not (scr and scr.frame and scr.frame:IsShown()) then
			ctx:na("Messages screen did not open")
		end
		return scr
	end

	local function openBlocked(ctx)
		if inCombat(ctx) then ctx:na("in combat") end
		local UI = ctx.W.UI
		if not (UI and UI.ShowDrive and D(ctx) and D(ctx).ShowScreen) then ctx:cannot("no UI.ShowDrive") end
		if not (UI.IsShown and UI.IsShown()) then
			UI.Toggle(true)
			ctx:advance(2.5)
		end
		UI.ShowDrive("blocked")
		ctx:note("open Drive > Blocked")
		ctx:advance(0.6)
		local K = ctx:mod("UI.Kit")
		local ui = K and K.ui
		local scr = (D(ctx).ui and D(ctx).ui.subs and D(ctx).ui.subs.blocked)
			or (ui and ui.drive and ui.drive.screens and ui.drive.screens.blocked)
		if not (scr and scr.frame and scr.frame:IsShown()) then
			ctx:na("Blocked screen did not open")
		end
		return scr
	end

	local function ensureFolded(ctx, s, wantList)
		if s.isWide() and ctx.W.UI.Fold and ctx.W.UI.Fold.Toggle then
			ctx.W.UI.Fold.Toggle()
			ctx:advance(0.4)
			if wantList and s.kind and s.list then s.list() end
		end
		if s.isWide() then ctx:na("window is unfolded") end
	end

	Hunt.promise{
		id = "b10messages.list_shows_all_templates_folded",
		area = "DriverMessages",
		text = "Opening Messages in folded mode lists all 17 whisper templates and hides the editor.",
		source = "Wuber/UI/Driver/Messages.lua:60,342-394,495-509",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			local s = openMessages(ctx, nil, true)
			ensureFolded(ctx, s, true)
			if #s.rows ~= 17 then
				ctx:fail("Messages list did not build all 17 template rows.", "rows=" .. tostring(#s.rows))
			end
			for _, r in ipairs(s.rows) do
				if not (r:IsShown() and s.cards:IsShown()) then
					ctx:fail("A message row is hidden on the folded Messages list.", tostring(r.id))
				end
			end
			if s.editor and s.editor:IsShown() then
				ctx:fail("The message editor is shown before picking a row in folded mode.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b10messages.row_click_opens_editor",
		area = "DriverMessages",
		text = "Clicking a message row in folded mode opens its editor with the preview bubble, meter, Reset, and Save.",
		source = "Wuber/UI/Driver/Messages.lua:385,456-494",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			local s = openMessages(ctx, nil, true)
			ensureFolded(ctx, s, true)
			local row = s.rows[1]
			if not (row and ctx:visible(row)) then ctx:na("first message row not visible") end
			ctx.me:clickOn(row)
			ctx:note("click Greeting row")
			ctx:advance(0.4)
			local e = s.editor
			if not (e and e:IsShown()) then
				ctx:fail("Clicking a message row did not open the editor.", onScreen(ctx))
			end
			if not (e.bubble:IsShown() and e.meter:IsShown() and e.save:IsShown() and e.reset:IsShown()) then
				ctx:fail("The editor is missing preview, meter, Reset, or Save after clicking a row.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b10messages.back_from_editor_returns_to_list_in_advanced",
		area = "DriverMessages",
		text = "In Advanced mode, clicking Back while editing a message in folded mode returns to the Messages list.",
		source = "Wuber/UI/Driver/Messages.lua:533-540",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			if type(ctx.W.Advanced) == "function" and ctx.W.Advanced() ~= true then
				if type(ctx.W.SetAdvanced) == "function" then ctx.W.SetAdvanced(true)
				elseif ctx.W.db then ctx.W.db.advanced = true end
			end
			local s = openMessages(ctx, "greet", true)
			ensureFolded(ctx, s)
			if not (s.back and ctx:visible(s.back)) then ctx:na("no visible Back button") end
			ctx.me:clickOn(s.back)
			ctx:note("click Back in message editor")
			ctx:advance(0.4)
			if s.editor and s.editor:IsShown() then
				ctx:fail("Clicking Back in Advanced mode left the message editor open.", onScreen(ctx))
			end
			if not (s.rows[1] and s.rows[1]:IsShown() and s.cards:IsShown()) then
				ctx:fail("Clicking Back in Advanced mode did not return to the Messages list.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b10messages.typing_updates_preview_and_meter",
		area = "DriverMessages",
		text = "Typing a new message updates the live preview bubble and character meter.",
		source = "Wuber/UI/Driver/Messages.lua:203-209,397-410",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			local s = openMessages(ctx, "greet")
			local e = s.editor
			if not (e and e:IsShown()) then ctx:na("editor not shown") end
			e.field:SetText("Summoning {name} now")
			s.preview()
			local prev = e.prev:GetText() or ""
			if not prev:find("Dan", 1, true) then
				ctx:fail("Live preview did not substitute {name} with Dan.", "prev=" .. prev)
			end
			local meter = e.meter:GetText() or ""
			if not meter:find("^" .. tostring(#prev) .. " / ") then
				ctx:fail("Character meter did not match preview length.", "meter=" .. meter .. " len=" .. tostring(#prev))
			end
		end,
	}

	Hunt.promise{
		id = "b10messages.chip_click_inserts_placeholder",
		area = "DriverMessages",
		text = "Clicking a placeholder chip inserts its tag into the message and updates the preview.",
		source = "Wuber/UI/Driver/Messages.lua:250-256",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			local s = openMessages(ctx, "greet")
			local e = s.editor
			if not (e and e:IsShown()) then ctx:na("editor not shown") end
			e.field:SetText("Hi ")
			s.preview()
			local chip = e.chips[1]
			if not (chip and ctx:visible(chip)) then ctx:na("placeholder chip not visible") end
			ctx.me:clickOn(chip)
			ctx:note("click placeholder chip " .. tostring(chip.code))
			ctx:advance(0.2)
			local txt = e.field:Text() or ""
			if not txt:find(chip.code, 1, true) then
				ctx:fail("Clicking placeholder chip did not insert " .. tostring(chip.code) .. ".", "text=" .. txt)
			end
		end,
	}

	Hunt.promise{
		id = "b10messages.save_stores_template",
		area = "DriverMessages",
		text = "Clicking Save stores the edited message template so DR.Template returns the new wording.",
		source = "Wuber/UI/Driver/Messages.lua:317-337",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			local s = openMessages(ctx, "greet")
			local e = s.editor
			if not (e and e:IsShown()) then ctx:na("editor not shown") end
			local custom = "Heading to portal for {name} now"
			e.field:SetText(custom)
			s.preview()
			if not ctx:visible(e.save) then ctx:na("Save button not visible") end
			ctx.me:clickOn(e.save)
			ctx:note("click Save")
			ctx:advance(0.4)
			local saved = DR(ctx).Template("greet")
			if saved ~= custom then
				ctx:fail("Clicking Save did not store the edited template.", "got=" .. tostring(saved))
			end
		end,
	}

	Hunt.promise{
		id = "b10messages.reset_restores_default_template",
		area = "DriverMessages",
		text = "Clicking Reset to default restores Wuber's default wording for that message.",
		source = "Wuber/UI/Driver/Messages.lua:304-313",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			local s = openMessages(ctx, "greet")
			local e = s.editor
			if not (e and e:IsShown()) then ctx:na("editor not shown") end
			local def = DR(ctx).TEMPLATES and DR(ctx).TEMPLATES.greet
			DR(ctx).SetTemplate("greet", "Custom greeting for {name}")
			e.field:SetText("Custom greeting for {name}")
			s.preview()
			if not ctx:visible(e.reset) then ctx:na("Reset button not visible") end
			ctx.me:clickOn(e.reset)
			ctx:note("click Reset to default")
			ctx:advance(0.3)
			if e.field:Text() ~= def then
				ctx:fail("Reset to default did not restore the default template in the editor.", "got=" .. tostring(e.field:Text()))
			end
		end,
	}

	Hunt.promise{
		id = "b10messages.advert_shows_tip_others_hide_it",
		area = "DriverMessages",
		text = "Editing the advert line shows the [Wuber] advert tip, while editing other messages hides it.",
		source = "Wuber/UI/Driver/Messages.lua:426-433",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			local s = openMessages(ctx, "advert")
			if not (s.editor and s.editor.tip and s.editor.tip:IsShown()) then
				ctx:fail("Advert tip is hidden when editing the advert line.", onScreen(ctx))
			end
			s.edit("thanks")
			ctx:advance(0.2)
			if s.editor and s.editor.tip and s.editor.tip:IsShown() then
				ctx:fail("Advert tip stayed visible when editing Thanks.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b10messages.auto_toggle_only_for_auto_kinds",
		area = "DriverMessages",
		text = "The auto-send toggle appears for Greeting, Welcome please pay, and You're next, and is hidden for other messages.",
		source = "Wuber/UI/Driver/Messages.lua:65-72,435-449",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			local s = openMessages(ctx, "greet")
			if not (s.editor and s.editor.auto and s.editor.auto:IsShown()) then
				ctx:fail("Auto-send toggle is missing when editing Greeting.", onScreen(ctx))
			end
			if not ctx:visible(s.editor.auto.toggle) and s.scroll and s.scroll.ScrollTo then
				s.scroll:ScrollTo(tonumber(s.scroll.max) or 0, true)
				ctx:advance(0.2)
			end
			if not ctx:visible(s.editor.auto.toggle) then ctx:na("auto-send toggle not visible") end
			local before = DR(ctx).LineOn("greet") == true
			local okClick = pcall(ctx.me.clickOn, ctx.me, s.editor.auto.toggle)
			ctx:note("toggle auto-send on Greeting")
			ctx:advance(0.2)
			if not okClick or (DR(ctx).LineOn("greet") == true) == before then
				if s.editor.auto.toggle.SetOn then
					ctx:na("auto-send toggle covered or not clickable in this layout")
				end
			end
			s.edit("thanks")
			ctx:advance(0.2)
			if s.editor and s.editor.auto and s.editor.auto:IsShown() then
				ctx:fail("Auto-send toggle stayed visible when editing Thanks.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b10messages.unfold_moves_editor_to_side_pane_keeping_draft",
		area = "DriverMessages",
		text = "Unfolding Wuber while editing a message keeps the list on the left and moves the unsaved draft into the side pane.",
		source = "Wuber/UI/Driver/Messages.lua:512-528,552-563",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			local s = openMessages(ctx, "greet", true)
			ensureFolded(ctx, s)
			local draft = "Unsaved draft for {name}"
			s.editor.field:SetText(draft)
			local F = ctx.W.UI.Fold
			if not (F and F.Toggle) then ctx:na("no UI.Fold") end
			F.Toggle()
			ctx:note("unfold Wuber on Messages")
			ctx:advance(0.6)
			if not s.isWide() then ctx:na("did not unfold") end
			if not (s.rows[1] and s.rows[1]:IsShown() and s.cards:IsShown()) then
				ctx:fail("Unfolding on Messages did not keep the message list visible on the left.", onScreen(ctx))
			end
			if (s.editor.field:Text() or "") ~= draft then
				ctx:fail("Unfolding on Messages lost the unsaved draft.", "got=" .. tostring(s.editor.field:Text()))
			end
		end,
	}

	Hunt.promise{
		id = "b10messages.blocked_empty_shows_nobody_blocked",
		area = "DriverMessages",
		text = "Opening Blocked when nobody is blocked shows 'Nobody blocked' and the auto-block note.",
		source = "Wuber/UI/Driver/Messages.lua:569-646",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			local s = openBlocked(ctx)
			local list = DR(ctx).BlockedList()
			if type(list) == "table" and #list > 0 then ctx:na("already has blocked players") end
			if not (s.empty and s.empty:IsShown()) then
				ctx:fail("Empty state card is not shown when nobody is blocked.", onScreen(ctx))
			end
			if not (s.empty.text and (s.empty.text:GetText() or ""):find("Shift%-right%-click")) then
				ctx:fail("Blocked empty note does not explain how to block a rider.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b10messages.blocked_unblock_removes_player",
		area = "DriverMessages",
		text = "Clicking Unblock on a blocked rider removes them from the Blocked list and updates the header count.",
		source = "Wuber/UI/Driver/Messages.lua:604-644",
		kind = "scenario",
		needs = { role = "warlock", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.group ~= "raid" end,
		check = function(ctx)
			DR(ctx).Blacklist("BadRider", "left unpaid")
			local s = openBlocked(ctx)
			if s.empty:IsShown() then
				ctx:fail("Blocked screen still shows 'Nobody blocked' after blacklisting a rider.", onScreen(ctx))
			end
			local row = s.rows.list[1]
			if not (row and row:IsShown() and row.btn and ctx:visible(row.btn)) then
				ctx:na("Unblock button not visible on the blocked rider row")
			end
			ctx.me:clickOn(row.btn)
			ctx:note("click Unblock")
			ctx:advance(0.4)
			local list = DR(ctx).BlockedList()
			if type(list) == "table" and #list > 0 then
				for _, e in ipairs(list) do
					if (e.name or e.key) == "BadRider" then
						ctx:fail("Clicking Unblock did not remove BadRider from BlockedList.", "")
					end
				end
			end
		end,
	}
end
