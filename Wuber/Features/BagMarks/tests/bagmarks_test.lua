-- 2.9.5, its own folder since 3.0.0 (Features.BagMarks): Wuber's mark on conjured food, conjured water and Soul Shards in Baganator's bags, through its public
-- Baganator.API.RegisterCornerWidget(label, id, onUpdate, onInit, defaultPosition, isFast). Without Baganator: nothing.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR

-- Baganator's own checks on a widget: all four given, an id used once
local function bags(got)
	return { API = { RegisterCornerWidget = function(label, id, onUpdate, onInit, pos, fast)
		assert(id and label and onUpdate and onInit and not got[id])
		got[id] = { label = label, onUpdate = onUpdate, onInit = onInit, pos = pos, fast = fast }
		got.n = (got.n or 0) + 1
	end } }
end

local function login(value)
	local w = T.newWorld()
	local c = T.rider(w, TESTCHAR, { prepare = function(env) env.Baganator = value end })
	T.settle(w)
	return w, c
end

test("bag marks: contract, and nothing without Baganator or when its API changed", function()
	T.contract("Features.BagMarks.Marks", "Wuber/Features/BagMarks/tests/bagmarks_test.lua", {})
	for _, v in ipairs({ false, 5, {}, { API = {} }, { API = { RegisterCornerWidget = "x" } } }) do
		local w, c = login(v or nil)
		eq(c.W.Mod("Features.BagMarks.Marks").Start(), false, "nothing registered")
		eq(#w.errors, 0, "no errors")
		T.clean(w)
	end
end)

test("bag marks: conjured food, water and Soul Shards get it, other items never", function()
	local got = {}
	local w, c = login(bags(got))
	eq(got.n, 1, "one widget")
	local m = got.wuber_mark
	eq(m.label, "Wuber", "its name in Baganator's settings")
	eq(m.pos.corner, "top_right", "the free corner")
	eq(m.fast, true, "never put off")
	for _, kind in ipairs({ "water", "food" }) do
		for _, id in ipairs(c.W.Eats.ITEMS[kind]) do eq(m.onUpdate(nil, { itemID = id }), true, kind .. " " .. id) end
	end
	eq(m.onUpdate(nil, { itemID = 6265 }), true, "a Soul Shard")
	-- never nil: nil tells Baganator to ask again and again
	eq(m.onUpdate(nil, { itemID = 6948 }), false, "a Hearthstone")
	eq(m.onUpdate(nil, {}), false, "an empty slot")
	eq(m.onUpdate(nil, nil), false, "no details")
	c.W.Mod("Features.BagMarks.Marks").Start()
	eq(got.n, 1, "asked twice: registered once")
	local button = c.env.CreateFrame("Button", nil, c.env.UIParent)
	local t = m.onInit(button)
	eq(t:GetObjectType(), "Texture", "a small picture")
	eq(t:GetWidth(), 14, "small")
	T.clean(w)
end)

test("bag marks: a Baganator that refuses the widget is left alone", function()
	local w = login({ API = { RegisterCornerWidget = function() error("changed") end } })
	eq(#w.errors, 0, "no error reaches the player")
	T.clean(w)
end)
