-- Net.HelperChannels (2.6.5): the channel name the Wuber Helper's file gives for this character's world, one voice for
-- where the channel walk starts. Only `live` is read; this client's own dead names beat it; nothing needs the Helper.
local T = ...
local H, test, eq = T.H, T.test, T.eq
local newWorld, clean = T.newWorld, T.clean

local NAME = "WuberRideH" -- any name of the Horde walk's shape
local DAY = 86400

local function client(opts)
	opts = opts or {}
	local w = newWorld({ realm = H.FOUNDER_REALM })
	local c = w:addClient("Rider One", { spot = "Orgrimmar", class = "MAGE", faction = opts.faction or "Horde",
		saved = opts.db and { Wuber = opts.db } or nil })
	w:advance(2)
	return w, c
end

local function now(c) return c.env.time() end

local function data(c, rs, f, entry)
	if entry.made == nil then entry.made = now(c) end
	c.env.WuberHelperData = { v = 1, made = now(c), channels = { [rs] = { [f] = entry } } }
end

local function mine(c) return c.W.Ruleset(), "H" end

local function hint(c, world) return c.W.HelperChannelHint(world) end

test("helper channel hint 265: no Helper, no file key: nothing", function()
	local w, c = client()
	c.env.WuberHelperData = nil
	eq(hint(c), nil, "no Helper")
	c.env.WuberHelperData = { v = 1, made = now(c) }
	eq(hint(c), nil, "no channels key")
	clean(w)
end)

test("helper channel hint 265: the live name of this character's world is returned", function()
	local w, c = client()
	local rs, f = mine(c)
	data(c, rs, f, { live = NAME })
	eq(hint(c), NAME, "own world by default")
	eq(hint(c, rs .. "|H"), NAME, "own world by key")
	data(c, rs, f, { live = "WuberNet" })
	eq(hint(c), "WuberNet", "name 1 of every walk")
	data(c, rs, f, { live = "wubervanh2" })
	eq(hint(c), "wubervanh2", "case and round number")
	clean(w)
end)

test("helper channel hint 265: older than 24 h or dated wrong is ignored", function()
	local w, c = client()
	local rs, f = mine(c)
	data(c, rs, f, { live = NAME, made = now(c) - DAY + 60 })
	eq(hint(c), NAME, "just inside 24 h")
	data(c, rs, f, { live = NAME, made = now(c) - DAY - 60 })
	eq(hint(c), nil, "older than 24 h")
	data(c, rs, f, { live = NAME, made = now(c) + DAY })
	eq(hint(c), nil, "a day in the future")
	for _, bad in ipairs({ "soon", {}, false, 0 / 0, 1 / 0, -1 }) do
		data(c, rs, f, { live = NAME, made = bad })
		eq(hint(c), nil, "made = " .. tostring(bad))
	end
	c.env.WuberHelperData = { channels = { [rs] = { [f] = { live = NAME } } } }
	eq(hint(c), nil, "no made")
	clean(w)
end)

test("helper channel hint 265: malformed data is ignored without an error", function()
	local w, c = client()
	local rs, f = mine(c)
	local made = now(c)
	for i, bad in ipairs({
		7, "x", true,
		{ channels = 7 }, { channels = "x" }, { channels = { [rs] = 7 } }, { channels = { [rs] = { [f] = "x" } } },
	}) do
		c.env.WuberHelperData = bad
		eq(hint(c), nil, "shape " .. i)
	end
	for i, live in ipairs({ 7, {}, true, "", "Trade", "LookingForGroup", "Wuber", "Wuberh", "WuberRideA",
		"Wuber Ride H", "WuberRideH|cff", "WuberAAAAAAAAAAAAH" }) do
		data(c, rs, f, { live = live, made = made })
		eq(hint(c), nil, "live " .. i)
	end
	data(c, rs, f, {})
	eq(hint(c), nil, "no live")
	for _, world in ipairs({ 7, "", "?|H", rs, rs .. "|X" }) do eq(hint(c, world), nil, "world " .. tostring(world)) end
	clean(w)
end)

test("helper channel hint 265: the Helper's dead list is not read", function()
	local w, c = client()
	local rs, f = mine(c)
	data(c, rs, f, { live = NAME, dead = { NAME:lower() } })
	eq(hint(c), NAME, "only this client's own test makes a name dead")
	data(c, rs, f, { dead = { "wubernet" } })
	eq(hint(c), nil, "a dead list alone says nothing")
	clean(w)
end)

test("helper channel hint 265: this client's own saved dead name beats the Helper", function()
	local w, c = client()
	local rs, f = mine(c)
	local key = rs .. "|H"
	data(c, rs, f, { live = NAME })
	c.W.db.chanCycle = { worlds = { [key] = { dead = { [NAME:lower()] = now(c) } } } }
	eq(hint(c), nil, "dead here by our own test")
	c.W.db.chanCycle = { worlds = { [rs .. "|A"] = { dead = { [NAME:lower()] = now(c) } } } }
	eq(hint(c), NAME, "dead only in another world")
	eq(c.W.db.chanCycle.worlds[key], nil, "reading writes nothing")
	c.W.db.chanCycle = "broken"
	eq(hint(c), NAME, "a broken saved table is no error")
	clean(w)
end)

test("helper channel hint 265: another world's entry is never used", function()
	local w, c = client()
	local rs = c.W.Ruleset()
	local other = rs == "EU-PvE" and "US-PvP" or "EU-PvE"
	data(c, other, "H", { live = NAME })
	eq(hint(c), nil, "other ruleset")
	data(c, rs, "A", { live = "WuberRideA" })
	eq(hint(c), nil, "other faction")
	local w2, a = client({ faction = "Alliance" })
	data(a, a.W.Ruleset(), "A", { live = "WuberRideA" })
	eq(hint(a), "WuberRideA", "an Alliance character reads the A entry")
	clean(w)
	clean(w2)
end)
