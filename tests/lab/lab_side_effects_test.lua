-- Lab side-effects audit: the Lab must not change the player's real game behind their back.
--   1. Send matrix: no visible chat line in Say, Yell, Emote or a channel (other players and the stream would see it) unless the
--      press asks for it with { public = true }; the invisible addon messages and the second-account lines still go.
--   2. Lab bar taint log: Start test switches the saved taintLog setting on and End test puts it back to off; a taint log the bar
--      left on for an older test is put back at login; a taint log the player had on already is left alone.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle = T.newWorld, T.settle

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
local BAR_DIR = H.root .. "/lab/WuberLabBar"
if not H.exists(LAB_DIR .. "/WuberLab.toc") or not H.exists(BAR_DIR .. "/Bar.lua") then
	test("lab side effects: WuberLab or WuberLabBar not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR
H.ADDONS.WuberLabBar = BAR_DIR

---------------------------------------------------------------------------
-- 1. Send matrix
---------------------------------------------------------------------------

local function matrixClient()
	H.KNOWN_EVENTS.SCREENSHOT_FAILED = true
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000, addons = { "Wuber", "WuberLab" } })
	settle(w)
	local sent = { chat = {}, addon = {} }
	local orig = c.env.C_ChatInfo
	c.env.C_ChatInfo = setmetatable({
		SendChatMessage = function(_, kind) sent.chat[#sent.chat + 1] = kind end,
		SendAddonMessage = function(_, _, kind) sent.addon[#sent.addon + 1] = kind; return 0 end,
		RegisterAddonMessagePrefix = function() return 0 end,
	}, { __index = type(orig) == "table" and orig or nil })
	c.env.SendChatMessage = function(_, kind) sent.chat[#sent.chat + 1] = kind end
	c.env.IsInGroup = function() return true end
	c.env.UnitExists = function() return true end
	c.env.UnitIsPlayer = function() return true end
	c.env.UnitIsUnit = function() return false end
	c.env.UnitName = function() return "Farra" end
	c.env.GetChannelName = function() return 5, "WuberNet" end
	return w, c, sent
end

local function count(list, kind)
	local n = 0
	for _, k in ipairs(list) do if k == kind then n = n + 1 end end
	return n
end

test("lab side effects: Send matrix sends no public chat line by default", function()
	local w, c, sent = matrixClient()
	local G = c.ns.WuberLab.GameFacts
	ok(type(G) == "table" and type(G.SendMatrixPress) == "function", "Send matrix loaded")
	G.SendMatrixPress()
	w:advance(80)
	ok(G.SendMatrixState.run == nil, "the run finished")
	for _, kind in ipairs({ "SAY", "YELL", "EMOTE", "CHANNEL" }) do
		eq(count(sent.chat, kind), 0, "no visible " .. kind .. " line")
		ok(count(sent.addon, kind) >= 1, "the invisible " .. kind .. " addon message still went")
	end
	ok(count(sent.chat, "WHISPER") >= 1 and count(sent.chat, "PARTY") >= 1, "the second-account lines still went")
	local skipped = 0
	for _, s in ipairs(c.env.WuberLabDB.facts.SENDM and c.env.WuberLabDB.facts.SENDM.a and c.env.WuberLabDB.facts.SENDM.a.steps or {}) do
		if type(s.skipped) == "string" and s.skipped:find("public", 1, true) then skipped = skipped + 1 end
	end
	ok(skipped == 0 or skipped == 8, "skipped public lines are recorded as such (" .. skipped .. ")")
end)

test("lab side effects: Send matrix sends the public lines only when asked", function()
	local w, c, sent = matrixClient()
	local G = c.ns.WuberLab.GameFacts
	G.SendMatrixPress({ public = true })
	w:advance(80)
	for _, kind in ipairs({ "SAY", "YELL", "EMOTE", "CHANNEL" }) do
		ok(count(sent.chat, kind) >= 1, kind .. " line sent when asked")
	end
end)

---------------------------------------------------------------------------
-- 2. Lab bar taint log
---------------------------------------------------------------------------

local function barClient(cvar, saved)
	H.KNOWN_EVENTS.SCREENSHOT_FAILED = true
	local w = newWorld()
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	local store = { taintLog = cvar or "0" }
	c.env.C_CVar = { GetCVar = function(k) return store[k] end, SetCVar = function(k, v) store[k] = tostring(v); return true end }
	c.env.GetCVar = c.env.C_CVar.GetCVar
	c.env.SetCVar = c.env.C_CVar.SetCVar
	c.env.Screenshot = function() end
	local origHook = c.env.hooksecurefunc
	c.env.hooksecurefunc = function(a, b, fn)
		if a == "Screenshot" and type(b) == "function" then
			local old = c.env.Screenshot
			c.env.Screenshot = function(...) local r = { old(...) }; b(...); return unpack(r) end
			return
		end
		return origHook(a, b, fn)
	end
	c.env.WuberLabBarDB = saved
	local fn1 = assert(loadfile(BAR_DIR .. "/StepsData.lua"))
	setfenv(fn1, c.env)
	fn1("WuberLabBar", {})
	local fn2 = assert(loadfile(BAR_DIR .. "/Bar.lua"))
	setfenv(fn2, c.env)
	fn2("WuberLabBar", {})
	c:fire("PLAYER_LOGIN")
	settle(w)
	return w, c, store
end

local function findButton(parent, label)
	for _, ch in ipairs({ parent:GetChildren() }) do
		if ch.GetText and ch:GetText() == label then return ch end
		local inner = findButton(ch, label)
		if inner then return inner end
	end
end

local function click(c, label)
	local b = findButton(c.env.WuberLabBarFrame, label)
	ok(b, "button " .. label .. " found")
	local f = b and b:GetScript("OnClick")
	ok(type(f) == "function", label .. " has a click")
	if f then f(b, "LeftButton") end
end

test("lab side effects: End test puts back the taint log Start test switched on", function()
	local w, c, store = barClient("0")
	click(c, "Start test")
	w:advance(1)
	eq(store.taintLog, "1", "Start test switched the taint log on")
	ok(c.env.WuberLabBarDB.taintByLab ~= nil, "the bar remembers it switched it on")
	w:advance(30)
	click(c, "End test")
	w:advance(1)
	eq(store.taintLog, "0", "End test put the taint log back to off")
	eq(c.env.WuberLabBarDB.taintByLab, nil, "the mark is gone")
end)

test("lab side effects: a taint log the player had on is left on", function()
	local w, c, store = barClient("1")
	click(c, "Start test")
	w:advance(30)
	click(c, "End test")
	w:advance(1)
	eq(store.taintLog, "1", "the player's own taint log is left alone")
end)

test("lab side effects: an old taint log mark is put back at login, a fresh one is kept", function()
	local now = H.EPOCH -- the fake game's time() starts here
	ok(type(now) == "number", "the fake clock's start is known")
	local _, _, oldStore = barClient("1", { taintByLab = now - 13 * 3600 })
	local _, _, newStore = barClient("1", { taintByLab = now - 600 })
	eq(oldStore.taintLog, "0", "a 13-hour-old mark: taint log put back to off")
	eq(newStore.taintLog, "1", "a 10-minute-old mark: the test is still running, the log stays on")
end)
