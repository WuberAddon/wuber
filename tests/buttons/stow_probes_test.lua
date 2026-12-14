-- Real-click probes for the Stowaways screens' own controls (tests/buttons/probes/stow.lua). The window's own controls
-- on these screens are the shared ones (TODO.lua).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)
local PROBES = assert(loadfile(T.dir .. "/buttons/probes/stow.lua"))()

local function find(ctx, id)
	for _, ctl in ipairs(Lib.controls(ctx)) do
		if ctl.id == id then return ctl end
	end
end

for _, row in ipairs(PROBES) do
	test("stow probe: " .. row.on .. " -> " .. row.id .. " (" .. row.does .. ")", function()
		local ctx = Lib.newWorld()
		ctx.Lib = Lib
		local target
		for _, s in ipairs(Lib.screens(ctx)) do
			if s.id == row.on then target = s break end
		end
		ok(target, "tour screen exists: " .. row.on)
		local shown, why = Lib.show(ctx, target)
		ok(shown, "Lib.show: " .. tostring(why))
		if row.setup then row.setup(ctx) end
		local ctl = find(ctx, row.id)
		ok(ctl, row.id .. " found on " .. row.on)
		ctx.ctl = ctl
		ctx.c:clickOn(ctl.f)
		if not row.setup then ctx.w:advance(0.6) end
		row.check(ctx)
		eq(#ctx.w.errors, 0, "no Lua errors (" .. table.concat(ctx.w.errors, "; ") .. ")")
	end)
end
