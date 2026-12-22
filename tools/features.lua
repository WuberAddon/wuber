-- tools/features.lua: the feature folders (docs/FEATURES.md). A feature is one folder, Wuber/Features/<Name>/, that declares
-- itself once in its Feature.lua; this tool reads the declarations and holds everybody to them.
--
--   lua5.1 tools/features.lua            what each feature is, its switch, settings, cards, messages and tests
--   lua5.1 tools/features.lua --check    FAIL lines, exit 1 (tools/check.lua runs the same check)
--   lua5.1 tools/features.lua --write    write the two generated lists: the end of Wuber/Wuber.toc (load order) and W.FEATURE_PARTS
--                                        in Wuber/Core/Registry.lua (what a /reload may be missing). Two branches that each add a
--                                        feature clash only inside those lists: run this again on the merged tree and it is settled.
--   loadfile("tools/features.lua")("--lib")   the functions, for tests/run.lua, check.lua, map.lua, tests-for.lua and the tests
--
-- A declaration is data: it is run with nothing but W.Module and W.Feature in reach, so it cannot do anything else while it loads.
-- Pure Lua 5.1; the folder is listed with one `dir` or `find`.

local LIB = {}

LIB.PAGES = { riding = true, driving = true, map = true, sound = true, window = true } -- the Settings pages a row may go on
LIB.PLACES = { home = true }                                                          -- the screens a card may go on
-- what a feature's code may call while the file loads: that part runs for every player, switched off or not
LIB.LOAD_OK = { ["W.Module"] = true, ["W.Mod"] = true, ["W.LWords"] = true }
LIB.LOCALES = { "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
-- every field a declaration may have, and its type
local FIELDS = { id = "string", folder = "string", about = "string", on = "boolean", unfinished = "boolean", files = "table",
	globals = "table", switch = "table", settings = "table", saved = "table", cards = "table", messages = "table", words = "table" }
local ROW = { page = "string", label = "string", sub = "string", tip = "string", find = "string" }
local SETTING = { key = "string", default = "boolean" }
for k, v in pairs(ROW) do SETTING[k] = v end
local MESSAGE = { kind = "string", heard = "string", channel = "boolean", whisperToo = "boolean", limit = "string" }
-- who may switch a feature: its own settings row and the typed command (never anything that hears another player).
-- The words that do it, and the files that may say them
local SWITCHERS = {
	{ "%f[%w_]SetFeature%f[^%w_]", { ["Core/Registry.lua"] = true, ["UI/Settings/Rows.lua"] = true } },
	{ "%f[%w_]FeatureCommand%f[^%w_]", { ["Core/Registry.lua"] = true, ["UI/Commands.lua"] = true } },
	{ "%.%s*features%f[^%w_]", { ["Core/Registry.lua"] = true, ["UI/Settings/Rows.lua"] = true } }, -- (W.db.features, W.features)
	{ "%[%s*[\"']features[\"']%s*%]", { ["Core/Registry.lua"] = true } },
}
local function switches(src, file)
	for _, s in ipairs(SWITCHERS) do if src:find(s[1]) and not s[2][file] then return true end end
	return false
end

local function readAll(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return (s:gsub("\r\n", "\n"))
end

-- every .lua file under Wuber/Features, as "<Name>/<rest>", sorted
local function listDisk(root)
	local dir = root .. "/Wuber/Features"
	local windows = package.config:sub(1, 1) == "\\"
	local p = io.popen(windows and ('dir /b /s /a-d "' .. dir:gsub("/", "\\") .. '\\*.lua" 2>nul')
		or ('find "' .. dir .. '" -type f -name "*.lua" 2>/dev/null'))
	local out = {}
	for line in (p and p:read("*a") or ""):gmatch("[^\r\n]+") do
		out[#out + 1] = line:gsub("\\", "/"):match("^.*/Wuber/Features/(.+)$")
	end
	if p then p:close() end
	table.sort(out)
	return out
end

-- where files come from: the disk, or a test's own (opts.files: the list, opts.read(path from the root) -> text or nil for the disk's)
local function source(root, opts)
	opts = opts or {}
	return opts.files or listDisk(root), function(path)
		return opts.read and opts.read(path) or readAll(root .. "/" .. path)
	end
end

-- a declaration's table, or nil and why
function LIB.declaration(text, name)
	local chunk, err = loadstring(text or "", "=" .. name)
	if not chunk then return nil, "does not compile: " .. tostring(err) end
	setfenv(chunk, {})
	local spec, n = nil, 0
	local ok, why = pcall(chunk, "Wuber", { Module = function() return {} end, Feature = function(s) spec, n = s, n + 1 end })
	if not ok then return nil, "a declaration is data only (W.Module and one W.Feature): " .. tostring(why) end
	if n ~= 1 or type(spec) ~= "table" then return nil, "declares " .. n .. " features: one W.Feature({ ... }), please" end
	return spec
end

-- only 1, 2, 3 ... as names, each value of this type?
local function plainList(t, kind)
	local n = 0
	for k, v in pairs(t) do
		if type(k) ~= "number" or type(v) ~= kind then return false end
		n = n + 1
	end
	return n == #t
end
local function textsOnly(t)
	for k, v in pairs(t) do if type(k) ~= "string" or type(v) ~= "string" then return false end end
	return true
end

-- is it put together as docs/FEATURES.md says? -> what is wrong, in plain sentences (nothing else may read a wrong one)
function LIB.shape(spec)
	local out = {}
	local function bad(what) out[#out + 1] = what end
	local function fields(t, known, where)
		for k, v in pairs(t) do
			if known[k] == nil then bad(where .. "unknown field `" .. tostring(k) .. "`")
			elseif type(v) ~= known[k] then bad(where .. "`" .. k .. "` is a " .. known[k]) end
		end
	end
	fields(spec, FIELDS, "")
	local function part(name) return type(spec[name]) == "table" and spec[name] or {} end
	fields(part("switch"), ROW, "switch: ")
	for name, known in pairs({ settings = SETTING, messages = MESSAGE }) do
		if not plainList(part(name), "table") then bad("`" .. name .. "` is a list of tables, each in its own braces: " .. name .. " = { { ... } }")
		else for _, r in ipairs(part(name)) do fields(r, known, name .. ": ") end end
	end
	for _, name in ipairs({ "files", "globals", "saved" }) do
		if not plainList(part(name), "string") then bad("`" .. name .. "` is a list of names: " .. name .. ' = { "Name" }') end
	end
	for _, name in ipairs(plainList(part("files"), "string") and part("files") or {}) do
		if not name:find("^%a[%w_]*$") then bad("`files`: \"" .. name .. "\" is not a file's name without .lua (a feature is one folder with no code in folders inside it)") end
	end
	if not textsOnly(part("cards")) then bad('`cards` names a function for each place: cards = { home = "Card" }') end
	for loc, t in pairs(part("words")) do
		if type(t) ~= "table" or not textsOnly(t) then
			bad("`words`: " .. tostring(loc) .. ' is a table of English text to translation: { ["Tea time"] = "Teezeit" }')
		end
	end
	return out
end

-- -> list, sorted by folder, of { folder, spec, why (no spec), code = { its files in load order }, tests = { ... }, disk = set }
-- (code and tests: paths from Wuber/Features/<Name>/)
function LIB.scan(root, opts)
	local files, read = source(root, opts)
	local list, byName = {}, {}
	for _, path in ipairs(files) do
		local folder, rest = path:match("^([^/]+)/(.+)$")
		if folder then
			local f = byName[folder]
			if not f then
				f = { folder = folder, code = {}, tests = {}, disk = {} }
				byName[folder] = f
				list[#list + 1] = f
			end
			f.disk[rest] = true
			if rest:find("^tests/[%w_]+_test%.lua$") then f.tests[#f.tests + 1] = rest end
		end
	end
	table.sort(list, function(a, b) return a.folder < b.folder end)
	for _, f in ipairs(list) do
		f.spec, f.why = LIB.declaration(read("Wuber/Features/" .. f.folder .. "/Feature.lua"), f.folder .. "/Feature.lua")
		if not f.disk["Feature.lua"] then f.spec, f.why = nil, "has no Feature.lua" end
		f.code[1] = "Feature.lua"
		for _, name in ipairs(f.spec and type(f.spec.files) == "table" and f.spec.files or {}) do f.code[#f.code + 1] = tostring(name) .. ".lua" end
	end
	return list
end

-- the test parts of all features, as tests/run.lua names them: { part = "features/<Name>/<x>_test", path = "Wuber/Features/..." }
function LIB.tests(root, opts)
	local out = {}
	for _, f in ipairs(LIB.scan(root, opts)) do
		for _, t in ipairs(f.tests) do
			out[#out + 1] = { part = "features/" .. f.folder .. "/" .. t:match("^tests/(.+)%.lua$"), path = "Wuber/Features/" .. f.folder .. "/" .. t, folder = f.folder }
		end
	end
	return out
end

-- "Features/<Name>/" -> the game's names only that feature reads (tools/check.lua, instead of tools/globals-baseline.txt)
function LIB.globals(list)
	local out = {}
	for _, f in ipairs(list) do
		local set = {}
		for _, n in ipairs(f.spec and type(f.spec.globals) == "table" and f.spec.globals or {}) do set[n] = true end
		out["Features/" .. f.folder .. "/"] = set
	end
	return out
end

---------------------------------------------------------------------------
-- The two generated lists
---------------------------------------------------------------------------

local TOC, PARTS = "Wuber/Wuber.toc", "Wuber/Core/Registry.lua"
local BLOCK = "(BEGIN FEATURES[^\n]*\n)(.-)([^\n]*END FEATURES)"

function LIB.lists(list)
	local toc, parts = {}, { "W.FEATURE_PARTS = {" }
	for _, f in ipairs(list) do
		local names = {}
		for i, file in ipairs(f.code) do
			toc[#toc + 1] = "Features\\" .. f.folder .. "\\" .. file
			names[i] = '"Features.' .. f.folder .. "." .. file:gsub("%.lua$", "") .. '",'
		end
		parts[#parts + 1] = "\t" .. table.concat(names, " ")
	end
	parts[#parts + 1] = "}"
	return { [TOC] = table.concat(toc, "\n") .. (#toc > 0 and "\n" or ""), [PARTS] = table.concat(parts, "\n") .. "\n" }
end

-- the text with its list written new (whatever stood between the marks goes, a merge's conflict marks too), or nil without the marks
function LIB.rewrite(text, body)
	local a, b, c = text:match(BLOCK)
	if not a then return nil end
	local s, e = text:find(BLOCK)
	return text:sub(1, s - 1) .. a .. body .. c .. text:sub(e + 1), b == body
end

function LIB.write(root)
	for path, body in pairs(LIB.lists(LIB.scan(root))) do
		local text = assert(readAll(root .. "/" .. path), path)
		local new, same = LIB.rewrite(text, body)
		assert(new, path .. ": the BEGIN FEATURES / END FEATURES lines are gone")
		if not same then
			local f = assert(io.open(root .. "/" .. path, "wb"))
			f:write(new)
			f:close()
		end
		print(path .. (same and ": already right" or ": written"))
	end
end

---------------------------------------------------------------------------
-- The check
---------------------------------------------------------------------------

-- What a code file does that a feature may not (src: its text; spec: its declaration, of the right shape) -> { { line, what } }
local function misdeeds(CHECK, src, folder, spec)
	local out = {}
	local settings, saved = {}, {}
	for _, r in ipairs(spec.settings or {}) do settings[r.key or ""] = true end
	for _, k in ipairs(spec.saved or {}) do saved[k] = true end
	local function add(line, what) out[#out + 1] = { line, what } end
	CHECK.origins(src, function(kind, base, key, line, top)
		if kind == "call" then
			if top and not LIB.LOAD_OK[base or ""] then
				add(line, "calls " .. (base or "a function") .. " while the file loads: that runs for every player, also with the feature switched off. Do it in Mod.Start")
			end
		elseif base == "W.db" then
			if kind == "read" and key and settings[key] then add(line, "reads W.db." .. key .. ', which is nil until the player changes it: W.FeatureSetting("' .. key .. '")')
			elseif kind == "set" and not (key and (settings[key] or saved[key])) then
				add(line, "writes the saved setting " .. (key or "[...]") .. ", which it does not declare (`settings` or `saved`)")
			end
		elseif kind == "set" and base then
			local mod, inDB = base:match("^mod:([%w_%.]+)"), base:match("^W%.db%.([^%.]+)")
			local own = mod and (mod .. "."):find("Features." .. folder .. ".", 1, true) == 1 or inDB and saved[inDB]
			if (mod or base == "W" or base:find("^W%.")) and not own then
				add(line, "writes " .. base:gsub("^mod:", "") .. "." .. (key or "[...]") .. ": a feature changes only its own tables, never another part of Wuber")
			end
		end
	end)
	return out
end

local function defines(src, name)
	return type(name) == "string" and (src:find("function Mod%." .. name .. "%s*%(") or src:find("Mod%." .. name .. "%s*=")) ~= nil
end

-- the words a feature shows, against its own `words` and the shared language files. -> FAIL texts
local function checkWords(root, f, texts, read)
	local I18N = assert(loadfile(root .. "/tools/i18n/i18n.lua"))("--lib")
	local keys, byKey, few = I18N.keysOf(texts)
	local function label(r)
		for _, field in ipairs({ "label", "sub", "tip", "find" }) do
			local t = type(r) == "table" and r[field]
			if type(t) == "string" and t ~= "" and not byKey[t] then
				byKey[t] = { key = t, file = "Feature.lua", line = 0, kind = "L", uses = 1, where = {} }
				keys[#keys + 1] = byKey[t]
			end
		end
	end
	label(f.spec.switch)
	for _, r in ipairs(f.spec.settings or {}) do label(r) end
	local words = f.spec.words or {}
	local out = {}
	for loc in pairs(words) do
		local known = false
		for _, l in ipairs(LIB.LOCALES) do known = known or l == loc end
		if not known then out[#out + 1] = "words: no language " .. tostring(loc) end
	end
	if #keys == 0 and next(words) == nil then return out end
	for _, loc in ipairs(LIB.LOCALES) do
		local shared = I18N.parseFile(read("Wuber/Locales/" .. loc .. ".lua")).entries
		local own = type(words[loc]) == "table" and words[loc] or {}
		local want, wantFew = {}, {}
		for _, k in ipairs(keys) do if not shared[k.key] then want[#want + 1] = k end end
		for _, k in ipairs(few) do if not shared[k] then wantFew[#wantFew + 1] = k end end
		-- (as a language file, so tools/i18n/i18n.lua judges both alike: formats, colour codes, line breaks, a key too many or too few)
		local lines, sorted = { "local _, W = ...", "W.LocalePacks = {}", "W.LocalePacks." .. loc .. " = function(L)" }, {}
		for key in pairs(own) do sorted[#sorted + 1] = tostring(key) end
		table.sort(sorted)
		for _, key in ipairs(sorted) do
			if shared[key] then out[#out + 1] = loc .. ": " .. I18N.quote(key) .. " is in Wuber/Locales already, and that one is shown: take it out"
			else lines[#lines + 1] = "\tL[" .. I18N.quote(key) .. "] = " .. I18N.quote(tostring(own[key])) end
		end
		lines[#lines + 1] = "end\n"
		for _, why in ipairs((I18N.checkFile(loc, table.concat(lines, "\n"), want, wantFew, {}))) do
			-- (nobody reads an unfinished feature yet: its translations may still be missing)
			if not (f.spec.unfinished and why:find(": missing key ", 1, true)) then out[#out + 1] = "words: " .. why end
		end
	end
	return out
end

-- opts as LIB.scan. -> list of "FAIL file:line what"
function LIB.check(root, opts)
	local _, read = source(root, opts)
	local CHECK = assert(loadfile(root .. "/tools/check.lua"))("--lib")
	local I18N = assert(loadfile(root .. "/tools/i18n/i18n.lua"))("--lib")
	local code = CHECK.code -- (without its comments)
	local list = LIB.scan(root, opts)
	local fails = {}
	local function fail(file, what, line) fails[#fails + 1] = "FAIL " .. file .. ":" .. (line or 0) .. " " .. what end

	-- the rest of the addon, without comments: a feature may be missing (a /reload after an update), so nothing outside may name it
	local rest, features = {}, {}
	for line in (read(TOC) or ""):gmatch("[^\n]+") do
		local file = line:match("^([^#].*%.lua)%s*$")
		file = file and file:gsub("\\", "/")
		local text = file and not file:find("^Locales/") and read("Wuber/" .. file)
		if text then
			local list2 = file:find("^Features/") and features or rest
			list2[#list2 + 1] = { file = file, src = code(file == "Core/Registry.lua" and LIB.rewrite(text, "") or text) }
		end
	end
	local kinds = {} -- message letter -> who has it
	for _, r in ipairs(rest) do
		if r.src:find("Features%.%u") or r.src:find("Features[/\\]") then
			if r.file ~= "Core/Registry.lua" then fail(r.file, "names a feature's file: the rest of Wuber must work without it (docs/FEATURES.md)") end
		end
		if switches(r.src, r.file) then
			fail(r.file, "switches a feature: only its Settings row and /wuber feature may (W.SetFeature), never anything another player sends")
		end
		for k in r.src:gmatch("NetKind%(%s*\"(%u)\"") do kinds[k] = kinds[k] or r.file end
		if r.file == "Net/Base.lua" then
			for k in (r.src:match("local KINDS = (%b{})") or ""):gmatch("(%u) = true") do kinds[k] = r.file end
		end
	end

	local ids, keys = {}, {}
	for _, f in ipairs(list) do
		local dir = "Wuber/Features/" .. f.folder .. "/"
		local function bad(what) fail(dir .. "Feature.lua", what) end
		local spec = f.spec
		if not f.folder:find("^%u%w*$") then bad("the folder's name is letters and digits, a capital first") end
		if not spec then
			bad(f.why)
		else
			local wrong = LIB.shape(spec)
			for _, why in ipairs(wrong) do bad(why) end
			local typesOk = #wrong == 0
			if type(spec.id) ~= "string" or not spec.id:find("^%l[%l%d]*$") then bad("`id` is small letters and digits, a letter first") typesOk = false
			elseif ids[spec.id] then bad("the id " .. spec.id .. " is " .. ids[spec.id] .. "'s") else ids[spec.id] = f.folder end
			if spec.folder ~= f.folder then bad("`folder` is not the name of its folder") end
			if type(spec.about) ~= "string" or #spec.about < 20 then bad("`about` says in a sentence what it does (it is the documentation)") end
			if spec.on == nil and not spec.unfinished then bad("`on` says whether a player who never chose has it: true or false") end
			if spec.on and spec.unfinished then bad("`unfinished` is off for everybody until they switch it on: not with `on = true`") end
			if type(spec.files) ~= "table" or #spec.files == 0 then bad("`files` lists its code, the one with Mod.Start first") typesOk = false end
			local listed = { ["Feature.lua"] = true }
			for i = 2, #f.code do
				listed[f.code[i]] = true
				if not f.disk[f.code[i]] then bad("`files` names " .. f.code[i] .. ", which is not there") end
			end
			for file in pairs(f.disk) do
				if not listed[file] and not file:find("^tests/") then bad(file .. " is not in `files`, so it would never load") end
			end
			if #f.tests == 0 then bad("has no test: tests/<what>_test.lua in its own folder") end
			for _, t in ipairs(f.tests) do
				local text = read(dir .. t) or ""
				local fn, err = loadstring(text, "=" .. t)
				if not fn then fail(dir .. t, "does not compile: " .. tostring(err))
				elseif not code(text):gsub("function%s+test%s*%(", ""):find("%f[%w_]test%s*%(") then fail(dir .. t, "holds no test: test(\"<what it promises>\", function() ... end)") end
			end

			-- (its own files, comments out: the functions the declaration names, and no other feature)
			local texts, main = {}, ""
			for i = 2, #f.code do
				local raw = read(dir .. f.code[i])
				if raw then
					texts[#texts + 1] = { file = f.code[i], text = raw }
					local src = code(raw)
					if i == 2 then main = src end
					for other in src:gmatch("Features[%./\\]+(%u%w*)") do
						if other ~= f.folder then fail(dir .. f.code[i], "names the feature " .. other .. ": it may be missing or switched off") end
					end
					if switches(src, "") then fail(dir .. f.code[i], "switches a feature: only the player does") end
					if src:find("NetKind", 1, true) then fail(dir .. f.code[i], "names NetKind: a message is declared (`messages`), so that its letter has one owner") end
					if typesOk then
						for _, m in ipairs(misdeeds(CHECK, raw, f.folder, spec)) do fail(dir .. f.code[i], m[2], m[1]) end
					end
					for _, s in ipairs(spec.unfinished and {} or I18N.strings(raw)) do
						local group = I18N.classify(f.code[i], s)
						if group == "static" or group == "format" then
							fail(dir .. f.code[i], "the text " .. I18N.quote(s.text) .. " is English in every language: W.L, W.Lf or W.Plural, and its translations in `words`", s.line)
						end
					end
				end
			end
			if typesOk then
				local first = f.code[2]
				local function needs(name, why) if not defines(main, name) then bad(first .. " has no Mod." .. tostring(name) .. ": " .. why) end end
				needs("Start", "it runs at login, or when the player switches the feature on")
				local function row(r, where)
					if not LIB.PAGES[r.page or ""] then bad(where .. "no Settings page `" .. tostring(r.page) .. "`") end
					if not r.label or not r.tip then bad(where .. "a row has a `label` and a `tip`") end
				end
				if spec.switch then
					row(spec.switch, "switch: ")
					needs("Stop", "a feature with a switch stops at once when it is switched off")
				end
				local function own(key, where)
					if not key:find("^%a[%w]*$") then bad(where .. "`key` (its name in the saved settings) is letters and digits")
					elseif keys[key] then bad(where .. "the key " .. key .. " is " .. keys[key] .. "'s")
					else
						keys[key] = f.folder
						for _, o in ipairs(rest) do
							if o.src:find("[%.\"]" .. key .. "%f[^%w_]") or o.src:find("%f[%w_]" .. key .. "%s*=") then
								-- (any name counts, a local too: telling them apart would miss a real one)
								bad(where .. "the key " .. key .. " is already used in " .. o.file .. ", and a saved setting has one owner: put the feature's name in front, "
									.. spec.id .. key:sub(1, 1):upper() .. key:sub(2))
								break
							end
						end
					end
				end
				for _, r in ipairs(spec.settings or {}) do
					row(r, "settings: ")
					if r.default == nil then bad("settings: `default` is true or false") end
					own(r.key or "", "settings: ")
				end
				for _, key in ipairs(spec.saved or {}) do own(key, "saved: ") end
				for place, draw in pairs(spec.cards or {}) do
					if not LIB.PLACES[place] then bad("cards: no place `" .. tostring(place) .. "`") end
					needs(draw, "it draws the card on " .. tostring(place))
				end
				for _, m in ipairs(spec.messages or {}) do
					if not (m.kind or ""):find("^%u$") then bad("messages: `kind` is one capital letter")
					elseif kinds[m.kind] then bad("messages: the letter " .. m.kind .. " is already used by " .. kinds[m.kind])
					else kinds[m.kind] = dir .. "Feature.lua" end
					needs(m.heard, "it hears the message " .. tostring(m.kind))
					if not m.limit then bad("messages: `limit` says how often it is sent at most") end
				end
				for _, why in ipairs(checkWords(root, f, texts, read)) do bad(why) end
			end
		end
	end

	for path, body in pairs(LIB.lists(list)) do
		local new, same = LIB.rewrite(read(path) or "", body)
		if not new then fail(path, "the BEGIN FEATURES / END FEATURES lines are gone")
		elseif not same then fail(path, "its list of features is behind the folders: lua5.1 tools/features.lua --write") end
	end
	table.sort(fails)
	return fails, list
end

---------------------------------------------------------------------------
-- The documentation
---------------------------------------------------------------------------

-- Markdown lines, one feature each (this tool's plain output; ARCHITECTURE.md through tools/map.lua)
function LIB.docs(list)
	local out = {}
	for _, f in ipairs(list) do
		local s = f.spec and #LIB.shape(f.spec) == 0 and f.spec or { about = f.spec and "its declaration is wrong: lua5.1 tools/features.lua --check" }
		local bits = { s.unfinished and "unfinished, off (`/wuber feature " .. tostring(s.id) .. " on`)" or s.on and "on" or "off until switched on" }
		if s.switch then bits[#bits + 1] = "switch: Settings, " .. tostring(s.switch.page) .. ', "' .. tostring(s.switch.label) .. '"' end
		for _, r in ipairs(s.settings or {}) do
			bits[#bits + 1] = "setting `" .. tostring(r.key) .. "`: Settings, " .. tostring(r.page) .. ', "' .. tostring(r.label) .. '" (' .. (r.default and "on" or "off") .. ")"
		end
		if s.saved then bits[#bits + 1] = "saves " .. table.concat(s.saved, ", ") end
		for place in pairs(s.cards or {}) do bits[#bits + 1] = "card on " .. place end
		for _, m in ipairs(s.messages or {}) do bits[#bits + 1] = "message " .. tostring(m.kind) .. ": " .. tostring(m.limit) end
		bits[#bits + 1] = #f.tests .. (#f.tests == 1 and " test file" or " test files")
		out[#out + 1] = "- `Wuber/Features/" .. f.folder .. "/` (`" .. tostring(s.id) .. "`): " .. tostring(s.about or f.why) .. " [" .. table.concat(bits, "; ") .. "]"
	end
	return out
end

if ... == "--lib" then return LIB end

local root = ((arg and arg[0] or "tools/features.lua"):gsub("\\", "/"):match("^(.*)/tools/[^/]*$")) or "."
local flag = arg and arg[1]
if flag == "--write" then
	LIB.write(root)
elseif flag == "--check" then
	local fails, list = LIB.check(root)
	for _, l in ipairs(fails) do print(l) end
	print(("features: %d, %d failures"):format(#list, #fails))
	os.exit(#fails == 0 and 0 or 1)
elseif flag == nil then
	for _, l in ipairs(LIB.docs(LIB.scan(root))) do print(l) end
else
	io.stderr:write("usage: lua5.1 tools/features.lua [--check | --write]\n")
	os.exit(2)
end
