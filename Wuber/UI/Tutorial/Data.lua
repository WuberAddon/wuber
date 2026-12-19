-- Module: UI.Tutorial.Data
-- Purpose: Saved state, player class helper, existing-rides guard, and step definitions for the First Ride Tutorial.
-- API: Mod.DB, Mod.HasExistingRides, Mod.PlayerClass, Mod.Steps, Mod.Celebrate, Mod.ValidPath
-- Internals: buildSteps, buildCelebrate
-- Uses: UI.Kit
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/tutorial/tutorial_test.lua
-- From: new in Wuber 2.9.0
--
local _, W = ...
local Mod = W.Module("UI.Tutorial.Data", { "UI.Kit" })

local VALID_PATHS = {
	rider = true,
	driver = true,
	eats = true,
}

-- Returns true if path is one of "rider", "driver", or "eats".
function Mod.ValidPath(path)
	return type(path) == "string" and VALID_PATHS[path] == true
end

-- Returns and initializes W.db.tutorial safely (returns a detached table if W.db is not ready).
function Mod.DB()
	if type(W.db) ~= "table" then
		return {
			done = false,
			skipped = false,
			path = "rider",
			step = 1,
			practice = false,
			celebrated = false,
		}
	end
	local db = W.db.tutorial
	if type(db) ~= "table" then
		db = {}
		W.db.tutorial = db
	end
	if type(db.done) ~= "boolean" then db.done = false end
	if type(db.skipped) ~= "boolean" then db.skipped = false end
	if not VALID_PATHS[db.path] then db.path = "rider" end
	if type(db.step) ~= "number" or db.step ~= db.step or db.step == math.huge or db.step < 1 or db.step > 4 then
		db.step = 1
	else
		db.step = math.floor(db.step)
	end
	if type(db.practice) ~= "boolean" then db.practice = false end
	if type(db.celebrated) ~= "boolean" then db.celebrated = false end
	return db
end

-- Returns true when the player already has recorded rides or driver log entries.
-- Never auto-start the tutorial for returning players.
function Mod.HasExistingRides()
	local db = W.db
	if type(db) ~= "table" then return false end
	if type(db.rides) == "table" and #db.rides > 0 then return true end
	if type(db.totals) == "table" and (tonumber(db.totals.rides) or 0) > 0 then return true end
	if type(db.drive) == "table" and type(db.drive.log) == "table" and #db.drive.log > 0 then return true end
	return false
end

-- Uses UnitClass("player") safely via pcall and returns the uppercase class token or "".
function Mod.PlayerClass()
	local fn = rawget(_G, "UnitClass")
	if type(fn) ~= "function" then return "" end
	local ok, _, token = pcall(fn, "player")
	if not ok or type(token) ~= "string" then return "" end
	local plain = type(W.Plain) == "function" and W.Plain(token) or token
	if type(plain) ~= "string" then return "" end
	return plain:upper()
end

local STEPS = W.LWords(function()
	return {
		rider = {
			{
				id = "pick",
				title = W.L["Pick where you want to go"],
				text = W.L["Type a city or dungeon, or tap a place chip."],
				target = "home_search",
			},
			{
				id = "request",
				title = W.L["Press Summon me"],
				text = W.L["Pick a driver, then press Summon me."],
				target = "confirm_req",
			},
			{
				id = "portal",
				title = W.L["Click the portal when it appears"],
				text = W.L["Watch the ride card and click the portal to travel."],
				target = "ride_portal",
			},
			{
				id = "trade",
				title = W.L["Trade the driver when you arrive"],
				text = W.L["When you land, open trade, enter the fare, and click Trade."],
				target = "ride_pay",
			},
		},
		driver = {
			{
				id = "open",
				title = W.L["Go open for riders"],
				text = W.L["Open the Drive tab and press Open so riders can see you."],
				target = "drive_open",
			},
			{
				id = "price",
				title = W.L["Set a price"],
				text = W.L["Tap your price line to set your fare and place."],
				target = "drive_price",
			},
			{
				id = "accept",
				title = W.L["Accept a request"],
				text = W.L["When a rider asks, they appear in your queue."],
				target = "drive_queue",
			},
			{
				id = "cast",
				title = W.L["Cast the summon"],
				text = W.L["Press the big summon button to cast and finish the ride."],
				target = "drive_cast",
			},
		},
		eats = {
			{
				id = "eats_open",
				title = W.L["Open Wuber Eats"],
				text = W.L["Open Wuber Eats on the Ride screen to deliver food and water."],
				target = "eats_card",
			},
			{
				id = "eats_menu",
				title = W.L["Pick what you make"],
				text = W.L["Choose the water and food you have ready."],
				target = "eats_menu",
			},
			{
				id = "eats_go",
				title = W.L["Go open for orders"],
				text = W.L["Switch Delivering on so nearby players can order."],
				target = "eats_deliver",
			},
		},
	}
end)

local CELEBRATE = W.LWords(function()
	return {
		title = W.L["First ride done!"],
		text = W.L["You know the whole trip now. Enjoy the ride!"],
	}
end)

-- Returns the step list for the given path ("rider" by default).
function Mod.Steps(path)
	if VALID_PATHS[path] and STEPS[path] then
		return STEPS[path]
	end
	return STEPS.rider
end

-- Returns the celebration copy table ({ title, text }).
function Mod.Celebrate()
	return CELEBRATE
end
