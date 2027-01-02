-- 3.0.4: the place is the clearest thing at the button that asks for a summon, and it is the place that is asked for.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C = X.C

local function page(id)
	for _, p in ipairs(X.PAGES) do if p.id == id then return p end end
end
local function open(id, opts)
	local S = X.scene(opts)
	page(id).open(S)
	return S
end
-- the drawn words that name the place next to the button: the button's own second line, or the line over it
local function near(S, b)
	local top, best = H.rect(b), nil
	for _, f in ipairs(S.r.widgets) do
		local st = H.state[f]
		if st.otype == "FontString" and H.visible(f) and (f:GetText() or "") ~= "" then
			local r = H.rect(f)
			local gap = r.b - (top.b + top.h)
			if (X.inside(f, b) or (gap >= -1 and gap < 12)) and f:GetText():find(S.W.PlaceLabel(C.PLACE), 1, true) then
				if not best or f.wuberPx > best.wuberPx then best = f end
			end
		end
	end
	return best
end
local function biggest(S, b)
	local px = 0
	for _, f in ipairs(S.r.widgets) do
		if H.state[f].otype == "FontString" and H.visible(f) and X.inside(f, b) and f.wuberPx then px = math.max(px, f.wuberPx) end
	end
	return px
end

for _, p in ipairs(X.PAGES) do
	test("v304 where: the place is the largest, bold line at the button (" .. p.id .. "), and one click asks for exactly that place", function()
		local S = open(p.id)
		local b = X.button(S)
		local words = near(S, b)
		ok(words, "the place is named at the button")
		eq(words.wuberWeight, "bold", "bold")
		ok(words.wuberPx >= S.W.Theme.SIZE.heading, "large: " .. words.wuberPx)
		ok(words.wuberPx >= biggest(S, b), "nothing at the button is larger")
		X.one(S, (X.click(S, b)), { place = C.PLACE }, p.id)
		T.clean(S.w)
	end)
end

test("v304 where: a page whose button can't ask names no place at it", function()
	local S = open("driver")
	ok(near(S, X.button(S)), "control: it does while the button asks")
	S.a.offer.state = "paused"
	S.w:advance(0.5)
	S.W.drivers[S.akey].state = "paused"
	S.W.Fire("DRIVERS") S.UI.RefreshNow() S.w:advance(1)
	eq(S.UI.SlotButtons().request, nil, "control: the button asks nobody now")
	eq(S.UI.state.screens.confirm.goes:IsShown(), false, "no place over it")
	eq(S.UI.state.screens.confirm.request.place:IsShown(), false, "nor on it")
end)

-- every place there is, in every language, as wide as in the game: one line on the button, or two at most over it; on "Where to?" (the
-- same letters) two at most with a fare to the copper
local METRICS = dofile("tools/preview/textlayout.lua")
for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("v304 where: every place name has room at the button: " .. loc, function()
		H.textMetrics = METRICS
		local S = open("driver", { rider = { locale = loc, languageOn = true } })
		local W, Theme = S.W, S.W.Theme
		local s, wide, over = S.UI.state.screens.confirm, 0, {}
		eq(s.request.place:GetText(), W.Lf("To %s", W.PlaceLabel(C.PLACE)), "control: the button's line")
		if loc ~= "enUS" then ok(W.Lf("To %s", "X") ~= "To X", "control: the words are in " .. loc) end
		local width = H.rect(s.request).w - 24
		for _, p in ipairs(W.PLACES) do
			local label = W.PlaceLabel(p.name)
			local w = Theme.FitWidth(s.request.place, W.Lf("To %s", label))
			wide = math.max(wide, w)
			if w > width then over[#over + 1] = label end
			-- (a line breaks at a word: a tenth of the two may stay empty)
			ok(w <= width * 1.8, "over the button: " .. label .. " " .. w)
			local home = Theme.FitWidth(s.request.place, W.Lf("to %s \194\183 %s", label, W.Money(123456)))
			ok(home <= width * 1.8, "on Where to?: " .. label .. " " .. home)
		end
		H.textMetrics = nil
		ok(wide > width / 3, "control: measured")
		ok(#over <= 3, "nearly all of them on the button itself; over it: " .. table.concat(over, ", "))
	end)
end

-- the air between the button's two lines (the letters' own boxes), and what is left over and under them
local function air(upper, lower, b)
	local u, l, r = H.rect(upper), H.rect(lower), H.rect(b)
	local uh, lh = upper:GetStringHeight(), lower:GetStringHeight()
	local um, lm = u.b + u.h / 2, l.b + l.h / 2
	return (um - uh / 2) - (lm + lh / 2), (r.b + r.h) - (um + uh / 2), (lm - lh / 2) - r.b
end
for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("v304 where: the two lines on the button have the air they have on Where to?: " .. loc, function()
		H.textMetrics = METRICS
		local o = { rider = { locale = loc, languageOn = true } }
		local S = open("where", o)
		local go = S.UI.state.screens.home.where.go
		local want = air(go.title, go.sub, go)
		for _, id in ipairs({ "driver", "place" }) do
			S = open(id, o)
			local b = S.UI.state.screens.confirm.request
			ok(b.place:IsShown(), "control: both lines are on the button")
			local got, over, under = air(b.label, b.place, b)
			ok(got >= want - 0.6 and got <= want + 1.1, id .. ": " .. got .. " between them, on Where to? " .. want)
			ok(over >= 2.5 and under >= 2.5 and math.abs(over - under) <= 2, id .. ": in the middle: " .. over .. " over, " .. under .. " under")
		end
		H.textMetrics = nil
	end)
end
