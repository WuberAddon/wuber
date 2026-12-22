-- Layout scene for 2.6.4 step 09a: the Send feedback sheet over Help (with the status line shown after Send).
-- Installed by tests/layout/extra_screens.lua so it works alone (--screen feedback_sheet) and in a sweep.
local X = {}

function X.install(L, W)
	local added = {}
	local base
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "help_bug" then base = s break end end
	local okb, Bug = pcall(function() return W.UI and W.UI.Bug end)
	if not (base and type(base.run) == "function" and okb and type(Bug) == "table" and type(Bug.OpenFeedback) == "function") then
		return added
	end
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "feedback_sheet",
		side = base.side,
		unfold = base.unfold,
		title = "Send feedback sheet over Help with the sent confirmation shown",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			if w.UI and type(w.UI.CloseHelp) == "function" then pcall(w.UI.CloseHelp, true) end
			if w.UI and type(w.UI.CloseSettings) == "function" then pcall(w.UI.CloseSettings, true) end
			if w.UI and type(w.UI.OpenHelp) == "function" then w.UI.OpenHelp("home") end
			if w.UI and type(w.UI.ScrollHelp) == "function" then w.UI.ScrollHelp(-60) end
			local B = w.UI.Bug
			if type(B) ~= "table" or type(B.OpenFeedback) ~= "function" then return "W.UI.Bug.OpenFeedback is missing" end
			B.OpenFeedback()
			local f = B.feedbackFrame
			-- the line comes with a real Send: typed as a player does, then the button
			f.note.edit:SetText("A sound when a driver is near.")
			f.note.edit:GetScript("OnTextChanged")(f.note.edit, true)
			f.send:Click() -- direct-click: a layout scene has no player; tests/v3_commands/sheets_test.lua clicks Send through the hit test
			return true
		end,
		hide = function()
			local B = W.UI and W.UI.Bug
			if type(B) == "table" and type(B.CloseFeedback) == "function" then pcall(B.CloseFeedback, true) end
			if W.UI and type(W.UI.CloseHelp) == "function" then pcall(W.UI.CloseHelp, true) end
			if type(base.hide) == "function" then pcall(base.hide) end
		end,
	}
	added[#added + 1] = "feedback_sheet"
	return added
end

return X
