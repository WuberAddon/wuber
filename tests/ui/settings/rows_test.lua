-- Tests of UI.Settings.Rows (round 13, agent B: a reviewer's in-game screenshot findings). Loaded by
-- tests/run.lua with its helper table T. Driving's rows sit under a heading that fits them.
-- Round 13, A, I7: a row's name and line never run under its button or switch; in every section,
-- folded and unfolded, each label ends before the control on its row, and its words fit the room it has.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function open(c, w, where)
	c.W.db.coach = true
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings(where)
	w:advance(1)
	return c.W.UI.settings
end

-- the section heading right above a row (headings are sentence case, "Driving: ...")
local function headingOver(c, row)
	local best, bestTop
	-- (design 2) headings do not say the page's name again: "Riders and notes", not "Riders and notes"
	for _, fs in ipairs(c.W.UI.settings.headings or {}) do
		local t = fs:GetTop()
		if t and t > row:GetTop() and (not bestTop or t < bestTop) then best, bestTop = fs, t end
	end
	return best and best:GetText()
end

test("ui.settings.rows: I26 the passphrase has its own heading, not Fair split's; the rows that left (Show what riders want, notes, the split) are not on Settings", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local st = open(d, w, "driving")
	local row = st.controls["drive.showPass"] and st.controls["drive.showPass"]:GetParent()
	ok(row, "drive.showPass: its row")
	eq(headingOver(d, row), "Riders and notes", "drive.showPass: under its own heading")
	-- (the Settings diet) these split rows left for good; the options live on (typed commands, the Crew page)
	for _, key in ipairs({ "drive.cutRule", "drive.cutCaster" }) do
		ok(st.controls[key] == nil, key .. ": no longer a Settings row")
	end
	T.clean(w)
end)

test("ui.settings.rows r13 I7: no row's name or line runs under its button or switch", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local W = d.W
	local UI = W.UI
	W.db.coach = true
	UI.Toggle(true)
	w:advance(3)
	local bad, looked = {}, 0
	for _, wide in ipairs({ false, true }) do
		d.wide = wide
		W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
		UI.Fold.Apply()
		w:advance(1)
		for _, where in ipairs({ "riding", "driving", "map", "sound", "window" }) do
			UI.OpenSettings(where)
			w:advance(1)
			local st = UI.settings
			for key, ctl in pairs(st.controls or {}) do
				local row = type(ctl) == "table" and ctl.GetParent and ctl:GetParent()
				if row and row.label and H.visible(ctl) and H.visible(row.label) then
					looked = looked + 1
					local cr = H.rect(ctl)
					for _, fs in ipairs({ row.label, row.desc }) do
						local text = fs and fs:GetText()
						if text and text ~= "" and H.visible(fs) then
							local lr = H.rect(fs)
							local overlapY = lr.b < cr.b + cr.h and lr.b + lr.h > cr.b
							if overlapY and lr.l + lr.w > cr.l - 2 then
								bad[#bad + 1] = ("%s %s: %q ends at %d, its control starts at %d"):format(wide and "unfolded" or "folded", key, text, lr.l + lr.w, cr.l)
							end
							local need = W.Theme.MeasureText(text, fs.wuberPx or 13, fs.wuberWeight)
							if fs:CanWordWrap() == false and need / 1.03 > lr.w + 1 then
								bad[#bad + 1] = ("%s %s: %q needs %d px, has %d"):format(wide and "unfolded" or "folded", key, text, need, lr.w)
							end
						end
					end
				end
			end
		end
	end
	ok(looked >= 20, "rows with a control looked at (" .. looked .. ")")
	eq(#bad, 0, "labels under their controls or cut:\n  " .. table.concat(bad, "\n  "))
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("ui.settings.rows 2.3.2 S7: a toggle row is as tall as its own lines (wrapped at its final width)", function()
	local w = T.newWorld()
	local c = T.rider(w)
	T.settle(w)
	local st = open(c, w, "map")
	local a, b = st.controls.mapPins.row, st.controls.minimap.row
	ok(a and b, "rows")
	-- (3.0.0) the first has no second line any more: a row of one line and one of two, each at its own height
	eq(a:GetHeight(), 44, "one line")
	eq(b:GetHeight(), 56, "with its second line")
	T.clean(w)
end)

test("ui.settings.rows: BRIEF18 00:55 the two invite switches say what each covers (whispers and app; public chat)", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local st = open(d, w, "driving")
	local function texts(key)
		local t = st.controls[key]
		ok(t, key .. ": the switch")
		local row = t.row or t:GetParent()
		local tip = row.wuberTip or t.wuberTip
		local body = tip and (type(tip.text) == "function" and tip.text(row) or tip.text) or ""
		return row.label:GetText(), row.desc:GetText(), body
	end
	local l1, d1, t1 = texts("drive.autoInvite")
	eq(l1, "Invite riders who whisper me")
	eq(d1, "Whispers and Wuber app requests.")
	ok(t1:find("app requests", 1, true), "its tooltip names the other way in (the 20 rewrites, W-7): " .. t1)
	ok(t1:find("A place you don't summon to waits in your list", 1, true), "and says who is never invited: " .. t1)
	local l2, d2, t2 = texts("drive.autoPublic")
	eq(l2, "Invite public chat riders")
	ok(d2:find("chat channels you read", 1, true), "the line names the channels: " .. d2)
	ok(t2:find("Wuber can misread chat, so it asks you once when you switch this on", 1, true) and t2:find("Off: click a name to invite", 1, true),
		"its tooltip keeps the safety fact and the off case (the 20 rewrites, W-5): " .. t2)
	T.clean(w)
end)


test("ui.settings.rows: BRIEF19 R4 Invite public chat riders: off by default, says not whispers, asks before it turns on", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local st = open(d, w, "driving")
	local DR = d.W.Drive
	local t = st.controls["drive.autoPublic"]
	ok(t, "the switch")
	eq(t.on, false, "off for a new player")
	eq(DR.opts().autoPublic, false)
	local desc = t.row.desc:GetText()
	ok(desc:find("chat channels you read", 1, true) and desc:find("not whispers", 1, true), "the line: " .. desc)
	local which = DR.PUBLIC_POPUP
	local function shown() return d.env.StaticPopup_FindVisible(which) ~= nil end
	local function answer(yes)
		ok(shown(), "the warning is on screen")
		local dlg = d.env.StaticPopupDialogs[which]
		ok(dlg.text:find("^Wuber reads public chat channels %(Trade, LookingForGroup, Services, World, General%) and invites players who seem to want your place%."), dlg.text)
		d.env.StaticPopup_Hide(which)
		if yes then dlg.OnAccept() else dlg.OnCancel() end
		w:advance(0.5)
	end
	d:scrollIntoView(t)
	w:advance(0.2)
	d:click(t)
	w:advance(0.5)
	ok(shown(), "a click asks first")
	eq(t.on, false, "the switch stays off while it asks")
	eq(DR.opts().autoPublic, false)
	answer(false)
	eq(t.on, false, "Cancel: off")
	eq(DR.opts().autoPublic, false)
	d:click(t)
	w:advance(0.5)
	answer(true)
	eq(DR.opts().autoPublic, true, "Yes: on")
	eq(t.on, true, "and the switch shows it")
	d:click(t)
	w:advance(0.5)
	ok(not shown(), "turning it off asks nothing")
	eq(DR.opts().autoPublic, false, "off")
	eq(t.on, false)
	T.clean(w)
end)


test("ui.settings.rows: R4 review #6 the warning can't be shown: the switch stays off and a toast says why", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local st = open(d, w, "driving")
	local t = st.controls["drive.autoPublic"]
	local toasts = {}
	local real = d.W.UI.Toast
	d.W.UI.Toast = function(text, ...) toasts[#toasts + 1] = text return real(text, ...) end
	local show = d.env.StaticPopup_Show
	d.env.StaticPopup_Show = function() error("no popup in this client") end -- the game would not show one
	d:scrollIntoView(t)
	w:advance(0.2)
	d:click(t)
	w:advance(0.5)
	d.env.StaticPopup_Show = show
	d.W.UI.Toast = real
	eq(t.on, false, "still off")
	eq(d.W.Drive.opts().autoPublic, false)
	eq(table.concat(toasts, " / "), "Invite public chat riders: off (the warning can't be shown right now).")
	T.clean(w)
end)

-- summons are paid: the footer never calls Wuber free
test("ui.settings.rows: BRIEF22 T1 the footer does not call Wuber free", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local txt = d.W.Mod("UI.Settings.Rows").aboutText()
	ok(not txt:lower():find("free", 1, true), "no 'free' in the footer: " .. txt)
	ok(txt:find("summons on demand", 1, true) and txt:find("wuber.io", 1, true), "still says what it is: " .. txt)
	T.clean(w)
end)

-- (E1-05) Real-game text widths can run +4.2% wider than Theme/Tokens.lua's table;
-- Driving's "40 people" slider label and "Block and tell them" / "Block quietly"
-- segmented buttons must have enough room even at +5% text width.
test("ui.settings.rows: E1-05 Driving labels fit even with +5% real-game text width", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local st = open(d, w, "driving")
	local Measure = d.W.Theme.MeasureText
	local bad = {}

	local sl = st.controls["drive.maxGroup"]
	ok(sl, "drive.maxGroup slider")
	sl:Set(40)
	local slText = sl.label:GetText()
	eq(slText, "40 people", "slider value 40 shows 40 people")
	local slNeed = Measure(slText, sl.label.wuberPx or "sub", sl.label.wuberWeight or "bold") * 1.05
	local slHave = sl.label:GetWidth()
	if slHave < slNeed then
		bad[#bad + 1] = ("drive.maxGroup %q: have %.1f px, need %.1f px (+5%%)"):format(slText, slHave, slNeed)
	end

	local lseg = st.controls["drive.leavers"]
	ok(lseg, "drive.leavers segmented control")
	for i, b in ipairs(lseg.buttons or {}) do
		local txt = b.label:GetText()
		local need = Measure(txt, b.label.wuberPx or "sub", b.label.wuberWeight or "medium") * 1.05
		local have = b.label:GetWidth()
		if have < need then
			bad[#bad + 1] = ("drive.leavers[%d] %q: have %.1f px, need %.1f px (+5%%)"):format(i, txt, have, need)
		end
	end
	eq(#bad, 0, table.concat(bad, "\n  "))
	T.clean(w)
end)

-- (2.6.2 step 08b) Settings > Driving "Always / When riders wait / Only in Wuber" stays inside its card
-- at the three sizes in English and all nine languages, with no truncated segment labels.
test("ui.settings.rows: 2.6.2 08b drive.onScreen fits inside its card in all languages and sizes", function()
	local locales = { "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
	local scales = { 0.8, 1.0, 1.5 }
	local bad = {}
	for _, loc in ipairs(locales) do
		local w = T.newWorld()
		local d = T.driver(w, T.BOB, { locale = loc ~= "enUS" and loc or nil })
		T.settle(w)
		local Measure = d.W.Theme.MeasureText
		for _, sc in ipairs(scales) do
			d.W.db.winScale = sc
			if d.W.UI.ApplyScale then d.W.UI.ApplyScale() end
			local st = open(d, w, "driving")
			local oseg = st.controls["drive.onScreen"]
			local orow = oseg and oseg:GetParent()
			if not (oseg and orow) then
				bad[#bad + 1] = loc .. "@" .. sc .. ": missing drive.onScreen or row"
			else
				local orowR = orow:GetRight() or 0
				local osegR = oseg:GetRight() or 0
				if osegR > orowR - 4 then
					bad[#bad + 1] = ("%s@%s: oseg right %.1f > card right %.1f"):format(loc, tostring(sc), osegR, orowR)
				end
				for i, b in ipairs(oseg.buttons or {}) do
					local txt = b.label and b.label:GetText() or ""
					local need = (Measure(txt, b.label.wuberPx or "sub", b.label.wuberWeight or "medium") or 0) * 1.05
					local have = b.label and b.label:GetWidth() or 0
					if have < need then
						bad[#bad + 1] = ("%s@%s[%d] %q: lblW %.1f < need %.1f"):format(loc, tostring(sc), i, txt, have, need)
					end
					if (b:GetRight() or 0) > orowR - 4 then
						bad[#bad + 1] = ("%s@%s[%d] %q: btn right %.1f > card right %.1f"):format(loc, tostring(sc), i, txt, b:GetRight() or 0, orowR)
					end
				end
			end
		end
		T.clean(w)
	end
	eq(#bad, 0, "drive.onScreen overflow or cut:\n  " .. table.concat(bad, "\n  "))
end)

-- (2.6.2 08b fix round) When T.Segmented stacks above T.CORNER.round (32), s.bg switches from
-- capsule mode to the T.NineSlice rounded rectangle instead of stretching semicircle endcaps.
test("ui.settings.rows: 2.6.2 08b stacked T.Segmented switches bg out of capsule mode", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local Theme = d.W.Theme
	local parent = d.env.CreateFrame("Frame", nil, d.env.UIParent)
	parent:SetSize(400, 400)
	local function stacked()
		return Theme.Segmented(parent, {
			{ value = "a", label = "First very long option" },
			{ value = "b", label = "Second very long option" },
			{ value = "c", label = "Third very long option" },
		}, "a", nil, 120, 30, { byLabel = true, stackIfTight = true })
	end
	-- (3.0.0) with the new pictures it is one shape: its corner is a small one, not half its height
	local new = stacked()
	ok(new:GetHeight() > Theme.CORNER.round and new.bg.capsule == false, "the new pictures: no capsule either")
	ok(new.bg.rect.parts.TL:IsShown() and new.bg.rect.parts.TL:GetWidth() <= Theme.CORNER.round / 2, "a corner of " .. new.bg.rect.parts.TL:GetWidth())
	new:Hide()
	Theme.PICTURES = 0 -- (and the older ones, until the restart that brings the new)
	local s = stacked()
	ok(s:GetHeight() > Theme.CORNER.round, "expected stacked height > " .. tostring(Theme.CORNER.round) .. ", got " .. tostring(s:GetHeight()))
	eq(s.bg.capsule, false, "s.bg should leave capsule mode when stacked above CORNER.round")
	ok(s.bg.rect ~= nil, "s.bg.rect (NineSlice) should be created")
	eq(s.bg.parts[1]:IsShown(), false, "capsule endcap texture should be hidden")
	eq(s.bg.rect.parts.TL:IsShown(), true, "NineSlice rounded rect should be shown")
	T.clean(w)
end)

-- (2.6.3 11c) Simple Settings > Riding: "Share drivers with my guild and group" (groupShare) moves to Advanced; "Show sellers heard in chat" (heardSellers)
-- and "Wuber Eats: on/off" (eatsOff) stay in Simple. Saved values are preserved.
local function openRidingMode(c, w, adv)
	c.W.db.coach = true
	c.W.SetAdvanced(adv and true or false)
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings("riding")
	w:advance(1)
	return c.W.UI.settings
end

local function findSettingMatch(W, query, label)
	local Find = W.Mod("UI.Settings.Find")
	for _, m in ipairs(Find.match(query) or {}) do
		if m.label == label then return m end
	end
	return nil
end

test("11c simple settings riding: Simple hides groupShare and heardSellers while keeping flightOffers and eatsOff; Advanced shows all in order", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	local st = openRidingMode(r, w, false)
	ok(not H.visible(st.controls.groupShare), "Simple: Share drivers is hidden")
	ok(not H.visible(st.controls.heardSellers), "Simple: Show sellers heard in chat is hidden (3.0.0)")
	ok(H.visible(st.controls.eatsOff), "Simple: Wuber Eats: on/off stays visible")
	ok(H.visible(st.controls.flightOffers), "Simple: Flight offers stays visible")
	eq(st.controls.bookMaxGold, nil, "3.0.0: no limit to set: every place says its price")

	st = openRidingMode(r, w, true)
	ok(H.visible(st.controls.groupShare), "Advanced: Share drivers is shown")
	eq(st.controls.clickersBoard, nil, "no switch for a board of clickers (24 Dec)")
	ok(H.visible(st.controls.heardSellers), "Advanced: Show sellers heard in chat is shown")
	ok(H.visible(st.controls.eatsOff), "Advanced: Wuber Eats: on/off is shown")

	local gsRow = st.controls.groupShare.row or st.controls.groupShare:GetParent()
	local aaRow = st.controls.autoAccept.row or st.controls.autoAccept:GetParent()
	ok(gsRow and aaRow, "Advanced Riding rows exist")
	ok(gsRow:GetTop() > aaRow:GetTop(), "Advanced: Share drivers appears above Auto-accept")

	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("ui.settings.rows: every DR.COMMAND_TOGGLES driver switch is in Settings and syncs with DR.Opt and SETTINGS", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local W = d.W
	W.SetAdvanced(true)
	local st = open(d, w, "driving")
	local expected = {
		{ key = "watchPublic", label = "Listing people who ask for a summon in public chat" },
		{ key = "awayGuard", label = "Pause me when a rider has waited 4 minutes" },
		{ key = "autoAccept", label = "Accepting your crew's invites" },
		{ key = "autoTrade", label = "Opening the trade for a rider who landed" },
		{ key = "remindPay", label = "Reminding riders who haven't paid", quiet = true },
		{ key = "needShards", label = "Only casting with a Soul Shard", quiet = true },
		{ key = "raidsum", label = "Whispering raiders when their summon starts" },
		{ key = "raidclick", label = "Asking the raid to click the portal" },
		{ key = "watchBounty", label = "Showing what riders want" },
		{ key = "shareNotes", label = "Sharing notes with your own accounts" },
	}
	for _, item in ipairs(expected) do
		local ctl = st.controls["drive." .. item.key]
		if item.quiet then -- (3.0.0: what Wuber does anyway: its row stands for whoever switched it off)
			ok(ctl == nil or not H.visible(ctl), "drive." .. item.key .. ": no row while it is on")
			W.Drive.SetOpt(item.key, false)
			w:advance(1)
			ctl = st.controls["drive." .. item.key]
			ok(ctl and H.visible(ctl), "drive." .. item.key .. ": off, its row stands")
			eq(ctl.on, false)
			W.Drive.SetOpt(item.key, true)
		end
		ok(ctl ~= nil, "drive." .. item.key .. ": switch exists in Settings")
		if ctl then
			local row = ctl.row or ctl:GetParent()
			eq(row and row.label and row.label:GetText(), item.label, "drive." .. item.key .. ": label matches DR.COMMAND_TOGGLES")
			eq(ctl.on, true, "drive." .. item.key .. ": starts on (including OPT_LATE)")
			W.Drive.SetOpt(item.key, false)
			eq(ctl.on, false, "drive." .. item.key .. ": SetOpt(false) syncs switch off")
			W.Drive.SetOpt(item.key, true)
			eq(ctl.on, true, "drive." .. item.key .. ": SetOpt(true) syncs switch on")
		end
	end
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("11c simple settings riding: saved OFF and ON values for groupShare are preserved, and the board's of 2.9 is no matter across Simple and Advanced", function()
	local w = T.newWorld()
	local rOff = w:addClient("Off Rider", { spot = "Orgrimmar", class = "MAGE",
		saved = { Wuber = { advanced = false, groupShare = false, clickersBoard = false } } })
	local rOn = w:addClient("On Rider", { spot = "Orgrimmar", class = "MAGE",
		saved = { Wuber = { advanced = false, groupShare = true, clickersBoard = true } } })
	T.settle(w)

	eq(rOff.W.db.groupShare, false, "OFF saved: groupShare stays false in Simple")
	local stOff = openRidingMode(rOff, w, true)
	eq(stOff.controls.groupShare.on, false, "OFF saved: groupShare switch is off in Advanced")

	eq(rOn.W.db.groupShare, true, "ON saved: groupShare stays true in Simple")
	local stOn = openRidingMode(rOn, w, true)
	eq(stOn.controls.groupShare.on, true, "ON saved: groupShare switch is on in Advanced")

	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("ui.settings.rows: every DR.COMMAND_TOGGLES driver switch is in Settings and syncs with DR.Opt and SETTINGS", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local W = d.W
	W.SetAdvanced(true)
	local st = open(d, w, "driving")
	local expected = {
		{ key = "watchPublic", label = "Listing people who ask for a summon in public chat" },
		{ key = "awayGuard", label = "Pause me when a rider has waited 4 minutes" },
		{ key = "autoAccept", label = "Accepting your crew's invites" },
		{ key = "autoTrade", label = "Opening the trade for a rider who landed" },
		{ key = "remindPay", label = "Reminding riders who haven't paid", quiet = true },
		{ key = "needShards", label = "Only casting with a Soul Shard", quiet = true },
		{ key = "raidsum", label = "Whispering raiders when their summon starts" },
		{ key = "raidclick", label = "Asking the raid to click the portal" },
		{ key = "watchBounty", label = "Showing what riders want" },
		{ key = "shareNotes", label = "Sharing notes with your own accounts" },
	}
	for _, item in ipairs(expected) do
		local ctl = st.controls["drive." .. item.key]
		if item.quiet then -- (3.0.0: what Wuber does anyway: its row stands for whoever switched it off)
			ok(ctl == nil or not H.visible(ctl), "drive." .. item.key .. ": no row while it is on")
			W.Drive.SetOpt(item.key, false)
			w:advance(1)
			ctl = st.controls["drive." .. item.key]
			ok(ctl and H.visible(ctl), "drive." .. item.key .. ": off, its row stands")
			eq(ctl.on, false)
			W.Drive.SetOpt(item.key, true)
		end
		ok(ctl ~= nil, "drive." .. item.key .. ": switch exists in Settings")
		if ctl then
			local row = ctl.row or ctl:GetParent()
			eq(row and row.label and row.label:GetText(), item.label, "drive." .. item.key .. ": label matches DR.COMMAND_TOGGLES")
			eq(ctl.on, true, "drive." .. item.key .. ": starts on (including OPT_LATE)")
			W.Drive.SetOpt(item.key, false)
			eq(ctl.on, false, "drive." .. item.key .. ": SetOpt(false) syncs switch off")
			W.Drive.SetOpt(item.key, true)
			eq(ctl.on, true, "drive." .. item.key .. ": SetOpt(true) syncs switch on")
		end
	end
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("11c simple settings riding: Settings search flags moved rows as Advanced in Simple mode and normal in Advanced mode", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	openRidingMode(r, w, false)
	local mShareS = findSettingMatch(r.W, "Share drivers", "Share drivers with my guild and group")
	eq(findSettingMatch(r.W, "Clickers board", "Show the Clickers tab"), nil, "the board of 2.9 is not found")
	local mHeardS = findSettingMatch(r.W, "sellers heard", "Show sellers heard in chat")
	local mEatsS = findSettingMatch(r.W, "Wuber Eats", "Wuber Eats: on/off")
	ok(mShareS and mShareS.key == "riding" and mShareS.adv == true, "Simple search: Share drivers found under riding with adv=true")
	ok(mHeardS and mHeardS.key == "riding" and mHeardS.adv == true, "Simple search: heardSellers found under riding with adv=true (3.0.0)")
	ok(mEatsS and mEatsS.key == "riding" and mEatsS.adv == false, "Simple search: Wuber Eats stays adv=false")

	openRidingMode(r, w, true)
	local mShareA = findSettingMatch(r.W, "Share drivers", "Share drivers with my guild and group")
	ok(mShareA and mShareA.key == "riding" and mShareA.adv == false, "Advanced search: Share drivers has adv=false")

	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("ui.settings.rows: every DR.COMMAND_TOGGLES driver switch is in Settings and syncs with DR.Opt and SETTINGS", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local W = d.W
	W.SetAdvanced(true)
	local st = open(d, w, "driving")
	local expected = {
		{ key = "watchPublic", label = "Listing people who ask for a summon in public chat" },
		{ key = "awayGuard", label = "Pause me when a rider has waited 4 minutes" },
		{ key = "autoAccept", label = "Accepting your crew's invites" },
		{ key = "autoTrade", label = "Opening the trade for a rider who landed" },
		{ key = "remindPay", label = "Reminding riders who haven't paid", quiet = true },
		{ key = "needShards", label = "Only casting with a Soul Shard", quiet = true },
		{ key = "raidsum", label = "Whispering raiders when their summon starts" },
		{ key = "raidclick", label = "Asking the raid to click the portal" },
		{ key = "watchBounty", label = "Showing what riders want" },
		{ key = "shareNotes", label = "Sharing notes with your own accounts" },
	}
	for _, item in ipairs(expected) do
		local ctl = st.controls["drive." .. item.key]
		if item.quiet then -- (3.0.0: what Wuber does anyway: its row stands for whoever switched it off)
			ok(ctl == nil or not H.visible(ctl), "drive." .. item.key .. ": no row while it is on")
			W.Drive.SetOpt(item.key, false)
			w:advance(1)
			ctl = st.controls["drive." .. item.key]
			ok(ctl and H.visible(ctl), "drive." .. item.key .. ": off, its row stands")
			eq(ctl.on, false)
			W.Drive.SetOpt(item.key, true)
		end
		ok(ctl ~= nil, "drive." .. item.key .. ": switch exists in Settings")
		if ctl then
			local row = ctl.row or ctl:GetParent()
			eq(row and row.label and row.label:GetText(), item.label, "drive." .. item.key .. ": label matches DR.COMMAND_TOGGLES")
			eq(ctl.on, true, "drive." .. item.key .. ": starts on (including OPT_LATE)")
			W.Drive.SetOpt(item.key, false)
			eq(ctl.on, false, "drive." .. item.key .. ": SetOpt(false) syncs switch off")
			W.Drive.SetOpt(item.key, true)
			eq(ctl.on, true, "drive." .. item.key .. ": SetOpt(true) syncs switch on")
		end
	end
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
