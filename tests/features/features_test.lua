-- The feature folders (docs/FEATURES.md): one folder that declares itself once. The declarations and the tool that holds everybody to
-- them (tools/features.lua), and what W.Feature makes of one in the game (Core/Registry.lua), shown on a made-up feature with one of
-- everything (tests/fixtures/features/Sample). The bag mark's own test is in its folder: Wuber/Features/BagMarks/tests.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local ROOT = T.dir .. "/.."
local FE = assert(loadfile(ROOT .. "/tools/features.lua"))("--lib")
local FIX = "../tests/fixtures/features/Sample/" -- from the Wuber folder, as a TOC line

local function read(path)
	local f = assert(io.open(ROOT .. "/" .. path, "rb"), path)
	local s = f:read("*a")
	f:close()
	return (s:gsub("\r\n", "\n"))
end

---------------------------------------------------------------------------
-- The tool
---------------------------------------------------------------------------

test("features: the shipped folders pass their check, and their tests are found", function()
	local fails, features = FE.check(ROOT)
	eq(list(fails, "\n"), "", "tools/features.lua --check")
	local names, parts = {}, {}
	for _, f in ipairs(features) do names[#names + 1] = f.folder end
	for _, t in ipairs(FE.tests(ROOT)) do parts[t.part] = true end
	ok(("," .. list(names, ",") .. ","):find(",BagMarks,", 1, true), "the bag mark is one: " .. list(names))
	ok(parts["features/BagMarks/bagmarks_test"], "its test is one of the suite's")
	ok(FE.docs(features)[1]:find("Baganator", 1, true), "its documentation comes from its declaration")
end)

test("features: the bag mark is its own folder and nothing else (the files that knew it in 2.9.5)", function()
	for _, path in ipairs({ "Wuber/Wuber.toc", "Wuber/Core/Registry.lua", "Wuber/UI/Commands.lua", "tests/run.lua", "tests/lib/files.lua",
		"tests/fixtures/toc-order.txt", "tools/globals-baseline.txt", "docs/MODULE-GUIDE.md", "docs/THIRD-PARTY.md" }) do
		local text = read(path)
		text = FE.rewrite(text, "") or text -- (without the list the tool writes)
		local low = text:lower()
		ok(not low:find("bagmark", 1, true) and not low:find("baganator", 1, true), path .. " says nothing about it")
	end
end)

-- the check over the repository with the made-up feature beside the real ones. change: { ["Feature.lua"] = function(text) -> text } and,
-- by path from the root, any other file; drop / add: files of the folder
local function checkWith(change, more)
	more = more or {}
	local base = "Wuber/Features/Sample/"
	local files, texts = {}, {}
	for _, f in ipairs(FE.scan(ROOT)) do for path in pairs(f.disk) do files[#files + 1] = f.folder .. "/" .. path end end
	for _, name in ipairs({ "Feature.lua", "Main.lua", "tests/sample_test.lua" }) do
		if name ~= more.drop then files[#files + 1] = "Sample/" .. name end
		texts[base .. name] = read("tests/fixtures/features/Sample/" .. name)
	end
	if more.add then files[#files + 1] = "Sample/" .. more.add texts[base .. more.add] = "" end
	-- as it would first be written: not finished (its words may be missing) and with no message (every letter is taken)
	local decl = texts[base .. "Feature.lua"]:gsub("\ton = true,", "\tunfinished = true,", 1):gsub("\tmessages = [^\n]*\n", "", 1)
	texts[base .. "Feature.lua"] = decl
	for name, fn in pairs(change or {}) do
		local path = texts[base .. name] and base .. name or name
		local before = texts[path] or read(path)
		texts[path] = fn(before)
		ok(texts[path] ~= before, "the change to " .. name .. " took")
	end
	local opts = { files = files, read = function(path) return texts[path] end }
	if not more.behind then
		for path, body in pairs(FE.lists(FE.scan(ROOT, opts))) do texts[path] = assert(FE.rewrite(texts[path] or read(path), body)) end
	end
	return (FE.check(ROOT, opts))
end
local function sub(a, b) return function(text) return (text:gsub(a, b, 1)) end end
local function add(line) return function(text) return text .. line .. "\n" end end

test("features: a new folder is all a new feature needs; each mistake in one is named", function()
	eq(list(checkWith(), "\n"), "", "the made-up feature, not finished yet")
	local D, M, TEST, INBOX = "Feature.lua", "Main.lua", "tests/sample_test.lua", "Wuber/Net/Inbox.lua"
	for _, c in ipairs({
		{ "its list of features is behind the folders", nil, { behind = true } },
		{ "unknown field `colour`", { [D] = sub('id = "sample"', 'id = "sample", colour = "red"') } },
		{ "a declaration is data only", { [D] = sub("W%.Feature", 'print("hello") W.Feature') } },
		{ "a declaration is data only", { [D] = sub("W%.Feature", "W.OnLogin(function() end) W.Feature") } },
		{ "`id` is small letters", { [D] = sub('id = "sample"', 'id = "Sample one"') } },
		{ "the id bagmarks is BagMarks's", { [D] = sub('id = "sample"', 'id = "bagmarks"') } },
		{ "`folder` is not the name of its folder", { [D] = sub('folder = "Sample"', 'folder = "Simple"') } },
		{ "not with `on = true`", { [D] = sub("unfinished = true,", "unfinished = true, on = true,") } },
		{ "`on` says whether", { [D] = sub("unfinished = true,", "") } },
		{ "words: frFR: missing key \"Sample feature\"", { [D] = sub("unfinished = true,", "on = true,") } },
		{ "format places differ", { [D] = sub('"%%d Beispiele"', '"%%%%s Beispiele"') } },
		{ "is in Wuber/Locales already", { [D] = sub("deDE = { ", 'deDE = { ["Sounds"] = "Krach", ') } },
		{ "extra key", { [D] = sub("deDE = { ", 'deDE = { ["Nobody says this"] = "x", ') } },
		{ "is not in `files`", nil, { add = "Spare.lua" } },
		{ "has no test", nil, { drop = "tests/sample_test.lua" } },
		{ "has no Feature.lua", nil, { drop = "Feature.lua" } },
		{ "names Main.lua, which is not there", nil, { drop = "Main.lua" } },
		{ "Main.lua has no Mod.Start", { [M] = sub("function Mod%.Start", "function Mod.Begin") } },
		{ "Main.lua has no Mod.Stop", { [M] = sub("function Mod%.Stop", "function Mod.End") } },
		{ "Main.lua has no Mod.Card", { [M] = sub("function Mod%.Card", "function Mod.Draw") } },
		{ "no Settings page `front`", { [D] = sub('page = "sound"', 'page = "front"') } },
		{ "the key mapPins is already used in ", { [D] = sub("sampleLoud", "mapPins") } },
		{ "the letter Y is already used by Net/Base.lua", { [D] = sub("\twords = {", '\tmessages = { { kind = "Y", heard = "Heard", limit = "one" } },\n\twords = {') } },
		{ "names the feature BagMarks", { [M] = sub("Mod%.heard = Mod%.heard %+ 1", 'W.Mod("Features.BagMarks.Marks").Start()') } },
		{ "UI/Bird.lua:0 names a feature's file", { ["Wuber/UI/Bird.lua"] = function(t) return t .. '\nW.Mod("Features.Sample.Main").Start()\n' end } },
		{ "Net/Inbox.lua:0 switches a feature", { ["Wuber/Net/Inbox.lua"] = function(t) return t .. '\nW.SetFeature("sample", true)\n' end } },
		{ "Net/Inbox.lua:0 switches a feature", { [INBOX] = add("W.db.features = {}") } },
		{ "Net/Inbox.lua:0 switches a feature", { [INBOX] = add("local d = W.db d.features = { bagmarks = false }") } },
		{ "Net/Inbox.lua:0 switches a feature", { [INBOX] = add('W.db["features"] = nil') } },
		{ "Net/Inbox.lua:0 switches a feature", { [INBOX] = add('W.FeatureCommand("bagmarks off")') } },
		-- the shape of a declaration
		{ "`settings` is a list of tables", { [D] = sub("settings = {( {.-} )},", "settings = %1,") } },
		{ "`settings` is a list of tables", { [D] = sub("settings = {.-} },", 'settings = { "sampleLoud" },') } },
		{ "`messages` is a list of tables", { [D] = sub("\twords = {", '\tmessages = { kind = "Y", heard = "Heard", limit = "one" },\n\twords = {') } },
		{ "`words`: esES is a table of", { [D] = sub("esES = {.-}", 'esES = "muestras"') } },
		{ "`files` is a list of names", { [D] = sub('files = { "Main" }', 'files = { first = "Main" }') } },
		{ "`globals` is a list of names", { [D] = sub('files = { "Main" }', 'files = { "Main" }, globals = { true }') } },
		{ "`cards` names a function", { [D] = sub('home = "Card"', "home = true") } },
		{ '"ui/Main" is not a file\'s name', { [D] = sub('files = { "Main" }', 'files = { "ui/Main" }') } },
		{ "put the feature's name in front, sampleMapPins", { [D] = sub("sampleLoud", "mapPins") } },
		{ "the key mapPins is already used in ", { [D] = sub('files = { "Main" }', 'files = { "Main" }, saved = { "mapPins" }') } },
		-- its test
		{ "holds no test", { [TEST] = function() return "-- test(1)\n" end } },
		{ "sample_test.lua:0 does not compile", { [TEST] = add("end") } },
		-- its code: nothing while the file loads, nothing in another part of Wuber
		{ "Main.lua:24 calls W.OnLogin while the file loads", { [M] = add("W.OnLogin(function() end)") } },
		{ "calls W.On while the file loads", { [M] = add('W.On("CHAT_MSG_SAY", function() end)') } },
		{ "calls W.Listen while the file loads", { [M] = add('local hear = W.Listen hear("SETTINGS", function() end)') } },
		{ "calls CreateFrame while the file loads", { [M] = add('local card = CreateFrame("Frame")') } },
		{ "calls go while the file loads", { [M] = add("local function go() end go()") } },
		{ "calls a function while the file loads", { [M] = add("(function() end)()") } },
		{ "names NetKind", { [M] = add('function Mod.Go() W.NetKind("Y", {}, function() end) end') } },
		{ "writes W.SendTo:", { [M] = add("function Mod.Go() W.SendTo = function() end end") } },
		{ "writes W.UI.Toggle:", { [M] = add("local UI = W.UI or {} function Mod.Go() UI.Toggle = nil end") } },
		{ "writes Drive.Queue.heard:", { [M] = add('function Mod.Go() W.Mod("Drive.Queue").heard = nil end') } },
		{ "writes Drive.Queue.heard:", { [M] = add('local Q = W.Mod("Drive.Queue") function Q.heard() end') } },
		{ "writes W.drivers.[...]:", { [M] = add("function Mod.Go(k) W.drivers[k] = nil end") } },
		{ "writes the saved setting minimapHidden", { [M] = add("function Mod.Go() W.db.minimapHidden = true end") } },
		{ "writes the saved setting minimapHidden", { [M] = add("function Mod.Go() local d = W.db or {} d.minimapHidden = true end") } },
		{ "writes the saved setting minimapHidden", { [M] = add("local function db() return W.db or (W.InitDB and W.InitDB()) or {} end function Mod.Go() db().minimapHidden = true end") } },
		{ "writes the saved setting [...]", { [M] = add("function Mod.Go(k) W.db[k] = true end") } },
		{ "reads W.db.sampleLoud, which is nil until", { [M] = add("function Mod.Go() return W.db.sampleLoud end") } },
		{ "switches a feature", { [M] = add('function Mod.Go() W.db["features"] = nil end') } },
	}) do
		local fails = checkWith(c[2], c[3])
		ok(list(fails, "\n"):find(c[1], 1, true), "wanted a FAIL with \"" .. c[1] .. "\", got: " .. list(fails, "\n"))
	end
end)

test("features: what a feature may do passes the check", function()
	local D, M = "Feature.lua", "Main.lua"
	local fine = [==[
local T = W.Theme
local Words = W.LWords(function() return { title = W.L["Sample feature"] } end)
local seen = {}
function Mod.Go(k)
	local d = W.db or {}
	d.sampleCups = (d.sampleCups or 0) + 1
	if type(d.sampleLog) ~= "table" then d.sampleLog = {} end
	d.sampleLog[k] = true
	W.db.sampleLoud = not W.FeatureSetting("sampleLoud")
	seen[k], Mod.card.title = true, Words.title
	local pill = T.Pill(Mod.card, Words.title, "dark", 80, 28)
	pill.kind = k
	W.On("CHAT_MSG_SAY", function() Mod.heard = 0 end)
	W.Mod("Features.Sample.Main").again = true
end
]==]
	local saved = sub('files = { "Main" }', 'files = { "Main" }, saved = { "sampleCups", "sampleLog" }')
	eq(list(checkWith({ [D] = saved, [M] = add(fine) }), "\n"), "", "its own tables, frames and saved settings")
	-- a comment that names a feature is no use of it, whatever is in the comment
	eq(list(checkWith({ ["Wuber/UI/Bird.lua"] = add("local x = 1 -- it's Features.BagMarks's\n--[[ Features.BagMarks\nW.SetFeature ]]") }), "\n"), "", "comments")
end)

test("features: a finished one holds no plain English, an unfinished one still may", function()
	local text = add('function Mod.Go() Mod.card.text:SetText("Cup of tea ready now") end')
	eq(list(checkWith({ ["Main.lua"] = text }), "\n"), "", "not finished: nobody reads it yet")
	local fails = list(checkWith({ ["Main.lua"] = text, ["Feature.lua"] = sub("unfinished = true,", "on = true,") }), "\n")
	ok(fails:find('Main.lua:24 the text "Cup of tea ready now" is English in every language', 1, true), fails)
end)

test("features: two branches that each add one clash only inside the written list, and writing it again settles that", function()
	local toc = read("Wuber/Wuber.toc")
	local clash = toc:gsub("(BEGIN FEATURES[^\n]*\n)", "%1<<<<<<< ours\nFeatures\\A\\Feature.lua\n=======\nFeatures\\B\\Feature.lua\n>>>>>>> theirs\n", 1)
	ok(clash ~= toc, "a clash")
	eq(FE.rewrite(clash, FE.lists(FE.scan(ROOT))["Wuber/Wuber.toc"]), toc, "written again: whole")
	eq(FE.rewrite("no marks here", "x"), nil, "without the marks nothing is written")
end)

---------------------------------------------------------------------------
-- In the game
---------------------------------------------------------------------------

-- a rider whose Wuber also has the made-up feature. opts: saved, locale, unfinished, files(list) -> list (another file list)
local function login(opts)
	opts = opts or {}
	local w = T.newWorld()
	local real = H.tocFiles
	H.tocFiles = function(addon, dir)
		local files, d = real(addon, dir)
		if addon ~= "Wuber" then return files, d end
		if opts.files then return opts.files(files), d end
		files[#files + 1], files[#files + 2] = FIX .. "Feature.lua", FIX .. "Main.lua"
		return files, d
	end
	local okd, c = pcall(T.rider, w, T.TESTCHAR, { saved = opts.saved and { Wuber = opts.saved }, locale = opts.locale,
		addonDirs = opts.files and { Wuber = H.ADDONS.Wuber } or nil,
		prepare = function(_, client)
			client.rewrite = function(_, file, text)
				if file == "Net/Base.lua" and not opts.taken then return (text:gsub('\nW%.NetKind%("Y"[^\n]*', "\n")) end -- a free letter for its message
				if file == FIX .. "Feature.lua" and opts.two then return (text:gsub('files = { "Main" }', 'files = { "Main", "Milk" }', 1)) end
				if file == FIX .. "Feature.lua" and opts.unfinished then return (text:gsub("\ton = true,", "\tunfinished = true,", 1)) end
				return text
			end
		end })
	H.tocFiles = real
	assert(okd, c)
	T.settle(w)
	return w, c, c.W, c.W.modules["Features.Sample.Main"] and c.W.Mod("Features.Sample.Main") or nil
end

local function settings(w, c)
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings()
	w:advance(1)
	return c.W.UI.settings
end

test("features: a declaration gives the start, the switch and the settings in Settings, and the search finds them", function()
	local w, c, W, Main = login()
	eq(Main.starts, 1, "started once, at login")
	eq(W.db.features, nil, "nothing saved for a player who never chose")
	eq(W.db.sampleLoud, nil, "no setting written either")
	local st = settings(w, c)
	local switch, loud = st.controls["feature.sample"], st.controls.sampleLoud
	ok(switch and switch.row, "its switch has a row")
	eq(switch.get(), true, "on, as declared")
	eq(loud.get(), true, "its setting: the declared default")
	eq(W.FeatureSetting("sampleLoud"), true, "and the feature's code reads the same")
	local Find = W.Mod("UI.Settings.Find")
	for _, q in ipairs({ "Sample feature", "zebra", "turns the sample" }) do
		local m = Find.match(q)
		ok(#m == 1 and m[1].label == "Sample feature" and m[1].key == "sound", "the search finds it by \"" .. q .. "\"")
	end
	loud.put(false, loud)
	eq(W.db.sampleLoud, false, "the setting is saved under its key")
	eq(loud.get(), false, "and read back")
	eq(W.FeatureSetting("sampleLoud"), false, "by the code too")
	switch.put(false, switch)
	eq(Main.stops, 1, "switched off: stopped at once")
	eq(W.db.features.sample, false, "the choice is saved")
	eq(W.FeatureOn("sample"), false, "off")
	switch.put(false, switch)
	eq(Main.stops, 1, "off again: nothing more")
	switch.put(true, switch)
	eq(Main.starts, 2, "on again: started")
	eq(W.db.features, nil, "as declared again: nothing to save")
	T.clean(w)
	-- the choice survives a new login
	local w2, _, W2, Main2 = login({ saved = { features = { sample = false }, sampleLoud = false } })
	eq(Main2.starts, 0, "still off after a new login")
	eq(W2.db.features.sample, false, "still saved")
	T.clean(w2)
end)

test("features: its card is on the Ride page while it is on, and leaves no gap when it is off", function()
	local w, c, W, Main = login()
	W.UI.Toggle(true)
	w:advance(3)
	ok(Main.card and H.visible(Main.card), "the card is drawn")
	W.SetFeature("sample", false)
	W.UI.Refresh(true)
	w:advance(2)
	ok(not H.visible(Main.card), "off: gone")
	eq(W.FeatureCards("home", c.env.UIParent, 300, 10, 0), 0, "off: no room taken")
	W.SetFeature("sample", true)
	local real = Main.Card
	Main.Card = function() error("broken card") end
	eq(W.FeatureCards("home", c.env.UIParent, 300, 10, 0), 0, "a card that fails takes no room and stops nothing")
	ok(tostring(W.lastError):find("broken card", 1, true), "and is reported")
	Main.Card, W.lastError = real, nil
	T.clean(w)
end)

test("features: its message is heard while it is on, and a switched-off feature hears nothing", function()
	local w, c, W, Main = login()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	local function send() d.env.C_ChatInfo.SendAddonMessage("WUBER", "Y~1~hello", "WHISPER", T.TESTCHAR:gsub(" ", "-")) w:advance(3) end
	send()
	eq(Main.heard, 1, "heard")
	W.SetFeature("sample", false)
	send()
	eq(Main.heard, 1, "off: not heard")
	eq(W.FeatureOn("sample"), false, "and the message did not switch it on")
	W.SetFeature("sample", true)
	send()
	eq(Main.heard, 2, "on again: heard once")
	T.clean(w)
end)

test("features: a message that has an owner stays the owner's (Y: the rider accepted the summon)", function()
	local w, _, W, Main = login({ taken = true })
	ok(tostring(W.lastError):find("the message Y has an owner already", 1, true), "reported: " .. tostring(W.lastError))
	W.lastError = nil
	local Queue = W.Mod("Drive.Queue")
	local real, n = Queue.heard, 0
	Queue.heard = function() n = n + 1 end
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	d.env.C_ChatInfo.SendAddonMessage("WUBER", "Y~1~hello", "WHISPER", T.TESTCHAR:gsub(" ", "-"))
	w:advance(3)
	Queue.heard = real
	eq(n, 1, "the queue heard it")
	eq(Main.heard, 0, "the feature did not")
	eq(Main.starts, 1, "the rest of the feature runs")
	T.clean(w)
end)

test("features: an unfinished one ships off, shows nothing, and only the player's own command switches it on", function()
	local w, c, W, Main = login({ unfinished = true })
	eq(W.FeatureOn("sample"), false, "off")
	eq(Main.starts, 0, "not started")
	local st = settings(w, c)
	eq(st.controls["feature.sample"], nil, "no switch in Settings")
	eq(st.controls.sampleLoud, nil, "no setting either")
	eq(#W.Mod("UI.Settings.Find").match("sample"), 0, "the search doesn't know it")
	eq(Main.card, nil, "no card")
	c:slash("/wuber feature sample on")
	eq(W.FeatureOn("sample"), true, "the command switches it on")
	eq(Main.starts, 1, "started")
	eq(W.db.features.sample, true, "saved on this PC")
	ok(list(c.chatLines, "\n"):find("sample: on", 1, true), "it says so")
	ok(list(c.chatLines, "\n"):find("sample: on (/reload)", 1, true), "Settings was built without its rows: it says what brings them")
	T.clean(w)
	-- the choice holds at the next login, and the declaration alone decides again once it is off
	local w2, c2, W2, Main2 = login({ unfinished = true, saved = { features = { sample = true } } })
	eq(Main2.starts, 1, "on at the next login")
	ok(settings(w2, c2).controls["feature.sample"], "and now its rows show")
	c2:slash("/wuber feature sample off")
	ok(list(c2.chatLines, "\n"):find("sample: off (/reload)", 1, true), "Settings still has the rows")
	eq(W2.db.features, nil, "off, as it ships: nothing saved, so it comes on by itself once it is finished")
	-- a word that is no feature is a place, as before
	eq(W2.FeatureCommand("orgrimmar"), false, "no feature of that name")
	T.clean(w2)
end)

test("features: its words are its own, in the client's language; a shared text keeps its translation", function()
	for _, c in ipairs({ { nil, "3 samples" }, { "deDE", "3 Beispiele" }, { "esMX", "3 muestras" } }) do
		local w, _, W, Main = login({ locale = c[1] })
		eq(Main.Words(3), c[2], "on a client in " .. tostring(c[1] or "enUS"))
		if c[1] == "deDE" then
			local before = W.L["Sounds"]
			ok(before ~= "Sounds", "a shared text")
			W.Locale.Add({ deDE = { ["Sounds"] = "Krach", ["Only here"] = "Nur hier" } })
			eq(W.L["Sounds"], before, "a feature can't change it")
			eq(W.L["Only here"], "Nur hier", "its own is added")
			W.Locale.Use("deDE")
			eq(W.L["Only here"], "Nur hier", "and stays when the words are filled again")
			W.Locale.Use("enUS")
			eq(W.L["Only here"], "Only here", "English shows English")
		end
		eq(W.features.sample.spec.words, nil, "the other languages are let go")
		T.clean(w)
	end
end)

test("features: a /reload with the 2.9.5 file list (no feature file loads) leaves a working Wuber that asks for a restart", function()
	local w, c, W = login({ files = function(files)
		local old = {}
		for _, f in ipairs(files) do
			if not f:find("^Features/") then old[#old + 1] = f end
			if f == "FX/Emblem.lua" then old[#old + 1] = "UI/BagMarks.lua" end -- listed then, gone now
		end
		return old
	end })
	eq(#W.features, 0, "no feature is there")
	local expected = {}
	for _, module in ipairs(W.FEATURE_PARTS) do expected[#expected + 1] = module:gsub("%.", "_") end
	ok(#expected > 0, "features are listed in the current build")
	table.sort(expected)
	eq(list(W.MissingParts(), ","), list(expected, ","), "every declared feature module is missing")
	local st = settings(w, c)
	ok(st.controls.sound, "Settings is built")
	c.W.UI.CloseSettings()
	W.UI.Refresh(true)
	w:advance(2)
	c:slash("/wuber feature bagmarks off")
	eq(W.db.features, nil, "nothing to switch")
	T.clean(w)
end)

test("features: a second file that a /reload did not load keeps the whole feature off", function()
	local w, _, W, Main = login({ two = true })
	ok(Main, "the first file is there")
	eq(Main.starts, 0, "not started")
	eq(W.features.sample.running, false, "off until the restart")
	T.clean(w)
end)

test("features: half a feature (its declaration without its code) does nothing", function()
	local w, _, W = login({ files = function(files)
		files[#files + 1] = FIX .. "Feature.lua"
		return files
	end })
	eq(W.features.sample.running, false, "not started")
	eq(W.FeatureCards("home", nil, 1, 1, 1), 0, "no card")
	W.SetFeature("sample", false)
	W.SetFeature("sample", true)
	T.clean(w)
end)
