-- Version 3, the small distances on cards and rows that were not those of the others: the early bird's room over what stands under its
-- words (4.2.1: the Helper address card, which had the same, is gone), the Stowaways row on Home, a fare over its signal bars.
-- Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function near(a, b, what) ok(math.abs(a - b) < 0.6, ("%s: %.1f and %.1f"):format(what, a, b)) end
local function top(r) return r.b + r.h end

test("v3 cards: the early bird's card keeps the usual room under its words, and there is no Helper's address card to keep one", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768, spot = "Orgrimmar" })
	w:advance(20)
	local W = c.W
	local want = W.Theme.Look("gap.big")
	eq(W.UI.ShowHelperCopy, nil, "nothing shows the address card") eq(c.env.WuberHelperCopyBox, nil, "and there is none")
	W.drivers["mia runner"] = { key = "mia runner", name = "Mia Runner", dest = "Crossroads", price = 15000, state = "open", team = 3, seats = 4, mapID = 1413, x = 0.5, y = 0.5, heard = c.env.GetTime() }
	w:openTaxiMap(c, { { name = "Orgrimmar, Durotar", type = "CURRENT", x = 0.63, y = 0.56 }, { name = "Crossroads, The Barrens", type = "REACHABLE", cost = 60, x = 0.55, y = 0.46 } })
	w:advance(3)
	local bird = c.env.WuberBirdCard
	ok(bird and H.visible(bird), "control: the early bird is up")
	near(H.rect(bird.head).b - top(H.rect(bird.book)), want, "the early bird")
	T.clean(w)
end)

test("v3 cards: the Stowaways row on Home has its picture and its words where the driver rows have theirs", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768, spot = "Orgrimmar" })
	w:advance(20)
	local row = c.W.Theme.ROW
	c.W.UI.Toggle(true)
	w:advance(4)
	local found
	for _, f in ipairs(c.widgets) do if type(f) == "table" and rawget(f, "chevron") and rawget(f, "pin") and rawget(f, "disc") and rawget(f, "tag") and H.visible(f) then found = f end end
	ok(found, "control: the row is on Home: " .. table.concat(c:visibleTexts(), " | "))
	local r, disc, line, s = H.rect(found), H.rect(found.disc), H.rect(found.line), found:GetEffectiveScale()
	near((disc.l + disc.w / 2 - r.l) / s, row.pad + row.disc / 2, "the middle of its picture")
	near((line.l - r.l) / s, row.pad + row.disc + row.gap, "its words")
	T.clean(w)
end)

test("v3 cards: a fare stands clear over its signal bars, in English and Chinese", function()
	local before = H.textMetrics
	H.textMetrics = dofile(T.dir .. "/../tools/preview/textlayout.lua") -- (letters as tall as in the game)
	local fine, why = pcall(function()
		local M = dofile(T.dir .. "/v3_explore/made_up.lua")
		for _, loc in ipairs({ "enUS", "zhCN" }) do
			local w = T.newWorld()
			local c = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768, spot = "Orgrimmar", locale = loc })
			w:advance(20)
			local W, n = c.W, 0
			M.spots(W, M.day()) M.album(W, M.albumCopy()) M.drivers(W, M.PRICES)
			W.Stow.OpenShelf()
			w:advance(2)
			for _, f in ipairs(c.widgets) do
				if f.signal and f.price and H.visible(f.signal) and H.visible(f.price) and (f.price:GetText() or "") ~= "" then
					n = n + 1
					near(H.rect(f.price).b - top(H.rect(f.signal)), 3, loc .. ": " .. f.price:GetText())
				end
			end
			ok(n >= 1, loc .. ": control: a fare over bars")
			H.release()
		end
	end)
	H.textMetrics = before
	if not fine then error(why, 0) end
end)
