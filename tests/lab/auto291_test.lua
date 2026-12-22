-- tests/lab/auto291_test.lua: the Lab's 2.9.1 rows (lab/WuberLab/Auto291.lua: WUBER HOUR, Glass, GLOW UP, What's new)
-- run as the Lab bar's Auto test runs them (the Auto check over the a291 rows), in the fake game, on one Warlock:
--   * the check ends by itself, no row breaks, every row is shot (including on repeat runs)
--   * zero sends (no addon message, whisper, chat post, invite, or SendChatMessage)
--   * exact WuberDB restoration (including pre-seeded glow, theme, Glass, opt-in flags, and no leftover sample riders)
--   * GetGameTime / GetServerTime are never replaced; W.RealmClock is restored to Wuber's own
--   * non-English locale (deDE) still builds the exact English WUBER HOUR advert line
--   * both Part C pop-up contracts (W.Driver.*WuberHourPop* and UI.WhatsNew.Hour*) pass cleanly
--   * tools/release.sh and tools/make_release_zip.py exclude lab/ from the player zip
-- Skipped with one passing note when the Lab isn't there.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/Auto291.lua") then
	test("lab auto291: Wuber Lab's Auto291.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local ME = "Anita Lift"

local function serialize(v, out)
	local ty = type(v)
	if ty == "string" then
		out[#out + 1] = string.format("%q", v)
	elseif ty == "number" or ty == "boolean" or ty == "nil" then
		out[#out + 1] = tostring(v)
	elseif ty == "table" then
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b)
			if type(a) == type(b) and (type(a) == "number" or type(a) == "string") then return a < b end
			return type(a) < type(b)
		end)
		out[#out + 1] = "{"
		for _, k in ipairs(keys) do
			out[#out + 1] = "["
			serialize(k, out)
			out[#out + 1] = "]="
			serialize(v[k], out)
			out[#out + 1] = ","
		end
		out[#out + 1] = "}"
	else
		out[#out + 1] = "<" .. ty .. ">"
	end
end
local function dbText(c)
	local out = {}
	serialize(c.env.WuberDB, out)
	return table.concat(out)
end

local SENT_LOGS = { "addonLog", "whispers", "chatPosts", "invites" }
local function marks(w)
	local m = {}
	for _, k in ipairs(SENT_LOGS) do m[k] = #(w[k] or {}) end
	return m
end
-- (Wuber's own guild/group ping, Q or K on GUILD/PARTY/RAID, in the tick the check ended in: not the check's)
local function sentDuring(w, m, endAt)
	local out = {}
	for _, k in ipairs(SENT_LOGS) do
		local log = w[k] or {}
		for i = (m[k] or 0) + 1, #log do
			local e = log[i]
			local ping = k == "addonLog" and endAt and (e.at or 0) >= endAt and (e.chatType == "GUILD" or e.chatType == "PARTY" or e.chatType == "RAID")
			if e.from == ME and not ping then out[#out + 1] = k .. ": " .. tostring(e.chatType or "") .. " " .. tostring(e.text or e.target or "") end
		end
	end
	return out
end

local function makeClient(opts)
	opts = opts or {}
	local w = newWorld()
	local c = w:addClient(ME, {
		spot = opts.spot or "Undercity", class = "WARLOCK", money = 100000,
		locale = opts.locale,
		addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080,
	})
	settle(w)
	c.env.IsInGuild = function() return true end
	local shots = 0
	c.env.Screenshot = function()
		shots = shots + 1
		c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end)
	end
	local directChat = 0
	c.env.SendChatMessage = function() directChat = directChat + 1 end
	local L, W = c.ns.WuberLab, c.W
	if type(L.Auto291Glass) == "function" then L.Auto291Glass() end
	W.UI.Toggle(true)
	w:advance(2)
	return w, c, L, W, function() return shots end, function() return directChat end
end

local function runAuto(w, L, opts, limit)
	local started, why = L.AutoStart(opts)
	ok(started, "the Auto check started: " .. tostring(why))
	if not started then return nil end
	local endAt
	for _ = 1, limit or 4000 do
		if not L.AutoRunning() then break end
		endAt = w.time
		w:advance(1)
	end
	ok(not L.AutoRunning(), "the Auto check reached its end")
	return endAt
end

test("lab auto291: the Auto test over the a291 rows ends by itself, shoots each row, sends nothing and puts everything back", function()
	local w, c, L, W, shotCount, directChat = makeClient()
	ok(type(L.AUTO291_IDS) == "table" and #L.AUTO291_IDS >= 16, "Auto291.lua registered its rows")

	-- Verify every a291 row sits before pay_part with auto=true and alwaysShot=true
	local at, byId = {}, {}
	for i, s in ipairs(L.AUTO_SCREENS) do
		at[s.id] = i
		byId[s.id] = s
	end
	for _, id in ipairs(L.AUTO291_IDS) do
		ok(at[id] ~= nil, "screen registered: " .. id)
		eq(byId[id].auto, true, id .. " auto=true")
		eq(byId[id].alwaysShot, true, id .. " alwaysShot=true")
		if at.pay_part then ok(at[id] < at.pay_part, id .. " before pay_part") end
	end

	-- Seed distinctive pre-run state to prove exact restoration
	W.db.theme = "classic"
	W.db.glass = 15
	W.db.reduceMotion = false
	local ch = W.Char()
	ch.glow = { bars = 4, road = 12, seen = 123456, top = 2, novas = 0 }

	local gameTime, serverTime, realmClock = c.env.GetGameTime, c.env.GetServerTime, W.RealmClock
	local origSelling = W.Drive.Selling
	local before = dbText(c)
	local m = marks(w)

	local endAt = runAuto(w, L, { words = { "a291" } })
	local last = L.lastAuto
	ok(type(last) == "table", "the Auto check saved its result")
	if type(last) ~= "table" then clean(w) return end
	eq(last.reason, nil, "the Auto check ended by itself (not stopped)")

	local shot, skipped, problems, lines = {}, {}, {}, {}
	for _, s in ipairs(last.shots or {}) do shot[s.id] = true end
	for _, r in ipairs(last.results or {}) do
		local d = tostring(r.detail or "")
		if r.kind == "screen" and r.status == "skip" then skipped[r.id] = d end
		if d:find("^error") or d:find("the check itself broke", 1, true) then problems[#problems + 1] = r.id .. " " .. r.kind .. ": " .. d:sub(1, 200) end
		if r.id and r.id:find("^a291") and r.kind:find("^verify") then lines[#lines + 1] = r.status .. " " .. r.kind:sub(8) .. ": " .. d:sub(1, 160) end
	end
	for _, s in ipairs(L.AutoScreens()) do
		if s.id:find("^a291") and not shot[s.id] then
			local d = skipped[s.id]
			if not d and type(s.need) == "function" then
				local okN, r = pcall(s.need, W)
				if okN and type(r) == "string" then d = r end
			end
			if not (d and d:find("this Wuber has no", 1, true)) then
				problems[#problems + 1] = s.id .. ": no shot" .. (d and (" (skipped: " .. d:sub(1, 160) .. ")") or "")
			end
		end
	end
	if os.getenv("WUBER_AUTO291_LINES") then for _, l in ipairs(lines) do print("auto291 " .. l) end end
	eq(#problems, 0, #problems .. " problems: " .. list(problems, " | "))

	-- Zero chat / addon / whisper / invite sends
	local sent = sentDuring(w, m, endAt)
	eq(#sent, 0, "sent during the 2.9.1 rows: " .. list(sent, " | "))
	eq(directChat(), 0, "SendChatMessage never called")

	-- Exact state restoration
	eq(dbText(c), before, "WuberDB exact match after the 2.9.1 rows")
	ok(c.env.GetGameTime == gameTime, "GetGameTime is the game's own (never replaced)")
	ok(c.env.GetServerTime == serverTime, "GetServerTime is the game's own (never replaced)")
	ok(W.RealmClock == realmClock, "Wuber's realm clock is its own again")
	ok(W.Drive.Selling == origSelling, "Drive.Selling is Wuber's own again")
	eq(W.Plates.GlowSelf(), nil, "own glow hidden again when not selling")
	for k in pairs(W.Drive.customers or {}) do
		ok(not tostring(k):find("^sample rider "), "no leftover sample rider customer: " .. tostring(k))
	end
	local glowMod = W.Mod and W.Mod("Drive.Glow")
	for k in pairs(type(glowMod) == "table" and glowMod.rides or {}) do
		ok(not tostring(k):find("^sample rider "), "no leftover sample rider glow record: " .. tostring(k))
	end

	-- Every core check passes with zero looks
	local looked = {}
	for _, r in ipairs(last.results or {}) do
		if r.kind:find("^verify") and r.status ~= "pass" and r.status ~= "info" then
			looked[r.kind:sub(8)] = tostring(r.detail)
		end
	end
	for _, name in ipairs({
		"hour popup shows", "hour popup labels", "hour popup buttons", "hour popup never both",
		"hour card shows", "hour card labels", "hour card never both",
		"hour join pressed", "hour join saved", "hour join opted in", "hour join card gone", "hour join no popup",
		"hour open active", "hour open refresh", "hour open status", "hour open price",
		"hour open advert flash", "hour open advert still", "hour open toast",
		"hour advert line", "hour advert english", "hour advert gap", "hour advert second press",
		"hour beacon once", "hour cfg once", "hour beacon fields", "hour cfg fields",
		"hour list top", "hour list chip", "hour list buttons",
		"hour confirm banner", "hour confirm buttons",
		"hour baller prices", "hour baller flash", "hour baller still",
		"hour after off", "hour after status", "hour after price", "hour after flash", "hour after card", "hour after popup", "hour after beacon",
		"glass living", "glass backdrop", "glass behind cards", "glass labels",
		"glow 1", "glow 3", "glow supernova",
		"whatsnew buttons", "whatsnew words", "put back",
	}) do
		ok(looked[name] == nil, name .. ": " .. tostring(looked[name]))
	end
	for _, id in ipairs({
		"a291_hour_popup", "a291_hour_console", "a291_hour_join", "a291_hour_open", "a291_hour_advert",
		"a291_hour_beacon", "a291_hour_ride_list", "a291_hour_confirm", "a291_hour_baller", "a291_hour_after",
		"a291_glow_1", "a291_glow_3", "a291_glow_supernova", "a291_whatsnew_card", "a291_whatsnew_list",
		"a291_zz_put_back",
	}) do
		ok(shot[id], id .. " ran and was shot")
	end

	-- Lab log recorded the exact English WUBER HOUR advert line
	local loggedAdvert = false
	local wantLine = "[Wuber] It's gone 4:20pm, it's WUBER HOUR! Summons to Undercity 67s"
	local charLog = (c.env.WuberLabDB.chars or {})[ME]
	for _, line in ipairs(type(charLog) == "table" and charLog.lines or {}) do
		if type(line) == "string" and line:find(wantLine, 1, true) then loggedAdvert = true break end
	end
	ok(loggedAdvert, "Lab log recorded the exact English WUBER HOUR advert line")

	-- Repeat run still takes screenshots (alwaysShot), still fires the 4:20 toast (nudgeSalt),
	-- and single-row GLOW UP still restores GlowSelf to nil
	local beforeRepeat = shotCount()
	local m2 = marks(w)
	local endAt2 = runAuto(w, L, { words = { "a291_hour_open", "a291_glow_supernova", "a291_whatsnew_list" }, exact = true })
	eq(shotCount() - beforeRepeat, 3, "repeat run still takes a screenshot per row")
	local repBad = {}
	for _, r in ipairs((L.lastAuto and L.lastAuto.results) or {}) do
		if r.kind:find("^verify ") and r.status ~= "pass" and r.status ~= "info" then
			repBad[#repBad + 1] = r.kind .. "=" .. tostring(r.status) .. " (" .. tostring(r.detail) .. ")"
		end
	end
	eq(#repBad, 0, "repeat run zero verify looks (including repeatable 4:20 toast): " .. list(repBad, " | "))
	ok(((L.lastAuto and L.lastAuto.counts and L.lastAuto.counts.pass) or 0) >= 10, "repeat run passed its verify checks")
	eq(W.Plates.GlowSelf(), nil, "single glow row restores GlowSelf to nil")
	eq(#sentDuring(w, m2, endAt2), 0, "repeat run sent nothing")
	eq(directChat(), 0, "repeat run never called SendChatMessage")
	eq(#w.errors, 0, "zero Lua errors: " .. table.concat(w.errors, "; "))
	clean(w)
end)

test("lab auto291: non-English locale (deDE) still composes exact English WUBER HOUR advert line", function()
	local w, c, L, _, shotCount, directChat = makeClient({ locale = "deDE", spot = "Orgrimmar" })
	local m = marks(w)
	local endAt = runAuto(w, L, { words = { "a291_hour_advert" }, exact = true })
	eq(shotCount(), 1, "deDE advert row shot")
	local bad = {}
	for _, r in ipairs((L.lastAuto and L.lastAuto.results) or {}) do
		if r.kind:find("^verify ") and r.status ~= "pass" and r.status ~= "info" then
			bad[#bad + 1] = r.kind .. "=" .. tostring(r.status) .. " (" .. tostring(r.detail) .. ")"
		end
	end
	eq(#bad, 0, "deDE advert check zero looks: " .. list(bad, " | "))
	ok(((L.lastAuto and L.lastAuto.counts and L.lastAuto.counts.pass) or 0) >= 4, "deDE advert check passed all 4 verify assertions")
	local logged = false
	local wantLine = "[Wuber] It's gone 4:20pm, it's WUBER HOUR! Summons to Orgrimmar 67s"
	local charLog = (c.env.WuberLabDB.chars or {})[ME]
	for _, line in ipairs(type(charLog) == "table" and charLog.lines or {}) do
		if type(line) == "string" and line:find(wantLine, 1, true) then logged = true break end
	end
	ok(logged, "deDE logged exact English advert line")
	eq(#sentDuring(w, m, endAt), 0, "deDE advert check sent nothing")
	eq(directChat(), 0, "deDE SendChatMessage never called")
	eq(#w.errors, 0, "zero Lua errors on deDE")
	clean(w)
end)

test("lab auto291: dual Part C pop-up adapter supports UI.WhatsNew.Hour* contract too", function()
	local w, c, L, W, shotCount = makeClient()
	local WN = W.Mod and W.Mod("UI.WhatsNew")
	ok(type(WN) == "table", "UI.WhatsNew loaded")
	local f = c.env.CreateFrame("Frame", "WuberHourCardTest", c.env.UIParent)
	f:SetSize(280, 140)
	f:SetPoint("CENTER")
	local function mkFS(parent, txt)
		local fs = parent:CreateFontString(nil, "OVERLAY")
		fs:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
		fs:SetText(txt)
		return fs
	end
	local function mkBtn(txt)
		local b = c.env.CreateFrame("Button", nil, f)
		b:SetSize(80, 24)
		b:SetScript("OnClick", function() end)
		b.label = mkFS(b, txt)
		return b
	end
	f.title = mkFS(f, "WUBER HOUR at 4:20")
	f.line = mkFS(f, "67s summons for an hour.")
	f.join = mkBtn("Join today")
	f.skip = mkBtn("Not today")
	f.every = mkBtn("Every day")
	f:Hide()

	local blockedByConsole = function()
		local card = W.Driver and W.Driver.ui and W.Driver.ui.console and W.Driver.ui.console.wuberHourCard
		return card and card:IsVisible() == true
	end
	local tickCalls = 0
	WN.HourCard = function() return f end
	WN.HourShown = function() return f:IsShown() == true end
	WN.HourWanted = function() return not blockedByConsole(), blockedByConsole() and "console" or nil end
	WN.HourBlock = function() return blockedByConsole() and "console" or nil end
	WN.HourShow = function() f:Show() return true end
	WN.HourHide = function() f:Hide() end
	WN.HourTick = function() tickCalls = tickCalls + 1 if not blockedByConsole() then f:Show() return true end return false end
	local origShowCard = W.Driver.ShowWuberHourCard
	W.Driver.ShowWuberHourCard = function()
		if WN.HourShown() then return false end
		return origShowCard()
	end

	runAuto(w, L, { words = { "a291_hour_popup", "a291_hour_console" }, exact = true })
	eq(shotCount(), 2, "UI.WhatsNew popup and console rows both shot")
	ok(tickCalls >= 2, "UI.WhatsNew.HourTick invoked on both popup and console rows (" .. tickCalls .. ")")
	local bad = {}
	for _, r in ipairs((L.lastAuto and L.lastAuto.results) or {}) do
		if r.kind:find("^verify ") and r.status ~= "pass" and r.status ~= "info" then
			bad[#bad + 1] = r.kind .. "=" .. tostring(r.status) .. " (" .. tostring(r.detail) .. ")"
		end
	end
	eq(#bad, 0, "UI.WhatsNew.Hour* popup + console zero looks: " .. list(bad, " | "))
	eq(f:IsShown(), false, "UI.WhatsNew popup hidden after row")
	eq(#w.errors, 0, "zero Lua errors with UI.WhatsNew.Hour* contract")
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
	-- (what is exported is said once: Wuber/, less the tests a feature keeps in its own folder)
	ok(zipPy:find('\nSHIPPED = ("Wuber", ":(exclude,glob)Wuber/Features/*/tests/**")', 1, true) ~= nil, "make_release_zip.py exports only Wuber/")
	ok(zipPy:find('git("archive", "--format=zip", "--mtime=@" + ctime, tree, *SHIPPED)', 1, true) ~= nil,
		"make_release_zip.py stamped archive exports only Wuber/")
	ok(zipPy:find('git("archive", "--format=zip", ref, *SHIPPED)', 1, true) ~= nil,
		"make_release_zip.py plain archive exports only Wuber/")
	ok(zipPy:find("lab", 1, true) ~= nil and zipPy:find('not n.startswith("Wuber/")', 1, true) ~= nil,
		"make_release_zip.py rejects any file outside Wuber/ or under lab/")
end)
