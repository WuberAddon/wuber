-- Proof tests for the 2.7.0 savings in Wuber/Theme/Forms.lua taken from the garage's search: the scroll fades write
-- their height and shown state only when they change; a list re-anchors its content only when the offset changes, and
-- a refit updates the fades once. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup()
	local W, w = T.contract("Theme.Forms", "tests/theme/forms_test.lua", {
		["T.EdgeFade"] = "function", ["T.Scroll"] = "function",
	})
	local env = w.clients[1].env
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(300, 200)
	host:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	return W, w, W.Theme, host, env
end

-- counts calls of obj's methods into tally[name]
local function counted(tally, obj, ...)
	for i = 1, select("#", ...) do
		local name = select(i, ...)
		local real = obj[name]
		obj[name] = function(...)
			tally[name] = (tally[name] or 0) + 1
			return real(...)
		end
	end
end

local function sum(tally)
	local n = 0
	for _, v in pairs(tally) do n = n + v end
	return n
end

test("perf270: a scroll fade writes its height and shown state only when they change", function()
	local _, w, Th, host, env = setup()
	local off, max, updates = 0, 300, 0
	local view = env.CreateFrame("Frame", nil, host)
	view:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
	view:SetSize(200, 100)
	local fd = Th.EdgeFade(view, { source = function() return off, max end })
	w:advance(0.5)
	ok(fd:Shown("bottom") and not fd:Shown("top"), "at the top: only the bottom fade")
	eq(fd.top:GetHeight(), 24)

	local tally = {}
	counted(tally, fd.top, "SetHeight", "SetShown")
	counted(tally, fd.bottom, "SetHeight", "SetShown")
	local real = fd.Update
	fd.Update = function(...) updates = updates + 1 return real(...) end
	w:advance(2)
	ok(updates >= 5, "the fade still looks 5 times a second, got " .. updates)
	if os.getenv("WUBER_COUNTS") then print("fade writes in " .. updates .. " updates: " .. sum(tally)) end
	eq(sum(tally), 0, "nothing moved: no writes")

	-- scrolled to the middle and then to the end: each fade is written when it changes, once
	off = 150
	w:advance(0.5)
	ok(fd:Shown("top") and fd:Shown("bottom"), "both in the middle")
	eq(tally.SetShown, 1, "only the top fade changed")
	off = 300
	w:advance(0.5)
	ok(fd:Shown("top") and not fd:Shown("bottom"), "only the top fade at the end")
	eq(tally.SetShown, 2)
	eq(tally.SetHeight, nil)

	-- a shorter view: both fades take the new height
	view:SetSize(200, 40)
	w:advance(0.5)
	eq(fd.top:GetHeight(), 10)
	eq(fd.bottom:GetHeight(), 10)
	eq(tally.SetHeight, 2)
	T.clean(w)
end)

test("perf270: a list re-anchors its content only when the offset changes, and a refit updates the fades once", function()
	local _, w, Th, host = setup()
	local s = Th.Scroll(host, { snap = true })
	s:SetAllPoints(host)
	local c, fd = s.content, s.edgeFade
	s:SetContentHeight(600)
	local rows = {}
	for i = 1, 8 do rows[i] = { top = (i - 1) * 60, bottom = i * 60 - 10 } end
	s:SetRows(rows)
	w:advance(1)

	local function anchoredAt(y, what)
		eq(s.offset, y, what .. ": offset")
		local _, rel, _, _, at = c:GetPoint(1)
		eq(rel, s, what .. ": anchored to the list")
		eq(at, y, what .. ": anchor")
	end
	local tally, updates = {}, 0
	counted(tally, c, "ClearAllPoints", "SetPoint")
	local real = fd.Update
	fd.Update = function(...) updates = updates + 1 return real(...) end
	s:SetContentHeight(600)
	if os.getenv("WUBER_COUNTS") then print("refit: anchor writes " .. sum(tally) .. ", fade updates " .. updates) end
	eq(sum(tally), 0, "same offset: the content stays anchored")
	eq(updates, 1, "one fade update a refit")
	anchoredAt(0, "after a refit")

	s:ScrollTo(120, true)
	anchoredAt(120, "after a jump")
	eq(tally.ClearAllPoints, 1)
	s:SetContentHeight(600)
	anchoredAt(120, "refit at the new place")
	eq(tally.ClearAllPoints, 1, "not anchored again")

	s:ScrollTo(0)
	w:advance(1.5)
	anchoredAt(0, "after a smooth scroll back")

	-- a plain list whose content got shorter than the offset
	s:SetRows(nil)
	s:SetContentHeight(600)
	s:ScrollTo(400, true)
	anchoredAt(400, "plain list")
	s:SetContentHeight(300)
	anchoredAt(100, "shorter content pulls it back")
	ok(fd:Shown("top") and not fd:Shown("bottom"), "the fades follow")
	T.clean(w)
end)
