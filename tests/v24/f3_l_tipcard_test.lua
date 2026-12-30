-- Wuber 2.4 fix round 3, group L (stage B, surface 3): the tip card takes its height from its text.
-- (3.0.0: the card stands beside the phone, its first sentence large.)
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- about twice the longest real tip
local LONG = "Drivers can show a two-word passphrase, so you know you have got the right Warlock before you accept anything at all. "
	.. "Drivers can show a two-word passphrase, so you know you have got the right Warlock before you accept anything at all."
local REAL = "Click World to see every driver on the whole map, with flight routes and boats."

-- (3.0.0) the words on the card: the first sentence stands large, without its full stop, and the rest under it
local function said(card)
	local one, two = card.text:GetText() or "", card.line:GetText() or ""
	if two == "" then return one end
	return one .. (one:find("[%?!]$") and " " or ". ") .. two
end

local function rectOf(f) return { l = f:GetLeft(), r = f:GetRight(), t = f:GetTop(), b = f:GetBottom() } end

local function open(text)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	w:advance(2)
	local W = c.W
	W.Mod("UI.TipTexts").list = { { id = "long_one", text = text, driver = false, screen = "home" } }
	local Fold = W.UI and W.UI.Fold
	if Fold then Fold.Fits = function() return true end end
	W.UI.Toggle(true)
	w:advance(3)
	W.Mod("UI.Tips").ShowNow() -- (3.0.0: a tip comes only when it is asked for)
	w:advance(1)
	return w, c, W, W.Mod("UI.Tips")
end

local heightOfLong

test("v24 f3l: the tip card with twice the longest tip shows it whole, at full size, the card grown and beside the phone", function()
	local w, c, W, Mod = open(LONG)
	local host = Mod.Card()
	local card = host
	ok(H.visible(card), "the card shows")
	eq(said(card), LONG, "the text is whole")
	ok(H.truncation(card.text, true) == nil and H.truncation(card.line, true) == nil, "the game does not cut it")
	local _, size = card.line:GetFont()
	ok(size and size >= 12, "no shrunk font: " .. tostring(size))
	local t, show, cr = rectOf(card.line), rectOf(card.show), rectOf(host)
	ok(t.b >= show.t - 0.5, "the text stays above the buttons: text bottom " .. t.b .. ", buttons top " .. show.t)
	ok(show.b >= cr.b - 0.5 and cr.t >= t.t, "the buttons and text are inside the card")
	heightOfLong = host:GetHeight()
	ok(heightOfLong > 190, "the card grew: " .. heightOfLong)
	local win = rectOf(c.env.WuberFrame)
	ok(cr.l >= win.r - 0.5 or cr.r <= win.l + 0.5, "beside the phone")
	T.clean(w)
end)

test("v24 f3l: a real tip's sheet is shorter than the long one (its height follows its text)", function()
	local w, _, _, Mod = open(REAL)
	local card = Mod.Card()
	local h = card:GetHeight()
	ok(heightOfLong == nil or h < heightOfLong, "real " .. h .. " against long " .. tostring(heightOfLong))
	local low, card_ = rectOf(card.next), rectOf(card)
	ok(low.b >= card_.b - 0.5 and rectOf(card.step).t <= card_.t + 0.5, "it holds its words and its buttons: " .. h)
	T.clean(w)
end)
