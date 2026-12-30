-- Two riders with nearly one name; the next summon before the trade with the one who landed; gold in parts.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local P, R = X.P, X.R
local function title(s) return P.plain(s.env.WuberDriveButton.title:GetText() or "") .. " / " .. P.plain(s.env.WuberDriveButton.sub:GetText() or "") end
local function ritual(s) local r = s.w.rituals and s.w.rituals[s.d.player.name] return r and r.target.name end

test("v3 console two riders: Dan Hill and Dan Hillock: Kick & Block takes the one who cast", function() for _, who in ipairs({ { "Dan Hill", "Dan Hillock" }, { "Dan Hillock", "Dan Hill" } }) do
	local s = X.console({ open = true })
	s:guests("Dan Hill", "Dan Hillock")
	s:warn("casting", who[1])
	s:redraw(1.2)
	s.d:clickOn(s:need(s:kick(), "Kick"))
	s.w:advance(1)
	eq(s:inGroup(who[2]), true, who[2] .. " stays")
	eq(s:inGroup(who[1]), false, who[1] .. " is out")
	eq(s:blockedName(who[2]), false) eq(s:blockedName(who[1]), true)
	T.clean(s.w)
end end)

test("v3 console two riders: the next rider is summoned before the one who landed has paid; then the first one pays in two parts", function()
	local s = X.console({ open = true })
	s:riders("Dan Hill", "Dan Hale")
	T.openDrive(s.d)
	s.UI.ShowDrive("console")
	s.w:advance(1)
	local got = {}
	for i = 1, 2 do
		R.wait(s.w, 40, "a summon is due", function() return title(s):find("^Summon ") and not title(s):find("sent") end)
		s.d:clickOn(s:slot())
		s.w:advance(0.2)
		got[i] = ritual(s)
		s.w:advance(1.5)
		R.portal(s.w, s.d.clickers[1], s.d.clickers[2])
		R.takeSummon(s.w, s.w:clientOf(got[i]))
		s.w:advance(1)
	end
	ok(got[1] ~= got[2] and got[2], "both were summoned")
	local first, second = s.w:clientOf(got[1]), s.w:clientOf(got[2])
	local function money() return s.d.player.money end
	local price = R.row(s.d, got[1]).price
	local m0 = money()
	R.pay(s.w, s.d, first, math.floor(price / 2))
	R.pay(s.w, s.d, second, price)
	R.pay(s.w, s.d, first, price - math.floor(price / 2))
	eq(money() - m0, 2 * price, "the gold")
	eq(R.row(s.d, got[1]).paid, price, "the first rider's fare, in two parts")
	eq(R.row(s.d, got[2]).paid, price, "the second rider's fare")
	ok(P.sees(s.d, "Tonight: " .. s.W.Money(2 * price)) or T.list(s.d:visibleTexts()):find("Tonight: 2g", 1, true), "tonight's sum counts each once")
	T.clean(s.w)
end)
