-- Gate test for Settings coverage (merged with google_b2_settings_probe_test.lua) and post-2.4.5
-- dynamic screens (ListBar, HeardRows, WuberDriveMini), reading the single control registry in
-- tests/buttons/effects.lua (E.settings, E.groups, E.screenRules).
-- Tour-screen button coverage lives in tests/buttons/google_b4_button_gate_test.lua.
-- Includes self-checks proving a synthetic unprobed button or Settings control/row fails the single gate.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local S = H.state
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)
local Eff = dofile(T.dir .. "/buttons/effects.lua")
local GF = dofile(T.dir .. "/lib/gatefix.lua")

local function readAll(path)
	local f = io.open(path, "rb")
	if not f then return "" end
	local text = f:read("*a") or ""
	f:close()
	return text
end

local function loadProbesIndex()
	local probed = {}
	local probesDir = T.dir .. "/buttons/probes"
	for _, path in ipairs(H.listFiles(probesDir, "lua")) do
		if not path:match("[/\\]TODO%.lua$") then
			local list = assert(loadfile(path))()
			if type(list) == "table" then
				for _, row in ipairs(list) do
					if type(row) == "table" and row.id and row.on then
						probed[row.on] = probed[row.on] or {}
						probed[row.on][row.id] = true
					end
				end
			end
		end
	end
	return probed
end

local function loadCoverage()
	local cov = {
		tourProbed = loadProbesIndex(),
		probes2ById = {},
		settingsByKey = {},
		settingsByLabel = {},
		b2Bodies = {},
		b20Keys = {},
	}

	-- 1. tests/probes2/b20_button_probes_test.lua META (dynamic button probes)
	local btnPath = T.dir .. "/probes2/b20_button_probes_test.lua"
	local btnMeta = assert(loadstring(readAll(btnPath), "@" .. btnPath))()
	for _, entry in ipairs(btnMeta and btnMeta.buttons or {}) do
		cov.probes2ById[entry.id] = true
		if entry.screen then
			cov.tourProbed[entry.screen] = cov.tourProbed[entry.screen] or {}
			cov.tourProbed[entry.screen][entry.id] = true
		end
	end
	-- Live dynamic controls already probed in tests/buttons/b12_screen_probes_test.lua
	cov.tourProbed["float_open"] = cov.tourProbed["float_open"] or {}
	cov.tourProbed["float_open"]["Pause <Button> @Mini.lua"] = true
	cov.tourProbed["float_open"]["Stop driving <Button> @Mini.lua"] = true

	-- 2. Single Settings registry in tests/buttons/effects.lua (E.settings)
	for _, row in ipairs(Eff.settings or {}) do
		if row.key and not row.infoOnly then
			cov.settingsByKey[row.key] = row
		end
		if row.label and row.label ~= "" then
			cov.settingsByLabel[row.label] = row
		end
	end

	-- 3. Probe bodies in google_b2_settings_probe_test.lua and b20_settings_probes_test.lua
	local b2Path = T.dir .. "/buttons/google_b2_settings_probe_test.lua"
	cov.b2Bodies = assert(loadstring(readAll(b2Path), "@" .. b2Path))() or {}

	local setPath = T.dir .. "/probes2/b20_settings_probes_test.lua"
	local setMeta = assert(loadstring(readAll(setPath), "@" .. setPath))()
	for _, entry in ipairs(setMeta and setMeta.settings or {}) do
		if entry.key and not entry.infoOnly then
			cov.b20Keys[entry.key] = true
		end
	end

	return cov
end

-- Pure gate evaluator reading tests/buttons/effects.lua:
-- returns { ok, missingButtons, missingSettingsKeys, missingSettingsRows, staleSettingsKeys, missingBodies }.
local function evaluateCoverage(scan, cov)
	local missingButtons = {}
	local missingSettingsKeys = {}
	local missingSettingsRows = {}
	local staleSettingsKeys = {}
	local missingBodies = {}

	-- 1. Tour controls (checked against tests/buttons/effects.lua via Eff.tourCovered)
	for _, item in ipairs(scan.tourControls or {}) do
		if not Eff.tourCovered(item.screen, item.id, Lib.groupOf, cov.tourProbed) then
			missingButtons[#missingButtons + 1] = item.id .. " (on " .. item.screen .. ")"
		end
	end

	-- 2. Live post-2.4.5 dynamic controls (must be probed)
	for _, item in ipairs(scan.dynamicControls or {}) do
		local id = item.id
		local hasProbe = cov.probes2ById[id]
			or (cov.tourProbed[item.screen] and cov.tourProbed[item.screen][id])
		if not hasProbe then
			missingButtons[#missingButtons + 1] = id .. " (dynamic: " .. item.screen .. ")"
		end
	end

	-- 3. Settings st.controls keys against E.settings
	if scan.settingKeys then
		local liveKeys = {}
		for _, k in ipairs(scan.settingKeys) do
			liveKeys[k] = true
			if not cov.settingsByKey[k] then
				missingSettingsKeys[#missingSettingsKeys + 1] = k
			end
		end
		if scan.checkStale then
			for _, row in ipairs(Eff.settings or {}) do
				if row.key and not row.infoOnly and not row.optional and not liveKeys[row.key] then
					staleSettingsKeys[#staleSettingsKeys + 1] = row.key
				end
				if row.probe == "b2" and not row.skip and not cov.b2Bodies[row.key] then
					missingBodies[#missingBodies + 1] = row.key .. " (probe = b2 missing body in google_b2_settings_probe_test.lua)"
				elseif row.probe == "b20" and not cov.b20Keys[row.key] then
					missingBodies[#missingBodies + 1] = row.key .. " (probe = b20 missing META in b20_settings_probes_test.lua)"
				end
			end
		end
	end

	-- 4. Settings st.index row labels against E.settings
	for _, label in ipairs(scan.settingRows or {}) do
		if not cov.settingsByLabel[label] then
			missingSettingsRows[#missingSettingsRows + 1] = label
		end
	end

	table.sort(missingButtons)
	table.sort(missingSettingsKeys)
	table.sort(missingSettingsRows)
	table.sort(staleSettingsKeys)
	table.sort(missingBodies)

	local passed = #missingButtons == 0
		and #missingSettingsKeys == 0
		and #missingSettingsRows == 0
		and #staleSettingsKeys == 0
		and #missingBodies == 0

	return {
		ok = passed,
		missingButtons = missingButtons,
		missingSettingsKeys = missingSettingsKeys,
		missingSettingsRows = missingSettingsRows,
		staleSettingsKeys = staleSettingsKeys,
		missingBodies = missingBodies,
	}
end

local function scanLiveSettings(ctx)
	local W, w = ctx.W, ctx.w
	W.SetAdvanced(true)
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.db.hidden["Somebody Hidden"] = true -- (3.0.0: the row Blocked drivers is made while somebody is hidden)
	W.Drive.SetOpt("chooseCaster", true) -- (3.0.0: Take turns and the list are there while the driver chooses who summons)
	-- (3.0.0: a row that only says what Wuber does anyway is made for whoever changed it)
	for _, key in ipairs({ "ballerOthers", "glowOthers", "eatsMark" }) do W.db[key] = false end
	ctx.c.env.date = function(f, t) return f == "%m" and "12" or os.date(f, t) end -- (the hat has its row in December)
	for key, on in pairs({ clickersOffline = true, needShards = false, remindPay = false, skipLowOffers = false }) do W.Drive.SetOpt(key, on) end
	W.UI.OpenSettings("riding")
	w:advance(0.6)

	local st = W.UI.settings
	local keys, rows = {}, {}
	for k in pairs(st.controls or {}) do
		keys[#keys + 1] = k
	end
	if #(st.badges or {}) > 0 then
		keys[#keys + 1] = "badges"
	end
	table.sort(keys)

	local seenRow = {}
	for _, rec in ipairs(st.index or {}) do
		local lbl = tostring(rec.label or "")
		if lbl ~= "" and not seenRow[lbl] then
			seenRow[lbl] = true
			rows[#rows + 1] = lbl
		end
	end
	table.sort(rows)

	-- Verify Simple mode builds cleanly across all 5 sections
	W.SetAdvanced(false)
	W.UI.LayoutSettings()
	w:advance(0.3)
	for _, sec in ipairs({ "riding", "driving", "map", "sound", "window" }) do
		W.UI.OpenSettings(sec)
		w:advance(0.2)
	end
	W.SetAdvanced(true)
	return keys, rows
end

local function scanDynamicPost245Controls()
	local out = {}
	local function collectFrom(ctx, screenName, fileFilter)
		local seen = {}
		for _, ctl in ipairs(Lib.controls(ctx)) do
			if not Lib.isChrome(ctl.id) and not seen[ctl.id] then
				local f = ctl.id:match("@([%w_]+%.lua)$")
				if not fileFilter or fileFilter[f] then
					seen[ctl.id] = true
					out[#out + 1] = { screen = screenName, id = ctl.id }
				end
			end
		end
	end

	-- (a) ListBar on Home (Sort, Open now, busy hidden Show)
	local ctx1 = Lib.newWorld()
	local w1, W1 = ctx1.w, ctx1.W
	W1.db.coach = true
	w1:inject("Open One", "D~1~Ratchet~1413~500~500~5000~Svc~open~1~4~~2.4.9~~0~1~~1", "CHANNEL")
	w1:inject("Busy One", "D~1~Ratchet~1413~500~500~5100~Svc~busy~1~4~~2.4.9~~2~1~~1", "CHANNEL")
	w1:advance(0.5)
	W1.UI.Toggle(true)
	W1.UI.EndSplash()
	W1.UI.EndCoach()
	W1.UI.SelectTab("Ride")
	W1.UI.Show("home")
	w1:advance(0.6)
	W1.Mod("UI.Rider.ListBar").SetFreeOnly(true)
	W1.UI.Refresh(true)
	w1:advance(0.4)
	collectFrom(ctx1, "home_list", { ["ListBar.lua"] = true })

	-- (b) HeardRows on Home (Whisper button scrolled into view)
	local ctx2 = Lib.newWorld()
	local w2, c2, W2 = ctx2.w, ctx2.c, ctx2.W
	W2.db.coach = true
	W2.db.heardSellers = true
	W2.UI.Toggle(true)
	W2.UI.EndSplash()
	W2.UI.EndCoach()
	W2.UI.SelectTab("Ride")
	W2.UI.Show("home")
	w2:advance(0.4)
	w2:chatFrom("Cal Seller", "WTS summons to Undercity 2g", "CHANNEL", "Trade")
	w2:advance(1.5)
	local row1 = W2.UI.state.screens.home.heardPool and W2.UI.state.screens.home.heardPool[1]
	if row1 and row1.button then
		c2:scrollIntoView(row1.button)
		w2:advance(0.6)
	end
	collectFrom(ctx2, "home_heard", { ["HeardRows.lua"] = true })

	-- (c) WuberDriveMini (Main window pill)
	local ctx3 = Lib.newWorld()
	local w3, W3 = ctx3.w, ctx3.W
	W3.Char().wizard = true
	W3.Char().welcomed = true
	W3.Drive.Button.KeepClosed(true)
	W3.Drive.SetOpen(true)
	if W3.UI.IsShown() then W3.UI.Toggle(false) end
	w3:advance(0.8)
	if W3.UI.drive and W3.UI.drive.mini then W3.UI.drive.mini.dirty = true end
	W3.Driver.UpdateMini()
	w3:advance(0.4)
	collectFrom(ctx3, "float_open", { ["Mini.lua"] = true })

	return out
end

local function judge(scan, cov, ctx)
	local res = evaluateCoverage(scan, cov)
	for _, m in ipairs(res.missingButtons) do GF.note("b20-probes", "hand", m) end
	for _, m in ipairs(res.missingSettingsKeys) do GF.note("b20-probes", "hand", "Settings key " .. m) end
	for _, m in ipairs(res.missingSettingsRows) do GF.note("b20-probes", "hand", "Settings row " .. m) end
	ok(#res.missingButtons == 0, #res.missingButtons .. " unprobed button(s) missing from tests/buttons/effects.lua:\n  " .. table.concat(res.missingButtons, "\n  ")
		.. (#res.missingButtons > 0 and GF.hint("b20-probes") or ""))
	ok(#res.missingSettingsKeys == 0, #res.missingSettingsKeys .. " Settings control key(s) missing from tests/buttons/effects.lua (E.settings):\n  " .. table.concat(res.missingSettingsKeys, "\n  "))
	ok(#res.missingSettingsRows == 0, #res.missingSettingsRows .. " Settings row label(s) missing from tests/buttons/effects.lua (E.settings):\n  " .. table.concat(res.missingSettingsRows, "\n  "))
	ok(#res.staleSettingsKeys == 0, #res.staleSettingsKeys .. " stale E.settings row(s) in tests/buttons/effects.lua:\n  " .. table.concat(res.staleSettingsKeys, "\n  "))
	ok(#res.missingBodies == 0, #res.missingBodies .. " E.settings row(s) missing probe body:\n  " .. table.concat(res.missingBodies, "\n  "))
	eq(res.ok, true, "overall probe coverage gate passed")
	if ctx then eq(#ctx.w.errors, ctx.errors0, "no Lua errors during gate walk") end
end

test("probes2 b20 gate: every Settings row and control has a probe", function()
	local cov = loadCoverage()
	local ctx = Lib.newWorld()
	dofile(T.dir .. "/lib/group_finder_on.lua")(ctx.W) -- (2.9.13) its row stands in the registry, the released files do not draw it
	local settingKeys, settingRows = scanLiveSettings(ctx)
	judge({ settingKeys = settingKeys, settingRows = settingRows, checkStale = true }, cov, ctx)

	-- Also verify the buttons walk on settings groups produces zero Lua errors across Simple and Advanced
	for _, g in ipairs({ "settings1", "settings2", "settings3" }) do
		for _, s in ipairs(Lib.screens(ctx)) do
			if Lib.groupOf(s.id) == g then
				Lib.show(ctx, s)
			end
		end
	end
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors during settings walk")
end)

test("probes2 b20 gate: every post-2.4.5 dynamic button has a probe", function()
	local cov = loadCoverage()
	judge({ dynamicControls = scanDynamicPost245Controls() }, cov, nil)
end)

test("probes2 b20 gate self-check: synthetic unprobed button and Settings row cause the gate helper to fail", function()
	local cov = loadCoverage()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W

	-- 1. Create a real visible synthetic Wuber button on Home so Lib.controls(ctx) discovers it
	W.db.coach = true
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.EndCoach()
	W.UI.SelectTab("Ride")
	W.UI.Show("home")
	w:advance(0.5)

	local synBtn = c.env.CreateFrame("Button", nil, W.UI.state.win)
	synBtn:SetSize(120, 28)
	synBtn:SetPoint("CENTER", W.UI.state.win, "CENTER", 0, 0)
	synBtn:SetNormalFontObject("GameFontNormal")
	synBtn:SetText("Synthetic Unprobed Action")
	synBtn:EnableMouse(true)
	synBtn:Show()
	S[synBtn].lcTag = "Wuber"
	S[synBtn].lcSrc = "Synthetic.lua:1"

	local foundSynthetic = {}
	for _, ctl in ipairs(Lib.controls(ctx)) do
		if ctl.id:find("Synthetic Unprobed Action", 1, true) then
			foundSynthetic[#foundSynthetic + 1] = { screen = "home", id = ctl.id }
		end
	end
	ok(#foundSynthetic == 1, "Lib.controls discovered the synthetic live button")

	local btnFail = evaluateCoverage({ tourControls = foundSynthetic }, cov)
	eq(btnFail.ok, false, "single effects.lua gate MUST fail on synthetic unprobed button")
	eq(#btnFail.missingButtons, 1, "gate reported exactly 1 missing button")
	ok(btnFail.missingButtons[1]:find("Synthetic Unprobed Action", 1, true) ~= nil, "error names the synthetic button")

	-- 2. Inject a synthetic unprobed Settings control and Settings index row
	local settingKeys, settingRows = scanLiveSettings(ctx)
	W.UI.settings.controls["b20SyntheticSetting"] = synBtn
	W.UI.settings.index[#W.UI.settings.index + 1] = { frame = synBtn, label = "Synthetic Unprobed Setting Row" }

	local synKeys, synRows = {}, {}
	for k in pairs(W.UI.settings.controls) do synKeys[#synKeys + 1] = k end
	for _, rec in ipairs(W.UI.settings.index) do synRows[#synRows + 1] = tostring(rec.label or "") end

	local setFail = evaluateCoverage({
		settingKeys = synKeys,
		settingRows = synRows,
	}, cov)
	eq(setFail.ok, false, "single effects.lua gate MUST fail on synthetic unprobed Settings control/row")
	ok(#setFail.missingSettingsKeys >= 1, "gate caught synthetic unprobed st.controls key")
	ok(#setFail.missingSettingsRows >= 1, "gate caught synthetic unprobed st.index row")
	eq(setFail.missingSettingsKeys[1], "b20SyntheticSetting", "error names synthetic st.controls key")
	eq(setFail.missingSettingsRows[1], "Synthetic Unprobed Setting Row", "error names synthetic st.index row")

	-- Clean up synthetic entries
	W.UI.settings.controls["b20SyntheticSetting"] = nil
	W.UI.settings.index[#W.UI.settings.index] = nil
	synBtn:Hide()
	ok(#settingKeys >= 50 and #settingRows >= 50, "live Settings scan found full Settings inventory")
end)
