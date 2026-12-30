-- Tests of 2.6.3 step 16: the Wuber Helper on the signal bars (colour, tip) and the box with its web address.
-- (3.0.0) No card about the Helper comes by itself any more ("Find drivers faster", "Get Wuber Helper"): not at login, not after rides.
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

test("helper nudge: nothing about the Helper comes by itself: not at login, whatever its status, nor after a driver's third summon or a rider's second ride", function()
	for _, status in ipairs({ "none", "stale" }) do
		local w, r, W = setup()
		if status == "stale" then
			r.env.WuberHelperData = mkHelperData(W, r.env.time(), 10800, 3 * 3600 + 60)
			W.Mod("Net.Discovery").loadHelperList()
		end
		eq(W.HelperStatus(), status, "the Helper: " .. status)
		local function onScreen()
			local n = 0
			for _, kid in ipairs({ r.env.UIParent:GetChildren() }) do if H.visible(kid) then n = n + 1 end end
			return n
		end
		local before = onScreen()
		for _ = 1, 12 do
			w:advance(10)
			eq(onScreen(), before, status .. ": nothing comes up after login")
		end
		W.Char().helperSummons = 2
		for i = 1, 4 do W.Fire("DRIVE_PAID", "Rider " .. i, 5000, 0, nil, true, "t", 5000) end
		for i = 1, 3 do W.AddTrip({ id = "ride-" .. i, at = r.env.time() + i, driver = "Mia Runner", driverKey = "mia runner", dest = "Orgrimmar", price = 5000 }) end
		w:advance(120)
		for _, name in ipairs({ "WuberHelperNudgeCard", "WuberGetHelperCard", "WuberHelperCopyBox" }) do eq(r.env[name], nil, status .. ": " .. name .. " is not made") end
		eq(#w.errors, 0, table.concat(w.errors, "\n"))
		T.clean(w)
	end
end)

test("helper nudge: the copy box closes on hide/page/MAYOPEN_CLOSED/Escape, and its parts say what they do", function()
	-- registered in UISpecialFrames and closes on MAYOPEN_CLOSED, PAGE, and window hide
	do
		local w, r, W = setup()
		W.UI.Toggle(true)
		local box = W.UI.ShowHelperCopy()
		ok(box and H.visible(box), "copy box shown")
		for _, part in ipairs({ { box.x, "Close" }, { box.edit, "Get Wuber Helper", "Press Ctrl+C to copy, then paste in your browser." } }) do
			part[1]:GetScript("OnEnter")(part[1])
			eq(W.Theme.TipOwner(), part[1], "its tip shows")
			local tip = part[1].wuberTip
			local function words(x) return type(x) == "function" and x(part[1]) or x end
			eq(words(tip.title), part[2], "its words") eq(words(tip.text), part[3], "and what it does")
			part[1]:GetScript("OnLeave")(part[1])
		end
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
