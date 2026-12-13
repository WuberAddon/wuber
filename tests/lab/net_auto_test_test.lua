-- Wuber Lab Bar, "Auto test" (lab/WuberLabBar/NetFull.lua): two clients press it once each and the whole run goes
-- through by itself, with the rider's two reloads pressed when the button shows. Every check passes on this build.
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
			untilTime = c.world.time + 60
			c.env.WuberLabDB = { autoCheck = { counts = { pass = 3, look = 0 } } }
		end
	end
	-- the fake game takes 10 channels, not 20, and says nothing about it: the game's own line is said here
	c:fire("CHAT_MSG_SYSTEM", "You can only be in 10 channels at a time.")
end
local function press(c)
	for _, ch in ipairs({ c.env.WuberLabBarFrame:GetChildren() }) do
		if ch.GetText and ch:GetText() == "Auto test" then return ch:GetScript("OnClick")(ch, "LeftButton") end
	end
	ok(false, "no Auto test button on the bar")
end

test("lab auto test: one press on each account runs every check to PASS", function()
	local w = T.newWorld()
	w.channelCycle, w.channelSlots = true, true -- (as in the game: the fake switches these off for older tests)
	local a = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", addons = ADDONS, allowMissing = true })
	local b = w:addClient("Second Rider", { spot = "Undercity", class = "PRIEST", addons = ADDONS, allowMissing = true })
	T.settle(w)
	stubLab(a)
	stubLab(b)
	b.env.WuberDB.favs = b.env.WuberDB.favs or {}
	b.env.WuberDB.favs["old friend"] = true
	press(b)
	press(a)
	local reloads = 0
	for _ = 1, 4000 do
		w:advance(1)
		local button = b.env.WuberLabAutoReload
		local s = b.env.WuberLabBarDB.auto
		if button and button:IsShown() and not s.done then
			reloads = reloads + 1
			b = w:reload(b)
			stubLab(b)
		end
		local sa = a.env.WuberLabBarDB.auto
		if sa.done and b.env.WuberLabBarDB.auto.done then break end
	end
	eq(reloads, 2, "the rider is asked to reload twice")
	local sa, sb = a.env.WuberLabBarDB.auto, b.env.WuberLabBarDB.auto
	ok(sa.done, "A finished")
	ok(sb.done, "B finished")
	local fails, passes = {}, 0
	for _, s in ipairs({ sa, sb }) do
		for _, c in ipairs(s.checks) do
			if c.result == "FAIL" then fails[#fails + 1] = s.role .. " " .. c.name .. " (" .. c.detail .. ")" end
			if c.result == "PASS" then passes = passes + 1 end
		end
	end
	-- leaving the hidden channel while unused comes with the channel use rules (Net.ChannelSlots); a build without
	-- them keeps the channel, and these checks then say so
	local unexpected = {}
	for _, line in ipairs(fails) do
		local channelUse = line:find("no Wuber channel", 1, true) or line:find("Wuber takes none", 1, true)
		if H.exists(H.root .. "/Wuber/Net/ChannelSlots.lua") or not channelUse then unexpected[#unexpected + 1] = line end
	end
	eq(table.concat(unexpected, "; "), "", "no check fails")
	ok(passes >= 24, "checks passed: " .. passes)
	ok(b.env.WuberDB.favs["old friend"], "what the rider had saved comes back")
	ok(b.env.WuberLabAutoReload:IsShown(), "the save button shows at the end")
	eq(a.env.WuberLabNetLog.auto[1].done, true, "A's log is marked finished")
	eq(#(a.errors or {}), 0, "no errors on A: " .. tostring((a.errors or {})[1]))
	eq(#(b.errors or {}), 0, "no errors on B: " .. tostring((b.errors or {})[1]))
end)
