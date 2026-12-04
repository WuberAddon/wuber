-- Layout fixes from the language rounds (deDE ruRU frFR ptBR esES esMX), group L: where a longer translation
-- wraps or grows, what sits under or beside it moves with it. Each test makes a client in another language (the real
-- pack, the saved test switch on) and checks the layout follows the text; an English client keeps its old numbers.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- a client whose game and Wuber are in the given language (nil: English)
local function client(w, name, class, loc, extra)
	local opts = { spot = "Orgrimmar", class = class, money = 100000, shards = 20, allowMissing = not T.HAVE_UI }
	for k, v in pairs(extra or {}) do opts[k] = v end
	if loc then
		w:setLocale(loc)
		opts.locale = loc
		opts.saved = { Wuber = { languageTest = true } }
		opts.prepare = function(env) env.GetLocale = function() return loc end end
	end
	local c = w:addClient(name, opts)
	T.settle(w)
	eq(c.W.Locale.Code(), loc or "enUS", "the language Wuber shows")
	return c
end

-- the vertical offset of a widget's first anchor
local function offsetY(f) return (select(5, f:GetPoint(1))) end

---------------------------------------------------------------------------
-- 1. Confirm: a headline wrapped to two lines pushes the sheet's blocks down by a whole line
---------------------------------------------------------------------------
local function confirmProbe(loc)
	local w = T.newWorld()
	local c = client(w, T.TESTCHAR, "MAGE", loc)
	local W = c.W
	local UI, K = W.UI, W.Mod("UI.Kit")
	UI.Toggle(true)
	w:advance(3)
	local key = "Mia Runner-Test"
	W.drivers = W.drivers or {}
	W.drivers[key] = { name = "Mia Runner", key = key, dest = "Undercity", price = 5000, state = "open", team = 3, service = "Mia's Rides", heard = c.env.GetTime() }
	UI.Show("confirm", key)
	w:advance(1)
	local s = K.ui.screens.confirm
	local hl = s.card.headline
	local top = -offsetY(s.card.row)
	for _, f in ipairs({ s.dial, s.dialSimple, s.saved }) do
		if f:IsShown() then top = math.min(top, -offsetY(f)) end
	end
	local px = hl.wuberPx or 22
	local out = { text = plain(hl:GetText()), wrapped = hl.wuberWrapped or false, px = px, blockTop = top,
		bottom = 28 + (hl.wuberWrapped and (2 * W.Theme.DrawnSize(px) + W.Theme.Spacing(px)) or W.Theme.DrawnSize(px)) }
	T.clean(w)
	return out
end

test("rounds l 1: the Confirm sheet's first block starts under a headline wrapped to two lines", function()
	local en = confirmProbe(nil)
	eq(en.text, "Summon to Undercity", "English: the headline")
	eq(en.wrapped, false, "English: one line")
	eq(en.blockTop, 54, "English: the first block (the dial) at 54, as before")
	for _, loc in ipairs({ "deDE", "frFR" }) do
		local p = confirmProbe(loc)
		eq(p.wrapped, true, loc .. ": the headline wraps (" .. p.text .. ")")
		ok(p.blockTop >= p.bottom, loc .. ": the first block (" .. p.blockTop .. ") starts under the headline's second line (" .. p.bottom .. ")")
	end
end)
