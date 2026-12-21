local T = ...

-- 20261220-105441-H-Wuber-Net-Rings-lua
do
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle rings retries a dropped D push for a target not in fb.riders", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	W.RINGS_ON = true

	local Rings = W.Mod("Net.Rings")
	local B = W.Mod("Net.Base")
	local rb = W.Mod("Net.RingBudget")
	ok(rb and type(rb.offer) == "function", "Net.RingBudget is loaded")

	local targetKey = "testchar"
	local now = 1000
	local origNow, origOffer = B.now, rb.offer
	B.now = function() return now end

	W.drivers[targetKey] = {
		key = targetKey,
		name = "Testchar",
		addr = "Testchar",
		dest = "Orgrimmar",
		ver = Rings.K.MIN_VER,
		heard = now,
	}
	B.fb.riders[targetKey] = nil

	local offers, lastDone = 0, nil
	rb.offer = function(class, key, addr, kind, argsFn, done)
		if class == "push" and key == targetKey and kind == "D" then
			offers = offers + 1
			lastDone = done
		end
		return true
	end

	local beacon = { dest = "Orgrimmar", state = "OPEN", price = 5000 }
	local sigFn = function(b) return b.dest .. "|" .. b.state .. "|" .. tostring(b.price) end
	local argsFn = function(nb) return nb.dest, nb.state, nb.price end

	Rings.tick(beacon, sigFn, argsFn)
	eq(Rings.stats().errors, 0, "no errors on open tick")
	ok(Rings.isMember(targetKey), "Testchar is in the ring")
	eq(offers, 1, "initial D push was offered")
	ok(type(lastDone) == "function", "budget received a done callback")

	lastDone("dropped")

	now = now + B.NETK.BEACON_GAP + 1
	Rings.tick(beacon, sigFn, argsFn)
	eq(Rings.stats().errors, 0, "no errors on retry tick")
	eq(offers, 2, "dropped D push is offered again on the next round")

	B.now, rb.offer = origNow, origOffer
	T.clean(w)
end)
end

-- 20261219-081846-H-Wuber-Net-Rings-lua
do
local test, eq, ok = T.test, T.eq, T.ok
local newWorld, clean = T.newWorld, T.clean

test("pitrickle silent stat counts a member who timed out when shrinking from 31 to 30", function()
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, faction = "Horde" })
	local W = c.W
	local B = W.Mod("Net.Base")
	local Rings = W.Mod("Net.Rings")
	local K = Rings.K

	local oldOn = W.RINGS_ON
	local oldNow = B.now
	local now = oldNow()
	W.RINGS_ON = true
	B.now = function() return now end

	local beacon = { dest = "Orgrimmar", state = "open", price = 0 }
	local sig = function() return "s1" end
	local bargs = function() return "a" end

	local victimKey
	for i = 1, K.FAST_ABOVE + 1 do
		local key = string.format("drv_%02d", i)
		victimKey = key
		W.drivers[key] = {
			key = key,
			name = "Testchar" .. i,
			addr = "Testchar" .. i,
			dest = "Orgrimmar",
			ver = K.MIN_VER,
			heard = now,
		}
	end

	Rings.tick(beacon, sig, bargs)
	eq(Rings.size(), K.FAST_ABOVE + 1, "31 members in ring")
	local win31 = Rings.stats().window
	local before = Rings.stats().silent

	now = now + win31 + 1
	W.drivers[victimKey] = nil
	Rings.tick(beacon, sig, bargs)

	eq(Rings.size(), K.FAST_ABOVE, "30 members remain in ring")
	ok(Rings.stats().window > win31, "30-member window jumped above 31-member window")
	eq(Rings.stats().silent, before + 1, "silent departure counted against previous 31-member window")

	B.now = oldNow
	W.RINGS_ON = oldOn
	clean(w)
end)
end
