-- The gallery's declared screens: tests/gallery/screens/<id>.lua, one small file a screen, found by looking in the folder (no
-- list to edit, so screens built side by side never clash). tests/gallery/README.md says how to write one.
--   local Declared = assert(loadfile("tests/gallery/declared.lua"))(H, root)
--   Declared.list()              -> the declarations, sorted by id; Declared.problems: { "<file>: <what is wrong>" }
--   Declared.shots()             -> { { id = "trips.empty", side, title, views, decl, state } ... }
--   Declared.forFile("UI/Rider/Trips.lua") -> { "trips." ... }, own: what a changed file under Wuber/ draws; own: it draws nothing else (the
--                                   screen's own file: named after it, and no other file of Wuber's uses its module)
--   Declared.use(folder)         -> another folder than tests/gallery/screens (tools/layout-check.lua --declared, for tests)
local H, root = ...
local Declared = { problems = {} }
local Words = assert(loadfile(root .. "/tests/gallery/words.lua"))({ plain = tostring })
local folder, list = root .. "/tests/gallery/screens", nil
function Declared.use(path) folder, list, Declared.problems = path:gsub("\\", "/"), nil, {} end

local VIEWS = { folded = true, unfolded = true }
local SIDES = { rider = true, driver = true, settings = true }
-- field -> the type it has ("list" = a table with at least one entry); a field that is not here is a typing mistake
local SCREEN = { id = "string", title = "string", side = "string", files = "list", parent = "any", frame = "function", data = "function",
	open = "function", states = "list", views = "list", class = "string", spot = "string", name = "string", fresh = "boolean", words = "table", allow = "list" }
local ALLOW = { kind = "string", reason = "string", known = "string", key = "string", detail = "string", state = "string", locale = "string", words = "list" }
-- the problems that are about words: an exception names the very words, or it would also hide the next line that is cut in the same file
local OF_WORDS = { cut = true, overlap = true, under = true, clipped = true, spill = true, pill = true, art = true, straddle = true }
local STATE = { id = "string", title = "string", data = "any", after = "function", shows = "list", views = "list", words = "table" }

local function fits(v, want)
	if want == "any" then return true end
	if want == "list" then return type(v) == "table" and #v > 0 end
	return type(v) == want
end

local function fields(t, allowed, where, bad)
	for k, v in pairs(t) do
		if not allowed[k] then bad(where .. "unknown field " .. tostring(k))
		elseif not fits(v, allowed[k]) then bad(where .. tostring(k) .. " must be a " .. allowed[k] .. (allowed[k] == "list" and " with something in it" or "")) end
	end
end

local function badView(list)
	for _, v in ipairs(type(list) == "table" and list or {}) do if not VIEWS[v] then return tostring(v) end end
end

-- does this key take whatever stands in the file? (asked with a name no screen has)
local function takesAll(key, files)
	for _, f in ipairs(files) do
		local base = tostring(f):gsub("^.*/", "")
		for _, maker in ipairs({ "", "(Tokens.lua)", "(Widgets.lua)", "(Forms.lua)" }) do
			local name = base .. ":1" .. maker .. " zqzq"
			for _, k in ipairs({ name .. " cut", name .. " x " .. name, name .. " outside " .. name, name .. " covered by " .. name }) do
				local good, at = pcall(string.find, k, key)
				if not good or at then return true end
			end
		end
	end
	return false
end

-- what is wrong with one entry of the allow list
local function badAllow(a, d, states)
	if type(a.state) ~= "string" then return "needs the state it is for (or several: \"empty,first\")" end
	for s in a.state:gmatch("[^,%s]+") do if not states[s] then return "no state called " .. s end end
	for _, x in ipairs(type(a.words) == "table" and a.words or {}) do local why = Words.bad(x) if why then return "words: " .. why end end
	if OF_WORDS[a.kind] and not a.words then return "a " .. a.kind .. " exception names its words: words = { \"No trips yet\" }" end
	if not a.words and not a.key then return "needs a key (or words): what it is about" end
	if type(a.key) == "string" and takesAll(a.key, type(d.files) == "table" and d.files or {}) then return "its key takes the whole file: name the frame or the field" end
end

-- what is wrong with a declaration (a list, empty when it is fine). name: the file's name without .lua
function Declared.check(d, name)
	local out = {}
	local function bad(s) out[#out + 1] = s end
	if type(d) ~= "table" then return { "must return a table" } end
	fields(d, SCREEN, "", bad)
	if d.id ~= name then bad("id must be the file's name (" .. tostring(name) .. ")") end
	if not tostring(name):find("^[%l][%l%d_]*$") then bad("the name takes small letters, digits and _ only") end
	if d.side and not SIDES[d.side] then bad("side is rider, driver or settings") end
	for _, k in ipairs({ "files", "frame", "open", "states" }) do if d[k] == nil then bad(k .. " is missing") end end
	if type(d.parent) == "string" and d.parent ~= "window" and d.parent ~= "screen" then bad('parent is "window", "screen" or a function that returns the frame') end
	if d.parent ~= nil and type(d.parent) ~= "string" and type(d.parent) ~= "function" then bad('parent is "window", "screen" or a function that returns the frame') end
	if badView(d.views) then bad("views are folded and unfolded, not " .. badView(d.views)) end
	for _, f in ipairs(type(d.files) == "table" and d.files or {}) do
		if type(f) ~= "string" or not H.exists(H.ADDONS.Wuber .. "/" .. f) then bad("files: no Wuber/" .. tostring(f)) end
	end
	for i, a in ipairs(type(d.allow) == "table" and d.allow or {}) do
		local why = type(a) == "table" and (a.reason or a.known)
		if type(a) ~= "table" or type(a.kind) ~= "string" or type(why) ~= "string" or #why < 10 then bad("allow[" .. i .. "] needs a kind and a reason (or known = a problem not fixed yet)")
		else fields(a, ALLOW, "allow[" .. i .. "]: ", bad) end
	end
	local seen = {}
	for i, s in ipairs(type(d.states) == "table" and d.states or {}) do
		if type(s) ~= "table" then bad("states[" .. i .. "] must be a table")
		else
			fields(s, STATE, "states[" .. i .. "]: ", bad)
			if type(s.id) ~= "string" or not s.id:find("^[%l%d][%l%d_]*$") then bad("states[" .. i .. "] needs an id of small letters, digits and _")
			elseif seen[s.id] then bad("two states called " .. s.id)
			else seen[s.id] = true end
			if badView(s.views) then bad("states[" .. i .. "]: views are folded and unfolded, not " .. badView(s.views)) end
			for _, x in ipairs(type(s.shows) == "table" and s.shows or {}) do local why = Words.bad(x, true) if why then bad("states[" .. i .. "]: shows: " .. why) end end
		end
	end
	for i, a in ipairs(type(d.allow) == "table" and d.allow or {}) do
		local why = type(a) == "table" and type(a.kind) == "string" and badAllow(a, d, seen)
		if why then bad("allow[" .. i .. "]: " .. why) end
	end
	return out
end

function Declared.list()
	if list then return list end
	list = {}
	for _, path in ipairs(H.listFiles(folder, "lua")) do
		local name = path:match("([^/\\]+)%.lua$")
		local chunk, why = loadfile(path)
		local ok, d = false, why
		if chunk then ok, d = pcall(chunk) end
		if not ok then Declared.problems[#Declared.problems + 1] = name .. ".lua: " .. tostring(d)
		else
			local bad = Declared.check(d, name)
			for _, b in ipairs(bad) do Declared.problems[#Declared.problems + 1] = name .. ".lua: " .. b end
			if #bad == 0 then
				d.path = path:gsub("\\", "/")
				list[#list + 1] = d
			end
		end
	end
	return list
end

function Declared.shots()
	local out = {}
	for _, d in ipairs(Declared.list()) do
		for _, s in ipairs(d.states) do
			out[#out + 1] = { id = d.id .. "." .. s.id, side = d.side or "rider", title = (d.title or d.id) .. ": " .. (s.title or s.id),
				views = s.views or d.views or { "folded", "unfolded" }, decl = d, state = s }
		end
	end
	return out
end

-- the file's module is named in no other file of Wuber's
local function usedByNobody(rel)
	local name = '"' .. rel:gsub("%.lua$", ""):gsub("/", ".") .. '"'
	local function read(f)
		local fh = io.open(H.ADDONS.Wuber .. "/" .. f, "rb")
		local text = fh and fh:read("*a") or ""
		if fh then fh:close() end
		return text
	end
	for f in read("Wuber.toc"):gsub("\\", "/"):gmatch("[^\r\n]+%.lua") do
		if f ~= rel and read(f):find(name, 1, true) then return false end
	end
	return true
end

function Declared.forFile(rel)
	local out, own = {}, false
	rel = tostring(rel):gsub("\\", "/")
	for _, d in ipairs(Declared.list()) do
		for _, f in ipairs(d.files) do
			if f == rel then
				out[#out + 1] = d.id .. "."
				own = own or rel:match("([^/]+)%.lua$"):lower() == d.id
				break
			end
		end
	end
	return out, own and usedByNobody(rel)
end

return Declared
