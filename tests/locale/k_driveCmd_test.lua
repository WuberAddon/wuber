-- Localisation of the driving commands and the big button's plan (Wuber/Drive/Commands.lua, Wuber/Drive/Plan.lua):
-- with a made-up German pack each sentence is ONE key with the typed words and the values as places, and an English
-- client reads the exact old text. Loaded by tests/run.lua (tests/locale is found by folder) with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- the keys the test asks for: the made-up pack answers "DE:" .. key, so the places show filled in
local function pack(keys)
	return function(L) for _, k in ipairs(keys) do L[k] = "DE:" .. k end end
end

local function printed(W) local out = {} W.Print = function(t) out[#out + 1] = tostring(t) end return out end

local Y, R = "|cffffd200", "|r"

local KEYS = {
	"Price: %s (riders already in the group keep the price they were told).", "You summon to %s.",
	"Warning at %s Soul Shards.", "Advert reminder every %s minutes while open.", "Largest group: %s.",
	"Unknown: %s. %s lists the commands.", "Big button size: %s%%.", "%s: on.", "%s: off.",
	"%s / %s, %s, %s, %s, %s (or %s), %s, %s", "Switches, each with %s or %s: %s.",
	"Open: %s to %s. Riders whisper \"%s\".", "%s to %s · whisper word: %s", "Driving open: %s to %s.",
	"Driving closed.", "%s %s (chat box)", "Whispers go by %s; seen leaving %s, not seen %s.",
	"The big button is hidden. %s brings it back.",
}

local function setup()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	return w, a, a.W, a.W.Drive
end

local function run(W, DR, line)
	local out = printed(W)
	DR.Command(line)
	return out
end

test("locale k driveCmd: typed commands answer in one sentence per key, English byte for byte", function()
	local w, a, W, DR = setup()
	-- English first, then the German pack, then English again
	local cases = {
		{ "price 1g", "Price: %s (riders already in the group keep the price they were told)." },
		{ "dest Orgrimmar", "You summon to Orgrimmar." },
		{ "lowshards 3", "Warning at 3 Soul Shards." },
		{ "adevery 15", "Advert reminder every 15 minutes while open." },
		{ "max 10", "Largest group: 10." },
		{ "bogus", "Unknown: bogus. " .. Y .. "/wuber drive help" .. R .. " lists the commands." },
		{ "scale 1.5", "Big button size: 150%." },
		{ "hide", "The big button is hidden. " .. Y .. "/wuber drive show" .. R .. " brings it back." },
		{ "kick on", "Removing riders after their ride: on." },
		{ "kick off", "Removing riders after their ride: off." },
	}
	local money = W.Money(W.Char().price)
	local english = {}
	for i, c in ipairs(cases) do
		local out = run(W, DR, c[1])
		english[i] = out[#out]
		local want = c[2]:gsub("%%s", function() return money end, 1)
		if i == 1 then
			-- the price answer holds the amount the command set
			ok(english[i]:find("Price: ", 1, true) == 1 and english[i]:find(" (riders already in the group keep the price they were told).", 1, true), "English price line: " .. tostring(english[i]))
		else
			eq(english[i], want, "English line for " .. c[1])
		end
	end
	W.Locale.Use("deDE", pack(KEYS))
	for i, c in ipairs(cases) do
		local out = run(W, DR, c[1])
		local got = out[#out]
		local shown = c[2]:gsub("%%s", function() return money end, 1)
		if c[1] == "bogus" then shown = c[2] end
		if c[1] == "price 1g" then
			ok(got:find("DE:Price: ", 1, true) == 1, "German price line: " .. tostring(got))
		elseif c[1] == "bogus" then
			eq(got, "DE:Unknown: bogus. " .. Y .. "/wuber drive help" .. R .. " lists the commands.", "German unknown line")
		elseif c[1] == "hide" then
			eq(got, "DE:The big button is hidden. " .. Y .. "/wuber drive show" .. R .. " brings it back.", "German hide line")
		elseif c[1] == "scale 1.5" then
			eq(got, "DE:Big button size: 150%.", "German scale line")
		elseif c[1] == "kick on" then
			eq(got, "DE:Removing riders after their ride: on.", "German switch line (on)")
		elseif c[1] == "kick off" then
			eq(got, "DE:Removing riders after their ride: off.", "German switch line (off)")
		else
			eq(got, "DE:" .. c[2], "German line for " .. c[1])
		end
	end
	W.Locale.Use("enUS")
	for i, c in ipairs(cases) do
		local out = run(W, DR, c[1])
		eq(out[#out], english[i], "English again for " .. c[1])
	end
	T.clean(w)
end)

test("locale k driveCmd: the help lines keep the typed words as places", function()
	local w, a, W, DR = setup()
	local out = run(W, DR, "help")
	local en = table.concat(out, "\n")
	local line2 = Y .. "on" .. R .. " / " .. Y .. "off" .. R .. ", " .. Y .. "pause" .. R .. ", " .. Y .. "resume" .. R .. ", "
		.. Y .. "price 1g" .. R .. ", " .. Y .. "dest <place>" .. R .. " (or auto), " .. Y .. "service <name>" .. R .. ", " .. Y .. "team" .. R
	eq(out[2], line2, "English first command line")
	eq(out[3], Y .. "add" .. R .. ", " .. Y .. "drop" .. R .. ", " .. Y .. "paid" .. R .. ", " .. Y .. "block" .. R .. ", " .. Y .. "unblock" .. R
		.. " <name>; " .. Y .. "blocked" .. R .. ", " .. Y .. "msgs" .. R .. ", " .. Y .. "msg <kind> <text>" .. R .. ", " .. Y .. "keywords" .. R, "English second command line")
	eq(out[4], Y .. "ad" .. R .. ", " .. Y .. "adevery 15" .. R .. ", " .. Y .. "caster" .. R .. ", " .. Y .. "lowshards 3" .. R .. ", " .. Y .. "max 10" .. R
		.. ", " .. Y .. "mode auto" .. R .. " (macro, box or off), " .. Y .. "spell" .. R .. ", " .. Y .. "bell <name>" .. R, "English third command line")
	eq(out[5], Y .. "bind F5" .. R .. ", " .. Y .. "show" .. R .. ", " .. Y .. "hide" .. R .. ", " .. Y .. "lock" .. R .. ", " .. Y .. "unlock" .. R
		.. ", " .. Y .. "resetpos" .. R .. ", " .. Y .. "scale 1.5" .. R .. ", " .. Y .. "status" .. R .. ", " .. Y .. "stats" .. R .. ", "
		.. Y .. "log" .. R .. ", " .. Y .. "retry" .. R, "English fourth command line")
	eq(out[6], Y .. "raid" .. R .. " / " .. Y .. "sell" .. R .. " (raid summons or selling), " .. Y .. "summoners Bea Jones, Cal Brown" .. R
		.. " (who casts, in order; " .. Y .. "summoners clear" .. R .. "), " .. Y .. "stations" .. R .. " (" .. Y .. "stations Orgrimmar off" .. R .. ")", "English fifth command line")
	eq(out[7], "Someone who joins your group while you are open and leading becomes a rider (joined). " .. Y .. "add <name>" .. R .. " invites a player yourself.", "English joined line")
	ok(out[8]:find("^Switches, each with on or off: ") and out[8]:sub(-1) == ".", "English switches line: " .. tostring(out[8]))
	-- a translation may reorder the places: the typed words travel as %s values, so they cannot be changed
	W.Locale.Use("deDE", function(L)
		L["%s / %s, %s, %s, %s, %s (or %s), %s, %s"] = "%2$s | %1$s, %3$s, %4$s, %5$s, %6$s (oder %7$s), %8$s, %9$s"
	end)
	out = run(W, DR, "help")
	eq(out[2], Y .. "off" .. R .. " | " .. Y .. "on" .. R .. ", " .. Y .. "pause" .. R .. ", " .. Y .. "resume" .. R .. ", "
		.. Y .. "price 1g" .. R .. ", " .. Y .. "dest <place>" .. R .. " (oder auto), " .. Y .. "service <name>" .. R .. ", " .. Y .. "team" .. R,
		"the German first command line holds the typed words as given")
	W.Locale.Use("enUS")
	eq(run(W, DR, "help")[2], line2, "English again")
	T.clean(w)
end)

test("locale k driveCmd: the open line, the status line and the plan read the pack", function()
	local w, a, W, DR = setup()
	local out = run(W, DR, "on")
	local price, dest = W.Money(W.Char().price), tostring(DR.Dest())
	local kw = DR.Keyword and DR.Keyword() or "summon"
	eq(out[#out], "Open: " .. price .. " to " .. dest .. ". Riders whisper \"" .. kw .. "\".", "English open line")
	local enSub = DR.Plan().sub
	eq(enSub, price .. " to " .. dest .. " · whisper word: " .. kw, "English plan line")
	out = run(W, DR, "status")
	eq(out[1], "Driving open: " .. price .. " to " .. dest .. ".", "English status line")
	W.Locale.Use("deDE", pack(KEYS))
	out = run(W, DR, "status")
	eq(out[1], "DE:Driving open: " .. price .. " to " .. dest .. ".", "German status line")
	eq(DR.Plan().sub, "DE:" .. price .. " to " .. dest .. " · whisper word: " .. kw, "German plan line")
	out = run(W, DR, "off")
	W.Locale.Use("enUS")
	T.clean(w)
end)

test("locale k driveCmd: the plan's titles and lines read the pack, a rider's summon and the raid count", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local W, DR = d.W, d.W.Drive
	DR.SetOpen(true)
	w:advance(2)
	w:addBot("Dan Miller")
	w:botWhisper("Dan Miller", d, "summon pls")
	w:advance(3.5)
	DR.SummonTrouble = nil -- (a driver alone has no clickers near: those words are tests/drive/plan_test.lua's)
	local en = DR.Plan()
	eq(en.title, "Summon Dan", "English title")
	eq(en.sub, "click: tells the price, targets and casts · 10 shards", "English line")
	eq(en.say, "whispers Dan the greeting, targets Dan and casts the summon", "English click words")
	W.Locale.Use("deDE", pack({ "Summon %s", "click: tells the price, targets and casts",
		"whispers %s the greeting, targets %s and casts the summon", "%s shards" }))
	local de = DR.Plan()
	eq(de.title, "DE:Summon Dan", "German title")
	eq(de.sub, "DE:click: tells the price, targets and casts · DE:10 shards", "German line")
	eq(de.say, "DE:whispers Dan the greeting, targets Dan and casts the summon", "German click words")
	W.Locale.Use("enUS")
	eq(DR.Plan().title, "Summon Dan", "English again")
	T.clean(w)
end)

test("locale k driveCmd: the raid button counts raiders with W.Plural (one and many)", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local W, DR = d.W, d.W.Drive
	local real = { Mode = DR.Mode, IsOpen = DR.IsOpen, IsPaused = DR.IsPaused, RaidAssign = DR.RaidAssign }
	DR.Mode = function() return "raid" end
	DR.IsOpen = function() return true end
	DR.IsPaused = function() return false end
	local rows = { { key = "dan miller", name = "Dan Miller", state = "queued" } }
	DR.RaidAssign = function() return {}, rows end
	eq(DR.Plan().title, "1 raider wants a summon", "English: one raider")
	rows[2] = { key = "eve moss", name = "Eve Moss", state = "queued" }
	eq(DR.Plan().title, "2 raiders want a summon", "English: two raiders")
	W.Locale.Use("deDE", pack({ "%d raider wants a summon", "%d raiders want a summon" }))
	eq(DR.Plan().title, "DE:2 raiders want a summon", "German: many")
	rows[2] = nil
	eq(DR.Plan().title, "DE:1 raider wants a summon", "German: one")
	W.Locale.Use("enUS")
	for k, v in pairs(real) do DR[k] = v end
	T.clean(w)
end)
