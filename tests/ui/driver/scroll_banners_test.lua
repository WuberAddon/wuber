-- Tests for Driver Console Scroll of Liminal Passage anti-abuse & warn-only arrival banners.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function hasText(a, needle)
	for _, t in ipairs(a:visibleTexts()) do
		if plain(t):find(needle, 1, true) then return true end
	end
	return false
end

local function findBtn(a, label)
	for _, obj in ipairs(a.widgets or {}) do
		if obj.label and obj.label.GetText and obj:IsVisible() and plain(obj.label:GetText()) == label then
			return obj
		end
	end
	return nil
end

test("ui.driver.scroll_banners: DecideScrollBanner maps all four states", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local D = d.W.Driver

	local a1 = D.DecideScrollBanner({ seenCast = true, autoKicked = true, name = "Mageone", at = 1733500000 })
	eq(a1.kind, "autokick", "1A autokick kind")
	eq(a1.border, "red", "1A border red")
	ok(a1.title:find("Auto-kicked & blocked", 1, true), "1A title")

	local a2 = D.DecideScrollBanner({ seenCast = true, autoKicked = false, name = "Magetwo", at = 1733500000 })
	eq(a2.kind, "casting", "1B casting kind")
	eq(a2.border, "red", "1B border red")
	ok(a2.title:find("is casting Scroll of Liminal Passage", 1, true), "1B title")

	local a3 = D.DecideScrollBanner({ seenCast = true, arrived = true, name = "Magethree", fee = 5000 })
	eq(a3.kind, "hopped", "1C hopped kind")
	eq(a3.border, "red", "1C border red")
	ok(a3.sub:find("Ask hop fee", 1, true), "1C sub")

	local a4 = D.DecideScrollBanner({ seenCast = false, arrivedBeforeSummon = true, name = "Magefour" })
	eq(a4.kind, "early", "1D early kind")
	eq(a4.border, "amber", "1D border amber")
	ok(a4.sub:find("arrived without a summon", 1, true), "1D warn-only body")
end)

test("ui.driver.scroll_banners: warn-only arrival banner never auto-blocks and has one-click Block", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)

	local c = { name = "Flymage", key = "flymage", class = "MAGE", state = "joined", arrivedWithoutSummon = true, arrivedWarn = "this Mage arrived without a summon", at = w.now }
	d.W.Drive.customers["flymage"] = c
	d.W.Driver.RefreshNow()
	w:advance(0.2)

	ok(hasText(d, "Arrived early (warn only)"), "warn-only eyebrow shown")
	ok(hasText(d, "arrived without a summon"), "warn-only body shown")
	eq(d.W.Drive.BlockEntry("flymage"), nil, "never auto-blocked")

	local blockBtn = findBtn(d, "Block")
	ok(blockBtn and blockBtn:IsShown(), "one-click Block button shown")
	d:clickOn(blockBtn)
	w:advance(0.2)

	ok(d.W.Drive.BlockEntry("flymage") ~= nil, "one-click Block blacklists the Mage")
end)

test("ui.driver.scroll_banners: casting banner exposes Kick & Block target and clears kickPending on click", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)

	d.W.Drive.scrollAbuse["castmage"] = {
		key = "castmage",
		name = "Castmage",
		status = "casting scroll",
		kickPending = true,
		hopFeeDue = 5000,
		at = w.now,
	}
	d.W.Driver.RefreshNow()
	w:advance(1.2) -- (3.0.0: a button that has just come takes no click for a moment)

	ok(hasText(d, "Scroll cast detected"), "casting eyebrow shown")
	local pill, targetName = d.W.Driver.ScrollKickTarget()
	ok(pill, "ScrollKickTarget returns Kick & Block pill")
	eq(targetName, "Castmage", "ScrollKickTarget returns offender name")

	d.W.UI.SyncSecure()
	local sec = d.W.UI.secure and d.W.UI.secure.scrollKick
	ok(sec and sec:IsShown(), "WuberScrollKickButton overlay is created for Warlock and shown over Kick & Block")
	d:clickOn(sec)
	w:advance(0.2)
	eq(d.W.Drive.scrollAbuse["castmage"].kickPending, false, "kickPending cleared after secure click")
end)

test("ui.driver.scroll_banners: Kick & Block direct fallback checks combat and scroll syncs secure overlay", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)

	d.W.Drive.scrollAbuse["castmage"] = {
		key = "castmage",
		name = "Castmage",
		status = "casting scroll",
		kickPending = true,
		hopFeeDue = 5000,
		at = w.now,
	}
	d.W.Driver.RefreshNow()
	w:advance(0.8) -- (3.0.0: a button that has just come takes no click for 0.6 s)

	-- Track toasts
	local toasts = {}
	local origToast = d.W.UI.Toast
	d.W.UI.Toast = function(msg, kind)
		toasts[#toasts + 1] = { msg = msg, kind = kind }
		if origToast then return origToast(msg, kind) end
	end

	-- Scroll sync: (3.0.0) Kick & Block stands on a bar of its own under the list: it never scrolls away, and its overlay stays on it
	local v = d.W.Driver.ui.console
	local kickBtn = findBtn(d, "Kick & Block")
	ok(kickBtn, "Kick & Block pill found")
	d.W.UI.SyncSecure()
	local sec = d.W.UI.secure and d.W.UI.secure.scrollKick
	ok(sec and sec:IsShown(), "overlay shown initially")

	v.scroll:SetContentHeight(1200)
	v.scroll:ScrollTo(20, true)
	if sec:IsShown() then
		ok(math.abs((sec:GetLeft() or 0) - (kickBtn:GetLeft() or 0)) < 1, "overlay left matches pill after scroll")
		ok(math.abs((sec:GetBottom() or 0) - (kickBtn:GetBottom() or 0)) < 1, "overlay bottom matches pill after scroll")
	end
	local left, bottom = kickBtn:GetLeft(), kickBtn:GetBottom()
	v.scroll:ScrollTo(600, true)
	w:advance(0.3)
	eq(findBtn(d, "Kick & Block"), kickBtn, "the button is still there when the list is scrolled")
	ok(math.abs(kickBtn:GetLeft() - left) < 0.1 and math.abs(kickBtn:GetBottom() - bottom) < 0.1, "at its place")
	ok(sec:IsShown() and math.abs(sec:GetLeft() - left) < 1 and math.abs(sec:GetBottom() - bottom) < 1, "with its overlay on it")
	v.scroll:ScrollTo(0, true)
	w:advance(0.3)
	ok(sec:IsShown(), "and when it is scrolled back")

	-- In combat: direct click on Kick & Block pill toasts "Not in combat."
	d.player.combat = true
	d:clickOn(kickBtn)
	w:advance(0.1)
	ok(#toasts > 0 and toasts[#toasts].msg == d.W.L["Not in combat."], "in-combat direct click toasts Not in combat.")
	eq(d.W.Drive.BlockEntry("castmage"), nil, "in-combat direct click does not block")

	-- Out of combat without overlay: direct click on Kick & Block pill does NOT toast "Not in combat."
	d.player.combat = false
	sec:Hide()
	local prevCount = #toasts
	d:clickOn(kickBtn)
	w:advance(0.1)
	ok(#toasts > prevCount, "out-of-combat direct click shows a toast")
	ok(toasts[#toasts].msg ~= d.W.L["Not in combat."], "out-of-combat direct click does not toast Not in combat.")
	-- (3.0.0) this Mage is in no group of ours, so nobody has to lead one: the click brings the overlay back, says so, and the next one works
	eq(toasts[#toasts].msg, d.W.L["One moment - click again"], "out-of-combat direct click says what to do")
	eq(d.W.Drive.BlockEntry("castmage"), nil, "and did nothing yet")
	w:advance(0.7)
	d:clickOn(kickBtn)
	w:advance(0.2)
	ok(d.W.Drive.BlockEntry("castmage") ~= nil, "the next click blocks them")
end)

test("ui.driver.scroll_banners: non-Warlock crew leader gets WuberScrollKickButton and uninvites + blocks", function()
	local w = T.newWorld()
	local d = w:addClient(T.BOB, { spot = "Ratchet", class = "MAGE" })
	local r = T.rider(w, "Castmage", { spot = "Orgrimmar", class = "MAGE" })
	T.settle(w)
	w:invite(d, "Castmage")
	w:advance(0.5)
	r.env.AcceptGroup()
	w:advance(0.5)
	ok(d.player.group and r.player.group == d.player.group, "Castmage is in non-Warlock crew leader's group")

	d.W.Drive.SetRunner(true)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)

	-- Negative check: before a kickPending banner is shown, WuberScrollKickButton stays hidden
	d.W.UI.SyncSecure()
	local sec = d.W.UI.secure and d.W.UI.secure.scrollKick
	ok(sec ~= nil, "WuberScrollKickButton is created for non-Warlock crew leader")
	eq(sec:IsShown(), false, "WuberScrollKickButton stays hidden when no kickPending banner is shown")

	d.W.Drive.scrollAbuse["castmage"] = {
		key = "castmage",
		name = "Castmage",
		status = "casting scroll",
		kickPending = true,
		hopFeeDue = 5000,
		at = w.now,
	}
	d.W.Driver.RefreshNow()
	w:advance(1.2) -- (3.0.0: a button that has just come takes no click for a moment)

	d.W.UI.SyncSecure()
	ok(sec:IsShown(), "WuberScrollKickButton is shown over Kick & Block for non-Warlock crew leader")
	d:clickOn(sec)
	w:advance(0.2)

	eq(d.W.Drive.scrollAbuse["castmage"].kickPending, false, "kickPending cleared after non-Warlock secure click")
	ok(d.W.Drive.BlockEntry("castmage") ~= nil, "Castmage is blacklisted after non-Warlock secure click")
	eq(r.player.group, nil, "Castmage is uninvited from group by /uninvite")
end)
