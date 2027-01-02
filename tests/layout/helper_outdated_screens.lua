-- Layout scene for 2.6.4 step 07h: Settings > Driving with an outdated Wuber Helper, at the starter list's row
-- (4.2.1: no line says the Helper is out of date any more; the row reads as it does without one)
local M = {}

function M.install(L, W)
	if type(L) ~= "table" or type(L.PHOTO_SCREENS) ~= "table" then return {} end
	local base
	for _, s in ipairs(L.PHOTO_SCREENS) do
		if s.id == "settings_driving" then base = s break end
	end
	if not base or type(base.run) ~= "function" then return {} end

	local function shotStub(tbl, key, value)
		local t = L.PhotoKit
		if type(t) ~= "table" then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		tbl[key] = value
		return true
	end
	local function mod(w, name)
		return type(w) == "table" and type(w.Mod) == "function" and w.Mod(name) or nil
	end

	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "settings_helper_outdated",
		side = "settings",
		only = "unfolded",
		unfold = true,
		title = "Settings > Driving with outdated Wuber Helper",
		run = function(w)
			if shotStub(w, "HelperOutdated", function() return true end) == false then
				return "no shot stub (L.PhotoKit)"
			end
			local r = base.run(w)
			if r ~= true then return r end
			local P = mod(w, "UI.Settings.Panel")
			if type(L.PhotoOpenSetting) == "function" and P then
				L.PhotoOpenSetting(w.UI, P, "List me in Wuber's starter list")
				local st = w.UI and w.UI.settings
				if type(st) == "table" and type(st.scroll) == "number" and st.content and st.clip then
					local y = math.min(st.scrollMax or st.scroll, st.scroll + 45)
					st.scroll, st.scrollTarget = y, y
					st.content:ClearAllPoints()
					st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, y)
				end
			end
			return true
		end,
	}
	return { "settings_helper_outdated" }
end

return M
