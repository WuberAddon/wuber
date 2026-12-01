-- Heard in chat, step 1 (the reader only): DR.SellerLine reads a public chat line as one seller's advert for one summon
-- to one known place, or as nothing. It lists nothing, sends nothing and saves nothing. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverWorld()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	return w, a, a.W.Drive
end

local function rows(path)
	local f = io.open(path, "r")
	ok(f ~= nil, path .. " opens (run from the repo root)")
	local out = {}
	if not f then return out end
	for row in f:lines() do
		row = row:gsub("\r$", "")
		if row ~= "" and row:sub(1, 1) ~= "#" then
			local cells = {}
			for cell in (row .. "\t"):gmatch("([^\t]*)\t") do cells[#cells + 1] = cell end
			out[#out + 1] = cells
		end
	end
	f:close()
	return out
end

local function unescape(line) return (line:gsub("\\n", "\n")) end

test("heard reader: every seller line in sellers.txt gives its place and price", function()
	local w, a, DR = driverWorld()
	ok(type(DR.SellerLine) == "function", "DR.SellerLine exists")
	if type(DR.SellerLine) ~= "function" then return T.clean(w) end
	local n, bad = 0, {}
	for _, r in ipairs(rows("tests/chatlines/sellers.txt")) do
		if r[1] == "seller" then
			n = n + 1
			local place, price = DR.SellerLine(unescape(r[2]))
			if place ~= r[3] or price ~= tonumber(r[4]) then
				bad[#bad + 1] = r[2] .. " -> " .. tostring(place) .. ", " .. tostring(price) .. " (wanted " .. r[3] .. ", " .. r[4] .. ")"
			end
		end
	end
	eq(#bad, 0, "seller lines read wrongly:\n" .. table.concat(bad, "\n"))
	ok(n >= 40, "the file has its seller rows (" .. n .. ")")
	T.clean(w)
end)

test("heard reader: every never line in sellers.txt gives nil", function()
	local w, a, DR = driverWorld()
	if type(DR.SellerLine) ~= "function" then ok(false, "DR.SellerLine exists") return T.clean(w) end
	local n, bad = 0, {}
	for _, r in ipairs(rows("tests/chatlines/sellers.txt")) do
		if r[1] == "never" then
			n = n + 1
			local place = DR.SellerLine(unescape(r[2]))
			if place ~= nil then bad[#bad + 1] = r[2] .. " -> " .. tostring(place) .. " (" .. tostring(r[3]) .. ")" end
		end
	end
	eq(#bad, 0, "never lines read as sellers:\n" .. table.concat(bad, "\n"))
	ok(n >= 80, "the file has its never rows (" .. n .. ")")
	T.clean(w)
end)

test("heard reader: a line the careful gate would invite or hold as a lead is never a seller", function()
	local w, a, DR = driverWorld()
	if type(DR.SellerLine) ~= "function" then ok(false, "DR.SellerLine exists") return T.clean(w) end
	DR.opts().autoInvite = true
	DR.opts().watchPublic = true
	ok(DR.SetOpen(true), "driver open in Orgrimmar")
	w:advance(3)
	local lines, n = {}, 0
	for _, r in ipairs(rows("tests/chatlines/misread.txt")) do
		if r[1] == "invite" or r[1] == "lead" then lines[#lines + 1] = r[2] end
	end
	local G = assert(loadfile("tests/fixtures/gauntlet/chat-lines.lua"))()
	for _, l in ipairs(G.lines) do
		if l.label == "invite" or l.label == "unclear" then lines[#lines + 1] = l.text end
	end
	for _, line in ipairs(lines) do
		local verdict = DR.Careful(line, "public", "Dan Miller")
		if verdict == "invite" or verdict == "lead" then
			n = n + 1
			eq(DR.SellerLine(line), nil, "careful says " .. verdict .. ", so it is no seller: " .. line)
		end
	end
	ok(n >= 20, "lines were compared (" .. n .. ")")
	T.clean(w)
end)

test("heard reader: a gauntlet line the reader reads as a seller is one the gauntlet marks never-invite", function()
	local w, a, DR = driverWorld()
	if type(DR.SellerLine) ~= "function" then ok(false, "DR.SellerLine exists") return T.clean(w) end
	local G = assert(loadfile("tests/fixtures/gauntlet/chat-lines.lua"))()
	local read, bad = 0, {}
	for _, l in ipairs(G.lines) do
		local place = DR.SellerLine(l.text)
		if place then
			read = read + 1
			if l.label ~= "never-invite" then bad[#bad + 1] = l.text .. " (" .. tostring(l.label) .. ")" end
		end
	end
	eq(#bad, 0, "lines read as a seller that the gauntlet does not mark never-invite:\n" .. table.concat(bad, "\n"))
	ok(read >= 5, "the reader reads some of the gauntlet's seller lines (" .. read .. ")")
	T.clean(w)
end)

test("heard reader: a place after at, in or from counts for a seller", function()
	local w, a, DR = driverWorld()
	if type(DR.SellerLine) ~= "function" then ok(false, "DR.SellerLine exists") return T.clean(w) end
	eq((DR.SellerLine("WTS summons at Stormwind 1g")), "Stormwind", "at")
	eq((DR.SellerLine("WTS summons in Ironforge 2g")), "Ironforge", "in")
	eq((DR.SellerLine("WTS summons from Undercity 2g")), "Undercity", "from")
	T.clean(w)
end)

test("heard reader: it needs no open driver and changes nothing", function()
	local w, a, DR = driverWorld()
	if type(DR.SellerLine) ~= "function" then ok(false, "DR.SellerLine exists") return T.clean(w) end
	ok(not DR.IsOpen or not DR.IsOpen(), "the driver is closed")
	local p1, g1 = DR.SellerLine("WTS summons to Orgrimmar 1g")
	local p2, g2 = DR.SellerLine("WTS summons to Orgrimmar 1g")
	eq(p1, "Orgrimmar", "place")
	eq(g1, 10000, "price")
	eq(p2, p1, "same place again")
	eq(g2, g1, "same price again")
	eq(DR.SellerLine(nil), nil, "nil")
	eq(DR.SellerLine(42), nil, "a number")
	eq(DR.SellerLine(""), nil, "empty")
	local before = #w.invites
	DR.SellerLine("WTS summons to Orgrimmar 1g")
	eq(#w.invites, before, "no invite")
	T.clean(w)
end)

test("heard reader: the same answer for a driver whose own place is another one", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	if type(DR.SellerLine) ~= "function" then ok(false, "DR.SellerLine exists") return T.clean(w) end
	eq((DR.SellerLine("WTS summons to Orgrimmar 1g")), "Orgrimmar", "a place that is not the driver's")
	eq((DR.SellerLine("WTS summons to Undercity 1g")), "Undercity", "the driver's own place")
	eq((DR.SellerLine("WTS summons to Undercity and Orgrimmar 1g")), nil, "two places")
	T.clean(w)
end)
