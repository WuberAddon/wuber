-- tests/buttons/google_b4_rider_probes_test.lua: real-click probes for controls in
-- tests/buttons/probes/rider.lua (coverage and row-shape gate live in google_b4_button_gate_test.lua).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)
local PROBES = assert(loadfile(T.dir .. "/buttons/probes/rider.lua"))()

local function showScreen(sid)
	local ctx = Lib.newWorld()
	local target
	for _, s in ipairs(Lib.screens(ctx)) do
		if s.id == sid then target = s break end
	end
	ok(target ~= nil, "tour screen exists: " .. tostring(sid))
	local shown, why = Lib.show(ctx, target)
	ok(shown, "Lib.show(" .. tostring(sid) .. ") failed: " .. tostring(why))
	return ctx
end

local function matchesRow(ctl, row)
	if ctl.id ~= row.id then return false end
	if row.srcMatch and not tostring(ctl.src or ""):find(row.srcMatch) then return false end
	return true
end

local function findControl(ctx, row)
	for _, ctl in ipairs(Lib.controls(ctx)) do
		if matchesRow(ctl, row) then return ctl end
	end
	return nil
end

local function rowKey(row)
	return row.srcMatch and (row.id .. " [" .. (row.srcName or row.srcMatch) .. "]") or row.id
end

for _, row in ipairs(PROBES) do
	if not row.skip then
		test("b4 probe: " .. row.on .. " -> " .. rowKey(row), function()
			local ctx = showScreen(row.on)
			if row.setup then row.setup(ctx) end
			local ctl = findControl(ctx, row)
			ok(ctl ~= nil, rowKey(row) .. " found on " .. row.on)
			ok(not ctl.protected, rowKey(row) .. " must not be protected when clicked")
			local good, taker = Lib.judgeTaker(ctx, ctl)
			ok(good, rowKey(row) .. " on " .. row.on .. " is covered by " .. Lib.describe(taker))
			ctx.ctl = ctl
			ctx.c:clickOn(ctl.f)
			ctx.w:advance(0.6)
			row.check(ctx)
			eq(#ctx.w.errors, 0, "no Lua errors (" .. table.concat(ctx.w.errors, "; ") .. ")")
		end)
	end
end
