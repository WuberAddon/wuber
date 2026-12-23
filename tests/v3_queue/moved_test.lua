-- Version 3, the queue's rows: a rider leaves and the next one stands in their row under the mouse. A click that nobody can have meant
-- for that one does nothing: no invite, no whisper, nobody dropped or blocked. On the Drive page and on the small console.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function world(shut)
	local w = T.newWorld()
	local d = w:addClient("Ana Smith", { spot = "Undercity", class = "WARLOCK", shards = 10 })
	w:advance(10)
	local W, DR = d.W, d.W.Drive
	W.db.coach, W.db.sizeAsked, W.db.dragTipSeen = true, true, true
	W.SetAdvanced(true)
	DR.SetOpen(true) w:advance(3)
	DR.opts().autoInvite = false
	for _, name in ipairs({ "Dan Miller", "Eve Long", "Fay Moss" }) do
		w:addBot(name, { spot = "Ratchet", class = "MAGE" })
		w:botWhisper(name, d, "how much is a summon?")
		w:advance(1)
	end
	if not shut then T.openDrive(d) W.UI.ShowDrive("console") end
	w:advance(4)
	return w, d, W, DR
end
-- the top row that shows a rider: the row and the middle of its left half
local function top(d)
	local best
	for _, f in ipairs(d.widgets) do
		if f.wuberShown and f.wuberShown.does and H.visible(f) and type(f.Fit) == "function" and f.more then
			if not best or H.rect(f).b > H.rect(best).b then best = f end
		end
	end
	local r = H.rect(best)
	return best, r.l + 60, r.b + r.h / 2
end
local function states(DR)
	local t = {}
	for _, c in pairs(DR.customers) do t[#t + 1] = c.name .. " " .. c.state end
	table.sort(t)
	return table.concat(t, ", ")
end

for _, shut in ipairs({ false, true }) do
	local where = shut and "the small console" or "the Drive page"
	test("v3 queue rows: the first rider leaves just before the click, " .. where .. ": the next one is not invited", function()
		local w, d, _, DR = world(shut)
		local row, x, y = top(d)
		eq(row.wuberShown.name, "Dan Miller", "control: Dan is first")
		d:moveMouse(x, y)
		DR.Do("DROP", "Dan Miller") w:advance(0.15)
		eq(row.wuberShown.name, "Eve Long", "control: Eve stands there now")
		d:clickAt(x, y) w:advance(0.1)
		eq(states(DR), "Eve Long lead, Fay Moss lead", "nobody was invited")
		w:advance(0.5)
		d:clickAt(x, y) w:advance(1)
		ok(states(DR):find("Eve Long lead", 1, true) == nil, "a click that was meant for her counts: " .. states(DR))
		T.clean(w)
	end)
	test("v3 queue rows: two quick right clicks, " .. where .. ", drop one rider", function()
		for _, gap in ipairs({ 0.1, 0.2, 0.35 }) do
			local w, d, _, DR = world(shut)
			local _, x, y = top(d)
			d:moveMouse(x, y)
			d:clickAt(x, y, "RightButton") w:advance(gap)
			d:clickAt(x, y, "RightButton") w:advance(0.5)
			eq(states(DR), "Eve Long lead, Fay Moss lead", "only Dan is gone, " .. gap)
			T.clean(w)
		end
	end)
end
