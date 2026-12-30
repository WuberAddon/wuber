-- 3.0.0: inside a battleground the game refuses to let an addon join a channel and shows an error: Wuber waits and joins when the match is left.
-- And a name of one Chinese or Korean sign ("First Surname" with a surname of one) is a name.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v300 battleground: no channel is joined inside, and Wuber's is joined soon after the match", function()
	local w = T.newWorld({ seed = 1 })
	local inside, asked = true, 0
	local add = w.addClient
	function w.addClient(self, name, o)
		o = o or {}
		local before = o.prepare
		o.prepare = function(env)
			if before then before(env) end
			env.IsInInstance = function() if inside then return true, "pvp" end return false, "none" end
			local real = env.JoinTemporaryChannel
			env.JoinTemporaryChannel = function(...) if inside then asked = asked + 1 return end return real(...) end
		end
		return add(self, name, o)
	end
	local r = T.rider(w, T.TESTCHAR, { faction = "Horde" })
	w:advance(240)
	eq(asked, 0, "joins asked inside")
	eq(r.W.OnNetwork() and true or false, false, "not on the channel inside")
	inside = false
	w:advance(90)
	ok(r.W.OnNetwork(), "on the channel after the match")
end)

test("v300 names: one Chinese or Korean sign is enough for a word, one Latin letter is not", function()
	local w = T.newWorld({ seed = 1 })
	local d = T.driver(w, "Anna Lift", { faction = "Horde" })
	local good = d.W.Drive.ValidName
	for _, n in ipairs({ "菲比啾比 比", "比 菲比啾比", "菲比", "比", "김 철수", "Anna Lift", "Лев Орлов" }) do ok(good(n), n) end
	for _, n in ipairs({ "A Lift", "Anna B", "É Lift", "Я Орлов", "比  比", "比1", "" }) do ok(not good(n), "refused: " .. n) end
	ok(good("菲比啾比 比", true), "as the group gives it")
end)
