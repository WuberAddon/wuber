-- Red-team e: Reduce motion promises "nothing moves, grows, turns or repeats; what is left is a short fade in place".
-- The violet outline round a Coach tip's subject and the gold outline of a Spot both pulse on a looping animation.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function open()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1920, screenH = 1080 })
	T.settle(w)
	w:advance(5)
	r.W.db.reduceMotion = true
	r.W.Fire("SETTINGS", "reduceMotion")
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, r.W.UI
end

test("rt e: Reduce motion on, a Coach tip's outline does not pulse", function()
	local w, r, UI = open()
	r.W.db.coach = false
	UI.ReplayCoach()
	w:advance(2)
	local b = r.W.UI.state.coach
	ok(b and b:IsShown(), "control: a tip is showing")
	ok(b.ring:IsShown(), "control: its outline is showing")
	ok(not b.ring.ag:IsPlaying(), "the outline stands still (no looping animation) with Reduce motion on")
	T.clean(w)
end)

test("rt e: Reduce motion on, a Spot outline does not pulse", function()
	local w, r, UI = open()
	local Tips = r.W.Mod("UI.Tips")
	local target = r.W.UI.state.ui and r.W.UI.state.ui.gear or r.W.UI.state.gear
	ok(target and target:IsVisible(), "control: the cog is there to point at")
	ok(Tips.Spot(target, 3), "control: the spot shows")
	local ring
	for _, f in ipairs({ Tips.ring }) do ring = f end
	w:advance(0.5)
	local st = Tips.state or Tips.st
	ring = ring or (st and st.ring)
	ok(ring and ring.ag, "control: the ring exists")
	ok(not ring.ag:IsPlaying(), "the outline stands still with Reduce motion on")
	T.clean(w)
end)
