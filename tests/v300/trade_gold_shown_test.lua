-- 3.0.0: "Accept 1g from Dan" accepts the gold the card says. When the gold in the trade goes down at the very moment of the click, that
-- click does nothing, and the next one takes what the card says then. More gold than the card says is always welcome.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local function plain(fs) return fs.wuberText or fs:GetText() end

-- a rider has landed and 1g lies in the open trade; a smaller payment counts as paid
local function landed()
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.noEats(d, r)
	P.open(w, d, true)
	d.W.Drive.SetOpt("acceptUnder", true)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.finish(w, d, r)
	P.window(w, d)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(2)
	if not r.player.trade then ok(w:openTrade(r, d), "control: the trade window opens") end
	w:advance(1)
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.5)
	ok(plain(d.env.WuberDriveButton.title):find("^Accept 1g from "), "control: the card: " .. tostring(plain(d.env.WuberDriveButton.title)))
	return w, d, r, d.env.WuberDriveButton
end

for _, late in ipairs({ 0, 0.1, 0.3 }) do
	test(("v300 gold in the trade goes down %s s before the click: that click does nothing, the next accepts"):format(late), function()
		local w, d, r, b = landed()
		w:typeTradeMoney(r.player, 0, 40, 0)
		w:advance(late)
		d:clickOn(b)
		eq(d.player.trade and d.player.trade.accepted[d.player.name] or 0, 0, "not accepted")
		w:advance(0.6)
		ok(plain(b.title):find("^Accept 40s from "), "the card: " .. tostring(plain(b.title)))
		d:clickOn(b)
		eq(d.player.trade.accepted[d.player.name], 1, "accepted as the card says")
		T.clean(w)
	end)
end

test("v300 gold in the trade goes up just before the click: it is accepted", function()
	local w, d, r, b = landed()
	w:typeTradeMoney(r.player, 2, 0, 0)
	d:clickOn(b)
	eq(d.player.trade.accepted[d.player.name], 1, "accepted")
	T.clean(w)
end)
