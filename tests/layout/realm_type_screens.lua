-- Layout scenes for 2.6.4 step 07 (Every character knows its realm type).
-- Installed by tests/layout/extra_screens.lua.
--   settings_realm_type_unknown   Settings > Look and size with "Not known" and the picker open (EU/US, PvE/PvP/RP/RP-PvP/Hardcore)
--   settings_realm_type_chosen    Settings > Look and size with "US RP-PvP · Set by you." and [Change]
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
	local Pages = type(w.Mod) == "function" and w.Mod("UI.Settings.Pages") or nil
	if Pages and type(Pages.SetRealmTypePickerOpen) == "function" then
		Pages.SetRealmTypePickerOpen(false)
	end
	if w.UI and type(w.UI.UpdateSettings) == "function" then pcall(w.UI.UpdateSettings) end
	if w.UI and type(w.UI.LayoutSettings) == "function" then pcall(w.UI.LayoutSettings) end
end

local function stage(w)
	-- (3.0.0) a click of the walk before may have left its Undo note up (Reset of the window's size): undone, so that it cannot run
	-- out in the middle of the next click and look like that click's work
	if w.UI and type(w.UI.ToastFrames) == "function" then
		for _, t in ipairs(w.UI.ToastFrames()) do if t.undoFn and type(t.onClick) == "function" then pcall(t.onClick) end end
	end
	local UI = w.UI
	if type(UI.SelectTab) == "function" and type(UI.state) == "table" and UI.state.tab ~= "Drive" then
		if type(UI.CloseSettings) == "function" then pcall(UI.CloseSettings, true) end
		if type(w.Char) == "function" and type(w.Char()) == "table" then w.Char().wizard = true end
		pcall(UI.SelectTab, "Drive")
	end
	local D = w.Driver
	if type(D) == "table" and type(D.ShowScreen) == "function" then pcall(D.ShowScreen, "messages") end
end

local function scrollToRealmRow(w)
	local st = w.UI and w.UI.settings
	if not st then return end
	-- (3.0.0) by where the Server type row really is: at the view's top edge, so the shot is that row with its picker
	-- and what stands below
	local btn = st.controls and st.controls.realmTypeBtn
	local row = btn and btn.row
	local cTop = st.content and tonumber(st.content:GetTop())
	local rTop = row and tonumber(row:GetTop())
	if not (cTop and rTop) then return end
	local target = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, cTop - rTop - 8))
	st.scrollTarget = target
	st.scroll = target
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
		title = "Settings: Look and size, Server type Not known with picker open",
		run = function(w)
			stage(w)
			local r = base.run(w)
			if r ~= true then return r end
			saveAndSetUnknown(w)
			w.UI.OpenSettings("window")
			local st = w.UI.settings
			if not (st and st.controls and st.controls.realmTypeBtn) then return "no realmTypeBtn" end
			local Pages = type(w.Mod) == "function" and w.Mod("UI.Settings.Pages") or nil
			if not (Pages and type(Pages.SetRealmTypePickerOpen) == "function") then return "no SetRealmTypePickerOpen" end
			Pages.SetRealmTypePickerOpen(true)
			scrollToRealmRow(w)
			return true
		end,
		afterShot = restoreState,
	}
	added[#added + 1] = "settings_realm_type_unknown"

	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "settings_realm_type_chosen",
		side = "settings",
		title = "Settings: Look and size, Server type set by player (US RP-PvP)",
		run = function(w)
			stage(w)
			local r = base.run(w)
			if r ~= true then return r end
			saveAndSetUnknown(w)
			if type(w.SetRuleset) == "function" then w.SetRuleset("US-RPPvP") end
			w.UI.OpenSettings("window")
			local Pages = type(w.Mod) == "function" and w.Mod("UI.Settings.Pages") or nil
			if Pages and type(Pages.SetRealmTypePickerOpen) == "function" then
				Pages.SetRealmTypePickerOpen(false)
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
