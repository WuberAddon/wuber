-- Guard tests for 2.6.5: /wuber improve and /wuber netreport (names removed, nothing sent).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function sentCount(w, client)
	local n = 0
	for _, e in ipairs(w.addonLog or {}) do
		if e.from == client.player.name then n = n + 1 end
	end
	for _, e in ipairs(w.chatLog or {}) do
		if e.from == client.player.name then n = n + 1 end
	end
	return n
end

test("guard270: /wuber improve opens the copy sheet with player names scrubbed and sends nothing", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)

	-- Record an unsure public chat line that mentions the sender's name
	local secretName = "Zorblax"
	ok(d.W.Drive.RecordUnsure("hey " .. secretName .. " can someone sum near ratchet?", "unclear", secretName),
		"RecordUnsure stores the unsure line")

	local beforeSent = sentCount(w, d)
	d:slash("/wuber improve")
	ok(d.W.UI.Bug.ImproveShown(), "/wuber improve opens the improve copy sheet")

	local copyText = tostring(d.W.UI.Bug.frame and d.W.UI.Bug.frame.copy and d.W.UI.Bug.frame.copy.edit:GetText() or "")
	ok(copyText:find("ratchet", 1, true) ~= nil, "improve sheet includes the recorded unsure line")
	eq(copyText:find(secretName, 1, true), nil, "player name is scrubbed from /wuber improve text")
	eq(sentCount(w, d), beforeSent, "/wuber improve sends nothing over chat or addon messages")
	T.clean(w)
end)

test("guard270: /wuber improve clear empties the unsure list without sending any message", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)

	ok(d.W.Drive.RecordUnsure("need ride to org maybe", "unclear", "Tovin"), "setup: record unsure line")
	local listBefore = d.W.Drive.UnsureLog()
	eq(#listBefore, 1, "setup: unsure list has 1 entry")

	local beforeSent = sentCount(w, d)
	d:slash("/wuber improve clear")
	local listAfter = d.W.Drive.UnsureLog()
	eq(#listAfter, 0, "/wuber improve clear empties the unsure list")
	eq(sentCount(w, d), beforeSent, "/wuber improve clear sends nothing")
	T.clean(w)
end)

test("guard270: /wuber netreport opens a counts-only report with no player names and sends nothing", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.BOB)
	T.settle(w)
	T.goOnline(d)
	w:advance(3)

	local beforeSent = sentCount(w, r)
	r:slash("/wuber netreport")
	ok(r.W.UI.Bug.NetReportShown(), "/wuber netreport opens the netreport copy sheet")

	local report = tostring(r.W.UI.Bug.frame and r.W.UI.Bug.frame.copy and r.W.UI.Bug.frame.copy.edit:GetText() or "")
	ok(#report > 0, "netreport produces non-empty counts-only text")
	eq(report:find(T.ANITA, 1, true), nil, "netreport never contains a driver's name")
	eq(report:find(T.BOB, 1, true), nil, "netreport never contains the player's own name")
	eq(sentCount(w, r), beforeSent, "/wuber netreport sends nothing over chat or addon messages")
	T.clean(w)
end)
