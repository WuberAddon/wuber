-- 20261219-074117-H-Wuber-Net-RingGuard-lua
local T = ...
local test, eq = T.test, T.eq
local R = dofile(T.dir .. "/lib/rings.lua")(T)

test("pitrickle malformed does not shorten a session-long ignore", function()
	local w = T.newWorld()
	local c = R.rider(w, T.TESTCHAR, { rewrite = R.on })
	local G = c.W.Mod("Net.RingGuard")
	local clock = { t = 5000 }
	c.env.GetTime = function() return clock.t end

	local key = "anita lift"
	G.ignore(key, nil, "session ban")
	eq(G.ignored(key), true, "ignored for the session")
	eq(G.drop(key, "Q", "WHISPER"), true, "discovery whisper dropped while ignored")

	G.malformed(key, "R")
	G.malformed(key, "R")
	eq(G.malformed(key, "R"), true, "third malformed message reports ignore")

	clock.t = clock.t + G.K.IGNORE_FOR + 1
	eq(G.ignored(key), true, "still ignored after IGNORE_FOR seconds")
	eq(G.drop(key, "Q", "WHISPER"), true, "discovery whisper still dropped after IGNORE_FOR")

	T.clean(w)
end)
