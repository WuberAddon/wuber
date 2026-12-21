-- Wuber Lab (developer only, never ship): AutoLayout2.lua, the second half of the Auto check's rows for the layout check's
-- screens (see AutoLayout.lua for what they are and how they differ from the layout check's copies): the scenes of
-- tests/layout/sheet_states.lua, gf_b1_screens.lua, f3_j_screens.lua, weekly_screens.lua, eats_screens.lua, clickers_offline_screens.lua, rider_wait_screens.lua, clickers_tab_screens.lua, dec_n_screens.lua, left_early_screens.lua, toast_fit_screens.lua, dec_r_screens.lua, rem_screens.lua, d4_d_screens.lua, gf_b2/gf_d_screens.lua, stow_screens.lua, hide_names_screens.lua, baller_screens.lua, the GLOW UP ones (glow_up_rider_screens.lua, glow_up_screens.lua) and size_screens.lua,
-- then pay_part (extra_screens.lua's; LAST on purpose: it leaves a ride under way, and a row after it that needs none, the tip
-- card, would be skipped). lab/AUTO-COVERAGE.md has the table of ids.
--
-- Everything a row changes besides the tour's shot stubs is put back by a function handed to KIT.undo (run by L.PhotoReset, before
-- every screen and at the end of the tour), or by this file's own putBack (the Simple mode, the saved rank, the rank card).
-- Nothing is sent: the tour has every sender stubbed; the only clicks are a named, local OnClick through X.press (the Undo toast).
-- Needs a full game restart (new files).

local _, L = ...

local KIT = L.AutoLayoutKit
if not KIT then return end -- (AutoLayout.lua comes first in the TOC)

local K, P, X = L.PhotoKit, L.PhotoShotKit, L.AutoKit
local mod, shotStub = P.mod, P.shotStub
local screen, tourScreen, runOf, hookOf, hookIf, timing = KIT.screen, KIT.tourScreen, KIT.runOf, KIT.hookOf, KIT.hookIf, KIT.timing
local haveTour, gate, undo, realOf = KIT.haveTour, KIT.gate, KIT.undo, KIT.realOf

local function refreshUI(w)
	if type(w.UI) == "table" and type(w.UI.RefreshNow) == "function" then pcall(w.UI.RefreshNow) end
	if type(w.Driver) == "table" and type(w.Driver.RefreshNow) == "function" then pcall(w.Driver.RefreshNow) end
end

---------------------------------------------------------------------------
-- tests/layout/sheet_states.lua: the Report a bug sheet over the states the bug hunt found it wrong in
---------------------------------------------------------------------------

for _, count in ipairs({ 1, 2 }) do
	local id = count == 1 and "console_last_ride_one" or "console_last_ride"
	screen({ id = id, side = "driver", unfold = true,
		title = "Driver console: Last ride status strip (" .. count .. " to go)",
		need = gate("Last ride status strip (Drive.LastRide, the tour's console_open)", function(W)
			return type(W.Drive) == "table" and type(W.Drive.LastRide) == "function" and haveTour("console_open")
		end),
		run = function(w)
			local dr = w.Drive
			if shotStub(dr, "LastRide", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(dr, "UnfinishedCount", function() return count end)
			local r = runOf("console_open")(w)
			if r ~= true then return r end
			refreshUI(w)
			return true
		end,
		hide = function()
			local b = tourScreen("console_open")
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
end

---------------------------------------------------------------------------
-- 2.6.3 step 14a (console_lead_whispered)
---------------------------------------------------------------------------

do
	local savedCustomers, savedReplied
	local function restoreCustomers(w)
		if not savedCustomers then return end
		local prev = savedCustomers
		local prevRep = savedReplied
		savedCustomers, savedReplied = nil, nil
		local dr = type(w) == "table" and w.Drive
		if type(dr) ~= "table" then return end
		if type(dr.customers) == "table" then
			for k in pairs(dr.customers) do dr.customers[k] = nil end
			for k, v in pairs(prev) do dr.customers[k] = v end
		else
			dr.customers = prev
		end
		if prevRep and type(dr.db) == "table" and type(dr.db.replied) == "table" then
			dr.db.replied[prevRep.k] = prevRep.v
		end
		refreshUI(w)
	end
	screen({ id = "console_lead_whispered", side = "driver", unfold = true,
		title = "Driver console: lead row with whispered chip",
		need = gate("the tour's console_open and Drive.Lead", function(W)
			return type(W.Drive) == "table" and type(W.Drive.Lead) == "function" and haveTour("console_open")
		end),
		run = function(w)
			local r = runOf("console_open")(w)
			if r ~= true then return r end
			local dr = w.Drive
			savedCustomers = {}
			if type(dr.customers) == "table" then
				for k, v in pairs(dr.customers) do
					savedCustomers[k] = v
					dr.customers[k] = nil
				end
			end
			undo(restoreCustomers)
			local c = dr.Lead("Dan Miller", "anyone doing summons today? need to get to Orgrimmar soon pls", "relay")
			if c then c.heardVia = "mia"; c.heardKind = "i" end
			if c and type(dr.ReplyNote) == "function" then dr.ReplyNote(c.name, true, nil, "auto") end
			local c2 = dr.Lead("Eva Stone", "WTB summon to Orgrimmar", "public")
			if c2 and type(dr.ReplyHeard) == "function" then
				local dk = w.Key(c2.name)
				savedReplied = { k = dk, v = type(dr.db) == "table" and type(dr.db.replied) == "table" and dr.db.replied[dk] or nil }
				dr.ReplyHeard(dk)
			end
			if c2 and type(dr.ReplyNote) == "function" then dr.ReplyNote(c2.name, true, nil, "hand") end
			refreshUI(w)
			return true
		end,
		hide = function()
			restoreCustomers(L.W())
			local b = tourScreen("console_open")
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
end

-- (the layout check calls Core.Flights.Reset first for sheet_fm_unknown, to forget the flights it knows: this Wuber has no
-- such function, and the Lab never wipes what a real game has learned, so the booking card is the tour's own)
for _, sc in ipairs({
	{ id = "sheet_fm_unknown", base = "confirm", title = "Report a bug sheet over the booking card (flight to the drivers not known): the page under the dim" },
	{ id = "sheet_done", base = "done_paid", title = "Report a bug sheet over the Done screen after a ride: the page under the dim" },
	{ id = "sheet_home_online", base = "home", title = "Report a bug sheet over Home with drivers online: the page under the dim" },
}) do
	local b0 = tourScreen(sc.base)
	local function closeSheet(w)
		local B = type(w) == "table" and type(w.UI) == "table" and w.UI.Bug
		if type(B) == "table" and type(B.Close) == "function" then pcall(B.Close) end
	end
	screen({ id = sc.id, side = b0 and b0.side or "rider", unfold = b0 and b0.unfold, title = sc.title,
		need = gate("Report a bug sheet (UI.Bug.Open, the tour's " .. sc.base .. ")", function(W)
			return type(W.UI) == "table" and type(W.UI.Bug) == "table" and type(W.UI.Bug.Open) == "function" and haveTour(sc.base)
		end),
		run = function(w)
			local r = runOf(sc.base)(w)
			if r ~= true then return r end
			local B = w.UI.Bug
			if type(B) ~= "table" or type(B.Open) ~= "function" then return "W.UI.Bug.Open is missing" end
			undo(closeSheet)
			B.Open()
			return true
		end,
		hide = function()
			closeSheet(L.W())
			local b = tourScreen(sc.base)
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
end

---------------------------------------------------------------------------
-- tests/layout/gf_b1_screens.lua: the driver console's Group Finder card and its sheet (gf_console_none, gf_console_still, sheet_gf_list)
---------------------------------------------------------------------------

-- Nothing here calls C_LFGList: the console's reads of the listing (On, MyListing, StillListed) and the Remove button's Delist are
-- stubbed for the shot (the tour's shot stubs put them back), so no listing is made or taken away and nothing reaches the network.
do
	local function closeGfSheet(w)
		local D = type(w) == "table" and w.Driver
		local sh = type(D) == "table" and D.ui and D.ui.sheets and D.ui.sheets.gflist
		if sh and sh.frame and sh.frame.Close then pcall(sh.frame.Close, sh.frame, true) end
	end
	for _, v in ipairs({
		{ "gf_console_none", false, false, "Driver console with the Group Finder on, not listed: the status line and the List me button" },
		{ "gf_console_still", true, false, "Driver console closed, still listed in the Group Finder: the longest reminder and Remove my listing" },
		{ "sheet_gf_list", false, true, "List me in the Group Finder sheet: the steps and the note with the longest place" },
	}) do
		local id, listed, sheet = v[1], v[2], v[3]
		screen({ id = id, side = "driver", unfold = true, declares = KIT.NO_UNFOLD, title = v[4],
			need = gate("Group Finder card (W.GroupFinder, W.Driver, the tour's console_closed)", function(W)
				return type(W.GroupFinder) == "table" and type(W.Driver) == "table" and haveTour("console_closed")
			end),
			run = function(w)
				local r = runOf("console_closed")(w)
				if r ~= true then return r end
				local GF = w.GroupFinder
				local csc = w.Driver.ui and w.Driver.ui.console and w.Driver.ui.console.scroll
				if csc and csc.ScrollTo then csc:ScrollTo(0, true) end
				shotStub(w.db, "groupFinder", true)
				shotStub(GF, "On", function() return true end)
				shotStub(GF, "MyListing", function() return listed end)
				shotStub(GF, "StillListed", function() return listed end)
				shotStub(GF, "Delist", function() return false end) -- never a real RemoveListing
				if sheet then
					local c = type(w.Char) == "function" and w.Char()
					if type(c) == "table" then
						local was = c.dest
						c.dest = "Feathermoon Stronghold"
						undo(function() c.dest = was end)
					end
					undo(closeGfSheet)
					if not w.Driver.ShowSheet("gflist") then return "the sheet did not open" end
				end
				if type(w.Fire) == "function" then w.Fire("GROUPFINDER") end
				refreshUI(w)
				if csc and csc.ScrollTo then csc:ScrollTo(0, true) end
				return true
			end,
			hide = function()
				closeGfSheet(L.W())
				local b = tourScreen("console_closed")
				if b and type(b.hide) == "function" then pcall(b.hide) end
			end })
	end
end

---------------------------------------------------------------------------
-- tests/layout/f3_j_screens.lua: the What's new card (whatsnew, whatsnew_list)
---------------------------------------------------------------------------

do
	-- in a whole run the scenes before this one (the floating button's, the mid-flight card's) leave their windows up: the stage is
	-- cleared of Wuber's other windows first, so the card is judged against the phone alone
	local shownWas
	local function bigButtonDB(w)
		local Cast = mod(w, "Drive.Cast")
		return Cast and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
	end
	local function clearStage(w)
		-- the driver's big button is held away (its saved "shown" choice) while the shot is up, then given back
		local b = bigButtonDB(w)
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
		local IF = mod(w, "UI.InFlight")
		if IF and type(IF.Hide) == "function" then pcall(IF.Hide) end
		-- (the big button may be a secure frame: never hidden here, only by Wuber's own refresh above)
		local btn = type(DR) == "table" and DR.button
		if type(btn) == "table" and type(btn.Hide) == "function" and not (type(btn.IsProtected) == "function" and btn:IsProtected()) then pcall(btn.Hide, btn) end
	end
	local function restoreStage(w)
		if shownWas == nil then return end
		local b = bigButtonDB(w)
		if type(b) == "table" then
			if shownWas == "nil" then b.shown = nil else b.shown = shownWas end
		end
		shownWas = nil
	end
	local function haveNews(W)
		local M = mod(W, "UI.WhatsNew")
		return M and type(M.Show) == "function" and type(M.Longest) == "function"
	end
	for _, v in ipairs({
		{ "whatsnew", false, "What's new card: the small update card (title, time saved, news line, Read more), over the phone" },
		{ "whatsnew_list", true, "What's new card opened by [See what's new]: the longest entry (three long lines), over the phone" },
	}) do
		screen({ id = v[1], side = "rider", unfold = true, title = v[3],
			need = gate("What's new card (UI.WhatsNew)", haveNews),
			run = function(w)
				local M = mod(w, "UI.WhatsNew")
				w.db.coach = true
				local Coach = mod(w, "UI.Coach") -- the first-open marks may be up already: stop them (as the tip card's scene does)
				if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
				w.UI.Show("home")
				-- the tour applies the fold after this run (the phone widens when unfolded): do it now, so the card is placed beside the final phone
				local F = w.UI.Fold
				if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
				undo(function(W) pcall(M.Hide) restoreStage(W) end)
				clearStage(w)
				local e = M.Longest()
				if not e then return "UI.WhatsNew has no entry" end
				if not (v[2] and M.Show(e, true) or (not v[2] and M.Show(e))) then return "the What's new card did not show" end
				return true
			end,
			hide = function()
				local W = L.W()
				local M = mod(W, "UI.WhatsNew")
				if M then pcall(M.Hide) end
				restoreStage(W)
			end })
	end
	-- (2.5.1) the card for 2.5.1 opened: its three lines
	screen({ id = "whatsnew_list_251", side = "rider", unfold = true,
		title = "What's new card for 2.5.1 opened by [See what's new], over the phone",
		need = gate("What's new card for 2.5.1 (UI.WhatsNew.NOTES)", function(W)
			local M = mod(W, "UI.WhatsNew")
			return haveNews(W) and type(M.NOTES) == "table" and M.NOTES["2.5.1"] ~= nil
		end),
		run = function(w)
			local M = mod(w, "UI.WhatsNew")
			w.db.coach = true
			local Coach = mod(w, "UI.Coach")
			if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			undo(function(W) pcall(M.Hide) restoreStage(W) end)
			clearStage(w)
			if not M.Show("2.5.1", true) then return "the What's new card did not show" end
			return true
		end,
		hide = function()
			local W = L.W()
			local M = mod(W, "UI.WhatsNew")
			if M then pcall(M.Hide) end
			restoreStage(W)
		end })
	-- (2.5.2) the card for 2.5.2 opened: its two lines
	screen({ id = "whatsnew_list_252", side = "rider", unfold = true,
		title = "What's new card for 2.5.2 opened by [See what's new], over the phone",
		need = gate("What's new card for 2.5.2 (UI.WhatsNew.NOTES)", function(W)
			local M = mod(W, "UI.WhatsNew")
			return haveNews(W) and type(M.NOTES) == "table" and M.NOTES["2.5.2"] ~= nil
		end),
		run = function(w)
			local M = mod(w, "UI.WhatsNew")
			w.db.coach = true
			local Coach = mod(w, "UI.Coach")
			if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			undo(function(W) pcall(M.Hide) restoreStage(W) end)
			clearStage(w)
			if not M.Show("2.5.2", true) then return "the What's new card did not show" end
			return true
		end,
		hide = function()
			local W = L.W()
			local M = mod(W, "UI.WhatsNew")
			if M then pcall(M.Hide) end
			restoreStage(W)
		end })
	-- (2.5.3) the card for 2.5.3 opened: its three lines
	screen({ id = "whatsnew_list_253", side = "rider", unfold = true,
		title = "What's new card for 2.5.3 opened by [See what's new], over the phone",
		need = gate("What's new card for 2.5.3 (UI.WhatsNew.NOTES)", function(W)
			local M = mod(W, "UI.WhatsNew")
			return haveNews(W) and type(M.NOTES) == "table" and M.NOTES["2.5.3"] ~= nil
		end),
		run = function(w)
			local M = mod(w, "UI.WhatsNew")
			w.db.coach = true
			local Coach = mod(w, "UI.Coach")
			if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			undo(function(W) pcall(M.Hide) restoreStage(W) end)
			clearStage(w)
			if not M.Show("2.5.3", true) then return "the What's new card did not show" end
			return true
		end,
		hide = function()
			local W = L.W()
			local M = mod(W, "UI.WhatsNew")
			if M then pcall(M.Hide) end
			restoreStage(W)
		end })
	-- (2.6.0) the card for 2.6.0 opened: its three lines
	screen({ id = "whatsnew_list_260", side = "rider", unfold = true,
		title = "What's new card for 2.6.0 opened by [See what's new], over the phone",
		need = gate("What's new card for 2.6.0 (UI.WhatsNew.NOTES)", function(W)
			local M = mod(W, "UI.WhatsNew")
			return haveNews(W) and type(M.NOTES) == "table" and M.NOTES["2.6.0"] ~= nil
		end),
		run = function(w)
			local M = mod(w, "UI.WhatsNew")
			w.db.coach = true
			local Coach = mod(w, "UI.Coach")
			if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			undo(function(W) pcall(M.Hide) restoreStage(W) end)
			clearStage(w)
			if not M.Show("2.6.0", true) then return "the What's new card did not show" end
			return true
		end,
		hide = function()
			local W = L.W()
			local M = mod(W, "UI.WhatsNew")
			if M then pcall(M.Hide) end
			restoreStage(W)
		end })
	-- (2.6.4) the card for 2.6.4 opened: its three lines
	screen({ id = "whatsnew_list_264", side = "rider", unfold = true,
		title = "What's new card for 2.6.4 opened by [See what's new], over the phone",
		need = gate("What's new card for 2.6.4 (UI.WhatsNew.NOTES)", function(W)
			local M = mod(W, "UI.WhatsNew")
			return haveNews(W) and type(M.NOTES) == "table" and M.NOTES["2.6.4"] ~= nil
		end),
		run = function(w)
			local M = mod(w, "UI.WhatsNew")
			w.db.coach = true
			local Coach = mod(w, "UI.Coach")
			if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			undo(function(W) pcall(M.Hide) restoreStage(W) end)
			clearStage(w)
			if not M.Show("2.6.4", true) then return "the What's new card did not show" end
			return true
		end,
		hide = function()
			local W = L.W()
			local M = mod(W, "UI.WhatsNew")
			if M then pcall(M.Hide) end
			restoreStage(W)
		end })
	-- (2.6.5) the card for 2.6.5 opened: its three lines
	screen({ id = "whatsnew_list_265", side = "rider", unfold = true,
		title = "What's new card for 2.6.5 opened by [See what's new], over the phone",
		need = gate("What's new card for 2.6.5 (UI.WhatsNew.NOTES)", function(W)
			local M = mod(W, "UI.WhatsNew")
			return haveNews(W) and type(M.NOTES) == "table" and M.NOTES["2.6.5"] ~= nil
		end),
		run = function(w)
			local M = mod(w, "UI.WhatsNew")
			w.db.coach = true
			local Coach = mod(w, "UI.Coach")
			if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			undo(function(W) pcall(M.Hide) restoreStage(W) end)
			clearStage(w)
			if not M.Show("2.6.5", true) then return "the What's new card did not show" end
			return true
		end,
		hide = function()
			local W = L.W()
			local M = mod(W, "UI.WhatsNew")
			if M then pcall(M.Hide) end
			restoreStage(W)
		end })
	-- (2.7.0) the card for 2.7.0 opened: its three lines
	screen({ id = "whatsnew_list_270", side = "rider", unfold = true,
		title = "What's new card for 2.7.0 opened by [See what's new], over the phone",
		need = gate("What's new card for 2.7.0 (UI.WhatsNew.NOTES)", function(W)
			local M = mod(W, "UI.WhatsNew")
			return haveNews(W) and type(M.NOTES) == "table" and M.NOTES["2.7.0"] ~= nil
		end),
		run = function(w)
			local M = mod(w, "UI.WhatsNew")
			w.db.coach = true
			local Coach = mod(w, "UI.Coach")
			if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			undo(function(W) pcall(M.Hide) restoreStage(W) end)
			clearStage(w)
			if not M.Show("2.7.0", true) then return "the What's new card did not show" end
			return true
		end,
		hide = function()
			local W = L.W()
			local M = mod(W, "UI.WhatsNew")
			if M then pcall(M.Hide) end
			restoreStage(W)
		end })
	-- (2.7.5) the card for 2.7.5 opened: its three lines
	screen({ id = "whatsnew_list_275", side = "rider", unfold = true,
		title = "What's new card for 2.7.5 opened by [See what's new], over the phone",
		need = gate("What's new card for 2.7.5 (UI.WhatsNew.NOTES)", function(W)
			local M = mod(W, "UI.WhatsNew")
			return haveNews(W) and type(M.NOTES) == "table" and M.NOTES["2.7.5"] ~= nil
		end),
		run = function(w)
			local M = mod(w, "UI.WhatsNew")
			w.db.coach = true
			local Coach = mod(w, "UI.Coach")
			if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			undo(function(W) pcall(M.Hide) restoreStage(W) end)
			clearStage(w)
			if not M.Show("2.7.5", true) then return "the What's new card did not show" end
			return true
		end,
		hide = function()
			local W = L.W()
			local M = mod(W, "UI.WhatsNew")
			if M then pcall(M.Hide) end
			restoreStage(W)
		end })
	-- (2.9.2) the card for 2.9.2 opened: its three lines
	screen({ id = "whatsnew_list_292", side = "rider", unfold = true,
		title = "What's new card for 2.9.2 opened by [See what's new], over the phone",
		need = gate("What's new card for 2.9.2 (UI.WhatsNew.NOTES)", function(W)
			local M = mod(W, "UI.WhatsNew")
			return haveNews(W) and type(M.NOTES) == "table" and M.NOTES["2.9.2"] ~= nil
		end),
		run = function(w)
			local M = mod(w, "UI.WhatsNew")
			w.db.coach = true
			local Coach = mod(w, "UI.Coach")
			if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
			w.UI.Show("home")
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			undo(function(W) pcall(M.Hide) restoreStage(W) end)
			clearStage(w)
			if not M.Show("2.9.2", true) then return "the What's new card did not show" end
			return true
		end,
		hide = function()
			local W = L.W()
			local M = mod(W, "UI.WhatsNew")
			if M then pcall(M.Hide) end
			restoreStage(W)
		end })
	-- (2.8.0) the three word sets of the 2.8.0 card (A plain, B fun, C short), each opened: the maintainer picks one, so all
	-- three are looked at; the shown set is put back on hide (UI.WhatsNew.SETS280, NOTES["2.8.0"]; nothing in WuberDB)
	for _, set in ipairs({ "A", "B", "C" }) do
		local saved280
		local function put280(M)
			if saved280 then M.NOTES["2.8.0"] = saved280[1]; saved280 = nil end
		end
		screen({ id = "whatsnew_list_280" .. set:lower(), side = "rider", unfold = true,
			title = "What's new card for 2.8.0, word set " .. set .. ", opened by [See what's new], over the phone",
			need = gate("What's new card for 2.8.0, word set " .. set .. " (UI.WhatsNew.SETS280)", function(W)
				local M = mod(W, "UI.WhatsNew")
				return haveNews(W) and type(M.NOTES) == "table" and type(M.SETS280) == "table" and M.SETS280[set] ~= nil
			end),
			run = function(w)
				local M = mod(w, "UI.WhatsNew")
				w.db.coach = true
				local Coach = mod(w, "UI.Coach")
				if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
				w.UI.Show("home")
				local F = w.UI.Fold
				if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
				undo(function(W) pcall(M.Hide) put280(M) restoreStage(W) end)
				clearStage(w)
				saved280 = saved280 or { M.NOTES["2.8.0"] }
				M.NOTES["2.8.0"] = M.SETS280[set]
				if not M.Show("2.8.0", true) then return "the What's new card did not show" end
				return true
			end,
			hide = function()
				local W = L.W()
				local M = mod(W, "UI.WhatsNew")
				if M then pcall(M.Hide) put280(M) end
				restoreStage(W)
			end })
	end
end

---------------------------------------------------------------------------
-- tests/layout/weekly_screens.lua: the weekly recap card (2.6.0: weekly, weekly_list, weekly_empty), folded only, demo
-- numbers that are never saved; the Wuber window shut and the driver's big button held away, as the What's new rows do
---------------------------------------------------------------------------

do
	local DEMO = {
		week = { rides = 12, saved = 5400, about = true, topDriver = "Mia", topDriverN = 5, summons = 23, riders = 17, gold = 240000 },
		rank = { label = "Cabbie", n = 41, nextAt = 50, nextLabel = "Black Cab", gained = 9 },
	}
	local shownWas
	local function bigButtonDB(w)
		local Cast = mod(w, "Drive.Cast")
		return Cast and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
	end
	local function clearStage(w)
		w.db.coach = true
		local Coach = mod(w, "UI.Coach")
		if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
		if type(w.UI.Toggle) == "function" then pcall(w.UI.Toggle, false) end
		for _, name in ipairs({ "UI.WhatsNew", "UI.InFlight" }) do
			local M = mod(w, name)
			if M and type(M.Hide) == "function" then pcall(M.Hide) end
		end
		local b = bigButtonDB(w)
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
		if type(btn) == "table" and type(btn.Hide) == "function" and not (type(btn.IsProtected) == "function" and btn:IsProtected()) then pcall(btn.Hide, btn) end
	end
	local function restoreStage(w)
		if shownWas == nil then return end
		local b = bigButtonDB(w)
		if type(b) == "table" then
			if shownWas == "nil" then b.shown = nil else b.shown = shownWas end
		end
		shownWas = nil
	end
	-- the demo's words in the game's language, as the layout check's scenes
	local function demo(w)
		local d = { week = {}, rank = {} }
		for k, v in pairs(DEMO.week) do d.week[k] = v end
		for k, v in pairs(DEMO.rank) do d.rank[k] = v end
		local ranks = type(w.RANKS) == "table" and w.RANKS or {}
		if ranks[2] and ranks[3] then d.rank.label, d.rank.nextLabel = ranks[2].label, ranks[3].label end
		local medals = {}
		for _, id in ipairs({ "rides5", "explorer", "weekend" }) do
			local info = type(w.MilestoneInfo) == "function" and w.MilestoneInfo(id) or nil
			medals[#medals + 1] = info and info.name or id
		end
		d.week.medals = medals
		return d
	end
	local function haveWeekly(W)
		local M = mod(W, "UI.Weekly")
		return M and type(M.Show) == "function" and type(M.Hide) == "function"
	end
	for _, v in ipairs({
		{ "weekly", "Weekly recap pop-up at login: its title, See my week, Not now", function(M, w) return M.Show("last", demo(w)) end },
		{ "weekly_list", "Weekly recap opened by See my week: last week, every rider and driver line", function(M, w) return M.Show("last", demo(w), true) end },
		{ "weekly_empty", "Weekly recap card from Show my week, nothing yet this week", function(M)
			return M.Show("this", { week = { rides = 0, saved = 0, medals = {}, summons = 0, riders = 0, empty = true } })
		end },
	}) do
		screen({ id = v[1], side = "rider", title = v[2],
			need = gate("Weekly recap card (UI.Weekly)", haveWeekly),
			run = function(w)
				local M = mod(w, "UI.Weekly")
				undo(function(W) pcall(M.Hide) restoreStage(W) end)
				clearStage(w)
				if not v[3](M, w) then return "the weekly recap card did not show" end
				return true
			end,
			hide = function()
				local W = L.W()
				local M = mod(W, "UI.Weekly")
				if M then pcall(M.Hide) end
				restoreStage(W)
			end })
	end
end

---------------------------------------------------------------------------
-- tests/layout/eats_screens.lua: the Wuber Eats card alone at Ride home's width (2.6.0: eats_card_one, eats_card_list,
-- eats_card_sheet, eats_card_status); the Mages heard, the card's state and the order are shot stubs, the window shut and
-- the driver's big button held away, as the weekly recap rows do. Nothing is sent: no row presses Order.
---------------------------------------------------------------------------

do
	local MAGES = {
		{ key = "mia-demo", name = "Miarosalind", map = 1423, sameZone = true, water = 20, food = 0, fee = 1500, rank = 12,
			maxWater = 7, maxFood = 7, readyWater = 64, readyFood = 0, age = 2 },
		{ key = "tal-demo", name = "Talvenorith", map = 1453, sameZone = false, water = "r", food = 0, fee = 25000, rank = 3, age = 9 },
		{ key = "low-demo", name = "Bramwell", map = 1423, sameZone = true, water = 0, food = 0, fee = 1000, rank = 1,
			maxWater = 4, maxFood = 0, readyWater = 0, readyFood = 0, age = 5 },
	}
	local shownWas, holder, shown, shownCon
	local function bigButtonDB(w)
		local Cast = mod(w, "Drive.Cast")
		return Cast and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
	end
	local function clearStage(w)
		w.db.coach = true
		local Coach = mod(w, "UI.Coach")
		if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
		if type(w.UI.Toggle) == "function" then pcall(w.UI.Toggle, false) end
		for _, name in ipairs({ "UI.WhatsNew", "UI.InFlight", "UI.Weekly" }) do
			local M = mod(w, name)
			if M and type(M.Hide) == "function" then pcall(M.Hide) end
		end
		local b = bigButtonDB(w)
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
		if type(btn) == "table" and type(btn.Hide) == "function" and not (type(btn.IsProtected) == "function" and btn:IsProtected()) then pcall(btn.Hide, btn) end
	end
	-- the card closed and put away, the big button's saved choice given back
	local function putAway(w)
		local card, con = shown, shownCon
		shown, shownCon = nil, nil
		if type(con) == "table" then
			con.moreOpen = nil -- (2.9.2: eats_more opens More)
			pcall(con.Hide, con)
		end
		if type(card) == "table" then
			card.isOpen, card.mageOpen, card.note = false, false, nil
			local sh = card.shop
			if type(sh) == "table" and type(sh.st) == "table" then
				sh.st.mode, sh.st.mage, sh.st.water, sh.st.food, sh.st.waterId, sh.st.foodId, sh.st.note, sh.st.dismissed = "list", nil, 0, 0, nil, nil, nil, nil
			end
		end
		if holder then pcall(holder.Hide, holder) end
		if shownWas ~= nil and type(w) == "table" then
			local b = bigButtonDB(w)
			if type(b) == "table" then
				if shownWas == "nil" then b.shown = nil else b.shown = shownWas end
			end
			shownWas = nil
		end
	end
	local function haveEats(W)
		local E = type(W) == "table" and W.Eats
		return type(E) == "table" and type(E.HomeCard) == "function" and type(E.ShopDraw) == "function"
	end
	for _, v in ipairs({
		{ "eats_card_one", "Wuber Eats card: one Mage delivering", { mages = 1 } },
		{ "eats_card_list", "Wuber Eats card opened: two Mages, the picked Mage stopped delivering", { mages = 2, open = true } },
		{ "eats_card_sheet", "Wuber Eats order sheet: water and food, the cap and the promise",
			{ mages = 2, open = true, mage = MAGES[1].key, water = 4, food = 2 } },
		{ "eats_card_ranks", "Wuber Eats order sheet: level 37 rank picker, Stronger/Weaker and stepper",
			{ mages = 2, open = true, mage = MAGES[1].key, water = 2, food = 1, level = 37 } },
		{ "eats_card_260", "Wuber Eats order sheet: 2.6.0 Mage with the hasn't-said note",
			{ mages = 2, open = true, mage = MAGES[2].key, water = 1, food = 0, level = 37 } },
		{ "eats_card_lower", "Wuber Eats order sheet: lower-level Mage with This Mage's best",
			{ mages = 3, open = true, mage = MAGES[3].key, water = 1, food = 0, level = 60 } },
		{ "eats_card_status", "Wuber Eats card with an accepted order: the status, what was ordered, Cancel",
			{ mages = 1, order = { id = "demo1", state = "accepted", mageName = MAGES[1].name, mage = MAGES[1].key,
				rows = { { item = "w", stacks = 4 }, { item = "f", stacks = 2 } }, fee = 1500, at = 0 } } },
		{ "eats_card_inn_wait", "Wuber Eats card accepted order: buyer not resting, faster-delivery Inn hint",
			{ mages = 1, resting = false, order = { id = "demo1", role = "buyer", state = "accepted", mageScroll = true, mageName = MAGES[1].name, mage = MAGES[1].key,
				rows = { { item = "w", stacks = 4 }, { item = "f", stacks = 2 } }, fee = 1500, at = 0 } } },
		{ "eats_card_inn_at", "Wuber Eats card accepted order: buyer resting, fast-delivery Inn confirmation",
			{ mages = 1, resting = true, order = { id = "demo1", role = "buyer", state = "accepted", mageScroll = true, mageName = MAGES[1].name, mage = MAGES[1].key,
				rows = { { item = "w", stacks = 4 }, { item = "f", stacks = 2 } }, fee = 1500, at = 0 } } },
		{ "eats_card_inn_flight", "Wuber Eats card accepted order: Mage flying with scroll, wait at an Inn",
			{ mages = 1, resting = false, order = { id = "demo1", role = "buyer", state = "accepted", mageScroll = "landing", mageName = MAGES[1].name, mage = MAGES[1].key,
				rows = { { item = "w", stacks = 4 }, { item = "f", stacks = 2 } }, fee = 1500, at = 0 } } },
		{ "eats_console", "Wuber Eats Mage console: You can make and mixed ranks in bags",
			{ mages = 0, console = true } },
		{ "eats_offer", "Wuber Eats Mage offer: buyer level, conjure hints, Accept and Decline",
			{ mages = 0, console = true, offer = true } },
		{ "eats_offer_inn_at", "Wuber Eats Mage console accepted offer: buyer resting and in group",
			{ mages = 0, console = true, offerInn = true, buyerResting = true, inGroup = true } },
		{ "eats_offer_inn_wait", "Wuber Eats Mage console accepted offer: buyer not resting, Ask button shown",
			{ mages = 0, console = true, offerInn = true, buyerResting = false, inGroup = false } },
		{ "eats_find", "Wuber Eats Mage console, accepted order: where the buyer is, Invite and Target",
			{ mages = 0, console = true, find = true } },
		{ "eats_more", "Wuber Eats Mage console with More open: You can make, the cap line, the invite setting",
			{ mages = 0, console = true, more = true } },
	}) do
		local o = v[3]
		screen({ id = v[1], side = "rider", title = v[2],
			need = gate("Wuber Eats card (UI.Eats.Card)", haveEats),
			run = function(w)
				local Eats = w.Eats
				undo(function(W) putAway(W) end)
				clearStage(w)
				local mages = {}
				for i = 1, o.mages do mages[i] = MAGES[i] end
				if shotStub(Eats, "CardState", function() return "on" end) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(w.db, "eatsCard", true)
				shotStub(w.db, "eatsOff", false)
				shotStub(Eats, "IsOn", function() return true end)
				shotStub(Eats, "Couriers", function() return mages end)
				shotStub(Eats, "IsMage", function() return o.console == true end)
				shotStub(Eats, "SilentText", function() return nil end)
				shotStub(Eats, "MyOrder", function() return o.order end)
				if o.resting ~= nil then shotStub(Eats, "IsResting", function() return o.resting == true end) end
				if o.level then shotStub(Eats, "MyLevel", function() return o.level end) end
				if not holder then
					holder = CreateFrame("Frame", nil, UIParent)
					holder:SetSize(10, 10)
					holder:SetPoint("TOP", UIParent, "TOP", 0, -80)
				end
				holder:Show()
				local Kit = mod(w, "UI.Kit")
				if o.console then
					shotStub(Eats, "SignedUp", function() return true end)
					shotStub(Eats, "Delivering", function() return true end)
					shotStub(Eats, "Fee", function() return 5000 end)
					shotStub(Eats, "CanMake", function(kind) return kind == "water" and 7 or 6 end)
					if o.find then
						-- (2.9.2) an accepted order, the buyer in another zone (as tests/layout/eats_screens.lua's eats_find)
						local order = { id = "demo3", role = "mage", buyer = "bea-demo", buyerName = "Bea", map = 1411, level = 37,
							fee = 5000, state = "accepted", at = 1, acceptedAt = 0, rows = { { item = 8077, stacks = 2 }, { item = 8075, stacks = 1 } } }
						shotStub(Eats, "Stock", function()
							return { water = 20, food = 20, byHand = false, rows = {
								{ id = 8077, kind = "water", count = 20 }, { id = 8075, kind = "food", count = 20 },
							} }
						end)
						shotStub(Eats, "Offers", function() return { order } end)
						shotStub(Eats, "ActiveOrder", function() return order end)
						shotStub(Eats, "InviteBlock", function() return nil end)
						shotStub(Eats, "PinView", function()
							return { state = "zone", zone = "Durotar", line = w.Lf("%s is near %s in %s", "Bea", "Razor Hill", "Durotar") }
						end)
						shotStub(Eats, "FindLines", function()
							return w.Lf("%s is near %s in %s", "Bea", "Razor Hill", "Durotar"),
								w.Lf("About %d yards southeast. About %d min (a guess).", 777, 2)
						end)
					elseif o.offerInn then
						local order = { id = "demoInn", role = "mage", buyer = "bea-demo", buyerName = "Bea", map = 1434, level = 37,
							fee = 5000, state = "accepted", at = 1, acceptedAt = 0, buyerResting = o.buyerResting,
							rows = { { item = 8077, stacks = 2 }, { item = 8075, stacks = 1 } } }
						shotStub(Eats, "Stock", function()
							return { water = 40, food = 20, byHand = false, rows = {
								{ id = 8077, kind = "water", count = 40 }, { id = 8075, kind = "food", count = 20 },
							} }
						end)
						shotStub(Eats, "Offers", function() return { order } end)
						shotStub(Eats, "ActiveOrder", function() return order end)
						shotStub(Eats, "BuyerInGroup", function() return o.inGroup == true end)
						shotStub(Eats, "HasScrollReady", function() return true end)
						shotStub(Eats, "InviteBlock", function() return o.inGroup and "grouped" or nil end)
					elseif o.offer then
						shotStub(Eats, "Stock", function()
							return { water = 20, food = 0, byHand = false, rows = {
								{ id = 8077, kind = "water", count = 20 },
							} }
						end)
						shotStub(Eats, "Offers", function()
							return { { id = "demo2", role = "mage", buyer = "bea-demo", buyerName = "Bea",
								map = 1434, level = 37, fee = 5000, state = "waiting", at = 1,
								rows = { { item = 8077, stacks = 2 }, { item = 8075, stacks = 1 } } } }
						end)
					else
						shotStub(Eats, "Stock", function()
							return { water = 60, food = 20, byHand = false, rows = {
								{ id = 8077, kind = "water", count = 20 },
								{ id = 8079, kind = "water", count = 40 },
								{ id = 8076, kind = "food", count = 20 },
							} }
						end)
						shotStub(Eats, "Offers", function() return {} end)
					end
					local inner = (Kit and tonumber(Kit.INNER) or 320) - 28
					local con = Eats.Console(holder, inner)
					if not (con and con:IsShown()) then return "the Wuber Eats console did not show" end
					shownCon = con
					con.moreOpen = o.more and true or nil -- (2.9.2: eats_more opens More)
					if o.more then Eats.RefreshConsole() end
					con:ClearAllPoints()
					con:SetPoint("TOP", holder, "TOP", 0, 0)
					return true
				end
				local card = Eats.HomeCard(holder, Kit and tonumber(Kit.INNER) or 320)
				if not (card and card:IsShown()) then return "the Wuber Eats card did not show" end
				shown = card
				card:ClearAllPoints()
				card:SetPoint("TOP", holder, "TOP", 0, 0)
				if o.open then
					card.open(true)
					local st = card.shop and card.shop.st
					if not st then return "the card did not open the buyer's screens" end
					st.mode, st.mage = "sheet", o.mage or "gone-demo" -- a Mage not heard any more: the list with its line
					st.water, st.food = o.water or 0, o.food or 0
					Eats.RefreshCard()
				end
				return true
			end,
			hide = function() putAway(L.W()) end })
	end
	for _, v in ipairs({
		{ "home_eats_off", "Rider home, nobody online: Wuber Eats card off", { state = "off" } },
		{ "home_eats_unavail", "Rider home, nobody online: Wuber Eats card unavailable (longest reason)", { state = "unavailable", reason = "addon" } },
		{ "home_eats_mage", "Rider home, nobody online: Wuber Eats card on (Mage)", { state = "on", mage = true, mages = { MAGES[1] } } },
		{ "home_eats_on", "Rider home, nobody online: Wuber Eats card on (not Mage)", { state = "on", mage = false, mages = { MAGES[1] } } },
	}) do
		local id, o = v[1], v[3]
		screen({ id = id, side = "rider", unfold = true, declares = KIT.NO_UNFOLD, title = v[2],
			need = gate("Wuber Eats card (W.Eats, the tour's home_empty)", function(W)
				return type(W.Eats) == "table" and haveTour("home_empty")
			end),
			run = function(w, view)
				local Eats = w.Eats
				if shotStub(w.db, "eatsCard", true) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(w.db, "eatsOff", o.state == "off")
				shotStub(Eats, "CardState", function() return o.state end)
				if o.state == "unavailable" then
					shotStub(Eats, "State", function() return "unavailable", o.reason or "addon" end)
				end
				shotStub(Eats, "IsOn", function() return o.state == "on" end)
				shotStub(Eats, "Couriers", function() return o.mages or {} end)
				shotStub(Eats, "IsMage", function() return o.mage == true end)
				shotStub(Eats, "SignedUp", function() return o.mage == true end)
				shotStub(Eats, "SilentText", function() return nil end)
				shotStub(Eats, "MyOrder", function() return nil end)
				local r = runOf("home_empty")(w, view)
				if r ~= true then return r end
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				return true
			end,
			wait = (timing("home_empty")), maxWait = select(2, timing("home_empty")),
			ready = hookIf("home_empty", "ready"), post = hookIf("home_empty", "post"), afterShot = hookIf("home_empty", "afterShot") })
	end
	-- (2.8.0 release fix) home_eats_order: the tour's "home" (drivers listed) with the order screen opened from Order water
	-- (Eats.OpenOrder: the screen only, nothing is sent; no row presses Order). The gold Order button must stand whole inside
	-- Ride home's list, also at the normal size (it was below the list's edge)
	local homeHide = hookIf("home", "hide")
	screen({ id = "home_eats_order", side = "rider", unfold = true,
		title = "Rider home, drivers open: the Wuber Eats order screen opened from Order water",
		need = gate("Wuber Eats order screen (W.Eats.OpenOrder, the tour's home)", function(W)
			return haveEats(W) and type(W.Eats.OpenOrder) == "function" and haveTour("home")
		end),
		run = function(w, view)
			local Eats = w.Eats
			putAway(w)
			if shotStub(w.db, "eatsCard", true) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(w.db, "eatsOff", false)
			shotStub(Eats, "CardState", function() return "on" end)
			shotStub(Eats, "IsOn", function() return true end)
			shotStub(Eats, "Couriers", function() return { MAGES[1] } end)
			shotStub(Eats, "IsMage", function() return false end)
			shotStub(Eats, "SignedUp", function() return false end)
			shotStub(Eats, "SilentText", function() return nil end)
			shotStub(Eats, "MyOrder", function() return nil end)
			shotStub(Eats, "MyLevel", function() return 60 end)
			local r = runOf("home")(w, view)
			if r ~= true then return r end
			if not Eats.OpenOrder({ water = true }) then return "the order screen did not open" end
			if w.UI.RefreshNow then w.UI.RefreshNow() end
			local home = type(w.UI.state) == "table" and type(w.UI.state.screens) == "table" and w.UI.state.screens.home
			local card = home and home.content and home.content.wuberEatsCard
			if not (card and card.shop and card.shop.st.mode == "sheet") then return "the Wuber Eats order screen is not on Ride home" end
			shown = card
			return true
		end,
		hide = function(...)
			putAway(L.W())
			if homeHide then return homeHide(...) end
		end,
		wait = (timing("home")), maxWait = select(2, timing("home")),
		ready = hookIf("home", "ready"), post = hookIf("home", "post"), afterShot = hookIf("home", "afterShot") })
end

---------------------------------------------------------------------------
-- tests/layout/clickers_offline_screens.lua: the 2.5.1 Drive console lines (console_close_keep, console_close_line)
---------------------------------------------------------------------------

do
	local NAMES, NAME = "Wolfgangbert, Bartholomew", "Wolfgangbert"
	local function haveLines(W)
		local DR, D = W.Drive, W.Driver
		return type(DR) == "table" and type(D) == "table" and type(DR.CrewParkedLine) == "function"
	end
	-- the console open, not paused, nobody waiting; the big button's line; keep: "Big button on screen: Only in Wuber"
	local function dress(w, sub, keep)
		local dr = w.Drive
		if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "IsPaused", function() return false end)
		shotStub(dr, "Plan", function() return { marks = {}, color = "wait", title = w.L["Open - waiting for riders"], sub = sub } end)
		local db = w.db and w.db.drive
		if keep then
			if not (type(db) == "table" and type(db.button) == "table") then return "no saved big button settings" end
			shotStub(db.button, "shown", false)
		end
		if type(dr.Button) == "table" and type(dr.Button.Refresh) == "function" then dr.Button.Refresh() end
		refreshUI(w)
		-- the row checks itself: the close line is up with the right words
		local v = type(w.Driver.ui) == "table" and w.Driver.ui.console
		local tip = type(v) == "table" and v.closeTip
		if not (tip and tip:IsShown()) then return "the console shows no close-window line" end
		local want = keep and w.L["Keep this window open to summon. The big button is set to show only in Wuber."]
			or w.L["You can close this window. The big button stays on screen and keeps hosting."]
		if tip:GetText() ~= want then return "the close-window line reads: " .. tostring(tip:GetText()) end
		return true
	end
	-- (the layout check adds the second first, so the two end up in this order after console_closed)
	for _, s in ipairs({
		{ "console_close_keep", true, "Driver console: open, nobody waiting, the big button only in Wuber (keep this window open); a clicker relogs" },
		{ "console_close_line", false, "Driver console: open, nobody waiting (you can close this window); clickers offline, whom to log in" } }) do
		screen({ id = s[1], side = "driver", unfold = true, title = s[3],
			need = gate("the 2.5.1 Drive lines (Drive.CrewParkedLine, the tour's console_closed)", function(W) return haveLines(W) and haveTour("console_closed") end),
			run = function(w)
				local r = runOf("console_closed")(w)
				if r ~= true then return r end
				local sub = s[2] and w.Lf("Waiting for %s to come back online: driving goes on by itself.", NAME)
					or w.Lf("Clickers offline: log in %s to summon riders.", NAMES)
				return dress(w, sub, s[2])
			end,
			hide = function()
				local b = tourScreen("console_closed")
				if b and type(b.hide) == "function" then pcall(b.hide) end
			end })
	end
end

---------------------------------------------------------------------------
-- tests/layout/rider_wait_screens.lua: the 2.5.2 rider wait line (found_crew_wait)
---------------------------------------------------------------------------

do
	-- the tour's tracker ride, now in the group and first in line, the summon held (G phase w): the line under the title
	screen({ id = "found_crew_wait", side = "rider",
		title = "Driver found, in the group: the summon waits while the driver relogs a clicker (2.5.2)",
		need = gate("the 2.5.2 rider wait line (G phase w, the tour's tracker)", function(W)
			local R = mod(W, "UI.Rider.Ride")
			return type(R) == "table" and type(R.crewWait) == "function" and haveTour("tracker")
		end),
		run = function(w)
			local r = runOf("tracker")(w)
			if r ~= true then return r end
			local ride = w.ride
			if type(ride) ~= "table" then return "no demo ride" end
			local t = type(GetTime) == "function" and GetTime() or 0
			ride.state, ride.position, ride.eta, ride.etaAt = "ingroup", 1, 0, t
			ride.ritual = { phase = "w", tapped = 0, need = 2, at = t }
			w.Fire("RIDE")
			refreshUI(w)
			local s = type(w.UI.state) == "table" and type(w.UI.state.screens) == "table" and w.UI.state.screens.found
			if type(s) == "table" and type(s.update) == "function" then s.update() end
			if type(s) == "table" and type(s.queueTick) == "function" then s.queueTick() end
			-- the row checks itself: the line is up with the right words
			local sub = type(s) == "table" and s.sub
			local want = w.Lf("%s is relogging a clicker, so there is a short wait. Your summon starts when they're ready.", "Mia")
			if not (sub and sub:IsShown()) then return "the ride screen shows no line under the title" end
			if sub:GetText() ~= want then return "the line under the title reads: " .. tostring(sub:GetText()) end
			return true
		end,
		hide = function()
			local b = tourScreen("tracker")
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
	-- 2.6.3 03a: Place page & multi-driver Finding screen
	local function withPlaceBooking(w, fn)
		if type(w.Booking) ~= "table" then return "no W.Booking" end
		local prevON = w.Booking.ON
		local prevPlan = w.Booking.Plan
		local prevState = w.Booking.State
		local prevRide = w.ride
		local prevMax = w.db and w.db.bookMaxGold
		local prevAdv = w.db and w.db.advanced
		local prevRM = w.db and w.db.reduceMotion
		w._placeRestore = function()
			w.ride = prevRide
			w._tourBookState = nil
			if w.db and prevMax ~= nil then w.db.bookMaxGold = prevMax end
			if w.db and prevAdv ~= nil then w.db.advanced = prevAdv end
			if w.Booking then
				w.Booking.Plan = prevPlan
				w.Booking.State = prevState
				w.Booking.ON = prevON
			end
			if w.db then w.db.reduceMotion = true end
			if w.UI and w.UI.state and (w.UI.state.screen == "confirm" or w.UI.state.screen == "finding") and type(w.UI.Show) == "function" then
				pcall(w.UI.Show, "home")
			end
			if w.UI and type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
			if w.UI and w.UI.state and w.UI.state.screens then
				if w.UI.state.screens.finding and w.UI.state.screens.finding.frame then w.UI.state.screens.finding.frame:Hide() end
				if w.UI.state.screens.confirm and w.UI.state.screens.confirm.frame then w.UI.state.screens.confirm.frame:Hide() end
			end
			if w.db and prevRM ~= nil then w.db.reduceMotion = prevRM end
		end
		w.ride = nil
		if w.UI and w.UI.state then w.UI.state.confirmKey = nil end
		local drivers = {
			{ key = "vex", name = "Vex", dest = "Orgrimmar", price = 10000, state = "open", team = 3 },
			{ key = "mia", name = "Mia", dest = "Orgrimmar", price = 20000, state = "open", team = 3 },
		}
		w.Booking.ON = true
		w.Booking.Plan = function(place, maxC)
			local picks, all = {}, {}
			for _, d in ipairs(drivers) do
				if d.dest == place and d.state == "open" and (not maxC or d.price <= maxC) then
					all[#all + 1] = d
					if #picks < 3 then picks[#picks + 1] = { key = d.key, name = d.name, price = d.price, driver = d } end
				end
			end
			return { place = place, maxCopper = maxC, drivers = picks, count = #all }
		end
		w.Booking.State = function() return w._tourBookState or { active = false } end
		local ok, err = pcall(fn, drivers)
		if not ok then return tostring(err) end
		return err
	end
	screen({ id = "confirm_place", side = "rider",
		title = "Place page with open drivers under the price limit (2.6.3 03a)",
		need = gate("place page (W.Booking, UI.ArmPlaceRequest)", function(W) return type(W.Booking) == "table" and type(W.UI.ArmPlaceRequest) == "function" end),
		run = function(w)
			return withPlaceBooking(w, function()
				w.db.bookMaxGold = 10
				w.UI.Show("place", "Orgrimmar")
				if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
				refreshUI(w)
				local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.confirm
				if not (s and s.request and s.request:IsShown()) then return "place page request button not shown" end
				return true
			end)
		end })
	screen({ id = "confirm_place_one", side = "rider",
		title = "Place page with one open driver under the price limit (2.6.3 03a)",
		need = gate("place page single driver (W.Booking, UI.ArmPlaceRequest)", function(W) return type(W.Booking) == "table" and type(W.UI.ArmPlaceRequest) == "function" end),
		run = function(w)
			return withPlaceBooking(w, function(drivers)
				w.db.bookMaxGold = 1
				drivers[2].price = 120000
				w.UI.Show("place", "Orgrimmar")
				if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
				refreshUI(w)
				local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.confirm
				if not (s and s.request and s.request:IsShown()) then return "place page request button not shown" end
				return true
			end)
		end })
	screen({ id = "confirm_place_nobody", side = "rider",
		title = "Place page when no open driver is under the price limit (2.6.3 03a)",
		need = gate("place page under-limit notice (W.Booking)", function(W) return type(W.Booking) == "table" and type(W.UI.ArmPlaceRequest) == "function" end),
		run = function(w)
			return withPlaceBooking(w, function(drivers)
				w.db.bookMaxGold = 1
				drivers[1].price, drivers[2].price = 120000, 150000
				w.UI.Show("place", "Orgrimmar")
				if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
				refreshUI(w)
				local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.confirm
				if not (s and s.limitLink and s.limitLink:IsShown()) then return "limit link not shown" end
				return true
			end)
		end })
	screen({ id = "finding_booking", side = "rider",
		title = "Finding screen during multi-driver booking with late invite note (2.6.3 03a)",
		need = gate("multi-driver Finding screen (W.Booking)", function(W) return type(W.Booking) == "table" and type(W.UI.ArmPlaceRequest) == "function" end),
		run = function(w)
			return withPlaceBooking(w, function(drivers)
				local t = (w.GetTime and w.GetTime()) or (type(GetTime) == "function" and GetTime()) or 15
				local drivers3 = {
					drivers[1],
					{ key = "lux", name = "Lux", dest = "Ratchet", price = 15000, state = "open", team = 3 },
					drivers[2],
				}
				w._tourBookState = {
					active = true, place = "Ratchet", maxCopper = 100000,
					list = drivers3, asking = nil,
					declined = { { key = "lux", name = "Lux" } },
					accepted = drivers[2], lateInvite = true, status = "accepted",
				}
				w.ride = { id = "book-1", state = "requesting", dest = "Ratchet", driver = "Mia", short = "Mia", driverKey = "mia", at = t }
				if w.db then w.db.advanced = false end
				w.Fire("RIDE")
				if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
				refreshUI(w)
				if type(w.UI.UpdateStatusBar) == "function" then w.UI.UpdateStatusBar() end
				local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.finding
				if not (s and s.lateInvite and s.lateInvite:IsShown()) then return "late invite line not shown" end
				return true
			end)
		end })
	-- 2.6.3 03b: Simple Home "Where to?" tiles + Summon me
	local function whereScreen(id, title, setup)
		screen({ id = id, side = "rider", unfold = false, title = title,
			need = gate("Where to? (W.Booking)", function(W) return type(W.Booking) == "table" and type(W.UI.ArmPlaceRequest) == "function" end),
			run = function(w)
				return withPlaceBooking(w, function()
					if w.db then w.db.advanced = false; w.db.coach = true end
					local Coach = w.Mod and w.Mod("UI.Coach")
					if type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
					shotStub(w.UI, "Drivers", setup.drivers)
					shotStub(w, "Usual", setup.usual)
					if w.Booking then
						local listFn = setup.drivers
						shotStub(w.Booking, "Plan", function(place, maxCopper)
							local cap = tonumber(maxCopper) or 100000
							local out = {}
							for _, d in ipairs(listFn and listFn() or {}) do
								if d.state == "open" and d.dest == place and (tonumber(d.price) or 0) <= cap then
									out[#out + 1] = { key = d.key, name = d.name, price = d.price, driver = d }
								end
							end
							return { place = place, maxCopper = cap, drivers = out, count = #out }
						end)
					end
					if w.UI.state then w.UI.state.homeList = false; w.UI.state.wherePlace = nil; w.UI.state.filter = nil end
					w.UI.Show("home")
					if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
					refreshUI(w)
					local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.home
					if not (s and s.where and s.where:IsShown()) then return "Where to? view not shown" end
					return true
				end)
			end })
	end
	whereScreen("where_to_empty", "Simple Home Where to? with nobody open (three grey capitals, 2.6.3 03b)", {
		drivers = function() return {} end, usual = function() return nil end,
	})
	whereScreen("where_to_one", "Simple Home Where to? with one served place and two grey capitals (2.6.3 03b)", {
		drivers = function() return { { key = "vex", name = "Vex", dest = "Booty Bay", price = 10000, state = "open", team = 3 } } end,
		usual = function() return nil end,
	})
	whereScreen("where_to_three", "Simple Home Where to? with three served places, usual place, and up to button (2.6.3 03b)", {
		drivers = function()
			return {
				{ key = "vex", name = "Vex", dest = "Orgrimmar", price = 10000, state = "open", team = 3 },
				{ key = "mia", name = "Mia", dest = "Orgrimmar", price = 30000, state = "open", team = 3 },
				{ key = "lux", name = "Lux", dest = "Booty Bay", price = 20000, state = "open", team = 3 },
				{ key = "cal", name = "Cal", dest = "Ratchet", price = 15000, state = "open", team = 3 },
			}
		end,
		usual = function() return { dest = "Orgrimmar", driverKey = "vex" } end,
	})
	-- (2.7.0) the Stowaways chip beside "Where to?" (tests/layout/rider_wait_screens.lua: where_chip_count, where_chip_here,
	-- where_chip_done): the day's spots, what is picked up and where the rider stands are shot stubs, put back by the Auto check
	local function chipScreen(id, title, slots, here)
		screen({ id = id, side = "rider", unfold = false, title = title,
			need = gate("the Stowaways chip (Stow.Spots, W.Booking)", function(W)
				local S = type(W) == "table" and W.Stow
				return type(S) == "table" and type(S.Spots) == "function" and type(S.Got) == "function" and type(S.Here) == "function"
					and type(W.Booking) == "table" and type(W.UI.ArmPlaceRequest) == "function"
			end),
			run = function(w)
				return withPlaceBooking(w, function()
					if w.db then w.db.advanced = false; w.db.coach = true end
					local Coach = w.Mod and w.Mod("UI.Coach")
					if type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
					local drivers = function() return { { key = "vex", name = "Vex", dest = "Orgrimmar", price = 10000, state = "open", team = 3 } } end
					shotStub(w.UI, "Drivers", drivers)
					shotStub(w, "Usual", function() return nil end)
					local S = w.Stow
					if shotStub(S, "IsOn", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
					shotStub(S, "Spots", function(day, side)
						local out = {}
						for i, s in ipairs(slots) do
							out[i] = { id = "c" .. i, creature = "s2", rarity = "common", place = s.place, kind = s.kind or "zone",
								from = day * 86400, to = (day + 1) * 86400 }
						end
						return { day = day, side = side, slots = out }
					end)
					shotStub(S, "Got", function(_, sid) for i, s in ipairs(slots) do if sid == "c" .. i then return s.got == true end end return false end)
					shotStub(S, "Here", function(spot) return { here = here and spot.id == "c1" or false, bars = 5 } end)
					if w.Booking then
						shotStub(w.Booking, "Plan", function(place, maxCopper)
							local cap = tonumber(maxCopper) or 100000
							local out = {}
							for _, d in ipairs(drivers()) do
								if d.state == "open" and d.dest == place and (tonumber(d.price) or 0) <= cap then
									out[#out + 1] = { key = d.key, name = d.name, price = d.price, driver = d }
								end
							end
							return { place = place, maxCopper = cap, drivers = out, count = #out }
						end)
					end
					if w.UI.state then w.UI.state.homeList = false; w.UI.state.wherePlace = nil; w.UI.state.filter = nil end
					w.UI.Show("home")
					if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
					refreshUI(w)
					local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.home
					if not (s and s.where and s.where:IsShown()) then return "Where to? view not shown" end
					return true
				end)
			end })
	end
	chipScreen("where_chip_count", "Simple Home Where to? with the Stowaways chip: three out today", { { place = "Feralas" }, { place = "Durotar" }, { place = "Orgrimmar", kind = "city" } })
	chipScreen("where_chip_here", "Simple Home Where to? with the Stowaways chip: one is here", { { place = "Orgrimmar", kind = "city" }, { place = "Feralas" } }, true)
	chipScreen("where_chip_done", "Simple Home Where to? with the Stowaways chip: all picked up", { { place = "Feralas", got = true }, { place = "Durotar", got = true } })
	whereScreen("where_to_long", "Simple Home Where to? with long place name and up to button (2.6.3 03b)", {
		drivers = function()
			return {
				{ key = "vex", name = "Vex", dest = "Feathermoon Stronghold", price = 10000, state = "open", team = 3 },
				{ key = "mia", name = "Mia", dest = "Feathermoon Stronghold", price = 40000, state = "open", team = 3 },
				{ key = "lux", name = "Lux", dest = "Booty Bay", price = 20000, state = "open", team = 3 },
			}
		end,
		usual = function() return { dest = "Feathermoon Stronghold", driverKey = "vex" } end,
	})
end

---------------------------------------------------------------------------
-- tests/layout/clickers_tab_screens.lua: the 2.5.3 Clickers tab cards (clickers_tab_need, _asking, _crew, _can, _can_on)
---------------------------------------------------------------------------

do
	local function const(v) return function() return v end end
	local AVAIL = { { key = "mia", name = "Mia", place = "Orgrimmar", mapID = 1454, age = 40, here = true },
		{ key = "dan", name = "Dan", place = "Thunder Bluff", mapID = 1456, age = 200, here = false } }
	-- s: { warlock, captain, asking, avail, canOn }: the tab's answers are the row's own stubs, nothing is clicked or sent
	local function dress(w, s)
		local cl, dr = w.Clickers, w.Drive
		if shotStub(cl, "Asking", const(s.asking == true)) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(cl, "CanAsk", const(s.warlock and s.captain ~= false and not s.asking))
		shotStub(cl, "List", const({}))
		shotStub(cl, "Offers", const(s.asking and { { key = "dan", name = "Dan", age = 30 } } or {}))
		shotStub(cl, "AvailList", const(s.avail and AVAIL or {}))
		shotStub(cl, "IsAvailable", const(s.canOn == true))
		shotStub(cl, "CanAvail", const(not s.warlock))
		shotStub(dr, "IsWarlock", const(s.warlock == true))
		shotStub(dr, "IsCaptain", const(s.captain ~= false))
		shotStub(dr, "Lock", const(nil))
		if w.UI.SelectTab("Clickers") == false then return "no Clickers tab" end
		w.UI.ClickersBoard.Update()
		local b = w.UI.ClickersBoard.Board()
		if type(b) ~= "table" then return "the Clickers tab built no board" end
		-- the row checks itself: the card it is about shows
		if s.warlock then
			if not (b.need and b.need:IsShown()) then return "no Need clickers card" end
			if s.asking and not b.need.toggle:IsShown() then return "asking: no switch" end
			if s.captain == false and not b.need.why:IsShown() then return "in a crew: no reason line" end
			if s.captain ~= false and not s.asking and not b.need.ask:IsShown() then return "no I need clickers button" end
		elseif not (b.can and b.can:IsShown()) then
			return "no I can click card"
		end
		if s.avail and not (b.avail and b.avail.group:IsShown()) then return "no Clickers available list" end
		return true
	end
	for _, sc in ipairs({
		{ "clickers_tab_need", "driver", "Clickers tab: a Warlock whose crew is short (I need clickers), two clickers available, the empty board",
			{ warlock = true, avail = true } },
		{ "clickers_tab_asking", "driver", "Clickers tab: the Warlock asking (the switch on, the line, an offer to click), one clicker available",
			{ warlock = true, asking = true, avail = true } },
		{ "clickers_tab_crew", "driver", "Clickers tab: a Warlock in someone's crew sees the plain reason, no button",
			{ warlock = true, captain = false } },
		{ "clickers_tab_can", "rider", "Clickers tab: a player who is no Warlock: Happy to click for Warlocks? and I can click",
			{ warlock = false } },
		{ "clickers_tab_can_on", "rider", "Clickers tab: the same player listed as a clicker (the switch on)",
			{ warlock = false, canOn = true } } }) do
		screen({ id = sc[1], side = sc[2], title = sc[3],
			need = gate("the 2.5.3 Clickers tab cards (UI.ClickersBoard.Board, the tour's trips)", function(W)
				return type(W.UI) == "table" and type(W.UI.ClickersBoard) == "table" and type(W.UI.ClickersBoard.Board) == "function"
					and type(W.Clickers) == "table" and type(W.Clickers.AvailList) == "function" and haveTour("trips")
			end),
			run = function(w)
				local r = runOf("trips")(w)
				if r ~= true then return r end
				return dress(w, sc[4])
			end,
			hide = function()
				local b = tourScreen("trips")
				if b and type(b.hide) == "function" then pcall(b.hide) end
			end })
	end
end

---------------------------------------------------------------------------
-- tests/layout/realm_type_screens.lua: Settings > This window, Realm type row (2.6.4 step 07)
---------------------------------------------------------------------------
do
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
	local function scrollToRealmRow(w)
		local st = w.UI and w.UI.settings
		if not st then return end
		-- (2.7.1) the Streaming and Effects rows sit above the Realm type row: their heights move the realm row down by as much
		local streamRow = st.controls and st.controls.streamHide and st.controls.streamHide.row
		local fxRow = st.controls and st.controls.fxWindow and st.controls.fxWindow.row
		local markRow = st.controls and st.controls.streamMark and st.controls.streamMark.row -- (2.7.2) the login cover marker row too
		local sizeRow = st.controls and st.controls.sizeChoice and st.controls.sizeChoice.row -- (2.9.0) the Size row, first on the page
		local extra = ((streamRow and type(streamRow.GetHeight) == "function" and tonumber(streamRow:GetHeight())) or 0)
			+ ((fxRow and type(fxRow.GetHeight) == "function" and tonumber(fxRow:GetHeight())) or 0)
			+ ((markRow and type(markRow.GetHeight) == "function" and tonumber(markRow:GetHeight())) or 0)
			+ ((sizeRow and type(sizeRow.GetHeight) == "function" and tonumber(sizeRow:GetHeight())) or 0)
		local target = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, 150 + extra))
		st.scrollTarget = target
		st.scroll = target
		if st.content and st.clip then
			st.content:ClearAllPoints()
			st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
		end
	end
	screen({ id = "settings_realm_type_unknown", side = "settings",
		title = "Settings: This window, Realm type Not known with picker open",
		need = gate("SetRuleset (2.6.4 step 07)", function(W) return type(W.SetRuleset) == "function" end),
		run = function(w)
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
		afterShot = restoreState })
	screen({ id = "settings_realm_type_chosen", side = "settings",
		title = "Settings: This window, Realm type set by player (US RP-PvP)",
		need = gate("SetRuleset (2.6.4 step 07)", function(W) return type(W.SetRuleset) == "function" end),
		run = function(w)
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
		afterShot = restoreState })
end

---------------------------------------------------------------------------
-- tests/layout/dec_n_screens.lua: the "What Wuber sends" row and the Undo toast
---------------------------------------------------------------------------

do
	local function newsOf(w)
		local M = mod(w, "UI.WhatsNew")
		if M and type(M.Hide) == "function" then return M end
		return nil
	end
	-- the stage as the existing Settings scenes find it: no What's new card, the Drive tab under Settings
	local function stage(w)
		local M = newsOf(w)
		if M then pcall(M.Hide) end
		local UI = w.UI
		if type(UI.SelectTab) == "function" and type(UI.state) == "table" and UI.state.tab ~= "Drive" then
			if type(UI.CloseSettings) == "function" then pcall(UI.CloseSettings, true) end
			if type(w.Char) == "function" and type(w.Char()) == "table" then w.Char().wizard = true end
			pcall(UI.SelectTab, "Drive")
		end
		-- the driver's Messages screen, as in a whole run (the tour's Messages scenes come just before its Settings ones)
		local D = w.Driver
		if type(D) == "table" and type(D.ShowScreen) == "function" then pcall(D.ShowScreen, "messages") end
	end
	local function haveRows(W)
		local Rows = mod(W, "UI.Settings.Rows")
		return Rows and haveTour("settings")
	end
	screen({ id = "settings_sending", side = "settings", unfold = true,
		title = "Settings: Riding, the row \"What Wuber sends\" (found by the search, opened)",
		need = gate("the \"What Wuber sends\" row (UI.Settings.Rows.sendingRow)", function(W)
			local Rows = mod(W, "UI.Settings.Rows")
			return haveRows(W) and type(Rows.sendingRow) == "function"
		end),
		run = function(w)
			stage(w)
			local r = runOf("settings")(w)
			if r ~= true then return r end
			local Rows = mod(w, "UI.Settings.Rows")
			local Find, Panel = mod(w, "UI.Settings.Find"), mod(w, "UI.Settings.Panel")
			if not (Find and Panel) then return "no Settings search" end
			local hit
			for _, m in ipairs(Find.match("what wuber sends")) do if m.label == "What Wuber sends" then hit = m end end
			if not hit then return "the search does not find the row" end
			Panel.openResult(hit)
			local st = w.UI.settings
			if not (st and st.sendingRow and st.sendingRow.sub:GetText() == Rows.SENDING.text) then return "the row does not hold the whole line" end
			return true
		end })
	local toast
	-- the toast: while the tour runs UI.Toast is sunk (no toasts over the shots), so this shot puts the real one back for the call
	local function undoToast(w)
		local sunk = w.UI.Toast
		w.UI.Toast = realOf(w.UI, "Toast") or sunk
		local okT, t = pcall(w.UI.UndoToast, "12 settings reset.", function() end)
		w.UI.Toast = sunk
		toast = okT and t or nil
		return type(toast) == "table" and toast.undo and toast.undo:IsShown()
	end
	-- the toast goes with its shot (as a click on Undo; its undo does nothing)
	local function dropToast()
		local t = toast
		toast = nil
		if t and t.undo and t.undoFn then X.press(t.undo) end
	end
	local function haveUndo(W) return haveRows(W) and type(W.UI.UndoToast) == "function" end
	screen({ id = "settings_undo", side = "settings", unfold = true,
		title = "Settings: This window, a reset's toast \"12 settings reset.\" with its Undo button",
		need = gate("the Undo toast (UI.UndoToast)", haveUndo),
		run = function(w)
			stage(w)
			local r = runOf("settings")(w)
			if r ~= true then return r end
			w.UI.OpenSettings("window")
			undo(dropToast)
			if not undoToast(w) then return "the Undo toast did not show" end
			return true
		end,
		afterShot = function() dropToast() end })
	screen({ id = "settings_undo_news", side = "settings", unfold = true,
		title = "Settings: a reset's Undo toast with the What's new card up beside the phone",
		need = gate("the Undo toast and the What's new card (UI.UndoToast, UI.WhatsNew)", function(W)
			local M = newsOf(W)
			return haveUndo(W) and M and type(M.Show) == "function" and type(M.Longest) == "function"
		end),
		run = function(w)
			stage(w)
			local r = runOf("settings")(w)
			if r ~= true then return r end
			w.UI.OpenSettings("window")
			-- the tour applies the fold after this run: now, so the card is placed beside the phone as it will stand
			local F = w.UI.Fold
			if type(F) == "table" and type(F.Apply) == "function" then pcall(F.Apply, true) end
			local M = newsOf(w)
			local e = M.Longest()
			if not e then return "UI.WhatsNew has no entry" end
			undo(function() dropToast() pcall(M.Hide) end)
			-- (with no room beside Wuber's windows the card rightly waits: the shot is then the toast alone)
			M.Show(e)
			if not undoToast(w) then return "the Undo toast did not show" end
			return true
		end,
		afterShot = function()
			dropToast()
			local M = newsOf(L.W())
			if M then pcall(M.Hide) end
		end })
end

---------------------------------------------------------------------------
-- tests/layout/left_early_screens.lua: the Drive console's "Left before the summon" card (console_left_early)
---------------------------------------------------------------------------

do
	screen({ id = "console_left_early", side = "driver", unfold = true,
		title = "Driver console: open, nobody waiting; one rider left the group and one declined the invite before the summon",
		need = gate("the Left before the summon card (Drive.Ready DR.LeftEarlyList, the tour's console_closed)", function(W)
			return type(W.Drive) == "table" and type(W.Drive.LeftEarlyList) == "function" and haveTour("console_closed")
		end),
		run = function(w)
			local r = runOf("console_closed")(w)
			if r ~= true then return r end
			local dr = w.Drive
			local list = {
				{ key = "cal rider", name = "Cal Rider", at = 0, why = "left" },
				{ key = "dan moss", name = "Dan Moss", at = 0, why = "declined" },
			}
			if shotStub(dr, "LeftEarlyList", function() return list end) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(dr, "IsOpen", function() return true end)
			shotStub(dr, "IsPaused", function() return false end)
			refreshUI(w)
			-- the row checks itself: the card is up with its title
			local v = type(w.Driver.ui) == "table" and w.Driver.ui.console
			local card = type(v) == "table" and v.leftEarly
			if not (card and card:IsShown()) then return "the console shows no Left before the summon card" end
			if card.title:GetText() ~= w.L["Left before the summon"] then return "the card title reads: " .. tostring(card.title:GetText()) end
			return true
		end,
		hide = function()
			local b = tourScreen("console_closed")
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
end

---------------------------------------------------------------------------
-- tests/layout/raid_card_screens.lua: the Drive console's raid-end card (console_raid_card)
---------------------------------------------------------------------------

do
	screen({ id = "console_raid_card", side = "driver", unfold = true,
		title = "Driver console: raid summons stopped with the crew still in the group, offering to open for 15 minutes",
		need = gate("the raid end card (UI.Driver.State D.ShowRaidCard, the tour's console_closed)", function(W)
			return type(W.Driver) == "table" and type(W.Driver.ShowRaidCard) == "function" and haveTour("console_closed")
		end),
		run = function(w)
			local r = runOf("console_closed")(w)
			if r ~= true then return r end
			local d = w.Driver
			if shotStub(d, "ShowRaidCard", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
			refreshUI(w)
			local v = type(d.ui) == "table" and d.ui.console
			local card = type(v) == "table" and v.raidCard
			if not (card and card:IsShown()) then return "the console shows no raid end card" end
			if card.text:GetText() ~= w.L["Raid summons are done. Open to everyone for 15 minutes?"] then
				return "the raid card text reads: " .. tostring(card.text:GetText())
			end
			return true
		end,
		hide = function()
			local b = tourScreen("console_closed")
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
end

---------------------------------------------------------------------------
-- tests/layout/feedback_screens.lua: Send feedback sheet over Help (feedback_sheet)
---------------------------------------------------------------------------

do
	local function closeFeedback(w)
		local B = type(w) == "table" and type(w.UI) == "table" and w.UI.Bug
		if type(B) == "table" and type(B.CloseFeedback) == "function" then pcall(B.CloseFeedback, true) end
	end
	screen({ id = "feedback_sheet", side = "settings", unfold = true,
		title = "Send feedback sheet over Help with the sent confirmation shown",
		need = gate("UI.Bug.OpenFeedback and the tour's help_bug", function(W)
			return type(W.UI) == "table" and type(W.UI.Bug) == "table" and type(W.UI.Bug.OpenFeedback) == "function" and haveTour("help_bug")
		end),
		run = function(w)
			local r = runOf("help_bug")(w)
			if r ~= true then return r end
			undo(closeFeedback)
			w.UI.Bug.OpenFeedback()
			local f = w.UI.Bug.feedbackFrame
			if f and f.status then f.status:Show() end
			return true
		end,
		hide = function()
			closeFeedback(L.W())
			local b = tourScreen("help_bug")
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
end

---------------------------------------------------------------------------
-- tests/layout/living_themes_screens.lua: 2.9.0/2.9.1 Living Themes, the Quick Setup card, the effects showcase,
-- Settings > This window at Living skins and the Glass slider (living_quick_setup, living_showcase,
-- settings_living_skins, settings_living_glass)
---------------------------------------------------------------------------

do
	local function homeAlone(w)
		local News = mod(w, "UI.WhatsNew")
		if News and type(News.Hide) == "function" then pcall(News.Hide) end
		if type(w.UI.CloseHelp) == "function" then pcall(w.UI.CloseHelp, true) end
		if type(w.UI.CloseSettings) == "function" then pcall(w.UI.CloseSettings, true) end
	end
	-- the card and the showcase are top-level frames outside Wuber's window: each row takes its own away after its shot
	local function closeSetup(w)
		local QS = type(w) == "table" and type(w.UI) == "table" and w.UI.QuickSetup
		if type(QS) == "table" and type(QS.Close) == "function" then pcall(QS.Close, false) end
	end
	local function stopShowcase(w)
		local TP = type(w) == "table" and type(w.UI) == "table" and w.UI.ThemePicker
		if type(TP) == "table" and type(TP.StopTest) == "function" then pcall(TP.StopTest) end
	end
	screen({ id = "living_quick_setup", side = "rider", unfold = true,
		title = "Rider home with the Quick Setup card: skins, motion level and colourblind-safe palette",
		need = gate("UI.QuickSetup.Open and the tour's home", function(W)
			return type(W.UI) == "table" and type(W.UI.QuickSetup) == "table" and type(W.UI.QuickSetup.Open) == "function" and haveTour("home")
		end),
		run = function(w)
			local r = runOf("home")(w)
			if r ~= true then return r end
			homeAlone(w)
			undo(closeSetup)
			w.UI.QuickSetup.Open()
			if not w.UI.QuickSetup.IsShown() then return "the Quick Setup card did not open" end
			return true
		end,
		afterShot = function() closeSetup(L.W()) end })
	screen({ id = "living_showcase", side = "rider", unfold = true,
		title = "Rider home with the 20 second theme effects showcase running",
		need = gate("UI.ThemePicker.RunTest and the tour's home", function(W)
			return type(W.UI) == "table" and type(W.UI.ThemePicker) == "table" and type(W.UI.ThemePicker.RunTest) == "function" and haveTour("home")
		end),
		run = function(w)
			local r = runOf("home")(w)
			if r ~= true then return r end
			homeAlone(w)
			closeSetup(w)
			undo(stopShowcase)
			w.UI.ThemePicker.RunTest()
			if not w.UI.ThemePicker.IsTesting() then return "the showcase did not start" end
			return true
		end,
		afterShot = function() stopShowcase(L.W()) end })
	screen({ id = "settings_living_skins", side = "settings",
		title = "Settings: This window at Living skins: the skin previews, particle intensity, colourblind-safe palette and the showcase button",
		need = gate("UI.ThemePicker.PreviewHost and the tour's settings", function(W)
			return type(W.UI) == "table" and type(W.UI.ThemePicker) == "table" and type(W.UI.ThemePicker.PreviewHost) == "function" and haveTour("settings")
		end),
		run = function(w)
			local r = runOf("settings")(w)
			if r ~= true then return r end
			local News = mod(w, "UI.WhatsNew")
			if News and type(News.Hide) == "function" then pcall(News.Hide) end
			w.UI.OpenSettings("window")
			local st = w.UI.settings
			local host = w.UI.ThemePicker.PreviewHost()
			-- from the Theme row down: Theme, Effects and the Living skins previews under them
			local row = (st and st.themeRow) or (host and host:GetParent())
			if not (st and st.content and st.clip and row and host) then return "no Living skins row in Settings" end
			local cTop, rTop = tonumber(st.content:GetTop()), tonumber(row:GetTop())
			if not (cTop and rTop) then return "the Living skins row has no place yet" end
			st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, cTop - rTop - 8))
			st.scroll = st.scrollTarget
			st.content:ClearAllPoints()
			st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
			return true
		end })
	local savedTheme, savedGlass
	local function restoreGlass(w)
		if savedTheme ~= nil and type(w) == "table" and type(w.Theme) == "table" then
			if type(w.Theme.SetTheme) == "function" then pcall(w.Theme.SetTheme, savedTheme) end
			if savedGlass ~= nil and type(w.Theme.SetGlass) == "function" then pcall(w.Theme.SetGlass, savedGlass) end
			savedTheme, savedGlass = nil, nil
		end
	end
	screen({ id = "settings_living_glass", side = "settings",
		title = "Settings: This window under a living skin, at the Glass slider (0 to 40 percent)",
		need = gate("UI.ThemePicker, Theme.SetTheme and the tour's settings", function(W)
			return type(W.UI) == "table" and type(W.UI.ThemePicker) == "table" and type(W.Theme) == "table" and type(W.Theme.SetTheme) == "function" and haveTour("settings")
		end),
		run = function(w)
			local r = runOf("settings")(w)
			if r ~= true then return r end
			local News = mod(w, "UI.WhatsNew")
			if News and type(News.Hide) == "function" then pcall(News.Hide) end
			if savedTheme == nil then
				savedTheme = type(w.Theme.ThemeId) == "function" and w.Theme.ThemeId() or "classic"
				savedGlass = type(w.Theme.GlassSetting) == "function" and w.Theme.GlassSetting() or 20
			end
			undo(restoreGlass)
			w.Theme.SetTheme("arcane_plasma")
			if type(w.Theme.SetGlass) == "function" then w.Theme.SetGlass(20) end
			w.UI.OpenSettings("window")
			local st = w.UI.settings
			local sl = st and st.controls and st.controls.glass
			local row = sl and sl.row
			if not (st and st.content and st.clip and row) then return "no Glass row in Settings" end
			if not row:IsShown() then return "the Glass row is hidden under a living skin" end
			local cTop, rTop = tonumber(st.content:GetTop()), tonumber(row:GetTop())
			if not (cTop and rTop) then return "the Glass row has no place yet" end
			st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, cTop - rTop - 120))
			st.scroll = st.scrollTarget
			st.content:ClearAllPoints()
			st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
			return true
		end,
		afterShot = function() restoreGlass(L.W()) end })
end

---------------------------------------------------------------------------
-- tests/layout/toast_fit_screens.lua: a toast holds its whole text (toast_long, toast_longword, toast_long_stack)
---------------------------------------------------------------------------

do
	local up = {} -- the toasts a row put up (taken away with their shot)
	local function drop()
		local list = up
		up = {}
		for _, t in ipairs(list) do
			local click = t.GetScript and t:GetScript("OnClick")
			if click and t:IsShown() then pcall(click, t, "LeftButton", false) end
		end
	end
	-- UI.Toast is sunk while the tour runs (no toasts over the shots): the real one is put back for the call
	local function showToast(w, text, kind, withUndo, stayPrompt)
		local sunk = w.UI.Toast
		local real = realOf(w.UI, "Toast") or sunk
		w.UI.Toast = real
		local okT, t
		if stayPrompt and w.UI.ClickersBoard and type(w.UI.ClickersBoard.ShowStayPrompt) == "function" then
			okT, t = pcall(w.UI.ClickersBoard.ShowStayPrompt)
		else
			okT, t = pcall(real, text, kind, function() end)
			if okT and t and withUndo and type(w.UI.UndoToast) == "function" then
				local okU, u = pcall(w.UI.UndoToast, "3 settings reset.", function() end)
				if okU and type(u) == "table" then up[#up + 1] = u end
			end
		end
		w.UI.Toast = sunk
		if not okT or type(t) ~= "table" then return false end
		up[#up + 1] = t
		return true
	end
	for _, v in ipairs({
		{ "toast_long", "Rider home: the toast of a long typed place, several words",
			"No place called " .. ("Stormwind Harbour Crossing "):rep(3) .. "Inn", "warn" },
		{ "toast_longword", "Rider home: the toast of a long typed place, one long word",
			"No place called " .. ("x"):rep(44) .. "~", "warn" },
		{ "toast_long_stack", "Rider home: a long toast with an Undo toast stacked under it",
			"No place called " .. ("Stormwind Harbour Crossing "):rep(1) .. "Inn", "portal", true },
		{ "toast_stay_prompt", "Clickers: Stay a minute for the next portal toast",
			nil, "stay", false, true },
	}) do
		screen({ id = v[1], side = "rider", unfold = true, title = v[2],
			need = gate("the toast (UI.Toast, the tour's home)", function(W)
				return type(W.UI) == "table" and type(W.UI.Toast) == "function" and haveTour("home")
			end),
			run = function(w)
				undo(drop)
				return runOf("home")(w)
			end,
			-- (post runs once the page has settled, after the tour set the fold and the sizes: the toast is placed against the phone as it stands)
			post = function(w)
				if not showToast(w, v[3], v[4], v[5], v[6]) then return "the toast did not show" end
				return true
			end,
			afterShot = drop })
	end
end

---------------------------------------------------------------------------
-- tests/layout/dec_r_screens.lua: the messages that can go by themselves (messages_line_greet, _pay, _next)
---------------------------------------------------------------------------

do
	local function editorOf(w)
		local m = type(w.UI.drive) == "table" and type(w.UI.drive.screens) == "table" and w.UI.drive.screens.messages
		if type(m) == "table" and type(m.edit) == "function" then return m end
	end
	local was = {} -- each switch as it stood before a row changed it
	-- the message's editor with its switch in view (the switch sits under the preview: the editor is scrolled to its end)
	local function show(w, kind, on, scroll)
		local m = editorOf(w)
		if not m then return "no message editor" end
		if not (type(w.Drive) == "table" and type(w.Drive.SetLineOn) == "function" and type(w.Drive.LineOn) == "function") then return "no DR.SetLineOn" end
		if was[kind] == nil then
			was[kind] = w.Drive.LineOn(kind) == true
			undo(function(W)
				local prev = was[kind]
				was[kind] = nil
				if prev ~= nil and type(W.Drive) == "table" and type(W.Drive.SetLineOn) == "function" then W.Drive.SetLineOn(kind, prev) end
			end)
		end
		w.Drive.SetLineOn(kind, on)
		m.edit(kind)
		local e = m.editor
		local au = type(e) == "table" and e.auto
		if not (au and au:IsShown()) then return "the switch does not show" end
		if (au.toggle.on == true) ~= (on == true) then return "the switch does not follow the saved choice" end
		if not scroll then return true end
		local sc = e:GetParent() and e:GetParent():GetParent()
		-- unfolded, the editor has its own scroll in the side pane: the list beside it starts at its top (the folded shot before
		-- this one left the page's scroll at the editor's end)
		if type(m.scroll) == "table" and sc ~= m.scroll and type(m.scroll.ScrollTo) == "function" then pcall(m.scroll.ScrollTo, m.scroll, 0, true) end
		if type(sc) == "table" and type(sc.ScrollTo) == "function" then pcall(sc.ScrollTo, sc, tonumber(sc.max) or 0, true) end
		return true
	end
	local function scene(id, kind, on, title)
		screen({ id = id, side = "driver", unfold = true, title = title,
			need = gate("self-sent messages (Drive.AutoLines, the tour's messages)", function(W) return mod(W, "Drive.AutoLines") and haveTour("messages") end),
			run = function(w)
				local r = runOf("messages")(w)
				if r ~= true then return r end
				return show(w, kind, on, false)
			end,
			-- (the tour applies the fold after run: the editor may have moved into the side pane)
			post = function(w) return show(w, kind, on, true) end,
			hide = function()
				local W = L.W()
				local prev = was[kind]
				was[kind] = nil
				if prev ~= nil and type(W.Drive) == "table" and type(W.Drive.SetLineOn) == "function" then W.Drive.SetLineOn(kind, prev) end
			end })
	end
	scene("messages_line_greet", "greet", true, "Messages: the Greeting's editor, its switch Send the greeting by itself, on")
	scene("messages_line_pay", "pay", false, "Messages: the editor of Welcome, please pay, its switch Send the pay reminder by itself, off")
	scene("messages_line_next", "next", true, "Messages: the editor of You're next, its switch Send You're next by itself, on")
end

---------------------------------------------------------------------------
-- tests/layout/rem_screens.lua: Simple mode, driver ranks and the merged Settings rows
---------------------------------------------------------------------------

do
	local state = {}
	-- everything the scenes changed, back as it was (L.PhotoReset calls this before every screen and at the end of the tour)
	local function putBack(w)
		if type(w) ~= "table" then return end
		if w._placeRestore then
			local pr = w._placeRestore
			w._placeRestore = nil
			pcall(pr)
		end
		if state.rank then
			local ch = type(w.Char) == "function" and w.Char()
			if type(ch) == "table" then ch.rank = state.rank.old end
			state.rank = nil
		end
		local f = state.rankFrame
		state.rankFrame = nil
		if f and f.IsShown and f:IsShown() and f.Close then pcall(f.Close, f, true) end
		if state.button then
			local s = state.button
			if s.was == "nil" then s.db.shown = nil else s.db.shown = s.was end
			state.button = nil
		end
		if state.simple then
			local was, wasList = state.simple.was, state.simple.homeList
			state.simple = nil
			if type(w.UI) == "table" and type(w.UI.state) == "table" then w.UI.state.homeList = wasList end
			if type(w.SetAdvanced) == "function" then pcall(w.SetAdvanced, was ~= false) end
		end
	end
	do
		local reset = L.PhotoReset
		L.PhotoReset = function(w, ...)
			if reset then pcall(reset, w, ...) end
			putBack(w)
		end
	end
	-- earlier scenes leave their cards up (the What's new card is never hidden by the tour) and the driver shots before them leave
	-- the big button and its mini list on the screen: the stage is cleared first. A rider scene is judged against the phone alone:
	-- the big button is held away (its saved "shown" choice, put back by putBack) while the shot is up.
	local function clearStage(w, rider)
		local WN = mod(w, "UI.WhatsNew")
		if WN and type(WN.Hide) == "function" then pcall(WN.Hide) end
		if not rider then return end
		local Cast = mod(w, "Drive.Cast")
		local b = Cast and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
		if type(b) == "table" then
			if not state.button then state.button = { db = b, was = (b.shown == nil) and "nil" or b.shown } end
			b.shown = false
		end
		local DR, D = w.Drive, w.Driver
		if type(DR) == "table" and type(DR.Button) == "table" and type(DR.Button.Refresh) == "function" then pcall(DR.Button.Refresh) end
		if type(D) == "table" then
			if type(D.SyncMini) == "function" then pcall(D.SyncMini) end
			if type(D.UpdateMini) == "function" then pcall(D.UpdateMini) end
		end
		local btn = type(DR) == "table" and DR.button -- (a secure frame is never hidden here: Wuber's own refresh above does it)
		if type(btn) == "table" and type(btn.Hide) == "function" and not (type(btn.IsProtected) == "function" and btn:IsProtected()) then pcall(btn.Hide, btn) end
	end
	local function setSaved(w, rank)
		local ch = type(w.Char) == "function" and w.Char()
		if type(ch) ~= "table" then return false end
		if not state.rank then state.rank = { old = ch.rank } end
		ch.rank = rank
		return true
	end
	local function haveSimple(W) return type(W) == "table" and type(W.SetAdvanced) == "function" and type(W.Advanced) == "function" end

	-- o: base (a tour shot id), simple (true: Simple mode before it runs), side, unfold, only, title,
	--    before(w) after(w, view) -> true or why; need(W) an extra gate (true or why), declares its words
	local function scene(id, o)
		local b0 = tourScreen(o.base)
		local e = { id = id, side = o.side or (b0 and b0.side) or "rider", title = o.title, unfold = o.unfold, only = o.only,
			wait = b0 and b0.wait or nil, maxWait = b0 and b0.maxWait or nil, noChat = b0 and b0.noChat or nil,
			ready = hookIf(o.base, "ready"), check = hookIf(o.base, "check"), afterShot = hookIf(o.base, "afterShot"),
			declares = o.declares }
		local baseNeed = gate("Simple mode (W.SetAdvanced, the tour's " .. o.base .. ")", function(W) return haveSimple(W) and haveTour(o.base) end)
		e.need = function(W)
			local r = baseNeed(W)
			if r ~= true then return r end
			if o.need then return o.need(W) end
			return true
		end
		e.run = function(w, view)
			putBack(w)
			clearStage(w, (e.side or "") ~= "driver")
			if o.simple then
				local wasList = type(w.UI) == "table" and type(w.UI.state) == "table" and w.UI.state.homeList or nil
				state.simple = { was = w.Advanced(), homeList = wasList }
				if type(w.UI) == "table" and type(w.UI.state) == "table" then w.UI.state.homeList = true end
				w.SetAdvanced(false)
			end
			if o.before then
				local r0 = o.before(w, view)
				if r0 ~= true then return r0 end
			end
			local r = runOf(o.base)(w, view)
			if r ~= true then return r end
			if o.after then
				local r2 = o.after(w, view)
				if r2 ~= true then return r2 end
			end
			refreshUI(w)
			-- the console's list starts at its top whatever an earlier shot scrolled it to (a whole run leaves it where it was)
			local v = type(w.Driver) == "table" and type(w.Driver.ui) == "table" and w.Driver.ui.console
			if o.top ~= false and type(v) == "table" and type(v.scroll) == "table" and type(v.scroll.ScrollTo) == "function" and (e.side or "") == "driver" then
				pcall(v.scroll.ScrollTo, v.scroll, 0, true)
			end
			return true
		end
		if (b0 and type(b0.post) == "function") or o.post then
			e.post = function(w, view)
				local b = tourScreen(o.base)
				if b and type(b.post) == "function" and not o.post then
					local r = b.post(w, view)
					if r ~= true then return r end
				end
				if o.post then return o.post(w, view) end
				return true
			end
		end
		return screen(e)
	end
	local function S(id, baseId, title, extra)
		-- Simple is phone-sized by rule (UI.Fold narrow(): W.Advanced() false): no unfolded shot of these
		local o = { base = baseId, simple = true, title = title, unfold = false }
		for k, v in pairs(extra or {}) do o[k] = v end
		scene(id, o)
	end

	-- the rider
	S("simple_home", "home", "Simple: the rider's list, drivers listed")
	S("simple_home_empty", "home_empty", "Simple: nobody online, the quiet OpenMap line under Why?")
	S("simple_confirm", "confirm", "Simple: Confirm, plain price line and pay by trade when you land, no dial")
	S("simple_ride", "pass_rider", "Simple: in the group, waiting for the portal")
	S("simple_pay", "pay", "Simple: time to pay, three tip keys")
	S("simple_done", "done_paid", "Simple: done, paid and rated")
	S("simple_trips", "trips", "Simple: Trips")
	-- Settings
	S("simple_settings", "settings", "Simple: Settings home, the Advanced mode switch on top")
	S("simple_settings_driving", "settings_driving", "Simple: Settings > Driving, a Warlock's four rows")
	-- the driver
	S("simple_console_open", "console_open", "Simple: the console, open, riders listed")
	S("simple_console_closed", "console_closed", "Simple: the console, closed")
	S("simple_menu", "menu_chat", "Simple: a rider row's menu, five choices")
	S("simple_sheet", "console_closed", "Simple: the price sheet without Also called or Name riders see", {
		after = function(w)
			local D = w.Driver
			if type(D) ~= "table" or type(D.ShowSheet) ~= "function" then return "W.Driver.ShowSheet is missing" end
			if not D.ShowSheet("sheet") then return "no price sheet" end
			return true
		end })
	S("simple_earnings", "earnings", "Simple: Earnings")
	S("simple_shift", "shift", "Simple: the end-of-shift card")

	-- ranks
	scene("rank_row", { base = "home", simple = true, unfold = false,
		title = "Rank chips in the rider's list: a driver at 73, and the Founder with a very long name at 1,000",
		before = function(w)
			local UI = w.UI
			if type(UI) ~= "table" or type(UI.Drivers) ~= "function" then return "no W.UI.Drivers" end
			local orig, origOne = UI.Drivers, UI.Driver
			local function list(...)
				local out, mia = {}, nil
				for i, d in ipairs(orig(...)) do
					local x = {}
					for k, v in pairs(d) do x[k] = v end
					if x.key == "mia runner" then x.rank, mia = 73, x end
					out[i] = x
				end
				local like = mia or out[1]
				if like then
					local x = {}
					for k, v in pairs(like) do x[k] = v end
					x.name, x.key, x.short = "Zebediah Wolfeschlegelsteinhausen", "zebediah wolfeschlegelsteinhausen", "Zebediah Wolfeschlegelsteinhausen"
					x.service, x.creator, x.rank = "Zebediah Wolfeschlegelsteinhausen's Grand Tours", true, 1000
					out[#out + 1] = x
				end
				return out
			end
			if not shotStub(UI, "Drivers", list) then return "the tour has no stub" end
			if type(origOne) == "function" then
				shotStub(UI, "Driver", function(key, ...)
					for _, d in ipairs(list()) do if d.key == key then return d end end
					return origOne(key, ...)
				end)
			end
			return true
		end,
		post = function(w)
			local cards = type(w.UI.state) == "table" and w.UI.state.cards
			for _, key in ipairs({ "mia runner", "zebediah wolfeschlegelsteinhausen" }) do
				local c = type(cards) == "table" and cards[key]
				if not (c and c.rankChip and c.rankChip.IsShown and c.rankChip:IsShown()) then return "no rank chip on the row of " .. key end
			end
			return true
		end })
	-- (the New title card's "Tell the guild" pill shows only for a character in a guild: the layout check makes IsInGuild say yes, a
	-- global the Lab never replaces in the real game, so a character in no guild leaves this row out, and says so)
	scene("rank_card", { base = "console_closed", simple = true, unfold = false,
		title = "The New title card with Tell the guild, a driver in a guild",
		need = function()
			if type(IsInGuild) == "function" and IsInGuild() then return true end
			return "this character is in no guild (the New title card's Tell the guild pill shows only for a guild member)"
		end,
		declares = "is in no guild",
		after = function(w)
			if not setSaved(w, { n = 10, seen = {} }) then return "no saved character" end
			-- the card's frame is the result of UI.RankCard (Wuber keeps it private): taken as the DRIVE_RANK listener asks for it
			local UI = w.UI
			if type(UI.RankCard) ~= "function" then return "no UI.RankCard" end
			local ask = UI.RankCard
			shotStub(UI, "RankCard", function(...)
				local f = ask(...)
				if type(f) == "table" then state.rankFrame = f end
				return f
			end)
			w.Fire("DRIVE_RANK", 10, 2, "Cabbie", true)
			local f = state.rankFrame
			if not (f and f.IsShown and f:IsShown()) then return "the New title card did not show" end
			if not (f.pill and f.pill.IsShown and f.pill:IsShown()) then return "the card has no Tell the guild pill (guild answer not seen)" end
			return true
		end })
	scene("first_fare_card", { base = "console_closed", simple = true, unfold = false,
		title = "The First fare! card with Tell the guild, a driver in a guild",
		need = function()
			if type(IsInGuild) == "function" and IsInGuild() then return true end
			return "this character is in no guild (the First fare! card's Tell the guild pill shows only for a guild member)"
		end,
		declares = "is in no guild",
		after = function(w)
			if not setSaved(w, { n = 1, seen = {} }) then return "no saved character" end
			local ch = w.Char and w.Char()
			if type(ch) == "table" then
				local wasFF, wasSeen = ch.firstFare, ch.firstFareSeen
				undo(function() ch.firstFare, ch.firstFareSeen = wasFF, wasSeen end)
				ch.firstFare = { copper = 5000, who = "Dan" }
				ch.firstFareSeen = nil
			end
			local UI = w.UI
			if type(UI.FirstFareCard) ~= "function" then return "no UI.FirstFareCard" end
			local f = UI.FirstFareCard()
			if type(f) == "table" then state.rankFrame = f end
			if not (f and f.IsShown and f:IsShown()) then return "the First fare! card did not show" end
			if not (f.pill and f.pill.IsShown and f.pill:IsShown()) then return "the card has no Tell the guild pill (guild answer not seen)" end
			return true
		end })
	scene("rank_own", { base = "console_open", simple = false, only = "unfolded",
		title = "The wide Drive page: the driver's own title line and bar (Advanced)",
		before = function(w)
			if not setSaved(w, { n = 73, seen = {} }) then return "no saved character" end
			return true
		end })

	-- merged Settings rows (Advanced)
	local function merged(id, label, title)
		scene(id, { base = "settings_driving", simple = false, unfold = true, title = title,
			after = function(w)
				local Panel = mod(w, "UI.Settings.Panel")
				if type(L.PhotoOpenSetting) ~= "function" then return "no L.PhotoOpenSetting" end
				return L.PhotoOpenSetting(w.UI, Panel, label)
			end })
	end
	merged("settings_merged", "Chat channels", "Settings > Driving (Advanced) scrolled to Group size and Chat channels")
	merged("settings_merged_big", "Big button on screen", "Settings > Driving (Advanced) scrolled to Big button on screen and Alert character")
	merged("settings_whispers", "Whisper to riders already in a group", "Settings > Driving (Advanced) scrolled to the two whisper choices: already in a group, paying by mail")
end

---------------------------------------------------------------------------
-- tests/layout/d4_d_screens.lua: Wuber's own tooltip, the frame WuberTip (tip_edge, tip_long, tip_whole, tip_chip)
---------------------------------------------------------------------------

do
	local LONG = "Aaaaaaaaaaaaaaa-Bbbbbbbbbbbbbbbbbbb of the Very Long Realm Name"
	local function children(f, out)
		if type(f) ~= "table" or type(f.GetChildren) ~= "function" then return out end
		for _, ch in ipairs({ f:GetChildren() }) do
			out[#out + 1] = ch
			children(ch, out)
		end
		return out
	end
	-- the visible controls of the window that have a tip, each with its box in the window's own units
	local function tipped(w)
		local win = rawget(_G, "WuberFrame")
		local list = {}
		if type(win) ~= "table" then return list end
		for _, f in ipairs(children(win, {})) do
			-- (a control: the window's thin drag edges have a tip too and are no place to show one)
			if type(f.wuberTip) == "table" and type(f.wuberTip.title) == "string" and f:IsVisible() and f:GetRight() and f:GetLeft()
				and (f:GetWidth() or 0) >= 16 and (f:GetHeight() or 0) >= 16 and f.wuberTip.title ~= "Wuber" then
				list[#list + 1] = f
			end
		end
		return list, win
	end
	local function show(w, frame)
		if not frame then return "no control with a tip shows" end
		undo(function(W) if type(W.Theme) == "table" and type(W.Theme.TipHide) == "function" then W.Theme.TipHide() end end)
		frame.wuberTipShown = true
		w.Theme.RefreshTip(frame)
		if w.Theme.TipOwner() ~= frame then return "the tip did not show" end
		return true
	end
	local function haveTip(W) return type(W.Theme) == "table" and type(W.Theme.TipShow) == "function" end
	screen({ id = "tip_edge", side = "driver", unfold = true,
		title = "Wuber's tooltip at the screen's edge: the tip of the control nearest the right edge, beside it and on the screen",
		need = gate("Wuber's own tooltip (Theme.TipShow, the tour's row_marks)", function(W) return haveTip(W) and haveTour("row_marks") end),
		run = function(w) return runOf("row_marks")(w) end,
		post = function(w)
			local best
			for _, f in ipairs(tipped(w)) do
				if not best or f:GetRight() * f:GetEffectiveScale() > best:GetRight() * best:GetEffectiveScale() then best = f end
			end
			return show(w, best)
		end })
	screen({ id = "tip_long", side = "driver", unfold = true,
		title = "Wuber's tooltip with many words: it wraps at the card's width and nothing is cut",
		need = gate("Wuber's own tooltip (Theme.TipShow, the tour's row_marks)", function(W) return haveTip(W) and haveTour("row_marks") end),
		run = function(w) return runOf("row_marks")(w) end,
		post = function(w)
			local best, most = nil, 0
			for _, f in ipairs(tipped(w)) do
				local text = f.wuberTip.text
				if type(text) == "function" then
					local ok, got = pcall(text, f)
					text = ok and got or nil
				end
				if type(text) == "string" and #text > most then best, most = f, #text end
			end
			return show(w, best)
		end })
	-- (group I2) a driver row whose name is cut: hovering it shows the name whole, first, on the same card
	screen({ id = "tip_whole", side = "driver", unfold = true,
		title = "Wuber's tooltip over a cut driver-row name: the whole name first, then the row's own words, beside the row",
		need = gate("Wuber's own tooltip (Theme.TipShow, the tour's row_marks)", function(W) return haveTip(W) and haveTour("row_marks") end),
		run = function(w) return runOf("row_marks")(w) end,
		post = function(w)
			local win = rawget(_G, "WuberFrame")
			if type(win) ~= "table" then return "no window" end
			local D = w.Driver
			if type(D) ~= "table" or type(D.PaintRow) ~= "function" or type(D.Row) ~= "function" then return "no driver rows" end
			-- the console paints its rows through D.PaintRow: one rider's name is a long one from now on (a shot stub: put back before the next screen)
			local paint = D.PaintRow
			shotStub(D, "PaintRow", function(r, c, ...)
				if type(c) == "table" and c.name == "Dan Rider" then
					local copy = {}
					for k, v in pairs(c) do copy[k] = v end
					copy.name = LONG
					c = copy
				end
				return paint(r, c, ...)
			end)
			if type(D.RefreshNow) == "function" then D.RefreshNow() end
			local row
			for _, f in ipairs(children(win, {})) do
				if type(f.name) == "table" and type(f.name.GetText) == "function" and f:IsVisible() and tostring(f.name:GetText()):find("^Aaaaaaaa") then row = f end
			end
			if not row then
				local seen = {}
				for _, f in ipairs(children(win, {})) do
					if type(f.name) == "table" and type(f.name.GetText) == "function" and f:IsVisible() then seen[#seen + 1] = tostring(f.name:GetText()) end
				end
				return "the long name did not reach a row: " .. table.concat(seen, ",")
			end
			w.Theme.WholeOnHover(row.name) -- (T.Fit sets it a moment after layout; a scene does not wait)
			local owner = row.name.wuberWhole
			if not owner then return "the long name got no hover" end
			if not w.Theme.CutOneLine(row.name) then return "the long name is not cut here" end
			return show(w, owner)
		end })
	-- (group I2) the Messages screen's chips: the tip beside a chip, not on the chips below it
	local edit = tourScreen("messages_edit")
	screen({ id = "tip_chip", side = edit and edit.side or "driver", unfold = true,
		title = "A message chip's tooltip: beside the chip, covering no chip of the rows below",
		need = gate("Wuber's own tooltip (Theme.TipShow, the tour's messages_edit)", function(W) return haveTip(W) and haveTour("messages_edit") end),
		run = function(w) return runOf("messages_edit")(w) end,
		post = function(w)
			local pick
			for _, f in ipairs(tipped(w)) do
				local text = f.wuberTip.text
				if type(text) == "function" then
					local ok, got = pcall(text, f)
					if ok and type(got) == "string" and got:find("Tap to put it", 1, true) then pick = pick or f end
				end
			end
			return show(w, pick)
		end })
end

---------------------------------------------------------------------------
-- tests/layout/gf_b2_screens.lua and gf_d_screens.lua: the rider's Group Finder rows on Home
-- (home_gf, home_gf_busy, home_gf_empty, home_gf_empty_tall)
---------------------------------------------------------------------------

-- Demo values only: the Group Finder's On, ListedZone, ExtraCount, Pending, SearchCategory and Search are stubbed for the shot
-- (the tour's shot stubs put them back), so no search is made and nothing reaches the network.
do
	for _, v in ipairs({
		{ "home_gf", "home", "Rider home: Group Finder card lines, 999 more listings, no category", { zone = "Eastern Plaguelands", count = 999, nocat = true } },
		{ "home_gf_busy", "home", "Rider home: Group Finder search pending (Searching...)", { zone = "Eastern Plaguelands", count = 999, pending = true } },
		{ "home_gf_empty", "home_empty", "Rider home, nobody online: Group Finder search row above the empty state", { count = 1 } },
		{ "home_gf_empty_tall", "home_empty", "Rider home, nobody online, usual place: the tallest Group Finder card goes under the stack, Pin a bounty stays in the page",
			{ count = 999, pending = true, usual = "Ironforge" } },
	}) do
		local id, base, o = v[1], v[2], v[4]
		screen({ id = id, side = "rider", unfold = true, declares = KIT.NO_UNFOLD, title = v[3],
			need = gate("Group Finder rows (W.GroupFinder, the tour's " .. base .. ")", function(W)
				return type(W.GroupFinder) == "table" and haveTour(base)
			end),
			run = function(w, view)
				local GF = w.GroupFinder
				shotStub(w.db, "groupFinder", true)
				shotStub(GF, "On", function() return true end)
				if o.zone then shotStub(GF, "ListedZone", function() return o.zone end) end
				shotStub(GF, "ExtraCount", function() return o.count or 0 end)
				shotStub(GF, "Pending", function() return o.pending == true end)
				shotStub(GF, "SearchCategory", function() if o.nocat then return nil end return 10 end)
				shotStub(GF, "Search", function() return true end)
				if o.usual then shotStub(w, "Usual", function() return { dest = o.usual } end) end
				local r = runOf(base)(w, view)
				if r ~= true then return r end
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				return true
			end,
			wait = (timing(base)), maxWait = select(2, timing(base)),
			ready = hookIf(base, "ready"), post = hookIf(base, "post"), afterShot = hookIf(base, "afterShot") })
	end
end

---------------------------------------------------------------------------
-- tests/layout/heard_screens.lua: the "Heard in chat" block on Home (home_heard, home_heard_few, home_heard_empty)
---------------------------------------------------------------------------

-- Demo values only: the Settings switch and W.Heard.List are stubbed for the shot (the tour's shot stubs put them back), so
-- nothing is heard, saved or sent.
do
	local PLACES = { "Blackrock Depths", "Stratholme", "Thunder Bluff", "Undercity", "Orgrimmar", "Booty Bay", "Gadgetzan", "Ratchet" }
	for _, v in ipairs({
		{ "home_heard", "home_empty", "Rider home, nobody online: the Heard in chat block above the empty state, eight rows", 8 },
		{ "home_heard_few", "home_empty", "Rider home, nobody online: the Heard in chat block above the empty state, two rows", 2 },
		{ "home_heard_empty", "home_empty", "Rider home, nobody online: the Heard in chat block above the empty state", 2 },
	}) do
		local id, base, n = v[1], v[2], v[4]
		screen({ id = id, side = "rider", unfold = true, declares = KIT.NO_UNFOLD, title = v[3],
			need = gate("Heard in chat block (W.Heard, the tour's " .. base .. ")", function(W)
				return type(W.Heard) == "table" and haveTour(base)
			end),
			run = function(w, view)
				local function rows()
					local out = {}
					for i = 1, n do
						out[i] = { key = "seller" .. i, name = i == 1 and "Alexandrina Longname" or ("Seller " .. string.char(64 + i)), place = PLACES[i],
							price = (i % 2 == 1) and (i * 5000) or nil, at = (w.Now and w.Now() or 0) - i * 40, where = "Trade", text = "WTS summons" }
					end
					return out
				end
				shotStub(w.db, "heardSellers", true)
				shotStub(w.Heard, "List", rows)
				local r = runOf(base)(w, view)
				if r ~= true then return r end
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				return true
			end,
			wait = (timing(base)), maxWait = select(2, timing(base)),
			ready = hookIf(base, "ready"), post = hookIf(base, "post"), afterShot = hookIf(base, "afterShot") })
	end
end

---------------------------------------------------------------------------
-- tests/layout/pause_title_screens.lua: 2.6.2 step 07 (console_pause_crew)
---------------------------------------------------------------------------

screen({ id = "console_pause_crew", side = "driver", unfold = true,
	title = "Driver console: open, paused for crew not complete at heading size (one line)",
	need = gate("the tour's console_open", function(W) return type(W.Drive) == "table" and type(W.Driver) == "table" and haveTour("console_open") end),
	run = function(w)
		local r = runOf("console_open")(w)
		if r ~= true then return r end
		local dr = w.Drive
		if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "IsPaused", function() return false end)
		shotStub(dr, "AutoPauseReason", function() return "crew" end)
		shotStub(dr, "AutoPauseLine", function() return w.L["Paused: crew not complete"] end)
		shotStub(dr, "Plan", function()
			return {
				marks = {},
				color = "wait",
				title = w.L["Paused: crew not complete"],
				titleSize = "heading",
				sub = w.L["Open needs 2 others in your group to click the portal: invite them from Crew."],
			}
		end)
		if type(dr.Button) == "table" and type(dr.Button.Refresh) == "function" then dr.Button.Refresh() end
		refreshUI(w)
		return true
	end,
	hide = function()
		local b = tourScreen("console_open")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

---------------------------------------------------------------------------
-- 2.6.2 step 10b1 (float_heard_riders, console_on_call)
---------------------------------------------------------------------------

do
	local wait, maxWait = timing("float_open")
	screen({ id = "float_heard_riders", side = "driver", wait = wait, maxWait = maxWait,
		title = "Floating mini console: open with Heard by riders count",
		need = gate("the tour's float_open", function(W) return type(W.Drive) == "table" and type(W.Driver) == "table" and haveTour("float_open") end),
		ready = hookIf("float_open", "ready"),
		run = function(w)
			local r = runOf("float_open")(w)
			if r ~= true then return r end
			local dr, d = w.Drive, w.Driver
			if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(dr, "IsPaused", function() return false end)
			shotStub(dr, "AutoPauseReason", function() return nil end)
			shotStub(dr, "CrewParked", function() return false end)
			shotStub(dr, "CrewOnCall", function() return false end)
			if type(w.BusyZones) == "table" then
				shotStub(w.BusyZones, "Summary", function() return { riders = 4, asking = 4, checking = 0, zones = {} } end)
			end
			local m = w.UI and w.UI.drive and w.UI.drive.mini
			if m then m.dirty = true end
			if type(d.UpdateMini) == "function" then d.UpdateMini() end
			return true
		end,
		post = hookIf("float_open", "post"),
		hide = function()
			local b = tourScreen("float_open")
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
end

screen({ id = "console_on_call", side = "driver", unfold = false,
	title = "Driver console: open with crew on call",
	need = gate("the tour's console_closed", function(W) return type(W.Drive) == "table" and type(W.Driver) == "table" and haveTour("console_closed") end),
	run = function(w)
		local r = runOf("console_closed")(w)
		if r ~= true then return r end
		local dr = w.Drive
		if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "IsPaused", function() return false end)
		shotStub(dr, "AutoPauseReason", function() return nil end)
		shotStub(dr, "CrewOnCall", function() return true end)
		shotStub(dr, "DangerLevel", function() return 1, 120 end)
		refreshUI(w)
		return true
	end,
	hide = function()
		local b = tourScreen("console_closed")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

---------------------------------------------------------------------------
-- tests/layout/reach_screens.lua: "Can riders see you?": the row over the states of what the game says (nobody waiting), the header's mark over three riders, and the check sheet
---------------------------------------------------------------------------

do
	local NONE = {} -- "no value" in an override
	local GOOD = {
		open = true, listed = true, bstate = "open", seats = 3, price = 10000, maxGroup = 5, groupSize = 2,
		manual = false, auto = nil, canInvite = true, parked = false, lastRide = false,
		age = 600, live = "WuberRideH", speaking = "WuberRideH", joinedLive = true, joinedAny = true,
		echoLive = true, echoAge = 100, echoOn = "WuberRideH", limit = false, combat = false, pending = false,
		paused24 = false, pauseHours = 0, resting = false, restLeft = 0, doubt = false,
		othersLive = 60, others = nil, rider = nil, most = nil,
	}
	-- { id, title, what the game says over GOOD, the check sheet open over the console, riders waiting (the mark, not the row) }
	for _, sc in ipairs({
		{ "reach_ok", "Driver console: the Can riders see you? row, all green", { }, false },
		{ "reach_full", "Driver console: the Can riders see you? row, Group full and not on the riders' channel (the 17 Dec case)", { seats = 0, bstate = "busy", groupSize = 5, joinedLive = false, echoLive = false, echoOn = "WuberNet", othersLive = NONE }, false },
		{ "reach_away", "Driver console: the Can riders see you? row, paused: away", { bstate = "paused", auto = "away" }, false },
		{ "reach_flight", "Driver console: the Can riders see you? row, paused: on a flight", { bstate = "paused", auto = "flight" }, false },
		{ "reach_instance", "Driver console: the Can riders see you? row, paused: in an instance", { bstate = "paused", auto = "instance" }, false },
		{ "reach_crew", "Driver console: the Can riders see you? row, not listed: crew not complete", { listed = false, crew = true, seats = NONE }, false },
		{ "reach_invite", "Driver console: the Can riders see you? row, paused: nobody can invite", { bstate = "paused", canInvite = false }, false },
		{ "reach_busy", "Driver console: the Can riders see you? row, busy: clickers needed", { bstate = "busy", parked = true }, false },
		{ "reach_pause24", "Driver console: the Can riders see you? row, the channel's 24 h pause", { paused24 = true, pauseHours = 9, joinedLive = false, echoLive = false }, false },
		{ "reach_rest", "Driver console: the Can riders see you? row, the channel is resting", { resting = true, restLeft = 40, joinedLive = false, echoLive = false }, false },
		{ "reach_limit", "Driver console: the Can riders see you? row, too many channels", { limit = true, joinedLive = false, echoLive = false }, false },
		{ "reach_fight", "Driver console: the Can riders see you? row, joins after the fight", { combat = true, joinedLive = false, echoLive = false }, false },
		{ "reach_pending", "Driver console: the Can riders see you? row, rejoining", { pending = true, joinedLive = false, echoLive = false, age = 20 }, false },
		{ "reach_elsewhere", "Driver console: the Can riders see you? row, most riders listen elsewhere", { most = { name = "WuberRideA", place = 2 } }, false },
		{ "reach_noproof", "Driver console: the Can riders see you? row, own echo, no other Wuber heard", { othersLive = NONE, others = NONE }, false },
		{ "reach_joining", "Driver console: the Can riders see you? row, just opened, joining", { echoLive = false, echoOn = NONE, joinedLive = true, age = 20 }, false },
		{ "reach_echo", "Driver console: the Can riders see you? row, my messages do not come back", { echoLive = false, doubt = true, echoOn = NONE, othersLive = NONE }, false },
		{ "reach_mark_ok", "Driver console, three riders: the Can riders see you? mark in the header, all green", { }, false, true },
		{ "reach_mark_check", "Driver console, three riders: the Can riders see you? mark in the header, checking", { othersLive = NONE, others = NONE }, false, true },
		{ "reach_mark_full", "Driver console, three riders: the Can riders see you? mark in the header, Group full and not on the riders' channel (the 17 Dec case)", { seats = 0, bstate = "busy", groupSize = 5, joinedLive = false, echoLive = false, echoOn = "WuberNet", othersLive = NONE }, false, true },
		{ "reach_sheet_ok", "Driver console, the Can riders see you? sheet over it: all green", { rider = 120 }, true },
		{ "reach_sheet_full", "Driver console, the Can riders see you? sheet over it: Group full and not on the riders' channel (the 17 Dec case)", { seats = 0, bstate = "busy", groupSize = 5, joinedLive = false, echoLive = false, echoOn = "WuberNet", othersLive = NONE }, true },
		{ "reach_sheet_away", "Driver console, the Can riders see you? sheet over it: paused: away", { bstate = "paused", auto = "away" }, true },
		{ "reach_sheet_crew", "Driver console, the Can riders see you? sheet over it: not listed: crew not complete", { listed = false, crew = true, seats = NONE }, true },
		{ "reach_sheet_rest", "Driver console, the Can riders see you? sheet over it: the channel is resting", { resting = true, restLeft = 40, joinedLive = false, echoLive = false }, true },
		{ "reach_sheet_noproof", "Driver console, the Can riders see you? sheet over it: own echo, no other Wuber heard", { othersLive = NONE, others = NONE }, true },
		{ "reach_sheet_joining", "Driver console, the Can riders see you? sheet over it: just opened, joining", { echoLive = false, echoOn = NONE, joinedLive = true, age = 20 }, true },
	}) do
		screen({ id = sc[1], side = "driver", unfold = false, title = sc[2],
			need = gate("the tour's console_open and the check sheet (Driver.ReachFacts)", function(W) return type(W.Driver) == "table" and type(W.Driver.ReachFacts) == "function" and haveTour("console_open") end),
			run = function(w)
				local r = runOf("console_open")(w)
				if r ~= true then return r end
				local d = w.Driver
				local f = {}
				for k, v in pairs(GOOD) do f[k] = v end
				for k, v in pairs(sc[3]) do if v == NONE then f[k] = nil else f[k] = v end end
				if shotStub(d, "ReachFacts", function() return f end) == false then return "no shot stub (L.PhotoKit)" end
				if not (sc[4] or sc[5]) then shotStub(w.Drive, "Sorted", function() return {} end) end -- nobody waiting: the full row
				refreshUI(w)
				if not sc[4] then return true end
				if type(d.ShowSheet) ~= "function" or not d.ShowSheet("reach") then return "no check sheet" end
				local s = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.reach
				if type(s) == "table" and type(s.update) == "function" then s.update() end
				return true
			end,
			hide = function()
				local W = L.W()
				local s = W and W.UI and W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.reach
				if type(s) == "table" and type(s.frame) == "table" and type(s.frame.Close) == "function" then pcall(s.frame.Close, s.frame, true) end
				local b = tourScreen("console_open")
				if b and type(b.hide) == "function" then pcall(b.hide) end
			end })
	end
end

---------------------------------------------------------------------------
-- tests/layout/cant_fly_screens.lua: 2.6.3 step 06a (cant_fly_card)
---------------------------------------------------------------------------

screen({ id = "cant_fly_card", side = "rider", noWin = true,
	title = "Can't fly there? Bird card beside the flight map (12-word budget)",
	need = gate("UI.Bird and UI.FlightPins", function(W)
		return type(W.Mod("UI.Bird")) == "table" and type(W.Mod("UI.FlightPins")) == "table"
	end),
	run = function(w)
		local Bd = w.Mod("UI.Bird")
		local FP = w.Mod("UI.FlightPins")
		if shotStub(w, "FlightUnreachable", function(dest) return dest == "Gadgetzan" end) == false then
			return "no shot stub (L.PhotoKit)"
		end
		local now = type(GetTime) == "function" and GetTime() or 0
		shotStub(w.UI, "Drivers", function()
			return { {
				key = "mia runner", name = "Mia Runner", short = "Wolfgangbert",
				dest = "Gadgetzan", price = 10000, state = "open", team = 3, heard = now,
			} }
		end)
		if FP and FP.Hide then FP.Hide() end
		if Bd and Bd.Hide then Bd.Hide() end
		local tf = _G["TaxiFrame"]
		if not tf then
			tf = CreateFrame("Frame", "TaxiFrame", UIParent)
			tf:SetSize(603, 638)
			tf:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -118)
		end
		tf:Show()
		w.Fire("TAXIMAP_CLOSED")
		if not (Bd and Bd.Show and Bd.Show()) then return "UI.Bird.Show() returned false" end
		return true
	end,
	hide = function(w)
		local Bd = w and w.Mod("UI.Bird")
		if Bd and Bd.Hide then Bd.Hide() end
		local tf = _G["TaxiFrame"]
		if tf and tf.Hide then tf:Hide() end
	end })

---------------------------------------------------------------------------
-- tests/layout/cant_fly_screens.lua: 2.6.3 step 06b (skip_boat_card, skip_boat_card_boat)
---------------------------------------------------------------------------

screen({ id = "skip_boat_card", side = "rider", noWin = true,
	title = "Skip the boat/zeppelin Bird card on a dock or tower (12-word budget)",
	need = gate("UI.Bird", function(W)
		return type(W.Mod("UI.Bird")) == "table" and type(W.Mod("UI.Bird").ShowDock) == "function"
	end),
	run = function(w)
		local Bd = w.Mod("UI.Bird")
		local FP = w.Mod("UI.FlightPins")
		local now = type(GetTime) == "function" and GetTime() or 0
		shotStub(w.UI, "Drivers", function()
			return { {
				key = "mia runner", name = "Mia Runner", short = "Wolfgangbert",
				dest = "Undercity", price = 10000, state = "open", team = 3, heard = now,
			} }
		end)
		shotStub(w, "Faction", function() return "H" end)
		shotStub(w, "MyPosition", function() return 1411, 0.5082, 0.1354 end)
		if FP and FP.Hide then FP.Hide() end
		if Bd and Bd.Hide then Bd.Hide() end
		local tf = _G["TaxiFrame"]
		if tf and tf.Hide then tf:Hide() end
		if not (Bd and Bd.ShowDock and Bd.ShowDock(true)) then return "UI.Bird.ShowDock() returned false" end
		return true
	end,
	hide = function(w)
		local Bd = w and w.Mod("UI.Bird")
		if Bd and Bd.Hide then Bd.Hide() end
	end })

screen({ id = "skip_boat_card_boat", side = "rider", noWin = true,
	title = "Skip the boat Bird card on a boat dock (12-word budget)",
	need = gate("UI.Bird", function(W)
		return type(W.Mod("UI.Bird")) == "table" and type(W.Mod("UI.Bird").ShowDock) == "function"
	end),
	run = function(w)
		local Bd = w.Mod("UI.Bird")
		local FP = w.Mod("UI.FlightPins")
		local now = type(GetTime) == "function" and GetTime() or 0
		shotStub(w.UI, "Drivers", function()
			return { {
				key = "mia runner", name = "Mia Runner", short = "Wolfgangbert",
				dest = "Ratchet", price = 10000, state = "open", team = 3, heard = now,
			} }
		end)
		shotStub(w, "Faction", function() return "A" end)
		shotStub(w, "MyPosition", function() return 1434, 0.2567, 0.7308 end)
		if FP and FP.Hide then FP.Hide() end
		local prev = Bd and Bd.Card and Bd.Card()
		if prev and prev.Hide then prev:Hide() end
		if Bd and Bd.Hide then Bd.Hide() end
		local tf = _G["TaxiFrame"]
		if tf and tf.Hide then tf:Hide() end
		if not (Bd and Bd.ShowDock and Bd.ShowDock(true)) then return "UI.Bird.ShowDock() returned false" end
		return true
	end,
	hide = function(w)
		local Bd = w and w.Mod("UI.Bird")
		if Bd and Bd.Hide then Bd.Hide() end
	end })

---------------------------------------------------------------------------
-- tests/layout/cant_fly_screens.lua: 2.6.3 step 05d (next_stop_card)
---------------------------------------------------------------------------

screen({ id = "next_stop_card", side = "rider", noWin = true,
	title = "Next stop self-appearing card (12-word budget)",
	need = gate("UI.Bird", function(W)
		return type(W.Mod("UI.Bird")) == "table" and type(W.Mod("UI.Bird").TryNextStop) == "function"
	end),
	run = function(w)
		local Bd = w.Mod("UI.Bird")
		local FP = w.Mod("UI.FlightPins")
		local now = type(GetTime) == "function" and GetTime() or 0
		if w.Booking then
			shotStub(w.Booking, "ON", true)
			shotStub(w.Booking, "State", function() return { active = false } end)
			shotStub(w.Booking, "Plan", function(place, cap)
				return {
					place = place,
					maxCopper = cap,
					count = 1,
					drivers = { {
						key = "mia runner",
						name = "Mia Runner",
						price = 10000,
						addr = "Mia Runner",
						driver = {
							key = "mia runner",
							name = "Mia Runner",
							short = "Wolfgangbert",
							dest = place,
							price = 10000,
							state = "open",
							team = 3,
							heard = now,
						},
					} },
				}
			end)
		end
		if w.net then shotStub(w.net, "cantSend", false) end
		shotStub(w, "ride", nil)
		if w.db then
			shotStub(w.db, "nextStop", true)
			-- an older Wuber without the card's own switch
			shotStub(w.db, "suggestions", true)
			shotStub(w.db, "birdTip", true)
		end
		if w.Heading then
			shotStub(w.Heading, "Best", function()
				return { source = "polestar", place = "Gadgetzan", handin = false, mark = false, since = now }
			end)
		end
		if w.UI and w.UI.state and w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
		if FP and FP.Hide then FP.Hide() end
		local prev = Bd and Bd.Card and Bd.Card()
		if prev and prev.Hide then prev:Hide() end
		if Bd and Bd.Hide then Bd.Hide() end
		if Bd and Bd.HideNextStop then Bd.HideNextStop(true) end
		if not (Bd and Bd.TryNextStop and Bd.TryNextStop(true)) then return "UI.Bird.TryNextStop() returned false" end
		return true
	end,
	hide = function(w)
		local Bd = w and w.Mod("UI.Bird")
		if Bd and Bd.HideNextStop then Bd.HideNextStop(true) end
	end })

-- tests/layout/nobody_screens.lua: 2.6.3 step 03c (sorry_nobody_asked, sorry_nobody_open)
do
	local function showNobody(w, opts)
		local Bd = mod(w, "UI.Bird")
		if Bd then
			if type(Bd.Hide) == "function" then pcall(Bd.Hide) end
			local card = type(Bd.Card) == "function" and Bd.Card()
			if card and type(card.Hide) == "function" then pcall(card.Hide, card) end
		end
		if shotStub(w, "Booking", {
			ON = true,
			State = function()
				return {
					active = false,
					place = opts.place,
					list = opts.asked and { { key = "mia", name = "Mia" } } or {},
					declined = {},
					status = "nobody",
				}
			end,
		}) == false then
			return "no shot stub (L.PhotoKit)"
		end
		shotStub(w.UI, "BountyMine", function()
			return { place = opts.place, copper = 5000 }
		end)
		shotStub(w.UI, "IsWatching", function() return false end)
		shotStub(w, "ride", {
			id = opts.id,
			driver = "",
			driverKey = "",
			dest = opts.place,
			price = 0,
			state = "declined",
			at = 1,
		})
		if w.db then shotStub(w.db, "selfPinAt", {}) end
		if w.UI and type(w.UI.Toggle) == "function" then w.UI.Toggle(true) end
		if w.UI and w.UI.state and w.UI.state.splashing and type(w.UI.EndSplash) == "function" then w.UI.EndSplash() end
		if w.UI and type(w.UI.Show) == "function" then w.UI.Show("sorry") end
		if w.UI and type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
		local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.sorry
		if not (s and s.frame and s.frame:IsShown()) then return "sorry screen not shown" end
		if not (s.unpin and s.unpin:IsShown()) then return "Unpin button not shown" end
		if not (s.watch and s.watch:IsShown()) then return "bell button not shown" end
		return true
	end
	screen({ id = "sorry_nobody_asked", side = "rider",
		title = "Sorry screen when all asked drivers declined or timed out (2.6.3 03c)",
		need = gate("nobody screen (W.Booking)", function(W) return type(W.Booking) == "table" end),
		run = function(w)
			return showNobody(w, { id = "shot-nobody-asked", place = "Booty Bay", asked = true })
		end })
	screen({ id = "sorry_nobody_open", side = "rider",
		title = "Sorry screen when no driver is open to the place (2.6.3 03c)",
		need = gate("nobody screen (W.Booking)", function(W) return type(W.Booking) == "table" end),
		run = function(w)
			return showNobody(w, { id = "shot-nobody-open", place = "Booty Bay", asked = false })
		end })

	-- (2.7.0) why a driver said no: helping them already (the title says so), on their crew, or held a while
	local function showWhy(w, reason)
		if shotStub(w, "Booking", { ON = false }) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(w, "ride", {
			id = "shot-why-" .. reason, driver = "Morgrim Ashvale", driverKey = "morgrim ashvale", short = "Morgrim",
			dest = "Booty Bay", price = 0, state = "declined", reason = reason, at = 1,
		})
		if w.UI and type(w.UI.Toggle) == "function" then w.UI.Toggle(true) end
		if w.UI and w.UI.state and w.UI.state.splashing and type(w.UI.EndSplash) == "function" then w.UI.EndSplash() end
		if w.UI and type(w.UI.Show) == "function" then w.UI.Show("sorry") end
		if w.UI then refreshUI(w) end
		local s = w.UI and w.UI.state and w.UI.state.screens and w.UI.state.screens.sorry
		if not (s and s.frame and s.frame:IsShown()) then return "sorry screen not shown" end
		return true
	end
	for _, reason in ipairs({ "helper", "crew", "hold", "invite", "group" }) do
		screen({ id = "sorry_why_" .. reason, side = "rider",
			title = "Sorry screen: the driver's reason is '" .. reason .. "' (2.7.0)",
			need = gate("decline reason screen (W.ride on the sorry screen)", function(W) return type(W.UI) == "table" end),
			run = function(w) return showWhy(w, reason) end })
	end

	-- (2.7.0) a summon that is finishing with no box yet, and one that did not go through
	local function showSummonNote(w, extra)
		if shotStub(w, "Booking", { ON = false }) == false then return "no shot stub (L.PhotoKit)" end
		local ride = { id = "shot-note", driver = "Morgrim Ashvale", driverKey = "morgrim ashvale", short = "Morgrim",
			dest = "Booty Bay", price = 0, at = 1, grouped = true }
		for k, v in pairs(extra) do ride[k] = v end
		shotStub(w, "ride", ride)
		if w.UI and type(w.UI.Toggle) == "function" then w.UI.Toggle(true) end
		if w.UI and w.UI.state and w.UI.state.splashing and type(w.UI.EndSplash) == "function" then w.UI.EndSplash() end
		if w.UI and type(w.UI.Show) == "function" then w.UI.Show("found") end
		if w.UI then refreshUI(w) end
		local s = w.UI and w.UI.state and w.UI.state.screens and w.UI.state.screens.found
		if not (s and s.frame and s.frame:IsShown()) then return "ride screen not shown" end
		return true
	end
	for _, v in ipairs({
		{ "ride_finishing", "the driver's summon is finishing", { state = "summoning", finishing = true } },
		{ "ride_summon_failed", "the summon did not go through", { state = "ingroup", summonFailed = true } },
	}) do
		screen({ id = v[1], side = "rider", title = "Ride screen: " .. v[2] .. " (2.7.0)",
			need = gate("ride screen (W.ride)", function(W) return type(W.UI) == "table" end),
			run = function(w) return showSummonNote(w, v[3]) end })
	end
	-- (2.7.0) a crew ride: the ride card and the end screen say so, with no fare and no rating
	local function showCrew(w, state, page)
		if shotStub(w, "Booking", { ON = false }) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(w, "ride", {
			id = "shot-crew-" .. state, driver = "Morgrim Ashvale", driverKey = "morgrim ashvale", short = "Morgrim",
			dest = "Booty Bay", price = 0, state = state, crewRide = true, at = 1,
		})
		if w.UI and type(w.UI.Toggle) == "function" then w.UI.Toggle(true) end
		if w.UI and w.UI.state and w.UI.state.splashing and type(w.UI.EndSplash) == "function" then w.UI.EndSplash() end
		if w.UI and type(w.UI.Show) == "function" then w.UI.Show(page) end
		if w.UI then refreshUI(w) end
		local s = w.UI and w.UI.state and w.UI.state.screens and w.UI.state.screens[page]
		if not (s and s.frame and s.frame:IsShown()) then return page .. " screen not shown" end
		return true
	end
	for _, v in ipairs({ { "crew_ride", "ingroup", "found" }, { "crew_ride_done", "done", "done" } }) do
		screen({ id = v[1], side = "rider", title = "Crew ride: the " .. v[3] .. " screen says so (2.7.0)",
			need = gate("crew ride screens (W.ride on the " .. v[3] .. " screen)", function(W) return type(W.UI) == "table" end),
			run = function(w) return showCrew(w, v[2], v[3]) end })
	end
end

---------------------------------------------------------------------------
-- tests/layout/stay_card_screens.lua: quiet stay card, Close busy-hour line, [Just 10 more minutes], and end summary
---------------------------------------------------------------------------

screen({ id = "console_stay_busy", side = "driver", unfold = true,
	title = "Driver console: quiet stay card (busy soon), Close second line, and Just 10 more minutes",
	need = gate("quiet stay card (Drive.BusySoon, Driver.StayLine, Driver.TenMoreInfo, the tour's console_open)", function(W)
		return type(W.Drive) == "table" and type(W.Driver) == "table"
			and type(W.Driver.StayLine) == "function" and type(W.Driver.TenMoreInfo) == "function"
			and haveTour("console_open")
	end),
	run = function(w)
		local r = runOf("console_open")(w)
		if r ~= true then return r end
		local dr, d = w.Drive, w.Driver
		if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "IsPaused", function() return false end)
		shotStub(dr, "Sorted", function() return {} end)
		shotStub(dr, "BusySoon", function() return 12 end)
		shotStub(d, "StayLine", function()
			return w.Plural(12, "Don't leave now: it usually gets busy in %d minute.", "Don't leave now: it usually gets busy in %d minutes.")
		end)
		shotStub(d, "TenMoreInfo", function() return { mode = "offer", mins = 12 } end)
		refreshUI(w)
		return true
	end,
	hide = function()
		local b = tourScreen("console_open")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

screen({ id = "console_stay_done", side = "driver", unfold = true,
	title = "Driver console: quiet stay card fallback and ten-minute end summary",
	need = gate("quiet stay card summary (Driver.StayLine, Driver.TenMoreInfo, the tour's console_open)", function(W)
		return type(W.Drive) == "table" and type(W.Driver) == "table"
			and type(W.Driver.StayLine) == "function" and type(W.Driver.TenMoreInfo) == "function"
			and haveTour("console_open")
	end),
	run = function(w)
		local r = runOf("console_open")(w)
		if r ~= true then return r end
		local dr, d = w.Drive, w.Driver
		if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "IsPaused", function() return false end)
		shotStub(dr, "Sorted", function() return {} end)
		shotStub(d, "StayLine", function() return w.L["It can take a while. That is normal."] end)
		shotStub(d, "TenMoreInfo", function() return { mode = "done", rides = 2, copper = 16000 } end)
		refreshUI(w)
		return true
	end,
	hide = function()
		local b = tourScreen("console_open")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

screen({ id = "console_waiting_room", side = "driver",
	title = "Driver console (Simple): waiting room with live rider count and Advertise pointer",
	need = gate("waiting room (Driver.StayLine, BusyZones.Summary, the tour's console_open)", function(W)
		return type(W.Drive) == "table" and type(W.Driver) == "table"
			and type(W.Driver.StayLine) == "function" and type(W.BusyZones) == "table"
			and haveTour("console_open")
	end),
	run = function(w)
		local r = runOf("console_open")(w)
		if r ~= true then return r end
		local dr, d = w.Drive, w.Driver
		if shotStub(w.db, "advanced", false) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "IsOpen", function() return true end)
		shotStub(dr, "IsPaused", function() return false end)
		shotStub(dr, "Sorted", function() return {} end)
		shotStub(dr, "Crew", function() return {} end)
		if type(w.Bounty) == "table" then
			shotStub(w.Bounty, "Demand", function() return nil end)
		end
		shotStub(w.BusyZones, "Summary", function() return { riders = 4, asking = 4, checking = 0, zones = {} } end)
		shotStub(d, "AdvertPlan", function() return { text = "[Wuber] Summoning!" } end)
		refreshUI(w)
		return true
	end,
	hide = function()
		local b = tourScreen("console_open")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

screen({ id = "console_waiting_room_one", side = "driver",
	title = "Driver console (Simple): waiting room with one rider looking",
	need = gate("waiting room singular (Driver.StayLine, BusyZones.Summary, the tour's console_open)", function(W)
		return type(W.Drive) == "table" and type(W.Driver) == "table"
			and type(W.Driver.StayLine) == "function" and type(W.BusyZones) == "table"
			and haveTour("console_open")
	end),
	run = function(w)
		local r = runOf("console_open")(w)
		if r ~= true then return r end
		local dr, d = w.Drive, w.Driver
		if shotStub(w.db, "advanced", false) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "IsOpen", function() return true end)
		shotStub(dr, "IsPaused", function() return false end)
		shotStub(dr, "Sorted", function() return {} end)
		shotStub(dr, "Crew", function() return {} end)
		if type(w.Bounty) == "table" then
			shotStub(w.Bounty, "Demand", function() return nil end)
		end
		shotStub(w.BusyZones, "Summary", function() return { riders = 1, asking = 1, checking = 0, zones = {} } end)
		shotStub(d, "AdvertPlan", function() return { text = "[Wuber] Summoning!" } end)
		refreshUI(w)
		return true
	end,
	hide = function()
		local b = tourScreen("console_open")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

---------------------------------------------------------------------------
-- tests/layout/streak_records_screens.lua: day streak, keep-streak nudge, 10th rider praise, and shift best night
---------------------------------------------------------------------------

screen({ id = "console_streak_praise", side = "driver",
	title = "Driver console: day streak and 10th rider praise line",
	need = gate("streak and praise lines (Driver.StreakLine, Driver.PraiseLine, the tour's console_open)", function(W)
		return type(W.Drive) == "table" and type(W.Driver) == "table"
			and type(W.Driver.StreakLine) == "function" and type(W.Driver.PraiseLine) == "function"
			and haveTour("console_open")
	end),
	run = function(w)
		local r = runOf("console_open")(w)
		if r ~= true then return r end
		local dr, d = w.Drive, w.Driver
		if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "IsPaused", function() return false end)
		shotStub(w, "Advanced", function() return false end)
		shotStub(d, "StreakLine", function() return w.Lf("Day %d of your streak.", 4), "gold" end)
		shotStub(d, "PraiseLine", function() return w.L["That's your 10th rider tonight."] end)
		shotStub(d, "ConsoleHasCard", function() return false end)
		refreshUI(w)
		return true
	end,
	hide = function()
		local b = tourScreen("console_open")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

screen({ id = "console_streak_nudge", side = "driver",
	title = "Driver console: keep-streak nudge while open",
	need = gate("keep-streak nudge (Driver.StreakLine, the tour's console_open)", function(W)
		return type(W.Drive) == "table" and type(W.Driver) == "table"
			and type(W.Driver.StreakLine) == "function"
			and haveTour("console_open")
	end),
	run = function(w)
		local r = runOf("console_open")(w)
		if r ~= true then return r end
		local dr, d = w.Drive, w.Driver
		if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "IsPaused", function() return false end)
		shotStub(w, "Advanced", function() return false end)
		shotStub(d, "StreakLine", function() return w.Lf("One fare today keeps your %d-day streak.", 4), "amber" end)
		shotStub(d, "PraiseLine", function() return nil end)
		refreshUI(w)
		return true
	end,
	hide = function()
		local b = tourScreen("console_open")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

screen({ id = "shift_best_night", side = "driver",
	title = "Shift complete card: New best night!",
	need = gate("shift best night (Driver.ShiftBestNight, the tour's shift)", function(W)
		return type(W.Driver) == "table" and type(W.Driver.ShiftBestNight) == "function"
			and haveTour("shift")
	end),
	run = function(w)
		local d = w.Driver
		if shotStub(d, "ShiftBestNight", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
		local r = runOf("shift")(w)
		if r ~= true then return r end
		return true
	end,
	hide = function()
		local b = tourScreen("shift")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

---------------------------------------------------------------------------
-- tests/layout/reply_chip_screens.lua: 2.6.3 step 14d (Whisper back chip)
---------------------------------------------------------------------------

do
	local function consoleReply(id, title, on, blocked)
		screen({ id = id, side = "driver", unfold = false, title = title,
			need = gate("the tour's console_open", function(W) return type(W.Drive) == "table" and type(W.Driver) == "table" and haveTour("console_open") end),
			run = function(w)
				local r = runOf("console_open")(w)
				if r ~= true then return r end
				local dr, d = w.Drive, w.Driver
				local opts = dr.opts and dr.opts() or {}
				if shotStub(w.db, "advanced", true) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(opts, "autoReply", on)
				shotStub(opts, "autoInvite", true)
				shotStub(opts, "watchPublic", not blocked)
				shotStub(opts, "whisperMode", "auto")
				local list = dr.Sorted and dr.Sorted() or {}
				if type(list) == "table" and #list > 1 then
					shotStub(dr, "Sorted", function() return { list[1] } end)
				end
				shotStub(dr, "Crew", function() return {} end)
				if type(w.Bounty) == "table" then
					shotStub(w.Bounty, "Demand", function() return nil end)
				end
				if type(d.RefreshNow) == "function" then d.RefreshNow() end
				local ui = type(d.ui) == "table" and d.ui.console
				if not (ui and ui.replyChip and ui.replyChip:IsShown()) then
					return "Drive tab reply chip not shown"
				end
				return true
			end,
			hide = function()
				local b = tourScreen("console_open")
				if b and type(b.hide) == "function" then pcall(b.hide) end
			end })
	end
	consoleReply("console_reply_off", "Driver console: Riders line with Whisper back: off", false, false)
	consoleReply("console_reply_on", "Driver console: Riders line with Whisper back: on", true, false)

	local wait, maxWait = timing("float_open")
	local function floatReply(id, title, on, blocked)
		screen({ id = id, side = "driver", title = title, wait = wait, maxWait = maxWait,
			need = gate("the tour's float_open", function(W) return type(W.Drive) == "table" and type(W.Driver) == "table" and haveTour("float_open") end),
			ready = hookIf("float_open", "ready"),
			run = function(w)
				local r = runOf("float_open")(w)
				if r ~= true then return r end
				local dr, d = w.Drive, w.Driver
				local opts = dr.opts and dr.opts() or {}
				if shotStub(w.db, "advanced", true) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(opts, "autoReply", on)
				shotStub(opts, "autoInvite", true)
				shotStub(opts, "watchPublic", not blocked)
				shotStub(opts, "whisperMode", "auto")
				local scr = w.Mod and w.Mod("UI.Driver.Screens")
				local m = scr and scr.st and scr.st.mini
				if m then m.dirty = true end
				if type(d.UpdateMini) == "function" then d.UpdateMini() end
				if not (m and m.reply and m.reply:IsShown()) then
					return "mini reply chip not shown"
				end
				return true
			end,
			post = hookIf("float_open", "post"),
			hide = function()
				local b = tourScreen("float_open")
				if b and type(b.hide) == "function" then pcall(b.hide) end
			end })
	end
	floatReply("float_reply_blocked", "Floating console: Whisper back: off (blocked by setting)", true, true)
	floatReply("float_reply_off", "Floating console: Whisper back: off", false, false)
	floatReply("float_reply_on", "Floating console: Whisper back: on", true, false)
end

-- (2.6.3 step 05a) For you suggestions row on Ride home + Simple Where to? tiles
do
	local function forYouScreen(id, title, opts)
		screen({ id = id, side = "rider", title = title,
			need = gate("For you suggestions (W.ForYou, the tour's home)", function(W)
				return type(W.ForYou) == "function" and haveTour("home")
			end),
			run = function(w)
				local okBd, Bd = pcall(w.Mod, "UI.Bird")
				if okBd and type(Bd) == "table" and type(Bd.Hide) == "function" then Bd.Hide() end
				if w.db then
					shotStub(w.db, "coach", true)
					shotStub(w.db, "advanced", opts.simple ~= true)
					shotStub(w.db, "suggestions", true)
					shotStub(w.db, "groupFinder", false)
				end
				local okC, Coach = pcall(w.Mod, "UI.Coach")
				if okC and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
				local c = type(w.Char) == "function" and w.Char() or nil
				if type(c) == "table" then shotStub(c, "forYouDismissed", {}) end
				if shotStub(w, "ForYou", function() return opts.items end) == false then
					return "no shot stub (L.PhotoKit)"
				end
				shotStub(w.UI, "Drivers", function()
					local list = {
						{ key = "bob", name = "Bob", service = "Bob", dest = "Orgrimmar", price = 5000, state = "open", team = 3 },
						{ key = "vex", name = "Vex", service = "Vex", dest = "Booty Bay", price = 10000, state = "open", team = 3 },
					}
					if opts.usual then
						list[#list + 1] = { key = "mia", name = "Mia", service = "Mia", dest = "Undercity", price = 5000, state = "open", team = 3 }
					end
					return list
				end)
				shotStub(w, "Usual", function() return opts.usual end)
				if w.UI and w.UI.state then
					shotStub(w.UI.state, "frontDoorTried", true)
					w.UI.state.homeList = false; w.UI.state.wherePlace = nil; w.UI.state.filter = nil
				end
				w.UI.Show("home")
				if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
				refreshUI(w)
				return true
			end })
	end
	forYouScreen("home_foryou_0", "Advanced Home with 0 next-stop offers (row hidden)", { items = {} })
	forYouScreen("home_foryou_1", "Advanced Home with home/quest clutter filtered out (row hidden)", {
		items = { { kind = "home", place = "Orgrimmar", count = 1, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000, state = "open" } } },
	})
	forYouScreen("home_foryou_3", "Advanced Home with 1 clean Summon me button (quest clutter filtered out)", {
		items = {
			{ kind = "handin", place = "Orgrimmar", count = 2, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000, state = "open" } },
			{ kind = "next", place = "Booty Bay", driver = { key = "vex", name = "Vex", service = "Vex", price = 10000, state = "open" } },
			{ kind = "quests", place = "Tanaris", count = 4, driver = nil },
		},
	})
	forYouScreen("where_to_foryou", "Simple Home Where to? with plain tiles (no quest/guide labels)", {
		simple = true,
		items = {
			{ kind = "home", place = "Orgrimmar", count = 1, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000, state = "open" } },
			{ kind = "next", place = "Booty Bay", driver = { key = "vex", name = "Vex", service = "Vex", price = 10000, state = "open" } },
			{ kind = "quests", place = "Tanaris", count = 4, driver = nil },
		},
	})
	forYouScreen("home_folded_usual_foryou", "Folded Home with Your usual and 1 clean Summon me button", {
		usual = { dest = "Undercity", driverKey = "mia" },
		items = {
			{ kind = "handin", place = "Orgrimmar", count = 2, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000, state = "open" } },
			{ kind = "next", place = "Booty Bay", driver = { key = "vex", name = "Vex", service = "Vex", price = 10000, state = "open" } },
			{ kind = "quests", place = "Tanaris", count = 4, driver = nil },
		},
	})
end

-- (2.6.3 step 17h) VIG celebration card and VIG driver card on Home
do
	local function stopVig(w)
		local okM, M = pcall(w.Mod, "FX.Moments")
		if okM and type(M) == "table" and type(M.StopVig) == "function" then pcall(M.StopVig) end
		if w and w._vigRestoreMinimap then
			local mm = w._vigRestoreMinimap
			w._vigRestoreMinimap = nil
			if mm.Show then mm:Show() end
		end
	end
	screen({ id = "vig_celebration", side = "rider", noWin = true, wait = 0.5,
		title = "VIG celebration: gold crown, VIG kicker, and Very Important Geezer title",
		need = gate("VIG celebration (W.FX.OnVig)", function(W)
			return type(W.FX) == "table" and type(W.FX.OnVig) == "function"
		end),
		run = function(w)
			if shotStub(w.FX, "Mode", function() return "off" end) == false then
				return "no shot stub (L.PhotoKit)"
			end
			shotStub(w, "Print", function() end)
			shotStub(w, "Sound", function() end)
			if w.UI and w.UI.state and w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
			if w.UI and w.UI.Toggle and w.UI.state and w.UI.state.win and w.UI.state.win:IsShown() then w.UI.Toggle(false) end
			if w.UI and w.UI.state and w.UI.state.phone and w.UI.state.phone.Hide then w.UI.state.phone:Hide() end
			local mm = w.UI and w.UI.state and w.UI.state.minimap
			if mm and mm:IsShown() then
				mm:Hide()
				w._vigRestoreMinimap = mm
			end
			for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini", "WuberDriveFrame", "WuberInFlight", "WuberNewsCard", "WuberCrewOffer", "WuberBell" }) do
				local f = _G[name]
				if type(f) == "table" and type(f.Hide) == "function" then f:Hide() end
			end
			local okBd, Bd = pcall(w.Mod, "UI.Bird")
			if okBd and type(Bd) == "table" and type(Bd.Hide) == "function" then pcall(Bd.Hide) end
			local okFP, FP = pcall(w.Mod, "UI.FlightPins")
			if okFP and type(FP) == "table" and type(FP.Hide) == "function" then pcall(FP.Hide) end
			undo(function() stopVig(w) end)
			w.FX.OnVig(true)
			return true
		end,
		afterShot = function() stopVig(L.W()) end,
		hide = function() stopVig(L.W()) end })

	screen({ id = "home_vig", side = "rider",
		title = "Rider home: VIG driver card with gold look, VIG badge, and rank chip",
		need = gate("VIG driver card (W.FX.OnVig, the tour's home)", function(W)
			return type(W.FX) == "table" and type(W.FX.OnVig) == "function" and haveTour("home")
		end),
		run = function(w)
			local okBd, Bd = pcall(w.Mod, "UI.Bird")
			if okBd and type(Bd) == "table" and type(Bd.Hide) == "function" then pcall(Bd.Hide) end
			if w.db then
				shotStub(w.db, "coach", true)
				shotStub(w.db, "openMapHint", true)
				shotStub(w.db, "advanced", true)
				shotStub(w.db, "groupFinder", false)
			end
			local okC, Coach = pcall(w.Mod, "UI.Coach")
			if okC and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then pcall(Coach.stopCoachForNow) end
			local now = type(GetTime) == "function" and GetTime() or 0
			if shotStub(w.UI, "Drivers", function()
				return {
					{
						key = "bob stone", name = "Bob Stone", short = "Bob Stone",
						service = "Bob's Rides", dest = "Undercity", price = 6000,
						state = "open", team = 3, heard = now, badge = "star", rank = 35, vig = true,
					},
					{
						key = "mia runner", name = "Mia Runner", short = "Mia Runner",
						service = "Mia's Rides", dest = "Orgrimmar", price = 5000,
						state = "open", team = 3, heard = now, badge = "bolt",
					},
				}
			end) == false then
				return "no shot stub (L.PhotoKit)"
			end
			shotStub(w, "IsVig", function(k) return k == "bob stone" end)
			shotStub(w, "Usual", function() return nil end)
			if w.UI and w.UI.state then
				shotStub(w.UI.state, "frontDoorTried", true)
				w.UI.state.homeList = false; w.UI.state.wherePlace = nil; w.UI.state.filter = nil
			end
			w.UI.Show("home")
			if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
			refreshUI(w)
			return true
		end })

	-- (2.9.1 Part G) VIG gold driver rows + WUBER HOUR + normal row across living skins, Daylight Deluxe, Colorblind, and Confirm
	local vigSavedTheme, vigSavedGlass, vigSavedCB
	local function restoreVigLook(w)
		if vigSavedTheme == nil or type(w) ~= "table" or type(w.Theme) ~= "table" then return end
		if type(w.Theme.Skins) == "table" and type(w.Theme.Skins.SetColorblind) == "function" and vigSavedCB ~= nil then
			pcall(w.Theme.Skins.SetColorblind, vigSavedCB)
		end
		if type(w.Theme.SetTheme) == "function" then pcall(w.Theme.SetTheme, vigSavedTheme) end
		if type(w.Theme.SetGlass) == "function" and vigSavedGlass ~= nil then pcall(w.Theme.SetGlass, vigSavedGlass) end
		vigSavedTheme, vigSavedGlass, vigSavedCB = nil, nil, nil
	end
	local function runVigSkin(w, themeId, cb, openConfirm)
		local okBd, Bd = pcall(w.Mod, "UI.Bird")
		if okBd and type(Bd) == "table" and type(Bd.Hide) == "function" then pcall(Bd.Hide) end
		if w.db then
			shotStub(w.db, "coach", true)
			shotStub(w.db, "openMapHint", true)
			shotStub(w.db, "advanced", not openConfirm)
			shotStub(w.db, "groupFinder", false)
			shotStub(w.db, "favs", { ["vig rush"] = true })
		end
		local okC, Coach = pcall(w.Mod, "UI.Coach")
		if okC and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then pcall(Coach.stopCoachForNow) end
		local now = type(GetTime) == "function" and GetTime() or 0
		local list = {
			{
				key = "vig gold", name = "Vig Gold", short = "Vig Gold",
				service = "Gold Express", dest = "Undercity", price = 5000,
				state = "open", team = 3, queue = 0, avgSummon = 45, heard = now,
				badge = "star", rank = 35, vig = true,
			},
			{
				key = "vig rush", name = "Vig Rush", short = "Vig Rush",
				service = "Golden Hour", dest = "Booty Bay", price = 6700,
				state = "open", team = 3, queue = 0, avgSummon = 40, heard = now,
				badge = "flame", vig = true, wuberHour = true,
			},
			{
				key = "mia runner", name = "Mia Runner", short = "Mia Runner",
				service = "Mia's Rides", dest = "Orgrimmar", price = 5000,
				state = "open", team = 3, queue = 0, avgSummon = 50, heard = now,
				badge = "bolt",
			},
		}
		if shotStub(w.UI, "Drivers", function() return list end) == false then
			return "no shot stub (L.PhotoKit)"
		end
		shotStub(w.UI, "Driver", function(k) for _, d in ipairs(list) do if d.key == k then return d end end end)
		shotStub(w, "IsVig", function(k) return k == "vig gold" or k == "vig rush" end)
		shotStub(w, "Usual", function() return nil end)
		if vigSavedTheme == nil and type(w.Theme) == "table" then
			vigSavedTheme = type(w.Theme.ThemeId) == "function" and w.Theme.ThemeId() or "classic"
			vigSavedGlass = type(w.Theme.GlassSetting) == "function" and w.Theme.GlassSetting() or 20
			vigSavedCB = type(w.Theme.Skins) == "table" and type(w.Theme.Skins.IsColorblind) == "function" and w.Theme.Skins.IsColorblind() or false
		end
		if type(w.Theme) == "table" then
			if type(w.Theme.Skins) == "table" and type(w.Theme.Skins.SetColorblind) == "function" then
				w.Theme.Skins.SetColorblind(cb and true or false)
			end
			if type(w.Theme.SetTheme) == "function" then w.Theme.SetTheme(themeId) end
			if type(w.Theme.SetGlass) == "function" then w.Theme.SetGlass(20) end
		end
		if w.UI and w.UI.state then
			shotStub(w.UI.state, "frontDoorTried", true)
			w.UI.state.homeList = false; w.UI.state.wherePlace = nil; w.UI.state.filter = nil
		end
		if openConfirm then
			local confDrv = {
				key = "vig rush", name = "Goldrun", short = "Goldrun",
				service = "Goldrun", dest = "Orgrimmar", price = 6700,
				state = "open", queue = 0, avgSummon = 40, heard = now,
				badge = "flame", vig = true, wuberHour = true,
			}
			shotStub(w.UI, "Driver", function(k) if k == "vig rush" then return confDrv end end)
			w.UI.Show("confirm", "vig rush")
		else
			w.UI.Show("home")
		end
		if w.UI.state and w.UI.state.splashing and w.UI.EndSplash then w.UI.EndSplash() end
		refreshUI(w)
		return true
	end
	for _, sc in ipairs({
		{ id = "home_vig_arcane", theme = "arcane_plasma", cb = false, title = "Rider home (Arcane Plasma): VIG gold row, VIG + WUBER HOUR row, and normal row" },
		{ id = "home_vig_liquidgold", theme = "liquid_gold", cb = false, title = "Rider home (Liquid Gold): VIG gold row, VIG + WUBER HOUR row, and normal row" },
		{ id = "home_vig_daylight", theme = "daylight_deluxe", cb = false, title = "Rider home (Daylight Deluxe): VIG gold row, VIG + WUBER HOUR row, and normal row" },
		{ id = "home_vig_colorblind", theme = "colorblind_safe", cb = true, title = "Rider home (Colourblind-Safe): VIG gold row, VIG + WUBER HOUR row, and normal row" },
		{ id = "confirm_vig_wh", theme = "arcane_plasma", cb = false, confirm = true, title = "Confirm card (Arcane Plasma): VIG gold driver header with WUBER HOUR banner and Favourite heart" },
	}) do
		screen({ id = sc.id, side = "rider",
			title = sc.title,
			need = gate("VIG driver card (W.FX.OnVig, the tour's home)", function(W)
				return type(W.FX) == "table" and type(W.FX.OnVig) == "function" and haveTour("home")
			end),
			run = function(w) return runVigSkin(w, sc.theme, sc.cb, sc.confirm) end,
			afterShot = function() restoreVigLook(L.W()) end,
			hide = function() restoreVigLook(L.W()) end })
	end
end

-- (2.8.2) tests/layout/baller_screens.lua: BALLER MODE's Gold Aviator Shades (baller_stack, tip_baller_shades)
-- Nothing is sent: the shades are marked on your own key only (W.BallerMark keeps your own key out of WuberDB), and each
-- row's undo puts back what it changed (your own shades as they were, the emblem preview, the Silver Badge's tip).
do
	local function myKey(w)
		return w.myKey or (type(w.Me) == "function" and type(w.Key) == "function" and w.Key(w.Me())) or nil
	end
	local function top(h, size)
		local up = h and h:IsShown() and tonumber(h.lastUp)
		return up and (up + size) or nil, up
	end
	screen({ id = "baller_stack", side = "rider", noWin = true, wait = 0.6,
		title = "Over your own head: the VIG gold crown, your Pioneer emblem and the BALLER Gold Aviator Shades, stacked, none covering another",
		need = gate("BALLER shades over your head (W.Plates.BallerEnsureSelf, W.BallerMark)", function(W)
			return type(W.Plates) == "table" and type(W.Plates.BallerEnsureSelf) == "function" and type(W.Plates.SelfCrown) == "function"
				and type(W.Plates.BallerSelf) == "function" and type(W.BallerMark) == "function" and type(W.BallerShadesLine) == "function"
		end),
		run = function(w)
			local me = myKey(w)
			if not me then return "no key of my own" end
			if shotStub(w, "IsVig", function(k) return k == me end) == false then return "no shot stub (L.PhotoKit)" end
			if w.UI and w.UI.state and w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
			local left = type(w.BallerMarkLeft) == "function" and w.BallerMarkLeft(me) or nil
			local wall = type(w.WallNow) == "function" and w.WallNow() or nil
			local E = type(w.Emblem) == "table" and w.Emblem or nil
			local previewed = false
			undo(function()
				if previewed and E and type(E.Preview) == "function" then pcall(E.Preview, false) end
				if left and wall then pcall(w.BallerMark, me, "2", wall + left) else pcall(w.BallerMark, me, "0") end
				if type(w.Plates.EnsureSelf) == "function" then pcall(w.Plates.EnsureSelf) end
				if type(w.Plates.BallerEnsureSelf) == "function" then pcall(w.Plates.BallerEnsureSelf) end
			end)
			if type(w.Plates.EnsureSelf) == "function" then w.Plates.EnsureSelf() end
			if E and type(E.Preview) == "function" then
				E.Preview(true)
				previewed = true
			end
			w.BallerMark(me, "2")
			w.Plates.BallerEnsureSelf()
			return true
		end,
		post = function(w)
			local crown = w.Plates.SelfCrown()
			local e = type(w.Emblem) == "table" and type(w.Emblem.SelfHolder) == "function" and w.Emblem.SelfHolder() or nil
			local shades = w.Plates.BallerSelf()
			if not (crown and crown:IsShown()) then return "the crown does not show" end
			if not (shades and shades:IsShown()) then return "the shades do not show" end
			local crownTop = top(crown, 46)
			local eTop, eUp = top(e, e and tonumber(e.stackSize) or 0)
			local _, sUp = top(shades, 44)
			if not (crownTop and sUp) then return "the crown or the shades have no place over your head" end
			if eUp and eUp < crownTop then return ("the emblem (%s) overlaps the crown (top %s)"):format(eUp, crownTop) end
			if sUp < crownTop then return ("the shades (%s) overlap the crown (top %s)"):format(sUp, crownTop) end
			if eTop and sUp < eTop then return ("the shades (%s) overlap the emblem (top %s)"):format(sUp, eTop) end
			return true
		end })

	local function tipHide(w)
		local T = type(w) == "table" and w.Theme
		if type(T) == "table" and type(T.TipHide) == "function" then pcall(T.TipHide) end
	end
	screen({ id = "tip_baller_shades", side = "rider",
		title = "Trips: the Silver Badge's tooltip says how long the Gold Aviator Shades still last",
		need = gate("the Silver Badge's tip (W.BallerShadesLine, the tour's trips)", function(W)
			return type(W.BallerShadesLine) == "function" and type(W.Theme) == "table" and type(W.Theme.RefreshTip) == "function"
				and type(W.Theme.TipOwner) == "function" and haveTour("trips")
		end),
		run = function(w, view)
			local wall = type(w.WallNow) == "function" and w.WallNow() or 0
			if shotStub(w.db, "ballerBadge", w.db.ballerBadge or 1) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(w.db, "ballerShadesUntil", wall + 2 * 86400 + 14 * 3600 + 30)
			undo(tipHide)
			local r = runOf("trips")(w, view)
			if r ~= true then return r end
			if type(w.UI.Refresh) == "function" then w.UI.Refresh(true) end
			return true
		end,
		post = function(w)
			local bb = w.UI.trips and w.UI.trips.level and w.UI.trips.level.ballerBadge
			if not (bb and bb:IsVisible()) then return "the Silver Badge does not show" end
			bb.wuberTipShown = true
			w.Theme.RefreshTip(bb)
			if w.Theme.TipOwner() ~= bb then return "the tip did not show" end
			return true
		end,
		afterShot = function() tipHide(L.W()) end,
		hide = function()
			tipHide(L.W())
			local b = tourScreen("trips")
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
end


---------------------------------------------------------------------------
-- (2.9.0) GLOW UP: tests/layout/glow_up_rider_screens.lua (pay_glow, pay_glow_baller, done_glow, home_glow_rows, confirm_glow)
-- and tests/layout/glow_up_screens.lua (settings_glow, then console_glow), in extra_screens.lua's order (right after the BALLER
-- shades). Every demo value goes through the tour's shot stubs (a driver row's version and field 30, the two extra rows, the
-- tip, the console's GLOW UP info), put back before the next screen.
---------------------------------------------------------------------------
do
	local function glowGate(what, test) return gate(what, test) end
	-- a 2.9.0 driver row: version and field 30 as heardBeacon keeps them (shot stubs, put back by L.PhotoReset)
	local function lit(w, row, wire)
		if type(row) ~= "table" then return end
		shotStub(row, "ver", "2.9.0")
		shotStub(row, "glow", wire)
		shotStub(row, "glowTier", wire and w.GlowTier(wire) or nil)
	end
	local function screensOf(w) return w.UI and w.UI.state and w.UI.state.screens or {} end
	local function riderNeed(base)
		return glowGate("GLOW UP's rider screens (W.GlowForecast, UI.GlowSignFrame, the tour's " .. base .. ")", function(W)
			return type(W.GlowForecast) == "function" and type(W.GlowTier) == "function" and type(W.UI) == "table"
				and type(W.UI.GlowSignFrame) == "function" and haveTour(base)
		end)
	end
	-- the tour screen base, then tweak(w) (a demo value), then a refresh; post: the tour's post, then this row's
	local function derive(base, s, tweak, post)
		s.need = riderNeed(base)
		s.run = function(w, view)
			local r = runOf(base)(w, view)
			if r ~= true then return r end
			if shotStub(w.db, "glowOthers", w.db.glowOthers) == false then return "no shot stub (L.PhotoKit)" end
			local why = tweak(w)
			if why ~= nil and why ~= true then return why end
			if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() else w.UI.Refresh(true) end
			return true
		end
		s.post = function(w)
			local r = hookOf(base, "post")(w)
			if r ~= true and r ~= nil then return r end
			return post(w)
		end
		s.hide = function()
			local b = tourScreen(base)
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end
		return screen(s)
	end

	derive("pay", { id = "pay_glow", side = "rider",
		title = "Time to pay, 10 % chosen: the GLOW UP sign at the BALLER row's end is lit, with the up arrow" }, function(w)
		shotStub(w.db, "tipPct", 10)
		lit(w, w.drivers and w.drivers["mia runner"], "2")
	end, function(w)
		local s = screensOf(w).found
		local sign = s and s.glowSign
		if not (sign and sign:IsVisible()) then return "the GLOW UP sign does not show" end
		if sign.state ~= "lit" then return "the sign is " .. tostring(sign.state) .. ", not lit" end
		if not sign.arrow:IsShown() then return "no up arrow" end
		return true
	end)

	derive("pay_baller", { id = "pay_glow_baller", side = "rider",
		title = "Time to pay, BALLER MODE on: the GLOW UP sign white-gold, the tip a tier up" }, function(w)
		lit(w, w.drivers and w.drivers["mia runner"], "3")
	end, function(w)
		local s = screensOf(w).found
		local sign = s and s.glowSign
		if not (sign and sign:IsVisible()) then return "the GLOW UP sign does not show" end
		if sign.state ~= "baller" then return "the sign is " .. tostring(sign.state) .. ", not white-gold" end
		if not sign.arrow:IsShown() then return "no up arrow" end
		return true
	end)

	derive("done_paid", { id = "done_glow", side = "rider",
		title = "Done: the GLOW UP row under the thank-you card (the badge and the line)" }, function(w)
		if type(w.ride) == "table" then shotStub(w.ride, "glow", { tier = 2, up = true }) end
	end, function(w)
		local s = screensOf(w).done
		local gp = s and s.glowPill
		if not (gp and gp:IsVisible()) then return "the GLOW UP row does not show" end
		if not (gp.badge and gp.badge:IsVisible()) then return "the badge does not show" end
		return true
	end)

	derive("home", { id = "home_glow_rows", side = "rider", unfold = true,
		title = "Rider home: a GLOW UP badge on one row of each tier, two rows without" }, function(w)
		local ds = w.drivers
		if type(ds) ~= "table" or type(ds["mia runner"]) ~= "table" then return "the tour's home has no demo drivers" end
		local heard = ds["mia runner"].heard
		shotStub(ds, "zoe quill", { name = "Zoe Quill", key = "zoe quill", dest = "Undercity", price = 5500, state = "open", team = 3,
			service = "Zoe's Lights", heard = heard, badge = "star" })
		shotStub(ds, "kip fern", { name = "Kip Fern", key = "kip fern", dest = "Ratchet", price = 4500, state = "open", team = 3,
			service = "Kip's Rides", heard = heard, badge = "bolt" })
		lit(w, ds["mia runner"], "1")
		lit(w, ds["bob stone"], "4")
		lit(w, ds["ivy moss"], "7")
		lit(w, ds["zoe quill"], "X")
	end, function(w)
		local cards = w.UI.state and w.UI.state.cards or {}
		local want = { ["mia runner"] = 1, ["bob stone"] = 2, ["ivy moss"] = 3, ["zoe quill"] = 4 }
		for key, tier in pairs(want) do
			local c = cards[key]
			if c and c:IsVisible() then
				if not (c.glow and c.glow:IsVisible() and c.glow.tier == tier) then return key .. ": no tier " .. tier .. " badge" end
			end
		end
		local k = cards["kip fern"]
		if k and k.glow and k.glow:IsShown() then return "kip fern has a badge" end
		return true
	end)

	derive("confirm", { id = "confirm_glow", side = "rider", unfold = true,
		title = "Confirm: the request card with the BLAZING GLOW UP badge after the name" }, function(w)
		lit(w, w.drivers and w.drivers["mia runner"], "7")
	end, function(w)
		local s = screensOf(w).confirm
		local g = s and s.card and s.card.glow
		if not (g and g:IsVisible()) then return "the badge does not show on the request card" end
		return true
	end)

	-- Settings, Riding: the two GLOW UP rows under the two BALLER shades rows, scrolled into view
	screen({ id = "settings_glow", side = "settings", unfold = true,
		title = "Settings, Riding: Show my GLOW UP and Show GLOW UP on other players, under the BALLER shades rows",
		need = glowGate("GLOW UP's settings rows (the tour's settings)", function(W)
			return type(W.GlowTier) == "function" and haveTour("settings")
		end),
		run = function(w, view)
			local r = runOf("settings")(w, view)
			if r ~= true then return r end
			w.UI.OpenSettings("riding")
			local st = w.UI.settings
			local c = st and st.controls and st.controls.glowMine
			local row = c and c.row
			if not row then return "no Show my GLOW UP row" end
			if not (st.controls.glowOthers and st.controls.glowOthers.row) then return "no Show GLOW UP on other players row" end
			local top, rowTop = st.content and tonumber(st.content:GetTop()), tonumber(row:GetTop())
			if top and rowTop then
				local want = (st.scroll or 0) + (top - rowTop) - 120
				local target = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, want))
				st.scrollTarget, st.scroll = target, target
				if st.content and st.clip then
					st.content:ClearAllPoints()
					st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
				end
			end
			return true
		end,
		post = function(w)
			local st = w.UI.settings
			local mine, others = st.controls.glowMine, st.controls.glowOthers
			if not (mine.row:IsVisible() and others.row:IsVisible()) then return "the GLOW UP rows are not in view" end
			local b = st.controls.ballerOthers and st.controls.ballerOthers.row
			if b and not ((tonumber(b:GetTop()) or 0) > (tonumber(mine.row:GetTop()) or 0)) then
				return "Show my GLOW UP is not under Show shades on other players"
			end
			return true
		end })

	-- the Drive tab's console with the GLOW UP chip (GLOWING, 4 bars) and its tooltip open
	local function tipHide(w)
		local T = type(w) == "table" and w.Theme
		if type(T) == "table" and type(T.TipHide) == "function" then pcall(T.TipHide) end
	end
	screen({ id = "console_glow", side = "driver", unfold = true,
		title = "Driver console: the GLOW UP chip (GLOWING) with its tooltip open: the meter, the progress line, the never-fade line",
		need = glowGate("GLOW UP's console chip (Driver.GlowChipInfo, the tour's console_open)", function(W)
			return type(W.Driver) == "table" and type(W.Driver.GlowChipInfo) == "function" and type(W.Drive) == "table"
				and type(W.Theme) == "table" and type(W.Theme.RefreshTip) == "function" and haveTour("console_open")
		end),
		run = function(w, view)
			local r = runOf("console_open")(w, view)
			if r ~= true then return r end
			local dr, d = w.Drive, w.Driver
			local info = { tier = 2, bars = 4, toNext = 2 }
			if shotStub(dr, "GlowInfo", function() return info end) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(dr, "Selling", function() return true end)
			local progress = dr.GlowProgress
			shotStub(dr, "GlowProgress", function(i)
				local line = type(progress) == "function" and progress(i) or nil
				if type(line) == "string" and line ~= "" then return line end
				return w.Lf("You're %s: %s", w.L["GLOWING"], w.Plural(2, "1 more tipped ride to %s", "%d more tipped rides to %s", w.L["BLAZING"]))
			end)
			shotStub(w.db, "glowMine", true)
			undo(tipHide)
			if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
			local chip = d.ui and d.ui.console and d.ui.console.glowChip
			if not (chip and chip:IsShown()) then return "the GLOW UP chip does not show" end
			return true
		end,
		post = function(w)
			local d = w.Driver
			local chip = d.ui and d.ui.console and d.ui.console.glowChip
			if not (chip and chip:IsVisible()) then return "the GLOW UP chip is not in view" end
			if chip.text:IsTruncated() then return "the chip's words are cut" end
			chip.wuberTipShown = true
			w.Theme.RefreshTip(chip)
			if w.Theme.TipOwner() ~= chip then return "the chip's tooltip did not show" end
			return true
		end,
		afterShot = function() tipHide(L.W()) end,
		hide = function()
			tipHide(L.W())
			local b = tourScreen("console_open")
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
end


---------------------------------------------------------------------------
-- tests/layout/empty_ride_screens.lua: 2.6.3 step 10a (home_empty_seen0/1/3)
---------------------------------------------------------------------------

do
	local HOURS = {}
	for h = 0, 23 do
		HOURS[h] = { drivers = (h >= 18 and h <= 22) and (h - 17) or 0, asks = 0, nobody = 0, empty = 0 }
	end
	local function seenScreen(id, title, rows, endedPlace)
		screen({ id = id, side = "rider", unfold = true, title = title,
			need = gate("SeenToday and the tour's home_empty", function(W)
				return type(W.DriverList) == "table" and type(W.DriverList.SeenToday) == "function" and haveTour("home_empty")
			end),
			run = function(w, view)
				local r = runOf("home_empty")(w, view)
				if r ~= true then return r end
				if shotStub(w.DriverList, "SeenToday", function() return rows end) == false then
					return "no shot stub (L.PhotoKit)"
				end
				shotStub(w, "Usual", function() return nil end)
				if w.HourLog then shotStub(w.HourLog, "Hours", function() return HOURS end) end
				if endedPlace then
					shotStub(w, "WatchEnded", function(p) return p == endedPlace end)
				end
				refreshUI(w)
				return true
			end,
			wait = (timing("home_empty")), maxWait = select(2, timing("home_empty")),
			ready = hookIf("home_empty", "ready"), post = hookIf("home_empty", "post"), afterShot = hookIf("home_empty", "afterShot") })
	end
	seenScreen("home_empty_seen0", "Rider home, nobody online: 0 places seen earlier today (2.6.3 10a)", {})
	seenScreen("home_empty_seen1", "Rider home, nobody online: 1 place seen earlier today with Watch again (2.6.3 10a)", {
		{ place = "Orgrimmar", count = 2, ago = 2400 },
	}, "Orgrimmar")
	seenScreen("home_empty_seen3", "Rider home, nobody online: 3 places seen earlier today and 24-hour strip (2.6.3 10a)", {
		{ place = "Feathermoon Stronghold", count = 2, ago = 2400 },
		{ place = "Orgrimmar", count = 3, ago = 3600 },
		{ place = "Booty Bay", count = 1, ago = 7200 },
	}, "Orgrimmar")
	local function moreScreen(id, title, simple)
		screen({ id = id, side = "rider", unfold = not simple, title = title,
			need = gate("the tour's home_empty", function() return haveTour("home_empty") end),
			run = function(w, view)
				local r = runOf("home_empty")(w, view)
				if r ~= true then return r end
				if w.DriverList and type(w.DriverList.SeenToday) == "function" then shotStub(w.DriverList, "SeenToday", function() return {} end) end
				shotStub(w, "Usual", function() return nil end)
				if simple then
					shotStub(w, "Advanced", function() return false end)
					w.UI.state.homeList = true
				end
				refreshUI(w)
				local e = w.UI.state.screens and w.UI.state.screens.home and w.UI.state.screens.home.empty
				if e then e.moreOpen = true end
				refreshUI(w)
				return true
			end,
			wait = (timing("home_empty")), maxWait = select(2, timing("home_empty")),
			ready = hookIf("home_empty", "ready"), post = hookIf("home_empty", "post"), afterShot = hookIf("home_empty", "afterShot") })
	end
	moreScreen("home_empty_more", "Rider home, nobody online: More menu open (2.6.3 10c)", false)
	moreScreen("simple_home_empty_more", "Simple rider home, nobody online: More menu open (2.6.3 10c)", true)
end

---------------------------------------------------------------------------
-- 2.6.4 step 07h: Settings > Driving with outdated Wuber Helper note
---------------------------------------------------------------------------

screen({ id = "settings_helper_outdated", side = "settings", only = "unfolded", unfold = true,
	title = "Settings > Driving with outdated Wuber Helper note",
	need = gate("the tour's settings_driving", function() return haveTour("settings_driving") end),
	run = function(w)
		shotStub(w, "HelperOutdated", function() return true end)
		local r = runOf("settings_driving")(w)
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
	hide = function()
		local b = tourScreen("settings_driving")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

---------------------------------------------------------------------------
-- tests/layout/first_shift_screens.lua: Your first shift (five ticks)
---------------------------------------------------------------------------

screen({ id = "console_first_shift", side = "driver",
	title = "Driver console: Your first shift (five ticks)",
	need = gate("first shift ticks (Drive.FirstShiftTicks, the tour's console_closed)", function(W)
		return type(W.Drive) == "table" and type(W.Driver) == "table"
			and type(W.Drive.FirstShiftTicks) == "function" and haveTour("console_closed")
	end),
	run = function(w)
		local r = runOf("console_closed")(w)
		if r ~= true then return r end
		local dr = w.Drive
		if shotStub(dr, "Readiness", function() return {} end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "FirstShiftTicks", function()
			return {
				{ id = "crew",       label = w.L["Crew"],            done = true },
				{ id = "pricePlace", label = w.L["Price and place"], done = true },
				{ id = "open",       label = w.L["Open"],            done = true },
				{ id = "firstRider", label = w.L["First rider"],     done = false },
				{ id = "firstFare",  label = w.L["First fare"],      done = false },
			}
		end)
		refreshUI(w)
		return true
	end,
	hide = function()
		local b = tourScreen("console_closed")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

screen({ id = "sheet_trophy_driving", side = "rider",
	title = "Trophy shelf: Driving medals row",
	need = gate("Trophy shelf (UI.OpenShelf, the tour's trips)", function(W)
		return type(W.UI) == "table" and type(W.UI.OpenShelf) == "function" and haveTour("trips")
	end),
	run = function(w)
		local r = runOf("trips")(w)
		if r ~= true then return r end
		w.UI.OpenShelf()
		return true
	end,
	hide = function()
		local b = tourScreen("trips")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

---------------------------------------------------------------------------
-- tests/layout/riders_helped_screens.lua: 2.6.4 step 06b (Riders helped)
---------------------------------------------------------------------------

screen({ id = "shift_one_rider", side = "driver",
	title = "Shift complete card: 1 rider helped (+1 tonight)",
	need = gate("riders helped (Drive.RidersHelped, the tour's shift)", function(W)
		return type(W.Drive) == "table" and type(W.Drive.RidersHelped) == "function"
			and haveTour("shift")
	end),
	run = function(w)
		local dr, d = w.Drive, w.Driver
		if shotStub(dr, "RidersHelped", function() return 1, 1 end) == false then return "no shot stub (L.PhotoKit)" end
		local r = runOf("shift")(w)
		if r ~= true then return r end
		if type(d.lastShift) == "table" then
			shotStub(d.lastShift, "rides", 1)
			shotStub(d.lastShift, "cut", nil)
			if type(d.ShowSheet) == "function" then d.ShowSheet("shift") end
			if type(d.RefreshNow) == "function" then d.RefreshNow() end
		end
		return true
	end,
	hide = function()
		local b = tourScreen("shift")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

do
	screen({ id = "pioneer_console", side = "driver",
		title = "Drive console: Pioneer Driver No. 7",
		need = gate("Pioneer number (W.PioneerNo)", function(W)
			return type(W.PioneerNo) == "function" and type(W.Driver) == "table" and haveTour("console_closed")
		end),
		run = function(w)
			local r = runOf("console_closed")(w)
			if r ~= true then return r end
			local rs = type(w.Ruleset) == "function" and w.Ruleset() or "EU-PvE"
			local me = w.myKey or "anita lift"
			if shotStub(w, "PIONEERS", { drivers = { [rs] = { "Alpha One", "Beta Two", me } }, riders = {} }) == false then
				return "no shot stub (L.PhotoKit)"
			end
			shotStub(w, "PIONEER_NO", { [rs] = { [me] = 7 } })
			shotStub(w, "IsCreator", function() return false end)
			if w.Driver and w.Driver.RefreshNow then w.Driver.RefreshNow() end
			return true
		end })

	screen({ id = "pioneer_credits", side = "rider",
		title = "Settings: 100 Pioneer Drivers in a scrolling credits box",
		need = gate("Pioneer credits (W.PIONEERS)", function(W)
			return type(W.PIONEERS) == "table" and type(W.UI) == "table"
		end),
		run = function(w)
			local rs = type(w.Ruleset) == "function" and w.Ruleset() or "EU-PvE"
			local drivers = {}
			for i = 1, 100 do drivers[i] = string.format("Driver%03d", i) end
			if shotStub(w, "PIONEERS", { drivers = { [rs] = drivers }, riders = { [rs] = { "Rider001", "Rider002" } } }) == false then
				return "no shot stub (L.PhotoKit)"
			end
			w.UI.OpenSettings("window")
			local function scrollCredits(st)
				if not (st and st.content and st.clip and st.scrollMax) then return end
				local target = st.scrollMax
				st.scroll = math.max(st.scrollMin or 0, math.min(st.scrollMax, target))
				st.scrollTarget = st.scroll
				st.content:ClearAllPoints()
				st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
				local clipTop = st.clip:GetTop()
				if clipTop then
					local nudge = 0
					local function scan(f)
						for _, r in ipairs({ f:GetRegions() }) do
							if r:IsVisible() and r:GetObjectType() == "FontString" then
								local rt, rb = r:GetTop(), r:GetBottom()
								if rt and rb and rt > clipTop and rb < clipTop then
									nudge = math.max(nudge, rt - clipTop)
								end
							end
						end
						for _, c in ipairs({ f:GetChildren() }) do
							if c:IsVisible() then scan(c) end
						end
					end
					scan(st.content)
					if nudge > 0 then
						st.scroll = math.max(st.scrollMin or 0, st.scroll - nudge)
						st.scrollTarget = st.scroll
						st.content:ClearAllPoints()
						st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
					end
				end
			end
			scrollCredits(w.UI.settings)
			return true
		end })

	screen({ id = "pioneer_credits_one", side = "rider",
		title = "Settings: 1 Pioneer Driver in credits box",
		need = gate("Pioneer credits (W.PIONEERS)", function(W)
			return type(W.PIONEERS) == "table" and type(W.UI) == "table"
		end),
		run = function(w)
			local rs = type(w.Ruleset) == "function" and w.Ruleset() or "EU-PvE"
			if shotStub(w, "PIONEERS", { drivers = { [rs] = { "Driver001" } }, riders = {} }) == false then
				return "no shot stub (L.PhotoKit)"
			end
			w.UI.OpenSettings("window")
			local st = w.UI.settings
			if st and st.content and st.clip and st.scrollMax then
				local target = st.scrollMax
				st.scroll = math.max(st.scrollMin or 0, math.min(st.scrollMax, target))
				st.scrollTarget = st.scroll
				st.content:ClearAllPoints()
				st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
				local clipTop = st.clip:GetTop()
				if clipTop then
					local nudge = 0
					local function scan(f)
						for _, r in ipairs({ f:GetRegions() }) do
							if r:IsVisible() and r:GetObjectType() == "FontString" then
								local rt, rb = r:GetTop(), r:GetBottom()
								if rt and rb and rt > clipTop and rb < clipTop then
									nudge = math.max(nudge, rt - clipTop)
								end
							end
						end
						for _, c in ipairs({ f:GetChildren() }) do
							if c:IsVisible() then scan(c) end
						end
					end
					scan(st.content)
					if nudge > 0 then
						st.scroll = math.max(st.scrollMin or 0, st.scroll - nudge)
						st.scrollTarget = st.scroll
						st.content:ClearAllPoints()
						st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
					end
				end
			end
			return true
		end })
end

---------------------------------------------------------------------------
-- tests/layout/thank_yous_screens.lua: Earnings with recent rider thank-yous
---------------------------------------------------------------------------

screen({ id = "earnings_thanks", side = "driver",
	title = "Earnings: recent rider thank-yous",
	need = gate("recent thank-yous on Earnings (Drive.RecentThanks, the tour's earnings)", function(W)
		return type(W.Drive) == "table" and type(W.Drive.RecentThanks) == "function" and haveTour("earnings")
	end),
	run = function(w)
		local dr, d = w.Drive, w.Driver
		if shotStub(w, "Advanced", function() return false end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "RecentThanks", function()
			return {
				{ name = "Dan", text = "thanks, you saved my raid." },
				{ name = "Bea", text = "fast summon!" },
			}
		end)
		local r = runOf("earnings")(w)
		if r ~= true then return r end
		local e = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.earnings
		if e and e.update then e.update() end
		return true
	end,
	hide = function()
		local b = tourScreen("earnings")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })
-- tests/layout/clicker_toast_screens.lua: 2.6.4 step 05d (clicker_toast)
---------------------------------------------------------------------------

do
	local up = {}
	local function drop()
		local list = up
		up = {}
		for _, t in ipairs(list) do
			local click = t.GetScript and t:GetScript("OnClick")
			if click and t:IsShown() then pcall(click, t, "LeftButton", false) end
		end
	end
	screen({ id = "clicker_toast", side = "rider", unfold = true,
		title = "Rider home: Mia needs a clicker toast with Click to help button",
		need = gate("the toast (UI.Toast, the tour's home)", function(W)
			return type(W.UI) == "table" and type(W.UI.Toast) == "function" and haveTour("home")
		end),
		run = function(w)
			undo(drop)
			return runOf("home")(w)
		end,
		post = function(w)
			local sunk = w.UI.Toast
			local real = realOf(w.UI, "Toast") or sunk
			w.UI.Toast = real
			local okT, t = pcall(real, w.Lf("%s needs a clicker.", "Mia"), "ask", function() end, nil,
				{ label = w.L["Click to help"], fn = function() end })
			w.UI.Toast = sunk
			if not okT or type(t) ~= "table" then return "the clicker toast did not show" end
			up[#up + 1] = t
			return true
		end,
		afterShot = drop })
end

screen({ id = "helper_shift", side = "driver",
	title = "Helper's end-of-shift card",
	need = gate("helper's end-of-shift card (Driver.ShowSheet, the tour's console_closed)", function(W)
		return type(W.Driver) == "table" and type(W.Driver.ShowSheet) == "function"
			and haveTour("console_closed")
	end),
	run = function(w)
		local r = runOf("console_closed")(w)
		if r ~= true then return r end
		local d = w.Driver
		d.lastHelperShift = { clicks = 4, share = 12000, at = 100 }
		if not d.ShowSheet("helpershift") then return "helpershift sheet did not open" end
		return true
	end,
	hide = function()
		local b = tourScreen("console_closed")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

---------------------------------------------------------------------------
-- tests/layout/pioneer_race_screens.lua: Pioneer Driver race line on the Drive tab
---------------------------------------------------------------------------

local function makePioneerRaceRun(left)
	return function(w)
		local r = runOf("console_open")(w)
		if r ~= true then return r end
		local dr = w.Drive
		if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "IsPaused", function() return false end)
		shotStub(w, "Advanced", function() return false end)
		shotStub(w, "PIONEER_PLACES", 100)
		shotStub(w, "PIONEER_LEFT", left)
		shotStub(w, "IsPioneer", function() return false end)
		shotStub(dr, "Stats", function() return { rides = 1, copper = 5000, tips = 0 }, { rides = 0, copper = 0, tips = 0 } end)
		shotStub(dr, "RankInfo", function() return { n = 317 } end)
		local ch = type(w.Char) == "function" and w.Char()
		if type(ch) == "table" then shotStub(ch, "pioneerRaceHidden", false) end
		refreshUI(w)
		return true
	end
end

local function pioneerRaceNeed(W)
	return type(W.Drive) == "table" and type(W.Driver) == "table"
		and type(W.PIONEER_PLACES) == "number" and type(W.PIONEER_LEFT) == "number"
		and haveTour("console_open")
end

screen({ id = "console_pioneer_race", side = "driver",
	title = "Driver console: Pioneer Driver race line (82 of 100 places left)",
	need = gate("Pioneer Driver race line (W.PIONEER_LEFT, the tour's console_open)", pioneerRaceNeed),
	run = makePioneerRaceRun(82),
	hide = function()
		local b = tourScreen("console_open")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

screen({ id = "console_pioneer_race_one", side = "driver",
	title = "Driver console: Pioneer Driver race line (1 of 100 place left)",
	need = gate("Pioneer Driver race line singular (W.PIONEER_LEFT, the tour's console_open)", pioneerRaceNeed),
	run = makePioneerRaceRun(1),
	hide = function()
		local b = tourScreen("console_open")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

-- tests/layout/own_service_nudge_screens.lua: 25-click Warlock nudge on the Drive welcome card
screen({ id = "welcome_own_service_nudge", side = "driver",
	title = "Drive welcome card: 25-click Warlock nudge (You know the job. Start your own service?)",
	need = gate("25-click Warlock nudge (W.ClickTotal, the tour's console_closed)", function(W)
		return type(W.Drive) == "table" and type(W.Driver) == "table"
			and type(W.ClickTotal) == "function" and haveTour("console_closed")
	end),
	run = function(W)
		local b = tourScreen("console_closed")
		if not (b and type(b.run) == "function") then return "no tour console_closed" end
		local r = b.run(W)
		if r ~= true then return r end
		local dr, d = W.Drive, W.Driver
		P.shotStub(W, "IsWarlock", function() return true end)
		P.shotStub(W, "Advanced", function() return false end)
		P.shotStub(W, "ClickTotal", function() return 25 end)
		P.shotStub(dr, "IsOpen", function() return false end)
		P.shotStub(dr, "Crew", function() return {} end)
		if type(d.CrewCount) == "function" then P.shotStub(d, "CrewCount", function() return 0 end) end
		if type(dr.Mode) == "function" then P.shotStub(dr, "Mode", function() return "sell" end) end
		P.shotStub(dr, "Stats", function() return { rides = 0, copper = 0, tips = 0 }, { rides = 0, copper = 0, tips = 0 } end)
		local ch = type(W.Char) == "function" and W.Char()
		if type(ch) == "table" then
			P.shotStub(ch, "wizard", false)
			P.shotStub(ch, "welcomed", false)
			P.shotStub(ch, "drive", false)
			P.shotStub(ch, "rank", nil)
			P.shotStub(ch, "ownServiceNudged", false)
		end
		P.driveRefresh(W)
		return true
	end,
	hide = function()
		local b = tourScreen("console_closed")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

-- tests/layout/welcome_notlock_screens.lua: Drive welcome for a character who is not a Warlock
screen({ id = "welcome_notlock", side = "driver",
	title = "Drive welcome, not a Warlock: Run a summoning service, its line and points",
	need = gate("Drive welcome for a non-Warlock (W.Driver, the tour's console_closed)", function(W)
		return type(W.Drive) == "table" and type(W.Driver) == "table" and haveTour("console_closed")
	end),
	run = function(W)
		local b = tourScreen("console_closed")
		if not (b and type(b.run) == "function") then return "no tour console_closed" end
		local r = b.run(W)
		if r ~= true then return r end
		-- a page left pushed by the shot before slides back now: end the slide, so the refresh below shows the welcome
		if W.Theme and W.Theme.Animate and type(W.Theme.Animate.StopPage) == "function" then pcall(W.Theme.Animate.StopPage) end
		local dr, d = W.Drive, W.Driver
		P.shotStub(W, "IsWarlock", function() return false end)
		if type(dr.IsWarlock) == "function" then P.shotStub(dr, "IsWarlock", function() return false end) end
		P.shotStub(W, "Advanced", function() return false end)
		P.shotStub(dr, "IsOpen", function() return false end)
		P.shotStub(dr, "Crew", function() return {} end)
		if type(d.CrewCount) == "function" then P.shotStub(d, "CrewCount", function() return 0 end) end
		local ch = type(W.Char) == "function" and W.Char()
		if type(ch) == "table" then
			P.shotStub(ch, "wizard", false)
			P.shotStub(ch, "welcomed", false)
			P.shotStub(ch, "drive", false)
			P.shotStub(ch, "rank", nil)
		end
		P.driveRefresh(W)
		return true
	end,
	hide = function()
		local b = tourScreen("console_closed")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

---------------------------------------------------------------------------
-- tests/layout/pioneer_claim_screens.lua: Pioneer Driver claim card at 420
---------------------------------------------------------------------------

do
	local activeClaimCard
	local function pioneerClaimNeed(W)
		return type(W.UI) == "table" and type(W.UI.PioneerClaimCard) == "function"
			and type(W.Drive) == "table" and type(W.PIONEER_LEFT) == "number"
			and haveTour("console_closed")
	end
	local function makePioneerClaimRun(mode)
		return function(w)
			if activeClaimCard and type(activeClaimCard.Close) == "function" then pcall(activeClaimCard.Close, activeClaimCard, true) end
			activeClaimCard = nil
			local r = runOf("console_closed")(w)
			if r ~= true then return r end
			if shotStub(w, "PIONEER_LEFT", 50) == false then return "no shot stub (L.PhotoKit)" end
			if type(w.SetAdvanced) == "function" then
				local wasAdv = type(w.Advanced) == "function" and w.Advanced()
				undo(function() pcall(w.SetAdvanced, wasAdv) end)
				pcall(w.SetAdvanced, false)
			end
			shotStub(w.Drive, "RankInfo", function() return { n = 420 } end)
			if mode == "unknown" then
				shotStub(w, "Ruleset", function() return nil end)
			elseif mode == "details" then
				shotStub(w, "Ruleset", function() return "EU-PvE" end)
			end
			local ch = type(w.Char) == "function" and w.Char()
			if type(ch) == "table" then
				local wasSeen = ch.pioneerClaimSeen
				undo(function() ch.pioneerClaimSeen = wasSeen end)
				ch.pioneerClaimSeen = nil
			end
			if type(w.UI.MayOpen) == "function" then
				shotStub(w.UI, "MayOpen", function() return true end)
			end
			local f = w.UI.PioneerClaimCard()
			if not (f and f.IsShown and f:IsShown()) then return "the Pioneer claim card did not show" end
			activeClaimCard = f
			undo(function()
				if activeClaimCard and type(activeClaimCard.Close) == "function" then pcall(activeClaimCard.Close, activeClaimCard, true) end
				activeClaimCard = nil
			end)
			if mode ~= "prompt" then
				if type(f.showDetails) ~= "function" then return "the Pioneer claim card has no showDetails" end
				f:showDetails()
			end
			return true
		end
	end
	local function hidePioneerClaim()
		if activeClaimCard and type(activeClaimCard.Close) == "function" then pcall(activeClaimCard.Close, activeClaimCard, true) end
		activeClaimCard = nil
		local b = tourScreen("console_closed")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end
	screen({ id = "pioneer_claim_card", side = "driver", simple = true, unfold = false,
		title = "Pioneer Driver claim card at 420 confirmed summons",
		need = gate("Pioneer claim card (UI.PioneerClaimCard, the tour's console_closed)", pioneerClaimNeed),
		run = makePioneerClaimRun("prompt"),
		hide = hidePioneerClaim })
	screen({ id = "pioneer_claim_details", side = "driver", simple = true, unfold = false,
		title = "Pioneer Driver claim card details (known realm type)",
		need = gate("Pioneer claim card details (UI.PioneerClaimCard, the tour's console_closed)", pioneerClaimNeed),
		run = makePioneerClaimRun("details"),
		hide = hidePioneerClaim })
	screen({ id = "pioneer_claim_unknown", side = "driver", simple = true, unfold = false,
		title = "Pioneer Driver claim card details (unknown realm type)",
		need = gate("Pioneer claim card unknown realm type (UI.PioneerClaimCard, the tour's console_closed)", pioneerClaimNeed),
		run = makePioneerClaimRun("unknown"),
		hide = hidePioneerClaim })
end

---------------------------------------------------------------------------
-- tests/layout/wishes_closed_toast_screens.lua: 2.6.5 step 05a (wishes_closed_toast)
---------------------------------------------------------------------------

do
	local up = {}
	local function drop()
		local list = up
		up = {}
		for _, t in ipairs(list) do
			local click = t.GetScript and t:GetScript("OnClick")
			if click and t:IsShown() then pcall(click, t, "LeftButton", false) end
		end
	end
	screen({ id = "wishes_closed_toast", side = "driver", unfold = true,
		title = "Closed driver console: 2 riders want Gadgetzan toast with Open my shift button",
		need = gate("the toast (UI.Toast, the tour's console_closed)", function(W)
			return type(W.UI) == "table" and type(W.UI.Toast) == "function" and haveTour("console_closed")
		end),
		run = function(w)
			undo(drop)
			return runOf("console_closed")(w)
		end,
		post = function(w)
			local sunk = w.UI.Toast
			local real = realOf(w.UI, "Toast") or sunk
			w.UI.Toast = real
			local text = w.Plural(2, "%d rider wants %s", "%d riders want %s", w.PlaceLabel("Gadgetzan"))
			local okT, t = pcall(real, text, "ask", function() end, true,
				{ label = w.L["Open my shift"], fn = function() end })
			w.UI.Toast = sunk
			if not okT or type(t) ~= "table" then return "the closed-crew wish toast did not show" end
			t.tip = w.L["Click to open your driver console."]
			up[#up + 1] = t
			return true
		end,
		afterShot = drop })
end

---------------------------------------------------------------------------
-- tests/layout/tonights_goal_screens.lua: 2.6.5 step 02 (Tonight's goal)
---------------------------------------------------------------------------

screen({ id = "earnings_goal", side = "driver",
	title = "Earnings: Tonight's goal set to 5g",
	need = gate("Tonight's goal on Earnings (Driver.GoalCopper, the tour's earnings)", function(W)
		return type(W.Drive) == "table" and type(W.Driver) == "table"
			and type(W.Driver.GoalCopper) == "function"
			and haveTour("earnings")
	end),
	run = function(w)
		local d = w.Driver
		if shotStub(w, "Advanced", function() return false end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(d, "GoalCopper", function() return 50000 end)
		local r = runOf("earnings")(w)
		if r ~= true then return r end
		local e = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.earnings
		if e and e.update then e.update() end
		return true
	end,
	hide = function()
		local b = tourScreen("earnings")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

screen({ id = "console_goal_progress", side = "driver",
	title = "Driver console: Tonight's goal bar in progress beside day streak line",
	need = gate("Tonight's goal bar in progress (Driver.GoalCopper, the tour's console_open)", function(W)
		return type(W.Drive) == "table" and type(W.Driver) == "table"
			and type(W.Driver.GoalCopper) == "function"
			and haveTour("console_open")
	end),
	run = function(w)
		local r = runOf("console_open")(w)
		if r ~= true then return r end
		local dr, d = w.Drive, w.Driver
		if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "IsPaused", function() return false end)
		shotStub(w, "Advanced", function() return false end)
		shotStub(d, "GoalCopper", function() return 50000 end)
		shotStub(dr, "ShiftSummary", function()
			return { start = 100, open = 1800, rides = 4, copper = 22000, crewRides = 2, crewCopper = 10000, tips = 0, bestCopper = 22000 }
		end)
		shotStub(d, "StreakLine", function() return w.Lf("Day %d of your streak.", 4), "gold" end)
		shotStub(d, "PraiseLine", function() return nil end)
		refreshUI(w)
		return true
	end,
	hide = function()
		local b = tourScreen("console_open")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

screen({ id = "console_goal_reached", side = "driver",
	title = "Driver console: Tonight's goal bar reached beside day streak line",
	need = gate("Tonight's goal bar reached (Driver.GoalCopper, the tour's console_open)", function(W)
		return type(W.Drive) == "table" and type(W.Driver) == "table"
			and type(W.Driver.GoalCopper) == "function"
			and haveTour("console_open")
	end),
	run = function(w)
		local r = runOf("console_open")(w)
		if r ~= true then return r end
		local dr, d = w.Drive, w.Driver
		if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "IsPaused", function() return false end)
		shotStub(w, "Advanced", function() return false end)
		shotStub(d, "GoalCopper", function() return 50000 end)
		shotStub(dr, "ShiftSummary", function()
			return { start = 100, open = 2400, rides = 6, copper = 34000, crewRides = 4, crewCopper = 20000, tips = 0, bestCopper = 34000 }
		end)
		shotStub(d, "StreakLine", function() return w.Lf("Day %d of your streak.", 4), "gold" end)
		shotStub(d, "PraiseLine", function() return nil end)
		refreshUI(w)
		return true
	end,
	hide = function()
		local b = tourScreen("console_open")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

screen({ id = "shift_goal_progress", side = "driver",
	title = "Shift complete card: Tonight's goal progress line",
	need = gate("Shift complete goal progress (Driver.GoalCopper, the tour's shift)", function(W)
		return type(W.Driver) == "table" and type(W.Driver.GoalCopper) == "function"
			and haveTour("shift")
	end),
	run = function(w)
		local d = w.Driver
		if shotStub(d, "GoalCopper", function() return 500000 end) == false then return "no shot stub (L.PhotoKit)" end
		local r = runOf("shift")(w)
		if r ~= true then return r end
		return true
	end,
	hide = function()
		local b = tourScreen("shift")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

screen({ id = "shift_goal_reached", side = "driver",
	title = "Shift complete card: Goal reached line",
	need = gate("Shift complete goal reached (Driver.GoalCopper, the tour's shift)", function(W)
		return type(W.Driver) == "table" and type(W.Driver.GoalCopper) == "function"
			and haveTour("shift")
	end),
	run = function(w)
		local d = w.Driver
		if shotStub(d, "GoalCopper", function() return 10000 end) == false then return "no shot stub (L.PhotoKit)" end
		local r = runOf("shift")(w)
		if r ~= true then return r end
		return true
	end,
	hide = function()
		local b = tourScreen("shift")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

---------------------------------------------------------------------------
-- tests/layout/improve_screens.lua: /wuber improve copy sheet (improve_sheet)
---------------------------------------------------------------------------

do
	local savedOops, hadOops
	local function closeImprove(w)
		local B = type(w) == "table" and type(w.UI) == "table" and w.UI.Bug
		if type(B) == "table" and type(B.CloseImprove) == "function" then pcall(B.CloseImprove, true) end
		local drive = type(w) == "table" and type(w.db) == "table" and w.db.drive or nil
		if hadOops ~= nil and type(drive) == "table" then
			if hadOops then drive.oops = savedOops else drive.oops = nil end
		end
		hadOops, savedOops = nil, nil
	end
	screen({ id = "improve_sheet", side = "settings", unfold = true,
		title = "Requests Wuber was unsure about copy sheet over Help",
		need = gate("UI.Bug.OpenImprove and the tour's help_bug", function(W)
			return type(W.UI) == "table" and type(W.UI.Bug) == "table" and type(W.UI.Bug.OpenImprove) == "function" and haveTour("help_bug")
		end),
		run = function(w)
			local r = runOf("help_bug")(w)
			if r ~= true then return r end
			local drive = type(w.db) == "table" and w.db.drive or nil
			if type(drive) == "table" then
				hadOops = drive.oops ~= nil
				savedOops = drive.oops
				drive.oops = {
					players = {},
					lines = {},
					log = {},
					unsure = {
						["any lock in kargath? need a lift"] = 1,
						["hey <name> got shards for booty bay?"] = 2,
						["lf summon tanaris will tip well"] = 3,
					},
				}
			end
			undo(closeImprove)
			w.UI.Bug.OpenImprove()
			return true
		end,
		hide = function()
			closeImprove(L.W())
			local b = tourScreen("help_bug")
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
end

---------------------------------------------------------------------------
-- tests/layout/improve_screens.lua: /wuber netreport copy sheet (netreport_sheet)
---------------------------------------------------------------------------

do
	local function closeNetReport(w)
		local B = type(w) == "table" and type(w.UI) == "table" and w.UI.Bug
		if type(B) == "table" and type(B.CloseNetReport) == "function" then pcall(B.CloseNetReport, true) end
	end
	screen({ id = "netreport_sheet", side = "settings", unfold = true,
		title = "Network report copy sheet over Help",
		need = gate("UI.Bug.OpenNetReport and the tour's help_bug", function(W)
			return type(W.UI) == "table" and type(W.UI.Bug) == "table" and type(W.UI.Bug.OpenNetReport) == "function" and haveTour("help_bug")
		end),
		run = function(w)
			local r = runOf("help_bug")(w)
			if r ~= true then return r end
			undo(closeNetReport)
			w.UI.Bug.OpenNetReport()
			return true
		end,
		hide = function()
			closeNetReport(L.W())
			local b = tourScreen("help_bug")
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
end

---------------------------------------------------------------------------
-- tests/layout/riders_looking_screens.lua: 2.6.5 step 05b (tip_riders_looking, riders_looking_toast, riders_looking_seehow)
---------------------------------------------------------------------------

do
	local LONG_PLACES = {
		{ place = "Feathermoon Stronghold", riders = 6 },
		{ place = "Light's Hope Chapel", riders = 5 },
		{ place = "Brackenwall Village", riders = 4 },
		{ place = "Splintertree Post", riders = 3 },
		{ place = "Blackrock Mountain", riders = 2 },
		{ place = "Gadgetzan", riders = 1 },
	}
	local function formatPlaces(w, limit)
		local parts = {}
		local n = math.min(#LONG_PLACES, limit)
		for i = 1, n do
			parts[i] = string.format("%s (%d)", w.PlaceLabel(LONG_PLACES[i].place), LONG_PLACES[i].riders)
		end
		local listText = table.concat(parts, ", ")
		if #LONG_PLACES > limit then
			listText = listText .. " " .. w.Lf("and %d more", #LONG_PLACES - limit)
		end
		return w.Lf("Drivers wanted: %s. Nobody is open there.", listText)
	end
	local up = {}
	local hoveredMm = nil
	local function drop(w)
		local list = up
		up = {}
		for _, t in ipairs(list) do
			local click = t.GetScript and t:GetScript("OnClick")
			if click and t:IsShown() then pcall(click, t, "LeftButton", false) end
		end
		if hoveredMm then
			local leave = hoveredMm.GetScript and hoveredMm:GetScript("OnLeave")
			if leave then pcall(leave, hoveredMm) end
			hoveredMm = nil
		end
		if type(w) == "table" and type(w.Theme) == "table" and type(w.Theme.TipHide) == "function" then
			pcall(w.Theme.TipHide)
		end
	end
	local function closeWinAndFloats(w)
		if w.UI and w.UI.Toggle and w.UI.IsShown and w.UI.IsShown() then w.UI.Toggle(false) end
		if w.UI and w.UI.state then
			if w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
			if w.UI.state.phone and w.UI.state.phone.Hide then w.UI.state.phone:Hide() end
		end
		for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini", "WuberDriveFrame", "WuberInFlight", "WuberNewsCard", "WuberCrewOffer", "WuberBell" }) do
			local f = rawget(_G, name)
			if type(f) == "table" and type(f.Hide) == "function" then f:Hide() end
		end
	end
	local function stubLooking(w, places, keepDrivers)
		shotStub(w, "IsWarlock", function() return true end)
		if type(w.Drive) == "table" then
			shotStub(w.Drive, "IsOpen", function() return false end)
			shotStub(w.Drive, "IsCaptain", function() return true end)
			shotStub(w.Drive, "Lock", function() return nil end)
			shotStub(w.Drive, "Mode", function() return "sell" end)
		end
		if not keepDrivers then shotStub(w.UI, "Drivers", function() return {} end) end
		if type(w.Bounty) == "table" then shotStub(w.Bounty, "Demand", function() return places end) end
		if type(w.BusyZones) == "table" then shotStub(w.BusyZones, "Summary", function() return nil end) end
		if w.db then shotStub(w.db, "ridersWaiting", true) end
		if w.UI.RefreshMinimap then w.UI.RefreshMinimap() end
		if w.UI.RefreshNow then w.UI.RefreshNow() end
	end
	local needLooking = gate("the toast and minimap hover (UI.Toast, Theme.TipShow, the tour's home_search)", function(W)
		return type(W.UI) == "table" and type(W.UI.Toast) == "function"
			and type(W.Theme) == "table" and type(W.Theme.TipShow) == "function"
			and haveTour("home_search")
	end)

	screen({ id = "tip_riders_looking", side = "driver", noWin = true,
		title = "Closed Warlock minimap hover: gold dot and 5 long place names with and 1 more",
		need = needLooking,
		run = function(w)
			undo(drop)
			closeWinAndFloats(w)
			stubLooking(w, LONG_PLACES, false)
			return true
		end,
		post = function(w)
			stubLooking(w, LONG_PLACES, false)
			local mm = (w.UI and w.UI.state and w.UI.state.minimap) or rawget(_G, "WuberMinimapButton")
			local enter = mm and mm.GetScript and mm:GetScript("OnEnter")
			if not enter then return "WuberMinimapButton has no OnEnter" end
			hoveredMm = mm
			enter(mm)
			if w.Theme and w.Theme.TipOwner and w.Theme.TipOwner() ~= mm then return "minimap hover tip did not show" end
			return true
		end,
		afterShot = drop })

	screen({ id = "riders_looking_toast", side = "driver", noWin = true,
		title = "Closed Warlock toast: 3 long place names with and 3 more, Open up and Not now",
		need = needLooking,
		run = function(w)
			undo(drop)
			closeWinAndFloats(w)
			stubLooking(w, LONG_PLACES, false)
			return true
		end,
		post = function(w)
			local sunk = w.UI.Toast
			local real = realOf(w.UI, "Toast") or sunk
			w.UI.Toast = real
			local okT, t = pcall(real, formatPlaces(w, 3), "offer", function() end, true, {
				{ label = w.L["Open up"], fn = function() end },
				{ label = w.L["Not now"], fn = function() end },
			})
			w.UI.Toast = sunk
			if not okT or type(t) ~= "table" then return "the riders-looking toast did not show" end
			t.tip = w.L["Click to open your driver console."]
			up[#up + 1] = t
			return true
		end,
		afterShot = drop })

	screen({ id = "riders_looking_seehow", side = "driver", noWin = true,
		title = "Closed Warlock toast (never drove): 2 riders looking with See how and Not now",
		need = needLooking,
		run = function(w)
			undo(drop)
			closeWinAndFloats(w)
			stubLooking(w, {}, false)
			return true
		end,
		post = function(w)
			local sunk = w.UI.Toast
			local real = realOf(w.UI, "Toast") or sunk
			w.UI.Toast = real
			local text = w.Plural(2, "%d riders are looking for a ride. Nobody is open.", "%d riders are looking for a ride. Nobody is open.")
			local okT, t = pcall(real, text, "offer", function() end, true, {
				{ label = w.L["See how"], fn = function() end },
				{ label = w.L["Not now"], fn = function() end },
			})
			w.UI.Toast = sunk
			if not okT or type(t) ~= "table" then return "the See how toast did not show" end
			t.tip = w.L["Click to open Wuber."]
			up[#up + 1] = t
			return true
		end,
		afterShot = drop })

	-- (2.8) "Where to drive now" on the Drive page of a Warlock who is not open: riders' asks (the whole line), and pinned
	-- bounties folded (the bounty line above it names the place, so only how recent)
	for _, sc in ipairs({
		{ "where_to_drive", "Driver console, closed: where to drive now, from riders' asks", true },
		{ "where_to_drive_wish", "Driver console, closed: where to drive now under the bounty line", false },
	}) do
		screen({ id = sc[1], side = "driver", unfold = sc[3], title = sc[2],
			need = gate("where to drive now (UI.Driver.Demand's drawWhere, the tour's console_closed)", function(W)
				local m = type(W.Mod) == "function" and W.Mod("UI.Driver.Demand")
				return type(m) == "table" and type(m.drawWhere) == "function" and haveTour("console_closed")
			end),
			run = function(w)
				local r = runOf("console_closed")(w)
				if r ~= true then return r end
				local asks = sc[3]
				stubLooking(w, asks and {} or { { place = "Gadgetzan", riders = 3, low = 5000, high = 10000, newest = 240 } }, false)
				if asks and type(w.BusyZones) == "table" then
					shotStub(w.BusyZones, "Summary", function()
						local s = { riders = 12, asking = 12, checking = 0, zones = { { zone = "Feralas", riders = 12 } }, byKey = {}, ageByKey = {} }
						for i = 1, 12 do s.byKey["rider " .. i], s.ageByKey["rider " .. i] = "Feathermoon Stronghold", 60 * i end
						return s
					end)
				end
				if type(w.Driver.RefreshNow) == "function" then w.Driver.RefreshNow() end
				local v = type(w.Driver.ui) == "table" and w.Driver.ui.console
				if not (v and v.where and v.where:IsShown()) then return "the console does not say where to drive" end
				return true
			end,
			hide = function()
				local b = tourScreen("console_closed")
				if b and type(b.hide) == "function" then pcall(b.hide) end
			end })
	end
end

---------------------------------------------------------------------------
-- tests/layout/coupon_screens.lua: 2.6.5 step 09h-a (#766 Ride coupons)
---------------------------------------------------------------------------

do
	local function haveCoupons(W)
		return type(W.Drive) == "table" and type(W.Drive.IssueCoupon) == "function"
			and haveTour("console_closed") and haveTour("note")
	end
	local function saveCoupons(w)
		local had = type(w.db) == "table" and w.db.coupons ~= nil
		local prev = had and w.db.coupons or nil
		undo(function(W)
			if type(W.db) == "table" then
				if had then W.db.coupons = prev else W.db.coupons = nil end
			end
		end)
	end

	screen({ id = "coupon_console", side = "driver", unfold = false,
		title = "Driver console: queue row with Coupon redeemed chip",
		need = gate("Ride coupons (Drive.IssueCoupon, console_closed)", haveCoupons),
		run = function(w)
			local r = runOf("console_closed")(w)
			if r ~= true then return r end
			saveCoupons(w)
			w.Drive.IssueCoupon("Dan")
			local c = { name = "Dan", key = "dan", state = "invited", source = "wuber", price = 0, paid = 0, coupon = "redeemed", at = 0 }
			if shotStub(w.Drive, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(w.Drive, "Selling", function() return true end)
			shotStub(w.Drive, "IsPaused", function() return false end)
			shotStub(w.Drive, "Plan", function() return { color = "go", title = "Open", sub = "" } end)
			shotStub(w.Drive, "customers", { dan = c })
			shotStub(w.Drive, "Sorted", function() return { c } end)
			refreshUI(w)
			return true
		end })

	screen({ id = "coupon_customers", side = "driver", unfold = true,
		title = "Customers: new-name Issue coupon card and active coupon pane",
		need = gate("Ride coupons (Drive.IssueCoupon, console_closed)", haveCoupons),
		run = function(w)
			local r = runOf("console_closed")(w)
			if r ~= true then return r end
			saveCoupons(w)
			w.Drive.IssueCoupon("Dan")
			local nowT = type(time) == "function" and time() or 1765520000
			if shotStub(w.Drive, "Customers", function()
				return {
					{ key = "dan", name = "Dan", rides = 2, last = nowT - 86400, place = "Undercity", coupon = "available" },
				}
			end) == false then return "no shot stub (L.PhotoKit)" end
			if w.UI and type(w.UI.ShowDrive) == "function" then w.UI.ShowDrive("customers") end
			local s = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.customers
			if s and s.search then
				s.picked = "Dan"
				s.search:SetText("Mira")
				if s.update then s.update() end
			end
			return true
		end })

	screen({ id = "sheet_coupon_note", side = "driver", unfold = false,
		title = "Customer Note sheet: Coupon available, Redeem coupon and Cancel",
		need = gate("Ride coupons (Drive.IssueCoupon, note)", haveCoupons),
		run = function(w)
			local r = runOf("note")(w)
			if r ~= true then return r end
			saveCoupons(w)
			w.Drive.IssueCoupon("Dan Rider")
			if w.Driver and type(w.Driver.ShowSheet) == "function" then w.Driver.ShowSheet("note", { name = "Dan Rider" }) end
			return true
		end })

	screen({ id = "sheet_coupon_redeemed", side = "driver", unfold = false,
		title = "Customer Note sheet: Coupon redeemed and Issue coupon",
		need = gate("Ride coupons (Drive.IssueCoupon, note)", haveCoupons),
		run = function(w)
			local r = runOf("note")(w)
			if r ~= true then return r end
			saveCoupons(w)
			w.Drive.IssueCoupon("Dan Rider")
			w.Drive.RedeemCoupon("Dan Rider", "manual")
			if w.Driver and type(w.Driver.ShowSheet) == "function" then w.Driver.ShowSheet("note", { name = "Dan Rider" }) end
			return true
		end })

	screen({ id = "sheet_coupon_menu", side = "driver",
		title = "Row Options menu: Redeem coupon when rider holds an available coupon",
		need = gate("Ride coupons (Drive.IssueCoupon, console_closed)", haveCoupons),
		run = function(w)
			local r = runOf("console_closed")(w)
			if r ~= true then return r end
			saveCoupons(w)
			w.Drive.IssueCoupon("Dan Rider")
			local c = { name = "Dan Rider", key = "dan rider", state = "invited", source = "wuber", price = 0, paid = 0, coupon = "available", at = 0 }
			if shotStub(w.Drive, "RaidMode", function() return false end) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(w.Drive, "customers", { ["dan rider"] = c })
			if w.Driver and type(w.Driver.OpenMenu) == "function" then w.Driver.OpenMenu(c) end
			return true
		end })
end

---------------------------------------------------------------------------
-- tests/layout/flightmap_screens.lua (2.7.0): the flight map's page, row and card. The character's saved flight
-- paths, the hints and the guide mark are put back by KIT.undo; nothing is sent.
---------------------------------------------------------------------------

do
	local function counted(w, both)
		local char, db = w.Char(), w.db
		local fly, explore, hints, coach = char.fly, db.explore, db.hints, db.coach
		undo(function()
			char.fly, db.explore, db.hints, db.coach = fly, explore, hints, coach
			w.UI.FlightMap.HideCard()
		end)
		local side = w.Faction() == "A" and "A" or "H"
		local known = side == "H" and { [22] = true, [23] = true, [25] = true } or { [2] = true, [6] = true }
		char.fly = { side = side, known = known, seen = { [1] = 1, [0] = both and 1 or nil } }
		db.explore = { opened = true }
	end
	local function haveMap(W)
		return type(W.UI) == "table" and type(W.UI.FlightMap) == "table" and haveTour("home")
	end
	local function add(id, title, prepare, folded)
		screen({ id = id, side = "rider", unfold = not folded, title = title, declares = folded and KIT.NO_UNFOLD or nil,
			need = gate("the flight map (UI.Rider.FlightMap, the tour's home)", haveMap),
			run = function(w)
				local r = runOf("home")(w)
				if r ~= true then return r end
				return prepare(w)
			end })
	end
	local function page(both, drivers)
		return function(w)
			counted(w, both)
			if not drivers then
				for _, key in ipairs({ "OpenFor", "Sorted" }) do
					if shotStub(w.DriverList, key, function() return {} end) == false then return "no shot stub (L.PhotoKit)" end
				end
			end
			w.UI.Show("flightmap")
			refreshUI(w)
			return true
		end
	end
	add("flightmap_page", "Flight map page: both continents counted", page(true, true), true)
	add("flightmap_one", "Flight map page: one continent counted, nobody driving", page(false, false), true)
	add("flightmap_row", "Rider home: the flight map row", function(w)
		counted(w, false)
		w.UI.state.homeList = true
		refreshUI(w)
		return true
	end)
	add("flightmap_card", "The card beside the flight map", function(w)
		counted(w, false)
		w.db.coach, w.db.hints = true, nil
		w.UI.Toggle(false)
		local map = w.UI.FlightMap.StandIn()
		undo(function() map:Hide() end)
		if not w.UI.FlightMap.TryCard(map) then return "the card did not show" end
		return true
	end)
end

---------------------------------------------------------------------------
-- tests/layout/timegold_screens.lua (2.7.0 "time is gold"): the place page and the booking screen with a flight
--- path the character lacks. W.OwnWay is a shot stub, put back at the next reset; nothing is sent.
---------------------------------------------------------------------------

do
	local walk = { state = "walk", from = "Thunder Bluff", flight = 420, ride = 660, total = 1020, about = true,
		next = 540, nextFrom = "Orgrimmar" }
	-- the row under it: "confirm_place" is a row of this file, "confirm" is the tour's
	local function row(id)
		for _, s in ipairs(L.AUTO_SCREENS) do if s.id == id then return s end end
	end
	local function add(id, base, title, own, show)
		screen({ id = id, side = "rider", title = title, unfold = show ~= nil,
			need = gate("time is gold (W.OwnWay) and the place page", function(W) return type(W.OwnWay) == "function" and (row(base) ~= nil or haveTour(base)) end),
			run = function(w)
				if shotStub(w, "OwnWay", function() return own end) == false then return "no shot stub (L.PhotoKit)" end
				local under = row(base)
				local r = (under and under.run or runOf(base))(w)
				if r ~= true then return r end
				if show then
					w.UI.Show("confirm", show)
					refreshUI(w)
				end
				local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.confirm
				if not (s and s.gold and s.gold:IsShown()) then return "the time is gold card is not shown" end
				return true
			end })
	end
	add("gold_place", "confirm_place", "Place page: fly to the nearest path you have, then ride", walk)
	add("gold_unread", "confirm_place", "Place page before the flight map was read", { state = "unchecked" })
	add("gold_costs", "confirm", "Booking: a small saving, so the fare is more than the time it saves",
		{ state = "walk", from = "Thunder Bluff", flight = 60, ride = 120, total = 180, about = false }, "mia runner")
	add("gold_dial", "confirm", "Booking: the dial and verdict for a flight path the character lacks", walk, "mia runner")
end

---------------------------------------------------------------------------
-- tests/layout/falselead_screens.lua: the row menu of a lead heard in chat with "Oops, false lead"
-- (sheet_falselead_menu). The lead and the raid switch are shot stubs; nothing is marked and nothing is sent.
---------------------------------------------------------------------------

screen({ id = "sheet_falselead_menu", side = "driver",
	title = "Row Options menu of a lead heard in chat: Oops, false lead",
	need = gate("Oops, false lead (Drive.CanFalseLead, console_closed)", function(W)
		return type(W.Drive) == "table" and type(W.Drive.CanFalseLead) == "function" and haveTour("console_closed")
	end),
	run = function(w)
		local r = runOf("console_closed")(w)
		if r ~= true then return r end
		local c = { name = "Dan Rider", key = "dan rider", state = "lead", source = "public", msg = "anyone summon uc", price = 0, paid = 0, at = 0 }
		if shotStub(w.Drive, "RaidMode", function() return false end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(w.Drive, "customers", { ["dan rider"] = c })
		if w.Driver and type(w.Driver.OpenMenu) == "function" then w.Driver.OpenMenu(c) end
		return true
	end })

---------------------------------------------------------------------------
-- tests/layout/guild_house_screens.lua (2.8.2 "Guild rides on the house"): confirm_guild, tracker_guild, console_guild,
-- trips_guild, settings_guild_seen, pay_guild, pay_guild_baller. The guild check, the demo ride's and rider's fields and the newest trip are
-- shot stubs, put back at the next reset; nothing is sent. Each row checks its own words, as the layout scene does.
---------------------------------------------------------------------------

do
	local function haveGuild(W) return type(W.GuildRideWith) == "function" end
	local function screenOf(w, id)
		local s = type(w.UI.state) == "table" and type(w.UI.state.screens) == "table" and w.UI.state.screens[id]
		if type(s) == "table" and type(s.update) == "function" then s.update() end
		return s
	end
	-- the demo ride as a guild ride on the house (BALLER MODE on or off), every field a shot stub
	local function guildRide(w, baller)
		local ride = w.ride
		if type(ride) ~= "table" then return "no demo ride" end
		if shotStub(ride, "price", 0) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(ride, "gifted", true)
		shotStub(ride, "guildRide", true)
		if baller ~= nil then
			shotStub(ride, "baller", baller or nil)
			shotStub(ride, "payee", nil)
			shotStub(ride, "payto", nil)
		end
		w.Fire("RIDE")
		refreshUI(w)
		return true
	end

	screen({ id = "confirm_guild", side = "rider", unfold = true,
		title = "Confirm: a driver whose guild rides are on the house, and we are in that guild (2.8.2)",
		need = gate("guild rides on the house (W.GuildRideWith, the tour's confirm)", function(W) return haveGuild(W) and haveTour("confirm") end),
		run = function(w)
			if shotStub(w, "GuildRideWith", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
			local r = runOf("confirm")(w)
			if r ~= true then return r end
			refreshUI(w)
			local s = screenOf(w, "confirm")
			local price = type(s) == "table" and s.card and s.card.price
			if not price then return "no confirm card" end
			if (price:GetText() or "") ~= "" then return "the card's price reads: " .. tostring(price:GetText()) end
			if not (s.note and s.note:GetText() == w.L["On the house (guild): nothing to pay, no trade."]) then
				return "the pay line reads: " .. tostring(s.note and s.note:GetText())
			end
			return true
		end })

	screen({ id = "tracker_guild", side = "rider",
		title = "Driver found, on a guild ride on the house (2.8.2)",
		need = gate("guild rides on the house (W.GuildRideWith, the tour's tracker)", function(W) return haveGuild(W) and haveTour("tracker") end),
		run = function(w)
			local r = runOf("tracker")(w)
			if r ~= true then return r end
			r = guildRide(w)
			if r ~= true then return r end
			local s = screenOf(w, "found")
			local price = type(s) == "table" and s.card and s.card.price
			if price and (price:GetText() or "") ~= "" then return "the driver row's fare reads: " .. tostring(price:GetText()) end
			return true
		end })

	screen({ id = "console_guild", side = "driver", unfold = true,
		title = "Driver console: a guild rider landed on a ride on the house (2.8.2)",
		need = gate("guild rides on the house (Drive.GuildHouseLabel, the tour's console_open)", function(W)
			return type(W.Drive) == "table" and type(W.Drive.GuildHouseLabel) == "function" and haveTour("console_open")
		end),
		run = function(w)
			local r = runOf("console_open")(w)
			if r ~= true then return r end
			local cs = type(w.Drive) == "table" and w.Drive.customers
			local c = type(cs) == "table" and cs["eve night"]
			if type(c) ~= "table" then return "no landed demo rider" end
			if shotStub(c, "gifted", true) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(c, "guildHouse", true)
			local D = w.Driver
			if type(D) == "table" and type(D.RefreshNow) == "function" then D.RefreshNow() elseif type(D) == "table" and type(D.Refresh) == "function" then D.Refresh(true) end
			return true
		end })

	screen({ id = "trips_guild", side = "rider", unfold = true,
		title = "Trips: the newest trip a guild ride on the house (2.8.2)",
		need = gate("guild rides on the house (the tour's trips)", function(W) return haveGuild(W) and haveTour("trips") end),
		run = function(w)
			local r = runOf("trips")(w)
			if r ~= true then return r end
			local rides = type(w.db) == "table" and w.db.rides
			local t = type(rides) == "table" and rides[#rides]
			if type(t) ~= "table" then return "no demo trips" end
			if shotStub(t, "guild", true) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(t, "unpaid", nil)
			if type(w.UI.UpdateTrips) == "function" then w.UI.UpdateTrips() end
			local tr = w.UI.trips
			local row = type(tr) == "table" and type(tr.rows) == "table" and tr.rows[1]
			if not (row and row.price and row.price:GetText() == w.L["On the house"]) then
				return "the newest trip's price reads: " .. tostring(row and row.price and row.price:GetText())
			end
			return true
		end })

	-- Settings, Driving: "What riders see about you" with guild rides on the house on; its guild line is drawn as the
	-- block's last sentence (the row joins its sentences), so the check looks for it as part of a longer text
	local function drawnPart(text)
		local root = rawget(_G, "UIParent")
		if type(root) ~= "table" or type(root.GetChildren) ~= "function" then return nil end
		local seen = {}
		local function walk(f, depth)
			if depth > 30 or seen[f] then return false end
			seen[f] = true
			if type(f.GetRegions) == "function" then
				for _, r in ipairs({ f:GetRegions() }) do
					local t = type(r.GetText) == "function" and r:GetText()
					if type(t) == "string" and t:find(text, 1, true) and (type(r.IsVisible) ~= "function" or r:IsVisible()) then return true end
				end
			end
			if type(f.GetChildren) == "function" then
				for _, ch in ipairs({ f:GetChildren() }) do if walk(ch, depth + 1) then return true end end
			end
			return false
		end
		return walk(root, 0)
	end
	screen({ id = "settings_guild_seen", side = "settings", unfold = true,
		title = "Settings: Driving, what riders see about you with guild rides on the house on (2.8.2)",
		need = gate("guild rides on the house (Drive.opts, the tour's settings)", function(W)
			return type(W.Drive) == "table" and type(W.Drive.opts) == "function" and haveTour("settings")
		end),
		run = function(w)
			local r = runOf("settings")(w)
			if r ~= true then return r end
			local o = w.Drive.opts()
			if type(o) ~= "table" then return "no driving options" end
			if shotStub(o, "guildHouse", true) == false then return "no shot stub (L.PhotoKit)" end
			if type(L.PhotoOpenSetting) ~= "function" then return "no L.PhotoOpenSetting" end
			r = L.PhotoOpenSetting(w.UI, mod(w, "UI.Settings.Panel"), w.L["What riders see about you"])
			if r ~= true then return r end
			local line = w.L["While you are open with \"Guild rides on the house\" on, every Wuber user on your realm and faction can also see that rides with you are on the house for your guild."]
			if drawnPart(line) == false then return "the guild line is not in the privacy block" end
			return true
		end })

	for _, v in ipairs({
		{ "pay_guild", "Landed on a guild ride: nothing to pay, BALLER MODE still offered (2.8.2)", false },
		{ "pay_guild_baller", "A guild ride with BALLER MODE on: only the +5g tip (2.8.2)", true },
	}) do
		screen({ id = v[1], side = "rider", title = v[2],
			need = gate("guild rides on the house (W.GuildRideWith, the tour's arrived)", function(W) return haveGuild(W) and haveTour("arrived") end),
			run = function(w)
				local r = runOf("arrived")(w)
				if r ~= true then return r end
				r = guildRide(w, v[3])
				if r ~= true then return r end
				local s = screenOf(w, "found")
				if type(s) ~= "table" then return "no ride screen" end
				if not (s.pay and s.pay:IsShown()) then return "the pay card is not up" end
				if not (s.ballerBtn and s.ballerBtn:IsShown()) then return "BALLER MODE is not offered" end
				for _, b in ipairs(s.tipKeys or {}) do
					if b:IsShown() then return "a tip key shows on a ride with no fare" end
				end
				local sub = s.pay.sub and s.pay.sub:GetText() or ""
				if not sub:find(w.L["On the house (guild)"], 1, true) then return "the pay card's line reads: " .. sub end
				local big = s.pay.big and s.pay.big:GetText()
				local wantBig = v[3] and w.Money(w.BALLER_TIP or 50000) or w.L["Nothing to pay"]
				if big ~= wantBig then return "the pay card's amount reads: " .. tostring(big) end
				return true
			end })
	end
end

---------------------------------------------------------------------------
-- tests/layout/stow_screens.lua: Stowaways (2.7.0: stow_shelf, stow_stage_lift, stow_stage_address, stow_payoff,
-- stow_list). The day's spots, what is picked up and the drivers are shot stubs; the game pages show the demo creature,
-- which is never saved.
---------------------------------------------------------------------------

do
	local SPOTS = {
		{ id = "c1", creature = "s2", rarity = "common", place = "The Barrens", kind = "zone" },
		{ id = "r", creature = "s8", rarity = "rare", place = "Gadgetzan", kind = "town" },
		{ id = "c2", creature = "s1", rarity = "common", place = "Booty Bay", kind = "town" },
	}
	local function putAway(w)
		local S = type(w) == "table" and w.Stow
		if type(S) == "table" and type(S.HideDemo) == "function" then pcall(S.HideDemo) end
		if type(w) == "table" and w.UI and type(w.UI.Show) == "function" then pcall(w.UI.Show, "home") end
	end
	local function haveStow(W)
		local S = type(W) == "table" and W.Stow
		return type(S) == "table" and type(S.OpenShelf) == "function" and type(S.ShowDemo) == "function"
	end
	local GOT = {
		s1 = { n = 2, first = 1, where = "Ratchet", best = 75, clean = true },
		s2 = { n = 1, first = 1, where = "The Barrens", best = 90 },
	}
	for _, v in ipairs({
		{ "stow_shelf", "Stowaways: the shelf, one here and two elsewhere", function(S)
			if not S.OpenShelf() then return false end
			S.RefreshShelf()
			return true
		end },
		{ "stow_stage_lift", "Stowaways: Give it a lift", function(S) return S.ShowDemo("lift") ~= nil end },
		{ "stow_stage_address", "Stowaways: Repeat the address", function(S) return S.ShowDemo("address") ~= nil end },
		{ "stow_payoff", "Stowaways: picked up, the count and the joke", function(S) return S.ShowDemo("done") ~= nil end },
		{ "stow_list", "Stowaways: the Passenger list, two picked up", function(S)
			shotStub(S, "Entry", function(id) return GOT[id] end)
			shotStub(S, "Count", function() return 2, 8 end)
			return S.OpenList()
		end },
	}) do
		screen({ id = v[1], side = "rider", title = v[2],
			need = gate("Stowaways' screens (UI.Stow)", haveStow),
			run = function(w)
				local S = w.Stow
				undo(function(W) putAway(W) end)
				w.db.coach = true
				for _, name in ipairs({ "UI.WhatsNew", "UI.InFlight", "UI.Weekly" }) do
					local M = mod(w, name)
					if M and type(M.Hide) == "function" then pcall(M.Hide) end
				end
				if type(w.UI.Toggle) == "function" then pcall(w.UI.Toggle, true) end
				if type(S.HideDemo) == "function" then pcall(S.HideDemo) end
				if shotStub(S, "IsOn", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(S, "Spots", function(day, side)
					local out = {}
					for i, s in ipairs(SPOTS) do
						out[i] = { id = s.id, creature = s.creature, rarity = s.rarity, place = s.place, kind = s.kind,
							from = day * 86400, to = (day + 1) * 86400 }
					end
					return { day = day, side = side, slots = out }
				end)
				shotStub(S, "Got", function() return false end)
				shotStub(S, "Here", function(spot)
					if spot.place == "The Barrens" then return { here = true, bars = 5 } end
					if spot.place == "Gadgetzan" then return { here = false, bars = 3, yards = 2400 } end
					return { here = false, bars = 0, reason = "continent" }
				end)
				if type(w.DriverList) == "table" then
					shotStub(w.DriverList, "OpenFor", function() return { { name = "Zarandilel", price = 50000 } } end)
				end
				if not v[3](S) then return "the Stowaways page did not open" end
				return true
			end,
			hide = function() putAway(L.W()) end })
	end
end

---------------------------------------------------------------------------
-- tests/layout/hide_names_screens.lua: 2.7.1 Streaming: hide names, on, over the tour's home, confirm and customers
---------------------------------------------------------------------------

do
	local function haveHide(W)
		return type(W.ShowName) == "function" and type(W.streamAlias) == "table"
			and haveTour("home") and haveTour("confirm") and haveTour("customers")
	end
	-- the setting and the numbers put back by L.PhotoReset (WuberDB is the same text afterwards)
	local function dressed(base)
		return function(w)
			local prev = w.db.streamHide
			undo(function(W)
				if type(W.db) == "table" then W.db.streamHide = prev end
				local a = W.streamAlias
				if type(a) == "table" then
					a.byKey, a.shown = {}, {}
					for k in pairs(a.count) do a.count[k] = 0 end
				end
			end)
			w.db.streamHide = true
			local r = runOf(base)(w)
			if r ~= true then return r end
			if w.ShowName("Mia Runner", "driver") == "Mia" then return "hide_names: the setting did not take" end
			refreshUI(w)
			return true
		end
	end
	for _, s in ipairs({
		{ "hide_names_home", "home", "rider", true, "Rider home with Streaming: hide names on, every driver as Driver n" },
		{ "hide_names_confirm", "confirm", "rider", true, "Confirm with Streaming: hide names on, the driver as Driver n" },
		{ "hide_names_customers", "customers", "driver", true, "Customers with Streaming: hide names on, every rider as Rider n" } }) do
		screen({ id = s[1], side = s[3], unfold = s[4], title = s[5],
			need = gate("Streaming: hide names (W.ShowName, the tour's home, confirm and customers)", haveHide),
			run = dressed(s[2]),
			hide = function()
				local b = tourScreen(s[2])
				if b and type(b.hide) == "function" then pcall(b.hide) end
			end })
	end
end

---------------------------------------------------------------------------
-- tests/layout/channel_note_screens.lua: the line while Wuber cannot get on its own channel (W.ChannelNote)
---------------------------------------------------------------------------

do
	local FULL = "Too many chat channels for Wuber. Leave one: type /leave and its number."
	local KEPT = "Wuber isn't on its channel. It keeps trying; whispers still work."
	local function baseOf(id)
		for _, set in ipairs({ L.PHOTO_SCREENS, L.AUTO_SCREENS }) do
			for _, s in ipairs(set or {}) do if s.id == id then return s end end
		end
	end
	for _, sc in ipairs({
		{ "where_channel_full", "where_to_empty", "rider", "Simple Home Where to?: too many chat channels for Wuber's own", FULL },
		{ "where_channel_kept", "where_to_three", "rider", "Simple Home Where to? with drivers open: kept off Wuber's channel", KEPT },
		{ "home_channel_full", "home", "rider", "Rider home, the drivers' list: too many chat channels for Wuber's own", FULL },
		{ "home_channel_empty", "home_empty", "rider", "Rider home, nobody online: kept off Wuber's channel", KEPT },
		{ "console_channel_full", "console_open", "driver", "Driver console, open: too many chat channels for Wuber's own", FULL },
		{ "console_channel_kept", "console_closed", "driver", "Driver console, closed: kept off Wuber's channel", KEPT },
	}) do
		screen({ id = sc[1], side = sc[3], unfold = false, title = sc[4],
			need = gate("the line while Wuber is off its own channel (W.ChannelNote)", function(W)
				local b = baseOf(sc[2])
				return type(W.ChannelNote) == "function" and b ~= nil and (type(b.need) ~= "function" or b.need(W) == true)
			end),
			run = function(w)
				local r = baseOf(sc[2]).run(w)
				if r ~= true then return r end
				if shotStub(w, "ChannelNote", function() return w.L[sc[5]], "full" end) == false then return "no shot stub (L.PhotoKit)" end
				refreshUI(w)
				return true
			end,
			hide = function()
				local b = baseOf(sc[2])
				if b and type(b.hide) == "function" then pcall(b.hide) end
			end })
	end
end

---------------------------------------------------------------------------
-- tests/layout/you_decide_screens.lua: every page of "You Drive, You Decide" (UI.Driver.Decide), shown as it is
---------------------------------------------------------------------------

for _, p in ipairs({
	{ "yd_first", 0, "You Drive, You Decide: the first page (Start, Skip)" },
	{ "yd_reply", "reply", "You Drive, You Decide: whisper back to public requests" },
	{ "yd_portals", "portals", "You Drive, You Decide: also answer Mage portal requests" },
	{ "yd_invite", "invite", "You Drive, You Decide: invite riders who whisper" },
	{ "yd_price", "price", "You Drive, You Decide: offers below my price" },
	{ "yd_leavers", "leavers", "You Drive, You Decide: riders who leave without paying" },
	{ "yd_clickers_what", "clickers-what", "You Drive, You Decide: what a summon needs (two clickers)" },
	{ "yd_clickers_where", "clickers-where", "You Drive, You Decide: where clickers come from" },
	{ "yd_clickers_none", "clickers-none", "You Drive, You Decide: keep driving with clickers offline" },
	{ "yd_window", "window", "You Drive, You Decide: the driver window and its grip" },
	{ "yd_ready", "ready", "You Drive, You Decide: the last page (what was chosen, Done)" },
	{ "yd_ready_open", "ready", "You Drive, You Decide: the last page while an Open waits (Start driving)", true },
}) do
	screen({ id = p[1], side = "driver", title = p[3],
		need = gate("the drivers' first-time setup (UI.Driver.Decide's tourShow)", function(W)
			local okm, M = pcall(W.Mod, "UI.Driver.Decide")
			return okm and type(M) == "table" and type(M.tourShow) == "function"
		end),
		run = function(w)
			local M = w.Mod("UI.Driver.Decide")
			M.tourShow(p[2], p[4])
			return true
		end,
		hide = function()
			local W = L.W()
			local okm, M = pcall(W.Mod, "UI.Driver.Decide")
			if okm and type(M) == "table" and type(M.tourHide) == "function" then pcall(M.tourHide) end
		end })
end

screen({ id = "yd_grip", side = "driver", title = "The floating driver window with its grip and the first-time Drag to move",
	need = gate("the driver console's grip (UI.Driver.Mini, DR.Button.StartDrag)", function(W)
		return type(W.Drive) == "table" and type(W.Drive.Button) == "table" and type(W.Drive.Button.StartDrag) == "function"
	end),
	run = function(w)
		local DR, D = w.Drive, w.Driver
		local okd, Decide = pcall(w.Mod, "UI.Driver.Decide")
		if okd and type(Decide) == "table" and type(Decide.tourHide) == "function" then pcall(Decide.tourHide) end
		if shotStub(DR.Button, "Floating", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(DR.Button, "Solo", function() return false end)
		shotStub(w.db, "dragTipSeen", false)
		if DR.button then DR.button:Show() end -- (where the player put it: the real game's own place)
		local m = w.UI.drive and w.UI.drive.mini
		if m then m.dirty = true end
		if type(D.UpdateMini) == "function" then D.UpdateMini() end
		return true
	end,
	hide = function()
		local W = L.W()
		local m = W.UI and W.UI.drive and W.UI.drive.mini
		if m then pcall(m.Hide, m) end
	end })

-- (2.8.0 fix) the first page over the open Drive tab, as the Open click shows it (the card once drew under the docked big button)
screen({ id = "console_yd_first", side = "driver", title = "You Drive, You Decide: the first page over the open Drive tab (window and docked button behind it)",
	need = gate("the drivers' first-time setup over the Drive tab (UI.Driver.Decide's tourShow, the tour's console_closed)", function(W)
		local okm, M = pcall(W.Mod, "UI.Driver.Decide")
		return okm and type(M) == "table" and type(M.tourShow) == "function" and haveTour("console_closed")
	end),
	run = function(w)
		local r = runOf("console_closed")(w)
		if r ~= true then return r end
		local M0 = w.Mod("UI.Driver.Decide")
		M0.tourShow(0)
		-- the row checks itself: nothing of the window drawn over the card (UI.Driver.Decide's coveredBy)
		local M = w.Mod("UI.Driver.Decide")
		local c = type(M.card) == "function" and M.card()
		if not (c and c:IsShown()) then return "the setup did not show over the Drive tab" end
		local over = type(M.coveredBy) == "function" and M.coveredBy(c)
		if over then return "drawn over the setup: " .. over end
		return true
	end,
	hide = function()
		local W = L.W()
		local okm, M = pcall(W.Mod, "UI.Driver.Decide")
		if okm and type(M) == "table" and type(M.tourHide) == "function" then pcall(M.tourHide) end
	end })

---------------------------------------------------------------------------
-- tests/layout/ride_home_room_screens.lua: 2.8.1, the smaller map and the map hidden under the sheet (W.db.homeMapHidden)
---------------------------------------------------------------------------

for _, sc in ipairs({
	{ "home_map_small", false, "Rider home: the smaller map shown, the drivers' list under it" },
	{ "home_map_hidden", true, "Rider home: the map hidden under the sheet (the handle pulled up)" },
}) do
	screen({ id = sc[1], side = "rider", unfold = true, title = sc[3],
		need = gate("the map handle on Rider home (UI.Rider.Home SyncSheet, the tour's home)", function(W)
			local m = type(W.Mod) == "function" and W.Mod("UI.Rider.Home")
			return type(m) == "table" and type(m.SyncSheet) == "function" and haveTour("home")
		end),
		run = function(w)
			local r = runOf("home")(w)
			if r ~= true then return r end
			if shotStub(w.db, "homeMapHidden", sc[2] or nil) == false then return "no shot stub (L.PhotoKit)" end
			refreshUI(w)
			return true
		end,
		hide = function()
			local b = tourScreen("home")
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
end

---------------------------------------------------------------------------
-- tests/layout/helper_elsewhere_screens.lua: 2.8.2, the phone's signal tip while the Wuber Helper's list is for another
-- realm type or side (W.HelperStatus "elsewhere", W.HelperElsewhere)
---------------------------------------------------------------------------

for _, sc in ipairs({
	{ "home_helper_elsewhere", "Rider home, signal tip: the Wuber Helper's list is for another realm type",
		{ held = { { rs = "EU-PvP", fac = "A" } }, rs = "EU-PvE", fac = "A" } },
	{ "home_helper_elsewhere_unknown", "Rider home, signal tip: two Wuber Helper lists, this character's realm type not known",
		{ held = { { rs = "EU-PvE", fac = "A" }, { rs = "EU-PvP", fac = "A" } }, rs = nil, fac = "A" } },
	-- (2.9.0) the Helper's file is there but no character is ticked in it (W.HelperStatus "nolist"): "...no character is
	-- ticked in it." + "Open the Helper from its icon by your clock, tick this character, then type /reload."
	{ "home_helper_nolist", "Rider home, signal tip: the Wuber Helper is installed, but no character is ticked in it",
		nil, "nolist" },
}) do
	screen({ id = sc[1], side = "rider", unfold = false, title = sc[2],
		need = gate("the signal tip for a Helper list kept for another realm type (W.HelperElsewhere, the tour's home)", function(W)
			return type(W.HelperStatus) == "function" and type(W.HelperElsewhere) == "function" and haveTour("home")
		end),
		run = function(w)
			local r = runOf("home")(w)
			if r ~= true then return r end
			if shotStub(w, "HelperStatus", function() return sc[4] or "elsewhere" end) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(w, "HelperElsewhere", function() return sc[3] end)
			if type(w.UI.UpdateStatusBar) == "function" then pcall(w.UI.UpdateStatusBar) end
			local ph = type(w.UI.state) == "table" and w.UI.state.phone
			local sig = type(ph) == "table" and ph.signal
			if not (type(sig) == "table" and type(sig.wuberTip) == "table") then return "the phone's signal bars have no tip" end
			if not (type(w.Theme) == "table" and type(w.Theme.RefreshTip) == "function") then return "no W.Theme.RefreshTip" end
			sig.wuberTipShown = true
			w.Theme.RefreshTip(sig)
			if type(w.Theme.TipOwner) == "function" and w.Theme.TipOwner() ~= sig then return "the signal tip did not show" end
			local t = K.tour()
			if t then t.tip = sig end
			return true
		end,
		hide = function()
			local b = tourScreen("home")
			if b and type(b.hide) == "function" then pcall(b.hide) end
		end })
end

---------------------------------------------------------------------------
-- tests/layout/size_screens.lua: 2.9.0, the size card beside the window (rider, Warlock) and the two size rows in Settings
-- (the tour sinks UI.MaybeSize: these call UI.Coach's own show, with the saved "asked" mark W.db.sizeAsked stubbed off for the shot)
---------------------------------------------------------------------------

do
	local function coachOf(W)
		local C = mod(W, "UI.Coach")
		if type(C) == "table" and type(C.maybeSize) == "function" and type(C.hideSize) == "function" then return C end
		return nil
	end
	local function hideNews(w)
		local M = mod(w, "UI.WhatsNew")
		if M and type(M.Hide) == "function" then pcall(M.Hide) end
	end
	-- the card away (not "done": the saved mark stays as it was)
	local function hideCard(w)
		local C = coachOf(w)
		if C then pcall(C.hideSize, false) end
	end
	-- the sizes the player has now, put back by the undo if a shot changed them (it should not: nothing is clicked)
	local function keepSizes(w)
		local UI = w.UI
		local size = type(UI.SizeChoice) == "function" and UI.SizeChoice() or nil
		local drive = type(UI.DriveSizeChoice) == "function" and UI.DriveSizeChoice() or nil
		undo(function(W)
			local U = W.UI
			if size and type(U.SizeChoice) == "function" and U.SizeChoice() ~= size and type(U.SetSize) == "function" then pcall(U.SetSize, size) end
			if drive and type(U.DriveSizeChoice) == "function" and U.DriveSizeChoice() ~= drive and type(U.SetDriveSize) == "function" then pcall(U.SetDriveSize, drive) end
		end)
	end
	local function showCard(w)
		hideNews(w)
		local C = coachOf(w)
		if not C then return "no UI.Coach size card" end
		undo(hideCard)
		keepSizes(w)
		if shotStub(w.db, "sizeAsked", nil) == false then return "no shot stub (L.PhotoKit)" end
		if type(w.UI.state) == "table" then shotStub(w.UI.state, "coaching", false) end
		-- one card at a time: the server-type question (UI.Bird, once a session) waits off the shot and comes back after it
		-- (the layout check answers it before its first scene)
		local Bd = mod(w, "UI.Bird")
		local ask = Bd and type(Bd.RealmAskCard) == "function" and Bd.RealmAskCard()
		if ask and ask:IsShown() and type(Bd.HideRealmAsk) == "function" then
			pcall(Bd.HideRealmAsk, true)
			undo(function() if not ask:IsShown() then ask:Show() end end)
		end
		C.maybeSize()
		local c = type(w.UI.SizeCard) == "function" and w.UI.SizeCard()
		if not (c and c:IsShown()) then return "the size card did not show" end
		return true
	end
	local function haveCard(W)
		return coachOf(W) and type(W.UI.SetSize) == "function" and type(W.UI.SizeCard) == "function" and haveTour("home")
	end
	for _, sc in ipairs({
		{ "size_card", false, "Size card beside the window: Small / Medium / Large / Fit my screen" },
		{ "size_card_drive", true, "Size card for a Warlock: the driving window's sizes too" },
	}) do
		screen({ id = sc[1], side = "rider", unfold = false, title = sc[3],
			need = gate("the size card (UI.Coach maybeSize, UI.SetSize, the tour's home)", haveCard),
			run = function(w)
				local r = runOf("home")(w)
				if r ~= true then return r end
				shotStub(w, "IsWarlock", function() return sc[2] end)
				return showCard(w)
			end,
			afterShot = function() hideCard(L.W()) end,
			hide = function()
				hideCard(L.W())
				local b = tourScreen("home")
				if b and type(b.hide) == "function" then pcall(b.hide) end
			end })
	end

	-- a Settings row found by the search and opened, as the "What Wuber sends" row is
	local function openRow(w, label)
		local Find, Panel = mod(w, "UI.Settings.Find"), mod(w, "UI.Settings.Panel")
		if not (Find and Panel) then return "no Settings search" end
		local hit
		for _, m in ipairs(Find.match(label:lower())) do if m.label == label then hit = m end end
		if not hit then return "the search does not find the row " .. label end
		Panel.openResult(hit)
		return true
	end
	local function haveRows(W)
		return mod(W, "UI.Settings.Find") and mod(W, "UI.Settings.Panel") and type(W.UI.SetSize) == "function" and haveTour("settings")
	end
	screen({ id = "settings_size", side = "settings", unfold = true,
		title = "Settings: This window, the row \"Size\" over the Window size slider",
		need = gate("the Size row (UI.SetSize, UI.Settings.Find, the tour's settings)", haveRows),
		run = function(w)
			hideNews(w)
			hideCard(w)
			keepSizes(w)
			local r = runOf("settings")(w)
			if r ~= true then return r end
			r = openRow(w, w.L["Size"])
			if r ~= true then return r end
			local st = w.UI.settings
			if not (st and st.controls and st.controls.sizeChoice) then return "no Size row" end
			return true
		end })
	screen({ id = "settings_drive_size", side = "settings", unfold = true,
		title = "Settings: Driving, the row \"Driving window size\" with Reset",
		need = gate("the Driving window size row (UI.SetDriveSize, UI.Settings.Find, the tour's settings)", function(W)
			return haveRows(W) and type(W.UI.SetDriveSize) == "function"
		end),
		run = function(w)
			hideNews(w)
			hideCard(w)
			keepSizes(w)
			if shotStub(w, "IsWarlock", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
			local r = runOf("settings")(w)
			if r ~= true then return r end
			if type(w.UI.LayoutSettings) == "function" then w.UI.LayoutSettings() end
			r = openRow(w, w.L["Driving window size"])
			if r ~= true then return r end
			local st = w.UI.settings
			if not (st and st.controls and st.controls["drive.miniSize"]) then return "no Driving window size row" end
			return true
		end })
end

---------------------------------------------------------------------------
-- 2.9.2 Reset my earnings (tests/layout/reset_earnings_screens.lua)
---------------------------------------------------------------------------

do
	local function scrollToResetRow(w)
		local st = w.UI and w.UI.settings
		local r = st and st.resetEarningsRow
		if not (st and r and st.clip and st.content) then return "missing resetEarningsRow" end
		local ct = st.content.GetTop and st.content:GetTop()
		local rb = r.GetBottom and r:GetBottom()
		local clipH = st.clip.GetHeight and st.clip:GetHeight() or 400
		if ct and rb then
			local target = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, (ct - rb) - clipH + 24))
			st.scrollTarget, st.scroll = target, target
			st.content:ClearAllPoints()
			st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
		end
		return true
	end
	local function closeResetConfirm(w)
		local st = type(w) == "table" and w.UI and w.UI.settings
		if st and type(st.resetEarningsClose) == "function" then pcall(st.resetEarningsClose) end
	end
	local function haveReset(W)
		return type(W.UI) == "table" and haveTour("settings_driving")
	end
	for _, sc in ipairs({
		{ "settings_reset_earnings", "Settings > Driving scrolled to Reset my earnings (2.9.2)", false },
		{ "settings_reset_earnings_confirm", "Settings > Driving with Reset my earnings confirm open (2.9.2)", true },
	}) do
		screen({ id = sc[1], side = "driver", unfold = true, title = sc[2],
			need = gate("Reset my earnings row (the tour's settings_driving)", haveReset),
			run = function(w)
				local r = runOf("settings_driving")(w)
				if r ~= true then return r end
				local scOk = scrollToResetRow(w)
				if scOk ~= true then return scOk end
				local st = w.UI.settings
				if sc[3] then
					if type(st.resetEarningsOpen) ~= "function" then return "missing resetEarningsOpen" end
					st.resetEarningsOpen()
					undo(closeResetConfirm)
					scrollToResetRow(w)
					if not (st.resetEarningsConfirm and st.resetEarningsConfirm:IsShown()) then
						return "confirm step did not open"
					end
				end
				return true
			end,
			afterShot = function(w) closeResetConfirm(w or L.W()) end,
			hide = function()
				closeResetConfirm(L.W())
				local b = tourScreen("settings_driving")
				if b and type(b.hide) == "function" then pcall(b.hide) end
			end })
	end
end

---------------------------------------------------------------------------
-- tests/layout/places_screens.lua: 2.9.2, Places right now (Idea 1, Phase 1)
---------------------------------------------------------------------------

do
	local SAMPLE_PLACES = {
		{ place = "Thunder Bluff", open = 2, busy = 0, drivers = 2, waiting = 5, askedHour = 0, bountyRiders = 0, lo = 20000, mid = 25000, hi = 30000, priceCount = 2, status = "busy", pressure = 5.0 },
		{ place = "Gadgetzan", open = 0, busy = 0, drivers = 0, waiting = 0, askedHour = 0, bountyRiders = 3, bountyLow = 10000, bountyHigh = 20000, priceCount = 0, status = "nodriver", pressure = 4.0 },
		{ place = "Undercity", open = 2, busy = 0, drivers = 2, waiting = 0, askedHour = 6, bountyRiders = 0, lo = 25000, mid = 32500, hi = 40000, priceCount = 2, status = "busy", pressure = 2.7 },
		{ place = "Winterspring", open = 1, busy = 0, drivers = 1, waiting = 2, askedHour = 0, bountyRiders = 0, lo = 30000, mid = 30000, hi = 30000, priceCount = 1, status = "open", pressure = 2.67 },
		{ place = "Kargath", open = 7, busy = 0, drivers = 7, waiting = 0, askedHour = 0, bountyRiders = 0, lo = 20000, mid = 25000, hi = 30000, priceCount = 7, status = "crowded", pressure = -0.07 },
	}
	local function havePlaces(W)
		return type(W.DriverList) == "table" and type(W.DriverList.PlaceSummary) == "function" and haveTour("console_open") and haveTour("console_closed")
	end
	local function refresh(w)
		local D = w.Driver
		if type(D) == "table" and type(D.RefreshNow) == "function" then D.RefreshNow()
		elseif type(D) == "table" and type(D.Refresh) == "function" then D.Refresh(true) end
	end
	screen({ id = "places_folded_open_busy", side = "driver", unfold = false,
		title = "Drive console folded (Open, Simple, 2 riders): compact Places pill below active riders (2.9.2)",
		need = gate("Places right now (W.DriverList.PlaceSummary, console_open)", havePlaces),
		run = function(w)
			local r = runOf("console_open")(w)
			if r ~= true then return r end
			shotStub(w, "Advanced", function() return false end)
			shotStub(w, "DestHere", function() return "Kargath" end)
			shotStub(w.DriverList, "PlaceSummary", function() return SAMPLE_PLACES end)
			refresh(w)
			local v = w.Driver and w.Driver.ui and w.Driver.ui.console
			if not (v and v.placesPill and v.placesPill:IsShown()) then return "compact Places pill did not show" end
			return true
		end })
	local DAYLIGHT_PLACES = { SAMPLE_PLACES[1], SAMPLE_PLACES[2], SAMPLE_PLACES[3], SAMPLE_PLACES[5] }
	screen({ id = "places_unfolded_side", side = "driver", only = "unfolded",
		title = "Drive console unfolded: unified Places right now side-pane card with 5 mixed rows (2.9.2)",
		need = gate("Places right now (W.DriverList.PlaceSummary, console_open)", havePlaces),
		run = function(w)
			local r = runOf("console_open")(w)
			if r ~= true then return r end
			shotStub(w, "DestHere", function() return "Kargath" end)
			shotStub(w.DriverList, "PlaceSummary", function() return SAMPLE_PLACES end)
			refresh(w)
			return true
		end,
		post = function(w)
			refresh(w)
			local v = w.Driver and w.Driver.ui and w.Driver.ui.console
			if not (v and v.wanted and v.wanted:IsShown()) then return "unified Places right now card did not show" end
			return true
		end })
	screen({ id = "places_screen_daylight", side = "driver", unfold = false,
		title = "Places right now pushed screen with sort chips and 4 places in Daylight Deluxe (2.9.2)",
		need = gate("Places right now (W.DriverList.PlaceSummary, console_open)", havePlaces),
		run = function(w)
			local r = runOf("console_closed")(w)
			if r ~= true then return r end
			shotStub(w, "DestHere", function() return "Kargath" end)
			shotStub(w.DriverList, "PlaceSummary", function() return DAYLIGHT_PLACES end)
			local prev = w.Theme and type(w.Theme.ThemeId) == "function" and w.Theme.ThemeId() or nil
			if prev and type(w.Theme.SetTheme) == "function" then
				pcall(w.Theme.SetTheme, "daylight_deluxe")
				undo(function(W) if W.Theme and type(W.Theme.SetTheme) == "function" then pcall(W.Theme.SetTheme, prev) end end)
			end
			undo(function(W) if W.Driver and type(W.Driver.ShowScreen) == "function" then pcall(W.Driver.ShowScreen, "console") end end)
			if not (w.Driver and w.Driver.ShowScreen and w.Driver.ShowScreen("places", { notePlace = "Thunder Bluff" })) then
				return "Places right now screen did not open"
			end
			local ps = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.places
			if not (ps and ps.frame and ps.frame:IsShown() and #ps.rows >= 4) then return "Places screen rows missing" end
			return true
		end })
	screen({ id = "places_screen_empty", side = "driver", unfold = false,
		title = "Places right now pushed screen: calm empty state when no demand is heard (2.9.2)",
		need = gate("Places right now (W.DriverList.PlaceSummary, console_open)", havePlaces),
		run = function(w)
			local r = runOf("console_closed")(w)
			if r ~= true then return r end
			shotStub(w.DriverList, "PlaceSummary", function() return {} end)
			undo(function(W) if W.Driver and type(W.Driver.ShowScreen) == "function" then pcall(W.Driver.ShowScreen, "console") end end)
			if not (w.Driver and w.Driver.ShowScreen and w.Driver.ShowScreen("places")) then
				return "Places right now empty screen did not open"
			end
			local ps = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.places
			if not (ps and ps.empty and ps.empty:IsShown()) then return "Places empty message did not show" end
			return true
		end })
	screen({ id = "places_sheet_price", side = "driver", unfold = false,
		title = "Price and place sheet: per-place going prices for Kargath (2.9.2)",
		need = gate("Places right now (W.DriverList.PlaceSummary, console_open)", havePlaces),
		run = function(w)
			local r = runOf("console_open")(w)
			if r ~= true then return r end
			shotStub(w.DriverList, "PriceRange", function(place)
				if place and w.SamePlace and w.SamePlace(place, "Kargath") then return 20000, 30000, 30000, 5 end
				return 20000, 30000, 40000, 10
			end)
			if not (w.Driver and w.Driver.ShowSheet and w.Driver.ShowSheet("sheet", { dest = "Kargath" })) then
				return "Price and place sheet did not open"
			end
			local sh = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.sheet
			if not (sh and sh.market and (sh.market:GetText() or "") ~= "") then return "per-place market line is empty" end
			return true
		end })
end

---------------------------------------------------------------------------
-- (2.9.2) New top driver ranks: tests/layout/top_ranks_screens.lua
---------------------------------------------------------------------------
do
	local function topGate(what, fn)
		return gate(what, function(W)
			return type(W.UI) == "table" and type(W.IsTopRank) == "function" and fn(W)
		end)
	end
	local function addTopHome(id, title, skinId)
		screen({ id = id, side = "rider", unfold = true, title = title,
			need = topGate(id .. " (W.IsTopRank, the tour's home)", function() return haveTour("home") end),
			run = function(w, view)
				local prev = skinId and type(w.Theme) == "table" and type(w.Theme.ThemeId) == "function" and w.Theme.ThemeId() or nil
				if skinId and type(w.Theme) == "table" and type(w.Theme.SetTheme) == "function" then w.Theme.SetTheme(skinId) end
				local r = runOf("home")(w, view)
				if r ~= true then
					if prev and type(w.Theme.SetTheme) == "function" then pcall(w.Theme.SetTheme, prev) end
					return r
				end
				local ds = w.drivers
				if type(ds) == "table" then
					if type(ds["mia runner"]) == "table" then shotStub(ds["mia runner"], "rank", 99999) end
					if type(ds["bob stone"]) == "table" then shotStub(ds["bob stone"], "rank", 5000) end
					if type(ds["ivy moss"]) == "table" then shotStub(ds["ivy moss"], "rank", 4000) end
				end
				if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() else w.UI.Refresh(true) end
				if prev and type(w.Theme.SetTheme) == "function" then
					L.AfterShotRestore = function() pcall(w.Theme.SetTheme, prev) end
				end
				return true
			end })
	end
	local function addTopConfirm(id, title, skinId)
		screen({ id = id, side = "rider", unfold = true, title = title,
			need = topGate(id .. " (W.IsTopRank, the tour's confirm)", function() return haveTour("confirm") end),
			run = function(w, view)
				local prev = skinId and type(w.Theme) == "table" and type(w.Theme.ThemeId) == "function" and w.Theme.ThemeId() or nil
				if skinId and type(w.Theme) == "table" and type(w.Theme.SetTheme) == "function" then w.Theme.SetTheme(skinId) end
				local r = runOf("confirm")(w, view)
				if r ~= true then
					if prev and type(w.Theme.SetTheme) == "function" then pcall(w.Theme.SetTheme, prev) end
					return r
				end
				if type(w.drivers) == "table" and type(w.drivers["mia runner"]) == "table" then
					shotStub(w.drivers["mia runner"], "rank", 99999)
				end
				if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() else w.UI.Refresh(true) end
				if prev and type(w.Theme.SetTheme) == "function" then
					L.AfterShotRestore = function() pcall(w.Theme.SetTheme, prev) end
				end
				return true
			end })
	end
	addTopHome("home_top_ranks", "Rider home: top-rank driver rows with gold names, top-tier badges and gold rank chips", nil)
	addTopHome("home_top_ranks_arcane", "Rider home: top-rank driver rows under Arcane Plasma living skin", "arcane_plasma")
	addTopHome("home_top_ranks_gold", "Rider home: top-rank driver rows under Liquid Gold living skin", "liquid_gold")
	addTopHome("home_top_ranks_daylight", "Rider home: top-rank driver rows under Daylight Deluxe skin", "daylight_deluxe")
	addTopConfirm("confirm_top_ranks", "Confirm: top-rank driver card with gold name, Literally Uber badge and gold rank chip", nil)
	addTopConfirm("confirm_top_ranks_arcane", "Confirm: top-rank driver card under Arcane Plasma living skin", "arcane_plasma")
	addTopConfirm("confirm_top_ranks_daylight", "Confirm: top-rank driver card under Daylight Deluxe skin", "daylight_deluxe")
	screen({ id = "plate_top_ranks", side = "rider", noWin = true,
		title = "Over-head nameplate while selling: top-tier badge and gold driver name over friendly nameplate",
		need = topGate("plate_top_ranks (W.Plates.TopRankHolder)", function(W)
			return type(W.Plates) == "table" and type(W.Plates.TopRankHolder) == "function"
		end),
		run = function(w)
			if w.UI and w.UI.state and w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
			return true
		end })
end

---------------------------------------------------------------------------
-- tests/layout/one_place_a1_screens.lua: 2.9.2 A1 (console_choose_elsewhere)
---------------------------------------------------------------------------

screen({ id = "console_choose_elsewhere", side = "driver", unfold = true,
	title = "Driver console: Choose set to a place the driver does not stand in",
	need = gate("the tour's console_open", function(W) return type(W.Drive) == "table" and type(W.Driver) == "table" and haveTour("console_open") end),
	run = function(w)
		local r = runOf("console_open")(w)
		if r ~= true then return r end
		local dr = w.Drive
		if shotStub(dr, "Mode", function() return "sell" end) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(dr, "ChosenMismatch", function() return "Feathermoon Stronghold" end)
		refreshUI(w)
		return true
	end,
	hide = function()
		local b = tourScreen("console_open")
		if b and type(b.hide) == "function" then pcall(b.hide) end
	end })

---------------------------------------------------------------------------
-- tests/layout/many_drivers_screens.lua: Many Drivers (Design 2)
---------------------------------------------------------------------------

do
	local function mdDrivers(n, now, compactMeta)
		local map = {}
		local orgCount = compactMeta and n or math.max(1, n - 4)
		for i = 1, orgCount do
			local key = string.format("org%02d", i)
			local isWH = (not compactMeta and i == 1)
			map[key] = {
				name = string.format("Orgdrv%02d", i),
				key = key,
				dest = "Orgrimmar",
				price = isWH and 100000 or (5000 + (i % 10) * 500),
				wuberHour = isWH,
				state = "open",
				team = (not compactMeta) and 3 or nil,
				service = compactMeta and string.format("Org%02d", i) or "Orgrimmar Express",
				heard = now,
				avgSummon = (not compactMeta) and (35 + (i % 20)) or nil,
				queue = 0,
				seats = 4,
			}
		end
		local others = { "Undercity", "Thunder Bluff", "Ratchet", "Booty Bay" }
		for j = 1, math.min(4, n - orgCount) do
			local key = string.format("oth%02d", j)
			map[key] = {
				name = string.format("Othdrv%02d", j),
				key = key,
				dest = others[j],
				price = 7000 + j * 500,
				state = "open",
				team = 3,
				service = others[j] .. " Ride",
				heard = now,
				avgSummon = 50 + j * 5,
				queue = 0,
				seats = 4,
			}
		end
		return map
	end

	local function mdNeed()
		return gate("Many Drivers (W.DriverList.PlaceGroups)", function(W)
			return type(W.DriverList) == "table" and type(W.DriverList.PlaceGroups) == "function" and haveTour("home")
		end)
	end

	for _, sp in ipairs({
		{ id = "many_drivers_1", count = 1, title = "Rider home: 1 driver online (compact row)" },
		{ id = "many_drivers_5", count = 5, title = "Rider home: 5 drivers online (compact rows)" },
		{ id = "many_drivers_40", count = 40, title = "Rider home: 40 drivers online (place summary rows, WUBER HOUR)" },
		{ id = "many_drivers_40_open", count = 40, openPlace = "Orgrimmar", expand = false, title = "Rider home: 40 drivers in Orgrimmar (compact virtualized rows)" },
		{ id = "many_drivers_80", count = 80, title = "Rider home: 80 drivers online (place summary rows, WUBER HOUR)" },
	}) do
		screen({ id = sp.id, side = "rider", unfold = true,
			title = sp.title,
			need = mdNeed(),
			run = function(w)
				local r = runOf("home")(w)
				if r ~= true then return r end
				shotStub(w, "MANY_DRIVERS_ON", true)
				shotStub(w, "Usual", function() return nil end)
				shotStub(w, "ForYou", function() return {} end)
				shotStub(w.db, "suggestions", false)
				shotStub(w.db, "groupFinder", false)
				shotStub(w.db, "flightMapCard", false)
				shotStub(w.db, "stowOff", true)
				local now = (type(GetTime) == "function" and GetTime()) or 0
				if shotStub(w, "drivers", mdDrivers(sp.count, now, sp.openPlace ~= nil)) == false then
					return "no shot stub (L.PhotoKit)"
				end
				w.UI.Show("home")
				if sp.openPlace and w.UI.SetSearch then
					local kmod = w.Mod and w.Mod("UI.Kit")
					if kmod and kmod.ui then kmod.ui.placeExpanded = sp.expand == true; kmod.ui.fromPlaceRow = true end
					w.UI.SetSearch(sp.openPlace, true)
				elseif w.UI.SetSearch then
					w.UI.SetSearch("")
				end
				refreshUI(w)
				return true
			end })
	end

	screen({ id = "many_drivers_book_40", side = "rider", unfold = true,
		title = "Rider home: 40 Orgrimmar + 4 Undercity drivers, place summary (<= 1 scroll), open Orgrimmar and book into Confirm",
		need = mdNeed(),
		run = function(w)
			local r = runOf("home")(w)
			if r ~= true then return r end
			shotStub(w, "MANY_DRIVERS_ON", true)
			shotStub(w.db, "flightMapCard", false)
			shotStub(w.db, "stowOff", true)
			local now = (type(GetTime) == "function" and GetTime()) or 0
			local map = {}
			for i = 1, 40 do
				local key = string.format("org%02d", i)
				map[key] = {
					name = string.format("Orgdrv%02d", i),
					key = key,
					dest = "Orgrimmar",
					price = (i == 1) and 100000 or (5000 + (i % 10) * 500),
					wuberHour = (i == 1),
					state = "open",
					team = 3,
					service = compactMeta and string.format("Org%02d", i) or "Orgrimmar Express",
					heard = now,
					avgSummon = 35 + (i % 20),
					queue = 0,
					seats = 4,
				}
			end
			for j = 1, 4 do
				local key = string.format("uc%02d", j)
				map[key] = {
					name = string.format("Ucdrv%02d", j),
					key = key,
					dest = "Undercity",
					price = 7000 + j * 500,
					state = "open",
					team = 3,
					service = "Undercity Ride",
					heard = now,
					avgSummon = 50 + j * 5,
					queue = 0,
					seats = 4,
				}
			end
			if shotStub(w, "drivers", map) == false then
				return "no shot stub (L.PhotoKit)"
			end
			w.UI.Show("home")
			if w.UI.SetSearch then w.UI.SetSearch("") end
			refreshUI(w)
			local okk, Kit = pcall(w.Mod, "UI.Kit")
			local kui = okk and Kit and Kit.ui
			local s = w.UI.state and w.UI.state.screens and w.UI.state.screens.home
			local firstRow = s and s.placeRows and s.placeRows.rows and s.placeRows.rows[1]
			if not (firstRow and firstRow:IsShown()) then
				return "place summary rows did not render"
			end
			local sm = (kui and kui.scrollMax) or 0
			if sm > 64 then return "place summary scrollMax too high: " .. tostring(sm) end
			local pfn = firstRow:GetScript("OnClick")
			if type(pfn) == "function" then pfn(firstRow, "LeftButton", false) end
			refreshUI(w)
			local card = kui.cards and kui.cards["org01"]
			if card and type(card:GetScript("OnClick")) == "function" then
				card:GetScript("OnClick")(card, "LeftButton", false)
			elseif type(w.UI.OpenDriverConfirm) == "function" then
				w.UI.OpenDriverConfirm("org01")
			else
				return "could not click org01 driver into Confirm"
			end
			refreshUI(w)
			if not (w.UI.state and w.UI.state.screen == "confirm") then
				return "did not open Confirm screen"
			end
			return true
		end,
		hide = function()
			if type(L.PhotoReset) == "function" then pcall(L.PhotoReset) end
		end })
end
-- tests/layout/get_helper_card_screens.lua: Get Wuber Helper card (hands-off Auto check step)
---------------------------------------------------------------------------
do
	local shownWas
	local function restoreStage(w)
		if shownWas == nil or type(w) ~= "table" then return end
		local Cast = mod(w, "Drive.Cast")
		local b = Cast and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
		if type(b) == "table" then
			if shownWas == "nil" then b.shown = nil else b.shown = shownWas end
		end
		shownWas = nil
	end
	local function clearStage(w)
		local coachWas = w.db.coach
		w.db.coach = true
		undo(function(W) if type(W) == "table" and type(W.db) == "table" then W.db.coach = coachWas end end)
		local Coach = mod(w, "UI.Coach")
		if Coach and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
		if type(w.UI.Toggle) == "function" then pcall(w.UI.Toggle, false) end
		local win = type(w.UI.state) == "table" and w.UI.state.win
		if type(win) == "table" and win.IsShown and win:IsShown() then pcall(win.Hide, win) end
		for _, name in ipairs({ "UI.WhatsNew", "UI.InFlight", "UI.Weekly", "UI.Tips" }) do
			local M = mod(w, name)
			if M and type(M.Hide) == "function" then pcall(M.Hide) end
		end
		local B = mod(w, "UI.Bird")
		if B then
			if type(B.HideHelperNudge) == "function" then pcall(B.HideHelperNudge) end
			if type(B.HideNextStop) == "function" then pcall(B.HideNextStop, true) end
			if type(B.HideMageTip) == "function" then pcall(B.HideMageTip, true) end
			if type(B.HideRealmAsk) == "function" then pcall(B.HideRealmAsk, true) end
		end
		if type(w.UI.HideHelperCopy) == "function" then pcall(w.UI.HideHelperCopy) end
		local Cast = mod(w, "Drive.Cast")
		local b = Cast and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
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
		if type(btn) == "table" and type(btn.Hide) == "function" and not (type(btn.IsProtected) == "function" and btn:IsProtected()) then pcall(btn.Hide, btn) end
	end
	local function verifyCard(w)
		local B = mod(w, "UI.Bird")
		local c = B and type(B.GetHelperCard) == "function" and B.GetHelperCard() or nil
		if not (c and c:IsShown()) then return "Get Wuber Helper card did not show" end
		if c.title:GetText() ~= w.L["Find drivers even when channels are busy"] then return "title mismatch" end
		if c.body:GetText() ~= w.L["Wuber Helper is a free Windows app that keeps the driver list fresh on every layer."] then return "body mismatch" end
		if c.link.label:GetText() ~= w.L["Get it at wuber.io/helper"] then return "link mismatch" end
		if c.notNow.label:GetText() ~= w.L["Not now"] then return "Not now button mismatch" end
		if c.never.label:GetText() ~= w.L["Don't show again"] then return "Don't show again button mismatch" end
		return true
	end
	screen({ id = "get_helper_card", side = "rider", unfold = false,
		title = "Get Wuber Helper card: title, body, URL line, Not now and Don't show again",
		need = gate("Get Wuber Helper card (UI.Bird.ShowGetHelper)", function(W)
			local B = mod(W, "UI.Bird")
			return B and type(B.ShowGetHelper) == "function" and type(B.HideGetHelper) == "function"
		end),
		run = function(w)
			undo(function(W)
				local B = mod(W, "UI.Bird")
				if B and type(B.HideGetHelper) == "function" then pcall(B.HideGetHelper, true) end
				restoreStage(W)
			end)
			clearStage(w)
			if shotStub(w, "HelperStatus", function() return "none" end) == false then return "no shot stub (L.PhotoKit)" end
			local B = mod(w, "UI.Bird")
			if not B.ShowGetHelper(nil, true) then
				return "Get Wuber Helper card did not show: " .. tostring(B.GetHelperWhy and B.GetHelperWhy(nil, true))
			end
			return verifyCard(w)
		end,
		post = function(w)
			return verifyCard(w)
		end,
		hide = function()
			local W = L.W()
			local B = mod(W, "UI.Bird")
			if B and type(B.HideGetHelper) == "function" then pcall(B.HideGetHelper, true) end
			restoreStage(W)
		end })
end

---------------------------------------------------------------------------
-- pay_part: LAST of the rows on purpose
---------------------------------------------------------------------------

-- (round 47 lead) NEW ROWS GO ABOVE THIS LINE. (round 46 lead) LAST on purpose: this scene leaves a ride under way, and a scene
-- after it that needs none (the tip card) would be skipped.
-- (REV-r30-1) the pay card after a part payment, the longest realistic small line: 12g 34s 56c fare, 6g 17s 28c paid, a tip, a
-- 12-letter payee ("12g 34s 56c" = 123456 copper)
screen({ id = "pay_part", side = "rider", unfold = true, declares = KIT.NO_UNFOLD,
	title = "Pay card after a part payment: fare in g/s/c, part paid, a tip, a long payee",
	need = gate("the tour's pay", function() return haveTour("pay") end),
	run = function(w)
		local r = runOf("pay")(w)
		if r ~= true then return r end
		local ride = w.ride
		if type(ride) ~= "table" then return "the pay shot has no ride" end
		ride.price, ride.payto, ride.paidSoFar = 123456, "Wolfgangbert", 61728
		w.db.tipPct = 20
		w.UI.Show("found")
		if w.UI.RefreshNow then w.UI.RefreshNow() end
		return true
	end })
