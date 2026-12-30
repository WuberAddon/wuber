-- A tooltip in Chinese: a sentence without spaces wraps inside the tooltip like any other, a long word of a language with spaces stays whole.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ZI = "\230\138\128" -- one Chinese character

local function shown(c, w, words)
	local Th = c.W.Theme
	local host = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	host:SetSize(40, 20)
	host:SetPoint("CENTER")
	Th.TipShow(host, "Wuber", words)
	w:advance(2)
	local card = c.env.WuberTip
	ok(card and card:IsShown(), "control: the tooltip shows")
	return card, card.shown[2]
end

test("v300 tip without spaces: a Chinese sentence wraps, every character is drawn, and the words say so to the game", function()
	local w = T.newWorld()
	w:setLocale("zhCN")
	local c = T.rider(w)
	T.settle(w)
	local card, words = shown(c, w, ZI:rep(60))
	ok(card:GetWidth() <= 270, "as wide as other tooltips: " .. card:GetWidth())
	ok((T.H.textLines(words) or 0) >= 3, "on several lines: " .. tostring(T.H.textLines(words)))
	eq(words:IsTruncated() and true or false, false, "nothing is cut")
	-- a sentence with one long unbroken part between short ones
	card = shown(c, w, "Wuber " .. ZI:rep(40) .. " 5g")
	ok(card:GetWidth() <= 270, "mixed: " .. card:GetWidth())
	T.clean(w)
end)

test("v300 tip without spaces: a short Chinese tooltip stays small, a long English word stays whole", function()
	local w = T.newWorld()
	local c = T.rider(w)
	T.settle(w)
	local card = shown(c, w, ZI:rep(4))
	ok(card:GetWidth() < 120, "four characters: " .. card:GetWidth())
	local long = ("Wonderfullylongname"):rep(3)
	card = shown(c, w, long)
	ok(card:GetWidth() > 300, "one long word: as wide as the word (" .. card:GetWidth() .. ")")
	T.clean(w)
end)
