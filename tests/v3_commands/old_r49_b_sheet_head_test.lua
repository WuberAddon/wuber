-- Cases taken out of tests/r49/r49_b_sheet_head_test.lua when version 3 was split up: they look at the screens of the part "commands" and nothing else,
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

for _, wide in ipairs({ false, true }) do
	local what = wide and "unfolded" or "folded"
	test("r49 b: Report a bug up, " .. what .. ": the dim is full height and the header buttons are above it", function()
		local w, c, W, UI = setup(wide)
		UI.Bug.Open()
		w:advance(1)
		ok(UI.Bug.Shown(), "the sheet is up")
		dimTopIsWindowTop(UI, UI.Bug.frame, what)
		allAbove(w, c, UI, what .. " with the bug sheet")
		eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
		T.clean(w)
	end)
end

-- the neighbouring path: with the sheet closed the header buttons are where the window made them (strata HIGH, the window's own),
-- so a game dialog over the window still covers them
-- guard: the header's own strata when no sheet is up, kept by the fix
test("r49 b: sheet closed (before and after): the header buttons stay in the window's strata", function()
	local w, c, W, UI = setup(false)
	local ui = UI.state
	local want = ui.win:GetFrameStrata()
	for _, e in ipairs(headButtons(UI)) do eq(e[2]:GetFrameStrata(), want, "before: the " .. e[1]) end
	UI.Bug.Open()
	w:advance(1)
	UI.Bug.Close()
	w:advance(2)
	ok(not UI.Bug.Shown(), "the sheet is shut")
	for _, e in ipairs(headButtons(UI)) do
		eq(e[2]:GetFrameStrata(), want, "after: the " .. e[1] .. " is back in the window's strata")
	end
	-- and a click on the x with no sheet still hides Wuber
	ui.close:Click()
	w:advance(1)
	ok(not ui.win:IsShown(), "the x closes the window")
	T.clean(w)
end)

-- the buttons stay clickable with the sheet up: the x hides Wuber, the sheet with it
-- guard: the x already closed Wuber with the sheet up (the dim's header strip took no mouse); it must still, now that the x is lifted over the dim
test("r49 b: the x pressed with the bug sheet up closes Wuber and the sheet", function()
	local w, c, W, UI = setup(false)
	UI.Bug.Open()
	w:advance(1)
	local ui = UI.state
	ui.close:Click()
	w:advance(2)
	ok(not ui.win:IsShown(), "the window is hidden")
	ok(not UI.Bug.Shown(), "the sheet is gone with it")
	-- the window comes back: the buttons are over the dim exactly while the sheet shows, in the window's strata otherwise
	UI.Toggle(true)
	w:advance(2)
	local up = ui.close:GetFrameStrata() ~= ui.win:GetFrameStrata()
	eq(up, UI.Bug.Shown(), "the x is lifted exactly while the sheet shows")
	UI.Bug.Close()
	w:advance(2)
	eq(ui.close:GetFrameStrata(), ui.win:GetFrameStrata(), "the sheet shut: the x is back in the window's strata")
	T.clean(w)
end)

-- the words of the Report a bug sheet are never cut ("..."), whichever width the window has when they are laid out: open it
-- unfolded and fold the window under it (the fold button now stands over the dim), and the other way round; the boxes under
-- the words never start inside them
local function howWhole(c, f, what)
	local last
	for _, k in ipairs({ "step1", "step2" }) do
		local tr = H.truncation(f[k], true)
		ok(tr == nil, what .. ": " .. k .. " ends whole (" .. tostring(tr and (tr.lines .. " lines, room for " .. tostring(tr.max))) .. ")")
		local r = H.rect(f[k])
		ok(not last or r.b + r.h <= last.b + 0.5, what .. ": " .. k .. " starts under the line before")
		last = r
	end
	local box = H.rect(f.copy)
	ok(box.b + box.h <= last.b + 0.5, what .. ": the box starts under the words")
end
for _, startWide in ipairs({ true, false }) do
	test("r49 b: the sheet's words stay whole when the window " .. (startWide and "folds" or "unfolds") .. " under it", function()
		local w, c, W, UI = setup(startWide)
		UI.Bug.Open()
		w:advance(1)
		local f = UI.Bug.frame
		howWhole(c, f, "first width")
		c.wide = not startWide
		W.db.fold = startWide and { v = 1, pages = {}, narrow = true } or nil
		UI.Fold.Apply()
		w:advance(3)
		ok(UI.Bug.Shown(), "the sheet is still up")
		howWhole(c, f, "after the fold change")
		eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
		T.clean(w)
	end)
end

-- the secure Request and Share overlays (UI.Secure) stand over their pills outside the window, with no art of their own. While a
-- modal sheet is up they lie under its dim and card: the player sees only the dimmed pill, and a click there goes to the sheet
-- (its dim or its own button), never to the overlay. That is the sheet's job (it is modal), so the layout rule treats them as page.
-- guard: the overlays were already under the sheet (they sit at FULLSCREEN_DIALOG level 120 to 200, the sheet's holder at 400)
test("r49 b: a secure overlay over its pill takes no click while the bug sheet is up", function()
	local w, c, W, UI = setup(false)
	local win = UI.state.win
	for _, name in ipairs({ "WuberRequestButton", "WuberShareButton" }) do
		local b = c.env[name] or (c.env._G and c.env._G[name])
		ok(b, name .. " exists")
		if b then
			b:ClearAllPoints()
			b:SetPoint("CENTER", win, "CENTER", 0, 0)
			b:SetSize(120, 30)
			b:SetFrameLevel(150)
			b:Show()
			UI.Bug.Open()
			w:advance(1)
			local r = H.rect(b)
			local hit = c:frameAt(r.l + r.w / 2, r.b + r.h / 2)
			ok(hit ~= b, name .. ": the click at its centre goes to " .. tostring(hit) .. ", not to the overlay")
			UI.Bug.Close()
			w:advance(2)
			b:Hide()
		end
	end
	T.clean(w)
end)
