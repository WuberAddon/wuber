-- Issue #337: a public "tp" ask reads exactly like a "summon" ask (the maintainer's decision, 4 Dec 2026).
-- "wtb tp to uc" is a buyer for Undercity (counted as demand), "wts tp uc" is a seller of a summon to Undercity
-- (read by the Heard in chat reader). "tp" counts only as a whole word: never inside "http", "setup" or "tptank".
-- The driver sells at Orgrimmar. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function driver()
	local w = T.newWorld()
	local a = w:addClient("Keldorn", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = a.W.Drive
	DR.opts().watchPublic = true
	DR.opts().autoPublic = true
	DR.SetOpen(true)
	w:advance(3)
	return w, a, DR
end

-- What the public reader does with a line: the rule's answer and reason, a rider or not, a demand-log line or not.
local n = 0
local function read(DR, line)
	n = n + 1
	local who = "Zedtp" .. string.rep("x", n)
	local v, why = DR.Careful(line, "public", "Bramblex")
	local before = #DR.Log().asks
	DR.PublicLine(line, who, true)
	return { verdict = v, why = why, want = DR.PublicWant(line), rider = DR.customers[key(who)] ~= nil,
		counted = #DR.Log().asks - before }
end

test("fix337 a tp buyer for another place is counted as demand like a summon buyer", function()
	local w, a, DR = driver()
	for _, pair in ipairs({ { "wtb tp to uc", "wtb summon to uc" }, { "WTB TP UC", "WTB SUMMON UC" },
		{ "lf tp uc", "lf summon uc" } }) do
		local tp, sum = read(DR, pair[1]), read(DR, pair[2])
		eq(tp.want, "elsewhere", "PublicWant: " .. pair[1])
		eq(tp.verdict, "ignore", "verdict: " .. pair[1])
		eq(tp.why, "another place", "reason: " .. pair[1])
		eq(tp.rider, false, "no rider: " .. pair[1])
		eq(tp.counted, 1, "demand counted: " .. pair[1])
		eq(tp.want, sum.want, "same as summon: " .. pair[1])
		eq(tp.why, sum.why, "same reason as summon: " .. pair[1])
		eq(tp.counted, sum.counted, "same demand as summon: " .. pair[1])
	end
	T.clean(w)
end)

test("fix337 a tp ask for my place is a rider and counted", function()
	local w, a, DR = driver()
	local r = read(DR, "wtb tp to org")
	eq(r.want, "match", "PublicWant: wtb tp to org")
	ok(r.verdict ~= "ignore", "not ignored: " .. tostring(r.verdict) .. " " .. tostring(r.why))
	eq(r.rider, true, "a rider")
	eq(r.counted, 1, "demand counted")
	T.clean(w)
end)

test("fix337 a tp seller is read like a summon seller", function()
	local w, a, DR = driver()
	for _, pair in ipairs({ { "wts tp uc", "wts summon uc" }, { "wts tp to uc", "wts summon to uc" } }) do
		local place, price = DR.SellerLine(pair[1])
		eq(place, "Undercity", "seller place: " .. pair[1])
		eq(price, nil, "no price: " .. pair[1])
		eq(place, (DR.SellerLine(pair[2])), "same as summon: " .. pair[1])
		local r = read(DR, pair[1])
		eq(r.verdict, "ignore", "a seller is never a rider: " .. pair[1])
		eq(r.why, "seller word: wts", "seller reason: " .. pair[1])
		eq(r.counted, 0, "a seller is not demand: " .. pair[1])
	end
	-- "selling" reads the same with tp as with summon, whatever the seller reader makes of it
	eq(DR.SellerLine("selling tp to org"), DR.SellerLine("selling summon to org"), "selling tp to org")
	eq(DR.SellerLine("selling tp to org 2g"), DR.SellerLine("selling summon to org 2g"), "selling tp to org 2g")
	local r = read(DR, "selling tp to org")
	eq(r.verdict, "ignore", "selling tp to org is not a rider")
	eq(r.counted, 0, "selling tp to org is not demand")
	T.clean(w)
end)

test("fix337 a tp seller in trade chat is listed in Heard in chat", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local rr = T.rider(w, T.TESTCHAR)
	T.settle(w)
	rr.W.db.heardSellers = true
	w:chatFrom("Dan Seller", "WTS tp to Undercity 2g", "CHANNEL", "Trade")
	w:advance(1.2)
	local found
	for _, row in ipairs(rr.W.Heard.List()) do
		if row.name and row.name:find("^Dan") then found = row end
	end
	ok(found ~= nil, "the tp seller is heard")
	eq(found and found.place, "Undercity", "its place")
	eq(found and found.price, 20000, "its price")
	T.clean(w)
end)

-- guard: tp inside another word or with no buy word must stay ignored; this passes before and after the fix
test("fix337 tp inside another word or alone is never a buyer or a seller", function()
	local w, a, DR = driver()
	for _, line in ipairs({ "http://x", "setup", "tp", "wtb tptank", "wtb http to uc", "lf setup uc",
		"wts http uc", "wts setup uc", "wtb tpd to uc" }) do
		local r = read(DR, line)
		eq(r.want, nil, "PublicWant nil: " .. line)
		eq(r.verdict, "ignore", "ignored: " .. line)
		eq(r.rider, false, "no rider: " .. line)
		eq(r.counted, 0, "not counted: " .. line)
		eq(DR.SellerLine(line), nil, "not a seller: " .. line)
	end
	T.clean(w)
end)
