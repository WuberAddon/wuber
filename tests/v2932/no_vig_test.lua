-- 2.9.32: a player of 2.9.31 may still claim a mark in the messages (D fields 25 and 34, Q fields 3 and 11) and send a message of
-- kind VG. Nobody gets anything for it: they stand where any other driver of that price and state stands, nothing is
-- answered, nothing fails, and nothing of the feature is left in the source.
-- Every order is compared with the same scene without the claim. Loaded by tests/run.lua with its helper table T;
-- lua tests/run.lua "2932 no mark"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local V = dofile(T.dir .. "/lib/hear.lua")
local ME, SPOT, OLD = T.TESTCHAR, "Ratchet", "2.9.31"
local CLAIMER = "Mark Mm"
local OTHERS = { { "Plain Aa", 5000 }, { "Plain Bb", 6500 }, { "Plain Cc", 6500 }, { "Plain Dd", 9000 },
	{ "Busy Ee", 5000, { state = "busy", queue = 1 } }, { "Rest Ff", 5000, { state = "paused" } }, { "Hour Gg", 9000, { hour = true } } }
local PIECES = { ("A"):rep(60), ("b"):rep(60), ("7"):rep(55) }

local function say(w, r, name, price, o)
	o = o or {}
	V.hear(w, r, name, { price = price, ver = OLD, chat = o.chat or "WHISPER",
		fields = { [7] = o.state or "open", [13] = tostring(o.queue or 0), [25] = o.claim and "1" or "", [33] = o.hour and "1" or "", [34] = o.claim and "1" or "" } })
end
local function proof(w, r, chat)
	w:inject(CLAIMER, "VG~1~2~123456789~7." .. table.concat(PIECES, "~"), chat, chat == "WHISPER" and r or nil)
	w:advance(0.5)
end
local function rider(seed)
	local w = T.newWorld({ seed = seed or 1 })
	local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = true })
	r.env.GetGameTime = function() return 16, 30 end -- (WUBER HOUR runs)
	T.settle(w)
	return w, r
end
local function names(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = d.name end
	return table.concat(out, ",")
end

-- every order, pick and pairwise answer of this rider, by name
local function orders(r)
	local W, DL = r.W, r.W.DriverList
	local out = { sorted = names(W.DriversSorted()), offered = names(DL.OpenFor(SPOT, 100000)),
		booking = names(W.Booking.Plan(SPOT, 100000).drivers), kit = names(W.UI.Drivers()) }
	for _, o in ipairs({ "best", "offer", "ready", "price" }) do out[o] = names(DL.Sorted(o)) end
	local me, before = W.drivers[W.Key(CLAIMER)], {}
	for _, d in ipairs(OTHERS) do
		local o = W.drivers[W.Key(d[1])]
		before[#before + 1] = d[1] .. " " .. tostring(W.PickBefore(me, o)) .. " " .. tostring(W.PickBefore(o, me)) .. " " .. tostring(W.LowerFare(me, o))
	end
	out.before = table.concat(before, "; ")
	return out
end
local KINDS = { "sorted", "offered", "booking", "kit", "best", "offer", "ready", "price", "before" }

for _, case in ipairs({ { "the same price", 6500 }, { "dearer than all", 9500 }, { "the cheapest", 5000 }, { "busy", 5000, { state = "busy", queue = 1 } },
	{ "paused", 5000, { state = "paused" } }, { "in WUBER HOUR", 8000, { hour = true } } }) do
	test("2932 no mark: a claim changes no order, " .. case[1], function()
		local got = {}
		for i, claim in ipairs({ false, true }) do
			local w, r = rider(1)
			for _, d in ipairs(OTHERS) do say(w, r, d[1], d[2], d[3]) end
			local o = { claim = claim }
			for k, v in pairs(case[3] or {}) do o[k] = v end
			say(w, r, CLAIMER, case[2], o)
			if claim then proof(w, r, "WHISPER") proof(w, r, "CHANNEL") else w:advance(1) end
			local d = r.W.drivers[r.W.Key(CLAIMER)]
			ok(d and not r.W.IsHidden(d.key), "listed")
			got[i] = orders(r)
			ok(got[i].sorted:find(CLAIMER, 1, true), "in the list")
			eq(r.W.lastError, nil, "no error")
			T.clean(w)
		end
		for _, k in ipairs(KINDS) do eq(got[2][k], got[1][k], k) end
	end)
end

test("2932 no mark: a rider asks nobody for a proof and answers none, in ten minutes with the window open", function()
	local sent = {}
	for i, claim in ipairs({ false, true }) do
		local w, r = rider(3)
		r.W.UI.Toggle(true)
		w:advance(3)
		local from = #w.addonLog
		for _ = 1, 20 do
			say(w, r, CLAIMER, 6500, { claim = claim, chat = "CHANNEL" })
			if claim then proof(w, r, "CHANNEL") proof(w, r, "WHISPER") else w:advance(1) end
			w:advance(28)
		end
		local kinds = {}
		for at = from + 1, #w.addonLog do
			local e = w.addonLog[at]
			if e.from == r.player.name then
				local kind, _, f = r.W.Decode(e.text)
				ok(kind, "a kind every release knows: " .. tostring(e.text))
				if kind == "Q" then eq((f[3] or "") .. (f[11] or ""), "", "Q fields 3 and 11 are empty") end
				kinds[kind .. " " .. tostring(e.chatType)] = (kinds[kind .. " " .. tostring(e.chatType)] or 0) + 1
			end
		end
		local out = {}
		for k, n in pairs(kinds) do out[#out + 1] = k .. " " .. n end
		table.sort(out)
		sent[i] = table.concat(out, ", ")
		eq(r.W.lastError, nil, "no error")
		T.clean(w)
	end
	eq(sent[2], sent[1], "the same messages as without the claim")
end)

test("2932 no mark: a driver with old saved proofs answers the question for one with an ordinary D and nothing else", function()
	local w = T.newWorld({ seed = 5 })
	local proofs = { ["anita lift"] = "7." .. ("A"):rep(171) }
	local d = T.driver(w, T.ANITA, { saved = { Wuber = { vig = true, vigSeen = true, vigProofs = proofs } } })
	T.goOnline(d)
	T.settle(w)
	V.online(w, "Old Rider")
	w:advance(30)
	local from = #w.addonLog
	w:inject("Old Rider", "Q~1~1~~1~~~~" .. OLD .. "~~~~1", "WHISPER", d)
	w:advance(90)
	local answers = 0
	for at = 1, #w.addonLog do
		local e = w.addonLog[at]
		if e.from == d.player.name then
			local kind, _, f = d.W.Decode(e.text)
			ok(kind, "a kind every release knows: " .. tostring(e.text))
			if kind == "D" then eq((f[25] or "") .. (f[34] or ""), "", "D fields 25 and 34 are empty: " .. e.text) end
			if at > from and e.target == "Old Rider" then
				eq(kind, "D", "only the D")
				answers = answers + 1
			end
		end
	end
	ok(answers >= 1, "the question itself is answered")
	eq(d.W.db.vigProofs["anita lift"], proofs["anita lift"], "what was saved is not wiped")
	eq(d.W.lastError, nil, "no error")
	T.clean(w)
end)

test("2932 no mark: the shipped source holds nothing of it", function()
	local root, found = T.dir .. "/../Wuber", {}
	local function look(folder)
		for _, path in ipairs(H.listFiles(folder)) do
			local name = path:match("([^/\\]+)$")
			if name:find("%.lua$") or name:find("%.toc$") then
				local fh = assert(io.open(path, "rb"))
				local n = 0
				for line in (fh:read("*a") .. "\n"):gmatch("(.-)\r?\n") do
					n = n + 1
					local hit = line:find("VIG") or line:find("Vig%f[%A]") or line:find("Vig%u") or line:find("%f[%a]vig%f[%A]") or line:find("%f[%a]vig%u")
						or line:find("%l_vig") or line:find("Very Important") or line:find("[Gg]eezer") or line:find('"VG"')
					if hit then found[#found + 1] = name .. ":" .. n .. " " .. line:sub(1, 120) end
				end
				fh:close()
			elseif not name:find("%.") then
				look(folder .. "/" .. name)
			end
		end
	end
	look(root)
	eq(table.concat(found, "\n"), "", "left over")
end)
