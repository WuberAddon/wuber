-- Wuber Lab AutoHand.lua: Auto check rows for steps the tester did by hand in game (Window height Tall, the Pin a bounty
-- pill, a ride coupon on Customers, General /1 and Trade /2). Each row is shown two ways in the fake game: on the current Wuber
-- it passes and leaves nothing sent and WuberDB as it was; on a Wuber copy with the fix undone (the client's opts.rewrite
-- changes the source it loads) or a game that breaks the step, it says look. Skipped with one passing note without the Lab.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/AutoHand.lua") then
	test("lab auto hand: AutoHand.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local SCREENS = { "a_hand_tall", "a_hand_bounty", "a_hand_coupon", "a_hand_slots", "a_hand_free" }
local STEPS = { "HAND-TALL", "HAND-BOUNTY", "HAND-COUPON", "HAND-SLOTS", "HAND-FREE-SLOTS" }

local function serialize(v, out)
	local ty = type(v)
	if ty == "string" then out[#out + 1] = string.format("%q", v)
	elseif ty == "number" or ty == "boolean" or ty == "nil" then out[#out + 1] = tostring(v)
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
local function sentBy(w, name)
	local n = 0
	for _, e in ipairs(w.addonLog or {}) do if e.from == name then n = n + 1 end end
	for _, e in ipairs(w.whispers or {}) do if e.from == name then n = n + 1 end end
	for _, e in ipairs(w.chatPosts or {}) do if e.from == name then n = n + 1 end end
	for _, e in ipairs(w.invites or {}) do if e.from == name then n = n + 1 end end
	return n
end

-- a Wuber with one fix undone: the exact text must be in the file (a changed file fails the test loudly, not silently)
local function undo(file, find, repl)
	local hit = false
	local function rewrite(addon, f, text)
		if addon ~= "Wuber" or not f:gsub("\\", "/"):find(file, 1, true) then return text end
		text = text:gsub("\r\n", "\n")
		local s, e = text:find(find, 1, true)
		if not s then error("the broken copy's text is not in " .. file .. ": " .. find) end
		hit = true
		return text:sub(1, s - 1) .. repl .. text:sub(e + 1)
	end
	return rewrite, function() return hit end
end

-- an Auto check over the named screens: the saved result, the client, the world and what was there before
local function autoRun(words, rewrite, prepare)
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080, rewrite = rewrite })
	settle(w)
	local L, W = c.ns.WuberLab, c.W
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	if prepare then prepare(c, W) end
	W.UI.Toggle(true)
	w:advance(2)
	local before, sent = dbText(c), sentBy(w, "Anita Lift")
	local started, why = L.AutoStart({ words = words })
	ok(started, "the Auto check started: " .. tostring(why))
	for _ = 1, 3000 do
		if not L.AutoRunning() then break end
		w:advance(1)
	end
	ok(not L.AutoRunning(), "the Auto check reached its end")
	return L.lastAuto or {}, c, w, { before = before, sent = sent }
end

local function rows(last, step)
	local out = {}
	for _, r in ipairs(last.results or {}) do
		if r.steps and ("," .. r.steps .. ","):find("," .. step .. ",", 1, true) then out[#out + 1] = r.status .. " " .. r.kind .. ": " .. tostring(r.detail) end
	end
	return table.concat(out, " | ")
end
local function problems(last)
	local out = {}
	for _, r in ipairs(last.results or {}) do
		local d = tostring(r.detail or "")
		if d:find("^error") or d:find("the check itself broke", 1, true) then out[#out + 1] = r.id .. " " .. r.kind .. ": " .. d:sub(1, 200) end
	end
	return table.concat(out, " | ")
end

test("lab auto hand: on the current Wuber every hand-step row passes, nothing is sent and WuberDB is put back", function()
	local last, c, w, was = autoRun(SCREENS)
	eq(last.reason, nil, "the Auto check ended by itself")
	eq(problems(last), "", "no check broke")
	for _, step in ipairs(STEPS) do
		eq((last.steps or {})[step], "pass", step .. " passes: " .. rows(last, step))
	end
	eq(sentBy(w, "Anita Lift") - was.sent, 0, "messages, whispers, chat lines or invites sent")
	eq(dbText(c), was.before, "WuberDB after the Auto check")
	eq(#w.errors, 0, "Lua errors: " .. table.concat(w.errors, "; "))
	clean(w)
end)

-- the fix undone: the row says look, and says why
local BREAKS = {
	{ "a_hand_tall", "HAND-TALL", "UI/Window.lua", 'if mode ~= "tall" then return KitMod.WIN_H, false end', "do return KitMod.WIN_H, false end",
		"list view" },
	{ "a_hand_bounty", "HAND-BOUNTY", "UI/Rider/Confirm.lua",
		'self.icon:ClearAllPoints(); self.icon:SetPoint("RIGHT", self.label, "CENTER", -((room > 0 and math.min(words, room) or words) / 2 + 8), 0)',
		'self.icon:ClearAllPoints(); self.icon:SetPoint("LEFT", self, "LEFT", 18, 0)', "away from the words" },
	{ "a_hand_coupon", "HAND-COUPON", "Drive/Book.lua", 'or mail or coupon == "available") then return end', "or mail) then return end",
		"did not show on Customers" },
}
for i, b in ipairs(BREAKS) do
	local screenId, step, file, find, repl, words = b[1], b[2], b[3], b[4], b[5], b[6]
	test(("lab auto hand: %s says look on a Wuber with the fix undone (%s, %d)"):format(step, file, i), function()
		local rewrite, hit = undo(file, find, repl)
		local last, c, w = autoRun({ screenId }, rewrite)
		ok(hit(), "the broken copy was made (" .. file .. " was loaded)")
		eq(problems(last), "", "no check broke")
		eq((last.steps or {})[step], "look", step .. " looks on the broken copy: " .. rows(last, step))
		ok(rows(last, step):find(words, 1, true) ~= nil, step .. " says what is wrong (wanted '" .. words .. "'): " .. rows(last, step))
		clean(w)
	end)
end

test("lab auto hand: HAND-SLOTS says look when Wuber's channel took /1", function()
	local last, c, w = autoRun({ "a_hand_slots" }, nil, function(cl, W)
		cl.env.GetChannelList = function() return 1, W.CHANNEL, false, 2, "General", false, 3, "Trade", false end
	end)
	eq((last.steps or {})["HAND-SLOTS"], "look", "a game with Wuber's channel at /1: " .. rows(last, "HAND-SLOTS"))
	ok(rows(last, "HAND-SLOTS"):find("Wuber's channel took /1", 1, true) ~= nil, "says why: " .. rows(last, "HAND-SLOTS"))
	clean(w)
end)

test("lab auto hand: HAND-SLOTS is skipped, not passed, on a client that is not English", function()
	local last, c, w = autoRun({ "a_hand_slots" }, nil, function(cl) cl.env.GetLocale = function() return "deDE" end end)
	eq((last.steps or {})["HAND-SLOTS"], "skip", "a German client: " .. rows(last, "HAND-SLOTS"))
	clean(w)
end)

test("lab auto hand: HAND-FREE-SLOTS reads the free chat channel slots", function()
	local last, c, w = autoRun({ "a_hand_free" }, nil, function(cl)
		cl.env.GetChannelList = function() return 1, "General", false, 2, "Trade", false, 3, "Mine", false end
	end)
	eq((last.steps or {})["HAND-FREE-SLOTS"], "pass", "the count was read: " .. rows(last, "HAND-FREE-SLOTS"))
	ok(rows(last, "HAND-FREE-SLOTS"):find("17 chat channel slots free", 1, true) ~= nil, "says the number: " .. rows(last, "HAND-FREE-SLOTS"))
	clean(w)
end)
