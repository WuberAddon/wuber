-- Wuber Lab Bar, "Auto test" (lab/WuberLabBar/NetFull.lua): two clients press it once each and the whole run goes
-- through by itself, with the rider's two reloads done when the run says TYPE /reload NOW (there is no button to press).
-- Every check passes on this build.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq

local BAR_DIR = H.root .. "/lab/WuberLabBar"
if not H.exists(BAR_DIR .. "/NetFull.lua") then
	test("lab auto test: not found (skipped)", function() end)
	return
end

H.ADDONS.WuberLabBar = BAR_DIR
local ADDONS = { "Wuber", "WuberLabBar" }

-- the Auto round is Wuber Lab's own (tested there): here it starts, runs a minute and finds nothing
local function stubLab(c)
	local untilTime = 0
	c.env.WuberLab = { AutoRunning = function() return c.world.time < untilTime end }
	c.env.SlashCmdList.WUBERLAB = function(cmd)
		if cmd == "round" then
			untilTime = c.world.time + 600 -- (long enough for the AFK nudge to come round)
			c.env.WuberLab.lastTour = { shots = 80 }
			c.env.WuberLabDB = { autoCheck = { counts = { pass = 3, look = 0 } }, chanTests = true }
		end
	end
	-- the fake game takes 10 channels, not 20, and says nothing about it: the game's own line is said here
	c:fire("CHAT_MSG_SYSTEM", "You can only be in 10 channels at a time.")
end
-- (17 Dec 2026) the Lab's channel guard (lab/WuberLab/ChanGuard.lua), loaded as the Lab loads it, with the live game's
-- switch on (/lab chantests on): without it every channel call of the bar is refused
local function guard(c)
	local chunk = assert(loadfile(H.root .. "/lab/WuberLab/ChanGuard.lua"))
	setfenv(chunk, c.env)
	chunk("WuberLab", { W = function() return rawget(c.env, "Wuber") end })
	c.env.WuberLabDB = c.env.WuberLabDB or {}
	c.env.WuberLabDB.chanTests = true
end
local function press(c)
	for _, ch in ipairs({ c.env.WuberLabBarFrame:GetChildren() }) do
		if ch.GetText and ch:GetText() == "Auto test" then return c:clickOn(ch) end
	end
	ok(false, "no Auto test button on the bar")
end

test("lab auto test: one press on each account runs every check to PASS", function()
	-- as in the maintainer's game: the founders' realm type (the driver's name is one a brand-new rider whispers), and
	-- Alliance: Horde's WuberNet is dead on this realm, where the no-names rider is only noted. The channel walk and
	-- slot rules on (the fake switches them off for older tests)
	local w = T.newWorld({ realm = H.FOUNDER_REALM })
	w.channelCycle, w.channelSlots = true, true
	local a = w:addClient("Anita Lift", { spot = "Stormwind", faction = "Alliance", class = "WARLOCK", addons = ADDONS, allowMissing = true })
	local b = w:addClient("Second Rider", { spot = "Stormwind", faction = "Alliance", class = "PRIEST", addons = ADDONS, allowMissing = true })
	T.settle(w)
	-- the real game's crew rule (the fake keeps it off for older tests), on a test install: the run waives it for A
	-- (only once this build has the waiver: it comes in on its own pull request)
	local svc = assert(io.open(H.root .. "/Wuber/Drive/Service.lua", "rb"))
	local hasWaiver = svc:read("*a"):find("LabCrewWaiver", 1, true) ~= nil
	svc:close()
	if hasWaiver then a.crewRule, a.testBuild, b.testBuild = true, true, true end
	stubLab(a)
	stubLab(b)
	guard(a)
	guard(b)
	b.env.WuberDB.favs = b.env.WuberDB.favs or {}
	b.env.WuberDB.favs["old friend"] = true
	local nudges, asked = {}, {}
	local function listen(c, who)
		local print0 = c.env.print
		c.env.print = function(msg, ...)
			if tostring(msg):find("tap a key on this window now", 1, true) then nudges[who] = (nudges[who] or 0) + 1 end
			if tostring(msg):find("TYPE /reload NOW: ", 1, true) then asked[who] = (asked[who] or 0) + 1 end
			return print0(msg, ...)
		end
	end
	listen(a, "A")
	listen(b, "B")
	local began = w.time
	press(b)
	press(a)
	local reloads = 0
	for _ = 1, 4000 do
		w:advance(1)
		local button = b.env.WuberLabAutoReload
		ok(not (button and button:IsShown()), "no big reload button shows")
		if asked.B and not b.env.WuberLabBarDB.auto.done then
			reloads, asked.B = reloads + 1, nil
			b = w:reload(b)
			b.testBuild = a.testBuild
			stubLab(b)
			guard(b)
			listen(b, "B")
		end
		local sa = a.env.WuberLabBarDB.auto
		if sa.done and b.env.WuberLabBarDB.auto.done then break end
	end
	io.write(("auto test: %d s, the Auto round stubbed at 600 s\n"):format(w.time - began))
	ok((nudges.A or 0) >= 1, "A is nudged to tap a key")
	ok((nudges.B or 0) >= 1, "B is nudged to tap a key")
	local seen = (nudges.A or 0) + (nudges.B or 0)
	local askA, askB = asked.A or 0, asked.B or 0
	ok(askA >= 1 and askB >= 1, "both are told to type /reload at the end")
	w:advance(1000)
	ok(asked.A > askA and asked.B > askB, "they are told again until they reload")
	eq((nudges.A or 0) + (nudges.B or 0), seen, "no nudge after the test ends")
	eq(a.env.WuberLabBarDB.auto.checks[1].afk, false, "AFK is logged with each check")
	eq(reloads, 2, "the rider is asked to reload twice")
	local sa, sb = a.env.WuberLabBarDB.auto, b.env.WuberLabBarDB.auto
	ok(sa.done, "A finished")
	eq(a.env.Wuber.LabCrewWaiver, nil, "the crew waiver is taken back")
	ok(sb.done, "B finished")
	-- the rider with no names to whisper is answered when the driver's rider gap ends, so her case passes too
	local noSeed
	for _, c in ipairs(sb.checks) do
		if c.name:find("no names to whisper", 1, true) then noSeed = c end
	end
	ok(noSeed, "the no-names rider case ran")
	io.write(("no-names rider: %s %s\n"):format(noSeed.result, noSeed.detail))
	eq(noSeed.result, "PASS", "no-names rider: " .. noSeed.detail)
	ok(#b.env.Wuber.SeedList() > 0 and #b.env.Wuber.SEED_FOUNDERS > 0, "the built-in names are back")
	local fails, passes = {}, 0
	for _, s in ipairs({ sa, sb }) do
		for _, c in ipairs(s.checks) do
			if c.result == "FAIL" then fails[#fails + 1] = s.role .. " " .. c.name .. " (" .. c.detail .. ")" end
			if c.result == "PASS" then passes = passes + 1 end
		end
	end
	eq(table.concat(fails, "; "), "", "no check fails")
	ok(passes >= 30, "checks passed: " .. passes)
	ok(b.env.WuberDB.favs["old friend"], "what the rider had saved comes back")
	local save = b.env.WuberLabAutoReload
	ok(not (save and save:IsShown()), "no save button at the end")
	eq(b.env.WuberLabBarReload:GetAttribute("useOnKeyDown"), false, "More > Reload acts on the mouse coming up too")
	eq(a.env.WuberLabNetLog.auto[1].done, true, "A's log is marked finished")
	eq(#(a.errors or {}), 0, "no errors on A: " .. tostring((a.errors or {})[1]))
	eq(#(b.errors or {}), 0, "no errors on B: " .. tostring((b.errors or {})[1]))
end)
