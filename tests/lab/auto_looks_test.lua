-- tests/lab/auto_looks_test.lua (3.0.0): the Auto check draws the four looks, narrow and wide, and the player's own look comes back
-- (lab/WuberLab/AutoLooks.lua). Skipped with one passing note when the Lab isn't there. Wuber Lab is never shipped.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/AutoLooks.lua") then
	test("lab looks: Wuber Lab's AutoLooks.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local function client(w, class)
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = class, money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	w:advance(20)
	return c
end

for _, class in ipairs({ "WARLOCK", "WARRIOR" }) do
	test("lab looks: every page of the four looks passes, narrow and wide, and the own look is back (" .. class .. ")", function()
		local w = newWorld()
		local c = client(w, class)
		local L, Theme = c.ns.WuberLab, c.W.Theme
		local own = Theme.LOOK_ORDER[3]
		ok(Theme.SetLook(own) ~= false, "setup: a look of the player's own")
		eq(Theme.LookId(), own)
		local seen = {}
		local started, why = L.AutoStart({ words = L.AUTO_LOOKS, exact = true })
		ok(started, "the check started: " .. tostring(why))
		for _ = 1, 600 do
			if not L.AutoRunning() then break end
			w:advance(0.5)
			seen[Theme.LookId()] = true
		end
		local last = L.lastAuto
		ok(not L.AutoRunning() and last and not last.reason, "it ran to its end")
		for i = 1, 4 do ok(seen[Theme.LOOK_ORDER[i]], "drawn: " .. Theme.LOOK_ORDER[i]) end
		eq(Theme.LookId(), own, "the player's own look")
		local views, bad = {}, {}
		for _, s in ipairs(last.screens) do views[s.id .. "+" .. s.view] = true end
		for _, r in ipairs(last.results) do
			if r.status == "look" or r.status == "skip" then bad[#bad + 1] = r.id .. " " .. tostring(r.view) .. " " .. tostring(r.kind) .. ": " .. tostring(r.detail) end
		end
		eq(table.concat(bad, "\n"), "", "nothing to look at")
		eq(#L.AUTO_LOOKS, 16)
		for _, id in ipairs(L.AUTO_LOOKS) do for _, v in ipairs({ "folded", "unfolded" }) do ok(views[id .. "+" .. v], "drawn and passed: " .. id .. " " .. v) end end
		eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
		clean(w)
	end)
end

test("lab looks: a check that is stopped in the middle puts the own look back", function()
	local w = newWorld()
	local c = client(w, "WARLOCK")
	local L, Theme = c.ns.WuberLab, c.W.Theme
	local own = Theme.LookId()
	L.AutoStart({ words = L.AUTO_LOOKS, exact = true })
	for _ = 1, 200 do if Theme.LookId() ~= own then break end w:advance(0.5) end
	ok(Theme.LookId() ~= own, "setup: another look is on")
	L.AutoStop("the test")
	w:advance(1)
	eq(Theme.LookId(), own, "the player's own look")
	clean(w)
end)
