-- Tests: real-click probes for controls in tests/buttons/probes/rest.lua
-- (coverage and row-shape gate live in google_b4_button_gate_test.lua).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)
local PROBES = assert(loadfile(T.dir .. "/buttons/probes/rest.lua"))()

local function findScreen(ctx, id)
	for _, s in ipairs(Lib.screens(ctx)) do
		if s.id == id then return s end
	end
end

local function findControl(ctx, id, srcMatch)
	for _, ctl in ipairs(Lib.controls(ctx)) do
		if ctl.id == id and (not srcMatch or ctl.src:find(srcMatch)) then
			return ctl
		end
	end
end

for _, row in ipairs(PROBES) do
	if not row.skip then
		local label = row.srcMatch and (row.id .. " [" .. (row.srcName or row.srcMatch) .. "]") or row.id
		test("b4 probe: " .. row.on .. " - " .. label .. " (" .. row.does .. ")", function()
			local ctx = Lib.newWorld()
			local s = findScreen(ctx, row.on)
			ok(s ~= nil, "screen exists: " .. row.on)
			local shown, why = Lib.show(ctx, s)
			ok(shown, "screen shown: " .. row.on .. " (" .. tostring(why) .. ")")
			local ctl = findControl(ctx, row.id, row.srcMatch)
			ok(ctl ~= nil, "control found: " .. label .. " on " .. row.on)
			local before = row.before and row.before(ctx, ctl, Lib) or {}
			Lib.atPage(ctl)
			ctx.c:clickOn(ctl.f)
			ctx.w:advance(0.5)
			row.check(ctx, before, ctl)
			eq(#ctx.w.errors, ctx.errors0, "no Lua errors (" .. table.concat(ctx.w.errors, "; ") .. ")")
		end)
	end
end
