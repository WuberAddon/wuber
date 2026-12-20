-- tests/lab/auto291_test.lua: the Lab's 2.9.1 rows (lab/WuberLab/Auto291.lua: WUBER HOUR, Glass, GLOW UP, What's new) run as
-- the Lab bar's Auto test runs them (the Auto check over the a291 rows), in the fake game, on one Warlock: the check ends by
-- itself, no row breaks, every row is shot or skipped for a reason it declares, nothing is sent (no addon message, whisper,
-- chat line or invite), WuberDB is put back exactly and the clock (GetGameTime) is the game's own again. The WUBER HOUR
-- rows that need no other build's fix say pass here. Skipped with one passing note when the Lab isn't there.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/Auto291.lua") then
	test("lab auto 2.9.1: Wuber Lab's Auto291.lua not found (skipped)", function() end)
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

test("lab auto 2.9.1: the Auto test over the a291 rows ends by itself, shoots each row, sends nothing and puts everything back", function()
	local w = newWorld()
	local c = w:addClient(ME, { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	c.env.IsInGuild = function() return true end
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	local L, W = c.ns.WuberLab, c.W
	ok(type(L.AUTO291_IDS) == "table" and #L.AUTO291_IDS >= 14, "Auto291.lua registered its rows")
	if type(L.Auto291Glass) == "function" then L.Auto291Glass() end
	W.UI.Toggle(true)
	w:advance(2)
	local gameTime, realmClock = c.env.GetGameTime, W.RealmClock
	local before = dbText(c)
	local m = marks(w)
	local started, why = L.AutoStart({ words = { "a291" } })
	ok(started, "the Auto check started: " .. tostring(why))
	if not started then return end
	local endAt
	for _ = 1, 4000 do
		if not L.AutoRunning() then break end
		endAt = w.time
		w:advance(1)
	end
	ok(not L.AutoRunning(), "the Auto check reached its end")
	local last = L.lastAuto
	ok(type(last) == "table", "the Auto check saved its result")
	if type(last) ~= "table" then return end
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
				if okN and type(r) == "string" then d = r end -- (left out of the run by its need)
			end
			if not (d and d:find("this Wuber has no", 1, true)) then problems[#problems + 1] = s.id .. ": no shot" .. (d and (" (skipped: " .. d:sub(1, 160) .. ")") or "") end
		end
	end
	-- (the lines of this run, for a reader of the test log)
	if os.getenv("WUBER_AUTO291_LINES") then for _, l in ipairs(lines) do print("auto291 " .. l) end end
	eq(#problems, 0, #problems .. " problems: " .. list(problems, " | "))
	local sent = sentDuring(w, m, endAt)
	eq(#sent, 0, "sent during the 2.9.1 rows: " .. list(sent, " | "))
	eq(dbText(c), before, "WuberDB after the 2.9.1 rows")
	ok(c.env.GetGameTime == gameTime, "GetGameTime is the game's own (never replaced)")
	ok(W.RealmClock == realmClock, "Wuber's realm clock is its own again")
	-- the checks this build has every part of raise no look in the fake game (the report keeps only looks and skips)
	local looked = {}
	for _, r in ipairs(last.results or {}) do
		if r.kind:find("^verify") and r.status ~= "pass" and r.status ~= "info" then looked[r.kind:sub(8)] = tostring(r.detail) end
	end
	for _, name in ipairs({ "hour card shows", "hour card labels", "hour join saved", "hour join card gone", "hour open active", "hour open status",
		"hour open price", "hour open advert flash", "hour open advert still", "hour open toast", "hour advert line", "hour advert english",
		"hour advert second press", "hour beacon once", "hour cfg once", "hour beacon fields", "hour cfg fields", "hour list top", "hour list chip",
		"hour confirm banner", "hour baller prices", "hour baller flash", "hour after off", "hour after status", "hour after price",
		"hour after flash", "hour after beacon", "glow 1", "glow 3", "glow supernova", "whatsnew buttons", "whatsnew words", "put back" }) do
		ok(looked[name] == nil, name .. ": " .. tostring(looked[name]))
	end
	for _, id in ipairs({ "a291_hour_console", "a291_hour_join", "a291_hour_open", "a291_hour_advert", "a291_hour_beacon", "a291_hour_ride_list",
		"a291_hour_confirm", "a291_hour_baller", "a291_hour_after", "a291_glow_1", "a291_glow_3", "a291_glow_supernova", "a291_whatsnew_card",
		"a291_whatsnew_list", "a291_zz_put_back" }) do
		ok(shot[id], id .. " ran and was shot")
	end
	clean(w)
end)
