-- Layout scenes for the First Ride Tutorial (UI.Tutorial.{Data,Practice,Overlay,Core}).
-- Installed by tests/layout/extra_screens.lua at its end.
--   home_tutorial_rider_1        Home open with Rider step 1 card, ring, and pointer
--   home_tutorial_practice Home open with Practice driver card visible
--   console_tutorial_driver_1       Drive tab open with Warlock Driver step 1 card
--   home_tutorial_eats_1         Eats step 1 card
--   home_tutorial_celebrate      First ride celebration card visible
--   home_tutorial_rider_4        Rider step 4 card (the longest rider text)
--   console_tutorial_driver_4       Driver step 4 card (secure summon button: words only, no ring)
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

	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "home_tutorial_rider_1",
		side = "rider",
		title = "First Ride Tutorial: Rider step 1 card, ring, and pointer on Home",
		run = function(w)
			openHome(w)
			w.UI.Tutorial.Replay("rider")
			return true
		end,
		hide = function(w) hideAll(w) end,
	}
	added[#added + 1] = "home_tutorial_rider_1"

	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "home_tutorial_practice",
		side = "rider",
		title = "First Ride Tutorial: Practice driver card on Home",
		run = function(w)
			openHome(w)
			hideAll(w)
			w.UI.Tutorial.StartPractice()
			return true
		end,
		hide = function(w) hideAll(w) end,
	}
	added[#added + 1] = "home_tutorial_practice"

	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "home_tutorial_eats_1",
		side = "rider",
		title = "First Ride Tutorial: Mage Eats step 1 card",
		run = function(w)
			openHome(w)
			w.UI.Tutorial.Replay("eats")
			return true
		end,
		hide = function(w) hideAll(w) end,
	}
	added[#added + 1] = "home_tutorial_eats_1"

	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "home_tutorial_celebrate",
		side = "rider",
		title = "First Ride Tutorial: First ride celebration card",
		run = function(w)
			openHome(w)
			hideAll(w)
			local ov = mod(w, "UI.Tutorial.Overlay")
			if not (ov and ov.ShowCelebrate(function() ov.HideAll() end)) then
				return "the tutorial celebration card did not show"
			end
			return true
		end,
		hide = function(w) hideAll(w) end,
	}
	added[#added + 1] = "home_tutorial_celebrate"

	-- (2.9.0 review) the longest step texts: rider step 4 (the trade line) and driver step 4 (the secure summon button:
	-- the card points with words only, no ring)
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "home_tutorial_rider_4",
		side = "rider",
		title = "First Ride Tutorial: Rider step 4 card (trade the driver)",
		run = function(w)
			openHome(w)
			w.UI.Tutorial.Replay("rider")
			if not w.UI.Tutorial.Start("rider", 4) then return "the rider step 4 card did not show" end
			return true
		end,
		hide = function(w) hideAll(w) end,
	}
	added[#added + 1] = "home_tutorial_rider_4"

	-- the Drive tab scenes last (a console_ id puts them in the button gates' console group; the gate walk never calls hide)
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "console_tutorial_driver_1",
		side = "driver",
		title = "First Ride Tutorial: Warlock Driver step 1 card on Drive tab",
		run = function(w)
			local c = w.Char()
			c.place = c.place or "Orgrimmar"
			c.price = c.price or 5000
			openDrive(w)
			w.UI.Tutorial.Replay("driver")
			return true
		end,
		hide = function(w) hideAll(w) end,
	}
	added[#added + 1] = "console_tutorial_driver_1"

	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "console_tutorial_driver_4",
		side = "driver",
		title = "First Ride Tutorial: Warlock Driver step 4 card (cast the summon), no ring on the secure button",
		run = function(w)
			local c = w.Char()
			c.place = c.place or "Orgrimmar"
			c.price = c.price or 5000
			openDrive(w)
			w.UI.Tutorial.Replay("driver")
			if not w.UI.Tutorial.Start("driver", 4) then return "the driver step 4 card did not show" end
			return true
		end,
		hide = function(w) hideAll(w) end,
	}
	added[#added + 1] = "console_tutorial_driver_4"

	return added
end

return X
