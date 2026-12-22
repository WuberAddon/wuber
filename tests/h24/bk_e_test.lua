local T = ...
local test, eq, ok = T.test, T.eq, T.ok
-- guard: break-it, Wuber/UI/Rider/Home.lua:1315-1327 (the gone-loop: ui.cards[key] = nil dropped, so a gone driver keeps its card
-- and the same card is handed to a new driver as well)
-- guard: break-it (the break this test catches is named in the guard comment above)
test("h24 e bk: Home keeps one live card per driver, never lost or doubled, whatever lists were shown before", function()
	local w = T.newWorld()
	local r = T.rider(w, "Wuber Rocks")
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(1)
	local UI = r.W.UI
	local home = UI.state.screens.home
	local function drv(name, dest, team)
		return { name = name, key = string.lower(name), dest = dest, price = 5000, state = "open", team = team }
	end
	local all = { drv("Anita Lift", "Undercity", 3), drv("Mia Runner", "Undercity", 3), drv("Bob Stone", "Ratchet", 1), drv("Ivy Moss", "Booty Bay", 2) }
	local function show(idx)
		local ds = {}
		for _, i in ipairs(idx) do ds[#ds + 1] = all[i] end
		r.W.drivers = {}
		for _, d in ipairs(ds) do r.W.drivers[d.key] = d end
		local list = UI.Drivers()
		UI.LayoutCards(home, list)
		local seen, n = {}, 0
		for key, c in pairs(UI.state.cards) do
			ok(not seen[c], "a card is held by two drivers: " .. key)
			seen[c] = key
			eq(c.key or key, key, "the card knows its driver")
			n = n + 1
		end
		eq(n, #list, "one card per driver in the list")
		for _, c in ipairs(UI.state.cardPool) do ok(not seen[c], "a pooled card is also in use") end
		for _, d in ipairs(list) do ok(UI.state.cards[d.key] and not UI.state.cards[d.key].off, "the card of " .. d.key .. " is live") end
	end
	show({ 1, 2, 3, 4 })
	show({ 2 })
	show({ 3, 4, 1 })
	show({})
	show({ 4, 2, 1, 3 })
	show({ 1 })
	T.clean(w)
end)
