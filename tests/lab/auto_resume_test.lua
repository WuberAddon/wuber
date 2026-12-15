-- The Auto check's resume after a /reload: "/lab auto all" stays a run of everything, and a screen looked at again
-- is counted once.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/AutoCheck.lua") then
	test("lab auto resume: AutoCheck.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local function shots(c, taken)
	c.env.Screenshot = function()
		taken.n = taken.n + 1
		c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end)
	end
end

local function setup()
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000, faction = "Horde",
		addons = { "Wuber", "WuberLab" }, allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	local taken = { n = 0 }
	shots(c, taken)
	c.W.UI.Toggle(true)
	w:advance(2)
	return w, c, c.ns.WuberLab, taken
end

local function finish(w, L)
	for _ = 1, 4000 do
		if not L.AutoRunning() then return end
		w:advance(1)
	end
	ok(false, "the Auto check did not end")
end

test("lab auto resume: /lab auto all cut off by a /reload goes on with everything, not only the Steps note's screens", function()
	local w, c, L = setup()
	local note = { name = "STEPS-T", auto = { "home" } }
	c.env.WuberLabBarSteps = note
	ok(L.AutoStart({ words = {}, shots = false, full = true }), "started")
	w:advance(3)
	L.TourStop("logout")
	ok(L.db.autoResume, "the cut-off run is kept")
	c = w:reload(c)
	c.env.WuberLabBarSteps = note
	shots(c, { n = 0 })
	L = c.ns.WuberLab
	for _ = 1, 30 do -- (no settle: it would run past the resume and the whole of a short run)
		if L.AutoRunning() then break end
		w:advance(1)
	end
	ok(L.AutoRunning(), "it goes on by itself after the login")
	w:advance(1)
	L.AutoStop("test")
	ok((L.lastAuto.planned or 0) > 50, "everything that is left, not the note's screen: " .. tostring(L.lastAuto.planned))
	ok(not L.lastAuto.targeted, "not said to be the Steps note's screens")
	clean(w)
end)

test("lab auto resume: a two-view screen looked at again after the cut is counted once", function()
	local w, c, L, taken = setup()
	local opts = { words = { "home" }, exact = true, shots = true }
	ok(L.AutoStart(opts), "started")
	for _ = 1, 400 do
		if taken.n >= 1 then break end
		w:advance(0.25)
	end
	L.TourStop("logout")
	local p = L.db.autoResume
	ok(p and #p.prior.screens == 1, "cut off between the two views")
	ok(L.AutoStart(), "the next press goes on")
	finish(w, L)
	local resumed = L.lastAuto
	ok(resumed.resumed, "said to be resumed")
	eq(#resumed.screens, 2, "one row per view")
	ok(L.AutoStart(opts), "the same screen without a cut")
	finish(w, L)
	local whole = L.lastAuto
	for _, k in ipairs({ "pass", "look", "skip", "info" }) do eq(resumed.counts[k], whole.counts[k], "counted once: " .. k) end
	clean(w)
end)
