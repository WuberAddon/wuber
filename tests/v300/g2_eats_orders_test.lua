-- Wuber Eats: the answers a window gives by itself never fill its line of messages, and the Mage of my own server stays on the list as she
-- said it herself.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)

local function letters(i) return string.char(65 + math.floor(i / 26) % 26, 97 + i % 26) end
local function count(w, from, sub)
	local n = 0
	for _, e in ipairs(w:messages("O", from, "WHISPER")) do if e.text:find("~" .. sub .. "~", 1, true) then n = n + 1 end end
	return n
end

test("v300 g2 eats: many buyers asking one Mage at once: her own messages do not wait behind the refusals", function()
	local w = T.newWorld()
	local m = E.mage(w, T.ANA)
	T.settle(w)
	m.W.Eats.SignUp()
	w:advance(20)
	for i = 1, 40 do
		local name = "Buyer " .. letters(i)
		w:addBot(name, { spot = "Orgrimmar" })
		w:inject(name, "O~1~o~e1~" .. ("A%05d"):format(i) .. "~1454~wx1", "WHISPER", m)
	end
	w:advance(1)
	ok(m.W.QueueLength() <= 10, "messages waiting: " .. m.W.QueueLength())
	w:advance(12)
	local before = count(w, T.ANA, "d")
	w:inject("Buyer " .. letters(1), "O~1~o~e1~B00001~1454~wx1", "WHISPER", m)
	w:advance(3)
	eq(count(w, T.ANA, "d"), before + 1, "answered again a moment later")
	T.clean(w)
end)

test("v300 g2 eats: messages about orders nobody here knows: each player hears it a few times, and the next player still does", function()
	local w = T.newWorld()
	local b = T.rider(w, T.BEA, { class = "WARRIOR" })
	T.settle(w)
	for _, name in ipairs({ T.CAL, T.ANA }) do w:addBot(name, { spot = "Orgrimmar" }) end
	for i = 1, 20 do w:inject(T.CAL, "O~1~a~e1~" .. ("C%05d"):format(i), "WHISPER", b) end
	w:advance(1)
	ok(b.W.QueueLength() <= 3, "messages waiting: " .. b.W.QueueLength())
	w:inject(T.ANA, "O~1~a~e1~A00001", "WHISPER", b)
	w:advance(30)
	eq(count(w, T.BEA, "x"), 4, "three to the first, one to the second")
	T.clean(w)
end)

test("v300 g2 eats: a thank-you or a rating for an order long forgotten needs no answer", function()
	local w = T.newWorld()
	local m = E.mage(w, T.ANA)
	T.settle(w)
	w:addBot(T.CAL, { spot = "Orgrimmar" })
	w:inject(T.CAL, "O~1~g~e1~A00001", "WHISPER", m)
	w:inject(T.CAL, "O~1~t~e1~A00002~5", "WHISPER", m)
	w:advance(5)
	eq(count(w, T.ANA, "x"), 0)
	T.clean(w)
end)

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
local function mage(w, r, on, fee, tag, whisper)
	w:inject("Twin Mage", "E~1~e1~" .. on .. "~A~40~40~" .. fee .. "~1453~0" .. (tag and "~~~~" .. tag or ""), whisper and "WHISPER" or "CHANNEL", r, not whisper and "WUBER" or nil, not whisper and r.W.CHANNEL or nil)
	for _, c in ipairs(r.W.Eats.Couriers()) do if c.key == r.W.Key("Twin Mage") then return c end end
end

test("v300 g2 eats: a word that does not say where it comes from changes nothing of a Mage who said she is here", function()
	local w, r = rider()
	ok(mage(w, r, 1, 5000, "H7055"), "control: listed")
	for _, tag in ipairs({ false, "-" }) do
		local c = mage(w, r, 0, 5000, tag or nil)
		ok(c, "still listed after another one of the name stopped")
		c = mage(w, r, 1, 90000, tag or nil)
		eq(c and c.fee, 5000, "with her own fee")
	end
	eq(mage(w, r, 1, 7000, "H7055").fee, 7000, "her own word counts")
	eq(mage(w, r, 0, 7000, "H7055"), nil, "and she stops by it")
	ok(mage(w, r, 1, 5000), "an older Mage, who never says it, is listed as ever")
	eq(mage(w, r, 1, 6000).fee, 6000, "and says her fee as ever")
	eq(mage(w, r, 0, 6000), nil, "and stops as ever")
	T.clean(w)
end)
