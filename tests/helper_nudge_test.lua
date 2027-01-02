-- Tests of 2.6.3 step 16: the Wuber Helper and the signal bars. (4.2.1) The Helper is retired: whatever its state, the bars are
-- white, their tip names no Helper and a click opens Help, as on a Mac; the box with its web address is gone.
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

-- every state of the Helper, and a Mac, which has none: { what W.HelperStatus says, what it is, the Helper's file (nil: none) }
local STATES = {
	{ "none", "no file", nil },
	{ "stale", "checked 3 hours ago", function(W, now) return mkHelperData(W, now, 10800, 3 * 3600 + 60) end },
	{ "nolist", "a file with no list", function(_, now) return { v = 1, made = 0, checked = now - 60, helper = "1.1.4" } end },
	{ "elsewhere", "a list for another server type", function(W, now)
		local d = mkHelperData(W, now, 60, 60)
		local rs = W.Ruleset() or "EU-PvE"
		d[rs == "EU-PvP" and "EU-PvE" or "EU-PvP"], d[rs] = d[rs], nil
		return d
	end },
	{ "ok", "checked 10 minutes ago, made 3 days ago", function(W, now) return mkHelperData(W, now, 3 * 86400, 600) end },
	{ "ok", "an older Helper, no checked field", function(W, now) return mkHelperData(W, now, 3 * 86400, nil) end },
	{ "mac", "a Mac", nil, true },
}

test("helper nudge: HelperStatus for none, stale, nolist, elsewhere, ok, old helper, mac: white signal bars, no Helper in their tip, a click opens Help", function()
	for _, s in ipairs(STATES) do
		local want, what = s[1], s[1] .. " (" .. s[2] .. ")"
		local w, r, W = setup({ isMac = s[4] })
		if s[3] then
			r.env.WuberHelperData = s[3](W, r.env.time())
			W.Mod("Net.Discovery").loadHelperList()
		end
		W.UI.Toggle(true)
		eq(W.HelperStatus(), want, what)
		if want == "stale" then
			local info = W.HelperListInfo()
			ok(info and info.checked == r.env.WuberHelperData.checked, "HelperListInfo populates checked")
		end
		W.UI.UpdateStatusBar()
		local ph = W.UI.state.phone
		rgbEq({ ph.signal.lit:GetVertexColor() }, { W.Theme.RGB("white") }, what .. " -> white bars")
		eq(ph.signal.bars, W.UI.SignalBars(), what .. ": as many bars as the connection has")
		local tip = signalTipText(r)
		ok(not tip:find("Helper", 1, true) and not tip:find("wuber.io/helper", 1, true), what .. ": the tip names no Helper: " .. tip)
		ok(tip:find("Few drivers? Click to see how Wuber finds them", 1, true), what .. ": the tip ends with what a click does: " .. tip)
		ok(not W.UI.HelpShown(), what .. ": control: Help is shut")
		r:clickOn(ph.signal)
		w:advance(1)
		ok(W.UI.HelpShown(), what .. ": a click on the bars opens Help")
		eq(r.env.WuberHelperCopyBox, nil, what .. ": and no box with an address")
		eq(#w.errors, 0, table.concat(w.errors, "\n"))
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

test("helper nudge: the box with the Helper's web address is gone: no click makes it, and nothing is left that opens, closes or names it", function()
	for _, status in ipairs({ "none", "stale" }) do
		local w, r, W = setup()
		if status == "stale" then
			r.env.WuberHelperData = mkHelperData(W, r.env.time(), 10800, 3 * 3600 + 60)
			W.Mod("Net.Discovery").loadHelperList()
		end
		eq(W.HelperStatus(), status, "the Helper: " .. status)
		W.UI.Toggle(true)
		for _, name in ipairs({ "ShowHelperCopy", "HelperCopyBox", "HideHelperCopy" }) do eq(W.UI[name], nil, "UI." .. name .. " is gone") end
		r:clickOn(W.UI.state.phone.signal)
		w:advance(1)
		eq(r.env.WuberHelperCopyBox, nil, status .. ": a click on the signal bars makes no box")
		eq(#r:findText("wuber.io/helper", true, true), 0, status .. ": the address stands in nothing Wuber made")
		for _, name in ipairs(r.env.UISpecialFrames or {}) do ok(name ~= "WuberHelperCopyBox", "not among the frames Escape closes") end
		for _, name in ipairs(W.UI.SELF_CARDS) do ok(name ~= "WuberHelperCopyBox", "not among Wuber's own cards") end
		W.Fire("MAYOPEN_CLOSED", "combat")
		W.Fire("PAGE", "home")
		W.UI.Toggle(false)
		w:advance(0.5)
		eq(r.env.WuberHelperCopyBox, nil, status .. ": nor does what used to close it")
		eq(#w.errors, 0, table.concat(w.errors, "\n"))
		T.clean(w)
	end
end)
