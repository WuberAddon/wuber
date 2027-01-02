-- Driver: the riders in the Drive tab's queue (UI/Driver/Rows.lua). Every way a rider can stand, a few in each picture. The page
-- round them belongs to other files.
local NAMES = { "Dan Rider", "Eve Night", "Gus Hill", "Ivy Moss", "Cal Brown", "Zep Ash", "Kit Vale", "Ruth Oak" }
-- riders: the fields that are not the usual ones; engine: what the engine says of them (by key)
local function queue(riders, engine) return { riders = riders, engine = engine or {} } end
local function setup(g)
	local W, DR, riders, engine = g.W, g.W.Drive, g.data.riders, g.data.engine
	local t = g.env.GetTime()
	W.db.holdTip = true
	W.SetAdvanced(not engine.simple)
	W.Char().crew = { { name = "Mia Runner", role = "helper", app = false }, { name = "Nia Walker", role = "helper", app = false } }
	local list, by = {}, {}
	for i, o in ipairs(riders) do
		local c = { name = NAMES[i], state = "joined", source = "whisper", at = t - 40 * i, price = 5000, paid = 0, order = i }
		for k, v in pairs(o) do c[k] = v end
		if c.caster == "me" then c.caster = W.myKey end
		if c.since then c.endAt = t - c.since end
		c.key = c.name:lower()
		list[i], by[c.name], DR.customers[c.key] = c, c, c
		if c.helperOf then DR.units[c.key] = "party2" end
	end
	local function of(name) return by[name] or {} end
	DR.Sorted = function() return list end
	DR.SyncRoster = function() end -- (nobody of them is in a real group: they would be dropped, and nobody gives a dropped rider a ride)
	DR.LeftEarlyList = function() return {} end
	W.Driver.ReachFacts = function() return { open = false } end
	DR.GetAppState = function(c) return c.wuberAsk or "none" end
	DR.ManualReplyState = function(c) return c.replyIs, c.replyIs == "grey" and "You wrote to them already." or nil end
	DR.ReplyStatus = function(c) return c.told and "sent" or nil end
	DR.RideCount = function(name) return of(name).rides or 0 end
	DR.GuildHouseHint = function(c) return c.mate and W.L["Guildie: free with Wuber"] or nil end
	DR.SummonSeen = function(c) return c.seen, c.seen and t - 8 or nil end
	DR.BookEntry = function(name) return of(name).book end
	DR.GiftDue = function(c) if c.glows and not c.gifted then return c.glows, false end end
	W.Driver.CanAddRider = function(c) return c.helperOf ~= nil end
	DR.CanBeClicker = function(c) return c.source == "group" and not c.gifted end
	if engine.stations then W.Driver.Stations = function() return { { place = "Undercity" }, { place = "Light's Hope Chapel" } } end end
end

return {
	id = "queue",
	title = "Drive tab: the riders",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/Rows.lua" },
	parent = "window",
	words = { folded = 150, unfolded = 230 }, -- (the whole Drive tab stands round these rows)
	data = setup,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("console")
		g.wait(1)
		local v = g.W.Driver.ui.console
		for i = g.data.engine.to or 4, 1, -1 do -- (the player scrolls to the last of them, or to the one the picture is about)
			if v.rows[i] and v.rows[i]:IsShown() then g.c:scrollIntoView(v.rows[i]) break end
		end
		g.c:moveMouse(0, 0) -- (no tooltip over the picture)
		g.wait(1)
	end,
	frame = function(g) return g.W.Driver.ui.console end,
	states = {
		{ id = "asking", title = "riders who ask", shows = { { "Options", part = true } }, data = queue({
			{ state = "lead", msg = "any summons to loch modan?", source = "public", askedFor = "Loch Modan", replyIs = "live", wuberAsk = "ok" },
			{ state = "lead", wantsPrice = true, wuberAsk = "queued" },
			{ state = "lead", msg = "summon please", source = "whisper", told = true, replyIs = "grey" },
			{ state = "lead", busy = true },
		}) },
		{ id = "coming", title = "queued, invited, ready", shows = { { "invited", part = true }, { "Light's Hope Chapel", part = true } }, data = queue({
			{ state = "queued" },
			{ state = "invited", source = "wuber" },
			{ source = "wuber", station = "Light's Hope Chapel", rides = 2 },
			{ summonFailed = true, rides = 11 },
		}, { stations = true }) },
		{ id = "summon", title = "the summon itself", shows = { { "has the summon window", part = true } }, data = queue({
			{ state = "summoning", caster = "me", source = "wuber" },
			{ state = "waiting", since = 5 },
			{ state = "waiting", seen = "accepted" },
			{ state = "waiting", seen = "declined" },
		}) },
		{ id = "called_off", title = "called off with the summon box up, beside one who has it", shows = { { "Ride cancelled", part = true } }, data = queue({
			{ state = "waiting", since = 5, source = "wuber", cancelled = "app" },
			{ state = "waiting", since = 5 },
			{ state = "joined" },
		}) },
		{ id = "gift", title = "one worth a gift, one just given (Undo is still there), one whose gift is final, one like any other", shows = { { "ready to summon", part = true } }, data = queue({
			{ source = "wuber", glows = 12, rides = 12, station = "Light's Hope Chapel" },
			{ gifted = true, giftHeld = {}, price = 30000 },
			{ state = "arrived", gifted = true, price = 125000 },
			{ state = "arrived", price = 25000 },
		}, { stations = true }) },
		{ id = "gift_simple", title = "the same in Simple mode", views = { "folded" }, shows = { { "ready to summon", part = true } }, data = queue({
			{ source = "wuber", glows = 12, rides = 12 },
			{ gifted = true, giftHeld = {}, price = 30000 },
			{ state = "arrived", gifted = true, price = 125000 },
			{ state = "arrived", price = 25000 },
		}, { simple = true }) },
		{ id = "landed", title = "landed, owing and paid", shows = { { "landed", part = true } }, data = queue({
			{ state = "arrived", rides = 2, book = { note = "Always tips" } },
			{ state = "arrived", paid = 2000, price = 25000, book = { gift = 9 } },
			{ state = "arrived", baller = true, price = 125000 },
			{ state = "paid", paid = 5000 },
		}, { to = 1 }) },
		{ id = "over", title = "gifts, guests and done", shows = { { "Options", part = true } }, data = queue({
			{ state = "arrived", gifted = true },
			{ state = "arrived", gifted = true, guildHouse = true },
			{ state = "arrived", mate = true, rides = 3 },
			{ state = "joined", mate = true, source = "whisper" },
			{ state = "arrived", walked = true },
			{ state = "done", paid = 5000 },
			{ state = "done", refused = true, price = 0 },
		}) },
		{ id = "friend", title = "a friend who came along, a crew member who heard one", shows = { { "Add rider", part = true } }, data = queue({
			{ state = "lead", helperOf = "Eve Night", source = "group" },
			{ state = "lead", msg = "LF summon to Winterspring, can pay", source = "public", heardVia = "mia runner", replyIs = "live" },
			{ heardVia = "nia walker" },
		}, { to = 1 }) },
		{ id = "by_hand", title = "invited by hand and never asked for a ride, far and here, one with a friend's row, beside a rider who asked", shows = { { "Options", part = true } }, data = queue({
			{ source = "group" },
			{ state = "arrived", walked = true, source = "group" },
			{ state = "lead", helperOf = "Zep Ash", source = "group" },
			{ source = "whisper" },
		}) },
		{ id = "by_hand_simple", title = "the same in Simple mode, where riders go to two places", views = { "folded" }, shows = { { "Options", part = true } }, data = queue({
			{ source = "group", station = "Undercity" },
			{ state = "arrived", walked = true, source = "group", station = "Light's Hope Chapel" },
			{ state = "lead", helperOf = "Zep Ash", source = "group" },
			{ source = "whisper", station = "Undercity" },
		}, { simple = true, stations = true }) },
		{ id = "again", title = "seen before and no Wuber: the row grows by a line, and the next one starts under it", shows = { { "Options", part = true } }, data = queue({
			{ rides = 1, wuberAsk = "ok", price = 125000 },
			{ rides = 11, wuberAsk = "ok", station = "Light's Hope Chapel" },
			{ state = "lead", msg = "any summons to loch modan?", askedFor = "Loch Modan", rides = 2, wuberAsk = "ok", replyIs = "live" },
			{ rides = 3 },
		}, { stations = true, to = 2 }) },
		{ id = "simple", title = "Simple: no rides, no invite", views = { "folded" }, shows = { { "Options", part = true } }, data = queue({
			{ state = "lead", msg = "summon to Ratchet?", source = "public", wuberAsk = "ok", replyIs = "live", rides = 3 },
			{ rides = 3 },
		}, { simple = true }) },
		{ id = "long", title = "long names", shows = { { "Options", part = true } }, data = queue({
			{ name = "Wolfeschlegelst Hausen", state = "arrived", baller = true, price = 1255500 },
			{ name = "Éléonoregrande Ruiz", state = "lead", msg = "can somebody please summon me and my two friends to the Eastern Plaguelands, we pay well", source = "public", askedFor = "Eastern Plaguelands", replyIs = "live", wuberAsk = "ok", rides = 21 },
		}) },
	},
}
