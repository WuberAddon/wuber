local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v292 pi Stow.Games: address swap pause and resume clears swapping", function()
	local w = T.newWorld()
	local c = T.rider(w)
	local g = c.W.Stow.NewGame("address", "rare", 21)
	for _ = 1, 400 do
		g:tick(0.05)
		if g.phase == "swap" then break end
	end
	eq(g.phase, "swap", "reached swap phase")
	ok(g.swapping ~= nil, "swapping is set during swap")
	g:pause()
	g:resume()
	eq(g.phase, "wait", "resume restarts the sequence")
	eq(g.swapping, nil, "swapping is cleared on resume")
	for _ = 1, 400 do
		g:tick(0.05)
		if g.phase == "listen" then break end
	end
	eq(g.phase, "listen", "reaches listen phase")
	eq(g.swapping, nil, "swapping is nil when listening")
	T.clean(w)
end)
