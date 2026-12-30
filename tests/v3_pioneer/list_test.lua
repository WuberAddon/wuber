-- tests/v3_pioneer/list_test.lua: the Pioneer Drivers with their numbers (Core/PioneerList.lua, searched by Core/Base.lua). Up to 1,000
-- names in one text for each realm type: found by name, never turned into a table. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local TYPES = { ["EU-PvE"] = 1, ["EU-PvP"] = 1, ["EU-RP"] = 1, ["EU-RPPvP"] = 1, ["EU-HC"] = 1, ["US-PvE"] = 1, ["US-PvP"] = 1, ["US-RP"] = 1, ["US-RPPvP"] = 1, ["US-HC"] = 1 }

local function founder(list)
	local w = T.newWorld({ realm = H.FOUNDER_REALM })
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.PIONEER_LIST = list
	return w, r, r.W
end
-- a made-up name for each number
local A, B = { "ba", "de", "ki", "lo", "mu", "na", "re", "si", "to", "wy" }, { "dor", "fen", "gim", "hal", "rak", "sul", "tan", "vin", "wex", "zor" }
local function name(i)
	local function part(n) return A[n % 10 + 1] .. B[math.floor(n / 10) % 10 + 1] end
	return part(i) .. " " .. part(math.floor(i / 100) * 7 + 3) .. "son"
end
local function full(n)
	local out = {}
	for i = 1, n do out[i] = i .. "=" .. name(i) .. "," end
	return table.concat(out)
end

test("v3 pioneer list: the shipped file holds strict names only: numbers 1 to 1000 once each, known realm types, places left", function()
	local _, root = H.tocFiles("Wuber")
	local path = root .. "/Core/PioneerList.lua"
	local f = assert(io.open(path, "rb"))
	local src = f:read("*a")
	f:close()
	local W = { Module = function() return {} end }
	assert(loadstring(src, "@" .. path))("Wuber", W)
	eq(type(W.PIONEER_LIST), "table")
	local seen, n = {}, 0
	for rs, text in pairs(W.PIONEER_LIST) do
		ok(TYPES[rs], "a known realm type: " .. tostring(rs))
		local rest = text:gsub("(%d+)=([^=,]+),", function(no, who)
			no = tonumber(no)
			ok(no >= 1 and no <= 1000 and not seen[no], "number " .. no .. " once")
			seen[no], n = true, n + 1
			ok(#who <= 60 and who:find("^%S+ %S+$") and not who:find("[%z\1-\31%d|\\\"%%A-Z]"), "a plain name: " .. who)
			return ""
		end)
		eq(rest, "", rs .. ": nothing else in it")
	end
	ok(n <= 1000, "at most 1,000")
	ok(W.PIONEER_LEFT >= 0 and W.PIONEER_LEFT <= 1000 - n, "the places left fit the names")
	ok(#src < 40000, "the file stays small: " .. #src)
end)

test("v3 pioneer list: a name is found with its number, whatever its spelling; a part of a name, a number or a sign finds nobody", function()
	local w, _, W = founder({ ["EU-PvE"] = "1=mia lift,12=rowan vale,120=jean-luc marsh,1000=\195\137mile dray,", ["US-PvE"] = "2=bea jones," })
	for _, t in ipairs({ { "Mia Lift", 1 }, { "Rowan Vale", 12 }, { "rowan VALE", 12 }, { "Rowan-Vale", 12 }, { "Jean-Luc Marsh", 120 }, { "\195\137mile Dray", 1000 } }) do
		eq(W.PioneerKind(t[1]), "driver", t[1])
		eq(W.PioneerNo(t[1]), t[2], t[1])
		eq(W.IsPioneer(t[1], "driver"), true) eq(W.IsPioneer(t[1], "rider"), false) eq(W.IsPioneer(t[1]), true)
	end
	for _, who in ipairs({ "Vale", "Rowan", "Rowan Val", "owan Vale", "12", "=", ",", "1=mia lift", "mia lift,", "Bea Jones", "Marsh", "%a+", "" }) do
		eq(W.PioneerKind(who), nil, "nobody: " .. who)
		eq(W.PioneerNo(who), nil, "no number: " .. who)
	end
	eq(W.Theme.PioneerLabel("Rowan Vale"), "Pioneer Driver No. 12", "the badge says it")
	eq(table.concat(W.PioneerNames().drivers, ","), "Jean-luc,Mia,Rowan,\195\137mile", "the credits, this realm type only")
	T.clean(w)
end)

test("v3 pioneer list: only this realm type's names count; without a known one only the player's own", function()
	local w, r, W = founder({ ["US-PvE"] = "7=" .. T.TESTCHAR:lower() .. ",8=bea jones," })
	eq(W.PioneerKind(T.TESTCHAR), nil, "listed on another realm type")
	r.realm = "Somewhere Odd"
	eq(W.Ruleset(), nil, "control: no realm type")
	eq(W.PioneerNo(T.TESTCHAR), 7, "the own character")
	eq(W.PioneerKind("Bea Jones"), nil, "nobody else")
	T.clean(w)
end)

test("v3 pioneer list: a list by hand and this one stand side by side, and a missing or odd one is no list", function()
	local w, _, W = founder({ ["EU-PvE"] = "3=rowan vale," })
	W.PIONEERS = { riders = { ["EU-PvE"] = { "Rowan Vale", "Bob Hale" } }, drivers = { ["EU-PvE"] = { "Mia Lift" } } }
	eq(W.PioneerKind("Rowan Vale"), "driver", "driver wins") eq(W.PioneerKind("Bob Hale"), "rider") eq(W.PioneerKind("Mia Lift"), "driver")
	eq(table.concat(W.PioneerNames().drivers, ",") .. "|" .. table.concat(W.PioneerNames().riders, ","), "Mia,Rowan|Bob", "each once")
	W.PIONEERS = { riders = {}, drivers = {} }
	eq(W.AnyPioneers(), true)
	for _, odd in ipairs({ false, {}, { ["EU-PvE"] = "" }, { ["EU-PvE"] = 5 }, "x" }) do
		W.PIONEER_LIST = odd or nil
		eq(W.AnyPioneers(), false, tostring(odd)) eq(W.PioneerKind("Rowan Vale"), nil, tostring(odd)) eq(#W.PioneerNames().drivers, 0)
	end
	T.clean(w)
end)

test("v3 pioneer list: 1,000 names: found and not found fast, without a table of them; the credits hold them all", function()
	local w, _, W = founder({ ["EU-PvE"] = full(1000) })
	local names = {}
	for i = 1, 1000 do names[name(i)] = true end
	local n = 0
	for _ in pairs(names) do n = n + 1 end
	eq(n, 1000, "control: 1,000 different names")
	for i = 1, 1000, 37 do eq(W.PioneerNo(name(i)), i) end
	eq(W.PioneerNo(name(1000)), 1000)
	collectgarbage() collectgarbage()
	local before = collectgarbage("count")
	for i = 1, 100 do W.PioneerKind("Nobody" .. i .. " Here") end
	collectgarbage() collectgarbage()
	local kept = collectgarbage("count") - before
	ok(kept < 40, ("100 players looked up keep %.0f KB"):format(kept))
	local t0 = os.clock()
	for i = 1, 2000 do W.PioneerKind("Someone" .. i .. " Else") end
	local ms = (os.clock() - t0) * 1000 / 2000
	ok(ms < 0.2, ("one new player: %.4f ms"):format(ms))
	local info = W.Mod("UI.Settings.Panel").creditsInfo()
	eq(info.count, #W.PioneerNames().drivers .. " Pioneer Drivers")
	T.clean(w)
end)
