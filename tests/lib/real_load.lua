-- tests/lib/real_load.lua: the real-load scene. One founder's driver on the code under test, open on a realm as a real one
-- was on the evening of 11 December 2026, and the same figures a recording of that evening gave, side by side.
--
-- local RealLoad = dofile(dir .. "/lib/real_load.lua")(H, Swarm)      (H = tests/harness.lua's table, Swarm = lib/swarm.lua)
--   RealLoad.run(o)        plays the scene and returns its figures (a plain table) and the world
--   RealLoad.compare(M)    the figures next to the real ones: rows { id, what, real, sim, ok } (ok: within RealLoad.TOLERANCE
--                          of the real range; nil where the recording has no such figure)
--   RealLoad.markdown(rows, label)   the rows as a Markdown table
--   RealLoad.release(repo, tag)      the Core and Net files of a released version, extracted once into the system's temporary
--                          folder (a folder named after the tag and its commit, kept and used again), or nil and why
-- tools/real-load.lua is its command line; tests/net/real_load_test.lua keeps it calibrated.
--
-- WHAT WAS RECORDED (counts only; no names are kept anywhere): a founder's Warlock on 2.6.4, open for the last 60 minutes of
-- an 85.8-minute login, with three more founder characters online on 2.6.4 (two with the window closed, one looking for
-- rides). Around them: about 330 clients of older versions (2.6.3 mostly; 2.6.1 and 2.5.3 seen), 3 to 7 open drivers.
-- Every figure of RealLoad.REAL comes from that recording; where two recorded windows differ both ends are given.
--
-- WHAT THE SCENE IS: every client is the real network code (light clients, as the swarm's); the old clients load the released
-- code of their version from its own folder. Nothing in it is scripted traffic: the questions, names and flight prices that
-- land on the driver are what those releases send by themselves in such a realm. The knobs (RealLoad.KNOBS) say who is there
-- and what they remember; each has its reason beside it.
return function(H, Swarm)
local RL = {}
local floor = math.floor

RL.TOLERANCE = 0.20 -- a simulated figure is "the same" within a fifth of the real range

---------------------------------------------------------------------------
-- The real figures (11-12 December 2026)
---------------------------------------------------------------------------
-- Per minute figures are medians of the recorded minutes unless they say otherwise. lo / hi: the two recorded windows of the
-- driver (12.4 minutes at 21:22 and 18.1 minutes at 23:21), or the two closed characters; one number where there is one.
RL.OPEN_SHARE = 60.0 / 85.77 -- of her login the driver was open this share (her console's records start 60 minutes before the logout)
RL.REAL = {
	-- the driver while open
	{ id = "in", what = "driver: whispers heard a minute", lo = 108, hi = 113 },
	{ id = "inQ", what = "driver: questions (Q) heard a minute", lo = 44, hi = 46 },
	{ id = "inK", what = "driver: names for peers (K) heard a minute", lo = 23, hi = 25 },
	{ id = "inF", what = "driver: flight prices (F) heard a minute", lo = 36, hi = 54 },
	{ id = "senders", what = "driver: different players whispering her in 12.4 minutes", lo = 328, hi = 420, note = "328 named ones and 246 more whispers whose sender the recorder had no room to name" },
	{ id = "qGap", what = "driver: seconds between two questions of the same player (median)", lo = 300, hi = 301 },
	{ id = "kNames", what = "driver: names in one K (median)", lo = 5, hi = 6 },
	{ id = "kAged", what = "driver: share of those names that are 'seen N minutes ago' names", share = true, lo = 0.63, hi = 0.79 },
	{ id = "chanYes", what = "driver: share of the questions from players who hear the channel", share = true, lo = 0.08, hi = 0.36 },
	-- her whole login (the addon's own counters at logout): 3,774 sent, 4,749 dropped, in 85.77 minutes
	{ id = "sentLogin", what = "driver: messages that left a minute, over her login", lo = 44.0, hi = 44.0 },
	{ id = "dropLogin", what = "driver: messages her outbox dropped a minute, over her login", lo = 55.4, hi = 55.4 },
	{ id = "sentOpen", what = "driver: messages that left a minute while open (worked out)", lo = 58.6, hi = 60.0, note = "3,774 less 25.8 closed minutes at the 7 to 10 a closed character sends" },
	{ id = "dropOpen", what = "driver: messages dropped a minute while open (worked out)", lo = 79.2, hi = 79.2, note = "4,749 in the 60 open minutes; a closed character drops none" },
	{ id = "bounce", what = "driver: 'No player named' a minute (mean)", lo = 6.7, hi = 7.0 },
	-- the two closed founder characters and the looking one, all on 2.6.4
	{ id = "cIn", what = "closed character: whispers heard a minute", lo = 22, hi = 27 },
	{ id = "cInQ", what = "closed character: questions heard a minute", lo = 15, hi = 19 },
	{ id = "cInK", what = "closed character: names heard a minute", lo = 9, hi = 10 },
	{ id = "cSent", what = "closed character: messages that left a minute", lo = 10.0, hi = 10.6 },
	{ id = "cBounce", what = "closed character: 'No player named' a minute (mean)", lo = 4.2, hi = 5.1 },
	{ id = "rIn", what = "looking character: whispers heard a minute", lo = 23, hi = 28 },
	{ id = "rInQ", what = "looking character: questions heard a minute", lo = 13, hi = 17 },
	{ id = "rInK", what = "looking character: names heard a minute", lo = 8, hi = 10 },
	{ id = "rBounce", what = "looking character: 'No player named' a minute (mean)", lo = 5.6, hi = 7.2 },
	{ id = "rRepeat", what = "looking character: of those, on a name that had bounced before, a minute", lo = 0, hi = 0 },
	-- who was there
	{ id = "old263", what = "share of the other clients on 2.6.3", share = true, lo = 0.67, hi = 0.67, note = "4 of the 6 other players whose version a message told" },
	{ id = "drivers", what = "open drivers", lo = 3, hi = 7 },
	-- not in the recording (it holds what a character heard, and whole-login totals of what she sent)
	{ id = "unanswered", what = "driver: questions with no answer 30 s later" },
	{ id = "neverAnswered", what = "driver: askers who never got an answer" },
	{ id = "answerP90", what = "driver: seconds from question to answer (9 in 10 within)" },
	{ id = "late", what = "driver: share of the answers later than 10 s", share = true },
	{ id = "firstRow", what = "a player who logs in and looks: seconds to the first driver (median)", note = "three looks were timed: 0, 19 and 78 s" },
	{ id = "answerP99", what = "driver: seconds from question to answer (99 in 100 within)" },
	{ id = "sentK", what = "driver: names for peers (K) that left a minute" },
	{ id = "dropK", what = "driver: names for peers (K) given up a minute" },
	-- what the other clients show (read off their own driver lists every 5 s)
	{ id = "listedOurs", what = "other clients: share that list the driver, at any moment", share = true },
	{ id = "listedAll", what = "other clients: open drivers each lists, at any moment" },
	{ id = "lapseFirst", what = "clients of the first version of the mix: times an hour the driver drops off one's list" },
	{ id = "bounceAll", what = "every client: 'No player named' a minute, each" },
}

---------------------------------------------------------------------------
-- The knobs
---------------------------------------------------------------------------
RL.KNOBS = {
	-- THE SPEED MEASUREMENTS (RL.speedRealm sets them; all off here, so the calibrated scene above does not move)
	speed = false,       -- true: read every looking client's own list every second (M.speed)
	rideEvery = 0,       -- mean idle seconds of a driver before her next paid ride starts (0: no rides)
	rideLen = { 60, 120 }, -- seconds a ride lasts: a request waits (queue 1), she is busy, she is open again
	newDrivers = 0,      -- this many more open drivers on the code under test
	driversNoChannel = 0, -- 1: the other drivers hear nothing on the channel either
	-- driverVer = "2.6.4": the driver under test runs that release instead of the code under test
	-- lateDriver = version, openAt = second: one more driver of that version opens then
	-- closeAt = second: the first of the other drivers ends her shift then
	-- lookers = { { version, n }, ... }: measured riders who open the window on a fixed cycle
	lookerCycle = { 180, 540 }, -- open the first 180 of every 540 s, each looker a step later (6 minutes shut, so that a
	                     -- look mostly starts without the list of the one before: a shut client keeps a driver 150 s)
	burst = 0,           -- this many more riders on the code under test who all open within 10 s at burstAt (seconds)
	-- (in a mix, in drivers or in lookers the version "new" is the code under test)
	seed = 1,
	minutes = 30,        -- played in all
	warm = 10,           -- of which not counted
	loginOver = 600,     -- seconds over which the clients log in, evenly. Why 600: a closed client asks every 5 or 10 minutes
	                     -- and tells a peer names once in 10, each counted from its own login, so logins spread over one whole
	                     -- 10-minute cycle give every later minute the same share of every kind of round
	-- WHO IS THERE
	clients = 290,       -- other clients online. Why: 328 different players whispered the driver in 12.4 minutes and the same
	                     -- player asked again after 300 s (median), so nearly all who were there are in that count; with the
	                     -- 60 or so who log in during a run, 290 at a time gives the 44 to 46 questions a minute she heard
	mix = { { "2.6.3", 0.67 }, { "2.6.1", 0.17 }, { "2.5.3", 0.16 } },
	                     -- their versions. Why: of the 6 other players whose version a message told, 4 were on 2.6.3, one on
	                     -- 2.6.1 and one on 2.5.3. A thin sample (an estimate of "about 250 on 2.6.3" fits it too)
	drivers = { "2.6.3", "2.6.3", "2.5.3" },
	                     -- the other open drivers, by version (4 with ours). Why: 3 to 7 were open in any hour, and in the two
	                     -- recorded windows the driver heard 2 and 3 others (on 2.6.3 and 2.5.3); ours was the only one on 2.6.4.
	                     -- With more of them a K carries more live names than the 5 to 6 names (two in three "seen N minutes
	                     -- ago") of a real one
	driverPlaces = { "Thunder Bluff", "Undercity", "Blackrock Mountain" },
	                     -- where they stand (places the recording had a driver at)
	ownClosed = { "Farra Way", "Hayley Cab" }, -- founder characters on the code under test, window closed
	ownRider = "Wuber Rocks",                  -- a founder character on the code under test who looks 3 minutes in every 6
	                     -- Why: they were online that evening, and as founders every client's starter list asks them
	-- WHAT THEY HEAR
	noChannel = 0.75,    -- share of the other clients who cannot hear the hidden channel. Why: 64 to 92 in 100 questions
	                     -- came from players who said so
	ownWindow = false,   -- the two "closed" characters keep the Wuber window shut (true: open all the time; then they ask the names
	                     -- a K tells them, and bounce as the real ones did, but send twice what the real ones sent)
	ownChannel = false,  -- the characters on the code under test hear nothing on the channel. Why: the game refused all
	                     -- four the channel that evening (their sends came back with code 7)
	-- WHAT THEY REMEMBER
	knowDriver = 0.5,    -- share of the clients that hold a given open driver in their saved list at login (the others learn of
	                     -- her from a K, as in the game)
	favourite = 0.3,     -- share of the clients that have the driver under test as a favourite (a closed client asks a
	                     -- favourite every 5 minutes, another driver every 10). Why: the same player asked the real driver again
	                     -- after 300 s (median) and 603 s (9 in 10); without favourites the median is near 390 s
	gonePool = 200,      -- drivers of the last day who are not online now (their whispers bounce). The pool is not refilled, and a
	                     -- client asks a name that bounced once no more: the looking character's bounces are 9 a minute in the
	                     -- first 12 counted minutes and 6 over 20 (the real one: 5.6 to 7.2), so that figure is read at 30 minutes
	goneKnown = { 6, 12 }, -- how many of them each client saw in the last day. Why: 63 to 79 in 100 names of a real K were
	                     -- "seen N minutes ago" names, and a looking client met 80 different names that bounced in 14 minutes
	goneAge = { 600, 80000 }, -- seconds since each was seen
	ownGone = 50,        -- the same for the driver under test (the real one's saved list held 57 drivers) ...
	ownOthersGone = 0,   -- ... and for the other characters on the code under test. Why: none of the 129 names that bounced on
	                     -- the real looking character bounced twice, so they were names told in a K, not saved ones asked again
	ownDirectory = 0,    -- gone drivers in the founders' directory of each character on the code under test (a founder answers a
	                     -- question with names from it). 0: the recording does not say how many the real ones held, and the
	                     -- calibrated figures were made without. A what-if knob: the real driver's saved list held 57 drivers
	ownDirectoryAge = { 3600, 14 * 86400 }, -- seconds since each of those was heard
	noPrices = 0.25,     -- share of the clients that hold no flight price at all (they never send an F). Why: 12 to 27 in 100 real
	                     -- askers sent none. This knob sets the drops: a 2.6.4 driver offers a price back at every whisper of a
	                     -- player who ever sent her one, and with her outbox full each offer is counted as dropped (0.73 drops a
	                     -- whisper heard in the recording)
	prices = { 60, 110 }, -- flight prices each client holds. Why: a real F was 214 to 221 bytes (median): six prices, a full one
	-- WHAT THEY DO
	lookChance = 0.0025, -- every 5 s a closed client opens its window with this chance, for lookFor seconds (about once in
	lookFor = 180,       -- half an hour each)
	churnEvery = 20,     -- seconds: one client logs out without a word and a new one logs in and looks. Why: sessions of
	                     -- about 100 minutes; the names of those who left are what bounces first-hand
	riderCycle = { 180, 360 }, -- the looking character: window open the first 180 of every 360 s (20 and more looks an evening)
}

-- Not in the scene, and why it does not matter to the driver's outbox: the paid rides of that evening (5 in 18 minutes: a
-- dozen ride whispers), the crew's party messages (their own allowance, not the outbox), the refused channel sends themselves
-- (109 in 86 minutes; tests/net/channel_recover_265_test.lua plays that), combat (the recorder skips it, the addon does not).

---------------------------------------------------------------------------
-- A released version, for the old clients
---------------------------------------------------------------------------
local function sh(cmd)
	local f = io.popen(cmd .. " 2>&1")
	if not f then return nil end
	local out = f:read("*a")
	f:close()
	return out
end

local function exists(path)
	local f = io.open(path, "rb")
	if f then f:close() return true end
	return false
end

-- The Core and Net folders and the TOC of the release tagged tag (a light client loads nothing else), from the clone at
-- repo. They are extracted once into <temporary folder>/wuber-release-<tag>-<commit> and used again by every later run; the
-- folder is never changed after its "complete" mark is written. Returns the folder that holds Wuber.toc, or nil and why (no
-- git, or a clone without the tags, as the shallow checkouts of the hosted suite). must = true: a tag that is not here is fetched,
-- and it errors instead (tests/lib/oldcommit.lua): what a safety test asks for.
function RL.release(repo, tag, must)
	repo = repo:gsub("\\", "/")
	local rev = sh('git -C "' .. repo .. '" rev-parse --verify --quiet "' .. tag .. '^{commit}"')
	rev = rev and rev:match("^(%x%x%x%x%x%x%x+)%s*$")
	if must and not rev then rev = dofile((debug.getinfo(1, "S").source:gsub("^@", ""):gsub("real_load%.lua$", "")) .. "oldcommit.lua")(repo, tag) end
	if not rev then return nil, "no " .. tag .. " in this clone (no git, or a shallow checkout without tags)" end
	local tmp = os.getenv("WUBER_RELEASE_CACHE") or os.getenv("TMPDIR") or os.getenv("TEMP") or os.getenv("TMP") or "/tmp"
	tmp = tmp:gsub("\\", "/"):gsub("/+$", "")
	local dir = tmp .. "/wuber-release-" .. tag:gsub("[^%w%.%-]", "_") .. "-" .. rev:sub(1, 10)
	local mark = dir .. "/complete"
	if not exists(mark) then
		-- (Windows' own mkdir takes no -p and makes the folders on the way by itself)
		if package.config:sub(1, 1) == "\\" then sh('mkdir "' .. dir:gsub("/", "\\") .. '"') else sh('mkdir -p "' .. dir .. '"') end
		if not exists(dir .. "/Wuber/Wuber.toc") or not exists(mark) then
			sh('git -C "' .. repo .. '" archive ' .. rev .. ' Wuber/Wuber.toc Wuber/Core Wuber/Net | tar -x -C "' .. dir .. '"')
		end
		if not exists(dir .. "/Wuber/Wuber.toc") or not exists(dir .. "/Wuber/Core/Base.lua") then
			if must then error("could not extract " .. tag .. " into " .. dir, 0) end
			return nil, "could not extract " .. tag .. " into " .. dir
		end
		local f = io.open(mark, "wb")
		if f then f:write(rev, "\n") f:close() end
	end
	return dir .. "/Wuber"
end

---------------------------------------------------------------------------
-- The scene
---------------------------------------------------------------------------
local FIRST = { "Alda", "Bryn", "Cato", "Dara", "Edda", "Faro", "Gwen", "Holt", "Ilsa", "Joss", "Kell", "Lena", "Milo", "Nora", "Odo",
	"Pia", "Quin", "Rhea", "Sven", "Tess" }
local SUR = { "Ashby", "Birch", "Clay", "Dale", "Elm", "Frost", "Gorse", "Hart", "Ives", "Jude", "Kemp", "Lowe", "Mead", "Nash", "Oake",
	"Pike", "Quill", "Rowe", "Stone", "Thorn", "Vale", "Wynn", "Alder", "Brook", "Crane", "Dove", "Eddy", "Finch", "Grove", "Heath",
	"Isle", "Juno", "Kite", "Lark", "Moss", "Nettle", "Orchard", "Plum", "Reed", "Sage" }
local TOWNS = { "orgrimmar", "undercity", "thunder bluff", "crossroads", "camp mojache", "brackenwall village", "splintertree post",
	"sun rock retreat", "shadowprey village", "freewind post", "booty bay" }
RL.DRIVER = "Anita Lift" -- the driver under test: a founder's character, as the real one

local function stats(list)
	local n = #list
	if n == 0 then return { n = 0, median = 0, mean = 0, peak = 0, p90 = 0, p99 = 0 } end
	local v, sum = {}, 0
	for i = 1, n do v[i] = list[i] sum = sum + list[i] end
	table.sort(v)
	local function at(q) return v[math.max(1, math.min(n, math.ceil(n * q)))] end
	return { n = n, median = at(0.5), mean = sum / n, peak = v[n], p90 = at(0.9), p99 = at(0.99) }
end

-- o: any of RealLoad.KNOBS, and
--   testDir    the Wuber folder of the code under test (the driver and the three other founder characters) [this checkout's]
--   oldDirs    { ["2.6.3"] = <Wuber folder of that release>, ... }: the folders of the old clients' versions. A version of
--              the mix with no folder is played by the first version's code (M.folded says so)
--   progress   function(minute, of) called every 5 played minutes
--   fullDriver true: the driver under test loads the whole addon (the other characters stay light)
--   onReady, onCounted   function(ctx) called when the drivers have gone online and when the counted minutes begin;
--              ctx = { w, driver, own, drivers, warmEnd } is also the third value RealLoad.run returns
function RL.run(o)
	local p = {}
	for k, v in pairs(RL.KNOBS) do p[k] = v end
	for k, v in pairs(o or {}) do p[k] = v end
	local oldDirs = p.oldDirs or {}
	local firstVer = p.mix[1][1]
	if firstVer ~= "new" and not oldDirs[firstVer] then error("real load: no folder for the old clients' version " .. firstVer .. " (o.oldDirs)", 2) end
	local folded = {}
	local function dirOf(ver)
		if ver == "new" then return p.testDir end -- nil: this checkout's
		if oldDirs[ver] then return oldDirs[ver] end
		folded[ver] = true
		return oldDirs[firstVer]
	end

	local s = (floor(p.seed) * 7919 + 12345) % 2147483647
	if s == 0 then s = 1 end
	local function rnd() s = (s * 16807) % 2147483647 return s / 2147483647 end
	local function int(a, b) return a + floor(rnd() * (b - a + 1)) end
	local nameN = 0
	local function newName()
		local i = nameN
		nameN = nameN + 1
		return FIRST[i % #FIRST + 1] .. " " .. SUR[floor(i / #FIRST) % #SUR + 1] .. (i >= #FIRST * #SUR and ("a"):rep(floor(i / (#FIRST * #SUR))) or "")
	end

	local w = H.NewWorld({ realm = H.FOUNDER_REALM, seed = p.seed })
	Swarm.fastClock(w)
	local A = Swarm.account(w, {})
	local t0 = w.time
	local warmEnd = t0 + p.warm * 60
	A.warmEnd = warmEnd
	local mins = p.minutes - p.warm
	local function counted() return w.time >= warmEnd end
	local function minuteNow() return floor((w.time - warmEnd) / 60) end

	-- what a watched character hears and what bounces on her, by counted minute
	local function watch(c)
		local m = { c = c, mins = {}, senders = {}, senders12 = {}, lastQ = {}, qGaps = {}, kNames = {}, kNameN = 0, kAged = 0, qN = 0,
			chanYes = 0, bounceMins = {}, bounced = {}, bounceN = 0, reBounce = 0 }
		local realFire, realChat = c.fire, c.chatEvent
		c.fire = function(self, event, ...)
			if event == "CHAT_MSG_ADDON" and counted() then
				local prefix, text, chatType, sender = ...
				if prefix == "WUBER" and chatType == "WHISPER" and type(text) == "string" then
					local k = minuteNow()
					local b = m.mins[k]
					if not b then b = { all = 0 } m.mins[k] = b end
					local kind = text:match("^([^~]*)") or "?"
					b.all = b.all + 1
					b[kind] = (b[kind] or 0) + 1
					local from = type(sender) == "string" and (sender:match("^([^%-]+)") or sender) or "?"
					m.senders[from] = true
					if w.time - warmEnd <= 12.4 * 60 then m.senders12[from] = true end
					if kind == "Q" then
						m.qN = m.qN + 1
						if text:match("^Q~[^~]*~1") then m.chanYes = m.chanYes + 1 end
						local last = m.lastQ[from]
						if last then m.qGaps[#m.qGaps + 1] = w.time - last end
						m.lastQ[from] = w.time
					elseif kind == "K" then
						local i, n = 0, 0
						for f in (text .. "~"):gmatch("([^~]*)~") do
							i = i + 1
							if i > 2 and f ~= "" then
								n = n + 1
								if f:match(":%d+$") then m.kAged = m.kAged + 1 end
							end
						end
						m.kNames[#m.kNames + 1] = n
						m.kNameN = m.kNameN + n
					end
				end
			end
			return realFire(self, event, ...)
		end
		c.chatEvent = function(self, event, text, ...)
			if event == "CHAT_MSG_SYSTEM" and type(text) == "string" and text:find("^No player named") and counted() then
				local k = minuteNow()
				m.bounceMins[k] = (m.bounceMins[k] or 0) + 1
				m.bounceN = m.bounceN + 1
				local who = text:match("'([^']+)'") or "?"
				if m.bounced[who] then m.reBounce = m.reBounce + 1 end
				m.bounced[who] = true
			end
			return realChat(self, event, text, ...)
		end
		return m
	end

	local function seedFlights(c, n)
		local W = c.W
		if type(W.FlightMerge) ~= "function" then return end
		for _ = 1, n do
			local a, b = TOWNS[int(1, #TOWNS)], TOWNS[int(1, #TOWNS)]
			if a ~= b then pcall(W.FlightMerge, "H", a, b, int(50, 900), nil, c.env.time() - int(60, 86400), "p") end
		end
	end
	local function remember(c, name, ago)
		local db = c.W.db
		if not db then return end
		db.seenDrivers = db.seenDrivers or {}
		local key = c.W.Key(name)
		if key and not db.seenDrivers[key] then db.seenDrivers[key] = { name = name, addr = name, at = c.env.time() - ago } end
	end

	-- the characters on the code under test
	local testDirs = p.testDir and { Wuber = p.testDir } or nil
	-- (p.fullDriver: the whole addon, window and Drive mode too, as the game loads it; the figures above were calibrated
	-- with the light one, and tools/flood-cost.lua measures the whole one)
	local driverDirs = testDirs
	if p.driverVer then driverDirs = { Wuber = dirOf(p.driverVer) } end
	local driver = p.fullDriver and Swarm.addClient(w, RL.DRIVER, { class = "WARLOCK", spot = "Ratchet", addonDirs = driverDirs })
		or Swarm.addClient(w, RL.DRIVER, { light = true, driver = true, addonDirs = driverDirs })
	driver.swarmRole, driver.rlVersion = "driver", p.driverVer or "new"
	local own = { driver }
	local closedOwn = {}
	for i, name in ipairs(p.ownClosed or {}) do
		closedOwn[i] = Swarm.addClient(w, name, { light = true, addonDirs = testDirs })
		closedOwn[i].swarmRole = "closed"
		own[#own + 1] = closedOwn[i]
	end
	local rider = p.ownRider and Swarm.addClient(w, p.ownRider, { light = true, addonDirs = testDirs }) or nil
	if rider then
		rider.swarmRole = "rider"
		own[#own + 1] = rider
	end
	if not p.ownChannel then
		for i, c in ipairs(own) do w:splitChannel(c, "refused " .. i) end
	end
	local watched = { driver = watch(driver), closed = {}, rider = rider and watch(rider) or nil }
	for i, c in ipairs(closedOwn) do watched.closed[i] = watch(c) end

	-- the other drivers, each on its released version
	local drivers, versions = { driver }, {}
	for i, ver in ipairs(p.drivers or {}) do
		local c = Swarm.addClient(w, newName(), { light = true, driver = true, addonDirs = { Wuber = dirOf(ver) }, spot = p.driverPlaces[(i - 1) % #p.driverPlaces + 1] })
		c.swarmRole, c.rlVersion = "driver", ver
		drivers[#drivers + 1] = c
	end

	-- (speed scene) more open drivers on the code under test, and one who opens later
	local function addDriver(ver)
		local i = #drivers
		local c = Swarm.addClient(w, newName(), { light = true, driver = true, addonDirs = { Wuber = dirOf(ver) }, spot = p.driverPlaces[(i - 1) % #p.driverPlaces + 1] })
		c.swarmRole, c.rlVersion = "driver", ver
		drivers[#drivers + 1] = c
		return c
	end
	for _ = 1, p.newDrivers or 0 do addDriver("new") end
	local late = p.openAt and addDriver(p.lateDriver or "new") or nil
	if p.driversNoChannel == 1 then
		for i = 2, #drivers do w:splitChannel(drivers[i], "driver alone " .. i) end
	end
	if p.rideEvery and p.rideEvery > 0 then
		for _, c in ipairs(drivers) do
			local W, env = c.W, c.env
			W.SetLocalDriver(function()
				if W.Char().drive ~= true then return nil end
				local m = env.C_Map.GetBestMapForUnit("player")
				local pos = m and env.C_Map.GetPlayerMapPosition(m, "player")
				local sub = env.GetSubZoneText()
				return { dest = c.swarmDest or (sub ~= "" and sub) or env.GetZoneText(), mapID = m, x = pos and pos.x, y = pos and pos.y,
					price = W.Char().price or W.MIN_PRICE, service = W.Char().service or W.Me(), state = c.simState or "open", queue = c.simQueue or 0, team = 1, seats = 4 }
			end)
		end
	end

	-- the drivers of the last day who are not online
	local gone = {}
	for i = 1, p.gonePool do
		gone[i] = newName()
		w:addBot(gone[i]).online = false
	end
	local function rememberGone(c, n, lo, hi)
		if #gone == 0 then return end
		for _ = 1, n do remember(c, gone[int(1, #gone)], int(lo, hi)) end
	end
	local function seedDirectory(c, n)
		local db = c.W.db
		if not db or n <= 0 or #gone == 0 then return end
		db.directory = type(db.directory) == "table" and db.directory or {}
		for _ = 1, n do
			local name = gone[int(1, #gone)]
			local key = c.W.Key(name)
			local ago = int(p.ownDirectoryAge[1], p.ownDirectoryAge[2])
			if key and not db.directory[key] then db.directory[key] = { name = name, lastSeen = c.env.time() - ago } end
		end
	end
	for _, c in ipairs(own) do
		for i = 2, #drivers do
			if rnd() < p.knowDriver then remember(c, drivers[i].player.name, int(10, 3600)) end
		end
		rememberGone(c, c == driver and p.ownGone or p.ownOthersGone, p.goneAge[1], 14 * 86400)
		seedDirectory(c, p.ownDirectory or 0)
		seedFlights(c, int(p.prices[1], p.prices[2]))
	end

	-- the other clients
	local olds, windowUntil = {}, {}
	local function pickVersion()
		local x = rnd()
		for _, e in ipairs(p.mix) do
			x = x - e[2]
			if x < 0 then return e[1] end
		end
		return firstVer
	end
	local function addOld(want)
		local ver = want or pickVersion()
		local c = Swarm.addClient(w, newName(), { light = true, addonDirs = { Wuber = dirOf(ver) } })
		c.swarmRole, c.rlVersion = "closed", ver
		versions[tostring(c.W.VERSION)] = (versions[tostring(c.W.VERSION)] or 0) + 1
		if rnd() < p.noChannel then w:splitChannel(c, "alone " .. nameN) end
		for _, d in ipairs(drivers) do
			if rnd() < p.knowDriver then remember(c, d.player.name, int(10, 3600)) end
		end
		rememberGone(c, int(p.goneKnown[1], p.goneKnown[2]), p.goneAge[1], p.goneAge[2])
		if rnd() >= p.noPrices then seedFlights(c, int(p.prices[1], p.prices[2])) end
		if rnd() < p.favourite and type(c.W.ToggleFav) == "function" and not (c.W.IsFav and c.W.IsFav(c.W.Key(RL.DRIVER))) then pcall(c.W.ToggleFav, RL.DRIVER) end
		return c
	end
	local joinAt = {}
	for i = 1, p.clients do joinAt[i] = int(1, math.max(1, math.min(p.loginOver, p.minutes * 60 - 60))) end
	table.sort(joinAt)
	local joined = 0

	-- (speed scene) the measured lookers and the riders of the burst: they log in spread over the same time as the others
	local lookers, bursters, probes = {}, {}, {}
	for _, e in ipairs(p.lookers or {}) do
		for _ = 1, e[2] do probes[#probes + 1] = { ver = e[1], list = lookers } end
	end
	for _ = 1, p.burst or 0 do probes[#probes + 1] = { ver = "new", list = bursters } end
	for i, pr in ipairs(probes) do pr.at = 1 + floor((i - 1) * math.min(p.loginOver, p.warm * 60) * 0.8 / #probes) end
	local probeN = 0

	w:advance(15)
	if p.ownWindow then
		for _, c in ipairs(closedOwn) do Swarm.setWindow(c, true) end
	end
	for i, d in ipairs(drivers) do
		seedFlights(d, math.max(12, p.prices[2]))
		if d == late then -- she opens at openAt
		elseif d == driver and p.fullDriver then d.W.Driver.SetOnline(true) else d.W.SetDriving(true) end
	end
	w:advance(5)
	local ctx = { w = w, driver = driver, own = own, drivers = drivers, warmEnd = warmEnd }
	if p.onReady then p.onReady(ctx) end

	-- question to answer at the driver under test, read off every whisper that leaves
	local pendingQ, lastAnswer, answerSecs, askers = {}, {}, {}, {}
	-- (speed scene) what every looking client's own list shows, second by second. Samples are lists and counts only, so
	-- RL.speedMerge can add runs together
	local SP = { looks = {}, open = {}, close = {}, answer = { secs = {}, unanswered = 0, never = 0 },
		burst = { secs = {}, unanswered = 0, never = 0 }, driverSent = 0, driverSecs = 0, dropped = 0, minutes = 0, changes = 0 }
	local looking = {} -- name -> her look, while her window is open
	local byName, pend, answeredAt, askedBy = {}, {}, {}, {}
	for _, d in ipairs(drivers) do byName[d.player.name] = d end
	local s2 = (floor(p.seed) * 104729 + 777) % 2147483647
	if s2 == 0 then s2 = 1 end
	local function rnd2() s2 = (s2 * 16807) % 2147483647 return s2 / 2147483647 end
	local ANSWER = { D = true, X = true, Z = true, M = true, I = true }
	local burstNames = {}
	local function speedSent(from, to, kind, now)
		if kind == "Q" then
			local l = looking[from]
			if l then
				if now - l.at <= 10 then l.q10 = l.q10 + 1 else l.qLater = l.qLater + 1 end
			end
		end
		if byName[from] and from ~= RL.DRIVER and counted() then SP.driverSent = SP.driverSent + 1 end
		local d = byName[to]
		if kind == "Q" and d then
			local key = to .. "\1" .. from
			local la = answeredAt[key]
			if not pend[key] and not (la and now - la < 16) and d.W.Char().drive == true and now >= warmEnd then
				pend[key] = { at = now, burst = burstNames[from] }
				askedBy[key] = askedBy[key] or { first = now, answered = 0, burst = burstNames[from] }
			end
		elseif ANSWER[kind] and byName[from] then
			local key = from .. "\1" .. to
			answeredAt[key] = now
			local q = pend[key]
			if q then
				pend[key] = nil
				local t = q.burst and SP.burst or SP.answer
				t.secs[#t.secs + 1] = now - q.at
			end
			if askedBy[key] then askedBy[key].answered = askedBy[key].answered + 1 end
		end
	end

	local realSend = w.sendAddon
	function w.sendAddon(self, client, prefix, text, chatType, target)
		local res = realSend(self, client, prefix, text, chatType, target)
		if p.speed and prefix == "WUBER" and chatType == "WHISPER" and (res == 0 or res == nil) and type(target) == "string" then
			speedSent(client.player.name, target:match("^([^%-]+)") or target, text:match("^([^~]*)"), self.time)
		end
		if prefix == "WUBER" and chatType == "WHISPER" and (res == 0 or res == nil) and type(target) == "string" then
			local from = client.player.name
			local to = target:match("^([^%-]+)") or target
			local kind = text:match("^([^~]*)")
			if kind == "Q" and to == RL.DRIVER then
				local la = lastAnswer[from]
				-- a question inside the driver's "just told you" time (15 s) gets no second answer by design: not counted
				if not pendingQ[from] and not (la and self.time - la < 16) and driver.W.Char().drive == true then
					pendingQ[from] = self.time
					if counted() then
						local a = askers[from]
						if not a then a = { first = self.time, answered = 0 } askers[from] = a end
					end
				end
			elseif (kind == "D" or kind == "X") and from == RL.DRIVER then
				lastAnswer[to] = self.time
				local at = pendingQ[to]
				if at then
					pendingQ[to] = nil
					if at >= warmEnd then answerSecs[#answerSecs + 1] = self.time - at end
				end
				if askers[to] then askers[to].answered = askers[to].answered + 1 end
			end
		end
		return res
	end

	local base = {}
	local function snapshot()
		for _, c in ipairs(own) do
			local r = c.swarmRec
			local tot = {}
			for k, v in pairs(r and r.tot or {}) do tot[k] = v end
			local by = {}
			for k, v in pairs(c.W.net.droppedBy or {}) do by[k] = v end
			base[c] = { sent = c.W.net.sent, dropped = c.W.net.dropped, failed = c.W.net.failed, tot = tot, by = by }
		end
	end

	local function group(t, g)
		local x = t[g]
		if not x then x = {} t[g] = x end
		return x
	end
	local function lookStats(g)
		local x = SP.looks[g]
		if not x then x = { first = {}, all = {}, q10 = {}, full = 0, secs = 0, right = 0, rows = 0, qLater = 0, laterSecs = 0 } SP.looks[g] = x end
		return x
	end
	-- a look ends: the window shut, the client left, or the run is over
	local function endLook(name, l, now)
		looking[name] = nil
		if not l.counted or l.g == "burst" then return end
		local x, dur = lookStats(l.g), now - l.at
		-- (a look too short to tell is not counted against the list: 30 s for the first driver, 175 s for all)
		if l.first then x.first[#x.first + 1] = l.first elseif dur >= 30 then x.first[#x.first + 1] = 999 end
		if l.all then x.all[#x.all + 1] = l.all elseif dur >= 175 then x.all[#x.all + 1] = 999 end
		if dur >= 10 then
			x.q10[#x.q10 + 1] = l.q10
			x.qLater, x.laterSecs = x.qLater + l.qLater, x.laterSecs + dur - 10
		end
	end
	local events = {} -- the driver who opened or closed, and who was looking then
	local function rows(c, d) return c.W.drivers[c.W.Key(d.player.name)] end
	local function watchLook(c, g, now)
		local name, l = c.player.name, looking[c.player.name]
		if not c.swarmWindow then
			if l then endLook(name, l, now) end
			return
		end
		if not l then
			l = { c = c, g = g, at = now, q10 = 0, qLater = 0, counted = counted() }
			looking[name] = l
		end
		local open, have = 0, 0
		for _, d in ipairs(drivers) do
			if d.W.Char().drive == true then
				open = open + 1
				local row = rows(c, d)
				if row then
					have = have + 1
					if l.counted and g ~= "burst" then
						local x = lookStats(g)
						x.rows = x.rows + 1
						if row.state == (d.simState or "open") then x.right = x.right + 1 end
					end
				end
			end
		end
		if have > 0 and not l.first then l.first = now - l.at end
		if open > 0 and have == open and not l.all then l.all = now - l.at end
		if l.counted and g ~= "burst" then
			local x = lookStats(g)
			x.secs = x.secs + 1
			if have == open then x.full = x.full + 1 end
		end
	end
	local function watchEvents(now, ended)
		for _, e in ipairs(events) do
			for name, t in pairs(e.who) do
				local out = group(e.kind == "open" and SP.open or SP.close, t.g)
				local there = rows(t.c, e.d) ~= nil
				if there == (e.kind == "open") then
					out[#out + 1] = now - e.at
					e.who[name] = nil
				elseif not t.c.swarmWindow or ended or now - e.at >= 200 then
					if now - e.at >= 175 then out[#out + 1] = 999 end -- (a shorter watch cannot tell)
					e.who[name] = nil
				end
			end
		end
	end
	local function measured(fn)
		for _, c in ipairs(olds) do fn(c, c.rlVersion) end
		if rider then fn(rider, "new") end
		for _, c in ipairs(lookers) do fn(c, c.rlVersion) end
		for _, c in ipairs(bursters) do fn(c, "burst") end
	end
	local function speedSecond(sec)
		while probeN < #probes and probes[probeN + 1].at <= sec do
			probeN = probeN + 1
			local pr = probes[probeN]
			local c = addOld(pr.ver)
			pr.list[#pr.list + 1] = c
			if pr.list == bursters then burstNames[c.player.name] = true end
		end
		local ev = nil
		if late and sec == p.openAt then
			late.W.SetDriving(true)
			ev = { kind = "open", d = late }
		elseif p.closeAt and sec == p.closeAt and drivers[2] then
			drivers[2].W.SetDriving(false)
			ev = { kind = "close", d = drivers[2] }
		end
		-- the measured lookers: their cycle, and all of them looking when a driver opens or closes
		local on, cycle = p.lookerCycle[1], p.lookerCycle[2]
		for i, c in ipairs(lookers) do
			local want = (sec + floor((i - 1) * cycle / #lookers)) % cycle < on
			for _, at in ipairs({ p.openAt, p.closeAt }) do
				if sec >= at - 60 and sec <= at + 200 then want = true end
			end
			if (c.swarmWindow == true) ~= want then Swarm.setWindow(c, want) end
		end
		for i, c in ipairs(bursters) do
			local at = p.burstAt + (i - 1) % 10
			if sec == at then Swarm.setWindow(c, true) elseif sec == at + 180 then Swarm.setWindow(c, false) end
		end
		if p.rideEvery and p.rideEvery > 0 then
			for _, d in ipairs(drivers) do
				local r, changed = d.simRide, false
				if not r then
					if d.W.Char().drive == true and rnd2() < 1 / p.rideEvery then
						d.simRide = { at = w.time, len = p.rideLen[1] + floor(rnd2() * (p.rideLen[2] - p.rideLen[1] + 1)) }
						d.simQueue, changed = 1, true
					end
				elseif not r.busy and w.time - r.at >= 5 then
					r.busy, d.simState, d.simQueue, changed = true, "busy", 0, true
				elseif r.busy and w.time - r.at >= r.len then
					d.simRide, d.simState, changed = nil, "open", true
				end
				if changed and counted() then SP.changes = SP.changes + 1 end
			end
		end
		if ev then
			ev.at, ev.who = w.time, {}
			measured(function(c, g)
				-- (a closed driver can only leave a list she is on)
				if c.swarmWindow and g ~= "burst" and (ev.kind == "open" or rows(c, ev.d)) then
					ev.who[c.player.name] = { c = c, g = g }
					if windowUntil[c] then windowUntil[c] = math.max(windowUntil[c], w.time + 200) end
				end
			end)
			events[#events + 1] = ev
		end
		measured(function(c, g) watchLook(c, g, w.time) end)
		watchEvents(w.time)
		if counted() then
			for i = 2, #drivers do
				if drivers[i].W.Char().drive == true then SP.driverSecs = SP.driverSecs + 1 end
			end
		end
	end

	local freshWatch, firstRow, listed = {}, {}, { sum = 0, n = 0, ours = 0 }
	-- every 5 counted seconds, each other client's own list: does it show the driver under test, how many of the open drivers,
	-- and did the driver under test drop off it since the last look (by the client's version)
	local shows, lists = {}, {}
	local function look()
		for _, c in ipairs(olds) do
			local ver = c.rlVersion or "?"
			local b = lists[ver]
			if not b then
				b = { n = 0, ours = 0, sum = 0, lapses = 0 }
				lists[ver] = b
			end
			local n = 0
			for _, d in ipairs(drivers) do
				if c.W.drivers[c.W.Key(d.player.name)] then n = n + 1 end
			end
			local on = c.W.drivers[c.W.Key(RL.DRIVER)] ~= nil
			b.n, b.sum = b.n + 1, b.sum + n
			if on then b.ours = b.ours + 1 end
			if shows[c] and not on then b.lapses = b.lapses + 1 end
			shows[c] = on or nil
		end
	end
	local leftN = 0
	local snapped = false
	for sec = 1, p.minutes * 60 do
		w:advance(1)
		while joined < #joinAt and joinAt[joined + 1] <= sec do
			joined = joined + 1
			olds[#olds + 1] = addOld()
		end
		if not snapped and counted() then
			snapped = true
			snapshot()
			if p.onCounted then p.onCounted(ctx) end
		end
		if sec % 5 == 0 and counted() then look() end
		if sec % 5 == 0 then
			for _, c in ipairs(olds) do
				local u = windowUntil[c]
				if u and w.time >= u then
					windowUntil[c] = nil
					Swarm.setWindow(c, false)
				elseif not u and rnd() < p.lookChance then
					windowUntil[c] = w.time + p.lookFor
					Swarm.setWindow(c, true)
				end
			end
			if rider then Swarm.setWindow(rider, sec % p.riderCycle[2] < p.riderCycle[1]) end
		end
		-- one leaves without a word, one logs in and looks
		if p.churnEvery and p.churnEvery > 0 and counted() and sec % p.churnEvery == 0 and sec < p.minutes * 60 - 150 and #olds > 1 then
			local i = int(1, #olds)
			local out = olds[i]
			olds[i] = olds[#olds]
			olds[#olds] = nil
			windowUntil[out] = nil
			local l = looking[out.player.name]
			if l then endLook(out.player.name, l, w.time) end
			for _, e in ipairs(events) do e.who[out.player.name] = nil end
			Swarm.retire(A, out)
			w:closeClient(out, true)
			out.player.client = nil
			leftN = leftN + 1
			local c = addOld()
			olds[#olds + 1] = c
			windowUntil[c] = w.time + p.lookFor
			Swarm.setWindow(c, true)
			freshWatch[#freshWatch + 1] = { c = c, at = w.time }
		end
		for i = #freshWatch, 1, -1 do
			local f = freshWatch[i]
			local found = false
			for _, d in ipairs(drivers) do
				if f.c.W.drivers[f.c.W.Key(d.player.name)] then found = true break end
			end
			if found then
				firstRow[#firstRow + 1] = w.time - f.at
				table.remove(freshWatch, i)
			elseif w.time - f.at > 120 then
				firstRow[#firstRow + 1] = 999
				table.remove(freshWatch, i)
			end
		end
		-- once a counted minute: how many of the open drivers each other client lists, and whether it lists ours
		if sec % 60 == 0 and counted() then
			for _, c in ipairs(olds) do
				local n = 0
				for _, d in ipairs(drivers) do
					if c.W.drivers[c.W.Key(d.player.name)] then n = n + 1 end
				end
				listed.sum, listed.n = listed.sum + n, listed.n + 1
				if c.W.drivers[c.W.Key(RL.DRIVER)] then listed.ours = listed.ours + 1 end
			end
		end
		if p.speed then speedSecond(sec) end
		if p.progress and sec % 300 == 0 then p.progress(sec / 60, p.minutes) end
	end
	local endAt = w.time

	-- the figures
	local function series(m, key)
		local list = {}
		for k = 0, mins - 1 do list[#list + 1] = (m.mins[k] and m.mins[k][key]) or 0 end
		return stats(list)
	end
	local function bounceSeries(m)
		local list = {}
		for k = 0, mins - 1 do list[#list + 1] = m.bounceMins[k] or 0 end
		return stats(list)
	end
	local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
	local function figures(m)
		local c, b = m.c, base[m.c]
		local net, r = c.W.net, c.swarmRec
		local out = { inAll = series(m, "all"), inQ = series(m, "Q"), inK = series(m, "K"), inF = series(m, "F"), inD = series(m, "D"),
			bounce = bounceSeries(m), reBounce = m.reBounce, senders = count(m.senders), senders12 = mins >= 12.4 and count(m.senders12) or nil,
			sent = (net.sent - b.sent) / mins, dropped = (net.dropped - b.dropped) / mins, failed = net.failed - b.failed,
			qGap = stats(m.qGaps).median, kNames = stats(m.kNames).median, kAged = m.kNameN > 0 and m.kAged / m.kNameN or 0,
			chanYes = m.qN > 0 and m.chanYes / m.qN or 0, queue = c.W.QueueLength and c.W.QueueLength() or 0, sentBy = {}, droppedBy = nil }
		for key, v in pairs(r and r.tot or {}) do
			local kind = key:match("^s:([^:]*):W$")
			if kind then out.sentBy[kind] = (v - (b.tot[key] or 0)) / mins end
		end
		if type(net.droppedBy) == "table" then
			out.droppedBy = {}
			for k, v in pairs(net.droppedBy) do out.droppedBy[k] = (v - (b.by[k] or 0)) / mins end
		end
		return out
	end
	local function mean2(list, get)
		local sum = 0
		for _, x in ipairs(list) do sum = sum + get(x) end
		return #list > 0 and sum / #list or 0
	end

	local M = { seed = p.seed, minutes = mins, clients = p.clients, versions = versions, folded = folded, left = leftN,
		openDrivers = #drivers, errors = #w.errors, violations = #w.violations, firstErrors = {} }
	for i = 1, math.min(3, #w.errors) do M.firstErrors[i] = tostring(w.errors[i]):match("^[^\n]*") end
	M.driver = figures(watched.driver)
	local cf = {}
	for i, m in ipairs(watched.closed) do cf[i] = figures(m) end
	M.closedEach = cf
	M.closed = { inAll = mean2(cf, function(x) return x.inAll.median end), inQ = mean2(cf, function(x) return x.inQ.median end),
		inK = mean2(cf, function(x) return x.inK.median end), inF = mean2(cf, function(x) return x.inF.median end),
		sent = mean2(cf, function(x) return x.sent end), dropped = mean2(cf, function(x) return x.dropped end),
		bounce = mean2(cf, function(x) return x.bounce.mean end) }
	M.rider = watched.rider and figures(watched.rider) or nil
	-- the driver's login as the real one's: open RL.OPEN_SHARE of it, the rest as a closed character on the same code
	M.sentLogin = M.driver.sent * RL.OPEN_SHARE + M.closed.sent * (1 - RL.OPEN_SHARE)
	M.dropLogin = M.driver.dropped * RL.OPEN_SHARE + M.closed.dropped * (1 - RL.OPEN_SHARE)
	-- answers
	local un = 0
	for _, at in pairs(pendingQ) do
		if at >= warmEnd and endAt - at > 30 then un = un + 1 end
	end
	local never, askerN = 0, 0
	for _, a in pairs(askers) do
		if endAt - a.first > 30 then
			askerN = askerN + 1
			if a.answered == 0 then never = never + 1 end
		end
	end
	local late = 0
	for _, v in ipairs(answerSecs) do if v > 10 then late = late + 1 end end
	local as = stats(answerSecs)
	M.answer = { n = as.n, median = as.median, p90 = as.p90, p99 = as.p99, max = as.peak, late = as.n > 0 and late / as.n or 0, lateN = late,
		unanswered = un, askers = askerN, neverAnswered = never }
	local fr = stats(firstRow)
	local none = 0
	for _, v in ipairs(firstRow) do if v >= 999 then none = none + 1 end end
	M.fresh = { n = fr.n, median = fr.median, p90 = fr.p90, none = none }
	M.listed = { drivers = listed.n > 0 and listed.sum / listed.n or 0, ours = listed.n > 0 and listed.ours / listed.n or 0, by = {} }
	local all = { n = 0, ours = 0, sum = 0, lapses = 0 }
	for ver, b in pairs(lists) do
		-- (a look is 5 s of one client: lapses an hour of one client)
		M.listed.by[ver] = { ours = b.ours / b.n, drivers = b.sum / b.n, lapses = b.lapses / (b.n * 5 / 3600), looks = b.n }
		for k, v in pairs(b) do all[k] = all[k] + v end
	end
	if all.n > 0 then
		M.listed.oursNow, M.listed.driversNow, M.listed.lapses = all.ours / all.n, all.sum / all.n, all.lapses / (all.n * 5 / 3600)
	end
	-- every client's bounces a minute (the old clients too)
	local bn, cm = 0, 0
	for _, r in ipairs(A.recs) do
		for k, b in pairs(r.b) do
			if k >= p.warm then bn = bn + (b.bnc or 0) end
		end
	end
	M.bouncePerClientMinute = bn / math.max(1, (p.clients + #drivers + #own - 1) * mins)
	if p.speed then
		for name, l in pairs(looking) do endLook(name, l, endAt) end
		watchEvents(endAt, true)
		for _, q in pairs(pend) do
			local t = q.burst and SP.burst or SP.answer
			if endAt - q.at > 30 then t.unanswered = t.unanswered + 1 end
		end
		for _, a in pairs(askedBy) do
			local t = a.burst and SP.burst or SP.answer
			if endAt - a.first > 30 and a.answered == 0 then t.never = t.never + 1 end
		end
		SP.dropped, SP.minutes = M.driver.dropped * mins, mins
		M.speed = SP
	end
	local nOld, n263 = 0, 0
	for ver, n in pairs(versions) do
		nOld = nOld + n
		if ver == firstVer then n263 = n263 + n end
	end
	M.firstVersion, M.firstVersionShare = firstVer, nOld > 0 and n263 / nOld or 0
	return M, w, ctx
end

---------------------------------------------------------------------------
-- Side by side with the real figures
---------------------------------------------------------------------------
local GET = {
	["in"] = function(M) return M.driver.inAll.median end,
	inQ = function(M) return M.driver.inQ.median end,
	inK = function(M) return M.driver.inK.median end,
	inF = function(M) return M.driver.inF.median end,
	senders = function(M) return M.driver.senders12 end,
	qGap = function(M) return M.driver.qGap end,
	kNames = function(M) return M.driver.kNames end,
	kAged = function(M) return M.driver.kAged end,
	chanYes = function(M) return M.driver.chanYes end,
	sentLogin = function(M) return M.sentLogin end,
	dropLogin = function(M) return M.dropLogin end,
	sentOpen = function(M) return M.driver.sent end,
	dropOpen = function(M) return M.driver.dropped end,
	bounce = function(M) return M.driver.bounce.mean end,
	cIn = function(M) return M.closed.inAll end,
	cInQ = function(M) return M.closed.inQ end,
	cInK = function(M) return M.closed.inK end,
	cSent = function(M) return M.closed.sent end,
	cBounce = function(M) return M.closed.bounce end,
	rIn = function(M) return M.rider and M.rider.inAll.median end,
	rInQ = function(M) return M.rider and M.rider.inQ.median end,
	rInK = function(M) return M.rider and M.rider.inK.median end,
	rBounce = function(M) return M.rider and M.rider.bounce.mean end,
	rRepeat = function(M) return M.rider and M.rider.reBounce / M.minutes end,
	old263 = function(M) return M.firstVersionShare end,
	drivers = function(M) return M.openDrivers end,
	unanswered = function(M) return M.answer.unanswered end,
	neverAnswered = function(M) return M.answer.neverAnswered end,
	answerP90 = function(M) return M.answer.p90 end,
	late = function(M) return M.answer.late end,
	firstRow = function(M) return M.fresh.median end,
	answerP99 = function(M) return M.answer.p99 end,
	sentK = function(M) return M.driver.sentBy.K or 0 end,
	dropK = function(M) return M.driver.droppedBy and M.driver.droppedBy.K or 0 end,
	listedOurs = function(M) return M.listed.oursNow or 0 end,
	listedAll = function(M) return M.listed.driversNow or 0 end,
	lapseFirst = function(M)
		local b = M.listed.by[M.firstVersion]
		return b and b.lapses or 0
	end,
	bounceAll = function(M) return M.bouncePerClientMinute end,
}

-- The mean of the same figure over several runs (seeds): RealLoad.average({ M1, M2, ... }) gives a table RealLoad.compare reads.
function RL.average(list)
	local avg = { runs = #list, values = {} }
	for id, get in pairs(GET) do
		local sum, n = 0, 0
		for _, M in ipairs(list) do
			local v = get(M)
			if v then sum, n = sum + v, n + 1 end
		end
		if n > 0 then avg.values[id] = sum / n end
	end
	return avg
end

function RL.compare(M)
	local rows = {}
	for _, r in ipairs(RL.REAL) do
		local sim
		if M.values then sim = M.values[r.id] else sim = GET[r.id] and GET[r.id](M) end
		local ok
		if r.lo and sim then ok = sim >= r.lo * (1 - RL.TOLERANCE) and sim <= r.hi * (1 + RL.TOLERANCE) end
		rows[#rows + 1] = { id = r.id, what = r.what, lo = r.lo, hi = r.hi, sim = sim, ok = ok, note = r.note, share = r.share }
	end
	return rows
end

---------------------------------------------------------------------------
-- The speed measurements: how fast a rider sees the drivers, with and without the channel
---------------------------------------------------------------------------
RL.SPEED_SETS = { "T", "R", "U", "F", "F6", "M" }
RL.SPEED_REALM_WORDS = {
	T = "the in-game check of 12 December: 4 accounts and 6 older clients, a founder the only driver, just after a ride with her",
	R = "release evening: only our characters updated; the other drivers on 2.6.3, 2.6.3, 2.5.3",
	U = "two in three updated; drivers: ours and two updated, one on 2.5.3",
	F = "everyone updated, 4 drivers",
	F6 = "everyone updated, 6 drivers",
	M = "everyone updated except the drivers, all 4 on 2.6.4",
}
RL.SPEED_VERSIONS = { "2.6.4", "2.6.3", "2.6.1", "2.5.3" }

-- The options of RL.run for one realm. channel: true = everybody hears the channel (the reference), false = nobody does.
-- The measured lookers are a few extra riders of each version the realm can have (2.6.4 riders only in R and M).
function RL.speedRealm(realm, channel)
	local o = { speed = true, rideEvery = 126, openAt = 12 * 60, closeAt = 18 * 60, burst = 20, burstAt = 25 * 60,
		noChannel = channel and 0 or 1, ownChannel = channel and true or false, driversNoChannel = channel and 0 or 1 }
	local mix = { { "2.6.3", 0.67 }, { "2.6.1", 0.17 }, { "2.5.3", 0.16 } }
	if realm == "R" then
		o.mix, o.drivers, o.lateDriver = mix, { "2.6.3", "2.6.3", "2.5.3" }, "2.6.3"
		o.lookers = { { "new", 10 }, { "2.6.4", 4 }, { "2.6.3", 4 }, { "2.6.1", 3 }, { "2.5.3", 3 } }
	elseif realm == "U" then
		o.mix = { { "new", 0.67 }, { "2.6.1", 0.17 }, { "2.5.3", 0.16 } }
		o.drivers, o.lateDriver = { "new", "new", "2.5.3" }, "new"
		o.lookers = { { "new", 10 }, { "2.6.1", 3 }, { "2.5.3", 3 } }
	elseif realm == "F" or realm == "F6" then
		o.mix, o.drivers, o.lateDriver = { { "new", 1 } }, { "new", "new", "new" }, "new"
		o.lookers = { { "new", 10 } }
		if realm == "F6" then o.newDrivers = 2 end
	elseif realm == "M" then
		o.mix, o.drivers, o.lateDriver, o.driverVer = { { "new", 1 } }, { "2.6.4", "2.6.4", "2.6.4" }, "2.6.4", "2.6.4"
		o.lookers = { { "new", 10 }, { "2.6.4", 4 } }
	else
		error("real load: no realm " .. tostring(realm), 2)
	end
	return o
end

-- THE STEPS SCENE (realm T): the in-game check of 12 December 2026 that the busy evening does not show. Few players, a
-- founder the only open driver, four accounts, nobody on the channel, a few clients of older releases. A founder rider
-- books her, is served, she reports it done, the rider closes the ride's card and opens Wuber again to look for the next
-- ride. In game the driver then answered that rider nothing for 10 minutes and the rider listed nobody.
-- o: seed, testDir, oldDirs (a version with no folder plays with the code under test), channel (true: all hear it)
-- Returns { speed = { steps = { again = { s }, blind = { s }, booked = n } }, errors, violations, firstErrors }:
--   again  seconds from that look to an answer of hers reaching the rider (999: none in 13 minutes)
--   blind  seconds of those 13 minutes in which the rider, window open, had no driver on the list
--   booked 1 when the ride went through the real request and accept
function RL.stepsScene(o)
	local w = H.NewWorld({ realm = H.FOUNDER_REALM, seed = o.seed or 1 })
	Swarm.fastClock(w)
	local dirs = o.testDir and { Wuber = o.testDir } or nil
	local function add(name, extra)
		local c = Swarm.addClient(w, name, extra)
		if not o.channel then w:splitChannel(c, "alone " .. name) end
		return c
	end
	local d = add(RL.DRIVER, { light = true, driver = true, addonDirs = dirs })
	local r = add("Wuber Rocks", { light = true, addonDirs = dirs })
	add("Farra Way", { light = true, addonDirs = dirs })
	add("Hayley Cab", { light = true, addonDirs = dirs })
	for i, ver in ipairs({ "2.6.3", "2.6.3", "2.6.3", "2.6.3", "2.6.1", "2.5.3" }) do
		local old = o.oldDirs and o.oldDirs[ver]
		add(FIRST[i] .. " " .. SUR[i], { light = true, addonDirs = old and { Wuber = old } or dirs })
	end
	local answered
	local realSend = w.sendAddon
	function w.sendAddon(self, client, prefix, text, chatType, target)
		local res = realSend(self, client, prefix, text, chatType, target)
		if answered == false and client == d and prefix == "WUBER" and chatType == "WHISPER" and (res == 0 or res == nil)
			and tostring(target):match("^([^%-]+)") == "Wuber Rocks" and text:find("^[DMZI]~") then
			answered = self.time
		end
		return res
	end
	w:advance(15)
	d.W.SetDriving(true)
	w:advance(300)
	local key = r.W.Key(RL.DRIVER)
	Swarm.setWindow(r, true)
	w:advance(45)
	r.W.RequestRide(key)
	w:advance(5)
	local booked, inc = 0, d.W.incoming and d.W.incoming[1]
	if inc then
		d.W.AcceptRequest(inc.id, 5)
		w:advance(30)
		if inc.state == "accepted" then booked = 1 end
		d.W.SendStage(inc.id, "done", "Wuber Rocks")
	end
	w:advance(2)
	r.W.ClearRide()
	Swarm.setWindow(r, false)
	w:advance(5)
	Swarm.setWindow(r, true)
	local look, blind = w.time, 0
	answered = false
	for _ = 1, 780 do
		w:advance(1)
		if not next(r.W.drivers) then blind = blind + 1 end
	end
	local errors = {}
	for i = 1, math.min(3, #w.errors) do errors[i] = tostring(w.errors[i]):match("^[^\n]*") end
	return { speed = { steps = { again = { answered and answered - look or 999 }, blind = { blind }, booked = booked } },
		errors = #w.errors, violations = #w.violations, firstErrors = errors }
end

-- Adds the samples of one run into pool (lists joined, counts added). Returns pool.
function RL.speedMerge(pool, s)
	for k, v in pairs(s) do
		if type(v) == "table" then
			pool[k] = pool[k] or {}
			RL.speedMerge(pool[k], v)
		elseif type(k) == "number" then
			pool[#pool + 1] = v
		else
			pool[k] = (pool[k] or 0) + v
		end
	end
	return pool
end

local function at(list, q)
	if not list or #list == 0 then return nil end
	local v = {}
	for i = 1, #list do v[i] = list[i] end
	table.sort(v)
	return v[math.max(1, math.min(#v, math.ceil(#v * q)))]
end
local function above(list, x)
	if not list or #list == 0 then return nil end
	local n = 0
	for _, v in ipairs(list) do if v > x then n = n + 1 end end
	return n / #list
end
local function per(a, b) if b and b > 0 then return a / b end end

-- One row a figure. kind: "s" seconds (999 = never), "p" a share, "n" a count or rate. higher: more is better.
-- bar: the number 2.6.5 must meet (nil: no number; the row may only not get worse)
local function row(id, what, kind, bar, get, higher) return { id = id, what = what, kind = kind, bar = bar, get = get, higher = higher } end
local function L(g) return function(P) return P.looks and P.looks[g] or {} end end
local new = L("new")
local ROWS = {
	row("S1m", "S1 first driver listed, median", "s", 5, function(P) return at(new(P).first, 0.5) end),
	row("S1p", "S1 first driver listed, 9 in 10 within", "s", 10, function(P) return at(new(P).first, 0.9) end),
	row("S1x", "S1 first driver listed, slowest", "s", 30, function(P) return at(new(P).first, 1) end),
	row("S2m", "S2 all open drivers listed, median", "s", 15, function(P) return at(new(P).all, 0.5) end),
	row("S2p", "S2 all open drivers listed, 9 in 10 within", "s", 30, function(P) return at(new(P).all, 0.9) end),
	row("S2n", "S2 looks never complete in 3 minutes", "p", 0.02, function(P) return above(new(P).all, 998) end),
	row("S2f", "S2 looking time with a full list", "p", 0.95, function(P) return per(new(P).full or 0, new(P).secs) end, true),
	row("S3o", "S3 new driver listed, 9 in 10 within", "s", 90, function(P) return at(P.open and P.open.new, 0.9) end),
	row("S3x", "S3 new driver listed, slowest", "s", 180, function(P) return at(P.open and P.open.new, 1) end),
	row("S3c", "S3 closed driver gone, 9 in 10 within", "s", 150, function(P) return at(P.close and P.close.new, 0.9) end),
	row("S4p", "S4 drivers answer, 9 in 10 within", "s", 10, function(P) return at(P.answer.secs, 0.9) end),
	row("S4l", "S4 answers later than 10 s", "p", nil, function(P) return above(P.answer.secs, 10) end),
	row("S4u", "S4 questions unanswered after 30 s", "n", 0, function(P) return P.answer.unanswered end),
	row("S4a", "S4 askers never answered", "n", 0, function(P) return P.answer.never end),
	row("S4bp", "S4 20 riders open together: 9 in 10 answered within", "s", 10, function(P) return at(P.burst.secs, 0.9) end),
	row("S4bu", "S4 20 riders open together: unanswered after 30 s", "n", 0, function(P) return P.burst.unanswered end),
	row("S5", "S5 open/busy shown right while looking", "p", 0.75, function(P) return per(new(P).right or 0, new(P).rows) end, true),
	row("S6d", "S6 whispers an ordinary driver sends a minute", "n", 30, function(P) return per(P.driverSent * 60, P.driverSecs) end),
	row("S6x", "S6 messages dropped a minute at the measured driver", "n", 1, function(P) return per(P.dropped, P.minutes) end),
	row("S6q", "S6 questions in a look's first 10 s, 9 in 10 at most", "n", 3, function(P) return at(new(P).q10, 0.9) end),
	row("S6m", "S6 questions a minute after that", "n", 2, function(P) return per((new(P).qLater or 0) * 60, new(P).laterSecs) end),
}
for _, v in ipairs(RL.SPEED_VERSIONS) do
	local g = L(v)
	local held = v == "2.6.4" or v == "2.6.3" -- 2.6.1 and 2.5.3 keep a driver 150 s by their own rule: no number
	ROWS[#ROWS + 1] = row("O1f " .. v, "O1 " .. v .. ": first driver, 9 in 10 within", "s", held and 15 or nil, function(P) return at(g(P).first, 0.9) end)
	ROWS[#ROWS + 1] = row("O1a " .. v, "O1 " .. v .. ": all drivers, 9 in 10 within", "s", held and 120 or nil, function(P) return at(g(P).all, 0.9) end)
	ROWS[#ROWS + 1] = row("O2 " .. v, "O2 " .. v .. ": new driver listed, 9 in 10 within", "s", held and 240 or nil, function(P) return at(P.open and P.open[v], 0.9) end)
end
RL.SPEED_ROWS = ROWS
-- the rows of the steps scene (RL.stepsScene), the worst of the seeds
RL.STEPS_ROWS = {
	row("T1", "T time with no driver listed, the 13 minutes after a ride", "s", 10, function(P) return at(P.steps.blind, 1) end),
	row("T2", "T the driver who just served answers that rider again", "s", 30, function(P) return at(P.steps.again, 1) end),
}

-- nil: no figure or no number to meet
function RL.speedMeets(r, v)
	if v == nil or r.bar == nil then return nil end
	if r.higher then return v >= r.bar end
	return v <= r.bar
end

function RL.speedText(r, v)
	if v == nil then return "-" end
	if r.kind == "p" then return string.format("%.0f%%", v * 100) end
	if r.kind == "s" then return v >= 999 and "never" or (string.format("%.0f", v) .. " s") end
	return v == floor(v) and string.format("%d", v) or string.format("%.1f", v)
end

-- a figure as text; share: a share of 1, written as a percentage
local function num(v, share)
	if v == nil then return "-" end
	if share then return string.format("%.0f%%", v * 100) end
	if v == floor(v) then return string.format("%d", v) end
	return string.format(math.abs(v) < 1 and "%.2f" or "%.1f", v)
end
RL.num = num

function RL.markdown(rows, label)
	local out = { "| Figure | Real | " .. (label or "Simulated") .. " | Within " .. floor(RL.TOLERANCE * 100) .. "%? |", "|---|---|---|---|" }
	for _, r in ipairs(rows) do
		local real = r.lo and (r.lo == r.hi and num(r.lo, r.share) or (num(r.lo, r.share) .. " to " .. num(r.hi, r.share))) or "not recorded"
		local verdict = r.ok == nil and "-" or (r.ok and "yes" or "NO")
		out[#out + 1] = "| " .. r.what .. " | " .. real .. " | " .. num(r.sim, r.share) .. " | " .. verdict .. " |"
	end
	return table.concat(out, "\n")
end

return RL
end
