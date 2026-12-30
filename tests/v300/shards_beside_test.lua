-- somebody who joins the group and stands beside the driver already needs no Soul Shard: riders never read "paused" for them.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANA, BOB, CAM, FAY = "Ana Smith", "Bob Helper", "Cam Helper", "Fay Friend"
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function setup(shards, withFay)
	local w = H.NewWorld({})
	w.helperEvents = false
	local crew = {}
	for _, n in ipairs({ BOB, CAM }) do crew[#crew + 1] = { name = n, role = "helper", app = false } end
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = shards, saved = { Wuber = { chars = { [key(ANA)] = { crew = crew, captain = "", wizard = true } } } } })
	local all = { ANA, BOB, CAM }
	for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	w:addBot(FAY, { spot = SPOT, class = "ROGUE" })
	if withFay then all[#all + 1] = FAY end
	w:group(all)
	w:advance(5)
	return w, ana, ana.W.Drive
end
local function looks(w, DR, secs)
	local seen, n = {}, 0
	for _ = 1, secs * 4 do
		local c = DR.customers[key(FAY)]
		local b = DR.NetBeacon and DR.NetBeacon()
		seen[#seen + 1] = tostring(DR.AutoPauseReason()) .. "/" .. tostring(c and c.state) .. "/" .. tostring(b and b.state)
		if DR.AutoPauseReason() == "shards" then n = n + 1 end
		w:advance(0.25)
	end
	return n, table.concat(seen, " ")
end

test("beside: one shard, a friend who stands beside me is in the group when I press Open: riders never read paused", function()
	local w, ana, DR = setup(1, true)
	ok(DR.SetOpen(true), "open")
	local n, trace = looks(w, DR, 4)
	eq(n, 0, "looks that read paused for shards (reason/friend's row/beacon): " .. trace)
	T.clean(w)
end)

test("beside: one shard, open, a friend who stands beside me joins the group: riders never read paused", function()
	local w, ana, DR = setup(1, false)
	ok(DR.SetOpen(true), "open")
	w:advance(5)
	eq(DR.AutoPauseReason(), nil, "open before")
	w:join(w:player(ANA), w:player(FAY))
	local n, trace = looks(w, DR, 4)
	eq(n, 0, "looks that read paused for shards (reason/friend's row/beacon): " .. trace)
	T.clean(w)
end)

test("beside: five shards: the same friend changes nothing", function()
	local w, ana, DR = setup(5, true)
	ok(DR.SetOpen(true), "open")
	local n, trace = looks(w, DR, 4)
	eq(n, 0, trace)
	T.clean(w)
end)
