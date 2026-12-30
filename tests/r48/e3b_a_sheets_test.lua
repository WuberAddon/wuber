-- Event 3b, group A: E3b-01 (the Report a bug and Send feedback sheets dim the whole page, the header zone too, so no
-- page row is cut by the sheet's edge, and the header's buttons stay usable) and the sheet half of E3b-09 (the two
-- sheets rest on the phone's foot while the tab bar is away, the live ride page, and on the tab bar otherwise).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function near(a, b) return math.abs(a - b) <= 0.6 end

local function open()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1024, screenH = 768 })
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, r.W.UI.state, r.W.UI
end

local function ride(r, w, st)
	r.W.ride = { id = "e3ba", driver = "Bea Jones", driverKey = "bea jones", dest = "Undercity", price = 5000, state = st,
		at = r.env.GetTime(), service = "Bea's Rides" }
	r.W.Fire("RIDE")
	r.W.UI.RefreshNow()
	w:advance(2)
end

-- every shown frame of the sheet that takes the mouse at the point (x, y)
local function catchers(f, x, y, out, seen)
	out, seen = out or {}, seen or {}
	if seen[f] then return out end
	seen[f] = true
	if f.IsShown and f:IsShown() then
		local rc = H.rect(f)
		if f.IsMouseEnabled and f:IsMouseEnabled() and rc.l <= x and x <= rc.l + rc.w and rc.b <= y and y <= rc.b + rc.h then
			out[#out + 1] = f
		end
		for _, c in ipairs({ f:GetChildren() }) do catchers(c, x, y, out, seen) end
	end
	return out
end

local function check(what, sh, ui, UI)
	local win = ui.win
	local wr, dr, cr = H.rect(win), H.rect(sh.dim), H.rect(sh.card)
	ok(H.visible(sh.card), what .. ": the sheet shows")
	-- E3b-01: the dim reaches the window's top, so no page row between the header and the sheet is left clear or cut
	ok(near(dr.b + dr.h, wr.b + wr.h), what .. (": the dim reaches the window's top (dim top %.1f, window top %.1f)"):format(dr.b + dr.h, wr.b + wr.h))
	-- E3b-01 / E1-07: the header's x still takes the click (nothing of the sheet catches the mouse over it)
	local xr = H.rect(ui.close)
	local hits = catchers(sh, xr.l + xr.w / 2, xr.b + xr.h / 2)
	eq(#hits, 0, what .. ": nothing of the sheet takes the mouse over the window's x")
	ok(H.visible(ui.close), what .. ": the window's x shows")
	-- E3b-09: the sheet rests on the phone's foot while the bar is away, on the tab bar otherwise
	if UI.TabsHidden() then
		ok(near(cr.b, wr.b), what .. (": the bar is away: the sheet rests on the foot (card bottom %.1f, window bottom %.1f)"):format(cr.b, wr.b))
	else
		local tb = H.rect(ui.tabbar)
		ok(near(cr.b, tb.b + tb.h), what .. (": the sheet rests on the tab bar (card bottom %.1f, bar top %.1f)"):format(cr.b, tb.b + tb.h))
	end
end

test("e3b-a: Report a bug dims the page to the window's top, keeps the header's x free and rests on the tab bar (Home)", function()
	local w, r, ui, UI = open()
	ok(not UI.TabsHidden(), "Home: the tab bar shows")
	ok(UI.Bug.Open(), "the report opens")
	w:advance(1)
	check("Home", UI.Bug.frame, ui, UI)
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("e3b-a: Report a bug on the live ride page rests on the phone's foot, not 56 above it", function()
	local w, r, ui, UI = open()
	ride(r, w, "summoning")
	eq(ui.screen, "found", "the ride page")
	ok(UI.TabsHidden(), "the tab bar is away")
	ok(UI.Bug.Open(), "the report opens")
	w:advance(1)
	check("ride page", UI.Bug.frame, ui, UI)
	-- the sheet is the whole height from under the header zone down to the foot
	local cr, wr = H.rect(UI.Bug.frame.card), H.rect(ui.win)
	local k = wr.h / ui.win:GetHeight() -- the rects are on the screen; the header zone is in the window's own units
	ok(near(cr.b + cr.h, wr.b + wr.h - UI.HEAD_H * k), ("the report's top sits at the header zone's foot (card top %.1f, window top %.1f, head %s)"):format(cr.b + cr.h, wr.b + wr.h, tostring(UI.HEAD_H)))
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- (3.0.0) with drivers online the list under the sheet is full down to its last row, the Stowaways: their words lie behind the sheet's
-- buttons, and none of them may take a click there
test("e3b-a: over a list of drivers every click on the feedback sheet and its dim meets the sheet, never a row behind it", function()
	local w, r, ui = open()
	-- (3.0.0: the rows are lower, so it takes nine to reach down behind the sheet's buttons)
	for i, name in ipairs({ "Mia Runner", "Bob Stone", "Ivy Moss", "Nia Walker", "Ada Finch", "Una Fell", "Sam Oak", "Vex Hollow", "Zoe Reed" }) do
		r.W.drivers[name:lower()] = { name = name, key = name:lower(), dest = "Undercity", price = 10000 + i * 1000, state = "open", team = 3, heard = r.env.GetTime(), ver = r.W.VERSION }
	end
	r.W.Fire("DRIVERS")
	r.W.UI.RefreshNow()
	w:advance(1)
	local behind = {}
	local function rows(f)
		for _, c in ipairs({ f:GetChildren() }) do
			if c:IsVisible() and c:IsMouseEnabled() and c:GetObjectType() == "Button" and H.rect(c) then behind[#behind + 1] = c end
			rows(c)
		end
	end
	-- (the scrolled list with its drivers; the header's own buttons stay free on purpose)
	local list = ui.cards["mia runner"]
	while not (list.DoesClipChildren and list:DoesClipChildren()) do list = list:GetParent() end
	rows(list)
	ok(#behind >= 4, "the page has rows to click: " .. #behind)
	r.W.UI.Bug.OpenFeedback()
	w:advance(1)
	local f = r.W.UI.Bug.feedbackFrame
	ok(f and H.visible(f.card), "the sheet is up")
	local function ours(o) while o do if o == f or o == f.dim or o == f.card then return true end o = o:GetParent() end return false end
	local dim, met, words = H.rect(f.dim), 0, 0
	for _, row in ipairs(behind) do
		if row:IsVisible() then
			local rc = H.rect(row)
			for a = 1, 9 do
				for b = 1, 3 do
					local x, y = rc.l + rc.w * a / 10, rc.b + rc.h * b / 4
					if x > dim.l and x < dim.l + dim.w and y > dim.b and y < dim.b + dim.h then
						local top = r:frameAt(x, y)
						ok(top and ours(top), "a click at " .. a .. "," .. b .. " of a row meets the sheet, not " .. tostring(top and top:GetName() or top))
						met = met + 1
					end
				end
			end
			local c = H.rect(f.send)
			if c.b < rc.b + rc.h and rc.b < c.b + c.h then words = words + 1 end
		end
	end
	ok(met >= 60, "points looked at: " .. met)
	ok(words >= 1, "a row lies behind Send")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)
