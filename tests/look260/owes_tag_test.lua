-- On the console's Riders list "owes 50s" stands in gold at the end of the name's line, clear of the Options button; a rider who
-- paid shows what they paid instead.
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

test("look260.owes tag: a landed rider who has not paid shows in gold what they owe, clear of Options", function()
	local w, a, W = console({ rider("Eve Night", { state = "arrived" }), rider("Dan Rider", { state = "paid", paid = 5000 }) })
	local v = W.Driver.ui.console
	local r = rowOf(v, "Eve Night")
	ok(r, "Eve's row shows")
	eq(r and plain(r.right:GetText()), "owes 50s", "its words, at the end of the name's line")
	local cr, cg, cb = W.Theme.RGB("fare")
	local tr, tg, tb = r.right:GetTextColor()
	ok(math.abs(tr - cr) < 0.01 and math.abs(tg - cg) < 0.01 and math.abs(tb - cb) < 0.01, "in the colour of money")
	ok(not overlap(r.right, r.more) and not overlap(r.right, r.what) and not overlap(r.right, r.name), "clear of Options and the other words")
	ok(not r.right:IsTruncated(), "not cut")
	local d = rowOf(v, "Dan Rider")
	eq(d and plain(d.right:GetText()), "50s", "a paid rider owes nothing: what they paid")
	T.clean(w)
end)
