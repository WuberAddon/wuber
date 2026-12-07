-- Lab D9: 2.6.0 release checklist section is present in Checklist.lua for rider, driver, team.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle = T.newWorld, T.settle

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/Checklist.lua") then
	test("lab checklist 260: Checklist.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

test("lab checklist 260: rider, driver, team start with the 9-step 2.6.0 check section", function()
	local w = newWorld()
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	local L = c.ns.WuberLab
	local expectedIds = {
		"v260_restart", "v260_whatsnew", "v260_chat1", "v260_shard", "v260_rows",
		"v260_wrap", "v260_art", "v260_eats", "v260_trophy",
	}
	for _, role in ipairs({ "rider", "driver", "team" }) do
		local steps = L.Steps(role)
		ok(#steps >= #expectedIds, role .. " has at least 9 steps")
		for i, id in ipairs(expectedIds) do
			eq(steps[i].sec, "2.6.0 check", role .. " step " .. i .. " section")
			eq(steps[i].id, id, role .. " step " .. i .. " id")
		end
	end
end)
