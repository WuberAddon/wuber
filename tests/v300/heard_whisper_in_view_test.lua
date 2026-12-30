-- The sellers heard in chat, a list longer than its view: the Whisper button that can be used is one the player sees, also while the mouse
-- has not moved since the list did.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local C = assert(loadfile(T.dir .. "/lib/click_scenes.lua"))(T)

test("v300 heard whisper: the first seller scrolled away: the first one in view has the button", function()
	local w, c, s = C.heard({ sellers = C.SIX_SELLERS })
	local target = c.W.UI.HeardBlock.Target
	c:moveMouse(1, 1)
	for _ = 1, 12 do
		local r, v = H.rect(s.heardPool[1].button), H.rect(s.clip)
		if r.b > v.b + v.h then break end
		c:wheelOn(s.clip, -1) c:moveMouse(1, 1) w:advance(1.5)
	end
	local r, v = H.rect(s.heardPool[1].button), H.rect(s.clip)
	ok(r.b > v.b + v.h, "control: the first is out of sight")
	local b, key = target()
	ok(b, "somebody can be whispered to")
	local at = H.rect(b)
	ok(at.b < v.b + v.h and at.b + at.h > v.b, "and it is one that is seen: " .. tostring(key))
	T.clean(w)
end)
