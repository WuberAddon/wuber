local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function autos(w, name)
	local out = {}
	for _, x in ipairs(w.whispers) do
		if x.how == "auto" and H.key(x.to) == H.key(name) then out[#out + 1] = x end
	end
	return out
end

test("pi292 Drive.AutoLines: You're next is not sent twice on the same ride after a reload", function()
	local w = T.newWorld()
	local a = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", shards = 10 })
	w:addBot("Bob Helper", { spot = "Undercity" })
	w:addBot("Bo Second", { spot = "Undercity" })
	w:addBot("Cam Third", { spot = "Undercity" })
	w:addBot("Di Fourth", { spot = "Undercity" })
	w:group({ "Anita Lift", "Bob Helper", "Bo Second", "Cam Third", "Di Fourth" })
	w:advance(1)
	ok(a.W.Drive.SetOpen(true), "the driver opens")
	a.W.Drive.opts().autoInvite = true
	a.W.Drive.SetLineOn("next", true)
	w:addBot("Dan Moss", { spot = "Orgrimmar" })
	w:botWhisper("Dan Moss", a, "summon pls")
	w:advance(12)
	local c = a.W.Drive.Find("Dan Moss")
	ok(c and c.state == "queued", "setup: Dan is still queued while the party is full")
	eq(#autos(w, "Dan Moss"), 1, "setup: You're next went once")
	w:reload(a)
	w:advance(20)
	eq(#autos(w, "Dan Moss"), 1, "after the reload still one You're next to Dan on this ride")
	T.clean(w)
end)
