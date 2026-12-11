-- Layout scene for 2.6.4 step 05d: the quiet toast "Mia needs a clicker. [Click for her]".
-- Installed by tests/layout/extra_screens.lua (X.install calls this file's install), so it works alone
-- (--screen clicker_toast) and inside a whole sweep.
-- Returns install(L, W): adds the screen, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	local base
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "home" then base = s end end
	if not (base and type(base.run) == "function" and type(W.UI) == "table" and type(W.UI.Toast) == "function") then return added end
	local realToast = W.UI.Toast
	local up = {}
	local function drop()
		for _, t in ipairs(up) do
			local click = t.GetScript and t:GetScript("OnClick") -- direct-click: layout shot cleanup dismisses the toast after shooting
			if click and t:IsShown() then pcall(click, t, "LeftButton", false) end
		end
		up = {}
	end
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "clicker_toast", side = "rider", unfold = true,
		title = "Rider home: Mia needs a clicker toast with Click for her button",
		run = function(w)
			local ok = base.run(w)
			if w.UI and w.UI.state and w.UI.state.phone and w.UI.state.phone.Show then w.UI.state.phone:Show() end
			return ok
		end,
		-- (post runs once the page has settled, after the tour set the fold and the sizes: the toast is placed against the phone as it stands)
		post = function(w)
			local sunk = w.UI.Toast
			w.UI.Toast = realToast
			local t = realToast(w.Lf("%s needs a clicker.", "Mia"), "ask", function() end, nil,
				{ label = w.L["Click for her"], fn = function() end })
			w.UI.Toast = sunk
			if type(t) ~= "table" then return "the clicker toast did not show" end
			up[#up + 1] = t
			return true
		end,
		afterShot = drop }
	added[#added + 1] = "clicker_toast"
	return added
end

return X
