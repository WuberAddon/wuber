-- Fake-game unit tests for lab/WuberLab/Auto291.lua (2.9.1 WUBER HOUR, Glass, GLOW UP, What's new).
-- Verifies every row passes hands-off, takes a screenshot per row (including on repeat runs),
-- sends zero public chat or addon messages, restores all player state (glow, opt-in flags,
-- theme, Glass, selling stub, GetGameTime, GetServerTime), enforces English advert text on
-- non-English locales, and handles parallel standalone pop-up hooks nil-safely.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/Auto291.lua") then
	test("lab auto291: Auto291.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local CORE_IDS = {
	"a291_wh_popup",
	"a291_wh_console_card",
	"a291_wh_join_today",
	"a291_wh_active",
	"a291_wh_advert",
	"a291_wh_beacon_cfg",
	"a291_wh_rider_list",
	"a291_wh_rider_confirm",
	"a291_wh_rider_baller",
	"a291_wh_ended",
	"a291_glow_1",
	"a291_glow_3",
	"a291_glow_supernova",
	"a291_whatsnew",
}

local LIVING_SKINS = {
	"arcane_plasma", "fel_fire", "liquid_gold", "molten",
	"frost", "shadow", "midnight_neon", "daylight_deluxe", "colorblind_safe",
}

local function setup(opts)
	opts = opts or {}
	local w = newWorld({})
	local c = w:addClient("Anita Lift", {
		spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000, faction = "Horde",
		locale = opts.locale,
		addons = { "Wuber", "WuberLab" }, allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080,
	})
	settle(w)
	local shots = 0
	c.env.Screenshot = function()
		shots = shots + 1
		c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end)
	end
	c.W.UI.Toggle(true)
	w:advance(2)
	return w, c, c.ns.WuberLab, function() return shots end
end

local function watchSends(w, c)
	local nAddon = #w.addonLog
	local nChat = #(w.chatPosts or {})
	local directChat = 0
	c.env.SendChatMessage = function() directChat = directChat + 1 end
	return function(label)
		local extra = {}
		for i = nAddon + 1, #w.addonLog do
			local e = w.addonLog[i]
			extra[#extra + 1] = tostring(e.chatType) .. ":" .. tostring(e.text)
		end
		eq(#w.addonLog, nAddon, (label or "") .. " no addon messages sent: " .. table.concat(extra, " | "))
		eq(#(w.chatPosts or {}), nChat, (label or "") .. " no chatPosts sent")
		eq(directChat, 0, (label or "") .. " SendChatMessage never called")
	end
end

local function finish(w, L, limit)
	for _ = 1, limit or 6000 do
		if not L.AutoRunning() then return end
		w:advance(1)
	end
	ok(false, "the Auto check did not finish within limit")
end

local function look291(c)
	return (c.env.WuberLabDB.look291 or {})["Anita Lift"] or {}
end

test("lab auto291: every 2.9.1 row is registered before pay_part with auto=true and alwaysShot=true", function()
	local w, _, L = setup()
	local at, byId = {}, {}
	for i, s in ipairs(L.AUTO_SCREENS) do
		at[s.id] = i
		byId[s.id] = s
	end
	for _, id in ipairs(CORE_IDS) do
		ok(at[id] ~= nil, "screen registered: " .. id)
		eq(byId[id].auto, true, id .. " auto=true")
		eq(byId[id].alwaysShot, true, id .. " alwaysShot=true")
		if at.pay_part then ok(at[id] < at.pay_part, id .. " before pay_part") end
	end
	for _, skin in ipairs(LIVING_SKINS) do
		for _, pct in ipairs({ 0, 20, 40 }) do
			local id = "a291_glass_" .. skin .. "_" .. pct
			ok(at[id] ~= nil, "glass screen registered: " .. id)
			eq(byId[id].alwaysShot, true, id .. " alwaysShot=true")
			if at.pay_part then ok(at[id] < at.pay_part, id .. " before pay_part") end
		end
	end
	local skins = L.Auto291LivingSkins and L.Auto291LivingSkins() or {}
	eq(#skins, #LIVING_SKINS, "Auto291LivingSkins exposes all living skins")
	clean(w)
end)

test("lab auto291: full 2.9.1 pass runs hands-off, passes all rows, logs advert, takes a screenshot per row, sends nothing, restores all state", function()
	local w, c, L, shotCount = setup()
	local W = c.W
	local ch = W.Char()

	-- Seed distinctive pre-run player state to verify exact restoration afterwards
	local origGT = c.env.GetGameTime
	local origST = c.env.GetServerTime
	W.db.theme = "classic"
	W.db.glass = 15
	W.db.reduceMotion = false
	local origTheme = W.db.theme
	local origGlass = W.db.glass
	local origReduce = W.db.reduceMotion
	local origFx = W.db.fx
	local origXmas = W.db.xmasHat
	local origAdvertAt = W.db.advertAt
	local origAdvertNow = W.net and W.net.advertNow
	local origPrice = ch.price
	local origDest = ch.dest
	local origAuto = ch.wuberHourAuto
	local origJoin = ch.wuberHourJoinDay
	local origSkip = ch.wuberHourSkipDay
	local origAdvDay = ch.wuberHourAdvertDay
	local origGlow = { bars = 4, road = 12, seen = 123456, top = 2, novas = 0 }
	ch.glow = { bars = 4, road = 12, seen = 123456, top = 2, novas = 0 }
	local origSellingFn = W.Drive.Selling
	local nothingSent = watchSends(w, c)

	ok(L.AutoStart({ words = { "a291" } }), "AutoStart(a291) started")
	finish(w, L)

	local r = look291(c)
	local failed = {}
	for name, e in pairs(r) do
		if e.status == "fail" then failed[#failed + 1] = name .. ": " .. e.value end
		ok(type(e.value) == "string" and e.value ~= "", "non-empty value for " .. name)
		eq(e.blocked, 0, "zero blocked actions for " .. name)
	end
	table.sort(failed)
	eq(table.concat(failed, "\n"), "", "zero failing 2.9.1 checks")

	-- Verify every core verdict passed (including real merged Part C standalone pop-up)
	local mustPass = {
		"wh_popup", "wh_console_card", "wh_never_both", "wh_join_today",
		"wh_active_status", "wh_active_advert_flash", "wh_active_toast",
		"wh_advert_text", "wh_advert_gap", "wh_beacon", "wh_cfg",
		"wh_rider_list", "wh_rider_confirm", "wh_rider_baller",
		"wh_ended_1800", "glow_1", "glow_3", "glow_supernova", "whatsnew_291",
	}
	for _, k in ipairs(mustPass) do
		eq(r[k] and r[k].status, "pass", k .. " => " .. tostring(r[k] and r[k].value))
	end
	for _, skin in ipairs(LIVING_SKINS) do
		for _, pct in ipairs({ 0, 20, 40 }) do
			local k = "glass_" .. skin .. "_" .. pct
			eq(r[k] and r[k].status, "pass", k .. " => " .. tostring(r[k] and r[k].value))
		end
	end

	-- Verify every row took a screenshot (41 rows total: 14 core + 27 glass)
	local expectedScreens = #CORE_IDS + #LIVING_SKINS * 3
	eq(#L.lastAuto.screens, expectedScreens, "all 41 rows walked")
	eq(shotCount(), expectedScreens, "one screenshot per row taken (" .. shotCount() .. ")")

	-- Verify the Lab log contains the exact English WUBER HOUR advert line
	local loggedAdvert = false
	local wantLine = "[Wuber] It's gone 4:20pm, it's WUBER HOUR! Summons to Undercity 67s"
	local charLog = (c.env.WuberLabDB.chars or {})["Anita Lift"]
	for _, line in ipairs(type(charLog) == "table" and charLog.lines or {}) do
		if type(line) == "string" and line:find(wantLine, 1, true) then loggedAdvert = true break end
	end
	ok(loggedAdvert, "Lab log recorded the WUBER HOUR advert line")

	-- Verify exact state restoration
	eq(c.env.GetGameTime, origGT, "GetGameTime restored")
	eq(c.env.GetServerTime, origST, "GetServerTime restored")
	eq(W.db.theme, origTheme, "theme restored")
	eq(W.db.glass, origGlass, "Glass restored")
	eq(W.db.reduceMotion, origReduce, "reduceMotion restored")
	eq(W.db.fx, origFx, "fx restored")
	eq(W.db.xmasHat, origXmas, "xmasHat restored")
	eq(W.db.advertAt, origAdvertAt, "advertAt restored")
	eq(W.net and W.net.advertNow, origAdvertNow, "advertNow restored")
	eq(ch.price, origPrice, "price restored")
	eq(ch.dest, origDest, "dest restored")
	eq(ch.wuberHourAuto, origAuto, "wuberHourAuto restored")
	eq(ch.wuberHourJoinDay, origJoin, "wuberHourJoinDay restored")
	eq(ch.wuberHourSkipDay, origSkip, "wuberHourSkipDay restored")
	eq(ch.wuberHourAdvertDay, origAdvDay, "wuberHourAdvertDay restored")
	eq(type(ch.glow), "table", "glow table restored")
	eq(ch.glow.bars, origGlow.bars, "glow.bars restored")
	eq(ch.glow.road, origGlow.road, "glow.road restored")
	eq(ch.glow.seen, origGlow.seen, "glow.seen restored")
	eq(ch.glow.top, origGlow.top, "glow.top restored")
	eq(ch.glow.nova, nil, "glow.nova cleared back to nil")
	eq(W.Drive.Selling, origSellingFn, "DR.Selling restored")
	eq(W.Plates.GlowSelf(), nil, "own glow hidden again when not selling")
	for k in pairs(W.Drive.customers or {}) do
		ok(not tostring(k):find("^labglow "), "no leftover labglow customer: " .. tostring(k))
	end
	local glowMod = W.Mod and W.Mod("Drive.Glow")
	for k in pairs(type(glowMod) == "table" and glowMod.rides or {}) do
		ok(not tostring(k):find("^labglow "), "no leftover labglow ride: " .. tostring(k))
	end

	-- Repeat run still takes screenshots (alwaysShot) and still passes (nudgeSalt repeatability),
	-- and running a single glow row alone cleanly restores GlowSelf to nil.
	eq(W.Drive.IsOpen(), false, "DR.IsOpen restored to false after run")
	local canRepeat, whyRepeat = L.TourCan()
	ok(canRepeat, "TourCan is true after run: " .. tostring(whyRepeat))
	local beforeRepeat = shotCount()
	local okRep, errRep = L.AutoStart({ words = { "a291_wh_active", "a291_glow_supernova", "a291_whatsnew" }, exact = true })
	ok(okRep, "repeat run started: " .. tostring(errRep))
	finish(w, L)
	eq(shotCount() - beforeRepeat, 3, "repeat run still takes a screenshot per row")
	eq(look291(c).wh_active_toast and look291(c).wh_active_toast.status, "pass", "repeat run still fires toast nudge")
	eq(W.Plates.GlowSelf(), nil, "single glow row restores GlowSelf to nil")

	-- Verify AutoCheck hooks.wantShot honors shot=true as well as alwaysShot=true even when already in autoSeen.
	local wnScreen
	for _, s in ipairs(L.AUTO_SCREENS) do
		if s.id == "a291_whatsnew" then wnScreen = s break end
	end
	ok(wnScreen ~= nil, "a291_whatsnew screen found")
	wnScreen.alwaysShot = nil
	wnScreen.shot = true
	local beforeShotFlag = shotCount()
	ok(L.AutoStart({ words = { "a291_whatsnew" }, exact = true }), "shot=true run started")
	finish(w, L)
	eq(shotCount() - beforeShotFlag, 1, "shot=true also forces screenshot when already in autoSeen")
	wnScreen.alwaysShot = true
	wnScreen.shot = nil

	nothingSent()
	eq(#w.errors, 0, "zero Lua errors: " .. table.concat(w.errors, "; "))
	clean(w)
end)

test("lab auto291: non-English locale (deDE) still composes exact English WUBER HOUR advert line", function()
	local w, c, L = setup({ locale = "deDE" })
	local nothingSent = watchSends(w, c)
	ok(L.AutoStart({ words = { "a291_wh_advert" }, exact = true }), "deDE advert check started")
	finish(w, L)
	local r = look291(c)
	eq(r.wh_advert_text and r.wh_advert_text.status, "pass", "deDE advert text exact English: " .. tostring(r.wh_advert_text and r.wh_advert_text.value))
	eq(r.wh_advert_gap and r.wh_advert_gap.status, "pass", "deDE advert gap: " .. tostring(r.wh_advert_gap and r.wh_advert_gap.value))
	nothingSent()
	eq(#w.errors, 0, "zero Lua errors on deDE")
	clean(w)
end)

test("lab auto291: nil-safe standalone WUBER HOUR pop-up hook validates Join today / Not today / Every day and never-both", function()
	local w, c, L = setup()
	local W = c.W
	-- Stub a standalone pop-up matching parallel Part C's contract
	local f = c.env.CreateFrame("Frame", "WuberHourPopup", c.env.UIParent)
	f:SetSize(280, 140)
	f:SetPoint("CENTER")
	local title = f:CreateFontString(nil, "OVERLAY")
	title:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
	title:SetText("WUBER HOUR at 4:20")
	local function mkBtn(lbl)
		local b = c.env.CreateFrame("Button", nil, f)
		b:SetSize(80, 24)
		b.label = b:CreateFontString(nil, "OVERLAY")
		b.label:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
		b.label:SetText(lbl)
		return b
	end
	f.joinBtn = mkBtn("Join today")
	f.skipBtn = mkBtn("Not today")
	f.autoBtn = mkBtn("Every day")
	f:Hide()
	W.Driver.WuberHourPopCard = function() return f end
	W.Driver.WuberHourPopShown = function() return f:IsShown() == true end
	W.Driver.ShowWuberHourPop = function() f:Show() return true end
	W.Driver.HideWuberHourPop = function() f:Hide() end

	ok(L.AutoStart({ words = { "a291_wh_popup", "a291_wh_console_card" }, exact = true }), "popup check started")
	finish(w, L)
	local r = look291(c)
	eq(r.wh_popup and r.wh_popup.status, "pass", "standalone W.Driver popup passes: " .. tostring(r.wh_popup and r.wh_popup.value))
	eq(r.wh_never_both and r.wh_never_both.status, "pass", "never both passes: " .. tostring(r.wh_never_both and r.wh_never_both.value))
	eq(f:IsShown(), false, "popup hidden after restore")
	-- Also verify W.UI.WuberHourPop subtable fallback when W.Driver methods are absent.
	local origPopFns = {
		WuberHourPopCard = W.Driver.WuberHourPopCard,
		WuberHourPopShown = W.Driver.WuberHourPopShown,
		ShowWuberHourPop = W.Driver.ShowWuberHourPop,
		HideWuberHourPop = W.Driver.HideWuberHourPop,
		CheckWuberHourPop = W.Driver.CheckWuberHourPop,
	}
	W.Driver.WuberHourPopCard, W.Driver.WuberHourPopShown, W.Driver.ShowWuberHourPop, W.Driver.HideWuberHourPop, W.Driver.CheckWuberHourPop = nil, nil, nil, nil, nil
	W.UI.WuberHourPop = {
		Card = function() return f end,
		Show = function() f:Show() return true end,
		Hide = function() f:Hide() end,
	}
	ok(L.AutoStart({ words = { "a291_wh_popup" }, exact = true }), "fallback popup check started")
	finish(w, L)
	r = look291(c)
	eq(r.wh_popup and r.wh_popup.status, "pass", "fallback W.UI popup passes: " .. tostring(r.wh_popup and r.wh_popup.value))
	eq(f:IsShown(), false, "fallback popup hidden after restore")
	for k, fn in pairs(origPopFns) do W.Driver[k] = fn end
	eq(#w.errors, 0, "zero Lua errors with standalone popup")
	clean(w)
end)

test("lab auto291: tools/release.sh and tools/make_release_zip.py exclude lab/ from the player zip", function()
	local function readAll(rel)
		local fh = assert(io.open(H.root .. "/" .. rel, "r"))
		local data = fh:read("*a")
		fh:close()
		return data
	end
	local relSh = readAll("tools/release.sh")
	local zipPy = readAll("tools/make_release_zip.py")
	ok(relSh:find("tools/make_release_zip.py", 1, true) ~= nil, "release.sh builds zip via tools/make_release_zip.py")
	ok(zipPy:find('git("archive", "--format=zip", "--mtime=@" + ctime, tree, "Wuber")', 1, true) ~= nil,
		"make_release_zip.py stamped archive exports only Wuber/")
	ok(zipPy:find('git("archive", "--format=zip", ref, "Wuber")', 1, true) ~= nil,
		"make_release_zip.py plain archive exports only Wuber/")
	ok(zipPy:find("lab", 1, true) ~= nil and zipPy:find('not n.startswith("Wuber/")', 1, true) ~= nil,
		"make_release_zip.py rejects any file outside Wuber/ or under lab/")
end)

