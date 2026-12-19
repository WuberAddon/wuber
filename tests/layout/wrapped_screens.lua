-- Layout scenes for Wuber Wrapped 2026: rider card, driver card, share card, and prompt card.
-- Installed by tests/layout/extra_screens.lua.
local X = {}

local function at(y, m, d, h)
	return os.time({ year = y, month = m, day = d, hour = h or 12, min = 0, sec = 0 })
end

local function seedData(W)
	local rides = {}
	for i = 1, 18 do
		rides[i] = {
			at = at(2026, (i % 12) + 1, (i % 28) + 1, 14),
			dest = i % 3 == 0 and "Ratchet" or (i % 3 == 1 and "Undercity" or "Booty Bay"),
			driver = "Driver" .. (i % 4),
			driverKey = "driver" .. (i % 4),
			price = 5000 + i * 100,
			saved = 420 + i * 15,
			baller = (i == 5),
		}
	end
	local logRides = {}
	for i = 1, 12 do
		local ts = at(2026, (i % 12) + 1, (i % 28) + 1, 2)
		logRides[i] = string.format("%d,%d,Rider%d,Ratchet,direct,5000", ts, 7500 + i * 500, i % 6)
	end
	W.db.rides = rides
	W.db.totals = { rides = 18, streak = 3, bestStreak = 8 }
	W.db.milestones = { first_ride = at(2026, 2, 10), tenth_ride = at(2026, 7, 1) }
	W.db.clicker = { all = 24, n = 24 }
	W.db.chars = { ["Mage-Realm"] = { eatsTitle = { n = 12 } } }
	W.db.drive = {
		log = {
			rides = logRides,
			cut = {
				{ at = at(2026, 5, 10), clicks = { HelperOne = 3, HelperTwo = 2 } },
			},
		},
	}
end

local function findRoleIndex(data, role)
	for i = 1, #data.cards do
		if data.cards[i].role == role then return i end
	end
	return 1
end

function X.install(L, W)
	local added = {}
	local Story = type(W.Mod) == "function" and W.Mod("UI.Wrapped.Story")
	local Prompt = type(W.Mod) == "function" and W.Mod("UI.Wrapped.Prompt")
	local Data = type(W.Mod) == "function" and W.Mod("UI.Wrapped.Data")
	if not (type(Story) == "table" and type(Story.Open) == "function" and type(Data) == "table") then
		return added
	end

	local function hideAll()
		if Story and type(Story.Close) == "function" then Story.Close() end
		if Prompt and type(Prompt.HidePrompt) == "function" then Prompt.HidePrompt() end
	end

	local function openRole(w, role)
		hideAll()
		local saved = {
			rides = w.db.rides,
			totals = w.db.totals,
			milestones = w.db.milestones,
			clicker = w.db.clicker,
			drive = w.db.drive,
			chars = w.db.chars,
		}
		seedData(w)
		local data = Data.Build(2026)
		Story.Open(2026, { data = data })
		local idx = findRoleIndex(data, role)
		Story.Jump(idx)
		-- restore db right after building card data so layout sweep stays clean
		w.db.rides = saved.rides
		w.db.totals = saved.totals
		w.db.milestones = saved.milestones
		w.db.clicker = saved.clicker
		w.db.drive = saved.drive
		w.db.chars = saved.chars
		return true
	end

	local function openCardId(w, cardId)
		hideAll()
		local saved = {
			rides = w.db.rides,
			totals = w.db.totals,
			milestones = w.db.milestones,
			clicker = w.db.clicker,
			drive = w.db.drive,
			chars = w.db.chars,
		}
		if cardId == "empty" then
			w.db.rides, w.db.totals, w.db.milestones, w.db.clicker, w.db.drive, w.db.chars = {}, {}, {}, {}, {}, {}
		else
			seedData(w)
		end
		local data = Data.Build(2026)
		Story.Open(2026, { data = data })
		for i = 1, #data.cards do
			if data.cards[i].id == cardId then
				Story.Jump(i)
				break
			end
		end
		w.db.rides = saved.rides
		w.db.totals = saved.totals
		w.db.milestones = saved.milestones
		w.db.clicker = saved.clicker
		w.db.drive = saved.drive
		w.db.chars = saved.chars
		return true
	end

	local scenes = {
		{
			id = "wrapped_rider",
			side = "rider",
			title = "Wuber Wrapped: Rider summary card",
			run = function(w) return openRole(w, "rider") end,
			afterShot = hideAll,
			hide = hideAll,
		},
		{
			id = "wrapped_driver",
			side = "driver",
			title = "Wuber Wrapped: Driver summary card",
			run = function(w) return openRole(w, "driver") end,
			afterShot = hideAll,
			hide = hideAll,
		},
		{
			id = "wrapped_share",
			side = "rider",
			title = "Wuber Wrapped: Share card",
			run = function(w) return openRole(w, "share") end,
			afterShot = hideAll,
			hide = hideAll,
		},
		{ id = "wrapped_empty", side = "rider", title = "Wuber Wrapped: Empty card", run = function(w) return openCardId(w, "empty") end, afterShot = hideAll, hide = hideAll },
		{ id = "wrapped_intro", side = "rider", title = "Wuber Wrapped: Intro card", run = function(w) return openCardId(w, "intro") end, afterShot = hideAll, hide = hideAll },
		{ id = "wrapped_time", side = "rider", title = "Wuber Wrapped: Time saved card", run = function(w) return openCardId(w, "rider_time") end, afterShot = hideAll, hide = hideAll },
		{ id = "wrapped_places", side = "rider", title = "Wuber Wrapped: Places card", run = function(w) return openCardId(w, "rider_places") end, afterShot = hideAll, hide = hideAll },
		{ id = "wrapped_spent", side = "rider", title = "Wuber Wrapped: Fares card", run = function(w) return openCardId(w, "rider_spent") end, afterShot = hideAll, hide = hideAll },
		{ id = "wrapped_baller", side = "rider", title = "Wuber Wrapped: Baller card", run = function(w) return openCardId(w, "rider_baller") end, afterShot = hideAll, hide = hideAll },
		{ id = "wrapped_medals", side = "rider", title = "Wuber Wrapped: Medals card", run = function(w) return openCardId(w, "rider_medals") end, afterShot = hideAll, hide = hideAll },
		{ id = "wrapped_driver_gold", side = "driver", title = "Wuber Wrapped: Driver gold card", run = function(w) return openCardId(w, "driver_gold") end, afterShot = hideAll, hide = hideAll },
		{ id = "wrapped_driver_peak", side = "driver", title = "Wuber Wrapped: Driver peak card", run = function(w) return openCardId(w, "driver_peak") end, afterShot = hideAll, hide = hideAll },
		{ id = "wrapped_eats", side = "rider", title = "Wuber Wrapped: Eats card", run = function(w) return openCardId(w, "eats") end, afterShot = hideAll, hide = hideAll },
	}

	if type(Prompt) == "table" and type(Prompt.ShowPrompt) == "function" then
		scenes[#scenes + 1] = {
			id = "wrapped_prompt",
			side = "rider",
			title = "Wuber Wrapped: One-time ready pop-up",
			run = function(w)
				hideAll()
				local Coach = type(w.Mod) == "function" and w.Mod("UI.Coach")
				if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
				if type(w.UI) == "table" and type(w.UI.Toggle) == "function" then w.UI.Toggle(false) end
				return Prompt.ShowPrompt(true)
			end,
			afterShot = hideAll,
			hide = hideAll,
		}
	end

	for i = 1, #scenes do
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = scenes[i]
		added[#added + 1] = scenes[i].id
	end
	return added
end

return X
