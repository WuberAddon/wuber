-- Do the tests of this folder see a broken Wuber? One line of main's Wuber is changed on its way into the windows, and
-- X.differ (tests/lib/twin.lua) must part the run from the untouched one, at the message the change is about. A test that
-- passes on broken code is worse than none, so a line that is not there any more (it changed on main) is a failure too:
-- put the new one here. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local test, ok, eq = T.test, T.ok, T.eq

-- one whole paid ride with five stars, then a ride the rider cancels in the group
local function script(w)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	for _, n in ipairs({ P.CLICK1, P.CLICK2 }) do d.W.Drive.SetBookOwn(P.key(n), true) end -- (2.9.6: the rider hears the names of those who may take the fare)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.finish(w, d, r, 10000, 5)
	w:move(P.RIDER, "Orgrimmar")
	r.W.ClearRide()
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cancel(w, r)
	w:advance(10)
end

-- { what is broken, the file, its text, what it becomes, words of the message where the two runs must part }
local BROKEN = {
	{ "the yes comes a second late", "Net/Requests.lua", 'if not W.SendTo(to, "A", acceptArgs(id, price, eta, sendRec)) then return false end',
		'local late = acceptArgs W.After(1, function() W.SendTo(to, "A", late(id, price, eta, sendRec)) end)', "WUBER | WHISPER" },
	{ "a name fewer in the crew the rider may pay", "Net/Requests.lua", 'if n and n ~= "" and #args < 9 then', 'if n and n ~= "" and #args < 4 then', "| S~1~" },
	{ "the rider's landing is not told", "Net/Rides.lua", 'W.SendTo(r.addr, "L", r.id)', "local _ = r.id", "| L~1~" },
	{ "a star less", "Net/Rides.lua", 'W.SendTo(r.addr, "T", r.id, stars)', 'W.SendTo(r.addr, "T", r.id, stars - 1)', "| T~1~" },
	{ "a cancel nobody hears", "Net/Rides.lua", 'W.SendTo(r.addr, "C", r.id)\n\tlocal begun', 'local begun', "| C~1~" },
	{ "the crew is not told the fare", "Drive/Trade.lua", 'call("Do", "PAID", c.name, amount)', 'call("Apply", "PAID", W.myKey, c.name, amount)', "| PAID~1~" },
	{ "the summon's end said twice", "Drive/Cast.lua", 'if cast.name then call("Do", "END", cast.name, ok and 1 or 0) end',
		'if cast.name then call("Do", "END", cast.name, ok and 1 or 0) call("Do", "END", cast.name, ok and 1 or 0) end', "| END~1~" },
	{ "a settings field gone", "Drive/Team.lua", 'DR.Send("CFG", unpack(f, 1, nFields))', 'DR.Send("CFG", unpack(f, 1, nFields - 2))', "| CFG~1~" },
	{ "the driver's price on the beacon", "Net/Beacons.lua", "b.price, W.PlainName(b.service), b.state,", "b.price + 100, W.PlainName(b.service), b.state,", "| D~1~" },
	{ "the thank-you whisper", "Net/Rides.lua", "function W.ThankDriver(r)", "function W.ThankDriver(r) do return end", "whispers" },
}

local whole -- the untouched run, once
local function untouched()
	if not whole then
		local w = X.world({ all = "old" })
		script(w)
		whole = X.record(w)
	end
	return whole
end

for _, b in ipairs(BROKEN) do
	local what, file, was, now, where = unpack(b)
	test("same messages, a broken Wuber is seen: " .. what, function()
		X.withOld(function()
			local found = 0
			local w = X.world({ all = "old" }, { rewrite = function(addon, name, text)
				if addon ~= "Wuber" or name:gsub("\\", "/") ~= file then return text end
				local a, z = text:find(was, 1, true)
				if not a then return text end
				if text:find(was, z + 1, true) then error(file .. " has this text twice: " .. was, 0) end
				found = found + 1
				return text:sub(1, a - 1) .. now .. text:sub(z + 1)
			end })
			pcall(script, w) -- (a broken ride may also stop the script; what was sent until then counts)
			eq(found, 2, file .. ": the text to break is not there (once in each of the two windows): " .. was)
			local d = X.differ(untouched(), X.record(w))
			ok(d, "nobody would notice")
			ok(d:find(where, 1, true), "seen at another place than " .. where .. ": " .. d)
		end)
	end)
end

-- and the comparison itself: the same run twice is the same, and a small thing in any part of a record is seen
test("same messages, sensitivity: every part of what a run did is compared", function()
	X.withOld(function()
		local a = untouched()
		local w = X.world({ all = "old" })
		script(w)
		local b = X.record(w)
		eq(X.differ(a, b), nil, "the same script twice")
		local seen = {}
		for _, id in ipairs(b.order) do
			seen[id:match(", (.*)$")] = true
			local list = b.rows[id]
			local last = list[#list]
			local words, at = last.words, last.at
			last.words = words .. "."
			ok(X.differ(a, b), id .. ": one letter more")
			last.words, last.at = words, at + X.SLACK * 2
			ok(X.differ(a, b), id .. ": later")
			last.at = at
			list[#list] = nil
			ok(X.differ(a, b), id .. ": one fewer")
			list[#list + 1] = last
		end
		for _, road in ipairs({ "addon messages", "whispers", "clicked macros", "invites", "summons", "trades" }) do ok(seen[road], "the run has " .. road) end
		for i, line in ipairs(b.last) do
			b.last[i] = line .. "."
			ok(X.differ(a, b), "how it ended: " .. line)
			b.last[i] = line
		end
		eq(X.differ(a, b), nil, "and the same again")
	end)
end)
