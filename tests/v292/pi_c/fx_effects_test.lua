local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- 20261220-050323-H-Wuber-FX-Effects-lua.lua
test("v292 pi FX.Effects: SetBook resets done so a new non-looping book animates", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(5)
	local W = c.W
	local FX = W.FX
	local host = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	host:SetSize(200, 200)
	host:SetPoint("CENTER")
	host:Show()

	W.db.fx, W.db.reduceMotion = "full", false
	FX.Refresh()
	local book = FX.Flipbook(host, "dimensional_rift", 32)
	ok(book ~= nil, "dimensional_rift flipbook created")
	w:advance(2.5)
	eq(book.done, true, "first non-looping book finishes")

	ok(book:SetBook("summon_build"), "SetBook switches to summon_build")
	eq(book.pos, 0, "SetBook resets pos to 0")
	w:advance(0.4)
	ok(book.pos > 0, "summon_build animates after SetBook")

	T.clean(w)
end)

-- 20261219-014713-H-Wuber-FX-Effects-lua.lua
test("v292 pi FX.Effects: SetBook from hidden overlay book shows texture again", function()
	local w = T.newWorld()
	local r = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(5)
	local W = r.W
	local FX = W.FX
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetSize(200, 200)
	host:SetPoint("CENTER")
	host:Show()

	W.db.fx, W.db.reduceMotion = "light", false
	FX.Refresh()

	local book = FX.Flipbook(host, "wisp_swarm", 32)
	eq(book.tex:IsShown(), false, "overlay wisp_swarm hides tex in light mode")

	ok(book:SetBook("portal_loop"), "SetBook to portal_loop succeeds")
	eq(book.tex:IsShown(), true, "SetBook to non-overlay portal_loop shows tex again")
	T.clean(w)
end)
