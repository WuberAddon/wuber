local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function autos(w, name)
	local out = {}
	for _, x in ipairs(w.whispers) do
		if x.how == "auto" and H.key(x.to) == H.key(name) then out[#out + 1] = x end
	end
	return out
end

test("pi282 pay reminder blocked by 20s per-person limit is not retried when another line just went", function()
	local w = T.newWorld()
	local a = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", shards = 10 })
	w:addBot("Bob Helper", { spot = "Undercity" })
	w:addBot("Bo Second", { spot = "Undercity" })
	w:group({ "Anita Lift", "Bob Helper", "Bo Second" })
	w:advance(1)
	ok(a.W.Drive.SetOpen(true), "the driver opens")
	w:advance(2)
	a.W.Drive.SetLineOn("greet", true)
	a.W.Drive.SetLineOn("pay", true)

	w:addBot("Dan Moss", { spot = "Orgrimmar" })
	w:botWhisper("Dan Moss", a, "summon pls")
	w:advance(3)
	local dan = a.W.Drive.Find("Dan Moss")
	ok(dan and dan.state == "joined", "setup: Dan is in the group")

	a.W.Fire("DRIVE_RITUAL", dan.name, "c", { key = dan.key, mine = true })
	eq(#autos(w, "Dan Moss"), 1, "setup: Dan was greeted once")

	w:advance(15)
	w:addBot("Eve Stone", { spot = "Orgrimmar" })
	w:botWhisper("Eve Stone", a, "summon pls")
	w:advance(3.5)
	local eve = a.W.Drive.Find("Eve Stone")
	ok(eve and eve.state == "joined", "setup: Eve is in the group")

	a.W.Fire("DRIVE_RITUAL", eve.name, "c", { key = eve.key, mine = true })
	eq(#autos(w, "Eve Stone"), 1, "setup: Eve was greeted once")

	w:advance(0.5)
	dan.state = "arrived"
	local realPlan = a.W.Drive.Plan
	a.W.Drive.Plan = function()
		return { marks = { { kind = "pay", c = dan } } }
	end
	a.W.Drive.PumpLines()
	eq(#autos(w, "Dan Moss"), 1, "blocked at its moment (19s since Dan's greet)")

	w:advance(3)
	a.W.Drive.Plan = realPlan
	eq(#autos(w, "Dan Moss"), 1, "not retried after the 2s gap")
	T.clean(w)
end)
