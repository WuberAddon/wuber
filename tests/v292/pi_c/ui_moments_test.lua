local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- 20261219-153042-H-Wuber-UI-Moments-lua.lua
test("v292 pi UI.Moments: bounty served in combat still queues toast instead of dropping it", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)
	local W = c.W
	local UI = W.UI

	local toasts = {}
	local origToast = UI.Toast
	UI.Toast = function(msg, kind, ...)
		toasts[#toasts + 1] = { msg = msg, kind = kind }
		return origToast(msg, kind, ...)
	end

	W.Fire("BOUNTY", "mine", { place = "Orgrimmar" })
	c.env.InCombatLockdown = function() return true end
	c.env.UnitAffectingCombat = function() return true end

	W.Fire("BOUNTY", "mine", nil, "served", "Anita Lift", "Orgrimmar")

	local found = false
	for _, t in ipairs(toasts) do
		if t.kind == "watch" and type(t.msg) == "string" and t.msg:find("Your bounty ended", 1, true) then
			found = true
		end
	end
	ok(found, "bounty-served toast is handed to UI.Toast during combat instead of dropped")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
