-- Layout scenes for "Can riders see you?": the Drive tab's row over its states (nobody waiting: the row shows only then), the mark in the
-- header over three riders, and the check sheet over nine states, so the sweep draws every line of the row and the sheet. Each scene runs the tour's console_open, stands in for what the game says
-- (the facts D.ReachFacts reads: shot stubs, put back before the next screen), then opens the sheet. Installed by
-- tests/layout/extra_screens.lua. The Lab's Auto check has its own copy of each in AutoLayout2.lua (same ids, titles and facts).
local X = {}

local NONE = {} -- "no value" in an override

local GOOD = {
	open = true, listed = true, bstate = "open", seats = 3, price = 10000, maxGroup = 5, groupSize = 2,
	manual = false, auto = nil, canInvite = true, parked = false, lastRide = false,
	age = 600, live = "WuberRideH", speaking = "WuberRideH", joinedLive = true, joinedAny = true,
	echoLive = true, echoAge = 100, echoOn = "WuberRideH", limit = false, combat = false, pending = false,
	paused24 = false, pauseHours = 0, resting = false, restLeft = 0, doubt = false,
	othersLive = 60, others = nil, rider = nil, most = nil,
}

-- { id, title, what the game says over GOOD, the check sheet open over the console, riders waiting (the mark, not the row) }
local SCENES = {
	{ "reach_ok", "Driver console: the Can riders see you? row, all green", { }, false },
	{ "reach_full", "Driver console: the Can riders see you? row, Group full and not on the riders' channel (the 17 Dec case)", { seats = 0, bstate = "busy", groupSize = 5, joinedLive = false, echoLive = false, echoOn = "WuberNet", othersLive = NONE }, false },
	{ "reach_away", "Driver console: the Can riders see you? row, paused: away", { bstate = "paused", auto = "away" }, false },
	{ "reach_flight", "Driver console: the Can riders see you? row, paused: on a flight", { bstate = "paused", auto = "flight" }, false },
	{ "reach_instance", "Driver console: the Can riders see you? row, paused: in an instance", { bstate = "paused", auto = "instance" }, false },
	{ "reach_crew", "Driver console: the Can riders see you? row, not listed: crew not complete", { listed = false, crew = true, seats = NONE }, false },
	{ "reach_invite", "Driver console: the Can riders see you? row, paused: nobody can invite", { bstate = "paused", canInvite = false }, false },
	{ "reach_busy", "Driver console: the Can riders see you? row, busy: clickers needed", { bstate = "busy", parked = true }, false },
	{ "reach_pause24", "Driver console: the Can riders see you? row, the channel's 24 h pause", { paused24 = true, pauseHours = 9, joinedLive = false, echoLive = false }, false },
	{ "reach_rest", "Driver console: the Can riders see you? row, the channel is resting", { resting = true, restLeft = 40, joinedLive = false, echoLive = false }, false },
	{ "reach_limit", "Driver console: the Can riders see you? row, too many channels", { limit = true, joinedLive = false, echoLive = false }, false },
	{ "reach_fight", "Driver console: the Can riders see you? row, joins after the fight", { combat = true, joinedLive = false, echoLive = false }, false },
	{ "reach_pending", "Driver console: the Can riders see you? row, rejoining", { pending = true, joinedLive = false, echoLive = false, age = 20 }, false },
	{ "reach_type", "Driver console: the Can riders see you? row, others here say another realm type", { saidType = "US PvE", myType = "US PvP" }, false },
	{ "reach_noproof", "Driver console: the Can riders see you? row, own echo, no other Wuber heard", { othersLive = NONE, others = NONE }, false },
	{ "reach_joining", "Driver console: the Can riders see you? row, just opened, joining", { echoLive = false, echoOn = NONE, joinedLive = true, age = 20 }, false },
	{ "reach_echo", "Driver console: the Can riders see you? row, my messages do not come back", { echoLive = false, doubt = true, echoOn = NONE, othersLive = NONE }, false },
	{ "reach_refused", "Driver console: the Can riders see you? row, the game refuses Wuber's channel names, nobody heard yet", { refused = true, joinedLive = false, echoLive = false, echoOn = NONE, othersLive = NONE }, false },
	{ "reach_found", "Driver console: the Can riders see you? row, the same, and a rider asked", { refused = true, joinedLive = false, echoLive = false, echoOn = NONE, othersLive = NONE, rider = 40 }, false },
	{ "reach_mark_ok", "Driver console, three riders: the Can riders see you? mark in the header, all green", { }, false, true },
	{ "reach_mark_check", "Driver console, three riders: the Can riders see you? mark in the header, checking", { othersLive = NONE, others = NONE }, false, true },
	{ "reach_mark_full", "Driver console, three riders: the Can riders see you? mark in the header, Group full and not on the riders' channel (the 17 Dec case)", { seats = 0, bstate = "busy", groupSize = 5, joinedLive = false, echoLive = false, echoOn = "WuberNet", othersLive = NONE }, false, true },
	{ "reach_sheet_ok", "Driver console, the Can riders see you? sheet over it: all green", { rider = 120 }, true },
	{ "reach_sheet_full", "Driver console, the Can riders see you? sheet over it: Group full and not on the riders' channel (the 17 Dec case)", { seats = 0, bstate = "busy", groupSize = 5, joinedLive = false, echoLive = false, echoOn = "WuberNet", othersLive = NONE }, true },
	{ "reach_sheet_away", "Driver console, the Can riders see you? sheet over it: paused: away", { bstate = "paused", auto = "away" }, true },
	{ "reach_sheet_crew", "Driver console, the Can riders see you? sheet over it: not listed: crew not complete", { listed = false, crew = true, seats = NONE }, true },
	{ "reach_sheet_rest", "Driver console, the Can riders see you? sheet over it: the channel is resting", { resting = true, restLeft = 40, joinedLive = false, echoLive = false }, true },
	{ "reach_sheet_type", "Driver console, the Can riders see you? sheet over it: others here say another realm type", { saidType = "US PvE", myType = "US PvP" }, true },
	{ "reach_sheet_noproof", "Driver console, the Can riders see you? sheet over it: own echo, no other Wuber heard", { othersLive = NONE, others = NONE }, true },
	{ "reach_sheet_found", "Driver console, the Can riders see you? sheet over it: the game refuses Wuber's channel names, and a rider asked", { refused = true, joinedLive = false, echoLive = false, echoOn = NONE, othersLive = NONE, rider = 40, stop = 200 }, true },
	{ "reach_sheet_joining", "Driver console, the Can riders see you? sheet over it: just opened, joining", { echoLive = false, echoOn = NONE, joinedLive = true, age = 20 }, true },
}

function X.install(L, W)
	local added = {}
	local D = W.Driver
	if not (type(D) == "table" and type(D.ReachFacts) == "function") then return added end
	local K = L.PhotoKit
	local b
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "console_open" then b = s end end
	if not (b and type(b.run) == "function") then return added end
	for _, sc in ipairs(SCENES) do
		local at
		for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == "console_open" then at = i end end
		table.insert(L.PHOTO_SCREENS, (at or #L.PHOTO_SCREENS) + 1 + #added, {
			id = sc[1], side = "driver", unfold = false, title = sc[2],
			run = function(w)
				local r = b.run(w)
				if r ~= true then return r end
				local d = w.Driver
				local t = K and type(K.tour) == "function" and K.tour()
				if not (t and type(K.stub) == "function") then return "no shot stub (L.PhotoKit)" end
				local f = {}
				for k, v in pairs(GOOD) do f[k] = v end
				for k, v in pairs(sc[3]) do if v == NONE then f[k] = nil else f[k] = v end end
				t.shotStubs = t.shotStubs or {}
				t.shotStubs[#t.shotStubs + 1] = { d, "ReachFacts", d.ReachFacts }
				K.stub(d, "ReachFacts", function() return f end)
				if not (sc[4] or sc[5]) then -- nobody waiting: the full row
					t.shotStubs[#t.shotStubs + 1] = { w.Drive, "Sorted", w.Drive.Sorted }
					K.stub(w.Drive, "Sorted", function() return {} end)
				end
				if type(d.RefreshNow) == "function" then d.RefreshNow() end
				if not sc[4] then return true end
				if type(d.ShowSheet) ~= "function" or not d.ShowSheet("reach") then return "no check sheet" end
				local s = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.reach
				if type(s) == "table" and type(s.update) == "function" then s.update() end
				return true
			end,
			hide = function()
				local s = W.UI and W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.reach
				if type(s) == "table" and type(s.frame) == "table" and type(s.frame.Close) == "function" then pcall(s.frame.Close, s.frame, true) end
				if type(b.hide) == "function" then pcall(b.hide) end
			end,
		})
		added[#added + 1] = sc[1]
	end
	return added
end

return X
