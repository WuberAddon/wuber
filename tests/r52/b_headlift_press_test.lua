local T = ...
local test = T.test
-- 2.4.2 audit #2: the sheet closes after the window's strata moved; the buttons follow the window
test("r52 B2: header buttons take the window's current strata when the last sheet closes", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local UI = c.W.UI
	UI.Toggle(true) w:advance(3)
	local K = c.W.Mod("UI.Kit")
	local btn = K.ui.close
	local win = K.ui.win
	UI.HeadAbove(true, "sheetA")
	assert(btn:GetFrameStrata() == "FULLSCREEN_DIALOG", "lifted")
	win:SetFrameStrata("FULLSCREEN_DIALOG")
	K.ui.strata = "FULLSCREEN_DIALOG"
	UI.HeadAbove(false, "sheetA")
	assert(btn:GetFrameStrata() == win:GetFrameStrata(), "close X strata " .. btn:GetFrameStrata() .. " window " .. win:GetFrameStrata())
	T.clean(w)
end)
-- guard: window strata unchanged, buttons return to it
test("r52 B2 guard: strata unchanged, buttons return to the window's", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local UI = c.W.UI
	UI.Toggle(true) w:advance(3)
	local K = c.W.Mod("UI.Kit")
	local btn, win = K.ui.close, K.ui.win
	local was = btn:GetFrameStrata()
	UI.HeadAbove(true, "s") UI.HeadAbove(false, "s")
	assert(btn:GetFrameStrata() == was and was == win:GetFrameStrata(), "back to " .. was .. ", is " .. btn:GetFrameStrata())
	T.clean(w)
end)
-- 2.9.20: every sheet over the whole window (T.Sheet opts.head), shut the ways a player shuts it. Each click raises Wuber (clickRaises); the
-- header's buttons went back to the level they once had and lay under the page, gone until the next /reload
test("r52 B2: after a report, the feedback or a raincheck the header's buttons and the page's back arrow are all there", function()
	for _, from in ipairs({ "open", "shut", "settings", "feedback", "raincheck" }) do for _, how in ipairs({ "x", "text, x", "escape" }) do
		if not (from == "raincheck" and how == "text, x") then -- (nothing to copy there)
			local w = T.newWorld({ clickRaises = true })
			local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
			w:advance(15)
			local W, UI, what = c.W, c.W.UI, from .. ", " .. how
			local ui = W.Mod("UI.Kit").ui
			UI.Toggle(true) w:advance(3)
			local f
			if from == "shut" then UI.Toggle(false) w:advance(1) end
			if from == "settings" then UI.OpenSettings() w:advance(1) UI.Bug.Open()
			elseif from == "feedback" then UI.Bug.OpenFeedback() f = UI.Bug.feedbackFrame
			elseif from == "raincheck" then
				W.Raincheck.Mine = function() return { { id = "rc1", state = "offered", driver = "Anita Lift", cover = 5000, expires = W.Now() + 86400 } } end
				f = UI.RaincheckOffer()
			else c:slash("/wuber netreport") end
			f = f or UI.Bug.frame
			w:advance(1)
			assert(f and f.open, what .. ": control: the sheet is up")
			local level = ui.win:GetFrameLevel()
			if how == "text, x" then c:clickOn((from == "feedback" and f.note or f.copy).edit) w:advance(0.3) end
			if how == "escape" then
				c:clickOn(f.title) w:advance(0.3)
				c.env.CloseSpecialWindows()
			else c:clickOn(f.close) end
			w:advance(2)
			assert(ui.win:GetFrameLevel() > level, what .. ": control: the click raised Wuber")
			assert(not f:IsShown() and ui.win:IsShown(), what .. ": control: the sheet is shut, Wuber is up")
			local list = { x = ui.close, ["fold button"] = not ui.coaching and ui.phone.fold or nil } -- (the first steps are read folded: no such button)
			if from == "settings" then list["back arrow"] = W.Mod("UI.Settings.Rows").st.back else list.cog = ui.gear end
			for name, b in pairs(list) do
				assert(b:IsVisible() and c:topAt(b) == b, what .. ": the " .. name .. " is gone: level " .. b:GetFrameLevel() .. ", window " .. ui.win:GetFrameLevel())
			end
			T.clean(w)
		end
	end end
end)
-- a sheet over the whole window that is not in the test above must be put there
test("r52 B2 guard: the sheets over the whole window are the ones that are looked at", function()
	local dir, found = T.H.ADDONS.Wuber, {}
	for file in io.lines(dir .. "/Wuber.toc") do
		file = file:gsub("%s+$", ""):gsub("\\", "/")
		local fh = file:find("^[^#].*%.lua$") and io.open(dir .. "/" .. file)
		if fh then
			for line in fh:lines() do
				if line:find("T.Sheet(", 1, true) and line:find("head =", 1, true) then found[#found + 1] = file:match("[^/]+$") end
			end
			fh:close()
		end
	end
	assert(table.concat(found, " ") == "Moments.lua Bug.lua Bug.lua", "sheets with opts.head: " .. table.concat(found, " "))
end)
-- promise #4: every close X keeps its pressed fill (the cards called T.Press(x) with no opts and wiped it)
test("r52 B4: the What's New card's close X shows its pressed fill", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local x = c.W.Mod("UI.WhatsNew").Card().close
	assert(x, "control: it has a close X")
	assert(x.wuberPress and x.wuberPress.fill, "the close X lost its pressed fill")
	T.clean(w)
end)
-- guard: the T.Press contract itself (the in-flight card's X is the same sheet round button, pressed again with no options)
test("r52 B4: a round button pressed again with no options keeps its fill; explicit options still replace", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local Th = c.W.Theme
	local b = Th.RoundButton(c.env.UIParent, "close", 28, "card")
	local fill = b.wuberPress and b.wuberPress.fill
	assert(fill, "control: a round button has a fill")
	Th.Press(b)
	assert(b.wuberPress.fill == fill, "T.Press(b) with no options wiped the fill")
	Th.Press(b, { fill = fill, pressed = "line" })
	assert(b.wuberPress.pressed == "line", "guard: explicit options still replace")
	T.clean(w)
end)
