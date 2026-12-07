-- Lab B11: Lab bar fixes (alpha after hide+screenshot+show, watch OnUpdate idle, More menu combat guard).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle = T.newWorld, T.settle

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
local BAR_DIR = H.root .. "/lab/WuberLabBar"
if not H.exists(LAB_DIR .. "/WuberLab.toc") or not H.exists(BAR_DIR .. "/Bar.lua") then
	test("lab bar fixes: WuberLab or WuberLabBar not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR
H.ADDONS.WuberLabBar = BAR_DIR

local function makeClient(withBar)
	H.KNOWN_EVENTS.SCREENSHOT_FAILED = true
	local w = newWorld()
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	if withBar then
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
		local fn1 = assert(loadfile(BAR_DIR .. "/StepsData.lua"))
		setfenv(fn1, c.env)
		fn1("WuberLabBar", {})
		local fn2 = assert(loadfile(BAR_DIR .. "/Bar.lua"))
		setfenv(fn2, c.env)
		fn2("WuberLabBar", {})
		c:fire("PLAYER_LOGIN")
	end
	settle(w)
	eq(#(c.errors or {}), 0, "no load errors")
	return w, c
end

local function findButton(parent, label)
	for _, ch in ipairs({ parent:GetChildren() }) do
		if ch.GetText and ch:GetText() == label then return ch end
	end
end

local function onUpdateCount(c)
	local n = 0
	for _, f in ipairs(c.frames or {}) do
		if f.GetScript and f:GetScript("OnUpdate") then n = n + 1 end
	end
	return n
end

test("lab bar: /labbar hide, screenshot, /labbar show sets alpha back to 1", function()
	local w, c = makeClient(true)
	local bar = c.env.WuberLabBarFrame
	ok(bar, "WuberLabBarFrame exists")
	ok(bar:IsShown(), "bar starts shown")

	c.env.SlashCmdList.WUBERLABBAR("")
	ok(not bar:IsShown(), "bar hidden by /labbar")

	c.env.Screenshot()
	w:advance(0.5)
	c:fire("SCREENSHOT_SUCCEEDED")
	w:advance(2)

	c.env.SlashCmdList.WUBERLABBAR("")
	ok(bar:IsShown(), "bar shown again by /labbar")
	eq(bar:GetAlpha(), 1, "bar alpha restored to 1 after hide, screenshot, show")
end)

test("lab bar: watch OnUpdate only runs while a test or the steps note is active", function()
	local _, cBase = makeClient(false)
	local baseCount = onUpdateCount(cBase)

	local w, c = makeClient(true)
	local bar = c.env.WuberLabBarFrame
	local stepsBtn = findButton(bar, "Steps")
	ok(stepsBtn, "Steps button exists")

	eq(onUpdateCount(c), baseCount, "no extra OnUpdate when steps note and tests are idle")

	stepsBtn:GetScript("OnClick")(stepsBtn, "LeftButton")
	eq(onUpdateCount(c), baseCount + 1, "watch OnUpdate runs while steps note is shown")

	local L = c.ns.WuberLab
	L.photo = true
	w:advance(0.5)
	eq(onUpdateCount(c), baseCount + 1, "watch OnUpdate stays active while test is running")

	stepsBtn:GetScript("OnClick")(stepsBtn, "LeftButton") -- user turns steps off during test
	L.photo = nil
	w:advance(0.5)
	eq(onUpdateCount(c), baseCount, "watch OnUpdate stops once test ends and steps note stays hidden")
end)

test("lab bar: More menu is not shown or hidden in combat", function()
	local _, c = makeClient({ "Wuber", "WuberLab", "WuberLabBar" })
	local bar = c.env.WuberLabBarFrame
	local moreBtn = findButton(bar, "More")
	local reloadBtn = c.env.WuberLabBarReload
	ok(moreBtn and reloadBtn, "More and Reload buttons exist")
	local menu = reloadBtn:GetParent()
	ok(not menu:IsShown(), "More menu starts hidden")

	c.player.combat = true
	moreBtn:GetScript("OnClick")(moreBtn, "LeftButton")
	ok(not menu:IsShown(), "More button does not show menu in combat")

	c.player.combat = false
	moreBtn:GetScript("OnClick")(moreBtn, "LeftButton")
	ok(menu:IsShown(), "More button shows menu out of combat")

	c.player.combat = true
	moreBtn:GetScript("OnClick")(moreBtn, "LeftButton")
	ok(menu:IsShown(), "More button does not hide menu in combat")

	local factsBtn = findButton(menu, "Game facts")
	ok(factsBtn, "Game facts item exists")
	factsBtn:GetScript("OnClick")(factsBtn, "LeftButton")
	ok(menu:IsShown(), "menu item click does not hide menu in combat")

	c.player.combat = false
	moreBtn:GetScript("OnClick")(moreBtn, "LeftButton")
	ok(not menu:IsShown(), "More button hides menu out of combat")
end)
