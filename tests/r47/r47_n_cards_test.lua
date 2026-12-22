local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Row = dofile(T.dir .. "/v3_drivers/row.lua")
local function mkcard(r, extra)
	local row, it, host = Row(r, extra)
	return row, it.view, host
end

test("r47 n: AUD-164 the card menu stays on screen after Wuber is closed with Escape", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:advance(15)
	r.W.UI.Toggle(true) w:advance(3)
	ok(H.visible(r.W.UI.win or r.env.WuberWindow or r.env.UIParent), "control: the phone is open")
	local c = mkcard(r)
	c:GetScript("OnClick")(c, "RightButton")
	w:advance(0.6)
	local fs = r:findText("Hide this driver")[1]
	ok(fs and H.visible(fs), "control: the card menu is open")
	r:pressEscape() w:advance(1)
	ok(not (r.W.UI.win and H.visible(r.W.UI.win)), "control: Escape closed Wuber")
	r:fire("PLAYER_STARTED_MOVING")
	ok(not H.visible(fs), "Wuber is closed but the Favourite / Hide this driver menu still floats on screen")
	T.clean(w)
end)

test("r47 n: AUD-168 a busy driver's state text is drawn over the end of a long subtitle", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:advance(15)
	local c, d, parent = mkcard(r, { state = "busy", queue = 3, dest = "Thunder Bluff", summoner = "Wuberwarlockxx" })
	parent:ClearAllPoints()
	parent:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	w:advance(0.5)
	-- (3.0.0) the place and the state first; what must be said and finds no room before the fare stands on the line below
	eq(c.subText, "Thunder Bluff · Busy · 3 waiting · Summoned by Wuberwarlockxx", "the state words follow the place, then the Warlock")
	ok(c.tip():find("Wuberwarlockxx (a Warlock) summons you", 1, true), "the Warlock is in the tooltip: " .. c.tip())
	ok(c.more and H.visible(c.more) and c.more:GetBottom() >= c:GetBottom() - 0.01, "the last line is inside the row")
	ok(c:GetHeight() >= 14 + 11 + 11, "the row is as tall as its words")
	-- the price and the heart stand on the name's line or beside the words: never on the words under the name
	local P = H.rect(c.price)
	for name, fs in pairs({ ["first line"] = c.sub, ["second line"] = c.more }) do
		local Sb = H.rect(fs)
		ok(P.b >= Sb.b + Sb.h - 0.01 or P.l >= Sb.l + Sb.w - 0.01, "the price is clear of the words' " .. name)
	end
	T.clean(w)
end)

test("r47 n: AUD-164 the card menu goes when Home hides and the window stays open", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:advance(15)
	r.W.UI.Toggle(true) w:advance(3)
	local c = mkcard(r)
	c:GetScript("OnClick")(c, "RightButton")
	w:advance(0.6)
	local fs = r:findText("Hide this driver")[1]
	ok(fs and H.visible(fs), "control: the card menu is open")
	local p = c:GetParent()
	p:Hide() -- the card's own screen goes; the window is not touched
	ok(not H.visible(fs), "Home is hidden but the Favourite / Hide this driver menu still floats on screen")
	T.clean(w)
end)
