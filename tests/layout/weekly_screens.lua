-- Layout scenes for the weekly recap card (UI.Weekly, 2.6.0). Installed by tests/layout/extra_screens.lua at its end
-- (X.install calls this file's install), so it works alone (--screen weekly) and inside a whole sweep.
--   weekly       the pop-up as it comes at login (its title, [See my week], [Not now]): the Wuber window closed
--   weekly_list  the pop-up opened by [See my week]: every line a rider and a driver can have (demo numbers, never saved)
--   weekly_empty the Show my week card for a week with nothing in it yet
-- The tour's reset between screens (L.PhotoReset) is wrapped once so the card never stays up into the next screen.
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

local DEMO = {
	week = { rides = 12, saved = 5400, about = true, topDriver = "Mia", topDriverN = 5,
		medals = { "5 Rides", "Explorer", "Weekend Warrior" }, summons = 23, riders = 17, gold = 240000 },
	rank = { label = "Cabbie", n = 41, nextAt = 50, nextLabel = "Black Cab", gained = 9 },
}

-- in a whole sweep the scenes before these (the floating button's, the mid-flight card's) leave their windows up: the driver's
-- big button is held away (its saved "shown" choice, given back by restoreStage) and its mini list shut, as the What's new
-- card's scenes do (tests/layout/f3_j_screens.lua)
local shownWas, stageGame
local function holdButton(w)
	stageGame = w
	local okc, Cast = pcall(w.Mod, "Drive.Cast")
	local b = okc and type(Cast) == "table" and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
	if type(b) == "table" then
		if shownWas == nil then shownWas = (b.shown == nil) and "nil" or b.shown end
		b.shown = false
	end
	local DR, D = w.Drive, w.Driver
	if type(DR) == "table" and type(DR.Button) == "table" and type(DR.Button.Refresh) == "function" then pcall(DR.Button.Refresh) end
	if type(D) == "table" then
		if type(D.SyncMini) == "function" then pcall(D.SyncMini) end
		if type(D.UpdateMini) == "function" then pcall(D.UpdateMini) end
	end
	local btn = type(DR) == "table" and DR.button
	if type(btn) == "table" and type(btn.Hide) == "function" then pcall(btn.Hide, btn) end
end
local function restoreStage()
	local w = stageGame
	if shownWas == nil or not w then return end
	local okc, Cast = pcall(w.Mod, "Drive.Cast")
	local b = okc and type(Cast) == "table" and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
	if type(b) == "table" then if shownWas == "nil" then b.shown = nil else b.shown = shownWas end end
	shownWas = nil
end

-- the card alone, as at login: the Wuber window, the What's new card, the mid-flight card and the big button put away first
local function stage(w)
	w.db.coach = true
	local okc, Coach = pcall(w.Mod, "UI.Coach") -- the first-open marks may be up already: stop them (as the tip card's scene does)
	if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
	if type(w.UI.Toggle) == "function" then pcall(w.UI.Toggle, false) end
	-- the window may still be zooming shut (an unfolded scene before this one): gone at once, so the card stands alone
	local win = type(w.UI.state) == "table" and w.UI.state.win
	if type(win) == "table" and win.IsShown and win:IsShown() then pcall(win.Hide, win) end
	for _, name in ipairs({ "UI.WhatsNew", "UI.InFlight" }) do
		local okm, M = pcall(w.Mod, name)
		if okm and type(M) == "table" and type(M.Hide) == "function" then pcall(M.Hide) end
	end
	holdButton(w)
end

-- what stands where the card would go, for a failure message: UIParent's size and every one of Wuber's windows that is up
local function inTheWay(w)
	local okg, G = pcall(getfenv, w.Mod) -- the client's own globals (the fake game runs each client in its own environment)
	if not (okg and type(G) == "table") then G = _G end
	local okd, text = pcall(function()
	local UIP = rawget(G, "UIParent") or G.UIParent
	local out = { ("screen %.0fx%.0f"):format(UIP:GetWidth() or 0, UIP:GetHeight() or 0) }
	for _, name in ipairs({ "WuberFrame", "WuberDriveButton", "WuberDriveMini", "WuberInFlight", "WuberWeeklyCard" }) do
		local f = rawget(G, name)
		if type(f) == "table" and f.IsShown and f:IsShown() then
			out[#out + 1] = ("%s %.0f-%.0f x %.0f-%.0f"):format(name, f:GetLeft() or -1, f:GetRight() or -1, f:GetBottom() or -1, f:GetTop() or -1)
		end
	end
	return " (" .. table.concat(out, "; ") .. ")"
	end)
	return okd and text or ""
end

function X.install(L, W)
	local added = {}
	local ok, M = pcall(W.Mod, "UI.Weekly")
	if not (ok and type(M) == "table" and type(M.Show) == "function") then return added end
	if not L.weeklyResetWrapped then
		L.weeklyResetWrapped = true
		local reset = L.PhotoReset
		L.PhotoReset = function(w, ...)
			if reset then pcall(reset, w, ...) end
			local okw, MW = pcall(function() return w.Mod("UI.Weekly") end)
			if okw and type(MW) == "table" and type(MW.Hide) == "function" then pcall(MW.Hide) end
		end
	end
	-- the demo's words in the game's language (the scene shows what a player of that language reads)
	local function demo()
		local d = { week = {}, rank = {} }
		for k, v in pairs(DEMO.week) do d.week[k] = v end
		for k, v in pairs(DEMO.rank) do d.rank[k] = v end
		local ranks = type(W.RANKS) == "table" and W.RANKS or {}
		if ranks[2] and ranks[3] then d.rank.label, d.rank.nextLabel = ranks[2].label, ranks[3].label end
		local medals = {}
		for _, id in ipairs({ "rides5", "explorer", "weekend" }) do
			local info = type(W.MilestoneInfo) == "function" and W.MilestoneInfo(id) or nil
			medals[#medals + 1] = info and info.name or id
		end
		d.week.medals = medals
		return d
	end
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "weekly", side = "rider",
		title = "Weekly recap pop-up at login: its title, See my week, Not now",
		run = function(w)
			stage(w)
			if not M.Show("last", demo()) then return "the weekly recap card did not show" .. inTheWay(w) end
			return true
		end,
		hide = function() M.Hide() restoreStage() end }
	added[#added + 1] = "weekly"
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "weekly_list", side = "rider",
		title = "Weekly recap opened by See my week: last week, every rider and driver line",
		run = function(w)
			stage(w)
			if not M.Show("last", demo(), true) then return "the weekly recap card did not show" .. inTheWay(w) end
			return true
		end,
		hide = function() M.Hide() restoreStage() end }
	added[#added + 1] = "weekly_list"
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "weekly_empty", side = "rider",
		title = "Weekly recap card from Show my week, nothing yet this week",
		run = function(w)
			stage(w)
			if not M.Show("this", { week = { rides = 0, saved = 0, medals = {}, summons = 0, riders = 0, empty = true } }) then
				return "the weekly recap card did not show" .. inTheWay(w)
			end
			return true
		end,
		hide = function() M.Hide() restoreStage() end }
	added[#added + 1] = "weekly_empty"
	return added
end

return X
