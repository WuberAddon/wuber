-- From the efficiency search (2.8.1): the console's Riders card and its dividers (Wuber/UI/Driver/Draw.lua, layCards) are
-- laid again only where something differs, and the list's view height is read once for all rows, not once per row.
-- What must not change: card and dividers land exactly where a card laid from nothing puts them, through several changes
-- of the list, at both window widths, with Daylight UI on. What must change: a refresh of an unchanged list of twenty
-- riders makes far fewer widget calls on the card, its dividers and the list's scroll frame.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")

local function rider(i, o)
	local c = { name = "Rider " .. i, key = "rider " .. i, state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

local function riders(n)
	local out = {}
	for i = 1, n do out[i] = rider(i, { state = i % 3 == 0 and "joined" or "lead" }) end
	return out
end

local function console(list, wide)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	Daylight.attach(H, w, a, { flightTimer = true, unitFrames = true })
	DR.Shards = function() return 12 end
	DR.Sorted = function() return list end
	DR.IsOpen = function() return true end
	DR.LeftEarlyList = function() return {} end
	local function sync()
		DR.customers = {}
		for _, c in ipairs(list) do DR.customers[c.key] = c end
	end
	sync()
	a.wide = wide
	W.db.coach = true
	W.UI.WindowWide(wide)
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.Driver.RefreshNow()
	w:advance(1)
	W.Driver.RefreshNow()
	return w, a, W, DR, sync
end

local function rect(x, ref)
	return ("%s %.2f %.2f %.2f %.2f"):format(tostring(x:IsShown()), (x:GetLeft() or 0) - (ref:GetLeft() or 0), (ref:GetTop() or 0) - (x:GetTop() or 0),
		x:GetWidth() or 0, x:GetHeight() or 0)
end

local function look(v)
	local c = v.scroll.content
	local out = {}
	for k, card in ipairs(v.qcards) do
		out[#out + 1] = ("card %d %s level %s"):format(k, rect(card, c), tostring(card:GetFrameLevel()))
		for j, ln in ipairs(card.lines) do out[#out + 1] = ("  line %d %s"):format(j, rect(ln, c)) end
	end
	return table.concat(out, "\n")
end

-- the twin: every card forgets what it was given, so the next refresh lays it all from nothing, as the code did before
local function forget(v)
	for _, card in ipairs(v.qcards) do card.laid = nil end
end

for _, wide in ipairs({ false, true }) do
	test("perf queue card: the card and dividers match a card laid from nothing through changes (" .. (wide and "wide" or "narrow") .. ")", function()
		local list = riders(20)
		local w, a, W, DR, sync = console(list, wide)
		local D = W.Driver
		local v = D.ui.console
		local steps = {
			function() end,
			function() table.remove(list, 7) sync() end,
			function() for i = 1, 12 do table.remove(list) end sync() end,
			function() for i = 1, 9 do list[#list + 1] = rider(100 + i) end sync() end,
			function() list[2].state = "arrived" sync() end,
			function() for i = #list, 2, -1 do list[i] = nil end sync() end,
			function() for i = 1, 20 do list[#list + 1] = rider(200 + i) end sync() end,
			function() list[1], list[2] = list[2], list[1] end,
		}
		for i, step in ipairs(steps) do
			step()
			D.RefreshNow()
			w:advance(0.3)
			D.RefreshNow()
			local used = look(v)
			forget(v)
			D.RefreshNow()
			eq(used, look(v), "step " .. i)
		end
		eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
		T.clean(w)
	end)
end

local CALLS = { "SetText", "SetPoint", "ClearAllPoints", "SetSize", "SetHeight", "SetWidth", "Show", "Hide", "SetFrameLevel", "GetFrameLevel", "IsShown", "GetHeight", "GetWidth" }

test("perf queue card: a refresh of twenty unchanged riders makes far fewer calls on the card, dividers and scroll", function()
	local list = riders(20)
	local w, a, W, DR = console(list, true)
	local D = W.Driver
	local v = D.ui.console
	D.RefreshNow() D.RefreshNow()
	local n = { all = 0 }
	local seen = {}
	local function wrap(x)
		if type(x) ~= "table" or seen[x] then return end
		seen[x] = true
		for _, m in ipairs(CALLS) do
			local f = x[m]
			if type(f) == "function" then x[m] = function(...) n[m] = (n[m] or 0) + 1 n.all = n.all + 1 return f(...) end end
		end
	end
	for _, card in ipairs(v.qcards) do
		wrap(card)
		for _, ln in ipairs(card.lines) do wrap(ln) end
	end
	local scrollHeight = 0
	local get = v.scroll.GetHeight
	v.scroll.GetHeight = function(...) scrollHeight = scrollHeight + 1 return get(...) end
	D.RefreshNow()
	v.scroll.GetHeight = get
	print(("perf queue card: unchanged refresh of 20 riders: card and dividers %d calls, scroll GetHeight %d"):format(n.all, scrollHeight))
	-- before this change: 102 calls on the card and its dividers, and 27 reads of the scroll's height
	-- after: 4 (a level read and an IsShown on the card, twice over: the list holds two cards) and 8
	ok(n.all <= 4, "calls on the card and dividers: " .. n.all)
	ok(scrollHeight <= 8, "reads of the scroll's height: " .. scrollHeight)
	T.clean(w)
end)
