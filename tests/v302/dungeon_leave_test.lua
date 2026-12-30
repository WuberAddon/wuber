-- (3.0.2) In a dungeon the game answers a leave of a chat channel with "blocked": Wuber keeps the name until the player is out, then leaves it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v302 dungeon: a spare channel is left once outside, never in there", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local base, left = r.W.Mod("Net.Base"), {}
	local real = r.env.LeaveChannelByName
	r.env.LeaveChannelByName = function(name, ...) left[#left + 1] = tostring(name) .. (r.player.instance and r.player.instance ~= "none" and " inside" or " outside") return real(name, ...) end
	eq(base.leaveShut(), false, "outside")
	r.player.instance = "party"
	r:fire("PLAYER_ENTERING_WORLD", false, false)
	w:advance(5)
	eq(base.leaveShut(), true, "in a dungeon")
	local slots, name = r.W.Mod("Net.ChannelSlots"), "WuberNet"
	ok(slots, "control")
	r.W.UI.Toggle(true) w:advance(3)
	r.W.UI.Toggle(false)
	w:advance(300)
	eq(table.concat(left, ", "), "", "nothing is left in there")
	r.player.instance = "none"
	r:fire("PLAYER_ENTERING_WORLD", false, false)
	w:advance(300)
	for _, s in ipairs(left) do ok(not s:find("inside", 1, true), s) end
	T.clean(w)
end)
