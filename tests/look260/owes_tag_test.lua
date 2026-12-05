-- (2.6.0 look) On the console's Riders list, "owes 50s" is a small gold-tinted tag right after the rider's state words
-- (gold words, the state words' size), not the bold right-hand text: the row's right end stays for the Options button,
-- and the tag never lies over that button. A rider who paid has no tag.
-- Before this change: "owes 50s" was the row's right-hand text (r.right) and there was no tag.
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function rider(name, o)
	local c = { name = name, key = name:lower(), state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

-- a driver with the console up (folded); queue: the stubbed DR.Sorted; crew: stubbed DR.Crew after me
local function console(queue, crew)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	DR.Shards = function() return 12 end
	local cs = queue or {}
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	DR.IsOpen = function() return true end
	if crew then
		DR.Crew = function()
			local out = { { name = T.ANITA, key = W.myKey, role = "lock", app = true, here = true, shards = 12, me = true } }
			for _, m in ipairs(crew) do out[#out + 1] = m end
			return out
		end
	end
	if W.UI and W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.Driver.RefreshNow()
	w:advance(1)
	W.Driver.RefreshNow()
	return w, a, W, DR
end

local function rowOf(v, name)
	for _, r in ipairs(v.rows) do if r:IsShown() and r.c and r.c.name == name then return r end end
end

local function overlap(a, b)
	return a:GetLeft() < b:GetRight() and b:GetLeft() < a:GetRight() and a:GetBottom() < b:GetTop() and b:GetBottom() < a:GetTop()
end

test("look260.owes tag: a landed rider who has not paid shows a gold owes tag beside the state, clear of Options", function()
	local w, a, W = console({ rider("Eve Night", { state = "arrived" }), rider("Dan Rider", { state = "paid", paid = 5000 }) })
	local v = W.Driver.ui.console
	local r = rowOf(v, "Eve Night")
	ok(r, "Eve's row shows")
	local tag = r and r.owes
	ok(tag and tag:IsVisible(), "the tag shows")
	eq(tag and plain(tag.label:GetText()), "owes 50s", "its words")
	local cr, cg, cb = W.Theme.RGB("gold")
	local tr, tg, tb = tag.label:GetTextColor()
	ok(math.abs(tr - cr) < 0.01 and math.abs(tg - cg) < 0.01 and math.abs(tb - cb) < 0.01, "gold words")
	eq(W.Theme.SIZE.sub, tag.label.wuberPx or W.Theme.SIZE.sub, "the state words' size")
	ok(tag.fill.colour == "gold" and (tag.fill.alpha or 1) < 0.5, "a low-alpha gold fill")
	eq(plain(r.right:GetText() or ""), "", "no right-hand text")
	ok(not overlap(tag, r.more), "the tag does not lie over the Options button")
	ok(tag:GetLeft() >= r.what:GetLeft(), "after the state words")
	ok(not tostring(tag.label:GetText()):find("...", 1, true), "not cut")
	local tw = tag.label:GetStringWidth() or 0
	ok(tw <= tag:GetWidth(), "the words fit their pill")
	local d = rowOf(v, "Dan Rider")
	ok(d and not (d.owes and d.owes:IsVisible()), "a paid rider has no tag")
	T.clean(w)
end)
