-- Tests of 2.6.3 step 16: Helper nudge (signal bar colour + tip + copy box + one rate-limited toast).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function mkHelperData(W, now, madeAge, checkedAge)
	local rs = W.Ruleset() or "EU-PvE"
	local fac = (type(W.Faction) == "function" and W.Faction()) or "H"
	local d = {
		v = 1,
		made = now - (madeAge or 60),
		[rs] = { [fac] = { "Anita|d|1|1", "Bob|r|1|1" } },
	}
	if checkedAge ~= nil then d.checked = now - checkedAge end
	return d
end

local function setup(opts)
	opts = opts or {}
	local w = T.newWorld({ realm = H.FOUNDER_REALM })
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	local W = r.W
	if opts.isMac then
		r.env.IsMacClient = function() return true end
	end
	if opts.helperData ~= nil then
		r.env.WuberHelperData = opts.helperData
		W.Mod("Net.Discovery").loadHelperList()
	end
	if opts.tipsOn ~= nil then W.db.tipsOn = opts.tipsOn end
	if opts.nudgeAt ~= nil then W.db.helperNudgeAt = opts.nudgeAt end
	if opts.nudgeOff ~= nil then W.db.helperNudgeOff = opts.nudgeOff end
	return w, r, W
end

local function rgbEq(actual, expected, msg)
	ok(actual and expected, msg .. " (tables present)")
	ok(math.abs((actual[1] or 0) - (expected[1] or 0)) < 0.02
		and math.abs((actual[2] or 0) - (expected[2] or 0)) < 0.02
		and math.abs((actual[3] or 0) - (expected[3] or 0)) < 0.02,
		msg .. (" (got %.2f,%.2f,%.2f expected %.2f,%.2f,%.2f)"):format(
			actual[1] or 0, actual[2] or 0, actual[3] or 0,
			expected[1] or 0, expected[2] or 0, expected[3] or 0))
end

local function signalTipText(r)
	local UI = r.W.UI
	local ph = UI.state and UI.state.phone
	ok(ph and ph.signal, "signal frame exists")
	local tip = ph.signal.wuberTip
	local body = tip and tip.text
	if type(body) == "function" then return body(ph.signal) end
	return body or ""
end

test("helper nudge: HelperStatus and signal bar colour + tip for none, stale, ok, old helper, mac", function()
	-- 1. none
	do
		local w, r, W = setup()
		W.UI.Toggle(true)
		eq(W.HelperStatus(), "none", "none when WuberHelperData missing")
		W.UI.UpdateStatusBar()
		local ph = W.UI.state.phone
		rgbEq({ ph.signal.lit:GetVertexColor() }, { W.Theme.RGB("helperRed") }, "none -> helperRed")
		local tip = signalTipText(r)
		ok(tip:find("Wuber Helper: not installed.", 1, true), "none tip has not installed")
		ok(tip:find("It finds open drivers on every layer in seconds. Free for Windows.", 1, true), "none tip has free for Windows")
		ok(tip:find("Get it at wuber.io/helper", 1, true), "none tip has URL")
		-- click opens copy box with wuber.io/helper
		ph.signal:GetScript("OnMouseUp")(ph.signal)
		local box = W.UI.HelperCopyBox and W.UI.HelperCopyBox()
		ok(box and H.visible(box), "clicking signal bars on none opens copy box")
		eq(box.edit:GetText(), "wuber.io/helper", "copy box has exact URL")
		T.clean(w)
	end

	-- 2. stale (checked 3 hours old)
	do
		local w, r, W = setup()
		local now = r.env.time()
		r.env.WuberHelperData = mkHelperData(W, now, 10800, 3 * 3600 + 60)
		W.Mod("Net.Discovery").loadHelperList()
		W.UI.Toggle(true)
		eq(W.HelperStatus(), "stale", "stale when checked > 2h old")
		local info = W.HelperListInfo()
		ok(info and info.checked == r.env.WuberHelperData.checked, "HelperListInfo populates checked")
		W.UI.UpdateStatusBar()
		local ph = W.UI.state.phone
		rgbEq({ ph.signal.lit:GetVertexColor() }, { W.Theme.RGB("helperAmber") }, "stale -> helperAmber")
		local tip = signalTipText(r)
		ok(tip:find("Wuber Helper: installed, but not updating.", 1, true), "stale tip has not updating")
		ok(tip:find("Make sure it is running (look for its icon by your clock), then type /reload.", 1, true), "stale tip has reload instruction")
		ph.signal:GetScript("OnMouseUp")(ph.signal)
		local box = W.UI.HelperCopyBox and W.UI.HelperCopyBox()
		ok(box and H.visible(box), "clicking signal bars on stale opens copy box")
		eq(box.edit:GetText(), "wuber.io/helper", "copy box has exact URL on stale")
		T.clean(w)
	end

	-- 3. ok (checked 10 min old, made 3 days old -> quiet realm stays green)
	do
		local w, r, W = setup()
		local now = r.env.time()
		r.env.WuberHelperData = mkHelperData(W, now, 3 * 86400, 600)
		W.Mod("Net.Discovery").loadHelperList()
		W.UI.Toggle(true)
		eq(W.HelperStatus(), "ok", "ok when checked 10 min old even if made 3 days old")
		W.UI.UpdateStatusBar()
		local ph = W.UI.state.phone
		rgbEq({ ph.signal.lit:GetVertexColor() }, { W.Theme.RGB("helperGreen") }, "ok -> helperGreen")
		local tip = signalTipText(r)
		ok(tip:find("Wuber Helper: working. Drivers on every layer are found in seconds.", 1, true), "ok tip has working line")
		T.clean(w)
	end

	-- 4. ok (no checked field: older Helper)
	do
		local w, r, W = setup()
		local now = r.env.time()
		r.env.WuberHelperData = mkHelperData(W, now, 3 * 86400, nil)
		W.Mod("Net.Discovery").loadHelperList()
		W.UI.Toggle(true)
		eq(W.HelperStatus(), "ok", "ok when checked field missing (older Helper)")
		W.UI.UpdateStatusBar()
		local ph = W.UI.state.phone
		rgbEq({ ph.signal.lit:GetVertexColor() }, { W.Theme.RGB("helperGreen") }, "older Helper -> helperGreen")
		T.clean(w)
	end

	-- 5. mac (IsMacClient true -> normal colour, no Helper tip)
	do
		local w, r, W = setup({ isMac = true })
		W.UI.Toggle(true)
		eq(W.HelperStatus(), "mac", "mac when IsMacClient is true")
		W.UI.UpdateStatusBar()
		local ph = W.UI.state.phone
		rgbEq({ ph.signal.lit:GetVertexColor() }, { W.Theme.RGB("white") }, "mac -> normal white colour")
		local tip = signalTipText(r)
		ok(not tip:find("Wuber Helper", 1, true), "mac tip never mentions Wuber Helper")
		T.clean(w)
	end
end)

test("helper nudge: toast timing, Get it copy box, stale How to fix, and suppression rules", function()
	-- 1. Shows once for none after 60 s out of combat, Get it opens copy box
	do
		local w, r, W = setup()
		local Bird = W.Mod("UI.Bird")
		w:advance(30)
		local c = Bird.HelperCard and Bird.HelperCard()
		ok(not (c and H.visible(c)), "not shown before 60 s")
		w:advance(35)
		c = Bird.HelperCard and Bird.HelperCard()
		ok(c and H.visible(c), "shown after 60 s out of combat")
		eq(c.text:GetText(), "Find drivers faster", "toast title")
		eq(c.line:GetText(), "The Wuber Helper finds open drivers on every layer in seconds.", "none toast body")
		eq(c.primary.label:GetText(), "Get it", "none primary button")
		eq(c.notNow.label:GetText(), "Not now", "not now button")
		eq(c.never.label:GetText(), "Don't show again", "never button")
		r:clickOn(c.primary)
		w:advance(0.3)
		ok(not H.visible(c), "Get it hides toast")
		local box = W.UI.HelperCopyBox and W.UI.HelperCopyBox()
		ok(box and H.visible(box), "Get it opens copy box")
		eq(box.edit:GetText(), "wuber.io/helper", "copy box has exact URL")
		ok(type(W.db.helperNudgeAt) == "number" and W.db.helperNudgeAt > 0, "saves helperNudgeAt timestamp")
		-- same session: never again even if timestamp cleared
		W.db.helperNudgeAt = nil
		eq(Bird.ShowHelperNudge(), false, "never more than once a session")
		T.clean(w)
	end

	-- 2. Stale toast: line + How to fix + Not now
	do
		local w, r, W = setup()
		local now = r.env.time()
		r.env.WuberHelperData = mkHelperData(W, now, 10800, 3 * 3600 + 60)
		W.Mod("Net.Discovery").loadHelperList()
		local Bird = W.Mod("UI.Bird")
		w:advance(65)
		local c = Bird.HelperCard and Bird.HelperCard()
		ok(c and H.visible(c), "stale toast shown after 60 s")
		eq(c.text:GetText(), "Your Wuber Helper isn't updating", "stale card, its large line")
		eq(c.line:GetText(), "Is it running?", "and the question under it")
		eq(c.primary.label:GetText(), "How to fix", "stale primary button")
		r:clickOn(c.primary)
		ok(c.line:GetText():find("Make sure it is running", 1, true), "How to fix shows stale tip text")
		r:clickOn(c.notNow)
		w:advance(0.3)
		ok(not H.visible(c), "Not now hides toast")
		T.clean(w)
	end

	-- 3. Blocked in combat, instance, raid, mid-ride
	do
		local w, r, W = setup()
		local Bird = W.Mod("UI.Bird")
		r.env.InCombatLockdown = function() return true end
		w:advance(65)
		eq(Bird.ShowHelperNudge(), false, "never in combat")
		r.env.InCombatLockdown = function() return false end

		r.env.IsInInstance = function() return true, "party" end
		eq(Bird.ShowHelperNudge(), false, "never in instance")
		r.env.IsInInstance = function() return false, "none" end

		r.env.IsInRaid = function() return true end
		eq(Bird.ShowHelperNudge(), false, "never in raid")
		r.env.IsInRaid = function() return false end

		W.ride = { status = "requested", driver = "anita", driverName = "Anita", dest = "Stormwind", price = 5000 }
		eq(Bird.ShowHelperNudge(), false, "never mid-ride")
		W.ride = nil
		T.clean(w)
	end

	-- 4. Rate-limit (3 days), Don't show again, Mac, tipsOn off
	do
		local w, r, W = setup()
		W.db.helperNudgeAt = r.env.time() - (2 * 86400)
		w:advance(65)
		local Bird = W.Mod("UI.Bird")
		ok(not (Bird.HelperCard() and H.visible(Bird.HelperCard())), "not within 3 days")
		T.clean(w)
	end

	do
		local w, r, W = setup({ nudgeOff = true })
		w:advance(65)
		local Bird = W.Mod("UI.Bird")
		ok(not (Bird.HelperCard() and H.visible(Bird.HelperCard())), "never after Don't show again")
		T.clean(w)
	end

	do
		local w, r, W = setup({ isMac = true })
		w:advance(65)
		local Bird = W.Mod("UI.Bird")
		ok(not (Bird.HelperCard() and H.visible(Bird.HelperCard())), "never on Mac")
		T.clean(w)
	end

	do
		local w, r, W = setup({ tipsOn = false })
		w:advance(65)
		local Bird = W.Mod("UI.Bird")
		ok(not (Bird.HelperCard() and H.visible(Bird.HelperCard())), "never when tipsOn switch is off")
		T.clean(w)
	end
end)

test("helper nudge: retries after 60 s when blocked by raid or window, copy box closes on hide/page/MAYOPEN_CLOSED/Escape, and MayOpen gates other cards", function()
	-- 1a. Retry loop when UI.MayOpen is true but IsInRaid blocks at 60 s
	do
		local w, r, W = setup()
		local Bird = W.Mod("UI.Bird")
		r.env.IsInRaid = function() return true end
		w:advance(65)
		ok(not (Bird.HelperCard() and H.visible(Bird.HelperCard())), "blocked at 65 s while in raid")
		r.env.IsInRaid = function() return false end
		w:advance(5)
		local c = Bird.HelperCard and Bird.HelperCard()
		ok(c and H.visible(c), "retries and opens after leaving raid within 600 s window")
		T.clean(w)
	end

	-- 1b. Retry loop when Wuber window is open at 60 s + MayOpen gates lower-priority cards
	do
		local w, r, W = setup()
		local Bird = W.Mod("UI.Bird")
		W.UI.Toggle(true)
		w:advance(65)
		ok(not (Bird.HelperCard() and H.visible(Bird.HelperCard())), "blocked at 65 s while window is open")
		W.UI.Toggle(false)
		w:advance(5)
		local c = Bird.HelperCard and Bird.HelperCard()
		ok(c and H.visible(c), "retries and opens after window closes within 600 s window")
		-- 2. MayOpen: weekly (rank 9) outranks helperNudge (rank 10), while unlisted/lower-priority cards wait for helperNudge
		eq(W.UI.MayOpen("weekly"), true, "weekly outranks helperNudge and is not starved")
		local may, why, who = W.UI.MayOpen("later_card")
		eq(may, false, "lower-priority card waits while helper nudge card is visible")
		eq(why, "other", "MayOpen reason is other")
		eq(who, "helperNudge", "MayOpen identifies helperNudge")
		T.clean(w)
	end

	-- 3. Copy box: registered in UISpecialFrames and closes on MAYOPEN_CLOSED, PAGE, and window hide
	do
		local w, r, W = setup()
		W.UI.Toggle(true)
		local box = W.UI.ShowHelperCopy()
		ok(box and H.visible(box), "copy box shown")
		local inSpecial = false
		for _, name in ipairs(r.env.UISpecialFrames or {}) do
			if name == "WuberHelperCopyBox" then inSpecial = true end
		end
		ok(inSpecial, "WuberHelperCopyBox registered in UISpecialFrames for Escape")
		W.Fire("MAYOPEN_CLOSED", "combat")
		ok(not H.visible(box), "copy box closes on MAYOPEN_CLOSED")
		W.UI.ShowHelperCopy()
		ok(H.visible(box), "copy box shown again")
		W.Fire("PAGE", "home")
		ok(not H.visible(box), "copy box closes on PAGE")
		W.UI.ShowHelperCopy()
		ok(H.visible(box), "copy box shown a third time")
		W.UI.Toggle(false)
		w:advance(0.5)
		ok(not H.visible(box), "copy box closes when Wuber window hides")
		T.clean(w)
	end
end)
