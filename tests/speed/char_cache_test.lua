-- tests/speed/char_cache_test.lua: the driver's settings (DR.char()) found once, checked from flat lists, give the answers the
-- long way gave. DR.char() used to call W.Char() at every ask (find the saved data, the key, the entry, then walk every
-- default with pairs()) and walk the engine's keys again; now the table found is used again while the saved data, the
-- character, the entry, W.Char and both default tables are the same, and every key is checked in one pass over flat lists.
-- A default taken away later comes back when it is read (the entry's metatable), as it came back at the next ask.
-- The old code is copied here as the reference: after every change a caller could make (a default taken away, a value of
-- the wrong type, an unsound price, mode or crew, saved data from an older version, the entry replaced, a settings reset,
-- another character, a /reload, a default added), the table DR.char() hands back is the saved entry and holds exactly
-- what the old code made of a copy of the same table; W.Char() answers the same table.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- the old W.Char() fill and DR.char() checks, word for word, run on a copy
local function oldFill(c, defaults)
	for k, v in pairs(defaults) do
		if c[k] == nil then
			if type(v) == "table" then
				local copy = {}
				for kk, vv in pairs(v) do copy[kk] = vv end
				c[k] = copy
			else
				c[k] = v
			end
		end
	end
end

local function oldChar(W, DR, c)
	oldFill(c, W.CHAR_DEFAULTS)
	for k, def in pairs(DR.CHAR_KEYS) do
		if type(c[k]) ~= type(def) then c[k] = def end
	end
	if type(c.crew) ~= "table" then c.crew = {} end
	local bad = #c.crew > 8
	for _, m in ipairs(c.crew) do
		if type(m) ~= "table" or type(m.name) ~= "string" or (m.role ~= "lock" and m.role ~= "helper") or type(m.app) ~= "boolean" then
			bad = true
			break
		end
	end
	if bad then
		local clean = {}
		for _, m in ipairs(c.crew) do
			if type(m) == "table" and W.Key(m.name) and #clean < 8 then
				if m.role ~= "lock" and m.role ~= "helper" then m.role = "helper" end
				m.app = m.app ~= false
				clean[#clean + 1] = m
			end
		end
		c.crew = clean
	end
	local price = tonumber(c.price)
	if not price or price ~= price or price < (W.MIN_PRICE or 5000) then c.price = W.MIN_PRICE or 5000 end
	if c.mode ~= "sell" and c.mode ~= "raid" then c.mode = "sell" end
	if type(c.summoners) ~= "table" then c.summoners = {} end
	if type(c.stations) ~= "table" then c.stations = {} end
	return c
end

local function copy(v, seen)
	if type(v) ~= "table" then return v end
	seen = seen or {}
	if seen[v] then return seen[v] end
	local out = {}
	seen[v] = out
	for k, x in pairs(v) do out[copy(k, seen)] = copy(x, seen) end
	return out
end

-- the first difference between two values (tables by content), or nil
local function diff(a, b, path)
	path = path or "c"
	if type(a) ~= type(b) then return path .. ": " .. tostring(a) .. " vs " .. tostring(b) end
	if type(a) ~= "table" then
		if a ~= b and not (a ~= a and b ~= b) then return path .. ": " .. tostring(a) .. " vs " .. tostring(b) end
		return nil
	end
	-- every key of the old answer, read the way a caller reads it (a[k]), then any key only the new answer has
	for k, v in pairs(b) do
		local d = diff(a[k], v, path .. "." .. tostring(k))
		if d then return d end
	end
	for k, v in pairs(a) do
		if b[k] == nil then return path .. "." .. tostring(k) .. ": " .. tostring(v) .. " vs nil" end
	end
	return nil
end

-- a small fixed random stream (the same on every PC)
local function stream(seed)
	local s = seed
	return function(n)
		s = (s * 1103515245 + 12345) % 2147483648
		return math.floor(s / 65536) % n + 1
	end
end

local function openDriver()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	return w, d
end

-- what the old code makes of the entry now (a copy; nothing is changed), then the new answer, compared
local function same(W, DR, what)
	local db, key = W.db, W.myKey
	local before = type(db.chars[key]) == "table" and copy(db.chars[key]) or {}
	local want = oldChar(W, DR, before)
	local got = DR.char()
	local d = diff(got, want)
	if d then ok(false, what .. ": differs from the old answer at " .. d) return false end
	if got ~= db.chars[key] then ok(false, what .. ": not the saved entry") return false end
	if W.Char() ~= got then ok(false, what .. ": W.Char() answers another table") return false end
	return true
end

local WRONG = { 42, "x", true, false, {}, -1 }

test("char cache: after every change a caller can make, DR.char() is the saved entry and holds what the old code made of it", function()
	local w, d = openDriver()
	local W = d.W
	local DR = W.Drive
	ok(same(W, DR, "the first ask"), "the first ask matches")
	local keys = {}
	for k in pairs(W.CHAR_DEFAULTS) do keys[#keys + 1] = k end
	for k in pairs(DR.CHAR_KEYS) do if W.CHAR_DEFAULTS[k] == nil then keys[#keys + 1] = k end end
	keys[#keys + 1] = "summoners" keys[#keys + 1] = "stations" keys[#keys + 1] = "somethingElse"
	table.sort(keys)
	local me = W.myKey
	local others = { W.Key("Brightwater"), W.Key("Coldharbour") }
	local r = stream(20261217)
	local bad, steps = 0, 400
	for step = 1, steps do
		local c = W.db.chars[W.myKey]
		local op = r(12)
		local what
		if op <= 3 then
			local k = keys[r(#keys)]
			c[k] = nil
			what = "a default taken away (" .. k .. ")"
		elseif op <= 6 then
			local k, v = keys[r(#keys)], WRONG[r(#WRONG)]
			if type(v) == "table" then v = {} end
			c[k] = v
			what = "a value of another type (" .. k .. " = " .. tostring(v) .. ")"
		elseif op == 7 then
			c.price = ({ 1, -5, "abc", 0 / 0, 4999, 6000 })[r(6)]
			c.mode = ({ "sell", "raid", "nonsense", 3 })[r(4)]
			what = "an unsound price and mode"
		elseif op == 8 then
			c.crew = { { name = "Brightwater", role = "lock", app = true }, { name = 5 }, { name = "Coldharbour", role = "boss" } }
			what = "an unsound crew"
		elseif op == 9 then
			-- saved data from an older version: only a few keys
			W.db.chars[W.myKey] = { price = 7000, dest = "Ratchet", crew = { { name = "Brightwater", role = "helper", app = false } } }
			what = "the entry replaced by older saved data"
		elseif op == 10 then
			-- a settings reset: the entry emptied in place, or taken away
			if r(2) == 1 then for k in pairs(c) do c[k] = nil end else W.db.chars[W.myKey] = nil end
			what = "a settings reset"
		elseif op == 11 then
			W.myKey = r(3) == 1 and me or others[r(2)]
			what = "another character (" .. tostring(W.myKey) .. ")"
		else
			-- a read-only pass first: the first answer stands inside, the next ask outside matches
			DR.CharOnce(function() DR.char().price = 3 end)
			what = "a pass that wrote an unsound price"
		end
		if not same(W, DR, "step " .. step .. ", " .. what) then bad = bad + 1 end
		if bad >= 3 then break end
	end
	eq(bad, 0, "every one of " .. steps .. " steps gives the old answer")
	W.myKey = me
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("char cache: new saved data, a replaced W.Char or a default added are found again", function()
	local w, d = openDriver()
	local W = d.W
	local DR = W.Drive
	local first = DR.char()
	-- new saved data (as after an import or in a test): the next ask finds the new table
	local db = W.db
	local fresh = copy(db)
	fresh.chars[W.myKey] = { price = 9000 }
	W.db = fresh
	ok(same(W, DR, "new saved data"), "new saved data is found")
	ok(DR.char() ~= first, "and the old table is not handed back")
	eq(DR.char().price, 9000, "the new data's price")
	-- W.Char replaced: the replacement is asked
	local real, asked = W.Char, 0
	-- stub: counts the asks and hands each on to the real W.Char
	W.Char = function(...) asked = asked + 1 return real(...) end
	DR.char()
	ok(asked >= 1, "a replaced W.Char is asked")
	W.Char = real
	-- the defaults replaced by a table with one more key: the next ask fills it
	local was = W.CHAR_DEFAULTS
	local more = copy(was)
	more.charCacheProbe = "probe"
	W.CHAR_DEFAULTS = more
	eq(DR.char().charCacheProbe, "probe", "a default added (a new defaults table) is filled at the next ask")
	ok(same(W, DR, "the new defaults"), "and matches the old answer")
	W.CHAR_DEFAULTS = was
	DR.char().charCacheProbe = nil
	-- the engine's keys replaced
	local wasKeys = DR.CHAR_KEYS
	local moreKeys = copy(wasKeys)
	moreKeys.charCacheFlag = false
	DR.CHAR_KEYS = moreKeys
	DR.char().charCacheFlag = "yes"
	eq(DR.char().charCacheFlag, false, "a key added to the engine's keys is checked at the next ask")
	DR.CHAR_KEYS = wasKeys
	DR.char().charCacheFlag = nil
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("char cache: the entry is filled once; a default taken away comes back when read and is saved again", function()
	local w, d = openDriver()
	local W = d.W
	local DR = W.Drive
	local c = DR.char()
	local real, asked = W.Char, 0
	-- stub: counts the asks and hands each on to the real W.Char
	W.Char = function(...) asked = asked + 1 return real(...) end
	DR.char()
	local after = asked
	for _ = 1, 50 do DR.char() end
	eq(asked - after, 0, "50 asks after it was found again: W.Char() is not asked")
	W.Char = real
	c = DR.char()
	c.caster = nil
	c.crew = nil
	c.mode = nil
	eq(rawget(c, "caster"), nil, "control: the default is gone from the table")
	eq(c.caster, W.CHAR_DEFAULTS.caster, "read back: the default")
	eq(rawget(c, "caster"), W.CHAR_DEFAULTS.caster, "and put back in the table (saved again)")
	eq(type(c.crew), "table", "a table default comes back as a table")
	ok(c.crew ~= W.CHAR_DEFAULTS.crew, "a copy, not the defaults' own table")
	eq(c.mode, DR.CHAR_KEYS.mode, "an engine key without a default comes back as the engine's value")
	eq(c.notASetting, nil, "a key that is no setting stays nil")
	eq(rawget(c, "notASetting"), nil, "(and is not written)")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("char cache: a /reload keeps every setting and the first ask after it matches the old answer", function()
	local w, d = openDriver()
	local W = d.W
	local DR = W.Drive
	local c = DR.char()
	c.dest, c.price, c.paused = "Gadgetzan", 12345, true
	c.caster = nil -- taken away just before the reload: the saved file lacks it, as data from an older version would
	local key = W.myKey
	d = w:reload(d)
	T.settle(w)
	W = d.W
	DR = W.Drive
	eq(W.myKey, key, "the same character")
	ok(same(W, DR, "after the reload"), "after the reload the first ask matches")
	local c2 = DR.char()
	ok(DR ~= nil and W ~= nil, "the addon loaded again")
	eq(c2.dest, "Gadgetzan", "the place kept") eq(c2.price, 12345, "the price kept") eq(c2.paused, true, "paused kept")
	eq(c2.caster, W.CHAR_DEFAULTS.caster, "the missing default filled")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("char cache: a new character starts from the defaults; the other's settings stay as they were", function()
	local w, d = openDriver()
	local W = d.W
	local DR = W.Drive
	local mine = DR.char()
	mine.dest, mine.price = "Ratchet", 8000
	local kept = copy(mine)
	local me = W.myKey
	W.myKey = W.Key("Newcomer")
	eq(W.db.chars[W.myKey], nil, "control: no entry yet")
	ok(same(W, DR, "a new character"), "the new character's first ask matches")
	local theirs = DR.char()
	ok(theirs ~= mine, "another table")
	eq(theirs.dest, W.CHAR_DEFAULTS.dest, "the new character's place is the default")
	W.myKey = me
	eq(DR.char(), mine, "back: the first character's table")
	eq(diff(DR.char(), kept), nil, "with its settings as they were")
	-- an unknown name: settings for now, nothing saved under "?"
	W.myKey = "?"
	local was = W.UnitName
	-- stub: the game cannot name the player yet (as early in a login)
	W.UnitName = function() return nil end
	local tmp = DR.char()
	eq(type(tmp), "table", "a table for an unknown name")
	eq(W.db.chars["?"], nil, "nothing saved under ?")
	ok(DR.char() ~= tmp, "and nothing kept for the next ask")
	W.UnitName = was
	W.myKey = me
	eq(DR.char(), mine, "the name known again: the saved table")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
