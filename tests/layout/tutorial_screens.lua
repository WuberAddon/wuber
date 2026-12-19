-- Layout scenes for the First Ride Tutorial (UI.Tutorial.{Data,Practice,Overlay,Core}).
-- Installed by tests/layout/extra_screens.lua at its end. Every step card, the practice card at each stage, the secondary pill
-- for each class (Drive, Eats, Practice) and the celebration, so every word the tutorial draws is drawn in the sweep.
-- The ids pick the button gates' groups (tests/buttons/lib.lua Lib.groupOf): home_ for Ride home, console_ for the Drive tab
-- (last, as the gate walk never calls a screen's hide). lab/WuberLab/AutoLayout2.lua has the same rows, in this order.
local X = {}

local function mod(W, name)
	local ok, m = pcall(W.Mod, name)
	if ok and type(m) == "table" then return m end
	return nil
end

local function quietOthers(w)
	if type(w.db) == "table" then
		w.db.coach = true
		w.db.tipsOn = false
		w.db.helperNudgeOff = true
	end
	if type(w.Char) == "function" then
		local ch = w.Char()
		if type(ch) == "table" then ch.frontDoor = true end
	end
	local Coach = mod(w, "UI.Coach")
	if Coach and type(Coach.stopCoachForNow) == "function" then
		pcall(Coach.stopCoachForNow)
	end
	local fd = rawget(_G, "WuberFrontDoorCard")
	if fd and type(fd.Hide) == "function" then pcall(fd.Hide, fd) end
	local Tips = mod(w, "UI.Tips")
	if Tips and type(Tips.Hide) == "function" then
		pcall(Tips.Hide)
	end
end

local function hideAll(w)
	local tut = type(w.UI) == "table" and w.UI.Tutorial
	if type(tut) == "table" and type(tut.Stop) == "function" then
		pcall(tut.Stop)
	end
	local Overlay = mod(w, "UI.Tutorial.Overlay")
	if Overlay and type(Overlay.HideAll) == "function" then
		pcall(Overlay.HideAll)
	end
	local Practice = mod(w, "UI.Tutorial.Practice")
	if Practice and type(Practice.Stop) == "function" then
		pcall(Practice.Stop)
	end
end

function X.install(L, W)
	local added = {}
	local Overlay = mod(W, "UI.Tutorial.Overlay")
	local Practice = mod(W, "UI.Tutorial.Practice")
	if not (Overlay and Practice and type(W.UI) == "table" and type(W.UI.Tutorial) == "table") then
		return added
	end

	if not L.tutorialResetWrapped then
		L.tutorialResetWrapped = true
		local reset = L.PhotoReset
		L.PhotoReset = function(w, ...)
			if reset then pcall(reset, w, ...) end
			hideAll(w)
		end
	end

	local function openHome(w)
		quietOthers(w)
		w.UI.Toggle(true)
		w.UI.Show("home")
		if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
	end

	local function openDrive(w)
		local c = w.Char()
		c.place = c.place or "Orgrimmar"
		c.price = c.price or 5000
		quietOthers(w)
		w.UI.Toggle(true)
		if type(w.UI.SelectTab) == "function" then
			pcall(w.UI.SelectTab, "Drive")
		end
		if type(w.UI.ShowDrive) == "function" then
			pcall(w.UI.ShowDrive, "console")
		end
		if type(w.Driver) == "table" and type(w.Driver.RefreshNow) == "function" then
			pcall(w.Driver.RefreshNow)
		end
	end

	-- a step card of a path (Replay, then Start at the step); class: the player class the secondary pill is chosen by
	local function step(w, path, n, class)
		local D = mod(w, "UI.Tutorial.Data")
		local real = D and D.PlayerClass
		if class and D then D.PlayerClass = function() return class end end
		w.UI.Tutorial.Replay(path)
		local okStart = n == 1 or w.UI.Tutorial.Start(path, n)
		if class and D then D.PlayerClass = real end
		if not okStart then return "the " .. path .. " step " .. n .. " card did not show" end
		return true
	end

	-- the practice card at a stage (the tutorial's step card follows it: portal -> step 3, trade -> step 4); "done": the
	-- card's own last stage, drawn by itself (in the tutorial the celebration takes over at once)
	local function practice(w, stage)
		local P = mod(w, "UI.Tutorial.Practice")
		if stage == "done" then
			hideAll(w)
			P.Start()
			P.Advance() P.Advance() P.Advance()
			return P.State().stage == "complete" or "the practice card did not reach its last stage"
		end
		w.UI.Tutorial.Replay("rider")
		w.UI.Tutorial.StartPractice()
		if stage == "portal" or stage == "trade" then P.Advance() end
		if stage == "trade" then P.Advance() end
		return P.State().stage == (stage == "ready" and "ready" or stage) or ("the practice card did not reach " .. stage)
	end

	local SCENES = {
		{ "home_tutorial_rider_1", "rider", "First Ride Tutorial: Rider step 1 card, ring, and pointer on Home", function(w) return step(w, "rider", 1) end },
		{ "home_tutorial_rider_1_mage", "rider", "First Ride Tutorial: Rider step 1 card for a Mage (the Eats pill)", function(w) return step(w, "rider", 1, "MAGE") end },
		{ "home_tutorial_rider_1_other", "rider", "First Ride Tutorial: Rider step 1 card for other classes (the Practice pill)", function(w) return step(w, "rider", 1, "PRIEST") end },
		{ "home_tutorial_rider_2", "rider", "First Ride Tutorial: Rider step 2 card (press Summon me)", function(w) return step(w, "rider", 2) end },
		{ "home_tutorial_practice", "rider", "First Ride Tutorial: Practice driver card on Home", function(w) return practice(w, "ready") end },
		{ "home_tutorial_practice_portal", "rider", "First Ride Tutorial: Practice card at the portal, step 3 card", function(w) return practice(w, "portal") end },
		{ "home_tutorial_practice_trade", "rider", "First Ride Tutorial: Practice card at the trade, step 4 card", function(w) return practice(w, "trade") end },
		{ "home_tutorial_practice_done", "rider", "First Ride Tutorial: Practice card's last stage", function(w) return practice(w, "done") end },
		{ "home_tutorial_eats_1", "rider", "First Ride Tutorial: Mage Eats step 1 card", function(w) return step(w, "eats", 1) end },
		{ "home_tutorial_eats_2", "rider", "First Ride Tutorial: Mage Eats step 2 card", function(w) return step(w, "eats", 2) end },
		{ "home_tutorial_eats_3", "rider", "First Ride Tutorial: Mage Eats step 3 card", function(w) return step(w, "eats", 3) end },
		{ "home_tutorial_celebrate", "rider", "First Ride Tutorial: First ride celebration card", function(w)
			hideAll(w)
			local ov = mod(w, "UI.Tutorial.Overlay")
			if not (ov and ov.ShowCelebrate(function() ov.HideAll() end)) then
				return "the tutorial celebration card did not show"
			end
			return true
		end },
		{ "home_tutorial_rider_4", "rider", "First Ride Tutorial: Rider step 4 card (trade the driver)", function(w) return step(w, "rider", 4) end },
		-- the Drive tab scenes last (a console_ id puts them in the button gates' console group; the gate walk never calls hide)
		{ "console_tutorial_driver_1", "driver", "First Ride Tutorial: Warlock Driver step 1 card on Drive tab", function(w) return step(w, "driver", 1) end },
		{ "console_tutorial_driver_2", "driver", "First Ride Tutorial: Warlock Driver step 2 card (set a price)", function(w) return step(w, "driver", 2) end },
		{ "console_tutorial_driver_3", "driver", "First Ride Tutorial: Warlock Driver step 3 card (accept a request)", function(w) return step(w, "driver", 3) end },
		{ "console_tutorial_driver_4", "driver", "First Ride Tutorial: Warlock Driver step 4 card (cast the summon), no ring on the secure button", function(w) return step(w, "driver", 4) end },
	}
	for _, sc in ipairs(SCENES) do
		local id, side, title, show = sc[1], sc[2], sc[3], sc[4]
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
			id = id,
			side = side,
			title = title,
			run = function(w)
				if side == "driver" then openDrive(w) else openHome(w) end
				return show(w)
			end,
			hide = function(w) hideAll(w) end,
		}
		added[#added + 1] = id
	end

	return added
end

return X
