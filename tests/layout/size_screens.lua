-- Layout scenes of 2.9.0, the sizes in Settings. Installed by tests/layout/extra_screens.lua (X.install), so each works alone
-- (--screen size_) and inside a whole sweep.
--   settings_size       Settings > Look and size, the row "Size" (Small / Medium / Large / Fit my screen)
--   settings_drive_size Settings > Driving, the row "Driving window size" (Small / Medium / Large, Reset)
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	if type(W.UI.SetSize) ~= "function" then return added end
	local byId = {}
	for _, s in ipairs(L.PHOTO_SCREENS) do byId[s.id] = s end
	if not byId.settings then return added end

	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end

	local function add(spec)
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = spec
		added[#added + 1] = spec.id
	end

	local function openRow(w, label)
		local Find, Panel = w.Mod("UI.Settings.Find"), w.Mod("UI.Settings.Panel")
		local hit
		for _, m in ipairs(Find.match(label:lower())) do if m.label == label then hit = m end end
		if not hit then return "the search does not find the row " .. label end
		Panel.openResult(hit)
		return true
	end

	add({ id = "settings_size", side = "settings", unfold = true,
		title = "Settings: Look and size, the row \"Size\"",
		run = function(w)
			local r = byId.settings.run(w)
			if r ~= true then return r end
			r = openRow(w, w.L["Size"])
			if r ~= true then return r end
			local st = w.UI.settings
			if not (st and st.controls and st.controls.sizeChoice) then return "no Size row" end
			return true
		end })

	add({ id = "settings_drive_size", side = "settings", unfold = true,
		title = "Settings: Driving, the row \"Driving window size\" with Reset",
		run = function(w)
			shotStub(w, "IsWarlock", function() return true end)
			local r = byId.settings.run(w)
			if r ~= true then return r end
			if type(w.UI.LayoutSettings) == "function" then w.UI.LayoutSettings() end
			r = openRow(w, w.L["Driving window size"])
			if r ~= true then return r end
			local st = w.UI.settings
			if not (st and st.controls and st.controls["drive.miniSize"]) then return "no Driving window size row" end
			return true
		end })

	return added
end

return X
