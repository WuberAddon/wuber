-- Red-team e: the game window shrinks during a fight; once the fight ends the open window must be refitted.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("rt e: the game window shrinks in a fight; after the fight the window has the size the screen holds", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1920, screenH = 1080 })
	T.settle(w)
	w:advance(5)
	local UI = r.W.UI
	UI.Toggle(true)
	w:advance(3)
	w:enterCombat(r)
	T.H.state[r.env.UIParent].w, T.H.state[r.env.UIParent].h = 1280, 720
	r:fire("DISPLAY_SIZE_CHANGED")
	w:advance(2)
	w:leaveCombat(r)
	w:advance(3)
	ok(UI.IsShown(), "control: Wuber is still open")
	local want, have = UI.WantedScale(), r.env.WuberFrame:GetScale()
	ok(math.abs(have - want) < 0.001, ("after the fight: scale %.2f, the screen holds %.2f"):format(have, want))
	T.clean(w)
end)
