-- 3.0.0: several riders ask one driver at the same moment (many are told when one opens). Every yes goes out before the places in the queue of
-- the others, or the last riders give up on a driver who had said yes long ago.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local function rush(n)
	local w = T.newWorld()
	local d = P.driver(w, P.DRIVER)
	local names = {}
	for i = 1, n do
		names[i] = "Rush" .. string.char(64 + i) .. " Rider"
		w:addBot(names[i], { spot = "Orgrimmar", class = "MAGE" })
	end
	T.settle(w)
	P.open(w, d)
	w:advance(4)
	local row, at = {}, w.time
	for i, name in ipairs(names) do
		w:inject(name, "R~1~Abcde" .. string.char(64 + i) .. "~Ratchet~20000~1~5~2.9.12", "WHISPER", d)
	end
	w:advance(30)
	for _, e in ipairs(w.addonLog) do
		if e.from == P.DRIVER and e.at >= at and e.result == 0 and e.text then
			local kind, id = e.text:match("^(%u+)~%d+~(Abcde%u)")
			if kind then row[#row + 1] = { kind = kind, id = id, to = e.target, at = e.at - at } end
		end
	end
	return w, row, names
end

test("yes before places: seven riders ask at once: each has the driver's yes within 8 seconds, and their place too", function()
	local w, row, names = rush(7)
	local yes, place, first = {}, {}, {}
	for _, m in ipairs(row) do
		first[m.to] = first[m.to] or m.kind
		if m.kind == "A" then yes[m.to] = yes[m.to] or m.at elseif m.kind == "P" then place[m.to] = m.at end
	end
	local places = 0
	for _, name in ipairs(names) do
		ok(yes[name], name .. ": a yes")
		ok(yes[name] <= 8, name .. ": the yes went out after " .. string.format("%.1f", yes[name]) .. " s")
		eq(first[name], "A", name .. ": the yes is the first word")
		if place[name] then places = places + 1 end
	end
	ok(places >= 5, "who waits is told their place: " .. places)
	T.clean(w)
end)

test("yes before places: only the yes: a word that goes to the same rider keeps its turn, and so does everything else that waits", function()
	local w = T.newWorld()
	local r = P.rider(w, P.RIDER)
	w:addBot("Cal Brown", { spot = "Orgrimmar", class = "MAGE" })
	w:addBot("Ann Moss", { spot = "Orgrimmar", class = "MAGE" })
	w:addBot("Ben Moss", { spot = "Orgrimmar", class = "MAGE" })
	T.settle(w)
	w:advance(10)
	local at = w.time
	local function say(to, kind, ...) ok(r.W.SendTo(to, kind, ...), "control: " .. kind .. " to " .. to) end
	for i = 1, 6 do say("Cal Brown", "S", "Abcde" .. string.char(70 + i), "invited") end -- (the messages that may go at once are used up)
	say("Ann Moss", "P", "AbcdeA", 2, 60)
	say("Ann Moss", "S", "AbcdeA", "summoning")
	say("Ann Moss", "P", "AbcdeC", 1, 0)
	say("Ben Moss", "A", "AbcdeB", 20000, 5)
	say("Ann Moss", "A", "AbcdeD", 20000, 5)
	w:advance(30)
	local got = {}
	for _, e in ipairs(w.addonLog) do
		local kind, id = (e.text or ""):match("^(%u)~%d+~Abcde(%u)")
		if e.from == P.RIDER and e.at >= at and id and id < "E" then got[#got + 1] = kind .. id end
	end
	eq(table.concat(got, " "), "PA SA AB PC AD")
	T.clean(w)
end)
