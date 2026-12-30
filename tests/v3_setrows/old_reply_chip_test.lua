-- Cases taken out of tests/winners/reply_chip_test.lua when version 3 was split up: they look at the screens of the part "setrows" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq

local function openDriver(w, name, adv)
	local d = T.driver(w, name or T.ANA, { spot = "Orgrimmar" })
	w:advance(5)
	-- (2.9.0) the size card is answered: this set-up puts the big button somewhere else in one go (no drag a player could
	-- make), under the place the card took a moment before, and the card looks again only once a second
	d.W.db.sizeAsked = true
	if adv ~= nil then d.W.SetAdvanced(adv) else d.W.SetAdvanced(true) end
	d.W.Drive.SetOpen(true)
	w:advance(1)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(0.5)
	d.W.Driver.RefreshNow()
	local mini = d.env.WuberDriveMini
	if d.W.Drive.Button then
		d.W.Drive.Button.docked = nil
		d.W.Drive.Button.Floating = function() return true end
		local b = d.W.Drive.button or d.env.WuberDriveButton
		if b then
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", d.env.UIParent, "TOPLEFT", 20, -20)
			b:Show()
		end
		d.W.Driver.SyncMini()
		if mini then mini.dirty = true end
		d.W.Driver.UpdateMini()
	end
	return d, d.W.Driver.ui and d.W.Driver.ui.console, mini
end

test("reply chip: stays in step with Settings Driving and works in combat", function()
	local w = T.newWorld()
	local d, dv, mini = openDriver(w, T.ANA, true)
	local DR = d.W.Drive

	-- Open Settings Driving while mini is shown
	d.W.UI.Show("settings")
	d.W.UI.OpenSettings("drive")
	w:advance(0.5)
	local rows = d.W.Mod("UI.Settings.Rows")
	local sw = rows.st.controls["drive.autoReply"]
	local portalSw = rows.st.controls["drive.answerPortals"]
	ok(sw and portalSw, "Settings Driving controls built")
	eq(sw.on, true, "autoReply row starts on")
	eq(portalSw.inactive or false, false, "answerPortals enabled")

	-- Click mini chip while Settings Driving is open -> row updates immediately
	d:clickOn(mini.reply)
	w:advance(0.2)
	eq(DR.opts().autoReply, false, "mini click turned autoReply off")
	eq(sw.on, false, "Settings autoReply row updated to off")
	eq(portalSw.inactive, true, "Settings answerPortals greyed out")

	-- Toggle Settings row -> both chips follow
	d:scrollIntoView(sw)
	w:advance(0.2)
	d:clickOn(sw)
	w:advance(0.5)
	eq(DR.opts().autoReply, true, "Settings row turned autoReply on")
	eq(dv.replyChip.label:GetText(), "Whisper back: on", "Drive tab chip followed")
	eq(mini.reply.label:GetText(), "Whisper back: on", "mini chip followed")

	-- Combat click: still switches, no taint/violations
	d.player.combat = true
	d:clickOn(mini.reply)
	w:advance(0.2)
	eq(DR.opts().autoReply, false, "combat click still switched autoReply")
	eq(mini.reply.label:GetText(), "Whisper back: off", "mini chip updated in combat")
	d.player.combat = false
	T.clean(w)
end)
