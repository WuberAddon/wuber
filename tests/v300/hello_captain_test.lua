-- HI carries the captain a window follows (its last field, 3.0.0). An older Wuber does not read it, and the message holds the longest
-- names, places and letters of two bytes.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local E = "\195\169" -- (e with an accent: two bytes)
local LONG = "Z" .. E:rep(11) .. " Y" .. E:rep(11) -- 47 bytes; a captain's name is kept to 48
local BEA = "Bea Jones"
local MOST = 250 -- (Drive.Team: MAX_BYTES)

local function crew(captain, old)
	local w = H.NewWorld({})
	local function saved(me, other, cap)
		return { Wuber = { chars = { [key(me)] = { crew = { { name = other, role = "lock", app = true } }, captain = cap, wizard = true } } } }
	end
	local cap = w:addClient(captain, { spot = "Undercity", class = "WARLOCK", shards = 20, saved = saved(captain, BEA, ""),
		addonDirs = old and { Wuber = old } or nil })
	local bea = w:addClient(BEA, { spot = "Undercity", class = "WARLOCK", shards = 20, saved = saved(BEA, captain, captain) })
	w:group({ captain, BEA })
	w:advance(10)
	return w, cap, bea
end
local function hellos(w) return X.sent(w, BEA, "WUBERT", "HI") end

test("HI names the captain: 2.9.12 reads the same from it as from one without the name", function()
	local dir, why = release("v2.9.12")
	if not dir then print("SKIP HI beside 2.9.12: " .. tostring(why)) return end
	local w, cap, bea = crew(LONG, dir)
	local DR = cap.W.Drive
	eq(cap.W.VERSION, "2.9.12", "setup: the old Wuber")
	bea.W.Drive.Hello()
	w:advance(3)
	local list = hellos(w)
	local text = list[#list].text
	ok(text:find("~" .. LONG .. "$"), "the whole name is the last field: " .. text)
	local function row()
		local out = {}
		for _, from in ipairs({ DR.peers[key(BEA)], DR.apps[key(BEA)] }) do
			for k, v in pairs(from) do if k ~= "at" and k ~= "cdUntil" then out[#out + 1] = k .. "=" .. tostring(v) end end
		end
		table.sort(out)
		return table.concat(out, " ")
	end
	local with = row()
	ok(with:find("shards=20", 1, true) and with:find("role=L", 1, true), "it was read: " .. with)
	local crewWas = DR.CrewEntry(key(BEA)) ~= nil
	DR.peers[key(BEA)].shards = 3 -- (so the next one is seen to be read too)
	bea.env.C_ChatInfo.SendAddonMessage("WUBERT", text:sub(1, -#LONG - 2):gsub("~+$", ""), "PARTY")
	w:advance(3)
	eq(row(), with, "and the same without it")
	eq(DR.CrewEntry(key(BEA)) ~= nil, crewWas, "the crew stays as it was")
	T.clean(w)
end)

test("HI names the captain: the longest one fits its message, nothing is cut", function()
	local w, _, bea = crew(LONG)
	local W, DR = bea.W, bea.W.Drive
	-- stub: the longest of everything else a HI says
	local place = ""
	for _, p in ipairs(W.PLACES) do local n = type(p) == "table" and p.name or p if type(n) == "string" and #n > #place then place = n end end
	place = place .. ("x"):rep(math.max(0, 48 - #place))
	DR.PlaceOf = function() return place, 99999 end
	W.PlaceBefore = function() return place end
	DR.Shards = function() return 9999 end
	DR.RitualCooldown = function() return 7200 end
	DR.DangerWire = function() return "3:999:" end
	DR.RaidOn = function() return true end
	DR.IsPaused = function() return false end
	W.WireVersion = function() return "3.10.10-dev" end
	DR.Hello(true)
	w:advance(3)
	local list = hellos(w)
	local text = list[#list].text
	ok(text:find(place, 1, true), "setup: the long place: " .. text)
	ok(text:find("~3:999:~", 1, true), "setup: the danger: " .. text)
	eq(text:sub(-#LONG), LONG, "the captain's whole name")
	ok(#text <= MOST - 40, #text .. " bytes of " .. MOST)
	T.clean(w)
end)
