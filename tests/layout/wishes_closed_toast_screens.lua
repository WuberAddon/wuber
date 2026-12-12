-- Layout scene for 2.6.5 step 05a: the closed-crew wish toast "2 riders want Gadgetzan  [Open my shift]".
-- Installed by tests/layout/extra_screens.lua (X.install calls this file's install), so it works alone
-- (--screen wishes_closed_toast) and inside a whole sweep.
-- Returns install(L, W): adds the screen, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	local base
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "console_closed" then base = s end end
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
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "wishes_closed_toast", side = "driver", unfold = true,
		title = "Closed driver console: 2 riders want Gadgetzan toast with Open my shift button",
		run = function(w)
			local ok = base.run(w)
			if w.UI and w.UI.state and w.UI.state.phone and w.UI.state.phone.Show then w.UI.state.phone:Show() end
			return ok
		end,
		post = function(w)
			local sunk = w.UI.Toast
			w.UI.Toast = realToast
			local text = w.Plural(2, "%d rider wants %s", "%d riders want %s", w.PlaceLabel("Gadgetzan"))
			local t = realToast(text, "ask", function() end, true,
				{ label = w.L["Open my shift"], fn = function() end })
			w.UI.Toast = sunk
			if type(t) ~= "table" then return "the closed-crew wish toast did not show" end
			t.tip = w.L["Click to open your driver console."]
			up[#up + 1] = t
			return true
		end,
		afterShot = drop }
	added[#added + 1] = "wishes_closed_toast"
	return added
end

return X
