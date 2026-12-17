-- Tests of FX.Nameplates: Hearthstone tooltip line (2.6.3 step 05b).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function addDriver(c, key, name, dest, price, state)
	c.W.drivers[key] = {
		key = key,
		name = name,
		addr = name,
		dest = dest,
		price = price,
		state = state or "open",
		heard = c.env.GetTime(),
	}
end

local function fireItemTooltip(r, itemId, useGetItem)
	local gt = r.env.GameTooltip
	gt:ClearLines()
	gt:AddLine("Hearthstone")
	if useGetItem then
		gt.GetItem = function()
			return "Hearthstone", "item:" .. tostring(itemId) .. ":0:0:0:0:0:0:0"
		end
	else
		gt.GetItem = nil
	end
	local fns = r.tipPostCalls[r.env.Enum.TooltipDataType.Item] or {}
	local data = useGetItem and {} or { type = r.env.Enum.TooltipDataType.Item, id = itemId }
	for _, fn in ipairs(fns) do
		fn(gt, data)
	end
	return gt
end

local function hasWuberLine(gt, expected)
	local lines = gt:GetLines()
	local hits = 0
	for _, line in ipairs(lines) do
		if line == expected then hits = hits + 1 end
	end
	return hits, lines
end

test("fx.hearthstone_tip: adds driver line on cooldown, once per build, skips non-hearth/ready/no-driver", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	r:setBindLocation("Orgrimmar")
	local t0 = r.env.GetTime()
	r:setItemCooldown(6948, t0, 1800, 1)
	addDriver(r, "mia", "Mia", "Orgrimmar", 8000, "open")

	local expected = "Wuber: Mia summons to Orgrimmar \194\183 80s"
	local gt = fireItemTooltip(r, 6948)
	local hits, lines = hasWuberLine(gt, expected)
	eq(hits, 1, "adds Hearthstone tooltip line: " .. tostring(lines[#lines]))

	-- Firing the post-call a second time on the same tooltip build adds nothing extra.
	for _, fn in ipairs(r.tipPostCalls[r.env.Enum.TooltipDataType.Item] or {}) do
		fn(gt, { type = r.env.Enum.TooltipDataType.Item, id = 6948 })
	end
	eq(select(1, hasWuberLine(gt, expected)), 1, "once per tooltip build")

	-- GetItem link fallback when data.id is absent.
	gt = fireItemTooltip(r, 6948, true)
	eq(select(1, hasWuberLine(gt, expected)), 1, "GetItem link fallback works")

	-- Non-Hearthstone item gets nothing.
	gt = fireItemTooltip(r, 117)
	eq(#gt:GetLines(), 1, "non-hearthstone item gets no line")

	-- Hearthstone off cooldown gets nothing.
	r:setItemCooldown(6948, 0, 0, 1)
	gt = fireItemTooltip(r, 6948)
	eq(#gt:GetLines(), 1, "ready hearthstone gets no line")

	-- Back on cooldown, but no open driver to bind city -> nothing.
	r:setItemCooldown(6948, t0, 1800, 1)
	r.W.drivers.mia.state = "busy"
	gt = fireItemTooltip(r, 6948)
	eq(#gt:GetLines(), 1, "busy driver gets no line")

	r.W.drivers.mia.state = "open"
	r.W.drivers.mia.dest = "Undercity"
	gt = fireItemTooltip(r, 6948)
	eq(#gt:GetLines(), 1, "driver to another city gets no line")

	T.clean(w)
end)

test("fx.hearthstone_tip: skips combat and secret values", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)

	r:setBindLocation("Orgrimmar")
	local t0 = r.env.GetTime()
	r:setItemCooldown(6948, t0, 1800, 1)
	addDriver(r, "mia", "Mia", "Orgrimmar", 8000, "open")

	-- In combat -> nothing.
	w:enterCombat(r)
	local gt = fireItemTooltip(r, 6948)
	eq(#gt:GetLines(), 1, "in combat gets no line")
	w:leaveCombat(r)

	-- Secret cooldown -> nothing.
	r:secret("GetItemCooldown")
	gt = fireItemTooltip(r, 6948)
	eq(#gt:GetLines(), 1, "secret cooldown gets no line")
	r:unsecret()

	-- Secret bind location -> nothing.
	r:secret("GetBindLocation")
	gt = fireItemTooltip(r, 6948)
	eq(#gt:GetLines(), 1, "secret bind location gets no line")
	r:unsecret()

	-- Secret data.id -> nothing.
	gt:ClearLines()
	gt:AddLine("Hearthstone")
	gt.GetItem = nil
	local secretVal = r.env.issecretvalue and (function()
		r:secret("GetItemCount")
		local sv = r.env.C_Item.GetItemCount(6948)
		r:unsecret()
		return sv
	end)()
	ok(secretVal ~= nil, "have secret value")
	for _, fn in ipairs(r.tipPostCalls[r.env.Enum.TooltipDataType.Item] or {}) do
		fn(gt, { type = r.env.Enum.TooltipDataType.Item, id = secretVal })
	end
	eq(#gt:GetLines(), 1, "secret data.id gets no line")

	T.clean(w)
end)
