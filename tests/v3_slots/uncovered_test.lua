-- (3.0.0) What lies over an invisible button goes away: for half a second a click there was meant for what is gone, a double click on its
-- cross for one. It posts nothing in a public channel, whispers nobody and shares nothing; after that one click works. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/lib/click_scenes.lua"))(T)

-- the middle of the part of it that is on the screen (a list may cut it off)
local function middle(f)
	local r = H.rect(f)
	local l, b, right, top, p = r.l, r.b, r.l + r.w, r.b + r.h, f:GetParent()
	while p do
		if p:GetObjectType() == "ScrollFrame" or p.DoesClipChildren and p:DoesClipChildren() then
			local v = H.rect(p)
			l, b, right, top = math.max(l, v.l), math.max(b, v.b), math.min(right, v.l + v.w), math.min(top, v.b + v.h)
		end
		p = p:GetParent()
	end
	ok(right - l > 4 and top - b > 4, "control: it is on the screen")
	return (l + right) / 2, (b + top) / 2
end
local function posts(w) return #(w.chatPosts or {}) end
-- The sheet over the button goes away (as its cross does it), the click falls so many seconds later. The sheet is gone after about 0.2.
local LATE = { 0.02, 0.1, 0.16, 0.22, 0.3, 0.45, 0.6 }

-- open, close: of what lies over `pill`; count: what a click meant for the button does, counted. Returns whether it lay over the button: a
-- small card beside it is only in the way while it is there (a click on the button after that was meant for the button).
local function nothing(w, c, pill, name, open, close, count, late)
	local x, y = middle(pill)
	local over
	for _, after in ipairs(late or LATE) do
		open()
		w:advance(1)
		over = c.W.UI.Covered(pill)
		if not over and after > 0.15 then
			close()
			w:advance(1)
			break
		end
		local before = count()
		close()
		c.W.UI.SyncSecure() -- (a redraw falls in that moment: any message brings one)
		w:advance(after)
		c:clickAt(x, y)
		w:advance(0.3)
		eq(count(), before, ("%s: a click %.2f s after it began to go did what the button under it does"):format(name, after))
		w:advance(1)
	end
	return over
end

test("v3 slots uncovered: the Mage's advert: no sheet that has just gone lets a click post in the public channel; a second later one click posts", function()
	local w, m = C.mage({})
	local function count() return posts(w) end
	local pill
	local lay = 0
	for _, s in ipairs(C.anywhere(m)) do
		if s[1] ~= "Settings" then
			pill = m.W.Eats.AdvertTarget()
			ok(pill, s[1] .. ": the advert is drawn")
			if nothing(w, m, pill, s[1], s[2], s[3], count) then lay = lay + 1 end
		end
	end
	ok(lay >= 4, "control: the sheets lay over the button: " .. lay)
	ok(H.visible(m.env.WuberEatsAdvertButton), "the invisible button is back")
	eq(count(), 0, "nothing was posted yet")
	m:clickAt(middle(pill))
	w:advance(0.5)
	eq(count(), 1, "one click posts it")
	T.clean(w)
end)

for _, open in ipairs({ true, false }) do
	local what = open and "Advertise" or "Open, which posts the advert too"
	test("v3 slots uncovered: the driver's " .. what .. ": no sheet of the Drive tab that has just gone lets a click post; a second later one click posts", function()
		local w, d, v = C.drive({}, open)
		local W, pill = d.W, open and v.advert or v.open
		local button = open and d.env.WuberAdvertButton or d.env.WuberGoButton
		ok(H.visible(button), "control: the invisible button is up")
		for _, name in ipairs({ "sheet", "menu" }) do
			local over = nothing(w, d, pill, name, function()
				if not open and W.Drive.IsOpen() then W.Drive.SetOpen(false) w:advance(0.5) end -- (the drawn button opens without a line)
				ok(W.Driver.ShowScreen(name), name .. " opens")
			end, function() W.Driver.ui.sheets[name].frame:Close(nil, true) end, function() return posts(w) end)
			ok(over, "control: " .. name .. " lay over the button")
		end
		if not open and W.Drive.IsOpen() then W.Drive.SetOpen(false) end
		w:advance(1.5)
		ok(H.visible(button), "the invisible button is back")
		d:clickAt(middle(pill))
		w:advance(0.5)
		eq(posts(w), 1, "one click posts it")
		T.clean(w)
	end)
end

-- The same for every other invisible button, out of a fight. Cancel ends the ride and whispers the driver: it waits for a fifth of a second
-- after the sheet is gone (as Request does: tests/v3_slots_request/uncovered_test.lua), the others for half a second.
local O = dofile(T.dir .. "/lib/overlays.lua")
local OWN = { WuberRequestButton = true, WuberEatsAdvertButton = true, WuberGoButton = true, WuberAdvertButton = true } -- (their own tests)
local SOON = { 0.02, 0.1, 0.16, 0.22, 0.3 }
local function through(scene, name, fight)
	local lay, clicked = 0, nil
	for i, sheet in ipairs({ "Report a bug", "Send feedback", "Improve Wuber", "Network report" }) do
		do
			-- (a new scene for each: a ride that waits too long ends by itself)
			local S = scene[2]({})
			local w, c = S.w, S.c
			if fight then
				w:enterCombat(c)
				w:advance(1)
			end
			local s = C.anywhere(c)[i]
			eq(s[1], sheet, "control: the sheet")
			if nothing(w, c, S.pill, sheet, s[2], s[3], function() return C.state(S) end, name == "WuberCancelButton" and SOON or nil) then lay = lay + 1 end
			local before = C.state(S)
			c:clickAt(middle(S.pill))
			w:advance(0.5)
			ok(C.state(S) ~= before, sheet .. ": a second later one click works")
			if fight then
				w:leaveCombat(c)
				w:advance(0.5)
			end
			if name == "WuberScrollHopButton" then w.violations = {} end -- (the pretended game knows no "/use item:")
			T.clean(w)
		end
	end
	ok(lay >= 4, "control: the sheets lay over the button: " .. lay)
end
for _, name in ipairs(O.NAMES) do
	for _, scene in ipairs(OWN[name] and {} or C.BUTTONS[name]) do
		test("v3 slots uncovered: " .. scene[1] .. ": no sheet that has just gone lets a click through; a second later one click works", function() through(scene, name) end)
		if name == "WuberCancelButton" then
			test("v3 slots uncovered: " .. scene[1] .. ", in a fight: no sheet that has just gone lets a click through; a second later one click works", function() through(scene, name, true) end)
		end
	end
end
