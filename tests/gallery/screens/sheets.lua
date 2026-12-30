-- The driver's sheets (UI/Driver/Sheets.lua): price and place, pick summoners, a rider's row menu and its block step, the end of a
-- shift, the clicker's end of a shift, the Group Finder note and the old addon's card. The page under them belongs to other files.
-- Only folded: the wide window folds while a driver's sheet is open (UI/Driver/Console.lua).
local states = {}
local function add(id, title, data, shows, after) states[#states + 1] = { id = id, title = title, data = data, shows = shows, after = after, views = { "folded" } } end

local PRICE = { "Price and place", "My price", "Save" }
local function price(id, title, data, shows, after)
	data.sheet = "sheet"
	add("price_" .. id, title, data, shows or PRICE, after)
end
local function sheetOf(g) return g.UI.drive.screens.sheet end
price("here", "where I stand", {}, { "Price and place", "My price", "Summon to", "Where I stand", "Another place", "Save" })
price("choose", "a place typed, three hits", {}, { "Summon to", "Sun Rock Retreat", "Save" }, function(g) g.click(sheetOf(g).where.buttons[2]) g.wait(1) g.c:type(sheetOf(g).search.edit, "ea", false) end)
price("near", "Simple: another place, nothing typed: the places around here", { simple = true }, { "Choose a place", "Scarlet Monastery", "Where I stand", "Save" },
	function(g) g.click(sheetOf(g).where.buttons[2]) g.wait(1) end)
price("away", "a place saved where the driver does not stand", { dest = "Ratchet" }, { "Ratchet", "You're in %s, so riders see %s.", "Where I stand", "Save" })
price("bad", "a price nobody can read", {}, { "Type it like 1g, 1g 50s or 2g", "Save" }, function(g) g.c:type(sheetOf(g).price.edit, "abc", false) end)
price("low", "under the lowest fare", {}, { "Save" }, function(g) g.c:type(sheetOf(g).price.edit, "10s", false) end)
price("two", "crew at two places", { stations = { "Undercity", "Orgrimmar" } }, { "Each Warlock summons to where they stand", { "Right now: %s", part = true } })
price("hour", "in WUBER HOUR", { hour = true, price = 15000 }, { "Price and place", "Save" })
price("simple", "Simple", { simple = true }, { "Price and place", "Summon to", "Another place", "Others in %s ask %s to %s", "Save" })

local LOCKS = {
	{ key = "vex shade", name = "Vex Shade", app = true, shards = 14 },
	{ key = "constantinex winterbottom", name = "Constantinex Winterbottom", app = true, shards = 6, offer = "waiting" },
	{ key = "nyla dusk", name = "Nyla Dusk", app = false },
	{ key = "bram ash", name = "Bram Ash", app = true, shards = 0, offer = "no" },
}
local PICK = { "Pick summoners", "Done" }
add("pick_empty", "pick summoners: no Warlock yet", { sheet = "raidpick", me = "PRIEST" }, { "Pick summoners", "No Warlocks in your raid yet. Invite them, then tick who summons here.", "Done" })
add("pick_several", "pick summoners: two tick, one waits, one said no", { sheet = "raidpick", locks = LOCKS, order = true }, PICK)

local function menu(id, title, rider, data, shows, after)
	data.sheet, data.rider = "menu", rider
	add("menu_" .. id, title, data, shows or { "Take off the list", "Block..." }, after)
end
menu("lead", "a whisper", { state = "lead", msg = "summon please" }, { app = "ok", falselead = true }, { "Invite", "Send \"Get Wuber\"", "Take off the list" })
menu("ready", "in the group", { state = "joined", source = "wuber" }, { app = "live" }, { "Summon next", "Mark as paid", "Take off the list" })
menu("landed", "landed, wrongly invited", { state = "arrived", wuberRide = "r1" }, { oops = true }, { "Mark as paid", "Oops, wrong invite" })
menu("simple", "Simple", { state = "waiting" }, { simple = true }, { "Summon again", "Take off the list", "Block..." })
menu("raid", "a raider", { state = "waiting" }, { raid = true }, { "Raid summon · no charge", "Move to top", "Take off the list" })
menu("block", "the block step", { state = "arrived" }, {}, { { "Block %s?", part = true }, "They won't be served again", "Block" }, function(g)
	g.click(g.UI.drive.menu.items.block)
	g.wait(1)
end)

local function shares(n)
	local all = { { me = true, casts = 7, clicks = 2, share = 18200 }, { name = "Vex Shade", casts = 2, clicks = 7, share = 15400 },
		{ name = "Constantinex Winterbottom", casts = 0, clicks = 19, share = 14400 }, { name = "Ayla", casts = 1, clicks = 1, share = 2100 },
		{ name = "Bram Ash", casts = 1, clicks = 0, share = 900 }, { name = "Cora", casts = 0, clicks = 1, share = 400 } }
	for i = #all, n + 1, -1 do all[i] = nil end
	return all
end
local function shift(id, title, data, shows)
	data.sheet = "shift"
	add("shift_" .. id, title, data, shows or { "Shift complete", "this shift", "Nice", anywhere = true })
end
shift("alone", "a shift alone", { sum = { rides = 3, copper = 15000, tips = 0, open = 3600, at = 1 } }, { "Shift complete", "riders paid", "Nice" })
shift("best", "alone: the goal reached, the best night", { best = true, goal = 20000, sum = { rides = 12, copper = 85000, tips = 9500, open = 9000, bestHour = 20, bestCopper = 42000, at = 2 } },
	{ "New best night!", "Nice" })
shift("crew", "with a crew of three, in a group", { group = true, shares = 3, sum = { rides = 7, copper = 31000, tips = 1200, open = 7200, bestHour = 21, bestCopper = 18000, crewRides = 2, crewCopper = 17000, at = 3 } },
	{ "Fair split", "Post to party", "Nice" })
shift("full", "a full crew and every line", { group = true, fight = true, best = true, goal = 20000, shares = 6, sum = { rides = 17, copper = 41000, tips = 1200, open = 12600, bestHour = 21, bestCopper = 18000, crewRides = 5, crewCopper = 10400, at = 4 } },
	{ "New best night!", "Share after combat", "Nice" })
shift("simple", "Simple", { simple = true, sum = { rides = 1, copper = 5000, tips = 0, open = 1800, at = 5 } }, { "rider paid", "Nice" })

add("helper", "a clicker's end of shift", { sheet = "helpershift", helper = { clicks = 14, share = 12000 } }, { { "%d portals clicked this shift", part = true }, "This is a suggested split, not a promise of payment.", "Nice" })
add("note", "the Group Finder note", { sheet = "gflist" }, { "List me in the Group Finder" })
add("old_addon", "the old addon is still on", { retire = true }, { "Your old summoning addon is still on", "Switch it off and reload", "Later" })
add("old_addon_off", "the old addon went off", { retire = true }, { "Type /reload to finish" }, function(g)
	g.click(g.UI.drive.retire.go)
	g.wait(1)
end)

return {
	id = "sheets",
	title = "The driver's sheets",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/Sheets.lua" },
	parent = "window",
	words = { folded = 190, unfolded = 260 }, -- (the Drive tab stands behind them)
	data = function(g)
		local W, d = g.W, g.data
		local DR, D = W.Drive, W.Driver
		W.db.holdTip = true
		W.SetAdvanced(d.simple ~= true)
		local c = W.Char()
		c.price, c.dest = d.price or 12500, d.dest or ""
		if d.key then W.db.drive.button = { key = d.key } end
		W.DriverList.PriceRange = function(place) if place ~= "ea" then return 10000, 12500, 20000, 6 end end
		if d.stations then
			local list = {}
			for i, p in ipairs(d.stations) do list[i] = { place = p } end
			D.Stations = function() return list end
		end
		if d.hour then
			DR.WuberHourActive = function() return true end
			DR.EffectivePrice = function() return 6700 end
		end
		if d.sheet == "raidpick" then
			DR.RaidWarlocks = function() return d.locks or {} end
			if d.me then W.IsWarlock = function() return false end end
			if d.order then DR.Summoners = function() return { W.myKey, "vex shade" } end end
		end
		if d.rider then
			local r = { name = "Dan Rider", key = "dan rider", source = "whisper", at = g.env.GetTime() - 40, price = 5000, paid = 0, order = 1 }
			for k, v in pairs(d.rider) do r[k] = v end
			g.rider = r
			if d.raid then
				D.kit.RaidMode = function() return true end
				DR.RaidQueue = function() return { r } end
			end
			if d.app then DR.GetAppState = function() return d.app end end
			DR.CanFalseLead = function() return d.falselead == true end
			DR.CanOops = function() return d.oops == true end
		end
		if d.sum then
			D.lastShift = d.sum
			if d.shares then
				local rows = shares(d.shares)
				rows[1].key, rows[1].name = W.myKey, W.Me()
				d.sum.cut = { rows = rows, rule = "clicks", pct = 40 }
			end
			DR.IsBestNight = function() return d.best == true end
			if d.best then
				DR.RidersHelped = function() return 214 end
			end
			if d.goal then D.ShiftGoalText = function() return W.L["Goal reached"], true end end
			if d.group then W.InGroup = function() return true end end
			if d.fight then W.InCombat = function() return true end end
		end
		if d.helper then D.lastHelperShift = d.helper end
		if d.retire then
			DR.Lock = function() return "rr" end
			DR.db.imported = 1
			W.provider = { name = "RitualRides" }
			g.env.C_AddOns = g.env.C_AddOns or {}
			g.env.C_AddOns.DisableAddOn = function() end
		end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		if not g.data.retire then g.UI.ShowDrive("console") end
		g.wait(1)
		if g.rider and not g.data.raid then -- (nobody is in the group, so the queue would drop them)
			g.W.Drive.SyncRoster = function() end
			g.W.Drive.customers[g.rider.key] = g.rider
		end
		if g.data.sheet then g.W.Driver.ShowSheet(g.data.sheet, g.rider) end
		g.wait(1)
	end,
	frame = function(g)
		local ds = g.UI.drive
		if g.data.retire then return ds.retire end
		local s = g.data.sheet == "menu" and ds.menu or ds.screens[g.data.sheet] or g.W.Driver.ui.sheets[g.data.sheet]
		return s.frame.card
	end,
	states = states,
	allow = { -- (a row cut at the edge of a sheet that scrolls: tests/layout/allow.lua)
		{ kind = "under", state = "shift_crew,shift_full", words = { "Your business" }, reason = "a line of the dimmed page behind the card" },
		{ kind = "missing", state = "menu_lead", locale = "ptBR", key = "^\"Tirar da lista\" missing$", reason = "with the check's wider words the row lies under the edge; the sheet scrolls, and its foot says so" },
		{ kind = "missing", state = "menu_lead", locale = "koKR", key = "^\"목록에서 제외\" missing$", reason = "the longest menu, in Korean: the row lies under the edge, the sheet scrolls, and its foot says \"Scroll for more\"" },
	},
}
