-- Suite-runnable tests for the b20 crew-rule bug-hunt extension (tests/hunt-b20/).
-- All test names are prefixed with "hunt b20 crew ".
-- Verifies:
--   1. tests/hunt-b20/init.lua loads cleanly with 0 Hunt.loadErrors and registers all 3 dials + 28 crew20.* promises.
--   2. Passing crew-rule promises across all 5 required flows (driver pauses, crew leaves/returns incl. offline,
--      group full, rider booked while paused, /reload mid-state) pass deterministically.
--   3. PROMISES-B20.md documents every registered crew20.* promise and every repro_*.lua file in tests/hunt-b20/.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local cachedHunt
local function hunt()
	if not cachedHunt then
		cachedHunt = dofile("tests/hunt-b20/init.lua")
	end
	return cachedHunt
end

local function assertPass(pid, sit, seed)
	local H = hunt()
	local r = H.runPromise(pid, sit or {}, seed or 1, { always = false })
	eq(r.status, "pass", pid .. " (" .. H.sitString(sit or {}) .. "): " .. tostring(r.seen or r.detail or ""))
end

test("hunt b20 crew 1: extension loads cleanly with 3 dials and 28 crew20 promises", function()
	local H = hunt()
	eq(#H.loadErrors, 0, "zero load errors in tests/hunt-b20")
	ok(H.dials.crew_setup ~= nil, "crew_setup dial registered")
	ok(H.dials.crew_flow ~= nil, "crew_flow dial registered")
	ok(H.dials.crew_event ~= nil, "crew_event dial registered")
	local n, nAlways, nScenario = 0, 0, 0
	for _, p in ipairs(H.promiseOrder) do
		if p.id:sub(1, 7) == "crew20." then
			n = n + 1
			if p.kind == "always" then nAlways = nAlways + 1 else nScenario = nScenario + 1 end
		end
	end
	eq(n, 28, "28 crew20.* promises registered")
	eq(nAlways, 3, "3 always promises")
	eq(nScenario, 25, "25 scenario promises")
end)

test("hunt b20 crew 2: flow (a) driver pauses - manual toggle, helper blocked, crew sync, in-group ride finishes", function()
	assertPass("crew20.pause_manual_toggle", { role = "warlock", crew_setup = "plain_helpers", phone = "drive" }, 1)
	assertPass("crew20.pause_helper_cannot_pause", { role = "crew", crew_setup = "plain_helpers" }, 1)
	assertPass("crew20.pause_crew_warlock_syncs", { role = "warlock", crew_setup = "wuber_crew" }, 1)
	assertPass("crew20.pause_in_group_ride_finishes", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "paused_manual", ride = "invited" }, 1)
end)

test("hunt b20 crew 3: flow (b) crew leaves and returns (including offline, closed-short, runner, raid mode)", function()
	assertPass("crew20.short_closed_click_refused", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "closed_solo", phone = "drive" }, 1)
	assertPass("crew20.short_closed_click_refused", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "closed_one_offline", phone = "drive" }, 2)
	assertPass("crew20.member_leaves_autopause_and_return", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "member_left", phone = "drive" }, 1)
	assertPass("crew20.member_offline_autopause_and_reconnect", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "member_offline", phone = "drive_crew" }, 1)
	assertPass("crew20.member_leaves_mid_ride_finishes", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "member_left", ride = "invited" }, 1)
	assertPass("crew20.nonwarlock_runner_crew_rule", { role = "friend", crew_setup = "plain_helpers", crew_flow = "member_left" }, 1)
	assertPass("crew20.raid_mode_exempt_from_crew_rule", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "closed_solo" }, 1)
end)

test("hunt b20 crew 4: flow (c) group full - 0 seats, whisper & app queue, ERR_GROUP_FULL hold, raid conversion at 5", function()
	assertPass("crew20.group_full_zero_seats_and_queues", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "group_full_party", crew_event = "whisper_booked", opt_oneAtATime = "off" }, 1)
	assertPass("crew20.group_full_app_rider_position_and_invite", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "group_full_party", crew_event = "app_asked", opt_oneAtATime = "off" }, 1)
	assertPass("crew20.group_full_system_err_holds_invites", { role = "warlock", crew_setup = "plain_helpers", opt_oneAtATime = "off" }, 1)
	assertPass("crew20.group_raid_conversion_at_five", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "group_raid_edge", crew_event = "whisper_booked", opt_oneAtATime = "off" }, 1)
end)

test("hunt b20 crew 5: flow (d) rider booked while paused - manual/crew app declined, public ignored, whisper waits then invites", function()
	assertPass("crew20.booked_paused_app_declined", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "paused_manual", crew_event = "app_asked" }, 1)
	assertPass("crew20.booked_paused_app_declined", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "member_left", crew_event = "app_asked" }, 1)
	assertPass("crew20.booked_paused_public_ignored", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "member_left", crew_event = "public_asked", opt_watchPublic = "on", opt_autoPublic = "on" }, 1)
	assertPass("crew20.booked_paused_whisper_waits_then_invites", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "paused_manual", crew_event = "whisper_booked", opt_oneAtATime = "off" }, 1)
	assertPass("crew20.booked_paused_whisper_waits_then_invites", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "member_offline", crew_event = "whisper_booked", opt_oneAtATime = "off" }, 2)
end)

test("hunt b20 crew 6: flow (e) /reload mid-state - manual pause, crew short, closed short, mid-ride, crew sync, full group", function()
	assertPass("crew20.reload_keeps_manual_pause", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "paused_manual", crew_event = "whisper_then_reload", opt_oneAtATime = "off" }, 1)
	assertPass("crew20.reload_keeps_crew_short_autopause", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "member_offline", crew_event = "whisper_then_reload", opt_oneAtATime = "off" }, 1)
	assertPass("crew20.reload_keeps_closed_crew_short", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "closed_one_offline", crew_event = "reload_mid", phone = "drive" }, 1)
	assertPass("crew20.reload_mid_ride_preserves_crew_and_ride", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "member_left", crew_event = "reload_mid", ride = "arrived" }, 1)
	assertPass("crew20.reload_crew_window_resyncs_pause_and_open", { role = "crew", crew_setup = "wuber_crew", crew_flow = "paused_manual", crew_event = "reload_mid" }, 1)
	assertPass("crew20.reload_group_full_keeps_queued_rider", { role = "warlock", crew_setup = "plain_helpers", crew_flow = "group_full_party", crew_event = "whisper_then_reload", opt_oneAtATime = "off" }, 1)
end)

test("hunt b20 crew 7: PROMISES-B20.md documents every crew20 promise and every repro file", function()
	local H = hunt()
	local doc = H.readFile(H.ROOT .. "/PROMISES-B20.md")
	ok(type(doc) == "string" and #doc > 500, "PROMISES-B20.md exists and is non-empty")
	for _, p in ipairs(H.promiseOrder) do
		if p.id:sub(1, 7) == "crew20." then
			ok(doc:find(p.id, 1, true) ~= nil, "PROMISES-B20.md documents " .. p.id)
		end
	end
	local repros = 0
	for _, path in ipairs(H.listLua(H.ROOT .. "/tests/hunt-b20")) do
		local name = path:match("[^/]+$")
		if name and name:find("^repro_") then
			repros = repros + 1
			ok(doc:find(name, 1, true) ~= nil, "PROMISES-B20.md documents " .. name)
		end
	end
	eq(repros, 7, "7 judged repro files in tests/hunt-b20")
end)
