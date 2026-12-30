-- Fix round 2.4, group c (ING-12): the empty Home's ring pulse.
-- Where the page had no room for its round disc, the rings in it were stopped and started again on every refresh: with each
-- letter typed in "Where to?" and about once a second while the page stood still. What nobody can see is
-- never started; when it is back it runs, started once. (3.0.0: the portal stands where the disc was.)
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function emptyHome(opts)
	local w = T.newWorld()
	opts = opts or {}
	opts.saved = { Wuber = { coach = false, tipsOn = false } }
	local r = T.rider(w, T.TESTCHAR, opts)
	w:advance(15)
	local W = r.W
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("home")
	w:advance(3)
	local s = W.UI.state.screens.home
	-- (3.0.0: the portal stands where the disc and its rings were, as large as the page's words leave it room, or not at all)
	local portal = s.parts.empty.portal
	local n = { starts = 0, was = portal.turningAt ~= nil }
	function n.wait(seconds) -- time goes on, and every start of its motion is counted
		for _ = 1, math.ceil(seconds / 0.1) do
			w:advance(0.1)
			local now = portal.turningAt ~= nil
			if now and not n.was then n.starts = n.starts + 1 end
			n.was = now
		end
	end
	return w, r, s, portal, n
end

-- types the word a letter at a time through the search box's own handler, a refresh after each
local function typeWord(n, s, word)
	for i = 1, #word do
		s.search.edit:SetText(word:sub(1, i))
		n.wait(0.6)
	end
end

test("fr c ING-12: the portal gave way to what the page has to say: hidden, it is not started again by a letter or a refresh", function()
	local w, r, s, portal, n = emptyHome()
	r:clickOn(s.parts.more.link)
	n.wait(1)
	ok(not H.visible(portal), "with More open the page has no room for it")
	eq(portal.turningAt, nil, "a portal nobody can see stands still")
	n.starts = 0
	n.wait(30)
	eq(n.starts, 0, "starts while the page stood still for 30 s")
	typeWord(n, s, "xqzwv")
	eq(n.starts, 0, "starts while five letters were typed")
	eq(portal.turningAt, nil, "still standing")
	T.clean(w)
end)

test("fr c ING-12: the portal is back: it turns, started once, and typing does not start it again", function()
	local w, r, s, portal, n = emptyHome()
	r:clickOn(s.parts.more.link)
	n.wait(1)
	n.starts = 0
	r:clickOn(s.parts.more.link)
	n.wait(1)
	ok(H.visible(portal), "the portal shows")
	ok(portal.turningAt ~= nil, "it turns")
	eq(n.starts, 1, "started once, when it came back")
	typeWord(n, s, "xqzwv")
	n.wait(30)
	eq(n.starts, 1, "no start while typing or standing still")
	ok(H.visible(portal) and portal.turningAt ~= nil, "still there, still turning")
	T.clean(w)
end)
