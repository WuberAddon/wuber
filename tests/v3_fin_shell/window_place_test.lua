-- The window's place on the screen: dragged, given another size, shut in the middle of a drag, opened again. And the Wide button, which
-- is only there where a click on it does something.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function kit(c) return c.W.Mod("UI.Kit").ui end
-- where the window's top left corner is on the screen
local function corner(c)
	local win, U = kit(c).win, c.env.UIParent
	local k = win:GetEffectiveScale() / U:GetEffectiveScale()
	return win:GetLeft() * k, win:GetTop() * k
end
local function near(ax, ay, bx, by, why)
	ok(math.abs(ax - bx) <= 1.5 and math.abs(ay - by) <= 1.5, ("%s: %.1f %.1f instead of %.1f %.1f"):format(why, ax, ay, bx, by))
end
local function open()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w:advance(3)
	return r, w
end
local function again(r, w)
	r.W.UI.Toggle(false)
	w:advance(1)
	r.W.UI.Toggle(true)
	w:advance(2)
end

test("another size: the window stays where the player put it, and opens there again", function()
	local r, w = open()
	r:drag(kit(r).top, 200, 40)
	w:advance(1)
	local x, y = corner(r)
	for _, size in ipairs({ "small", "medium", "large", "small" }) do
		r.W.UI.SetSize(size)
		w:advance(1)
		local x1, y1 = corner(r)
		near(x1, y1, x, y, size)
		again(r, w)
		x1, y1 = corner(r)
		near(x1, y1, x, y, size .. ", opened again")
	end
end)

test("a window that nobody moved keeps no place of its own when its size changes", function()
	local r, w = open()
	eq(r.W.db.pos, nil)
	r.W.UI.SetSize("small")
	w:advance(1)
	eq(r.W.db.pos, nil)
end)

test("Reset and its Undo bring the old place and size back as they were", function()
	local r, w = open()
	r.W.UI.SetSize("large")
	r:drag(kit(r).top, -200, 40)
	w:advance(1)
	local x, y = corner(r)
	local p = r.W.db.pos
	-- what Settings does: both forgotten, then both put back and the window laid out at its size before it is placed
	local pos, scale = r.W.db.pos, r.W.db.scale
	r.W.db.pos, r.W.db.scale = nil, nil
	r.W.Fire("SETTINGS", "scale")
	r.W.UI.PlaceWindow()
	w:advance(1)
	r.W.db.pos, r.W.db.scale = pos, scale
	r.W.Fire("SETTINGS", "scale")
	r.W.UI.PlaceWindow()
	w:advance(1)
	eq(r.W.db.pos, p)
	local x1, y1 = corner(r)
	near(x1, y1, x, y, "after the Undo")
end)

test("shut while it is being dragged: it opens again where it was let go", function()
	local r, w = open()
	local ui = kit(r)
	r:drag(ui.top, 100, 0)
	w:advance(1)
	ui.top:GetScript("OnDragStart")(ui.top, "LeftButton")
	local x, y = corner(r)
	ui.win:ClearAllPoints()
	ui.win:SetPoint("TOPLEFT", r.env.UIParent, "BOTTOMLEFT", x - 150, y - 30)
	r.W.UI.Toggle(false)
	w:advance(1)
	eq(ui.moving, false)
	r.W.UI.Toggle(true)
	w:advance(2)
	local x1, y1 = corner(r)
	near(x1, y1, x - 150, y - 30, "opened again")
end)

test("no Wide button on a page that has no wide side, also when the first look at it cut the opening short", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	r.W.db.coach = true
	local UI, ui = r.W.UI, kit(r)
	UI.Toggle(true)
	UI.SelectTab("Eats")
	w:advance(3)
	eq(UI.Fold.Page(), nil)
	local b = ui.phone.fold
	ok(b, "the button is there to be asked")
	ok(not b:IsVisible(), "Eats has no wide side")
end)
