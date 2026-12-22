-- Lab: the Auto check's "the big button over ..." waits for the big button to step aside (it moves a few ticks after the
-- phone opens) and still says look for a button that stays. The button here is a stand-in the test moves on a timer.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle = T.newWorld, T.settle

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/AutoCheck.lua") then
	test("lab auto big settle: AutoCheck.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

-- one Auto check of one screen: the stand-in lies over the phone's Settings cog, and leaves after `leaves` seconds (nil: never)
local function run(leaves, hold)
	local w = newWorld()
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	local L, W, env = c.ns.WuberLab, c.W, c.env
	if hold then L.AUTO_HOLD = hold end
	env.Screenshot = function() env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	W.Char().frontDoor = true -- (the one-time card a new Warlock gets lies over the Settings cog: a covered control is no clash)
	W.UI.Toggle(true)
	w:advance(2)
	local big
	L.AUTO_SCREENS[#L.AUTO_SCREENS + 1] = { id = "zz_big", side = "rider", auto = true, title = "big button stand-in",
		run = function(Wu)
			Wu.UI.Show()
			big = big or env.CreateFrame("Button", "WuberDriveButton", env.UIParent)
			big:SetSize(340, 100)
			big:SetFrameStrata("MEDIUM")
			big:ClearAllPoints()
			big:SetPoint("CENTER", Wu.UI.state.gear, "CENTER", 0, 0)
			big:Show()
			if leaves then
				env.C_Timer.After(leaves, function()
					big:ClearAllPoints()
					big:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 0, 0)
				end)
			end
			return true
		end }
	local started, why = L.AutoStart({ words = { "zz_big" }, exact = true })
	ok(started, "the Auto check started: " .. tostring(why))
	for _ = 1, 100 do
		if not L.AutoRunning() then break end
		w:advance(1)
	end
	ok(not L.AutoRunning(), "the Auto check reached its end")
	local last = L.lastAuto or {}
	eq(#(last.screens or {}), 1, "the screen was checked once")
	for _, r in ipairs(last.results or {}) do
		if r.id == "zz_big" and r.status == "look" and tostring(r.detail):find("the big button over", 1, true) then return r.detail end
	end
	return nil
end

test("lab auto big settle: a big button that steps aside just after the screen settles is not reported", function()
	local found = run(1.1)
	eq(found, nil, "no look: " .. tostring(found))
end)

test("lab auto big settle: without the wait that same button is reported (the scene does reproduce it)", function()
	ok(run(1.1, 0), "the overlap is reported")
end)

test("lab auto big settle: a big button that stays over the phone is still a look", function()
	ok(run(nil), "the overlap is reported")
end)

test("lab auto big settle: a big button that leaves only after the wait is still a look", function()
	ok(run(4), "the overlap is reported")
end)
