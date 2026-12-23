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
	DR.LeftEarlyList = function() return {} end
	W.Driver.ReachFacts = function() return { open = false } end
	DR.GetAppState = function(c) return c.wuberAsk or "none" end
	DR.ManualReplyState = function(c) return c.replyIs, c.replyIs == "grey" and "You wrote to them already." or nil end
	DR.ReplyStatus = function(c) return c.told and "sent" or nil end
	DR.RideCount = function(name) return of(name).rides or 0 end
	DR.SummonSeen = function(c) return c.seen, c.seen and t - 8 or nil end
	DR.BookEntry = function(name) return of(name).book end
	W.Driver.CanAddRider = function(c) return c.helperOf ~= nil end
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
		{ id = "coming", title = "queued, invited, ready", shows = { { "ready to summon", part = true } }, data = queue({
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
		{ id = "landed", title = "landed, owing and paid", shows = { { "landed", part = true } }, data = queue({
			{ state = "arrived", rides = 2, book = { note = "Always tips" } },
			{ state = "arrived", paid = 2000, price = 25000, book = { gift = 9 } },
			{ state = "arrived", baller = true, price = 125000 },
			{ state = "paid", paid = 5000, coupon = "redeemed" },
		}, { to = 1 }) },
		{ id = "over", title = "gifts, guests and done", shows = { { "Options", part = true } }, data = queue({
			{ state = "arrived", gifted = true },
			{ state = "arrived", gifted = true, guildHouse = true },
			{ state = "arrived", walked = true },
			{ state = "done", paid = 5000 },
		}) },
		{ id = "friend", title = "a friend who came along, a crew member who heard one", shows = { { "Add rider", part = true } }, data = queue({
			{ state = "lead", helperOf = "Eve Night", source = "group" },
			{ state = "lead", msg = "LF summon to Winterspring, can pay", source = "public", heardVia = "mia runner", replyIs = "live" },
			{ heardVia = "nia walker", coupon = "available" },
		}, { to = 1 }) },
		{ id = "simple", title = "Simple: no rides, no invite", views = { "folded" }, shows = { { "Options", part = true } }, data = queue({
			{ state = "lead", msg = "summon to Ratchet?", source = "public", wuberAsk = "ok", replyIs = "live", rides = 3 },
			{ rides = 3 },
		}, { simple = true }) },
		{ id = "long", title = "long names", shows = { { "Options", part = true } }, data = queue({
			{ name = "Wolfeschlegelst Hausen", state = "arrived", baller = true, price = 1255500 },
			{ name = "Éléonoregrande Ruiz", state = "lead", msg = "can somebody please summon me and my two friends to the Eastern Plaguelands, we pay well", source = "public", askedFor = "Eastern Plaguelands", replyIs = "live", wuberAsk = "ok", rides = 21 },
		}) },
	},
	allow = {
		{ kind = "tofu", state = "long", locale = "zhCN", key = "^tofu .* É[^ ]* Fonts", reason = "a name as European realms have them, for its length: no character on a Chinese realm is called so" },
	},
}
