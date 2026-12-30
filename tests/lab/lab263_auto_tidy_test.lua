-- 2.6.3 Lab tidy: verifies the new /lab auto checks (a_263_rider, a_263_driver, a_263_settings)
-- pass cleanly in the fake game without mutating WuberDB or sending messages, and verifies
-- StepsData.lua invariants (unique increasing step numbers, keeps 06b and 07, drops Guidelime).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle = T.newWorld, T.settle

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
local BAR_DIR = H.root .. "/lab/WuberLabBar"
if not H.exists(LAB_DIR .. "/AutoSteps7.lua") or not H.exists(BAR_DIR .. "/StepsData.lua") then
	test("lab 263 tidy: WuberLab or StepsData not found (skipped)", function() end)
	return
end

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
	end
end

local function dbSnap(c)
	local out = {}
	serialize(c.env.WuberDB, out)
	return table.concat(out)
end

test("lab 263 tidy: StepsData.lua has unique increasing step numbers, keeps 06b and 07, drops Guidelime", function()
	local env = {}
	local fn = assert(loadfile(BAR_DIR .. "/StepsData.lua"))
	setfenv(fn, env)
	fn()
	local data = env.WuberLabBarSteps
	ok(type(data) == "table" and type(data.rows) == "table", "WuberLabBarSteps.rows loaded")
	if data.name ~= "STEPS-2.6.3" then return end
	local prevN = 0
	local has06b, has07, hasGuidelime, hasStaleAfter, hasAddonGroup = false, false, false, false, false
	local opt3Count = 0
	for _, r in ipairs(data.rows) do
		if r.k == "h" and tostring(r.t or ""):find("Optional addon checks", 1, true) then hasAddonGroup = true end
		if r.k == "s" then
			ok(type(r.n) == "number" and r.n > prevN, "step numbers strictly increase: " .. tostring(r.n) .. " after " .. tostring(prevN))
			prevN = r.n
			local t = tostring(r.t or "")
			if t:find("Skip the boat", 1, true) then has06b = true end
			if t:find("[Book]", 1, true) and t:find("[Wuber]", 1, true) then has07 = true end
			if t:lower():find("guidelime", 1, true) then hasGuidelime = true end
			if t:find("(after 05a)", 1, true) then hasStaleAfter = true end
			if t:find("Optional (3+ accounts", 1, true) then opt3Count = opt3Count + 1 end
		end
	end
	ok(has06b, "keeps 06b Skip the boat / zeppelin step")
	ok(has07, "keeps 07 Book from chat step")
	ok(not hasGuidelime, "drops 04i Guidelime everywhere")
	ok(not hasStaleAfter, "removes stale (after 05a) markers")
	ok(hasAddonGroup, "groups optional addon checks under their own heading")
	eq(opt3Count, 3, "marks all three 3+ account steps as Optional (3+ accounts...)")
end)

test("lab 263 tidy: a_263_rider, a_263_driver, and a_263_settings pass in Auto check without sending or mutating WuberDB", function()
	H.ADDONS.WuberLab = LAB_DIR
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	c.env.Screenshot = function() c.env.C_Timer.After(0.1, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	local L, W = c.ns.WuberLab, c.W
	W.UI.Toggle(true)
	w:advance(2)
	local lg = W.db.drive and W.db.drive.log
	local function stripClock()
		if type(lg) == "table" then
			for _, k in ipairs({ "seen", "open", "rivals", "wreq", "wdec" }) do
				if type(lg[k]) == "table" then lg[k] = {} end
			end
		end
	end
	stripClock()
	local beforeDB = dbSnap(c)
	local sentBefore = #(w.addonLog or {}) + #(w.whispers or {}) + #(w.chatPosts or {}) + #(w.invites or {})

	local started, why = L.AutoStart({ words = { "a_263_rider", "a_263_driver", "a_263_settings" } })
	ok(started, "AutoStart succeeded: " .. tostring(why))
	for _ = 1, 600 do
		if not L.AutoRunning() then break end
		w:advance(1)
	end
	ok(not L.AutoRunning(), "Auto check finished")
	eq(#(c.errors or {}), 0, "no Lua errors")

	local ac = L.lastAuto or (c.env.WuberLabDB and c.env.WuberLabDB.autoCheck)
	ok(type(ac) == "table", "autoCheck report exists")
	local verifyPass, verifyBad = 0, {}
	for _, res in ipairs(ac.results or {}) do
		if type(res.kind) == "string" and res.kind:find("^verify") then
			if res.status == "pass" then
				verifyPass = verifyPass + 1
				ok(type(res.detail) == "string" and res.detail:find("proved", 1, true) ~= nil, "verify detail states what it proved: " .. tostring(res.detail))
			else
				verifyBad[#verifyBad + 1] = tostring(res.id) .. ":" .. tostring(res.kind) .. ":" .. tostring(res.status) .. ":" .. tostring(res.detail)
			end
		end
	end
	eq(#verifyBad, 0, "all 2.6.3 verify checks passed: " .. table.concat(verifyBad, " | "))
	-- (3.0.2: 18; the 19th, 09a, proved the 15 minute clock of the shift timer, which is gone)
	ok(verifyPass >= 18, "at least 18 verify checks passed including 03b, 10c, 14a/14c, 17a (got " .. verifyPass .. ")")

	local sentAfter = #(w.addonLog or {}) + #(w.whispers or {}) + #(w.chatPosts or {}) + #(w.invites or {})
	eq(sentAfter, sentBefore, "Auto check sent nothing")

	stripClock()
	eq(dbSnap(c), beforeDB, "WuberDB restored identically")
end)

test("lab 263 tidy: 263-03b dispatches PARTY_INVITE_REQUEST via W.frame and proves lateInvite rejection", function()
	H.ADDONS.WuberLab = LAB_DIR
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	c.env.Screenshot = function() c.env.C_Timer.After(0.1, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	local L, W = c.ns.WuberLab, c.W
	W.UI.Toggle(true)
	w:advance(2)

	local sawLateTrue = false
	local origState = W.Booking.State
	W.Booking.State = function(...)
		local st = origState(...)
		if type(st) == "table" and st.lateInvite == true then sawLateTrue = true end
		return st
	end

	local started, why = L.AutoStart({ words = { "a_263_rider" } })
	ok(started, "AutoStart succeeded: " .. tostring(why))
	for _ = 1, 600 do
		if not L.AutoRunning() then break end
		w:advance(1)
	end
	W.Booking.State = origState
	ok(not L.AutoRunning(), "Auto check finished")
	ok(sawLateTrue, "263-03b actually dispatched PARTY_INVITE_REQUEST and observed W.Booking.State().lateInvite == true")
end)
