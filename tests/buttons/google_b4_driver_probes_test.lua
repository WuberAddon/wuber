-- tests/buttons/google_b4_driver_probes_test.lua: probes every control returned by Lib.controls
-- on the 13 driver screens (coverage and row-shape gate live in google_b4_button_gate_test.lua).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)
local PROBES = assert(loadfile(T.dir .. "/buttons/probes/driver.lua"))()

local function findScreen(ctx, id)
	for _, s in ipairs(Lib.screens(ctx)) do
		if s.id == id then return s end
	end
end

local function findControl(ctx, row)
	for _, ctl in ipairs(Lib.controls(ctx)) do
		if ctl.id == row.id and (not row.srcMatch or ctl.src:find(row.srcMatch)) then
			return ctl
		end
	end
end

local function sentCount(w)
	return #(w.addonLog or {}) + #(w.whispers or {}) + #(w.chatPosts or {}) + #(w.invites or {}) + #(w.macros or {})
end

-- (3.0) the window's own question "any Mages?" goes out once, some seconds after it opened (UI/Eats/Card.lua): it goes before anything is
-- counted, so what a click sends is the click's own
local function askGone(w)
	for _ = 1, 48 do
		for _, m in ipairs(w.addonLog or {}) do if tostring(m.text):find("^E~") then return end end
		w:advance(0.25)
	end
	error("the window has not sent its \"any Mages?\" within 12 seconds of its opening", 0)
end

for _, row in ipairs(PROBES) do
	if not row.skip then
		local label = row.srcMatch and (row.id .. " [" .. (row.srcName or row.srcMatch) .. "]") or row.id
		test("b4 probe: " .. label .. " (" .. row.on .. ")", function()
			local ctx = Lib.newWorld()
			local s = findScreen(ctx, row.on)
			ok(s ~= nil, "screen exists: " .. row.on)
			local shown, why = Lib.show(ctx, s)
			ok(shown, "screen shown: " .. row.on .. " (" .. tostring(why) .. ")")
			askGone(ctx.w)
			if row.setup then row.setup(ctx, findControl) end

			local ctl = findControl(ctx, row)
			ok(ctl ~= nil, "control found: " .. label .. " on " .. row.on)
			ok(not ctl.protected, "non-skip control must not be protected: " .. label)

			local good, taker = Lib.judgeTaker(ctx, ctl)
			ok(good, label .. " on " .. row.on .. ": click covered by " .. Lib.describe(taker))

			local err0 = #ctx.w.errors
			local sent0 = sentCount(ctx.w)
			local before = { sig = Lib.signature(ctx), ctl = ctl }
			ctx.c:clickOn(ctl.f)
			ctx.w:advance(1)

			local pass, msg = row.check(ctx, before)
			ok(pass == true, label .. " (" .. row.on .. "): " .. (msg or row.does))
			eq(#ctx.w.errors - err0, 0, label .. ": no Lua errors")
			eq(sentCount(ctx.w) - sent0, 0, label .. ": no network/chat sends")
		end)
	end
end
