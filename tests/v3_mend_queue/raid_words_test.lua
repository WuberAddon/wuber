-- Raid summons have one name in German on the big button, and the line that starts them says that they are for the raid (Wuber/Locales/deDE.lua).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_mend_queue/setup.lua")(T)

test("raid summons in German: one name on the button while they run, stopped, and at the start", function()
	local w, d = S.start({ loc = "deDE" })
	local L = d.W.L
	-- (the switch above has no room for the long word: "Raid summons" stays the short one)
	for _, k in ipairs({ "Raid summons stopped", "Raid summons - nobody waiting", "Click here to start raid summons" }) do
		ok(L[k]:find("Schlachtzugs-Beschwörungen", 1, true), k .. ": " .. L[k])
	end
	T.clean(w)
end)
