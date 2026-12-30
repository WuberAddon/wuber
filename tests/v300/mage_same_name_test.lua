-- Wuber Eats: two Mages of one name on servers of two realm types. The one I can reach stays on my list whatever the other one says.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function rider()
	local w = T.newWorld({ seed = 1, realm = "" })
	local add = w.addClient
	function w.addClient(self, name, o)
		if name == T.TESTCHAR then
			o.prepare = function(env)
				local real = env.UnitGUID
				env.UnitGUID = function(u) if u == "player" then return "Player-" .. 6928 .. "-0A1B2C3D" end return real(u) end
			end
		end
		return add(self, name, o)
	end
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance", realm = "", money = 9000000, class = "WARRIOR" })
	T.settle(w)
	eq(r.W.RulesetKnown(), "US-RP", "control: my realm type is known")
	return w, r
end
local function mage(w, r, fee, tag) w:inject("Twin Mage", "E~1~e1~1~A~40~40~" .. fee .. "~1453~0" .. (tag and "~~~~" .. tag or ""), "CHANNEL", r, "WUBER", r.W.CHANNEL) end
local function row(r) for _, c in ipairs(r.W.Eats.Couriers()) do if c.key == r.W.Key("Twin Mage") then return c end end end

test("v300 mage same name: a word from another realm type neither takes the Mage of mine away nor changes her fee", function()
	local w, r = rider()
	mage(w, r, 5000, "H7055")
	ok(row(r), "control: listed")
	mage(w, r, 9000, "A6939")
	ok(row(r), "still listed")
	eq(row(r).fee, 5000, "with her own fee")
	T.clean(w)
end)

test("v300 mage same name: one who had not said her realm type goes when she says another one", function()
	local w, r = rider()
	mage(w, r, 5000)
	ok(row(r), "control: listed, nobody knows from where")
	mage(w, r, 5000, "A6939")
	eq(row(r), nil, "gone")
	T.clean(w)
end)
