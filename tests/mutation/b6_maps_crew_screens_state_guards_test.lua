-- Mutation run guards for Wuber/UI/Rider/{HomeMap,WorldMap,SeaRoute}.lua,
-- Wuber/UI/Map/Base.lua, and Wuber/UI/Driver/{Crew,Screens,State}.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", opts or { spot = "Undercity", class = "WARLOCK" })
	w:advance(2)
	return w, c
end

---------------------------------------------------------------------------
-- Wuber/UI/Driver/Screens.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Screens.lua:51 (cmp ~=->==: Screens call helper rejects functions)
-- guards Wuber/UI/Driver/Screens.lua:88 (return -> nil: nameOf returns nil instead of title case)
test("mutation b6 maps: Driver.Screens helpers call and nameOf work on valid and invalid inputs", function()
	local w, c = setupClient()
	local SM = c.W.Mod("UI.Driver.Screens")
	eq(SM.call(nil), nil, "call(nil) returns nil")
	eq(SM.call(function(x) return x + 1 end, 4), 5, "call invokes function and returns result")
	eq(SM.nameOf("dan miller"), "Dan Miller", "nameOf title-cases multi-word key")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Driver/State.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/State.lua:141 (cmp <->>=: Price returns raw low price below MIN_PRICE)
test("mutation b6 maps: Driver.State Price clamps below MIN_PRICE up to floor", function()
	local w, c = setupClient()
	local D = c.W.Driver
	local ch = c.W.Char()
	ch.price = 100
	eq(D.kit.Price(), c.W.MIN_PRICE or 5000, "clamps low price to MIN_PRICE")
	ch.price = 12345.6
	eq(D.kit.Price(), 12346, "rounds valid price above floor")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/State.lua:132 (cmp ==->~=: Provider treats nil provider as another addon)
test("mutation b6 maps: Driver.State Provider returns nil when no provider and name when set", function()
	local w, c = setupClient()
	local D = c.W.Driver
	local orig = c.W.provider
	c.W.provider = nil
	eq(D.kit.Provider(), nil, "nil when W.provider is nil")
	c.W.provider = { name = "OtherAddon" }
	eq(D.kit.Provider(), "OtherAddon", "returns provider table name")
	c.W.provider = orig
	T.clean(w)
end)

-- guards Wuber/UI/Driver/State.lua:188 (cmp >=-><: CrewShards ignores zero-shard warlock or counts negative)
test("mutation b6 maps: Driver.State CrewShards sums non-negative lock shards with app", function()
	local w, c = setupClient()
	local D = c.W.Driver
	local sum = D.CrewShards({
		{ role = "lock", app = true, shards = 0 },
		{ role = "lock", app = true, shards = 5 },
		{ role = "lock", app = false, shards = 9 },
		{ role = "helper", app = true, shards = 4 },
	})
	eq(sum, 5, "sums only warlocks with app ~= false and shards >= 0")
	eq(D.CrewShards({}), nil, "returns nil when no warlock shards known")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/State.lua:207 (cmp ~=->==: D.Fix accepts entry without function run)
test("mutation b6 maps: Driver.State Fix validates label and run function", function()
	local w, c = setupClient()
	local D = c.W.Driver
	eq(D.Fix({ "NoRun", "not-a-fn" }), nil, "rejects non-function run")
	local fn = function() end
	local fx = D.Fix({ label = "Go", run = fn })
	ok(fx ~= nil and fx.label == "Go" and fx.run == fn, "accepts valid fix")
	T.clean(w)
end)
