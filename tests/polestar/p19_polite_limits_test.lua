-- Polestar lesson 19: being a polite sender is written down as numbers.
-- docs/POLITE-SENDING.md lists every limit on what Wuber sends to other players. This test reads the doc's
-- table and checks each row against the live value (NETK, RK, CX, CL, EATS, W.ADVERT_GAP) and against the file it names,
-- so the doc and the code cannot drift apart. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- the value a row's constant name has in the running addon
local function live(W, name)
	local owner, key = name:match("^(%a+)%.([%w_]+)$")
	if owner == "NETK" then return W.Mod("Net.Base").NETK[key] end
	if owner == "CX" then return W.Mod("Net.Community").CX[key] end
	if owner == "RK" then return W.Mod("Net.Raincheck").RK and W.Mod("Net.Raincheck").RK[key] end
	if owner == "CL" then return W.Clickers and W.Clickers.LIMITS and W.Clickers.LIMITS[key] end
	if owner == "W" then return W[key] end
	if owner == "OFFERS" then return W.Drive.OFFERS[key] end
	if owner == "EATS" then -- (Wuber Eats, 2.6.0) the EATS table of Wuber/Eats/Net.lua
		local m = W.Mod("Eats.Net")
		return type(m) == "table" and type(m.EATS) == "table" and m.EATS[key] or nil
	end
end

local function readAll(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

test("polestar 19: every number in docs/POLITE-SENDING.md is the live limit", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	local doc = readAll(T.dir .. "/../docs/POLITE-SENDING.md")
	ok(doc, "docs/POLITE-SENDING.md exists")
	if not doc then return end
	local rows, seen = 0, {}
	for line in doc:gmatch("[^\r\n]+") do
		local name, value, file, lineNo = line:match("|%s*`([%w_%.]+)`%s*|%s*(%d+)%s*|%s*`([^`:]+):?(%d*)`%s*|")
		if name then
			rows = rows + 1
			eq(seen[name], nil, name .. " is listed once")
			seen[name] = true
			-- (BK is a local table of Net.Bounty, not exported: its rows are checked against the file below)
			if name:match("^BK%.") == nil then
				eq(live(W, name), tonumber(value), name .. " in the doc equals the live value")
			end
			local src = readAll(T.dir .. "/../" .. file)
			ok(src, file .. " exists")
			if src then
				local short = name:match("%.([%w_]+)$")
				local pat = "%f[%w_]" .. short:gsub("%p", "%%%0") .. "%s*=%s*" .. value .. "%f[%D]"
				ok(src:find(pat), file .. " sets " .. short .. " = " .. value)
				if lineNo ~= "" then -- "file:line": that line of the file is the one that sets it
					local n = 0
					for l in (src .. "\n"):gmatch("([^\n]*)\n") do
						n = n + 1
						if n == tonumber(lineNo) then ok(l:find(pat), file .. ":" .. lineNo .. " is the line that sets " .. short) end
					end
				end
			end
		end
	end
	ok(rows >= 40, "the doc's table lists the limits (" .. rows .. " rows)")
	-- (Wuber Eats) every limit of the EATS table has its row
	for _, k in ipairs({ "BEACON_EVERY", "ANSWER_WAIT", "CANCEL_WAIT", "ORDERS_PER_10MIN", "WAITING_PER_MAGE", "LIVE_ORDERS_PER_BUYER",
		"POSITION_EVERY", "POSITIONS_PER_ORDER", "PIN_FADE", "PIN_HIDE", "SILENT_MAGES" }) do
		ok(seen["EATS." .. k], "EATS." .. k .. " has a row in the Wuber Eats section")
	end
	-- (Booking, 2.6.3) every booking limit has its row
	for _, k in ipairs({ "BOOK_MAX", "BOOK_STEP" }) do
		ok(seen["NETK." .. k], "NETK." .. k .. " has a row in the Riders section")
	end
	-- (Ask when looking, 2.6.3 hotfix) opening burst and closed-window limits have rows
	for _, k in ipairs({ "CLOSED_OTHERS", "OPEN_MAX", "OPEN_BURST_GAP" }) do
		ok(seen["NETK." .. k], "NETK." .. k .. " has a row in the Strangers and contacts section")
	end
	-- (2.6.3 fix step 05) every channel flight-spread limit has its row
	for _, k in ipairs({ "FLY_CHAN_MAX", "FLY_CHAN_MIN", "FLY_CHAN_MAX_DELAY" }) do
		ok(seen["NETK." .. k], "NETK." .. k .. " has a row in the Riders section")
	end
	T.clean(w)
end)

-- guard: tools/failing-first.py reads AGENTS.md from the target tree, so it passes there; on plain main it fails (no link)
test("polestar 19: AGENTS.md links the polite-sending doc", function()
	local a = readAll(T.dir .. "/../AGENTS.md")
	ok(a and a:find("docs/POLITE%-SENDING%.md"), "AGENTS.md's table points to docs/POLITE-SENDING.md")
end)
