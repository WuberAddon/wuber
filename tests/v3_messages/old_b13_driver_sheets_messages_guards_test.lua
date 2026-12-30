-- Cases taken out of tests/mutation/b13_driver_sheets_messages_guards_test.lua when version 3 was split up: they look at the screens of the part "messages" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function openDriverConsole(wide)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local W = d.W
	W.db.coach = true
	W.Char().wizard = true
	if W.UI.WindowWide then W.UI.WindowWide(wide == true) end
	T.openDrive(d)
	W.UI.ShowDrive("console")
	w:advance(1)
	return w, d, W
end

---------------------------------------------------------------------------
-- UI.Driver.Messages
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Messages.lua:409 (SetTextColor red when length >= lim - 20)
-- guards Wuber/UI/Driver/Messages.lua:416 (show spam reason and disable Save)
test("mutation b13 driver messages: preview disables Save on spam draft and turns meter red near limit", function()
	local w, d, W = openDriverConsole(false)
	W.Driver.ShowScreen("messages")
	w:advance(1)
	local s = W.UI.drive.screens.messages
	s.edit("greet")
	w:advance(1)
	local e = s.editor
	local origSpam = W.Drive.TemplateSpam
	W.Drive.TemplateSpam = function() return "gold selling" end
	e.field:SetText("buy gold cheap")
	s.preview()
	ok(e.why:IsShown(), "spam warning shown")
	eq(e.save.inactive, true, "Save disabled on spam draft")
	W.Drive.TemplateSpam = origSpam

	-- short draft uses muted color, near limit (>= 170 chars for 190 limit) turns meter red
	e.field:SetText("hi")
	s.preview()
	local mR, mG, mB = e.meter:GetTextColor()
	local mr, mg, mb = W.Theme.RGB("quiet") -- (3.0.0: the words' colours by what they mean)
	eq(mR, mr, "meter muted r on short draft")
	eq(mG, mg, "meter muted g on short draft")
	eq(mB, mb, "meter muted b on short draft")
	e.field:SetText(string.rep("a", 175))
	s.preview()
	local rCol, gCol, bCol = e.meter:GetTextColor()
	local rr, gg, bb = W.Theme.RGB("warn")
	eq(rCol, rr, "meter red r near limit")
	eq(gCol, gg, "meter red g near limit")
	eq(bCol, bb, "meter red b near limit")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Messages.lua:535 (swap and->or: onBack returns to list in Advanced mode, leaves in Simple mode)
-- guards Wuber/UI/Driver/Messages.lua:537 (return true->false: onBack returns true in Advanced mode)
test("mutation b13 driver messages: onBack returns to list in Advanced mode and leaves in Simple mode", function()
	local w, d, W = openDriverConsole(false)
	W.Driver.ShowScreen("messages")
	w:advance(1)
	local s = W.UI.drive.screens.messages
	s.edit("advert")
	w:advance(1)
	eq(s.onBack(), true, "onBack returns true in Advanced mode")
	eq(s.kind, nil, "kind cleared back to list")
	s.edit("advert")
	w:advance(1)
	local origAdv = W.Advanced
	W.Advanced = function() return false end
	s.onBack() w:advance(1)
	eq(W.Driver.CurrentScreen(), "console", "onBack leaves the page in Simple mode")
	W.Advanced = origAdv
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Messages.lua:606 (drop statement: Unblock button unblacklists the player)
-- guards Wuber/UI/Driver/Messages.lua:618 (right header shows blocked count)
test("mutation b13 driver messages: blocked screen shows count and Unblock removes player", function()
	local w, d, W = openDriverConsole(false)
	W.Drive.Blacklist("Bad Rider", "left unpaid")
	W.Driver.ShowScreen("blocked")
	w:advance(1)
	local s = W.UI.drive.screens.blocked
	eq(plain(s.small:GetText()), "1 player", "header shows 1 player")
	local row = s.rows.list[1]
	ok(row and row:IsShown(), "blocked row shown")
	d:clickOn(row.btn)
	w:advance(1)
	eq(plain(s.small:GetText()), "", "header cleared after unblock")
	ok(s.empty:IsShown(), "empty card shown after unblock")
	T.clean(w)
end)
