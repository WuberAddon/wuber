-- Cases taken out of tests/r49/r49_b_sheet_head_test.lua when version 3 was split up: they look at the screens of the part "moments" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Top = dofile(H.root .. "/tests/lib/topmost.lua")

local function setup(wide)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local W, UI = c.W, c.W.UI
	UI.Toggle(true)
	w:advance(3)
	c.wide = wide
	W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
	UI.Fold.Apply()
	w:advance(2)
	return w, c, W, UI
end

local function headButtons(UI)
	local ui = UI.state
	local list = { { "x", ui.close }, { "cog", ui.gear } }
	if ui.phone and ui.phone.fold then list[#list + 1] = { "fold", ui.phone.fold } end
	return list
end

-- the window's own frames (strata HIGH, a bezel drawn over the header with no mouse) are not the question: the sheet's frames are
local function allAbove(w, c, UI, what)
	local n = 0
	local ignore = {}
	for _, f in ipairs(c.frames) do
		if f.GetFrameStrata and f:GetFrameStrata() == UI.state.win:GetFrameStrata() then ignore[f] = true end
	end
	for _, e in ipairs(headButtons(UI)) do
		local b = e[2]
		if b and b:IsShown() then
			n = n + 1
			local res = Top.checkButton(H, c, b, { ignore = ignore })
			ok(res.ok, what .. ": the " .. e[1] .. " is drawn over the dim and everything else: " .. tostring(res.reason))
		end
	end
	ok(n >= 2, what .. ": the x and one more header button showed (" .. n .. ")")
end

local function dimTopIsWindowTop(UI, sheet, what)
	local win = UI.state.win
	local wr, dr = H.rect(win), H.rect(sheet.dim)
	ok(math.abs((dr.b + dr.h) - (wr.b + wr.h)) < 1, what .. ": the dim reaches the window's top")
	local tb = H.rect(UI.state.tabbar)
	ok(math.abs(dr.b - (tb.b + tb.h)) < 1, what .. ": the dim ends on the tab bar")
end

test("r49 b: the raincheck sheet up: the dim is full height and the header buttons are above it", function()
	local w, c, W, UI = setup(false)
	W.Raincheck.Mine = function()
		return { { id = "rc1", state = "offered", driver = "Anita Lift", cover = 5000, expires = os.time() + 6 * 86400 } }
	end
	local f = UI.RaincheckOffer()
	w:advance(1)
	ok(f and H.visible(f), "the offer shows")
	dimTopIsWindowTop(UI, f, "raincheck")
	allAbove(w, c, UI, "with the raincheck sheet")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)
