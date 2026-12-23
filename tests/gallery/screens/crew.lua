-- Driver: "Your crew" (UI/Driver/Crew.lua), one state for each thing it can say.
local Made = assert(loadfile("tests/v3_crew/scene.lua"))()
local function part(name) -- scrolls the page to one of its parts
	return function(g)
		local v = g.W.Driver.ui.subs.crew
		Made.reveal(g, v.column, name and v[name])
	end
end
local BEA, CAL, HAL = { "Bea Jones", "lock", { shards = 12 } }, { "Cal Brown", "helper" }, { "Hal Birch", "helper" }
local HEAD = "Your crew"
-- (the count of "2 clickers to go" is a plural, another word in Russian: crew_data_test asks for it)
local function captain(...) return { HEAD, "Warlocks cast and click; others click the portal. Each says yes once.", "In your crew", ... } end

return {
	id = "crew",
	title = "Your crew",
	side = "driver",
	class = "WARLOCK",
	files = { "UI/Driver/Crew.lua", "UI/Driver/Wizard.lua" },
	parent = "window",
	views = { "folded" },
	words = { folded = 110 },
	data = function(g)
		local d = g.data or {}
		local W, DR = g.W, g.W.Drive
		Made.set(g, d)
		W.db.driverbook = W.db.driverbook or {}
		DR.BookShareOn = function() return d.share == true end
		DR.BookOwn = function(k) return d.own ~= nil and k == Made.key(d.own) end
		if d.member then
			DR.IsCaptain, DR.Captain, DR.CaptainKey = function() return false end, function() return d.member end, function() return Made.key(d.member) end
		end
		if d.stations then DR.Stations = function() return d.stations end end
		if d.asking ~= nil then
			W.Clickers.Built, W.Clickers.CanAsk = function() return true end, function() return true end
			W.Clickers.Asking = function() return d.asking end
			W.Clickers.Offers = function() return d.clickers or {} end
		end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("crew")
	end,
	frame = function(g) return g.W.Driver.ui.subs.crew.frame end,
	states = {
		{ id = "alone", title = "a Warlock alone, who may ask for clickers", data = { asking = false }, after = part(),
			shows = captain("Just you", "You need two others in your group to click the portal before you can open.") },
		{ id = "alone_other", title = "another class, alone", data = { nolock = true }, after = part("wizard"), shows = captain("Just you", "Clicks the portal", "Run the setup again") },
		{ id = "short", title = "one of two there; asking, two offers heard", data = { crew = { BEA }, here = 2, asking = true,
			clickers = { { key = "dan pike", name = "Dan Pike", age = 20 }, { key = "eve moss", name = "Eve Moss", age = 60 } } }, after = part("clickers"),
			shows = { HEAD, "Bea Jones", "Remove" } },
		{ id = "asking", title = "asking for clickers: offers from players with long names", data = { crew = { BEA }, here = 2, asking = true,
			clickers = { { key = "christopherx abercrombiex", name = "Christopherx Abercrombiex", age = 20 }, { key = "constantinex winterbottom", name = "Constantinex Winterbottom", age = 60 },
				{ key = "ida reed", name = "Ida Reed", age = 90 } } }, after = part("clickers"),
			shows = { HEAD, "Ask for clickers", "Offers to click", "Constantinex Winterbottom", "wants to click", "Add to crew" } },
		{ id = "ready", title = "the crew is complete, notes are shared", data = { crew = { BEA, CAL, HAL }, share = true, own = "Bea Jones" },
			after = part(), shows = captain("Crew ready", "Bea Jones", "Cal Brown", "Remove", "my window") },
		{ id = "news", title = "every kind of news about a member", data = { here = 1, share = true, crew = {
			{ "Bea Jones", "lock", { silent = true, shards = 0 } }, { "Cal Brown", "helper", { here = false } }, { "Hal Birch", "helper", { offline = true } },
			{ "Wolfgangbert", "helper", { app = false } }, { "Ida Reed", "helper", { silent = true, here = false } } } }, after = part("members"),
			shows = { HEAD, "Bea Jones", { "not heard lately", part = true }, "not in your group", "offline", "no Wuber", "Remove" } },
		{ id = "others", title = "people in the group: not asked, waiting, no, no answer", data = { crew = { BEA }, here = 2,
			group = { { "Dan Pike", "WARLOCK" }, { "Eve Moss" }, { "Finn Oakley" }, { "Wolfgangbert" } }, offers = { ["Eve Moss"] = "sent", ["Finn Oakley"] = "no", Wolfgangbert = "noapp" } },
			after = part("adder"), shows = { HEAD, "In your group", "Dan Pike", "Add", "Ask again", "Add anyway", "No answer: %s may not have Wuber", "Waiting for %s to tap Yes", "%s said no" } },
		{ id = "stations", title = "stations: ready, a friend needed, away, off", data = { crew = { BEA, CAL, HAL }, stations = {
			{ place = "Orgrimmar", open = true, ready = true, summoners = { "bea jones" }, helpers = { "cal brown", "hal birch" } },
			{ place = "Light's Hope Chapel", open = true, ready = false, summoners = { "hal birch" }, helpers = { "cal brown" } },
			{ place = "Undercity", open = false, away = true, summoners = { "bea jones" }, helpers = {} },
			{ place = "Booty Bay", open = false, off = true, summoners = {}, helpers = {} } } }, after = part("stations"),
			shows = { HEAD, "Stations", "one price for all", "Orgrimmar", "Undercity", { " · riders bring a friend", part = true } } },
		{ id = "split", title = "Fair split by clicks (Advanced)", data = { crew = { BEA, CAL }, advanced = true }, after = part("split"),
			shows = { HEAD, "Fair split", "How the shift's gold is split", "By clicks", "Equal", "Casters' part", "40%" } },
		{ id = "equal", title = "Fair split, equal parts", data = function(g)
			g.W.Drive.SetOpt("cutRule", "equal")
			Made.set(g, { crew = { BEA, CAL, HAL }, advanced = true })
		end, after = part("wizard"), shows = { HEAD, "Fair split", "By clicks", "Equal", "Run the setup again" } },
		{ id = "member", title = "in somebody else's crew", data = { member = "Bea Jones", crew = { { "Bea Jones", "lock", { captain = true, shards = 7 } }, CAL } },
			shows = { HEAD, "You're in %s's crew: you get the call to click the portal, and their invites are accepted for you.", "Bea Jones", "Cal Brown", "Leave this crew" } },
		{ id = "leave", title = "Leave, asked once more", data = { member = "Bea Jones", crew = { { "Bea Jones", "lock", { captain = true } } } },
			after = function(g)
				-- (the question stands four seconds; the looks one after another take longer)
				local after = g.W.After
				g.W.After = function(secs, ...) if secs ~= 4 then return after(secs, ...) end end
				g.click(g.W.Driver.ui.subs.crew.leave)
				g.W.After = after
			end, shows = { HEAD, "Click again to leave" } },
	},
	allow = {
		{ kind = "clipped", state = "split", words = { "Crew ready" }, reason = "the heading at the upper edge of the page, which scrolls: the picture shows the split further down" },
	},
}
