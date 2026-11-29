-- Tests for Core.Perf (/wuber perf on|off|report) and UI.Bug perf section.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(s, pat)
	return type(s) == "string" and s:find(pat, 1, true) ~= nil
end

local function chatText(client)
	local out = {}
	for _, m in ipairs(client.chatLines or {}) do
		out[#out + 1] = tostring(m)
	end
	return table.concat(out, "\n")
end

test("perf: contract and off by default", function()
	local W, w = T.contract("Core.Perf", "tests/perf/perf_probe_test.lua", {
		["W.Perf"] = "table",
	})
	ok(W, "loaded")
	eq(W.Perf.IsOn(), false, "off by default")
	T.clean(w)
end)

test("perf: /wuber perf on and off switch, never saved across reload", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W

	eq(W.Perf.IsOn(), false, "starts off")
	W.SlashCommand("perf on")
	eq(W.Perf.IsOn(), true, "/wuber perf on enables probe")
	eq(W.db and W.db.perf, nil, "not saved in W.db")

	-- Simulate a UI reload with the same SavedVariables (WuberDB)
	local saved = r.env.WuberDB
	local r2 = T.rider(w, T.TESTCHAR, { db = saved })
	T.settle(w)
	eq(r2.W.Perf.IsOn(), false, "reload never restores on")

	W.SlashCommand("perf off")
	eq(W.Perf.IsOn(), false, "/wuber perf off disables probe")
	T.clean(w)
end)

test("perf: auto-off after 10 minutes on the manual clock", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W

	W.SlashCommand("perf on")
	eq(W.Perf.IsOn(), true, "on initially")
	w:advance(599)
	eq(W.Perf.IsOn(), true, "still on at 599s")
	w:advance(2)
	eq(W.Perf.IsOn(), false, "auto-off after 10 minutes (601s)")
	T.clean(w)
end)

test("perf: times W.On and timers, report prints and returns <= 600 chars", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W

	-- Register several W.On handlers and a timer that advance w.time (debugprofilestop = w.time * 1000)
	local events = {
		"ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_MONEY",
		"BAG_UPDATE_DELAYED", "GROUP_ROSTER_UPDATE", "TRADE_UPDATE", "CHAT_MSG_SYSTEM",
	}
	for i, ev in ipairs(events) do
		local ms = i * 3
		W.On(ev, function()
			w.time = w.time + ms / 1000
		end)
	end
	W.SlashCommand("perf on")
	for _, ev in ipairs(events) do
		r:fire(ev)
	end
	r:fire(events[7])
	W.After(0.1, function()
		w.time = w.time + 0.050
	end)
	w:advance(0.2)

	local rep = W.SlashCommand("perf report")
	eq(type(rep), "string", "report returns a string")
	ok(#rep > 0 and #rep <= 600, "report length <= 600 chars (got " .. tostring(#rep) .. ")")
	ok(has(rep, "Perf ("), "report has header with session info")
	ok(has(rep, "Top total:"), "report has top total section")
	ok(has(rep, "Top worst:"), "report has top worst section")
	ok(has(rep, "CHAT_MSG_SYSTEM"), "slowest event handler appears")
	ok(has(rep, "timer:0.1"), "timer handler appears")
	ok(has(rep, "x2"), "call count appears")
	ok(has(chatText(r), "Perf ("), "report is printed to chat")
	T.clean(w)
end)

test("perf: bug report includes perf block only when on, and trims it under cap", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W, UI = r.W, r.W.UI

	local offRep = UI.Bug.Report("")
	ok(not has(offRep, "Perf ("), "no perf block when probe is off")

	W.On("ZONE_CHANGED", function()
		w.time = w.time + 0.025
	end)
	W.SlashCommand("perf on")
	r:fire("ZONE_CHANGED")

	local onRep = UI.Bug.Report("")
	ok(has(onRep, "Perf ("), "perf block included when probe is on")
	ok(has(onRep, "ZONE_CHANGED"), "perf block includes recorded handler")

	-- Push the bug report over CAP (3000 chars) so CUT_ORDER trims perf lines
	for i = 1, 30 do
		W.Error("perf_fill_" .. i, string.rep("x", 120))
		W.Fire("PERF_FILL_EV_" .. i)
	end
	local bigNote = string.rep("word ", 520)
	local capped = UI.Bug.Report(bigNote)
	ok(has(capped, "Trimmed to fit:"), "bug cap trimmed lines")
	ok(has(capped, "perf probe"), "perf probe line kind trimmed by bug cap:\n" .. capped:sub(-200))
	W.lastError = nil
	T.clean(w)
end)
