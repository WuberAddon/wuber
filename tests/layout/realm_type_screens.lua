-- Layout scenes for 2.6.4 step 07 (Every character knows its realm type).
-- Installed by tests/layout/extra_screens.lua.
--   settings_realm_type_unknown   Settings > This window with "Not known" and the picker open (EU/US, PvE/PvP/RP/RP-PvP/Hardcore)
--   settings_realm_type_chosen    Settings > This window with "US RP-PvP · Set by you." and [Change]
local X = {}

local savedState

local function saveAndSetUnknown(w)
	local env = w.env or _G
	local db = w.db or {}
	local c = type(db.chars) == "table" and w.myKey and db.chars[w.myKey] or nil
	savedState = {
		env = env,
		GetRealmName = rawget(env, "GetRealmName"),
		GetNormalizedRealmName = rawget(env, "GetNormalizedRealmName"),
		UnitFullName = rawget(env, "UnitFullName"),
		UnitGUID = rawget(env, "UnitGUID"),
		charRuleset = c and c.ruleset,
		charChosen = c and c.rulesetChosen,
		serverRuleset = db.serverRuleset,
		serverRulesetChosen = db.serverRulesetChosen,
		advanced = type(w.Advanced) == "function" and w.Advanced() == true or false,
	}
	if type(w.SetAdvanced) == "function" then w.SetAdvanced(false) end
	rawset(env, "GetRealmName", function() return "" end)
	rawset(env, "GetNormalizedRealmName", function() return "" end)
	rawset(env, "UnitFullName", function() return w.myName or "Player", "" end)
	rawset(env, "UnitGUID", function() return "Player-" .. "9876-00000001" end)
	if c then c.ruleset, c.rulesetChosen = nil, nil end
	db.serverRuleset = {}
	db.serverRulesetChosen = {}
end

local function restoreState(w)
	local s = savedState
	if not s then return end
	savedState = nil
	local env = s.env
	rawset(env, "GetRealmName", s.GetRealmName)
	rawset(env, "GetNormalizedRealmName", s.GetNormalizedRealmName)
	rawset(env, "UnitFullName", s.UnitFullName)
	rawset(env, "UnitGUID", s.UnitGUID)
	local db = w.db or {}
	local c = type(db.chars) == "table" and w.myKey and db.chars[w.myKey] or nil
	if c then
		c.ruleset = s.charRuleset
		c.rulesetChosen = s.charChosen
	end
	db.serverRuleset = s.serverRuleset
	db.serverRulesetChosen = s.serverRulesetChosen
	if type(w.SetAdvanced) == "function" then w.SetAdvanced(s.advanced) end
	local st = w.UI and w.UI.settings
	if st and st.controls and st.controls.realmTypePicker and st.controls.realmTypePicker:IsShown() then
		if st.controls.realmTypeBtn and st.controls.realmTypeBtn:GetScript("OnClick") then
			st.controls.realmTypeBtn:GetScript("OnClick")(st.controls.realmTypeBtn)
		end
	end
	if w.UI and type(w.UI.UpdateSettings) == "function" then pcall(w.UI.UpdateSettings) end
	if w.UI and type(w.UI.LayoutSettings) == "function" then pcall(w.UI.LayoutSettings) end
end

local function scrollToRealmRow(w)
	local st = w.UI and w.UI.settings
	if not st then return end
	st.scrollTarget = st.scrollMax or 0
	st.scroll = st.scrollTarget
	if st.content and st.clip then
		st.content:ClearAllPoints()
		st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
	end
end

function X.install(L, W)
	local added = {}
	local base
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "settings" then base = s end end
	if not (base and type(base.run) == "function") then return added end

	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "settings_realm_type_unknown",
		side = "settings",
		title = "Settings: This window, Realm type Not known with picker open",
		run = function(w)
			saveAndSetUnknown(w)
			w.UI.OpenSettings("window")
			local st = w.UI.settings
			if not (st and st.controls and st.controls.realmTypeBtn) then return "no realmTypeBtn" end
			if st.controls.realmTypeBtn:GetScript("OnClick") then
				st.controls.realmTypeBtn:GetScript("OnClick")(st.controls.realmTypeBtn)
			end
			scrollToRealmRow(w)
			return true
		end,
		afterShot = restoreState,
	}
	added[#added + 1] = "settings_realm_type_unknown"

	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "settings_realm_type_chosen",
		side = "settings",
		title = "Settings: This window, Realm type set by player (US RP-PvP)",
		run = function(w)
			saveAndSetUnknown(w)
			if type(w.SetRuleset) == "function" then w.SetRuleset("US-RPPvP") end
			w.UI.OpenSettings("window")
			local st = w.UI.settings
			if st and st.controls and st.controls.realmTypePicker and st.controls.realmTypePicker:IsShown() then
				if st.controls.realmTypeBtn and st.controls.realmTypeBtn:GetScript("OnClick") then
					st.controls.realmTypeBtn:GetScript("OnClick")(st.controls.realmTypeBtn)
				end
			end
			scrollToRealmRow(w)
			return true
		end,
		afterShot = restoreState,
	}
	added[#added + 1] = "settings_realm_type_chosen"

	return added
end

return X
