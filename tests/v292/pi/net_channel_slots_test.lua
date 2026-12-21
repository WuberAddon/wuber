local T = ...

-- 20261220-062246-H-Wuber-Net-ChannelSlots-lua
do
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle Mod.walkedTo returns false after S.skip expires", function()
	local w = T.newWorld({ seed = 1 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local r = T.rider(w, T.TESTCHAR)
	local CS = r.W.Mod("Net.ChannelSlots")
	local C = r.W.Mod("Net.Channels")

	local n1 = C.Name(1)
	local n2 = C.Name(2)
	ok(n1 ~= nil and n2 ~= nil, "setup: walk has at least two channel names")

	CS.liveFrom()
	eq(CS.stepAside(n1:lower(), "nod"), true, "setup: place 1 set aside with nod expiry")
	eq(CS.walkedTo(n2), true, "walkedTo is true while place 1 skip is active")

	w:advance(CS.K.NOD_SKIP + 10)
	eq(CS.walkedTo(n2), false, "walkedTo should be false after place 1 skip has expired")

	T.clean(w)
end)
end

-- 20261219-033438-H-Wuber-Net-ChannelSlots-lua
do
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR

local function slotWorld()
	local w = T.newWorld({ seed = 1 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

test("pitrickle rider falls back when saved heardLive is unusable", function()
	local w = slotWorld()
	local r = T.rider(w, TESTCHAR)
	local C = r.W.Mod("Net.Channels")
	local CS = r.W.Mod("Net.ChannelSlots")
	local first, second = C.Name(1), C.Name(2)
	ok(first and second, "setup: walk has two names")

	r.W.UI.Show("home")
	local ws = C.state()
	ws.heardLive = first
	ws.heardAt = nil

	local origUsable = C.usable
	C.usable = function(name)
		if name and name:lower() == first:lower() then return false end
		return origUsable and origUsable(name) or true
	end

	local plan = CS.plan()
	C.usable = origUsable

	ok(#plan >= 1, "rider gets a usable channel instead of an empty plan")
	eq(plan[1] and plan[1].name, second, "falls back to next usable walk name")
	T.clean(w)
end)

test("pitrickle rider falls back when HelperChannelHint is unusable", function()
	local w = slotWorld()
	local r = T.rider(w, TESTCHAR)
	local C = r.W.Mod("Net.Channels")
	local CS = r.W.Mod("Net.ChannelSlots")
	local first, second = C.Name(1), C.Name(2)
	ok(first and second, "setup: walk has two names")

	r.W.UI.Show("home")
	local ws = C.state()
	ws.heardLive = nil
	ws.heardAt = nil

	local origHint = r.W.HelperChannelHint
	local origUsable = C.usable
	r.W.HelperChannelHint = function() return first end
	C.usable = function(name)
		if name and name:lower() == first:lower() then return false end
		return origUsable and origUsable(name) or true
	end

	local plan = CS.plan()
	C.usable = origUsable
	r.W.HelperChannelHint = origHint

	ok(#plan >= 1, "rider gets a usable channel instead of an empty plan")
	eq(plan[1] and plan[1].name, second, "falls back to next usable walk name")
	T.clean(w)
end)
end
