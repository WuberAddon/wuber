-- tests/attacks/reload_test.lua: a player updates while the game runs and types /reload in the middle of a ride. The game reads the
-- new files, but only those its old file list names (tests/attacks/files_290.txt, the list of 2.9.0): a file that is new since then is
-- missing until the game is started again. The ride must live through that. The full ride is in tests/reload/. Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)
local H, eq, ok = T.H, T.eq, T.ok

local function reloadWithOldList(w, c)
	local old, real, left = {}, H.tocFiles, 0
	for line in io.lines(T.dir .. "/attacks/files_290.txt") do old[(line:gsub("%s+$", ""))] = true end
	H.tocFiles = function(addon, ...)
		local files, dir, x, y = real(addon, ...)
		if addon ~= "Wuber" then return files, dir, x, y end
		local out = {}
		for _, f in ipairs(files) do
			if old[(f:gsub("\\", "/"))] or not f:match("%.lua$") then out[#out + 1] = f else left = left + 1 end
		end
		return out, dir, x, y
	end
	local won, new = pcall(w.reload, w, c)
	H.tocFiles = real
	if not won then A.promise(false, "the new files load with an old file list (" .. tostring(new) .. ")") end
	ok(left > 0, "control: some file is newer than the old list")
	return new
end

A.attack("reload-ride", "/reload in the middle of a ride with the file list of an older release", function()
	local S = C.booked(SCREENS.confirm)
	C.accepted(S)
	local id = S.r.W.ride.id
	S.r = reloadWithOldList(S.w, S.r)
	S.w:advance(6)
	local W = S.r.W
	A.promise(#S.w.errors == 0 and W and W.lastError == nil, "no error (" .. tostring(S.w.errors[1] or W and W.lastError) .. ")")
	A.promise(W.RideActive() and W.ride.id == id and W.ride.state == "accepted" and W.ride.price == C.SHOWN, "the ride goes on, at its price")
	S.r.W.UI.Show("home")
	S.r.W.UI.state.peek = nil
	S.w:advance(3)
	eq(S.r.W.UI.state.screen, "found", "control: the ride's page is up")
	C.cancels(S, S.r.W.UI.state.screens.found.cancel, T.ANITA, "after")
end)
