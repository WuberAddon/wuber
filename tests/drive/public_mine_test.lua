-- Tests that a public chat line only becomes a rider (lead or invite) when it asks for a place the driver serves.
-- A line with no place, an unclear place, another place, or one asking for a mage's portal is ignored; whispers are unchanged.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function driver()
	local w = T.newWorld()
	local a = w:addClient("Kel Dorn", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = a.W.Drive
	DR.opts().watchPublic = true
	DR.SetOpen(true)
	w:advance(3)
	return w, a, DR
end

local NOT_MINE = {
	"LF MAGE portal", "lf mage port", "LF mage for portal", "WTB portal", "lf mages portal pls",
	"summon plz", "need a summon?", "LF summon", "lf summon to dalaran", "LF portal to dalaran",
}

test("drive.public_mine: a public line that does not ask for my place is ignored with a plain reason", function()
	local w, a, DR = driver()
	for _, line in ipairs(NOT_MINE) do
		local verdict, reason = DR.Careful(line, "public", "Dan Miller")
		eq(verdict, "ignore", line)
		ok(type(reason) == "string" and reason ~= "", "a plain reason: " .. line)
	end
	T.clean(w)
end)

test("drive.public_mine: a public line that does not ask for my place adds no rider, even in Trade", function()
	local w, a, DR = driver()
	DR.opts().autoPublic = true
	for i, line in ipairs(NOT_MINE) do
		local who = "Dan Miller" .. string.rep("x", i)
		DR.PublicLine(line, who, true)
		eq(DR.customers[key(who)], nil, "no rider: " .. line)
	end
	T.clean(w)
end)

test("drive.public_mine: the line tester says the same", function()
	local w, a, DR = driver()
	for _, line in ipairs({ "LF MAGE portal", "WTB portal", "summon plz" }) do
		eq(DR.WouldDo(line, "public").action, "ignore", line)
	end
	T.clean(w)
end)

test("drive.public_mine: a public line asking for my place still becomes a rider", function()
	local w, a, DR = driver()
	eq((DR.Careful("LF summon to org", "public", "Dan Miller")), "invite", "LF summon to org")
	eq((DR.Careful("summon to org?", "public", "Dan Miller")), "lead", "summon to org?")
	DR.PublicLine("LF summon to org", "Dan Miller", true)
	ok(DR.customers[key("Dan Miller")] ~= nil, "a rider for my place")
	DR.PublicLine("LF portal to org", "Eve Hart", true)
	ok(DR.customers[key("Eve Hart")] ~= nil, "a portal ask for my place is a rider")
	T.clean(w)
end)

test("drive.public_mine: whispers are handled as before", function()
	local w, a, DR = driver()
	for _, line in ipairs({ "LF MAGE portal", "summon plz", "need a summon?" }) do
		local v = DR.Careful(line, "whisper", "Dan Miller")
		ok(v == "lead" or v == "invite", "a whisper is never ignored: " .. line .. " " .. tostring(v))
	end
	T.clean(w)
end)
