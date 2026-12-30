-- 3.0.0: Fair split after the shift is closed: the shares stand there until the clickers are paid, also after a /reload, and what the last
-- riders pay after closing is in them. The shift is written down once.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANA, BEA = "Ana Smith", "Bea Jones"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

local function crew()
	local w = H.NewWorld({})
	local function saved(me, other)
		return { Wuber = { chars = { [key(me)] = { crew = { { name = other, role = "lock", app = true } }, captain = me == ANA and "" or ANA, wizard = true } } } }
	end
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 20, saved = saved(ANA, BEA) })
	local b = w:addClient(BEA, { spot = "Undercity", class = "WARLOCK", shards = 20, saved = saved(BEA, ANA) })
	w:addBot("Dan Miller", { spot = "Orgrimmar" })
	w:addBot("Eve Moss", { spot = "Orgrimmar" })
	w:group({ ANA, BEA, "Dan Miller", "Eve Moss" })
	w:advance(1)
	a.W.Drive.SetOpen(true)
	w:advance(3)
	for _, n in ipairs({ "Dan Miller", "Eve Moss" }) do
		a.W.Drive.Do("ADD", n) w:advance(1)
		a.W.Drive.Do("CAST", n) w:advance(1)
		b.W.Drive.Do("HELP", n) w:advance(1)
		a.W.Drive.Do("END", n, 1) w:advance(1)
	end
	a.W.Drive.Do("PAID", "Dan Miller", 30000)
	w:advance(2)
	return w, a, b
end
local function close(w, a)
	a.W.Drive.SetOpen(false)
	w:advance(3)
	eq(a.W.Drive.Selling(), false, "control: closed")
end
local function share(c, name)
	for _, r in ipairs((c.W.Drive.Cut())) do if r.name == name then return r.share end end
end

test("v300 fair split: closed, then a /reload: the shares are still there and the shift is written down once", function()
	local w, a = crew()
	close(w, a)
	local before = share(a, BEA)
	ok((before or 0) > 0, "control: Bea has a share: " .. tostring(before))
	eq(#a.W.Drive.CutLog(), 1, "control: written down")
	a = w:reload(a) or w:player(ANA).client
	w:advance(5)
	eq(share(a, BEA), before, "Bea's share after the /reload")
	eq(select(3, a.W.Drive.Cut()).gold, 30000, "the takings")
	eq(#a.W.Drive.CutLog(), 1, "still once")
	a.W.Drive.SetOpen(true)
	w:advance(5)
	eq(select(3, a.W.Drive.Cut()).gold, 0, "a new shift begins with nothing")
	eq(#a.W.Drive.CutLog(), 1, "and writes the old one down no second time")
	T.clean(w)
end)

for _, reload in ipairs({ false, true }) do
	test("v300 fair split: a rider pays after closing" .. (reload and " and a /reload" or "") .. ": that gold is shared too", function()
		local w, a = crew()
		close(w, a)
		if reload then
			a = w:reload(a) or w:player(ANA).client
			w:advance(5)
		end
		a.W.Drive.Do("PAID", "Eve Moss", 20000)
		w:advance(2)
		eq(select(3, a.W.Drive.Cut()).gold, 50000, "the takings")
		eq(a.W.Drive.CutLog()[1].gold, 50000, "and what is written down")
		eq(#a.W.Drive.CutLog(), 1, "once")
		eq(a.W.db.drive.log.shift.cut.gold, 50000, "kept for the next /reload")
		T.clean(w)
	end)
end

test("v300 fair split: gold long after closing is none of that shift's", function()
	local w, a = crew()
	close(w, a)
	local step = w.frameStep
	w.frameStep = 1
	w:advance(1000)
	w.frameStep = step
	a.W.Drive.Do("PAID", "Eve Moss", 20000)
	w:advance(2)
	eq(select(3, a.W.Drive.Cut()).gold, 30000)
	T.clean(w)
end)
