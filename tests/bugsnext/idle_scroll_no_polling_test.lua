-- #839: a player leaves a Wuber list open (the Driver console, Customers) and does nothing. The list must not ask
-- the game for its height on every frame, and a list squeezed to nothing must not refit itself every frame; it
-- still refits when its size changes, while shown or while hidden.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup()
	local W, w = T.contract("Theme.Forms", "tests/theme/forms_test.lua", { ["T.Scroll"] = "function" })
	local env = w.clients[1].env
	local s = W.Theme.Scroll(env.UIParent)
	s:SetSize(300, 200)
	s:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	s:SetContentHeight(600)
	w:advance(1)
	return W, w, s
end

local function counted(frame, method)
	local n, orig = { 0 }, frame[method]
	frame[method] = function(...) n[1] = n[1] + 1 return orig(...) end
	return n
end

test("scroll: a player's idle list asks for no height on any frame", function()
	local W, w, s = setup()
	local asked = counted(s, "GetHeight")
	local frame = s:GetScript("OnUpdate") -- the list's own work on each frame (its soft edges look 5 times a second)
	for _ = 1, 120 do frame(s, 1 / 60) end
	eq(asked[1], 0, "GetHeight calls in 120 idle frames")
	T.clean(w)
end)

test("scroll: a player's list squeezed to nothing does not refit every frame", function()
	local W, w, s = setup()
	s:SetHeight(1)
	local refits = counted(s, "Refit")
	w:advance(2)
	eq(refits[1], 0, "Refit calls while the size stands still")
	T.clean(w)
end)

test("scroll: a player's list refits when its size changes, shown or hidden", function()
	local W, w, s = setup()
	eq(s.max, 400, "control")
	s:SetHeight(300)
	eq(s.max, 300, "taller: less to scroll")
	s:ScrollTo(300, true)
	s:SetHeight(500)
	eq(s.max, 100, "taller again")
	eq(s.offset, 100, "the list is not left past its end")
	s:Hide()
	s:SetHeight(200)
	s:Show()
	w:advance(1)
	eq(s.max, 400, "resized while hidden")
	T.clean(w)
end)
