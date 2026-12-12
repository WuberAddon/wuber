-- Wuber Lab (developer only, never ship): Versions.lua - which Wuber version other players' clients say they run.
-- The timeline keeps only the newest lines, so this small table keeps the same fact for longer. Nothing on screen,
-- nothing sent: it only listens. New file: close the game fully and start it again once.
--
-- WuberLabDB.versions = { v = 1, days = { ["2026-12-12"] = { n = rows, rows = {
--   ["<sender hash>|<role>|<version>"] = { first seen, last seen } } } } }          (epoch seconds)
--
-- A version counts only when the sender's own message says it: D driver advert, R ride request, HI crew hello,
-- Q list question. The sender is kept as a hash, the same on every account, so one player counts once. A hash of a
-- name is not a secret (anyone holding a name can compute it): it only keeps names out of this table.
-- Caps: the newest V.KEEP_DAYS days, V.DAY_ROWS rows a day (later new rows of a full day are not added).

local _, L = ...

local V = { KEEP_DAYS = 30, DAY_ROWS = 400 }
L.Versions = V

-- "2.3.3-rc1" -> "2.3.3"; nil when it is not a version
local function version(s)
	s = tostring(s or ""):gsub("%-.*$", "")
	return s:match("^%d%d?%.%d%d?%.%d%d?$")
end

-- role and version a Wuber message says, or nil. A message is "kind~protocol~field~field..."
function V.Read(text)
	local p = {}
	for part in (tostring(text) .. "~"):gmatch("([^~]*)~") do p[#p + 1] = part end
	local kind, role, ver = p[1], nil, nil
	if kind == "D" then
		role, ver = "driver", version(p[13])
	elseif kind == "R" then
		role, ver = "rider", version(p[8])
	elseif kind == "HI" then
		role, ver = "crew", version(p[3])
	elseif kind == "Q" and (p[7] == "l" or p[7] == "s" or p[7] == "d") then
		role, ver = "asker", version(p[9])
	end
	if ver then return role, ver end
	return nil
end

-- Two rolling sums over the sender's name (A-Z lowered), 16 hex digits. version-spread.py computes the same.
function V.Hash(name)
	name = name:gsub("[A-Z]", string.lower)
	local a, b = 0, 0
	for i = 1, #name do
		local c = name:byte(i)
		a = (a * 131 + c) % 2147483647
		b = (b * 137 + c) % 2147483629
	end
	return string.format("%08x%08x", a, b)
end

local function store()
	local db = L.db
	if not db then return nil end
	if type(db.versions) ~= "table" then db.versions = {} end
	local s = db.versions
	s.v = 1
	if type(s.days) ~= "table" then s.days = {} end
	return s
end

local function dayOf(s, day)
	local d = s.days[day]
	if d then return d end
	d = { n = 0, rows = {} }
	s.days[day] = d
	local names = {}
	for k in pairs(s.days) do names[#names + 1] = k end
	table.sort(names)
	for i = 1, #names - V.KEEP_DAYS do s.days[names[i]] = nil end
	return s.days[day]
end

function V.Note(sender, text, at)
	local role, ver = V.Read(text)
	if not role then return false end
	local key = L.Key(sender)
	-- our own windows and the Lab's local fake drivers are not players
	if not key or key == L.myKey or L.CAST[key] or (L.IsFakeKey and L.IsFakeKey(key)) then return false end
	local s = store()
	if not s then return false end
	at = math.floor(at or L.Epoch())
	local d = dayOf(s, date("%Y-%m-%d", at))
	if not d then return false end
	local id = V.Hash(sender) .. "|" .. role .. "|" .. ver
	local row = d.rows[id]
	if row then
		row[2] = at
		return true
	end
	if d.n >= V.DAY_ROWS then return false end
	d.rows[id] = { at, at }
	d.n = d.n + 1
	return true
end

L.On("CHAT_MSG_ADDON", function(prefix, text, _, sender)
	local W = L.W()
	if not W then return end
	-- D, R and Q travel on Wuber's own prefix; the crew hello (HI) on the crew's
	prefix = L.str(prefix)
	local crew = W.Drive and W.Drive.TPREFIX
	if not prefix or (prefix ~= W.PREFIX and prefix ~= crew) then return end
	text, sender = L.str(text), L.str(sender)
	if text and sender then V.Note(sender, text) end
end)
