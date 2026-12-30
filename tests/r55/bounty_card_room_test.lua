local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local gfOn = dofile(T.dir .. "/lib/group_finder_on.lua")
local E = assert(loadfile(H.root .. "/tests/layout/engine.lua"))(H)

local function setup(place, opts)
	opts = opts or {}
	local untag = E.tag({ Wuber = H.ADDONS.Wuber })
	local w = T.newWorld()
	-- (an Alliance rider: the longest place name is an Alliance town)
	local c = T.rider(w, T.TESTCHAR, { spot = "Stormwind", faction = "Alliance", screenW = 1920, screenH = 1080, saved = { Wuber = { coach = true } } })
	w:advance(15)
	local W, UI = c.W, c.W.UI
	if opts.gf then
		gfOn(W)
		W.db.groupFinder = true
		if opts.tall then
			W.GroupFinder.Pending = function() return true end
			W.GroupFinder.ExtraCount = function() return 999 end
		end
	end
	UI.Toggle(true)
	w:advance(3)
	W.db.fold = { v = 1, pages = {}, narrow = true }
	UI.Fold.Apply()
	w:advance(2)
	UI.Show("home")
	w:advance(2)
	UI.SetSearch(place)
	w:advance(1)
	UI.Refresh(true)
	w:advance(1)
	untag()
	return w, c, W, UI
end

local function rect(f)
	local l, b, wd, ht = f:GetRect()
	return { l = l or 0, b = b or 0, w = wd or 0, h = ht or 0, t = (b or 0) + (ht or 0) }
end

local PLACE = "Feathermoon Stronghold" -- the longest place name: no driver goes there, so Home offers the bounty card

local function inter(a, b)
	local w = math.min(a.l + a.w, b.l + b.w) - math.max(a.l, b.l)
	local h = math.min(a.t, b.t) - math.max(a.b, b.b)
	return w > 0.5 and h > 0.5
end

-- the parts of the bounty card that show, with their names (3.0.0: found by what they say, on the page's block "ask")
local function amount(c) for _, words in ipairs({ "Ask for a summon · 1g", "Ask for a summon · 1g 50s", "Ask for a summon · 2g", "Ask for a summon" }) do local b = c:button(words) if b then return b end end end
local function box(c)
	for _, f in ipairs(c.widgets) do if H.state[f].otype == "EditBox" and H.visible(f) and f ~= c.W.UI.state.screens.home.search.edit then return f:GetParent():GetParent() end end
end
local function parts(c)
	local out = {}
	for i, words in ipairs({ "1g", "1g 50s", "2g", "Custom" }) do out[i] = { "pick " .. i, c:button(words) or error("no pill " .. words) } end
	out[#out + 1] = { "note", c:findText(c.W.UI.BOUNTY_NOTE, nil, true)[1] or error("no note") }
	if amount(c) then out[#out + 1] = { "pin", amount(c) } end
	if box(c) then out[#out + 1] = { "custom box", box(c) } end
	return out
end

local function noOverlap(c, label)
	local ps = parts(c)
	for i = 1, #ps do
		for j = i + 1, #ps do
			ok(not inter(rect(ps[i][2]), rect(ps[j][2])), label .. ": " .. ps[i][1] .. " and " .. ps[j][1] .. " do not overlap")
		end
	end
end

-- every part is whole inside the page when the list is scrolled to where that part is
local function reachable(c, label)
	local UI = c.W.UI
	local s = UI.state.screens.home
	local clip = rect(s.clip)
	local sm = tonumber(UI.state.scrollMax) or 0
	for _, p in ipairs(parts(c)) do
		local r = rect(p[2])
		if p[1] == "pin" then -- (3.0.0: Pin stands in the page's foot, under the list: always in view)
			ok(r.t <= clip.b + 0.5 and r.b >= rect(s.frame).b - 0.5, label .. ": Pin stands under the list, inside the page")
			r = nil
		end
		if r then ok(r.b >= clip.b - sm - 0.5, label .. ": " .. p[1] .. " ends " .. ("%.1f"):format(clip.b - sm - r.b) .. " below the end of the scroll")
			ok(r.t <= clip.t + 0.5, label .. ": " .. p[1] .. " starts inside the page")
		end
	end
	-- the note reads in full: its drawn height is what its box holds
	local bb = { note = c:findText(UI.BOUNTY_NOTE, nil, true)[1] }
	ok(rect(bb.note).h + 0.5 >= (bb.note:GetStringHeight() or 0), label .. ": the note box holds its whole text")
end

test("bounty card room: Group Finder card up, a long unserved place: Pin covers neither the amounts nor the note", function()
	local w, c, W, UI = setup(PLACE, { gf = true })
	local s = UI.state.screens.home
	ok(H.visible(s.parts.group), "the Group Finder row shows")
	ok(amount(c), "the bounty card shows")
	noOverlap(c, "gf")
	reachable(c, "gf")
	T.clean(w)
end)

test("bounty card room: the tallest Group Finder card: nothing of the bounty card overlaps", function()
	local w, c, W, UI = setup(PLACE, { gf = true, tall = true })
	noOverlap(c, "gf tall")
	reachable(c, "gf tall")
	T.clean(w)
end)

test("bounty card room: an amount of your own (Custom): the box, the note and Pin stand apart and the page scrolls to Pin", function()
	local w, c, W, UI = setup(PLACE, { gf = true, tall = true })
	c:button("Custom"):Click() -- direct-click: the news of the version lies over the page; the pill's own click is in tests/v3_slots_request/ask_test.lua
	w:advance(1)
	UI.Refresh(true)
	w:advance(1)
	ok(box(c), "the amount box shows")
	noOverlap(c, "custom")
	reachable(c, "custom")
	T.clean(w)
end)

-- guard: no Group Finder card: the bounty card already stood clear and the page did not scroll
test("bounty card room: guard: setting off: nothing overlaps and the page does not scroll", function()
	local w, c, W, UI = setup(PLACE, {})
	ok(amount(c), "the bounty card shows")
	noOverlap(c, "plain")
	reachable(c, "plain")
	eq(tonumber(UI.state.scrollMax) or 0, 0, "no scroll")
	T.clean(w)
end)

-- guard: your own bounty up for the place: Pin is gone, the amounts and the note stay apart
test("bounty card room: guard: your bounty is up: no Pin, amounts and note apart", function()
	local w, c, W, UI = setup(PLACE, { gf = true })
	ok(UI.PinBounty(PLACE, 5000), "the bounty is pinned")
	w:advance(1)
	UI.Refresh(true)
	w:advance(1)
	ok(not amount(c), "Pin is hidden while the bounty is up")
	noOverlap(c, "pinned")
	T.clean(w)
end)
