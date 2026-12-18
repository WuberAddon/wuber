-- Layout scenes for 2.8.0 "You Drive, You Decide" (UI.Driver.Decide): every page of the drivers' first-time setup, shown as
-- it is (Mod.tourShow: no setting changed, nothing held, nothing saved) and alone (the window and cards put away), so the
-- sweep and the languages pass judge its own words.
-- Installed by tests/layout/extra_screens.lua so they work alone (--screen yd_) and in a sweep. The Lab's Auto check has the
-- same rows (lab/WuberLab/AutoLayout2.lua).
--   yd_first    the first page (Start, Skip)
--   yd_reply    whisper back to public requests
--   yd_portals  also answer Mage portal requests
--   yd_invite   invite riders who whisper
--   yd_price    offers below the driver's price
--   yd_leavers  riders who leave without paying
--   yd_clickers_what   what a summon needs: two clickers (info)
--   yd_clickers_where  where clickers come from (info)
--   yd_clickers_none   keep driving with clickers offline
--   yd_window   the driver window and its grip
--   yd_ready    the last page: what was chosen (Done)
--   yd_ready_open the last page while an Open waits (Start driving)
--   yd_grip     the floating driver window with its grip and the first-time "Drag to move"
--   console_yd_first  the first page over the open Drive tab: the window and its docked big button behind it, as the Open
--               click shows it in the game (the 2.8.0 fix for the card drawn under the docked button, half on the phone); a
--               console_ id, so the button gates walk it with the driver console's screens
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

-- the setup alone (as the Wuber Eats scenes stage their card, tests/layout/eats_screens.lua): the coach, the Wuber window,
-- the What's new, mid-flight and weekly cards and the big button put away first; the button's saved "shown" choice is
-- given back by restore
local shownWas, stageGame
local function stage(w)
	local okd, Decide = pcall(w.Mod, "UI.Driver.Decide")
	if okd and type(Decide) == "table" and type(Decide.tourHide) == "function" then pcall(Decide.tourHide) end -- (an earlier scene's page)
	w.db.coach = true
	local okc, Coach = pcall(w.Mod, "UI.Coach")
	if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then pcall(Coach.stopCoachForNow) end
	if type(w.UI.Toggle) == "function" then pcall(w.UI.Toggle, false) end
	local win = type(w.UI.state) == "table" and w.UI.state.win
	if type(win) == "table" and win.IsShown and win:IsShown() then pcall(win.Hide, win) end
	for _, name in ipairs({ "UI.WhatsNew", "UI.InFlight", "UI.Weekly" }) do
		local okm, M = pcall(w.Mod, name)
		if okm and type(M) == "table" and type(M.Hide) == "function" then pcall(M.Hide) end
	end
	stageGame = w
	local okb, Cast = pcall(w.Mod, "Drive.Cast")
	local b = okb and type(Cast) == "table" and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
	if type(b) == "table" then
		if shownWas == nil then shownWas = (b.shown == nil) and "nil" or b.shown end
		b.shown = false
	end
	local DR, D = w.Drive, w.Driver
	if type(DR) == "table" and type(DR.Button) == "table" and type(DR.Button.Refresh) == "function" then pcall(DR.Button.Refresh) end
	if type(D) == "table" and type(D.UpdateMini) == "function" then pcall(D.UpdateMini) end
	local btn = type(DR) == "table" and DR.button
	if type(btn) == "table" and type(btn.Hide) == "function" then pcall(btn.Hide, btn) end
end
local function restore()
	local w = stageGame
	if shownWas == nil or not w then return end
	local okb, Cast = pcall(w.Mod, "Drive.Cast")
	local b = okb and type(Cast) == "table" and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
	if type(b) == "table" then if shownWas == "nil" then b.shown = nil else b.shown = shownWas end end
	shownWas = nil
end

X.PAGES = {
	{ id = "yd_first", page = 0, title = "You Drive, You Decide: the first page (Start, Skip)" },
	{ id = "yd_reply", page = "reply", title = "You Drive, You Decide: whisper back to public requests" },
	{ id = "yd_portals", page = "portals", title = "You Drive, You Decide: also answer Mage portal requests" },
	{ id = "yd_invite", page = "invite", title = "You Drive, You Decide: invite riders who whisper" },
	{ id = "yd_price", page = "price", title = "You Drive, You Decide: offers below my price" },
	{ id = "yd_leavers", page = "leavers", title = "You Drive, You Decide: riders who leave without paying" },
	{ id = "yd_clickers_what", page = "clickers-what", title = "You Drive, You Decide: what a summon needs (two clickers)" },
	{ id = "yd_clickers_where", page = "clickers-where", title = "You Drive, You Decide: where clickers come from" },
	{ id = "yd_clickers_none", page = "clickers-none", title = "You Drive, You Decide: keep driving with clickers offline" },
	{ id = "yd_window", page = "window", title = "You Drive, You Decide: the driver window and its grip" },
	{ id = "yd_ready", page = "ready", title = "You Drive, You Decide: the last page (what was chosen, Done)" },
	{ id = "yd_ready_open", page = "ready", open = true, title = "You Drive, You Decide: the last page while an Open waits (Start driving)" },
}

-- the floating driver window with its grip and the first-time "Drag to move" (UI.Driver.Mini): the big button floats, the
-- console under it; the stubs go back after the shot (L.PhotoKit)
local function showGrip(L, w)
	local K = L.PhotoKit
	local t = K and type(K.tour) == "function" and K.tour()
	if not (t and type(K.stub) == "function") then return "no shot stub (L.PhotoKit)" end
	local function stub(tbl, key, value)
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local DR, D = w.Drive, w.Driver
	if not (type(DR) == "table" and type(DR.Button) == "table" and DR.button and type(D.UpdateMini) == "function") then return "no driver console" end
	stub(DR.Button, "Floating", function() return true end)
	stub(DR.Button, "Solo", function() return false end)
	stub(w.db, "dragTipSeen", false)
	-- (the button where an earlier scene left it can meet the minimap at x2.2: near the top middle for the shot, with
	-- room for the console under it; not saved)
	local par = DR.button:GetParent()
	DR.button:ClearAllPoints()
	DR.button:SetPoint("TOP", par, "TOP", 0, -100)
	DR.button:Show()
	local m = w.UI.drive and w.UI.drive.mini
	if m then m.dirty = true end
	D.UpdateMini()
	m = w.UI.drive and w.UI.drive.mini
	if not (m and m:IsShown()) then return "the driver console did not show" end
	return true
end

function X.install(L, W)
	local added = {}
	local okm, Decide = pcall(function() return W.Mod("UI.Driver.Decide") end)
	if not (okm and type(Decide) == "table" and type(Decide.tourShow) == "function") then return added end
	for _, p in ipairs(X.PAGES) do
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
			id = p.id,
			side = "driver",
			title = p.title,
			run = function(w)
				local M = w.Mod("UI.Driver.Decide")
				if type(M) ~= "table" or type(M.tourShow) ~= "function" then return "UI.Driver.Decide has no tourShow" end
				stage(w)
				M.tourShow(p.page, p.open)
				return true
			end,
			hide = function()
				local g = stageGame or W -- (the scene's own client)
				local okm, M = pcall(g.Mod, "UI.Driver.Decide")
				if okm and type(M) == "table" and type(M.tourHide) == "function" then pcall(M.tourHide) end
				restore()
			end,
		}
		added[#added + 1] = p.id
	end
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "yd_grip",
		side = "driver",
		title = "The floating driver window with its grip and the first-time Drag to move",
		run = function(w)
			stage(w)
			return showGrip(L, w)
		end,
		hide = function()
			local g = stageGame or W -- (the scene's own client)
			local DR = g.Drive
			if type(DR) == "table" and DR.button then pcall(DR.button.Hide, DR.button) end
			local m = g.UI and g.UI.drive and g.UI.drive.mini
			if m then pcall(m.Hide, m) end
			restore()
		end,
	}
	added[#added + 1] = "yd_grip"
	-- (2.8.0 fix) the first page over the open Drive tab: the scenes above draw the card alone, so none of them saw the
	-- Drive tab's docked big button (FULLSCREEN_DIALOG) drawn over a card in DIALOG (tests/youdecide/over_drive_tab_test.lua)
	-- (last of these: the button gates' walk never hides a screen, so a card shown mid-tour would stay over every screen after it)
	local closedBase
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "console_closed" then closedBase = s end end
	if closedBase and type(closedBase.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
			id = "console_yd_first",
			side = "driver",
			title = "You Drive, You Decide: the first page over the open Drive tab (window and docked button behind it)",
			run = function(w)
				local M = w.Mod("UI.Driver.Decide")
				if type(M) ~= "table" or type(M.tourShow) ~= "function" then return "UI.Driver.Decide has no tourShow" end
				pcall(M.tourHide)
				local r = closedBase.run(w)
				if r ~= true then return r end
				M.tourShow(0)
				-- the row checks itself: nothing of the window drawn over the card (UI.Driver.Decide's coveredBy)
				local M = w.Mod("UI.Driver.Decide")
				local c = type(M.card) == "function" and M.card()
				if not (c and c:IsShown()) then return "the setup did not show over the Drive tab" end
				local over = type(M.coveredBy) == "function" and M.coveredBy(c)
				if over then return "drawn over the setup: " .. over end
				return true
			end,
			hide = function()
				local okm, M = pcall(W.Mod, "UI.Driver.Decide")
				if okm and type(M) == "table" and type(M.tourHide) == "function" then pcall(M.tourHide) end
			end,
		}
		added[#added + 1] = "console_yd_first"
	end
	return added
end

return X
