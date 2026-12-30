-- A damaged or half-empty saved file: Wuber starts, says no error, keeps what is still good, and leaves a file the game can read again.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)
local ME = "anita lift"

local function good()
	local now = 1700000000
	local db = { theme = "night", scale = 1.1, coach = false, tipsOn = false, advanced = true, thankText = "Ta {driver}!", timeValue = 340000, bookMaxGold = 7,
		favs = { ["bob stone"] = true }, hidden = { ["vic stone"] = true }, watch = { Gadgetzan = true }, milestones = { first = now }, rides = {},
		chars = { [ME] = { price = 27500, dest = "Gadgetzan", wizard = true, service = "Lift and Sons", crew = { { name = "Bob Stone", role = "lock", app = true } } } },
		drive = { v = 1, publicV = 1, opts = { adEvery = 25, autoReply = false }, templates = { thanks = "Cheers, {name}!" },
			blocklist = { ["rude rider"] = { name = "Rude Rider", why = "rude", at = now } }, stats = { rides = 9, copper = 90000, tips = 100 },
			book = { ["ada rider"] = { name = "Ada Rider", note = "tips well", n = 3, at = now } },
			log = { v = 1, rides = { now .. ",10000,Ada Rider,Ratchet,t,10000,1" }, team = {}, asks = {}, open = {}, seen = {} } } }
	for i = 1, 5 do db.rides[i] = { at = now + i * 100, from = "Orgrimmar", dest = "Ratchet", driver = "Bob Stone", driverKey = "bob stone", price = 10000, paid = 10000 } end
	return db
end
-- what is still there of the rest: each a question and its answer, and the part of the file it hangs on
local KEPT = {
	{ "theme", function(W) return W.db.theme end, "night" }, { "thankText", function(W) return W.db.thankText end, "Ta {driver}!" },
	{ "bookMaxGold", function(W) return W.db.bookMaxGold end, 7 }, { "favs", function(W) return W.db.favs["bob stone"] end, true },
	{ "hidden", function(W) return W.db.hidden["vic stone"] end, true }, { "chars", function(W) return W.Char().price end, 27500 },
	{ "chars", function(W) return W.Char().service end, "Lift and Sons" }, { "drive.templates", function(W) return W.db.drive.templates.thanks end, "Cheers, {name}!" },
	{ "drive.opts", function(W) return W.db.drive.opts.adEvery end, 25 }, { "drive.blocklist", function(W) return #W.Drive.BlockedList() end, 1 },
	{ "drive.log", function(W) return W.Drive.LogTotals(0, "me").copper end, 10000 }, { "rides", function(W) return #W.db.rides end, 5 },
	{ "drive.stats", function(W) return W.db.drive.stats.copper end, 90000 },
}
local function at(db, path, v) -- sets one value of the file; "a.b.c"
	local t, last = db, nil
	for part in path:gmatch("[^.]+") do
		part = tonumber(part) or part
		if last ~= nil then t = t[last] end
		last = part
	end
	t[last] = v
end
local NONE = {}
local function starts(tag, db, broken)
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", shards = 20, saved = { Wuber = db }, savedAfterFiles = true, simple = true, allowMissing = true })
	T.settle(w)
	local W = c.W
	for _, k in ipairs(KEPT) do
		if not (broken[k[1]] or broken[k[1]:match("^[^.]+")]) then eq(k[2](W), k[3], tag .. ": " .. k[1] .. " is kept") end
	end
	W.UI.Toggle(true)
	for _, page in ipairs({ "home", "trips", "settings" }) do W.UI.Show(page) w:advance(0.6) end
	T.openDrive(c)
	for _, page in ipairs({ "console", "earnings", "customers", "crew", "messages", "blocked", "places" }) do W.UI.ShowDrive(page) w:advance(0.6) end
	w:advance(30)
	W.Stats() W.Drive.Customers() W.Drive.LogTotals(0, "crew") W.Drive.EarningsRecords("me") W.Drive.BlockedList()
	eq(#W.errorLog, 0, tag .. ": " .. tostring(W.errorLog[1] and (W.errorLog[1].where .. ": " .. W.errorLog[1].text)))
	local saved = w:logout(c)
	T.clean(w)
	return saved.Wuber
end

test("damaged 300: a whole file starts and keeps everything (the measure of the others)", function() starts("whole", good(), {}) end)

-- one part of the file is of the wrong kind, or gone; several in one start where they do not touch each other
local BAD = { ["gone"] = NONE, ["a word"] = "x", ["a number"] = 7, ["a switch"] = false, ["empty"] = {} }
local GROUPS = {
	{ "favs", "rides", "drive.opts", "drive.log", "totals" }, { "hidden", "chars", "drive.templates", "drive.blocklist", "milestones" },
	{ "drive", "watch", "toastAt", "directory" }, { "drive.stats", "drive.book", "drive.button", "drive.bell", "theme", "thankText", "scale", "pos" },
}
for kind, v in pairs(BAD) do
	test("damaged 300: parts that are " .. kind .. ": no error, and the rest is kept", function()
		for i, group in ipairs(GROUPS) do
			local db, broken = good(), {}
			for _, path in ipairs(group) do
				local x = v
				if v == NONE then x = nil elseif type(v) == "table" then x = {} end
				at(db, path, x)
				broken[path] = true
			end
			if broken.drive then for _, k in ipairs(KEPT) do if k[1]:find("^drive") then broken[k[1]] = true end end end
			starts(kind .. " " .. i, db, broken)
		end
	end)
end

test("damaged 300: entries inside a list that are none are passed over, the good ones stay", function()
	local db = good()
	table.insert(db.rides, 2, "x") table.insert(db.rides, 4, false) db.rides[#db.rides + 1] = {} db.rides[#db.rides + 1] = { at = "soon", dest = 5, price = "much", driver = {} }
	table.insert(db.drive.log.rides, 1, 5) table.insert(db.drive.log.rides, "a,b,c") table.insert(db.drive.log.rides, {}) db.drive.log.team[1] = false
	db.drive.log.open.x, db.drive.log.seen[5] = "y", {}
	db.drive.blocklist["other one"], db.drive.blocklist["third one"] = true, "x"
	db.drive.book["other one"], db.drive.book["third one"] = true, { n = "x", note = 5 }
	db.chars["other one"], db.chars["third one"] = "x", { price = "x", crew = "y" }
	db.chars[ME].crew = { "x", { name = 5 }, { name = "Bob Stone" }, false, { name = "Cleo Fair", role = "lock", app = true } }
	db.favs["other one"], db.watch["Nowhere At All"], db.milestones.nothing = 5, "x", "y"
	starts("entries", db, { rides = true, ["drive.blocklist"] = true })
end)

test("damaged 300: the file is no table at all, or an empty one: a fresh start without an error", function()
	local all = {}
	for _, k in ipairs(KEPT) do all[k[1]] = true end
	starts("empty", {}, all)
	starts("only one character", { chars = { [ME] = {} } }, all)
end)

test("saved file 300: a number the game could not read back is taken out at logout, and nothing else", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", shards = 20, saved = { Wuber = good() }, savedAfterFiles = true, simple = true })
	T.settle(w)
	local db, nan = c.W.db, math.huge - math.huge
	db.rides[2].price, db.drive.stats.tips, db.chars[ME].shiftEndsAt = nan, math.huge, -math.huge
	db.drive.log.open[math.huge] = 5
	db.loop = db.rides -- (the same table twice is no trouble)
	local saved = w:logout(c).Wuber
	local function bad(t, seen, path)
		if seen[t] then return end
		seen[t] = true
		for k, v in pairs(t) do
			ok(k ~= math.huge and not (type(v) == "number" and (v ~= v or v == math.huge or v == -math.huge)), "unreadable: " .. path .. "." .. tostring(k))
			if type(v) == "table" then bad(v, seen, path .. "." .. tostring(k)) end
		end
	end
	bad(saved, {}, "WuberDB")
	eq(saved.rides[2].dest, "Ratchet", "the rest of that trip stays")
	eq(#saved.rides, 5, "all trips stay")
	eq(saved.drive.stats.copper, 90000, "the driver's totals stay")
	eq(saved.chars[ME].price, 27500, "the price stays")
	T.clean(w)
	-- and it starts again with it
	starts("after it", Old.throughDisk(saved), {})
end)
