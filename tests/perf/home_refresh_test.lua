-- Ride home (Wuber/UI/Rider/Home.lua with Cards.lua): a refresh of the list with twenty drivers (some paused), when nothing
-- changed and when only time has passed. What must not change: after drivers come and go, are paused and open again, and a
-- place is searched and cleared, every text on the page stands where a page opened once on the last list puts it (words,
-- places, sizes), and a paused row is faded. What must change: the game calls and the garbage of a steady refresh.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/lib/screenprof.lua")(H)
local Scenes = dofile(T.dir .. "/speed/scenes.lua")

local function snapshot(c)
	local out = {}
	for _, f in ipairs(c.widgets) do
		local s = H.state[f]
		local text = s and s.otype == "FontString" and f:GetText()
		if s and s.otype == "FontString" and H.visible(f) and not tostring(text):match("^%d%d?:%d%d$") then -- (not the clock)
			local r = H.rect(f)
			out[#out + 1] = tostring(f:GetText()) .. "@" .. (r and ("%.1f,%.1f,%.1f,%.1f"):format(r.l, r.b, r.w, r.h) or "?")
		end
	end
	table.sort(out)
	return out
end

local function alphas(c)
	local out = {}
	for key, card in pairs(c.W.UI.state.cards or {}) do
		if card.key and card:IsShown() then out[#out + 1] = key .. "=" .. ("%.2f %.2f %s"):format(card:GetAlpha(), (card.title:GetTextColor()), tostring(card.ride:IsShown())) end
	end
	table.sort(out)
	return table.concat(out, " ")
end

local function openHome(n, paused)
	local w, c = Scenes.world(H, { drivers = n })
	for i = 1, n do
		local d = c.W.drivers[Scenes.driverKey(i)]
		if d and paused[i] then d.state = "paused" end
	end
	c.W.UI.Toggle(true)
	w:advance(8)
	return w, c
end

local function same(a, b, what)
	local diff = {}
	for i = 1, math.max(#a, #b) do if a[i] ~= b[i] then diff[#diff + 1] = tostring(a[i]) .. " ~= " .. tostring(b[i]) if #diff >= 4 then break end end end
	eq(#diff, 0, what .. ": " .. table.concat(diff, " | "))
end

local PAUSED = { [3] = true, [8] = true, [9] = true, [14] = true, [20] = true }

test("perf home: drivers come and go, pause and open, a place is searched and cleared: the page is the one a fresh page makes", function()
	local w, c = openHome(20, PAUSED)
	local W = c.W
	local function set(i, state) local d = W.drivers[Scenes.driverKey(i)] if d then d.state = state end end
	local function refresh() W.UI.RefreshNow() w:advance(1) W.UI.RefreshNow() w:advance(0.6) end
	local saved = {}
	for i = 12, 20 do saved[i] = W.drivers[Scenes.driverKey(i)] W.drivers[Scenes.driverKey(i)] = nil end
	refresh()
	for i = 1, 11 do set(i, i % 2 == 0 and "paused" or "open") end
	refresh()
	W.UI.state.filter = { place = "Ratchet" }
	refresh()
	W.UI.state.filter = nil
	refresh()
	for i = 12, 20 do W.drivers[Scenes.driverKey(i)] = saved[i] end
	for i = 1, 20 do set(i, PAUSED[i] and "paused" or "open") end
	refresh()
	w:advance(1)
	local used, usedAlpha = snapshot(c), alphas(c)
	local w2, c2 = openHome(20, PAUSED)
	local twin, twinAlpha = snapshot(c2), alphas(c2)
	same(used, twin, "the same texts in the same places")
	eq(usedAlpha, twinAlpha, "paused rows quiet, the others not")
	-- (3.0.0: a paused row says its name in the quiet colour and has no Ride; it was the whole row at 0.55)
	local quiet = ("%.2f"):format((W.Theme.RGB("quiet")))
	ok(usedAlpha:find("=1.00 " .. quiet .. " false", 1, true) ~= nil, "a paused row is quiet: " .. usedAlpha:sub(1, 200))
	ok(usedAlpha:find(" true", 1, true) ~= nil, "an open row has Ride")
	eq(#w.errors, 0, "no Lua error")
end)

test("perf home: a steady refresh of 20 drivers, and one where only time has passed, make fewer game calls and less garbage", function()
	local w, c = openHome(20, PAUSED)
	c.W.UI.RefreshNow() w:advance(1)
	c.W.UI.RefreshNow() w:advance(1)
	local sess = P.session(c)
	local function total(m) local t = 0 for _, k in ipairs(P.KEYS) do t = t + (m.calls[k] or 0) end return t end
	local steady = sess:measure(function() c.W.UI.RefreshNow() end, { settle = 0 })
	local steady2 = sess:measure(function() c.W.UI.RefreshNow() end, { settle = 0 })
	-- What a refresh leaves behind is the middle one of nine in a row. A table that outgrows its room in one or two of them is no garbage
	-- of the page (in a hosted part, after other test files, the first two of these read 193.4 KB and the next seven 187.8 each)
	local kbs = { steady2.kb }
	for i = 2, 9 do kbs[i] = sess:measure(function() c.W.UI.RefreshNow() end, { settle = 0 }).kb end
	local row = {}
	for i, v in ipairs(kbs) do row[i] = ("%.1f"):format(v) end
	table.sort(kbs)
	local kb = kbs[5]
	w:advance(61)
	local aged = sess:measure(function() c.W.UI.RefreshNow() end, { settle = 0 })
	sess:close()
	print(("perf home: 20 drivers (5 paused), steady refresh: %d calls, %.1f KB; after 61 s only: %d calls, %.1f KB"):format(total(steady2), kb, total(aged), aged.kb))
	-- 2.8.1: 238 calls, 190 KB (20 open drivers; a paused row also set a timer and an alpha every refresh)
	ok(total(steady2) <= 140, "steady calls: " .. total(steady2))
	ok(total(aged) <= 140, "aged calls: " .. total(aged))
	-- (under WUBER_SURFACE=1 tests/surface-guard.lua wraps every API call and makes garbage of its own, 15 KB here: the plain run judges this)
	if os.getenv("WUBER_SURFACE") ~= "1" then ok(kb < 192, ("steady garbage: %.1f KB (nine refreshes: %s)"):format(kb, table.concat(row, " "))) end
	eq(steady2.calls.alpha or 0, 0, "no alpha is written again")
	eq(#w.errors, 0, "no Lua error")
end)
