-- Layout scenes of 2.9.0, size on first run. Installed by tests/layout/extra_screens.lua (X.install), so each works alone
-- (--screen size_) and inside a whole sweep.
--   size_card           the size card beside the window on the rider's Home: Small / Medium / Large / Fit my screen, Done, the x
--   size_card_drive     the same card for a Warlock: the driving window's sizes under the window's
--   settings_size       Settings > This window, the row "Size" (Small / Medium / Large / Fit my screen) above the Window size slider
--   settings_drive_size Settings > Driving, the row "Driving window size" (Small / Medium / Large, Reset)
-- The tour sinks UI.MaybeSize (the card never comes by itself over a shot): these call UI.Coach's own show (Mod.maybeSize),
-- with the player's saved "asked" mark kept aside and put back after the shot.
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	local okc, Coach = pcall(W.Mod, "UI.Coach")
	if not (okc and type(Coach) == "table" and type(Coach.maybeSize) == "function" and type(W.UI.SetSize) == "function") then return added end
	local byId = {}
	for _, s in ipairs(L.PHOTO_SCREENS) do byId[s.id] = s end
	if not (byId.home and byId.settings) then return added end

	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end

	local function hideNews(w)
		local ok, M = pcall(w.Mod, "UI.WhatsNew")
		if ok and type(M) == "table" and type(M.Hide) == "function" then pcall(M.Hide) end
	end

	local asked, had
	local function showCard(w)
		hideNews(w)
		local C = w.Mod("UI.Coach")
		if had == nil then had, asked = true, w.db.sizeAsked end
		w.db.sizeAsked = nil
		if w.UI.state then w.UI.state.coaching = false end
		C.maybeSize()
		local c = w.UI.SizeCard and w.UI.SizeCard()
		if not (c and c:IsShown()) then return "the size card did not show" end
		return true
	end
	local function hideCard(w)
		local C = w.Mod("UI.Coach")
		if type(C.hideSize) == "function" then C.hideSize(false) end
		if had ~= nil then w.db.sizeAsked = asked end
		had, asked = nil, nil
	end

	local function add(spec)
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = spec
		added[#added + 1] = spec.id
	end

	add({ id = "size_card", side = "rider", unfold = false,
		title = "Size card beside the window: Small / Medium / Large / Fit my screen",
		run = function(w)
			local r = byId.home.run(w)
			if r ~= true then return r end
			shotStub(w, "IsWarlock", function() return false end)
			return showCard(w)
		end,
		afterShot = function(w) hideCard(w) end })

	add({ id = "size_card_drive", side = "rider", unfold = false,
		title = "Size card for a Warlock: the driving window's sizes too",
		run = function(w)
			local r = byId.home.run(w)
			if r ~= true then return r end
			shotStub(w, "IsWarlock", function() return true end)
			return showCard(w)
		end,
		afterShot = function(w) hideCard(w) end })

	-- the card from the scenes before goes away under Settings (the tour calls afterShot; the button gate's walk does not)
	local function noCard(w) hideCard(w) end

	local function openRow(w, label)
		local Find, Panel = w.Mod("UI.Settings.Find"), w.Mod("UI.Settings.Panel")
		local hit
		for _, m in ipairs(Find.match(label:lower())) do if m.label == label then hit = m end end
		if not hit then return "the search does not find the row " .. label end
		Panel.openResult(hit)
		return true
	end

	add({ id = "settings_size", side = "settings", unfold = true,
		title = "Settings: This window, the row \"Size\" over the Window size slider",
		run = function(w)
			hideNews(w)
			noCard(w)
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
			hideNews(w)
			noCard(w)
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
