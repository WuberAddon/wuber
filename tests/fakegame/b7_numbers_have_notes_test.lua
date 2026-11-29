-- Tests: named numbers from the fake-game audit that carry an "assumed"/"assumption" or recording note in source.
-- Numbers without such a note in source (world latency, joinDelay, taxi flight order, Enum.UIMapType) are not
-- covered here because harness/lib files cannot be edited on this branch; see PR description.
local T = ...
local H, test, ok = T.H, T.test, T.ok

local function readAll(relPath)
	local fh = assert(io.open(H.root .. "/" .. relPath, "rb"), "open " .. relPath)
	local text = fh:read("*a")
	fh:close()
	return text
end

test("fakegame b7: audit named numbers with existing source notes have assumed/assumption or recording note", function()
	local harness = readAll("tests/harness.lua")
	local replay = readAll("tests/lib/rec_replay.lua")

	-- 1. loginDelay in tests/harness.lua carries a recording note (REC ...)
	local loginBlock = harness:match("[^\n]*login%.channels%.fresh[^\n]*\n[^\n]*\n[^\n]*loginDelay[^\n]*")
	ok(loginBlock ~= nil, "loginDelay in tests/harness.lua has recording note (REC login.channels.fresh)")

	-- 2. wheel-only frames in tests/harness.lua carries an assumption note
	local wheelLine = harness:match("[^\n]*wheel%-only frame[^\n]*")
	ok(wheelLine ~= nil and wheelLine:lower():find("assum", 1, true) ~= nil,
		"wheel-only frame in tests/harness.lua has assumption note")

	-- 3. opts.lead login delay in tests/lib/rec_replay.lua carries an 'assumed' note
	local leadLine = replay:match("[^\n]*assumed[^\n]*opts%.lead[^\n]*")
	ok(leadLine ~= nil, "opts.lead login delay in tests/lib/rec_replay.lua has 'assumed' note")
end)
