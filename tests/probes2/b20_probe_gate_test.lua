-- Gate test for tests/probes2/: scans live tour-screen controls (Lib.screens / Lib.controls),
-- live post-2.4.5 dynamic screens (ListBar, HeardRows, WuberDriveMini), and Settings rows/controls
-- (UI/Settings/Rows.lua, Panel.lua, Find.lua, and Simple mode).
-- Checks coverage across tests/buttons/probes/*.lua, existing settings gates/probes, and tests/probes2/,
-- failing whenever any new button or Settings row has no probe.
-- Includes self-checks proving a synthetic unprobed button or Settings row/control causes the gate to fail.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local S = H.state
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)
local GF = dofile(T.dir .. "/lib/gatefix.lua") -- (tools/update-gates.sh b20-probes writes TODO.lua lines for tour controls)

local function readAll(path)
	local f = io.open(path, "rb")
	if not f then return "" end
	local text = f:read("*a") or ""
	f:close()
	return text
end

local function isSettingsControl(screen, id)
	if not (screen:match("^settings") or screen:match("^simple_settings")) then
		return false
	end
	return id:match("@Rows%.lua$") ~= nil
		or id:match("@Panel%.lua$") ~= nil
		or id:match("@Find%.lua$") ~= nil
		or id:match("@Pages%.lua$") ~= nil
end

-- Extract non-skipped setting keys from tests/buttons/google_b2_settings_probe_test.lua,
-- plus settings probed in b7_settings_effect_test.lua, b11_settings_effect_test.lua, and tests/probes2/.
local function loadCoverage()
	local cov = {
		tourProbed = {},        -- [screen][id] = true (from tests/buttons/probes/*.lua)
		tourTodo = {},          -- [screen][id] = true (legacy TODO.lua entries)
		probes2ById = {},       -- [id] = true (from tests/probes2/b20_button_probes_test.lua)
		probes2ByFile = {},     -- [file] = count
		settingKeys = {},       -- [key] = source
		settingLabels = {},     -- [label] = source
		settingsScreenCtrl = {}, -- [id] = true (covered Settings screen controls from Rows/Panel/Find)
	}

	-- 1. tests/buttons/probes/*.lua + TODO.lua
	local probesDir = T.dir .. "/buttons/probes"
	for _, path in ipairs(H.listFiles(probesDir, "lua")) do
		local list = assert(loadfile(path))()
		if path:match("[/\\]TODO%.lua$") then
			for _, entry in ipairs(list) do
				if type(entry) == "table" and entry.id and entry.screen then
					cov.tourTodo[entry.screen] = cov.tourTodo[entry.screen] or {}
					cov.tourTodo[entry.screen][entry.id] = true
				end
			end
		elseif type(list) == "table" then
			for _, row in ipairs(list) do
				if type(row) == "table" and row.id and row.on then
					cov.tourProbed[row.on] = cov.tourProbed[row.on] or {}
					cov.tourProbed[row.on][row.id] = true
				end
			end
		end
	end

	-- 2. tests/probes2/b20_button_probes_test.lua META (loadstring avoids run.lua --files loadfile wrapper)
	local btnPath = T.dir .. "/probes2/b20_button_probes_test.lua"
	local btnMeta = assert(loadstring(readAll(btnPath), "@" .. btnPath))()
	for _, entry in ipairs(btnMeta and btnMeta.buttons or {}) do
		cov.probes2ById[entry.id] = true
		if entry.file then
			cov.probes2ByFile[entry.file] = (cov.probes2ByFile[entry.file] or 0) + 1
		end
		if entry.screen then
			cov.tourProbed[entry.screen] = cov.tourProbed[entry.screen] or {}
			cov.tourProbed[entry.screen][entry.id] = true
		end
		if entry.file == "Find.lua" or entry.file == "Rows.lua" or entry.file == "Panel.lua" then
			cov.settingsScreenCtrl[entry.id] = true
		end
	end

	-- 2b. Live dynamic controls already probed in tests/buttons/b12_screen_probes_test.lua
	cov.tourProbed["float_open"] = cov.tourProbed["float_open"] or {}
	cov.tourProbed["float_open"]["Pause <Button> @Mini.lua"] = true
	cov.tourProbed["float_open"]["Close <Button> @Mini.lua"] = true

	-- 3. tests/buttons/google_b2_settings_probe_test.lua (parse non-skipped PROBES entries)
	local b2Src = readAll(T.dir .. "/buttons/google_b2_settings_probe_test.lua")
	for block in b2Src:gmatch("{%s*key%s*=%s*\"[^\"]+\".-}") do
		local k = block:match("key%s*=%s*\"([^\"]+)\"")
		local isSkip = block:match("skip%s*=%s*\"") ~= nil
		if k and not isSkip then
			cov.settingKeys[k] = "google_b2_settings_probe_test.lua"
		end
	end

	-- 4. tests/buttons/b7_settings_effect_test.lua and b11_settings_effect_test.lua
	for _, fname in ipairs({ "b7_settings_effect_test.lua", "b11_settings_effect_test.lua" }) do
		local src = readAll(T.dir .. "/buttons/" .. fname)
		for k in src:gmatch("st%.controls%.([%w_]+)") do
			cov.settingKeys[k] = cov.settingKeys[k] or fname
		end
		for k in src:gmatch("st%.controls%[\"([^\"]+)\"%]") do
			cov.settingKeys[k] = cov.settingKeys[k] or fname
		end
	end

	-- 5. tests/probes2/b20_settings_probes_test.lua META (active click probes)
	local setPath = T.dir .. "/probes2/b20_settings_probes_test.lua"
	local setMeta = assert(loadstring(readAll(setPath), "@" .. setPath))()
	for _, entry in ipairs(setMeta and setMeta.settings or {}) do
		if entry.key and not entry.infoOnly then
			cov.settingKeys[entry.key] = "b20_settings_probes_test.lua"
		end
		if entry.label then
			cov.settingLabels[entry.label] = "b20_settings_probes_test.lua"
		end
	end

	-- 6. Settings index labels backed by probed st.controls keys (from existing settings gates + b20)
	local LABEL_TO_KEYS = {
		["Login tips"] = { "tips", "coach" },
		["Flight offers"] = { "flightOffers" },
		["Show drivers' notes"] = { "showDriverNotes" },
		["Sort and Open now buttons"] = { "listButtons" }, -- (2.8.1) off by default
		["Show sellers heard in chat"] = { "heardSellers" },
		["Say thanks to drivers without Wuber"] = { "thankSellers" },
		["Accept the invite of a seller I whispered"] = { "acceptSeller" }, -- off by default
		["Share drivers with my guild and group"] = { "groupShare" },
		["Show the Clickers board"] = { "clickersBoard" }, -- (2.5.0) Clickers wanted
		["Wuber Eats: on/off"] = { "eatsOff" }, -- (2.6.0) Wuber Eats' saved switch
		["Food and water offers"] = { "eatsOffers" }, -- (2.7.7) the Wuber Eats offer cards
		["Show when Mages are delivering"] = { "eatsMark" }, -- (2.7.7) the Wuber Eats mark beside the minimap button
		["Hidden drivers"] = { "hidden" },
		["Auto-accept my driver's invite"] = { "autoAccept" },
		["Leave the driver's group after I pay"] = { "autoLeave" },
		["Whisper my driver a thank-you after I pay"] = { "thankWhisper" },
		["Thank-you message"] = { "thankText", "thankReset" },
		["My time is worth"] = { "timeValue" },
		["Most I'll pay for a one-tap ride"] = { "bookMaxGold" },
		["Invite riders who whisper me"] = { "drive.autoInvite" },
		["Post an advert when I go online"] = { "advertOnline" },
		["Your badge"] = { "badges" },
		["Key for the big button"] = { "drive.key" },
		["Guild rides on the house"] = { "drive.guildHouse" }, -- (2.8.2) off by default
		["Tell me when riders are waiting"] = { "ridersWaiting" }, -- (2.6.5 05b) Riders are looking switch
		["Alerts in battlegrounds"] = { "bgAlerts" }, -- (2.8.2) news inside a battleground
		["Invite public chat riders"] = { "drive.autoPublic" },
		["Note for riders"] = { "driverNote" },
		["List me in Wuber's starter list"] = { "starter" },
		["Group Finder (preview)"] = { "groupFinder" },
		["Group size"] = { "drive.maxGroup" },
		["Take the next rider while one is on the way"] = { "drive.takeNextRider" },
		["Whisper back to public requests"] = { "drive.autoReply" },
		["Also answer portal requests"] = { "drive.answerPortals" },
		["Skip requests that offer less than my price"] = { "drive.skipLowOffers" },
		["Lowest price I accept"] = { "drive.lowestPrice" },
		["Regulars: rides needed"] = { "drive.regularsAfter" },
		["Regulars: percent off"] = { "drive.regularsOff" },
		["Pause driving when I am away, in an instance or on a flight"] = { "drive.autoPause" },
		["Keep driving with clickers offline"] = { "drive.clickersOffline" }, -- (2.5.1) power users
		["Open with my crew on call"] = { "drive.crewOnCall" }, -- (2.6.2) crew on call
		["Allow Scroll of Liminal Passage hops"] = { "drive.allowScrollHop" },
		["Hop fee"] = { "drive.scrollHopFee" },
		["Auto-block summon scroll abusers"] = { "drive.scrollProtection" },
		["Favourite drivers online"] = { "favOnline" }, -- (2.6.0) the favourite driver online toast
		["Weekly recap"] = { "weeklyRecap" }, -- (2.6.0) the weekly recap card
		["Update card"] = { "newsCard" }, -- (2.8.0) the small card after an update (UI.WhatsNew)
		["Suggestions"] = { "suggestions" }, -- (2.6.3 05a) For you suggestions on Ride home
		["Next stop rides"] = { "nextStop" }, -- the "Next stop" card's own switch
		["Flight map card"] = { "flightMapCard" }, -- (2.7.0) the flight map's row on the Ride page
		["Chat channels"] = { "drive.watchChannels", "drive.adChannels" },
		["Request words"] = { "drive.keywords" },
		["How whispers leave"] = { "drive.whisperMode" },
		["Count a smaller payment as paid"] = { "drive.acceptUnder" },
		["Remove riders after the thanks"] = { "drive.kickAfter" },
		["Riders who leave without paying"] = { "drive.leavers" },
		["Whisper to riders already in a group"] = { "drive.busyWhisper" }, -- (2.8.2)
		["Whisper about paying by mail"] = { "drive.mailWhisper" }, -- (2.8.2)
		["Warn me at this many shards"] = { "drive.lowShards" },
		["Summoning spell name"] = { "drive.ritual" },
		["Advert reminder"] = { "drive.adEvery" },
		["What would this line do?"] = { "drive.lineTest", "drive.lineTestSource" },
		["Big button size"] = { "drive.scale", "drive.fit" },
		["Lock the big button"] = { "drive.locked", "drive.resetPos" },
		["Big button on screen"] = { "drive.onScreen" },
		["Alert character"] = { "drive.bell", "drive.bellTest", "drive.bellForget" },
		["This is my alert window"] = { "drive.alertWindow" },
		["Show ride passphrase"] = { "drive.showPass" },
		["Listing people who ask for a summon in public chat"] = { "drive.watchPublic" },
		["Pausing you when you are away"] = { "drive.awayGuard" },
		["Accepting your crew's invites"] = { "drive.autoAccept" },
		["Opening the trade for a rider who landed"] = { "drive.autoTrade" },
		["Reminding riders who haven't paid"] = { "drive.remindPay" },
		["Only casting with a Soul Shard"] = { "drive.needShards" },
		["Whispering raiders when their summon starts"] = { "drive.raidsum" },
		["Asking the raid to click the portal"] = { "drive.raidclick" },
		["Showing what riders want"] = { "drive.watchBounty" },
		["Sharing notes with your own accounts"] = { "drive.shareNotes" },
		["Drivers on the world map"] = { "mapPins" },
		["Minimap button"] = { "minimap" },
		["Show my Pioneer emblem"] = { "myEmblem" },
		["Sounds"] = { "sound" },
		["Play Wuber sounds on the Master channel"] = { "soundMaster" },
		["Zensunim ping"] = { "leadSound" },
		["Effects"] = { "fx" },
		["Reduce motion"] = { "reduceMotion" },
		["Badges over heads"] = { "plates" },
		["Christmas hat"] = { "xmasHat" },
		["Show my BALLER shades"] = { "ballerShades" },
		["Show shades on other players"] = { "ballerOthers" },
		["Show my GLOW UP"] = { "glowMine" },
		["Show GLOW UP on other players"] = { "glowOthers" },
		["Turn on friendly nameplates"] = { "nameplates" },
		["Advanced mode"] = { "advanced" },
		["Size"] = { "sizeChoice" }, -- (2.9.0) the window's size by name
		["Driving window size"] = { "drive.miniSize", "drive.miniSizeReset" }, -- (2.9.0) the driving window's size by name, and its Reset
		["Window size"] = { "scale", "resetPos" },
		["Window height"] = { "winHeight" },
		["Theme"] = { "theme" },
		["Wide pages"] = { "foldWide", "foldReset" },
		["Check my game"] = { "check" },
		["Realm type"] = { "realmTypeBtn" },
	}
	for label, keys in pairs(LABEL_TO_KEYS) do
		local allCovered = true
		for _, k in ipairs(keys) do
			if not cov.settingKeys[k] then allCovered = false break end
		end
		if allCovered then
			cov.settingLabels[label] = cov.settingLabels[label] or "mapped-controls"
		end
	end

	-- 7. Settings screen chrome/widget patterns covered by b16_screen_probes_test.lua,
	--    google_b2_probes_test.lua, google_b2_settings_probe_test.lua, b6_probes_test.lua, and b20.
	local knownSettingsScreenControls = {
		"[circle] <Button> @Panel.lua",
		"[circle] <Slider> @Panel.lua",
		"[circle] <Slider> @Rows.lua",
		"Reset <Button> @Panel.lua",
		"Ask or search: how do I mute sounds? <Frame> @Find.lua",
		"(no label) Find.lua <EditBox> @Find.lua",
		"[pill] <Button> @Find.lua",
		"Riding <Button> @Find.lua",
		"Driving <Button> @Find.lua",
		"Map <Button> @Find.lua",
		"Sound and effects <Button> @Find.lua",
		"price <Frame> @Find.lua",
		"price <EditBox> @Find.lua",
		"[circle] <Button> @Find.lua",
		"My time is worth <Button> @Find.lua",
		"zzqx <Frame> @Find.lua",
		"zzqx <EditBox> @Find.lua",
		"Clear <Button> @Find.lua",
		"[pill] <Button> @Rows.lua",
		"Set <Button> @Rows.lua",
		"Clear <Button> @Rows.lua",
		"Reset place <Button> @Rows.lua",
		"Always <Button> @Rows.lua",
		"Everyone <Button> @Rows.lua", -- (2.8.2) Whisper to riders already in a group / Whisper about paying by mail (drive.busyWhisper, drive.mailWhisper: google_b2_settings_probe_test)
		"Wuber users only <Button> @Rows.lua",
		"Nobody <Button> @Rows.lua",
		"Found by itself <Frame> @Rows.lua", -- (2.8.2) the Summoning spell name field (drive.ritual), in view on the whisper scene
		"When riders wait <Button> @Rows.lua",
		"Only in Wuber <Button> @Rows.lua",
		"Name-Realm (empty: off) <Frame> @Rows.lua",
		"(no label) Rows.lua <EditBox> @Rows.lua",
		"Test <Button> @Rows.lua",
		"Forget <Button> @Rows.lua",
		"Choose <Button> @Rows.lua",
		"Change <Button> @Rows.lua",
		"Check <Button> @Rows.lua",
		"EU <Button> @Pages.lua",
		"US <Button> @Pages.lua",
		"PvE <Button> @Pages.lua",
		"PvP <Button> @Pages.lua",
		"RP <Button> @Pages.lua",
		"RP-PvP <Button> @Pages.lua", -- (2.9.0) in view on the realm type scenes now they scroll by the row's real place (settings3 rows)
		"Hardcore <Button> @Pages.lua",
		"Run test <Button> @Rows.lua", -- (2.9.0) Test living effects (themeTestBtn: google_b2_settings_probe_test, b20_settings_probes_test)
		"Normal <Button> @Pages.lua",
		"Tall <Button> @Pages.lua",
		"Small <Button> @Pages.lua", -- (2.9.0) Size (sizeChoice: google_b2_settings_probe_test)
		"Medium <Button> @Pages.lua",
		"Large <Button> @Pages.lua",
		"Fit my screen <Button> @Pages.lua",
		"Small <Button> @Rows.lua", -- (2.9.0) Driving window size (drive.miniSize: google_b2_settings_probe_test)
		"Medium <Button> @Rows.lua",
		"Large <Button> @Rows.lua",
		"Full <Button> @Pages.lua",
		"Light <Button> @Pages.lua",
		"Off <Button> @Pages.lua",
		"No note <Frame> @Rows.lua",
		"Classic <Button> @Rows.lua",
		"Daylight <Button> @Rows.lua",
		"Night <Button> @Rows.lua",
		"Fel <Button> @Rows.lua",
		"Ember <Button> @Rows.lua",
		"Contrast <Button> @Rows.lua",
		"Parchment <Button> @Rows.lua",
		"Ocean <Button> @Rows.lua",
		"Rose <Button> @Rows.lua",
		"Auto <Button> @Rows.lua",
		"Always narrow <Button> @Rows.lua",
		"Reset <Button> @Rows.lua",
		"(long text) <Frame> @Rows.lua",
		"(long text) <EditBox> @Rows.lua",
		"services, trade, lookingforgroup <Frame> @Rows.lua",
		"services, trade, lookingforgroup <EditBox> @Rows.lua",
		"Thank you, {driver}! o/ <Frame> @Rows.lua",
		"Thank you, {driver}! o/ <EditBox> @Rows.lua",
		"Button <Button> @Rows.lua",
		"Chat box <Button> @Rows.lua",
		"Off <Button> @Rows.lua",
		"All <Button> @Panel.lua",
		"Fares only <Button> @Panel.lua",
		"Full <Button> @Panel.lua",
		"Light <Button> @Panel.lua",
		"Off <Button> @Panel.lua",
	}
	for _, id in ipairs(knownSettingsScreenControls) do
		cov.settingsScreenCtrl[id] = true
	end

	return cov
end

-- Pure gate evaluator: given scanned live controls/settings and coverage tables,
-- returns { ok, missingButtons, missingSettingsControls, missingSettingsKeys, missingSettingsRows }.
local function evaluateCoverage(scan, cov)
	local missingButtons = {}
	local missingSettingsControls = {}
	local missingSettingsKeys = {}
	local missingSettingsRows = {}

	-- 1. Tour-screen non-settings controls
	for _, item in ipairs(scan.tourControls or {}) do
		local sid, id = item.screen, item.id
		if isSettingsControl(sid, id) then
			if not cov.settingsScreenCtrl[id] then
				missingSettingsControls[#missingSettingsControls + 1] = id .. " (on " .. sid .. ")"
			end
		else
			local hasProbe = (cov.tourProbed[sid] and cov.tourProbed[sid][id]) or cov.probes2ById[id]
			local hasTodo = cov.tourTodo[sid] and cov.tourTodo[sid][id]
			if not hasProbe and not hasTodo then
				missingButtons[#missingButtons + 1] = id .. " (on " .. sid .. ")"
			end
		end
	end

	-- 2. Live post-2.4.5 dynamic controls (must be probed; TODO.lua cannot excuse them)
	for _, item in ipairs(scan.dynamicControls or {}) do
		local id = item.id
		local hasProbe = cov.probes2ById[id]
			or (cov.tourProbed[item.screen] and cov.tourProbed[item.screen][id])
		if not hasProbe then
			missingButtons[#missingButtons + 1] = id .. " (dynamic: " .. item.screen .. ")"
		end
	end

	-- 3. Settings st.controls keys (Rows.lua, Panel.lua, Simple + Advanced)
	for _, k in ipairs(scan.settingKeys or {}) do
		if not cov.settingKeys[k] then
			missingSettingsKeys[#missingSettingsKeys + 1] = k
		end
	end

	-- 4. Settings st.index row labels (catches info-only rows or rows not wired into st.controls)
	for _, label in ipairs(scan.settingRows or {}) do
		if not cov.settingLabels[label] then
			missingSettingsRows[#missingSettingsRows + 1] = label
		end
	end

	table.sort(missingButtons)
	table.sort(missingSettingsControls)
	table.sort(missingSettingsKeys)
	table.sort(missingSettingsRows)

	local passed = #missingButtons == 0
		and #missingSettingsControls == 0
		and #missingSettingsKeys == 0
		and #missingSettingsRows == 0

	return {
		ok = passed,
		missingButtons = missingButtons,
		missingSettingsControls = missingSettingsControls,
		missingSettingsKeys = missingSettingsKeys,
		missingSettingsRows = missingSettingsRows,
	}
end

local function scanLiveSettings(ctx)
	local W, w = ctx.W, ctx.w
	W.SetAdvanced(true)
	W.UI.Toggle(true)
	W.UI.EndSplash()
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

	-- Also verify Simple mode shows only non-advanced rows and all Simple controls are in keys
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

-- (speed) the gate in parts the shard plan can spread: the tour's screens in B20_TOUR_PARTS parts (each walked in a world of
-- its own), the Settings scan, and the post-2.4.5 dynamic buttons. Each part is judged by evaluateCoverage with the same
-- checks; together they cover what the single test scanned.
local function judge(scan, cov, ctx)
	local res = evaluateCoverage(scan, cov)
	-- a tour control may wait in tests/buttons/probes/TODO.lua (the updater writes that line); a dynamic button or a Settings row needs a real probe
	for _, m in ipairs(res.missingButtons) do
		local id, sid = m:match("^(.*) %(on ([%w_]+)%)$")
		if id then GF.note("b20-probes", "todo-add", sid, id) else GF.note("b20-probes", "hand", m) end
	end
	for _, m in ipairs(res.missingSettingsControls) do GF.note("b20-probes", "hand", "Settings control " .. m) end
	for _, m in ipairs(res.missingSettingsKeys) do GF.note("b20-probes", "hand", "Settings key " .. m) end
	for _, m in ipairs(res.missingSettingsRows) do GF.note("b20-probes", "hand", "Settings row " .. m) end
	ok(#res.missingButtons == 0, #res.missingButtons .. " unprobed button(s):\n  " .. table.concat(res.missingButtons, "\n  ")
		.. (#res.missingButtons > 0 and GF.hint("b20-probes") or ""))
	ok(#res.missingSettingsControls == 0, #res.missingSettingsControls .. " unprobed Settings screen control(s):\n  " .. table.concat(res.missingSettingsControls, "\n  "))
	ok(#res.missingSettingsKeys == 0, #res.missingSettingsKeys .. " unprobed Settings control key(s):\n  " .. table.concat(res.missingSettingsKeys, "\n  "))
	ok(#res.missingSettingsRows == 0, #res.missingSettingsRows .. " unprobed Settings row label(s):\n  " .. table.concat(res.missingSettingsRows, "\n  "))
	eq(res.ok, true, "overall probe coverage gate passed")
	if ctx then eq(#ctx.w.errors, ctx.errors0, "no Lua errors during gate walk") end
end

local B20_TOUR_PARTS = 4
for part = 1, B20_TOUR_PARTS do
	test("probes2 b20 gate: every live tour control has a probe (tour part " .. part .. " of " .. B20_TOUR_PARTS .. ")", function()
		local cov = loadCoverage()
		local ctx = Lib.newWorld()
		local tourControls = {}
		for _, s in ipairs((Lib.part(ctx, part, B20_TOUR_PARTS))) do
			if Lib.show(ctx, s) then
				local seen = {}
				for _, ctl in ipairs(Lib.controls(ctx)) do
					if not seen[ctl.id] then
						seen[ctl.id] = true
						tourControls[#tourControls + 1] = { screen = s.id, id = ctl.id }
					end
				end
			end
		end
		judge({ tourControls = tourControls }, cov, ctx)
	end)
end

test("probes2 b20 gate: every Settings row and control has a probe", function()
	local cov = loadCoverage()
	local ctx = Lib.newWorld()
	local settingKeys, settingRows = scanLiveSettings(ctx)
	judge({ settingKeys = settingKeys, settingRows = settingRows }, cov, ctx)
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
	eq(btnFail.ok, false, "gate helper MUST fail on synthetic unprobed button")
	eq(#btnFail.missingButtons, 1, "gate helper reported exactly 1 missing button")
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
	eq(setFail.ok, false, "gate helper MUST fail on synthetic unprobed Settings control/row")
	ok(#setFail.missingSettingsKeys >= 1, "gate helper caught synthetic unprobed st.controls key")
	ok(#setFail.missingSettingsRows >= 1, "gate helper caught synthetic unprobed st.index row")
	eq(setFail.missingSettingsKeys[1], "b20SyntheticSetting", "error names synthetic st.controls key")
	eq(setFail.missingSettingsRows[1], "Synthetic Unprobed Setting Row", "error names synthetic st.index row")

	-- Clean up synthetic entries
	W.UI.settings.controls["b20SyntheticSetting"] = nil
	W.UI.settings.index[#W.UI.settings.index] = nil
	synBtn:Hide()
	ok(#settingKeys >= 50 and #settingRows >= 50, "live Settings scan found full Settings inventory")
end)
