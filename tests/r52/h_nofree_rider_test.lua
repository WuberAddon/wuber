-- r52 H: the author's 24 Nov 07:25 decision: no rider screen calls a ride or summon "free" (33-words page, "change").
-- Each file is read and the old words must be gone and the new words present.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local function read(p)
	local f = io.open(p, "rb") or io.open("../" .. p, "rb")
	local s = f and f:read("*a") or ""
	if f then f:close() end
	return s
end
local function has(s, w) return s:find(w, 1, true) ~= nil end
-- (anchors) the words are read from the files' string literals (tests/lib/srctext.lua), not as exact code: a rider
-- screen's player text is what counts, so reformatted code fails nothing, and a word in a comment is no player text.
-- { file, the old words (no string may hold them), the new words (a string holds them), wrap = a W.L/W.Lf string }
local ITEMS = {
	{ "Wuber/UI/Moments.lua", "from this crew is free, up to", "from this crew costs nothing, up to the amount shown." },
	-- (localisation) the same words, now the start of whole-sentence keys (with the amount and the day in them)
	{ "Wuber/UI/Moments.lua", "One free summon", "One summon at no charge.", wrap = true },
	{ "Wuber/UI/Moments.lua", "One free summon", "One summon at no charge, up to %s.", wrap = true },
	{ "Wuber/UI/Moments.lua", "Raincheck kept: one free summon from", "Raincheck kept: one summon at no charge from" },
	-- (localisation) one whole sentence per vehicle (no noun spliced in), still "costs nothing"
	{ "Wuber/UI/Rider/Booking.lua", " is free", "The boat costs nothing", wrap = true },
	{ "Wuber/UI/Rider/Booking.lua", " is free", "The zeppelin costs nothing", wrap = true },
	{ "Wuber/UI/Rider/Booking.lua", " is free", "The zeppelin costs nothing, %s slower", wrap = true },
	{ "Wuber/UI/Rider/Confirm.lua", "is one free summon from this crew", "is one summon at no charge from this crew" },
	{ "Wuber/UI/Rider/Done.lua", "for one free summon later instead.", "for one summon later at no charge instead." },
	{ "Wuber/UI/Rider/Home.lua", "Your raid \194\183 free summons", "Your raid \194\183 summons at no charge" },
	{ "Wuber/UI/Rider/Home.lua", "runs free summons for the raid", "runs summons at no charge for the raid" },
	{ "Wuber/UI/Rider/Home.lua", "accept when it pops. Free.", "accept when it pops. It costs nothing." },
	{ "Wuber/UI/Rider/Ride.lua", "Free", "Nothing to pay", wrap = true, oldWhole = true },
	{ "Wuber/UI/Rider/Trips.lua", "Free summons drivers gave you", "Summons at no charge that drivers gave you" },
	{ "Wuber/UI/Rider/Trips.lua", "one free summon up to", "%s: one summon at no charge, up to %s", wrap = true },
}
local SRC = dofile(T.dir .. "/lib/srctext.lua")
local OPENERS = { "W.L[", "W.Lf(", "W.LC(", "W.Plural(" }

-- every string literal that stands right after W.L[ / W.Lf( / W.LC( / W.Plural( in s
local function wrapped(s)
	local out = {}
	for _, op in ipairs(OPENERS) do
		local from = 1
		while true do
			local a, b = s:find(op, from, true)
			if not a then break end
			local i = b + 1
			while s:sub(i, i):match("%s") do i = i + 1 end
			local q = s:sub(i, i)
			if q == '"' or q == "'" then
				local j = i + 1
				while j <= #s and s:sub(j, j) ~= q do
					if s:sub(j, j) == "\\" then j = j + 1 end
					j = j + 1
				end
				out[#out + 1] = s:sub(i + 1, j - 1)
				from = j + 1
			else
				from = b + 1
			end
		end
	end
	return out
end

local function strings(s)
	local out = {}
	for _, p in ipairs(SRC.pieces(s)) do if p.kind == "string" then out[#out + 1] = p.text end end
	return out
end
local function anyHas(list, w, whole)
	for _, str in ipairs(list) do
		if (whole and str == w) or (not whole and has(str, w)) then return true end
	end
	return false
end
test("r52 h: the rider screens say 'at no charge' or 'costs nothing', never free (F19-F32)", function()
	for _, it in ipairs(ITEMS) do
		local s = read(it[1])
		ok(#s > 0, "can read " .. it[1])
		ok(anyHas(it.wrap and wrapped(s) or strings(s), it[3]), it[1] .. " has the new words" .. (it.wrap and " (in W.L/W.Lf)" or "") .. ": " .. it[3])
	end
	-- the old words, in any string of the file (and, for the localisation, as a key)
	local olds = { "is free, up to the amount", "One free summon", "Raincheck kept: one free summon", " is free",
		"is one free summon from", "one free summon later instead", "raid \194\183 free summons", "runs free summons",
		"pops. Free.", "Free summons drivers", "one free summon up to", "The %s is free" }
	local files = { "Moments", "Rider/Booking", "Rider/Confirm", "Rider/Done", "Rider/Home", "Rider/Ride", "Rider/Trips" }
	for _, f in ipairs(files) do
		local strs = strings(read("Wuber/UI/" .. f .. ".lua"))
		for _, o in ipairs(olds) do ok(not anyHas(strs, o), f .. " no longer says " .. o) end
		ok(not anyHas(strs, "Free", true), f .. ' no longer says "Free"')
	end
	-- the reader works: a string is read, a comment is not
	local probe = strings('x = "One free summon" -- One summon at no charge.')
	ok(#probe == 1 and anyHas(probe, "One free summon") and not anyHas(probe, "One summon at no charge."), "the string reader")
end)

-- r52 H (localisation): the same decision for the words the rider screens send through the language layer, and for the
-- nine translations (a translation meaning "free" is as wrong as the English word). Two uses stay: the OpenMap addon
-- really is a free download (not a ride or a summon), and the "Free only" chip means drivers who are open now.
local RIDER_FILES = { "Moments" }
for _, f in ipairs({ "Rider/Booking", "Rider/Cards", "Rider/Confirm", "Rider/Done", "Rider/HeardRows", "Rider/Home", "Rider/HomeMap", "Rider/ListBar", "Rider/Pay", "Rider/Ride", "Rider/SeaRoute", "Rider/Trips", "Rider/WorldMap", "Rider/Wrapped" }) do RIDER_FILES[#RIDER_FILES + 1] = f end
local function sayingFree(str) return str:find("%f[%a][Ff]ree%f[%A]") ~= nil end
local function allowedFree(str) return str:find("OpenMap", 1, true) ~= nil or str:find("Free only", 1, true) ~= nil end

test("r52 h: no wrapped rider word says free, and no translation of the screens means free (F19-F32)", function()
	-- the detector itself: it finds a free inside W.L / W.Lf / W.Plural and ignores plain code
	local probe = wrapped('x = W.L["A free ride"] .. W.Lf("Free %s", n) .. W.Plural("one free", 2) .. "free"')
	eq(#probe, 3, "the detector finds the three wrapped strings")
	for _, p in ipairs(probe) do ok(sayingFree(p), "the detector sees free in " .. p) end
	for _, f in ipairs(RIDER_FILES) do
		local s = read("Wuber/UI/" .. f .. ".lua")
		ok(#s > 0, "can read " .. f)
		for _, str in ipairs(wrapped(s)) do
			ok(not sayingFree(str) or allowedFree(str), f .. " wraps a word that says free: " .. str)
		end
	end
	local WORDS = { "kostenlos", "gratis", "gratuit", "gratuito", "gratuita", "grátis", "бесплатн", "무료", "免费", "免費" }
	for _, loc in ipairs({ "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local s = read("Wuber/Locales/" .. loc .. ".lua")
		ok(#s > 0, "can read the " .. loc .. " words")
		for line in s:gmatch("[^\r\n]+") do
			local a, b = line:find('"] = "', 1, true)
			if line:sub(1, 3) == 'L["' and a then
				local key, val = line:sub(4, a - 1), line:sub(b + 1)
				if not key:find("OpenMap", 1, true) then
					for _, w in ipairs(WORDS) do
						ok(not val:find(w, 1, true), loc .. " says free (" .. w .. ") for " .. key)
					end
				end
			end
		end
	end
end)
