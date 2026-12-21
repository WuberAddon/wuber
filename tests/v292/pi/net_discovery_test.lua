-- 20261220-070259-H-Wuber-Net-Discovery-lua
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle helper status stays ok when ruleset is picked in settings after two hours", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	local t0 = c.env.time()
	local rs = W.Ruleset()
	if not (rs and type(W.SEEDS[rs]) == "table") then
		for k, v in pairs(W.SEEDS or {}) do
			if type(k) == "string" and type(v) == "table" then rs = k break end
		end
	end
	local fac = W.Faction()
	c.env.WuberHelperData = {
		v = 1,
		helper = W.HELPER_LATEST,
		made = t0 - 60,
		checked = t0 - 60,
		[rs] = {
			[fac] = { "Testchar Driver|d|" .. tostring(t0 - 60) .. "|1" },
		},
	}
	local fire = W.Fire or W.Emit
	ok(type(fire) == "function", "event emitter exists")
	fire("SETTINGS", "ruleset")
	eq(W.HelperStatus(), "ok", "fresh helper list is ok at login")
	w:advance(7500)
	eq(W.HelperStatus(), "ok", "helper status stays ok during a long session without reload")
	fire("SETTINGS", "ruleset")
	eq(W.HelperStatus(), "ok", "picking ruleset in settings after two hours must not mark a fresh login helper list stale")
	T.clean(w)
end)
