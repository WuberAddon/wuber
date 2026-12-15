-- Core/Places.lua (from the garage's search): a position vector's x and y are read from its fields, so a position read
-- makes no GetXY call and no closure. A vector without fields is still asked through GetXY, with the same answers.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

local function setup(spot)
	local w = T.newWorld()
	local c = w:addClient(T.BOB, { spot = spot, class = "MAGE", addons = { "Wuber" } })
	w:advance(2)
	return w, c.W, c.env
end

-- every position the game hands out, as fields (the game's own shape) or only behind GetXY
local function shaped(env, hidden, calls)
	local get = env.C_Map.GetPlayerMapPosition
	env.C_Map.GetPlayerMapPosition = function(...)
		local v = get(...)
		if not v then return v end
		local x, y = v.x, v.y
		local out = { GetXY = function(self) calls[1] = calls[1] + 1 if hidden then return x, y end return self.x, self.y end }
		if not hidden then out.x, out.y = x, y end
		return out
	end
end

local function answers(W)
	local m, x, y = W.MyPosition()
	local name = W.DestHere()
	local cont, wx, wy = W.WorldPos(m, x, y)
	return table.concat({ tostring(m), tostring(x), tostring(y), tostring(name), tostring(cont), tostring(wx), tostring(wy) }, "|")
end

for _, spot in ipairs({ "Ratchet", "Undercity" }) do
	test("perf coords: the same place and position from fields as from GetXY, at " .. spot, function()
		local w, W, env = setup(spot)
		local plain = answers(W)
		local get = env.C_Map.GetPlayerMapPosition
		local calls = { 0 }
		shaped(env, true, calls)
		eq(answers(W), plain, "only GetXY")
		ok(calls[1] > 0, "a vector without fields is asked")
		env.C_Map.GetPlayerMapPosition = get
		calls[1] = 0
		shaped(env, false, calls)
		eq(answers(W), plain, "fields")
		eq(calls[1], 0, "no GetXY call for a vector with its fields")
		T.clean(w)
	end)
end
