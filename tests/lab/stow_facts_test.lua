-- lab/WuberLab/StowFacts.lua: each Stowaways check records what it says on a fake client, with a stand-in for Wuber's Stow
-- files and without them; nothing is sent; no OnUpdate is left running after the Auto check's screens.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/WuberLab.toc") then
	test("lab stow facts: WuberLab not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local DAY_SECONDS = 86400

-- a stand-in for W.Stow with the calls the Lab makes (the real one's shapes)
local function fakeStow(c)
	local S = { POOL = { { name = "Tanaris", side = "B" } }, demos = {}, hidden = 0, games = 0 }
	function S.Side() return "H" end
	function S.Now() return c.env.GetServerTime() end
	function S.Day(t) return math.floor(t / DAY_SECONDS) end
	function S.Spots(day, side)
		return { day = day, side = side, slots = { { id = "c1", creature = "s1", rarity = "common", place = "Tanaris",
			from = day * DAY_SECONDS, to = (day + 1) * DAY_SECONDS } } }
	end
	function S.Open(spots) return spots.slots end
	function S.Here() return { here = false, reason = "continent", bars = 1 } end
	function S.NewGame(kind)
		S.games = S.games + 1
		local g = { kind = kind, calls = {} }
		g.press = function(self) self.calls[#self.calls + 1] = "press" end
		g.release = function(self) self.calls[#self.calls + 1] = "release" end
		g.pause = function(self) self.calls[#self.calls + 1] = "pause" end
		return g
	end
	function S.ShowDemo(kind)
		S.demos[#S.demos + 1] = kind
		local f = c.env.CreateFrame("Frame")
		local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		fs:SetText("a long line")
		fs.IsTruncated = function() return true end
		return f
	end
	function S.HideDemo() S.hidden = S.hidden + 1 end
	return S
end

-- withStow: the stand-in is put in as W.Stow; without: W.Stow is taken away (a Wuber that has it or not)
local function setup(withStow)
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000, faction = "Horde",
		addons = { "Wuber", "WuberLab" }, allowMissing = not T.HAVE_UI })
	settle(w)
	local S = withStow and fakeStow(c) or nil
	c.W.Stow = S
	w:advance(1) -- the Lab's half-second look finds it
	return w, c, c.ns.WuberLab, S
end

local function saved(c, check)
	local mine = (c.env.WuberLabDB.stow or {})["Anita Lift"] or {}
	return mine[check] or {}
end

local function screen(L, id)
	for _, s in ipairs(L.AUTO_SCREENS) do if s.id == id then return s end end
	error("no screen " .. id)
end

local function walk(w, L, id)
	local s = screen(L, id)
	eq(s.run(), true, id .. " runs")
	for _ = 1, 40 do
		if s.ready() then break end
		w:advance(0.25)
	end
	return s.verify()
end

local IDS = { "a_stow_stage_lift", "a_stow_stage_address", "a_stow_clock", "a_stow_faction" }

local function watchSends(w, c)
	local sent = { addon = #w.addonLog, chat = 0 }
	c.env.SendChatMessage = function() sent.chat = sent.chat + 1 end
	return function()
		eq(#w.addonLog, sent.addon, "no addon message")
		eq(sent.chat, 0, "no chat")
	end
end

-- OnUpdate scripts that come from the Lab's Stowaways checks or the stand-in's stage.
-- Match only the file/parent below the checkout folder so a checkout path containing "stow" never matches Init.lua.
local function isStowSource(src)
	local p = tostring(src or ""):gsub("^@", ""):gsub("\\", "/")
	local rel = p:match("([^/]+/[^/]+)$") or p
	return rel:find("[Ss]tow") ~= nil
end

local function updates(c)
	local n = 0
	for _, f in ipairs(c.updaters) do
		local fn = f:GetScript("OnUpdate")
		if fn and isStowSource(debug.getinfo(fn, "S").source) then n = n + 1 end
	end
	return n
end

test("lab stow facts: source matcher ignores checkout folder names containing stow", function()
	eq(isStowSource("@/tmp/wt-stow/lab/WuberLab/Init.lua"), false, "Init.lua in stow folder is not Stow")
	eq(isStowSource("@/tmp/wt-stow/Wuber/Core/Base.lua"), false, "Base.lua in stow folder is not Stow")
	eq(isStowSource("@/tmp/wt-stow/lab/WuberLab/StowFacts.lua"), true, "StowFacts.lua matches")
	eq(isStowSource("@/tmp/wt-stow/Wuber/Stow/Core.lua"), true, "Wuber/Stow/Core.lua matches")
	eq(isStowSource("@/tmp/wt-stow/tests/lab/stow_facts_test.lua"), true, "stow_facts_test.lua matches")
end)

test("lab stow facts: with the Stow files each check records what it says, and nothing is sent", function()
	local w, c, L, S = setup(true)
	local nothingSent = watchSends(w, c)
	local results = {}
	for _, id in ipairs(IDS) do results[id] = walk(w, L, id) end
	eq(table.concat(S.demos, " "), "lift address", "each game shown once")
	eq(S.hidden, 2, "each demo closed by the next screen")
	local stage = saved(c, "stage")
	eq(#stage, 2) eq(stage[1].game, "lift") eq(stage[1].before, 60) eq(stage[1].during, 60) eq(stage[1].cut, 1) eq(stage[1].cutText, "a long line")
	eq(results.a_stow_stage_lift[1].status, "look", "a cut text is said")
	local clock = saved(c, "clock")[1]
	eq(clock.day, math.floor(clock.server / DAY_SECONDS)) ok(clock.pc, "the PC clock")
	local faction = saved(c, "faction")[1]
	eq(faction.faction, "Horde") eq(faction.side, "H") eq(#faction.slots, 1)
	ok(faction.slots[1]:find("^c1|s1|common|%d+|%d+|Tanaris|B$"), faction.slots[1])

	c:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(2)
	local here = saved(c, "here")
	local n = #here
	ok(n >= 1, "a zone change is recorded")
	eq(here[n].spots[1], "Tanaris|continent|-")
	c:fire("ZONE_CHANGED")
	w:advance(2)
	eq(#saved(c, "here"), n, "the same place again is not a new record")

	local frame = c.env.WuberFrame or c.env.CreateFrame("Frame", "WuberFrame")
	c.env.WuberFrame = frame
	frame.IsVisible, frame.IsMouseOver = function() return true end, function() return true end
	frame.GetRect = function() return 10, 20, 300, 400 end
	c.env.GetCursorPosition = function() return 100, 200 end
	w:advance(2)
	local cursor = saved(c, "cursor")
	eq(#cursor, 1, "a resting mouse is one record")
	eq(cursor[1].x, 100) eq(cursor[1].y, 200) eq(cursor[1].left, 10) eq(cursor[1].height, 400) ok(cursor[1].ui and cursor[1].scale, "both scales")

	local g = S.NewGame("lift")
	g:press() w:advance(1) g:release()
	g:press() w:advance(0.5) g:pause()
	eq(table.concat(g.calls, " "), "press release press pause", "the game's own calls still run")
	local hold = saved(c, "hold")
	eq(#hold, 2) ok(math.abs(hold[1].held - 1) < 0.2, "held " .. hold[1].held) ok(hold[1].down and hold[1].up, "down and up")
	eq(hold[2].lost, "paused")
	local a = S.NewGame("address")
	a:press() a:release()
	eq(#saved(c, "hold"), 2, "only Give it a lift")

	for _ = 1, 25 do walk(w, L, "a_stow_clock") end
	eq(#saved(c, "clock"), 20, "the last twenty")
	w:advance(2)
	eq(updates(c), 0, "no OnUpdate left running")
	nothingSent()
	clean(w)
end)

test("lab stow facts: a demo left open closes once the Auto check is not running", function()
	local w, _, L, S = setup(true)
	eq(screen(L, "a_stow_stage_lift").run(), true)
	w:advance(3)
	eq(S.hidden, 1)
	clean(w)
end)

test("lab stow facts: without the Stow files the stage is skipped, no cursor or hold is watched, nothing is sent", function()
	local w, c, L = setup(false)
	local nothingSent = watchSends(w, c)
	local stage = screen(L, "a_stow_stage_lift")
	eq(stage.run(), true)
	local verdict, why = stage.verify()
	eq(verdict, "skip", why)
	walk(w, L, "a_stow_clock")
	walk(w, L, "a_stow_faction")
	eq(#saved(c, "clock"), 1)
	local faction = saved(c, "faction")[1]
	eq(faction.faction, "Horde") eq(faction.slots, nil)
	c:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(2)
	local here = saved(c, "here")
	ok(#here >= 1, "DestHere is still recorded") eq(here[#here].spots, nil)
	local frame = c.env.WuberFrame or c.env.CreateFrame("Frame", "WuberFrame")
	c.env.WuberFrame = frame
	frame.IsVisible, frame.IsMouseOver = function() return true end, function() return true end
	w:advance(3)
	eq(#saved(c, "cursor"), 0) eq(#saved(c, "hold"), 0) eq(#saved(c, "stage"), 0)
	eq(updates(c), 0, "no OnUpdate left running")
	nothingSent()
	clean(w)
end)
