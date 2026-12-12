-- Wuber Lab (WuberLab/Versions.lua): the small daily table of the Wuber versions other players say they run.
-- Developer only; skipped when the Lab isn't there.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/Versions.lua") then
	test("lab versions: Versions.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local function world()
	local w = newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", addons = { "Wuber", "WuberLab" }, allowMissing = not T.HAVE_UI })
	settle(w)
	return w, c, c.ns.WuberLab
end

-- on the prefix Wuber really uses for that message: the crew hello goes to the group on the crew prefix
local function hear(c, sender, text)
	if text:match("^HI~") then
		c:fire("CHAT_MSG_ADDON", c.W.Drive.TPREFIX, text, "PARTY", sender)
	else
		c:fire("CHAT_MSG_ADDON", c.W.PREFIX, text, "CHANNEL", sender)
	end
end

local function rows(c)
	local out, n = {}, 0
	for day, d in pairs((c.env.WuberLabDB.versions or {}).days or {}) do
		for id, row in pairs(d.rows) do
			out[id], n = { day = day, first = row[1], last = row[2] }, n + 1
		end
	end
	return out, n
end

test("lab versions: the four messages that say a version make one row each, by hashed sender", function()
	local w, c, L = world()
	local V = L.Versions
	hear(c, "Mia Runner", c.W.Encode("D", 1, "a", "b", 5, 1, 1, 0, 0, 0, 0, "2.6.4"))
	hear(c, "Bo Rider", c.W.Encode("R", "id1", "Dest", 5, 1, 3, "2.6.3"))
	hear(c, "Cy Crew", "HI~1~2.6.2-rc1")
	hear(c, "Di Asker", "Q~1~a~b~c~d~l~x~2.6.5")
	local t, n = rows(c)
	eq(n, 4, "rows")
	ok(t[V.Hash("Mia Runner") .. "|driver|2.6.4"], "driver")
	ok(t[V.Hash("Bo Rider") .. "|rider|2.6.3"], "rider")
	ok(t[V.Hash("Cy Crew") .. "|crew|2.6.2"], "crew")
	ok(t[V.Hash("Di Asker") .. "|asker|2.6.5"], "asker")
	for id in pairs(t) do ok(not id:lower():find("mia", 1, true), "no name in the key: " .. id) end
	clean(w)
end)

test("lab versions: a crew hello heard on the crew prefix is recorded", function()
	local w, c, L = world()
	ok(c.W.Drive.TPREFIX ~= c.W.PREFIX, "the crew has its own prefix")
	c:fire("CHAT_MSG_ADDON", c.W.Drive.TPREFIX, "HI~1~2.6.4~-1~0~0~0", "PARTY", "Cy Crew")
	local t, n = rows(c)
	eq(n, 1, "rows")
	ok(t[L.Versions.Hash("Cy Crew") .. "|crew|2.6.4"], "crew")
	clean(w)
end)

test("lab versions: a repeat moves only the last-seen time; other messages, our own windows and other prefixes add nothing", function()
	local w, c = world()
	hear(c, "Mia Runner", "HI~1~2.6.4")
	w:advance(30)
	hear(c, "mia runner", "HI~1~2.6.4")
	hear(c, "Mia Runner", "HI~1~soon")
	hear(c, "Mia Runner", "Q~1~a~b~c~d~l")
	hear(c, "Mia Runner", "M~1~2.6.4")
	hear(c, "Anita Lift", "HI~1~2.6.4")
	hear(c, "Farra Way", "HI~1~2.6.4")
	c:fire("CHAT_MSG_ADDON", "OTHER", "HI~1~2.6.4", "CHANNEL", "Zed Else")
	local t, n = rows(c)
	eq(n, 1, "rows")
	for _, row in pairs(t) do
		ok(row.last - row.first >= 29, "last seen moved: " .. row.first .. " -> " .. row.last)
	end
	clean(w)
end)

test("lab versions: the hash is the one version-spread computes", function()
	local _, _, L = world()
	eq(L.Versions.Hash("Ab"), "000032050000344b", "97*131+98 and 97*137+98")
	eq(L.Versions.Hash("ab"), L.Versions.Hash("AB"), "case of A-Z does not matter")
end)

test("lab versions: capped, at most DAY_ROWS rows a day and the newest KEEP_DAYS days", function()
	local w, c, L = world()
	local V = L.Versions
	V.DAY_ROWS, V.KEEP_DAYS = 3, 2
	local start = 1800000000
	for i = 1, 5 do V.Note("Player " .. i, "HI~1~2.6.4", start) end
	local _, n = rows(c)
	eq(n, 3, "a full day takes no new row")
	ok(V.Note("Player 1", "HI~1~2.6.4", start + 5), "a row it has is still updated")
	V.Note("Player 1", "HI~1~2.6.4", start + 86400)
	V.Note("Player 1", "HI~1~2.6.4", start + 2 * 86400)
	local t, m = rows(c)
	eq(m, 2, "the oldest day is gone")
	for _, row in pairs(t) do ok(row.first >= start + 86400, "only the newer days") end
	clean(w)
end)
