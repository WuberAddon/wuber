-- Layout scenes for the weekly recap card (UI.Weekly, 2.6.0). Installed by tests/layout/extra_screens.lua at its end
-- (X.install calls this file's install), so it works alone (--screen weekly) and inside a whole sweep.
--   weekly       the pop-up for last week with every line a rider and a driver can have (demo numbers, never saved)
--   weekly_empty the Show my week card for a week with nothing in it yet
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

local DEMO = {
	week = { rides = 12, saved = 5400, about = true, topDriver = "Mia", topDriverN = 5,
		medals = { "5 Rides", "Explorer", "Weekend Warrior" }, summons = 23, riders = 17 },
	rank = { label = "Cabbie", n = 41, nextAt = 50, nextLabel = "Black Cab", gained = 9 },
}

local function stage(w)
	w.db.coach = true
	local okc, Coach = pcall(w.Mod, "UI.Coach") -- the first-open marks may be up already: stop them (as the tip card's scene does)
	if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
	w.UI.Show("home")
	local F = w.UI.Fold
	if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
	local okf, IF = pcall(w.Mod, "UI.InFlight")
	if okf and type(IF) == "table" and type(IF.Hide) == "function" then pcall(IF.Hide) end
end

function X.install(L, W)
	local added = {}
	local ok, M = pcall(W.Mod, "UI.Weekly")
	if not (ok and type(M) == "table" and type(M.Show) == "function") then return added end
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
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "weekly", side = "rider", unfold = true,
		title = "Weekly recap card: last week, every rider and driver line, beside the phone",
		run = function(w)
			stage(w)
			if not M.Show("last", demo()) then return "the weekly recap card did not show" end
			return true
		end,
		hide = function() M.Hide() end }
	added[#added + 1] = "weekly"
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "weekly_empty", side = "rider", unfold = true,
		title = "Weekly recap card from Show my week, nothing yet this week",
		run = function(w)
			stage(w)
			if not M.Show("this", { week = { rides = 0, saved = 0, medals = {}, summons = 0, riders = 0, empty = true } }) then
				return "the weekly recap card did not show"
			end
			return true
		end,
		hide = function() M.Hide() end }
	added[#added + 1] = "weekly_empty"
	return added
end

return X
