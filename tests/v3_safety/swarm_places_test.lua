-- The swarm's light clients have no screens: Swarm.whereScreen answers UI.RiderPlaces() for them (tests/lib/swarm.lua), so what it
-- measures does not hang on how the page "Where to?" keeps its places.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)

local function light()
	local w = T.newWorld()
	local c = Swarm.addClient(w, "Petra Kettle", { light = true, spot = "Orgrimmar", class = "MAGE" })
	w:advance(10)
	return w, c, c.W
end
local function driver(W, name, dest, state, told)
	W.drivers[W.Key(name)] = { name = name, key = W.Key(name), dest = dest, state = state or "open", price = 5000, told = told, heard = 0 }
end

test("swarm places: a light client says through UI.RiderPlaces what its \"Where to?\" would show", function()
	local w, c, W = light()
	driver(W, "Ann One", "Ratchet") driver(W, "Bea Two", "Ratchet") driver(W, "Cal Three", "Everlook")
	driver(W, "Dee Four", "Gadgetzan", "busy") driver(W, "Eve Five", "Winterspring", "open", true)
	c.swarmWhere = true
	Swarm.whereScreen(c)
	local p = W.UI.RiderPlaces()
	eq(p.tiles, nil, "the window is shut")
	Swarm.setWindow(c, true)
	Swarm.whereScreen(c)
	p = W.UI.RiderPlaces()
	local got = {}
	for _, t in ipairs(p.tiles) do got[#got + 1] = t.place .. (t.served and "+" or "") end
	eq(table.concat(got, ","), "Ratchet+,Everlook+,Orgrimmar", "the places drivers she heard herself go to, then a capital")
	eq(p.open, 3, "open drivers she heard herself")
	eq(p.picked, nil, "no place picked")
	local home = type(W.UI.state) == "table" and type(W.UI.state.screens) == "table" and W.UI.state.screens.home
	ok(not (type(home) == "table" and home.where), "nothing is written into a page")
	Swarm.setWindow(c, false)
	eq(W.UI.RiderPlaces().tiles, nil, "shut again")
	eq(#W.errorLog, 0, "no error")
end)
