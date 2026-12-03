-- Load-time text (Core/Locale.lua): the language is picked while the files load (the gate, W.Locale.ON) and again at
-- ADDON_LOADED from what the player saved (W.Locale.Saved: the test switch, and a player's own choice of English).
-- A text looked up while a file LOADS (a table of labels at the top of a file) keeps the language of that moment, so
-- the saved choice cannot change it: such words stay English with the test switch on, and would stay German for a
-- player who asked for English. The rule these tests keep: no file reads W.L, W.LC, W.Lf or W.Plural while it loads;
-- a table holds the English key and the text is looked up where it is drawn.
--   1. the detector: a German client loads with every read recorded; the list of reads made from a file's top level
--      (directly, or in a function the file calls as it loads) must be empty. It prints file:line and the key.
--   2. the screens: a German client that loaded in German and then got English from W.Locale.Saved shows no German on
--      the Home list bar, the driver wizard and the Messages screen; one that loaded in English (the gate shut) and
--      got German from the saved test switch shows German there. Two controls (no switch after load) prove the
--      screens show these words at all.
-- A read made while W.Locale.Building() is true (the function a file hands to W.LWords, run at load and again at each
-- language change) is allowed: it is how load-time words are kept right. The recorder learns Building from the lines
-- added to Core/Locale.lua below.
-- The whole list goes to the file named by the environment variable WUBER_K_LOADTIME_OUT (tab separated: file:line
-- of the read, the kind, the key, file:line of the top-level statement), for a report.
-- Loaded by tests/run.lua (every folder of tests/ is found by name) with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ROOT = T.dir .. "/.."
local MARK = "[de] " -- the made-up German: every key reads "[de] <English>"

---------------------------------------------------------------------------
-- 1. The detector
---------------------------------------------------------------------------

-- Locales/deDE.lua for the detector: a pack that answers every key, and tells the recorder which key was asked
-- (W.L[...] and the key W.Lf looks up both arrive here)
local RECORDING_PACK = table.concat({
	"local _, W = ...",
	"W.LocalePacks = W.LocalePacks or {}",
	"W.LocalePacks.deDE = function(L)",
	"	local note = __K_LOADTIME_NOTE",
	"	setmetatable(L, { __index = function(_, key) note('L', key) return '" .. MARK .. "' .. tostring(key) end })",
	"end",
}, "\n")

-- added to the end of Core/Locale.lua for the detector: W.LC and W.Plural read with rawget, so they are wrapped (and
-- W.Lf, to name its kind)
local RECORDING_WRAPS = table.concat({
	"",
	"do",
	"	local note = __K_LOADTIME_NOTE",
	"	__K_LOADTIME_STATE.building = Locale.Building",
	"	local LC, Lf, Plural = W.LC, W.Lf, W.Plural",
	"	function W.LC(context, text)",
	"		note('LC', tostring(context) .. ': ' .. tostring(text))",
	"		local out = LC(context, text)",
	"		return out",
	"	end",
	"	function W.Lf(key, ...)",
	"		note('Lf', key)",
	"		return Lf(key, ...)",
	"	end",
	"	function W.Plural(n, one, many, ...)",
	"		note('Plural', one)",
	"		note('Plural', many)",
	"		return Plural(n, one, many, ...)",
	"	end",
	"end",
	"",
}, "\n")

-- -> note(kind, key), reads (the load-time ones: { at, kind, key, top }), count (every read, load time or not)
local function recorder()
	local reads, seen, count = {}, {}, { all = 0 }
	local state = {} -- state.building: W.Locale.Building, set by the lines added to Core/Locale.lua
	local function note(kind, key)
		count.all = count.all + 1
		if type(state.building) == "function" and state.building() then return end -- (a W.LWords build: allowed)
		-- the reader is the first line of an addon file above the language code; the read is a load-time one when a
		-- file's top level (its main chunk) is on the stack: the file itself, or a function it calls as it loads
		local reader, top
		for level = 2, 80 do
			local info = debug.getinfo(level, "Sl")
			if not info then break end
			local rel = tostring(info.source):gsub("\\", "/"):match("^@.*/Wuber/(.+%.lua)$")
			if rel and rel ~= "Core/Locale.lua" and not rel:find("^Locales/") then
				reader = reader or (rel .. ":" .. info.currentline)
				if info.what == "main" then
					top = rel .. ":" .. info.currentline
					break
				end
			end
		end
		if not top then return end
		local id = reader .. "\t" .. tostring(key)
		if seen[id] then return end -- (W.Lf's own lookup of the key it was just noted for)
		seen[id] = true
		reads[#reads + 1] = { at = reader, kind = kind, key = tostring(key), top = top }
	end
	return note, reads, count, state
end

local function oneLine(s) return (s:gsub("\\", "\\\\"):gsub("\n", "\\n"):gsub("\t", "\\t"):gsub("\r", "\\r")) end

test("locale k loadtime: no file looks a text up while it loads (a saved language choice could not change it)", function()
	local note, reads, count, state = recorder()
	local w = T.newWorld()
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "WARLOCK", money = 100000, locale = "deDE", languageOn = true,
		allowMissing = not T.HAVE_UI,
		prepare = function(env, client)
			env.GetLocale = function() return "deDE" end
			rawset(env, "__K_LOADTIME_NOTE", note)
			rawset(env, "__K_LOADTIME_STATE", state)
			if type(client.before) == "table" then client.before.__K_LOADTIME_NOTE = true end -- (the test's, not Wuber's)
		end,
		rewrite = function(addon, file, text)
			if addon ~= "Wuber" then return nil end
			local f = file:gsub("\\", "/")
			if f == "Locales/deDE.lua" then return RECORDING_PACK end
			if f == "Core/Locale.lua" then return text .. RECORDING_WRAPS end
			return nil
		end })
	local W = c.W
	eq(W.Locale.Code(), "deDE", "the client plays in German from the first file on")
	-- the recorder is wired: each of the four ways to read a text reaches it
	local before = count.all
	eq(W.L["Open"], MARK .. "Open", "W.L answers from the recording pack")
	ok(count.all > before, "a W.L read is seen")
	before = count.all
	W.LC("menu", "Open")
	ok(count.all > before, "a W.LC read is seen")
	before = count.all
	W.Lf("%s is on the way", "Bob")
	ok(count.all > before, "a W.Lf read is seen")
	before = count.all
	W.Plural(2, "%d ride", "%d rides")
	ok(count.all > before, "a W.Plural read is seen")
	-- a read made inside a W.LWords build is not a load-time read; one made right after is
	before = count.all
	local nowords = #reads
	local inside
	W.LWords(function() inside = W.L["Open"] return {} end)
	eq(inside, MARK .. "Open", "a W.LWords build reads the pack")
	eq(#reads, nowords, "a read made while W.Locale.Building() is true is allowed")
	local n = #reads -- (the four reads above came from this test, not from a file's top level: not in the list)
	T.clean(w)

	local out = os.getenv("WUBER_K_LOADTIME_OUT")
	if out and out ~= "" then
		local fh = io.open(out, "wb")
		if fh then
			for _, r in ipairs(reads) do
				fh:write(r.at, "\t", r.kind, "\t", oneLine(r.key), "\t", r.top, "\n")
			end
			fh:close()
		end
	end

	if n > 0 then
		local perFile, files = {}, {}
		for _, r in ipairs(reads) do
			local f = r.at:match("^(.-):%d+$") or r.at
			if not perFile[f] then perFile[f] = 0 files[#files + 1] = f end
			perFile[f] = perFile[f] + 1
		end
		local lines = { n .. " texts are looked up while the files load, in " .. #files .. " files:" }
		for _, f in ipairs(files) do lines[#lines + 1] = "  " .. f .. ": " .. perFile[f] end
		lines[#lines + 1] = "the reads (file:line, kind, key; the first 80):"
		for i = 1, math.min(n, 80) do
			local r = reads[i]
			lines[#lines + 1] = "  " .. r.at .. " " .. r.kind .. " \"" .. oneLine(r.key) .. "\"" .. (r.top ~= r.at and (" (called from " .. r.top .. ")") or "")
		end
		ok(false, table.concat(lines, "\n"))
	end
	eq(n, 0, "texts looked up while the files load")
end)

---------------------------------------------------------------------------
-- 2. The screens, after the saved choice changed the language
---------------------------------------------------------------------------

-- The words checked on each screen. Each one sits today in a table its file fills as it loads:
--   (a) the Home list bar   UI/Rider/ListBar.lua    WORDS
--   (b) the driver wizard   UI/Driver/Wizard.lua    CHOICES (step 1's three cards)
--   (c) the Messages screen UI/Driver/Messages.lua  MESSAGES (each message's name and its "when ..." line)
local LISTBAR = { "Sort: Price", "Drivers set their own price and note. Wuber can't check them." }
local WIZARD = { "Just me", "You need two others in your group to click.", "My friends help" }
local MESSAGES = { "Greeting", "when you start their summon", "Thanks" }

-- the made-up German pack: every key the code reads (as the translation tool finds them), and the words above
local packText
local function packSource()
	if packText then return packText end
	local lib = assert(loadfile(ROOT .. "/tools/i18n/i18n.lua"))("--lib")
	local keys = lib.codeKeys(ROOT)
	local seen = {}
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	local function add(key)
		if seen[key] then return end
		seen[key] = true
		lines[#lines + 1] = "\tL[" .. lib.quote(key) .. "] = " .. lib.quote(MARK .. key)
	end
	for _, k in ipairs(keys) do add(k.key) end
	for _, list in ipairs({ LISTBAR, WIZARD, MESSAGES }) do
		for _, key in ipairs(list) do add(key) end
	end
	lines[#lines + 1] = "end"
	lines[#lines + 1] = ""
	packText = table.concat(lines, "\n")
	return packText
end

-- added to the end of Core/Locale.lua: the player's saved choice "show Wuber in English", read where the saved
-- test switch is read (W.Locale.Saved at ADDON_LOADED asks Locale.Wanted with the saved settings; while the files
-- load it is asked with nil and the language switched on for players, German, is used). When Wuber has that
-- setting, save it in the client's settings instead and drop this.
local SAVED_ENGLISH = table.concat({
	"",
	"do",
	"	local wanted = Locale.Wanted",
	"	function Locale.Wanted(db)",
	"		if db ~= nil then return 'enUS' end",
	"		return wanted(db)",
	"	end",
	"end",
	"",
}, "\n")

-- A German client. atLoad: the language while the files load ("deDE": switched on for players; "enUS": the gate is
-- shut). saved: what W.Locale.Saved then picks ("enUS": the saved choice of English; "deDE": the saved test switch;
-- nil: nothing saved, the language of load time stays).
local function germanClient(w, name, class, atLoad, saved)
	local opts = { spot = "Orgrimmar", class = class, money = 100000, shards = 20, locale = "deDE", allowMissing = not T.HAVE_UI,
		languageOn = (atLoad == "deDE") or nil,
		saved = (saved == "deDE") and { Wuber = { languageTest = true } } or nil,
		prepare = function(env) env.GetLocale = function() return "deDE" end end,
		rewrite = function(addon, file, text)
			if addon ~= "Wuber" then return nil end
			local f = file:gsub("\\", "/")
			if f == "Locales/deDE.lua" then return text .. packSource() end
			if f == "Core/Locale.lua" and saved == "enUS" then return text .. SAVED_ENGLISH end
			return nil
		end }
	local c = w:addClient(name, opts)
	T.settle(w)
	local shown = saved or atLoad
	eq(c.W.Locale.Code(), shown, name .. ": the language after the saved choice was read")
	eq(c.W.L["Open"], (shown == "deDE") and (MARK .. "Open") or "Open", name .. ": a text looked up now")
	return c
end

local function has(texts, want)
	for _, t in ipairs(texts) do
		if t == want or t:upper() == want:upper() then return true end
	end
	return false
end

-- what is wrong on the screen the client shows now: a word in the other language, or (English) any German at all
local function judge(c, screen, german, keys, problems)
	local texts = c:visibleTexts()
	for _, key in ipairs(keys) do
		local want, other = german and (MARK .. key) or key, german and key or (MARK .. key)
		if not has(texts, want) then
			problems[#problems + 1] = screen .. ": \"" .. want .. "\" is not shown"
				.. (has(texts, other) and (" (it reads \"" .. other .. "\", the language of load time)") or " (nor in the other language)")
		end
	end
	if not german then
		for _, t in ipairs(texts) do
			if t:find(MARK, 1, true) then problems[#problems + 1] = screen .. ": German left: \"" .. oneLine(t) .. "\"" end
		end
	end
end

-- the three screens of one kind of German client -> the list of problems
local function screens(atLoad, saved)
	local german = (saved or atLoad) == "deDE"
	local problems = {}
	local w = T.newWorld()
	-- (a) the Home list bar: a rider with one driver online
	local d0 = T.driver(w)
	T.settle(w)
	T.goOnline(d0, { price = 5000 })
	local r = germanClient(w, T.TESTCHAR, "MAGE", atLoad, saved)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.Show("home")
	w:advance(2)
	judge(r, "(a) Home list bar", german, LISTBAR, problems)
	-- (b) the driver wizard, (c) the Messages screen: a Warlock
	local d = germanClient(w, "Lockale", "WARLOCK", atLoad, saved)
	T.openDrive(d)
	d.W.Driver.ShowScreen("wizard")
	w:advance(1)
	judge(d, "(b) driver wizard", german, WIZARD, problems)
	d.W.Driver.ShowScreen("messages")
	w:advance(1)
	judge(d, "(c) Messages screen", german, MESSAGES, problems)
	T.clean(w)
	return problems
end

local function none(problems, what)
	eq(#problems, 0, what .. ":\n  " .. table.concat(problems, "\n  "))
end

-- FAILS before the fix on (a) the Home list bar, (b) the driver wizard and (c) the Messages screen: their tables
-- took German while the files loaded
test("locale k loadtime: loaded in German, then English from the saved choice: list bar, wizard and Messages show no German", function()
	none(screens("deDE", "enUS"), "German left after the saved choice of English")
end)

-- FAILS before the fix on (a) the Home list bar, (b) the driver wizard and (c) the Messages screen: their tables
-- took English while the files loaded (what the in-game language test showed)
test("locale k loadtime: loaded in English, then German from the saved test switch: list bar, wizard and Messages are German", function()
	none(screens("enUS", "deDE"), "English left after the saved test switch turned German on")
end)

-- controls (pass before and after the fix): with no change after load the same screens show the same words
test("locale k loadtime: control, German from the first file on: list bar, wizard and Messages are German", function()
	none(screens("deDE", nil), "a German client, switched on for players")
end)

test("locale k loadtime: control, the gate shut and nothing saved: list bar, wizard and Messages are English", function()
	none(screens("enUS", nil), "a German client behind the gate")
end)

---------------------------------------------------------------------------
-- 3. W.LWords
---------------------------------------------------------------------------

-- a client behind the gate, German pack in, the made-up German from Locales/deDE.lua
local function wordsClient(name, opts)
	opts = opts or {}
	opts.spot, opts.class, opts.locale = "Orgrimmar", "MAGE", "deDE"
	opts.allowMissing = not T.HAVE_UI
	opts.prepare = function(env) env.GetLocale = function() return "deDE" end end
	opts.rewrite = opts.rewrite or function(addon, file, text)
		if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. packSource() end
		return nil
	end
	return T.newWorld(), opts
end

test("locale k loadtime: W.LWords refills the same table when the language changes", function()
	local w, opts = wordsClient()
	local c = w:addClient("Lockale", opts)
	local W = c.W
	eq(W.Locale.Code(), "enUS", "the gate is shut")
	-- (the pack was let go when the saved choice was read at ADDON_LOADED: hand one back, as gate_test.lua does)
	W.Locale.Use("deDE", function(L) L["Open"] = MARK .. "Open" L["Sort: Price"] = MARK .. "Sort: Price" end)
	W.Locale.Use("enUS")
	local runs = 0
	local WORDS = W.LWords(function() runs = runs + 1 return { title = W.L["Open"], nested = { W.L["Sort: Price"] } } end)
	eq(runs, 1, "the build ran once now")
	eq(WORDS.title, "Open", "English first")
	local same = WORDS
	W.Locale.Saved({ languageTest = true })
	eq(runs, 2, "the build ran again for the language change")
	eq(W.Locale.Code(), "deDE", "German")
	ok(same == WORDS, "the same table")
	eq(WORDS.title, MARK .. "Open", "a reader that kept the table sees German")
	eq(WORDS.nested[1], MARK .. "Sort: Price", "a nested table is the new one")
	W.Locale.Saved({})
	eq(runs, 3, "and again going back")
	eq(WORDS.title, "Open", "English again")
	-- the fill-in-place form
	local T2 = W.LWords(function(t) t.a = W.L["Open"] end)
	eq(T2.a, "Open", "fill in place: English")
	W.Locale.Use("deDE", function(L) L["Open"] = MARK .. "Open" end) -- (the going back let the pack go again)
	W.Locale.Use("enUS")
	W.Locale.Saved({ languageTest = true })
	eq(T2.a, MARK .. "Open", "fill in place: German")
	ok(not W.Locale.Building(), "not building afterwards")
	T.clean(w)
end)

test("locale k loadtime: the Core/Base.lua fallback W.LWords works when Core/Locale.lua is missing", function()
	local src = assert(T.readFile(T.dir .. "/../Wuber/Core/Base.lua"))
	local block = src:match("\n(if not W%.L then.-\nend)\n")
	ok(block, "Core/Base.lua has the fallback block")
	local W = {}
	assert(loadstring("local W = ...\n" .. block))(W)
	ok(type(W.LWords) == "function", "the fallback has W.LWords")
	local t = W.LWords(function() return { a = W.L["Open"], b = W.Lf("%s is on the way", "Bob") } end)
	eq(t.a, "Open", "a returned table's words")
	eq(t.b, "Bob is on the way", "a filled format key")
	local u = W.LWords(function(x) x.a = W.L["Open"] end)
	eq(u.a, "Open", "fill in place")
	local v = W.LWords(function() end)
	eq(next(v), nil, "a build that sets only a global gives an empty table")
	-- and a whole client whose Core/Locale.lua is left out loads, English, no Lua error
	local w = T.newWorld()
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", allowMissing = true,
		rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Core/Locale.lua" then return "" end
			return nil
		end })
	T.settle(w)
	eq(c.W.L["Open"], "Open", "words read their English keys")
	T.clean(w)
end)
