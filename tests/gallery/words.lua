-- The words a declaration names (shows, allow.words): written in English, found in the client's own language.
--   local Words = assert(loadfile("tests/gallery/words.lua"))(E)
--   Words.bad(entry)            -> what is wrong with how it is written, or nil
--   Words.is(W, entry, text)    -> is this text the one named?      Words.say(W, entry) -> its words in the client's language
-- An entry is an English key ("New rider"): a text must be exactly that, no more and no less. What Wuber fills in counts as anything:
-- "%s more to %s" is "9 more to Bronze". { "Legend", part = true }: a text with these words in it. { "Trips", anywhere = true }
-- (shows only): the text may stand outside the screen's own frame (a tab, the window's title).
local E = ...
local Words = {}
local HOLE = "%%%d*%$?[%d%.]*[sdif]" -- %s, %d, %1$s, %.1f

local function keyOf(entry) return type(entry) == "table" and entry[1] or entry end
local function tidy(s) return (E.plain(s):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")) end

function Words.bad(entry, places)
	local key = keyOf(entry)
	if type(key) ~= "string" then return "must be words, or { words, part = true }" end
	if not key:gsub(HOLE, ""):find("[%w\128-\255]") then return ('"%s" names no word'):format(key) end
	for k, v in pairs(type(entry) == "table" and entry or {}) do
		if k ~= 1 and not (v == true and (k == "part" or (places and k == "anywhere"))) then return ('"%s": unknown field %s'):format(key, tostring(k)) end
	end
end

function Words.say(W, entry)
	local key = keyOf(entry)
	return tidy(W.L[key] or key)
end

function Words.is(W, entry, text)
	local want, at, out = Words.say(W, entry):gsub("%%%%", "\1"), 1, {}
	while true do
		local a, b = want:find(HOLE, at)
		out[#out + 1] = want:sub(at, (a or 0) - 1):gsub("%p", "%%%0")
		if not a then break end
		out[#out + 1] = ".+"
		at = b + 1
	end
	local pat = table.concat(out):gsub("\1", "%%%%")
	if not (type(entry) == "table" and entry.part) then pat = "^" .. pat .. "$" end
	return tidy(text):find(pat) ~= nil
end

return Words
