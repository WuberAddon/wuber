local T = ...
local test, eq = T.test, T.eq

test("pitrickle Drive.Chat: WatchEcho with no keyed entries does not count a miss", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = c.W.Drive
	DR.opts = function() return { whisperMode = "auto" } end
	DR.chat.failed = false
	DR.chat.confirms = 0
	DR.chat.misses = 0
	DR.WatchEcho({})
	DR.WatchEcho({ { name = "Testchar" } })
	w:advance(6.2)
	eq(DR.chat.misses, 0, "no whisper was tracked, so no miss should be counted")
	eq(DR.chat.failed, false, "auto mode should not fall back to chat box")
	T.clean(w)
end)
