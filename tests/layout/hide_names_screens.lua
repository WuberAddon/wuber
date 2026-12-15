-- Layout scenes for 2.7.1 "Streaming: hide names": the rider's Home list, the driver page and the driver's Customers with the
-- setting ON, so every shot shows "Driver 1", "Rider 2" and so on in the room the names had (an alias is never longer than a
-- name, but the shots prove it for the tour's own names).
--   hide_names_home     Rider home: drivers near you, every driver as "Driver n"
--   hide_names_confirm  Confirm: the first driver's page, "Driver n" in the title, the tip and the pay line
--   hide_names_customers  Customers: everyone the driver summoned as "Rider n", the row and its side panel
-- Installed by tests/layout/extra_screens.lua (X.install calls this file's install), so each works alone (--screen hide_names_*)
-- and in a whole sweep. The setting and the numbers are put back by L.PhotoReset before the next screen.
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	if not (type(W) == "table" and type(W.ShowName) == "function" and type(W.streamAlias) == "table") then return added end
	local byId = {}
	for _, s in ipairs(L.PHOTO_SCREENS) do byId[s.id] = s end
	if not (byId.home and byId.confirm and byId.customers) then return added end

	local had, prevOn
	local function putBack(w)
		if had and type(w) == "table" and type(w.db) == "table" then
			w.db.streamHide = prevOn
			local a = w.streamAlias
			a.byKey, a.shown = {}, {}
			for k in pairs(a.count) do a.count[k] = 0 end
		end
		had, prevOn = nil, nil
	end
	if type(L.PhotoReset) == "function" then
		local prevReset = L.PhotoReset
		L.PhotoReset = function(w, ...)
			putBack(w)
			return prevReset(w, ...)
		end
	end
	-- the setting on while the base scene builds, so its first draw already has the aliases
	local function dressed(base)
		return function(w)
			if not had then had, prevOn = true, w.db.streamHide end
			w.db.streamHide = true
			local r = base.run(w)
			if r ~= true then return r end
			if w.ShowName("Mia Runner", "driver") == "Mia" then return "hide_names: the setting did not take" end
			if type(w.UI) == "table" and type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
			if type(w.Driver) == "table" and type(w.Driver.RefreshNow) == "function" then w.Driver.RefreshNow() end
			return true
		end
	end
	for _, s in ipairs({
		{ "hide_names_home", byId.home, "rider", true, "Rider home with Streaming: hide names on, every driver as Driver n" },
		{ "hide_names_confirm", byId.confirm, "rider", true, "Confirm with Streaming: hide names on, the driver as Driver n" },
		{ "hide_names_customers", byId.customers, "driver", true, "Customers with Streaming: hide names on, every rider as Rider n" } }) do
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = s[1], side = s[3], unfold = s[4], title = s[5], run = dressed(s[2]),
			hide = s[2].hide, ready = s[2].ready, post = s[2].post, afterShot = s[2].afterShot,
			wait = s[2].wait, maxWait = s[2].maxWait }
		added[#added + 1] = s[1]
	end
	return added
end

return X
