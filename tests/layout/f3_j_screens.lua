-- Layout scene for the What's new card (UI.WhatsNew), FIX3 group J. Installed by tests/layout/extra_screens.lua at its end
-- (X.install calls this file's install), so it works alone (--screen whatsnew) and inside a whole sweep.
--   whatsnew  (2.8.0) the small update card (title, time saved, one news line, [Read more], the x), beside the open phone
--   whatsnew_list  the card opened by [Read more]: the longest entry of UI.WhatsNew.NOTES (three long lines)
--   whatsnew_list_251  (2.5.1) the card for 2.5.1 opened: its three lines (a page you chose to read, as whatsnew_list)
--   whatsnew_list_252  (2.5.2) the card for 2.5.2 opened: its two lines (as whatsnew_list_251)
--   whatsnew_list_253  (2.5.3) the card for 2.5.3 opened: its three lines (as whatsnew_list_251)
--   whatsnew_list_260  (2.6.0) the card for 2.6.0 opened: its three lines (as whatsnew_list_251)
-- Returns install(L, W): adds the screen, returns the ids it added.
local X = {}

-- in a whole sweep the scenes before this one (the floating button's, the mid-flight card's) leave their windows up: the
-- stage is cleared of Wuber's other windows first, so the card is judged against the phone alone
local shownWas, stageGame

-- (break test) the Daylight sweep (WUBER_LAYOUT_DAYLIGHT): the card keeps clear of Daylight UI's party frames too, and beside
-- the unfolded phone there is no such place at these sizes: the card waits (not seen) until there is room. That is a shot this
-- size does not have (a note), not a broken run; anywhere else a card that does not show stays a broken run.
local function notShown(M)
	if os.getenv("WUBER_LAYOUT_DAYLIGHT") and type(M.NoRoom) == "function" and M.NoRoom() then
		return "doesn't unfold here: with Daylight UI's party frames up the card waits for room beside the unfolded phone"
	end
	return "the What's new card did not show"
end
local function clearStage(w)
	stageGame = w
	-- the driver's big button is held away (its saved "shown" choice) while the shot is up, then given back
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
	local okf, IF = pcall(w.Mod, "UI.InFlight")
	if okf and type(IF) == "table" and type(IF.Hide) == "function" then pcall(IF.Hide) end
	local btn = type(DR) == "table" and DR.button
	if type(btn) == "table" and type(btn.Hide) == "function" then pcall(btn.Hide, btn) end
end
local function restoreStage(w)
	if shownWas == nil then return end
	local okc, Cast = pcall(w.Mod, "Drive.Cast")
	local b = okc and type(Cast) == "table" and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
	if type(b) == "table" then if shownWas == "nil" then b.shown = nil else b.shown = shownWas end end
	shownWas = nil
end

function X.install(L, W)
	local added = {}
	local ok, M = pcall(W.Mod, "UI.WhatsNew")
	if not (ok and type(M) == "table" and type(M.Show) == "function" and type(M.Longest) == "function") then return added end
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "whatsnew", side = "rider", unfold = true,
		title = "What's new card: the small update card (title, time saved, news line, Read more), over the phone",
		run = function(w)
			w.db.coach = true
			local okc, Coach = pcall(w.Mod, "UI.Coach") -- the first-open marks may be up already: stop them (as the tip card's scene does)
			if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			-- the tour applies the fold after this run (the phone widens when unfolded): do it now, so the card is placed beside the final phone
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			clearStage(w)
			local v = M.Longest()
			if not v then return "UI.WhatsNew has no entry" end
			if not M.Show(v) then return notShown(M) end
			return true
		end,
		hide = function()
			M.Hide()
			if stageGame then restoreStage(stageGame) end
		end }
	added[#added + 1] = "whatsnew"
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "whatsnew_list", side = "rider", unfold = true,
		title = "What's new card opened by [See what's new]: the longest entry (three long lines), over the phone",
		run = function(w)
			w.db.coach = true
			local okc, Coach = pcall(w.Mod, "UI.Coach") -- the first-open marks may be up already: stop them (as the tip card's scene does)
			if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			-- the tour applies the fold after this run (the phone widens when unfolded): do it now, so the card is placed beside the final phone
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			clearStage(w)
			local v = M.Longest()
			if not v then return "UI.WhatsNew has no entry" end
			if not M.Show(v, true) then return notShown(M) end
			return true
		end,
		hide = function()
			M.Hide()
			if stageGame then restoreStage(stageGame) end
		end }
	added[#added + 1] = "whatsnew_list"
	-- (2.5.3) the card for 2.5.3 opened (its three lines), so its words are drawn in the sweep (not only the longest entry's)
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "whatsnew_list_253", side = "rider", unfold = true,
		title = "What's new card for 2.5.3 opened by [See what's new], over the phone",
		run = function(w)
			w.db.coach = true
			local okc, Coach = pcall(w.Mod, "UI.Coach")
			if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			clearStage(w)
			if not (type(M.NOTES) == "table" and M.NOTES["2.5.3"]) then return "UI.WhatsNew has no 2.5.3 entry" end
			if not M.Show("2.5.3", true) then return notShown(M) end
			return true
		end,
		hide = function()
			M.Hide()
			if stageGame then restoreStage(stageGame) end
		end }
	added[#added + 1] = "whatsnew_list_253"
	-- (2.6.0) the card for 2.6.0 opened (its three lines), so its words are drawn in the sweep (not only the longest entry's)
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "whatsnew_list_260", side = "rider", unfold = true,
		title = "What's new card for 2.6.0 opened by [See what's new], over the phone",
		run = function(w)
			w.db.coach = true
			local okc, Coach = pcall(w.Mod, "UI.Coach")
			if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			clearStage(w)
			if not (type(M.NOTES) == "table" and M.NOTES["2.6.0"]) then return "UI.WhatsNew has no 2.6.0 entry" end
			if not M.Show("2.6.0", true) then return notShown(M) end
			return true
		end,
		hide = function()
			M.Hide()
			if stageGame then restoreStage(stageGame) end
		end }
	added[#added + 1] = "whatsnew_list_260"
	-- (2.6.4) the card for 2.6.4 opened (its three lines), so its words are drawn in the sweep (not only the longest entry's)
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "whatsnew_list_264", side = "rider", unfold = true,
		title = "What's new card for 2.6.4 opened by [See what's new], over the phone",
		run = function(w)
			w.db.coach = true
			local okc, Coach = pcall(w.Mod, "UI.Coach")
			if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			clearStage(w)
			if not (type(M.NOTES) == "table" and M.NOTES["2.6.4"]) then return "UI.WhatsNew has no 2.6.4 entry" end
			if not M.Show("2.6.4", true) then return notShown(M) end
			return true
		end,
		hide = function()
			M.Hide()
			if stageGame then restoreStage(stageGame) end
		end }
	added[#added + 1] = "whatsnew_list_264"
	-- (2.6.5) the card for 2.6.5 opened (its three lines), so its words are drawn in the sweep (not only the longest entry's)
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "whatsnew_list_265", side = "rider", unfold = true,
		title = "What's new card for 2.6.5 opened by [See what's new], over the phone",
		run = function(w)
			w.db.coach = true
			local okc, Coach = pcall(w.Mod, "UI.Coach")
			if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			clearStage(w)
			if not (type(M.NOTES) == "table" and M.NOTES["2.6.5"]) then return "UI.WhatsNew has no 2.6.5 entry" end
			if not M.Show("2.6.5", true) then return notShown(M) end
			return true
		end,
		hide = function()
			M.Hide()
			if stageGame then restoreStage(stageGame) end
		end }
	added[#added + 1] = "whatsnew_list_265"
	-- (2.7.0) the card for 2.7.0 opened (its three lines), so its words are drawn in the sweep (not only the longest entry's)
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "whatsnew_list_270", side = "rider", unfold = true,
		title = "What's new card for 2.7.0 opened by [See what's new], over the phone",
		run = function(w)
			w.db.coach = true
			local okc, Coach = pcall(w.Mod, "UI.Coach")
			if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			clearStage(w)
			if not (type(M.NOTES) == "table" and M.NOTES["2.7.0"]) then return "UI.WhatsNew has no 2.7.0 entry" end
			if not M.Show("2.7.0", true) then return notShown(M) end
			return true
		end,
		hide = function()
			M.Hide()
			if stageGame then restoreStage(stageGame) end
		end }
	added[#added + 1] = "whatsnew_list_270"
	-- (2.7.5) the card for 2.7.5 opened (its three lines), so its words are drawn in the sweep (not only the longest entry's)
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "whatsnew_list_275", side = "rider", unfold = true,
		title = "What's new card for 2.7.5 opened by [See what's new], over the phone",
		run = function(w)
			w.db.coach = true
			local okc, Coach = pcall(w.Mod, "UI.Coach")
			if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			clearStage(w)
			if not (type(M.NOTES) == "table" and M.NOTES["2.7.5"]) then return "UI.WhatsNew has no 2.7.5 entry" end
			if not M.Show("2.7.5", true) then return notShown(M) end
			return true
		end,
		hide = function()
			M.Hide()
			if stageGame then restoreStage(stageGame) end
		end }
	added[#added + 1] = "whatsnew_list_275"
	-- (2.9.2) the card for 2.9.2 opened (its three lines), so its words are drawn in the sweep (not only the longest entry's)
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "whatsnew_list_292", side = "rider", unfold = true,
		title = "What's new card for 2.9.2 opened by [See what's new], over the phone",
		run = function(w)
			w.db.coach = true
			local okc, Coach = pcall(w.Mod, "UI.Coach")
			if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			clearStage(w)
			if not (type(M.NOTES) == "table" and M.NOTES["2.9.2"]) then return "UI.WhatsNew has no 2.9.2 entry" end
			if not M.Show("2.9.2", true) then return notShown(M) end
			return true
		end,
		hide = function()
			M.Hide()
			if stageGame then restoreStage(stageGame) end
		end }
	added[#added + 1] = "whatsnew_list_292"
	local saved280 -- the 2.8.0 entry the word-set shots put back
	-- (2.8.0) word set A of the 2.8.0 card opened (its three lines), so every set's words are drawn in the sweep
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "whatsnew_list_280a", side = "rider", unfold = true,
		title = "What's new card for 2.8.0, word set A, opened by [See what's new], over the phone",
		run = function(w)
			w.db.coach = true
			local okc, Coach = pcall(w.Mod, "UI.Coach")
			if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			clearStage(w)
			if not (type(M.SETS280) == "table" and M.SETS280.A and type(M.NOTES) == "table") then return "UI.WhatsNew has no 2.8.0 word set A" end
			saved280 = saved280 or { M.NOTES["2.8.0"] }
			M.NOTES["2.8.0"] = M.SETS280.A
			if not M.Show("2.8.0", true) then return notShown(M) end
			return true
		end,
		hide = function()
			M.Hide()
			if saved280 then M.NOTES["2.8.0"] = saved280[1]; saved280 = nil end
			if stageGame then restoreStage(stageGame) end
		end }
	added[#added + 1] = "whatsnew_list_280a"
	-- (2.8.0) word set B of the 2.8.0 card opened (its three lines), so every set's words are drawn in the sweep
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "whatsnew_list_280b", side = "rider", unfold = true,
		title = "What's new card for 2.8.0, word set B, opened by [See what's new], over the phone",
		run = function(w)
			w.db.coach = true
			local okc, Coach = pcall(w.Mod, "UI.Coach")
			if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			clearStage(w)
			if not (type(M.SETS280) == "table" and M.SETS280.B and type(M.NOTES) == "table") then return "UI.WhatsNew has no 2.8.0 word set B" end
			saved280 = saved280 or { M.NOTES["2.8.0"] }
			M.NOTES["2.8.0"] = M.SETS280.B
			if not M.Show("2.8.0", true) then return notShown(M) end
			return true
		end,
		hide = function()
			M.Hide()
			if saved280 then M.NOTES["2.8.0"] = saved280[1]; saved280 = nil end
			if stageGame then restoreStage(stageGame) end
		end }
	added[#added + 1] = "whatsnew_list_280b"
	-- (2.8.0) word set C of the 2.8.0 card opened (its three lines), so every set's words are drawn in the sweep
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "whatsnew_list_280c", side = "rider", unfold = true,
		title = "What's new card for 2.8.0, word set C, opened by [See what's new], over the phone",
		run = function(w)
			w.db.coach = true
			local okc, Coach = pcall(w.Mod, "UI.Coach")
			if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			clearStage(w)
			if not (type(M.SETS280) == "table" and M.SETS280.C and type(M.NOTES) == "table") then return "UI.WhatsNew has no 2.8.0 word set C" end
			saved280 = saved280 or { M.NOTES["2.8.0"] }
			M.NOTES["2.8.0"] = M.SETS280.C
			if not M.Show("2.8.0", true) then return notShown(M) end
			return true
		end,
		hide = function()
			M.Hide()
			if saved280 then M.NOTES["2.8.0"] = saved280[1]; saved280 = nil end
			if stageGame then restoreStage(stageGame) end
		end }
	added[#added + 1] = "whatsnew_list_280c"
	return added
end

return X
