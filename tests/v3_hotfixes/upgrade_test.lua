-- Updating to version 3 loses nothing. Each case plays a ride with a released Wuber (its own code, from its tag), fills its book, log, lists and
-- settings through that release's own functions, and hands the saved file to this tree: by /reload, where the game knows only the files it
-- started with, and by a fresh start. Then the two saved files are held side by side, value by value: whatever is gone or different and is not in
-- MEANT below is a fault. The windows are opened, a night goes by, and the file is held against the old one once more.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local DRIVER, RIDER, ALT = P.DRIVER, P.RIDER, "Moss Lift"
local key = P.key

-- the releases: the pack in tests/fixtures/reload, or the tag (the commit while 2.9.30 has no tag yet)
local FROM = { { "2.9.5" }, { "2.9.18", "v2.9.18" }, { "2.9.30", "v2.9.30", "7075c4a" } }

-- What version 3 changes on purpose: the path (a pattern) and why
local MEANT = {
	{ "^drive%.opts%.oneAtATime$", "group size: One at a time is Auto" }, { "^drive%.opts%.maxGroup$", "the same" },
	{ "^drive%.iou", "no rainchecks" }, { "^drive%.floorAt$", "no rainchecks" }, { "^rainchecks", "no rainchecks" }, { "^rcFailed", "no rainchecks" },
	{ "^coupons", "no coupons" }, { "^eatsCard$", "the card is no more" }, { "^nextStop$", "one switch for the suggestions" },
	{ "^simpleNote$", "nothing opens by itself" },
	{ "^chars%.[^.]+%.shiftMinutes$", "3.0.2: the shift timer is gone" },
	-- (the third value: only when the old file said just that)
	-- (stored for everybody: moves over once, never from "Off", and a later choice stays: tests/v3_remove_now/default_test.lua)
	{ "^drive%.opts%.kickNow$", "the old default, \"When full\", is \"At once\"", false },
	{ "^drive%.opts%.inviteCap$", "the old default, not a choice", 8 }, { "^chars%.[^.]+%.price$", "the lowest price is 1g", 5000 },
	{ "^chars%.[^.]+%.shut$", "\"I closed in this group\" ends with the group, in 2.9.30 too", true }, { "^hourLog%.%d+%.%a+$", "a count of this hour that went on" },
	-- what every login writes anew
	{ "^findLog", "a log of this login" }, { "^log%.", "a log of this login" }, { "^keepFree", "the clock of a /reload" }, { "^chanCycle", "the channels of this login" },
	{ "^toastAt", "when a line was last shown" }, { "^provenBuild", "learnt again" }, { "^blockedBuild", "learnt again" }, { "^seenDrivers", "who was heard just now" },
	{ "^directory", "who was heard just now" }, { "^newer", "a newer version than one's own" }, { "^bzBuckets", "the busy hours heard" },
	{ "^drive%.log%.open%.", "hours open" }, { "^drive%.log%.seen%.", "asks heard" }, { "^chars%.[^.]+%.queue", "the queue of a /reload" },
	{ "^ride%.", "the ride just ended" }, { "^ride$", "the ride just ended" }, { "^uiFlight", "a flight under way" }, { "^midFlight", "a flight under way" },
}
local function meant(path, was)
	for _, m in ipairs(MEANT) do if path:find(m[1]) and (m[3] == nil or m[3] == was) then return true end end
end
local wrong -- all that is gone or different in one test, said together at its end
local function show(v) return type(v) == "table" and "a table" or type(v) == "string" and ("%q"):format(v:sub(1, 60)) or tostring(v) end
-- every value of the old file that is gone or different in the new one (new fields are nobody's loss)
local function lost(old, new, path, out)
	for k, v in pairs(old) do
		local at = path == "" and tostring(k) or path .. "." .. tostring(k)
		local n = type(new) == "table" and new[k] or nil
		if type(new) == "table" and new[k] == false then n = false end
		if not meant(at, v) then
			if type(v) == "table" and type(n) == "table" then lost(v, n, at, out)
			elseif type(v) == "table" and next(v) == nil and n == nil then -- (an empty table holds nothing)
			elseif v ~= n then out[#out + 1] = at .. ": " .. show(v) .. " -> " .. show(n) end
		end
	end
	return out
end
local function nothingLost(old, new, tag)
	local out = lost(old, new, "", {})
	table.sort(out)
	for i = 1, math.min(#out, 40) do wrong[#wrong + 1] = tag .. ": " .. out[i] end
end

local function files(dir, known)
	local p = io.popen(package.config:sub(1, 1) == "\\" and ('dir /b /s /a-d "' .. dir:gsub("/", "\\") .. '"') or ('find "' .. dir .. '" -type f'))
	for line in p:read("*a"):gmatch("[^\r\n]+") do
		local rel = line:gsub("\\", "/"):lower():match("/wuber/(.+)$")
		if rel then known[(rel:gsub("^.*/wuber/", ""))] = true end
	end
	p:close()
	return known
end
local dirs = {}
local function released(c)
	if dirs[c[1]] then return dirs[c[1]] end
	local r = {}
	if not c[2] then
		local o = Old.get(c[1])
		r.dir, r.known = o.dir, o.known
	else
		local why
		for i = 2, #c do if not r.dir then r.dir, why = release(c[i]) end end
		if not r.dir then return nil, why end
		r.known = files(r.dir, {})
	end
	dirs[c[1]] = r
	return r
end

-- a full life of a player of that release: what they set, wrote, earned and rode
local SAY = { thanks = "Cheers from me, {name}!", greet = "Hop in, I am Anita", advert = "Wuber to {dest}, {price}, whisper me" }
local OPTS = { adEvery = 25, inviteCap = 10, inviteTimeout = 60, target = 250000, autoTrade = false, remindPay = false, lowShards = 5, shareNotes = false,
	mailWhisper = "wuber", watchChannels = "trade, world", autoReply = false, scrollHopFee = 12000, skipLowOffers = false }
local function fillDriver(w, d, DR, W)
	for k, v in pairs(OPTS) do DR.SetOpt(k, v) end
	for k, v in pairs(SAY) do ok(DR.SetTemplate(k, v), "setup: the words for " .. k) end
	DR.SetService("Lift and Sons")
	DR.Blacklist("Rude Rider", "rude in chat")
	DR.Blacklist("Skip Payer", DR.NONPAY_REASON .. " (1g)", false, nil, true)
	ok(DR.SetNote(RIDER, "tips well"), "setup: a note")
	DR.SetNote("Nora Note", "always late")
	local now, log, who = d.env.time(), W.db.drive.log, { "Ada", "Ben", "Cleo", "Dov", "Eli" }
	local real = table.remove(log.rides) -- (the ride played stays the newest line)
	ok(type(real) == "string", "setup: the ride played is in the log")
	for i = 400, 1, -1 do
		log.rides[#log.rides + 1] = ("%d,%d,%s Rider,Ratchet,t,%d,1"):format(now - i * 7200 - 86400, 10000 + i, who[i % 5 + 1], 10000)
		if i % 4 == 0 then log.team[#log.team + 1] = ("%d,%d,%s Rider,Bob Stone,Bob Stone"):format(now - i * 7300 - 86400, 9000 + i, who[i % 5 + 1]) end
	end
	log.rides[#log.rides + 1] = real
	local st = W.db.drive.stats
	st.rides, st.copper, st.tips = st.rides + 400, st.copper + 4080200, st.tips + 80200
	W.db.chars[key(ALT)] = { price = 27500, dest = "Gadgetzan", wizard = true, captain = "", service = "Moss Cabs", crew = { { name = "Bob Stone", role = "lock", app = true } },
		rank = { n = 321, seen = { ["ada rider"] = 20600 } } }
end
local function fillBoth(d, W, n)
	local db = W.db
	db.theme, db.minimapAngle, db.fx, db.glass, db.sound, db.mapPins, db.reduceMotion = "night", 77, "light", 33, false, false, true
	db.pos = { "TOPLEFT", "TOPLEFT", 210, -140 }
	db.scale, db.thankText, db.timeValue, db.bookMaxGold, db.streamHide, db.updateNotes, db.xmasHat = 1.15, "Ta {driver}!", 340000, 7, true, false, false
	W.ToggleFav("bob stone") W.ToggleFav("cleo fair")
	W.HideDriver("vic stone", true)
	W.ToggleWatch("Gadgetzan")
	for i = n, 1, -1 do
		W.AddTrip({ at = d.env.time() - i * 5000, from = "Orgrimmar", dest = i % 3 == 0 and "Ratchet" or "Undercity", driver = "Bob Stone", driverKey = "bob stone",
			price = 10000 + i, paid = 10000 + i, saved = 600, stars = 5 })
	end
end

-- what the player reads of it, by that window's own functions
local function reads(c)
	local W, DR = c.W, c.W.Drive
	local out, ch = {}, W.Char()
	local s = W.Stats()
	out.price, out.service, out.dest, out.wizard, out.captain, out.crew = math.max(10000, ch.price), ch.service, ch.dest, ch.wizard, ch.captain, #ch.crew
	out.trips, out.spent = #W.db.rides, s and s.spent
	out.blocked = #DR.BlockedList()
	out.customers = #DR.Customers()
	for _, x in ipairs(DR.Customers()) do if x.key == key(RIDER) then out.note = x.note end end
	for _, scope in ipairs({ "me", "crew" }) do
		local e = DR.LogTotals(0, scope)
		out["earned " .. scope], out["rides " .. scope], out["tips " .. scope] = e.copper, e.rides, e.tips
	end
	for kind, words in pairs(SAY) do out["words " .. kind] = DR.Template and DR.Template(kind) or W.db.drive.templates[kind] end
	out.bob, out.vic = W.db.favs["bob stone"], W.db.hidden["vic stone"]
	return out
end
local function same(before, after, tag)
	for k, v in pairs(before) do if after[k] ~= v then wrong[#wrong + 1] = tag .. ": the player reads " .. k .. ": " .. show(v) .. " -> " .. show(after[k]) end end
end

-- every page a player opens after an update
local function look(w, c)
	local UI = c.W.UI
	if not UI.IsShown() then UI.Toggle(true) end
	w:advance(1)
	for _, page in ipairs({ "home", "trips", "settings" }) do UI.Show(page) w:advance(0.7) end
	T.openDrive(c)
	for _, page in ipairs({ "console", "earnings", "customers", "crew", "messages", "blocked", "places" }) do UI.ShowDrive(page) w:advance(0.7) end
	UI.Toggle(false)
	w:advance(1)
end

local function played(rel)
	local w = T.newWorld()
	local function add(name, o)
		o.addonDirs, o.knownFiles, o.savedAfterFiles, o.simple, o.allowMissing = { Wuber = rel.dir }, { Wuber = rel.known }, true, true, true
		return w:addClient(name, o)
	end
	local d = add(DRIVER, { spot = P.SPOT, class = "WARLOCK", shards = 20 })
	d.clickers = { P.CLICK1, P.CLICK2 }
	for _, n in ipairs(d.clickers) do w:addBot(n, { spot = P.SPOT, class = "MAGE" }) end
	local r = add(RIDER, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
	for _, c in ipairs({ d, r }) do c.W.db.coach, c.W.Char().frontDoor = true, true end
	d.W.Char().wizard, r.W.Char().wizard = true, true
	r.W.db.thankWhisper = false -- (for this ride only: the fake game knows the thank-you's sender by this tree's folder, not the old release's)
	T.settle(w)
	d.W.Drive.SetPrice(16500)
	P.open(w, d)
	P.knows(w, r, DRIVER)
	r.W.RequestRide(key(DRIVER))
	P.reach(w, r, "ingroup")
	P.cast(w, d, RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	P.pay(w, d, r, 16500)
	eq(#d.W.db.drive.log.rides, 1, "setup: one ride in the driver's log")
	eq(#r.W.db.rides, 1, "setup: one trip")
	d.W.Drive.SetOpen(false)
	P.over(w, d, r)
	fillDriver(w, d, d.W.Drive, d.W)
	fillBoth(d, d.W, 3)
	fillBoth(r, r.W, 120)
	r.W.db.thankWhisper = true
	eq(#w.violations, 0, "setup: the old ride")
	w:advance(2)
	return w, d, r
end
local function update(w, c, how)
	local name = c.player.name
	if how == "reload" then
		return w:reload(c, { addonDirs = { Wuber = H.ADDONS.Wuber }, knownFiles = c.knownFiles, savedAfterFiles = true, throughDisk = Old.throughDisk, simple = true })
	end
	local p = c.player
	local o = { spot = p.zone == "Orgrimmar" and "Orgrimmar" or P.SPOT, class = p.class, shards = 20, savedAfterFiles = true, simple = true }
	o.saved = { Wuber = Old.throughDisk(w:logout(c).Wuber) }
	w:advance(5)
	return w:addClient(name, o)
end

for _, from in ipairs(FROM) do
	for _, how in ipairs({ "reload", "start" }) do
		test("upgrade 300: from " .. from[1] .. " by " .. (how == "reload" and "/reload with the old file list" or "a fresh start") .. ": nothing a player saved is lost", function()
			local rel, why = released(from)
			if not rel then print("SKIP upgrade 300: " .. tostring(why)) return end
			wrong = {}
			local w, d, r = played(rel)
			for _, c in ipairs({ d, r }) do
				local name = c.player.name
				local tag = from[1] .. ", " .. how .. ", " .. name
				eq(c.W.VERSION:match("^[%d.]+"), from[1], tag .. ": setup: the old Wuber")
				local before = reads(c)
				ok(before.trips >= 3 and (name ~= DRIVER or before.customers >= 5 and before.blocked >= 1), tag .. ": setup: something to lose: " .. before.trips .. ", " .. before.customers .. ", " .. before.blocked)
				c:fire("PLAYER_LOGOUT")
				local file = Old.throughDisk(c.env.WuberDB)
				c = update(w, c, how)
				w:advance(20)
				same(before, reads(c), tag)
				nothingLost(file, c.W.db, tag .. ", after the login")
				look(w, c)
				P.idle(w, 600)
				same(before, reads(c), tag .. ", ten minutes on")
				for _, e in ipairs(c.W.errorLog) do wrong[#wrong + 1] = tag .. ": an error in " .. tostring(e.where) .. ": " .. tostring(e.text) end
				-- and out and in once more
				c = update(w, c, "start")
				w:advance(20)
				same(before, reads(c), tag .. ", the next login")
				nothingLost(file, c.W.db, tag .. ", the next login")
				for _, e in ipairs(c.W.errorLog) do wrong[#wrong + 1] = tag .. ": an error in " .. tostring(e.where) .. ": " .. tostring(e.text) end
			end
			eq(#wrong, 0, "lost or changed:\n" .. table.concat(wrong, "\n"))
			T.clean(w)
		end)
	end
end
