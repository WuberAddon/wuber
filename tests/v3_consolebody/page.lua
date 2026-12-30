-- Shared by the tests of the Drive tab's page (version 3). Not a test file.
-- local P = assert(loadfile("tests/v3_consolebody/page.lua"))(T)
local T = ...
local H = T.H
local P = { S = assert(loadfile("tests/v3_consolebody/scene.lua"))() }

-- a driver whose engine answers what d says (tests/v3_consolebody/scene.lua), with the Drive tab open
-- -> world, player, the page, redraw(). o: wide, locale
function P.page(d, o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", locale = o.locale })
	w:advance(10)
	a.wide = o.wide or nil
	a.W.db.coach = true
	a.W.UI.WindowWide(o.wide == true)
	P.S.data({ W = a.W, data = d or {} })
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	local function redraw()
		a.W.Driver.RefreshNow()
		w:advance(0.3)
	end
	redraw()
	return w, a, a.W.Driver.ui.console, redraw
end

function P.box(f)
	local s = f:GetEffectiveScale()
	return { l = f:GetLeft() * s, r = f:GetRight() * s, t = f:GetTop() * s, b = f:GetBottom() * s }
end

-- The list ends on a whole row (Theme.Forms, Snap), so some room under the last one stays empty. That is right only while the next row
-- does not fit in it, and while it is no taller than most. h: how tall the view is (a test may have set it). -> what is drawn of it
function P.ends(v, h, most, what)
	local s = v.scroll
	local own = rawget(s, "GetHeight")
	s.GetHeight = nil -- (what a test put there)
	local real = s:GetHeight()
	s.GetHeight = own
	local edge, y = h - (real - s.clip:GetHeight()), s.offset
	for _, r in ipairs(s:Rows() or {}) do
		if r.top >= y - 0.5 and r.bottom - y > edge + 0.5 then
			T.ok(r.bottom - y > h - 0.5, ("%s: the row at %.0f to %.0f fits into the %.0f left empty"):format(what, r.top - y, r.bottom - y, h - edge))
			break
		end
	end
	T.ok(h - edge <= most, ("%s: %.0f of %.0f stay empty under the last row (%d at most)"):format(what, h - edge, h, most))
	return edge
end

-- fn() with the shipped fonts' own widths, on as many lines as the words take (the harness's plain rule never wraps)
function P.realWidths(fn)
	local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics = TL
	TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = 1080 / 1082, "round", "round", 1
	TL.LF.installCaseModel()
	local went, err = pcall(fn)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
	TL.LF.removeCaseModel()
	if not went then error(err, 0) end
end

return P
