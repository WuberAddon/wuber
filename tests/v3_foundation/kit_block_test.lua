-- tests/v3_foundation/kit_block_test.lua: UI.Block (UI/Kit.lua): a file puts a block on another file's page without touching it.
-- The page alone decides which blocks and in what order; an error in one block never takes another one down.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function page()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	w:advance(1)
	local function frame(parent) return c.env.CreateFrame("Frame", nil, parent or c.env.UIParent) end
	return w, c, c.W.UI, frame, frame(), frame()
end

-- a block that shows while state.on, and keeps what happened to it
local function block(state, frame, foot)
	return {
		Data = function(arg, out)
			state.arg, state.out = arg, out
			if state.broken == "Data" then error("Data broke") end
			if state.on == false then return nil end
			out = out or {}
			out.text = state.text
			return out
		end,
		Build = function(parent)
			state.built = (state.built or 0) + 1
			if state.broken == "Build" then error("Build broke") end
			if state.broken == "nothing" then return nil end
			state.part = frame(parent)
			return state.part
		end,
		Paint = function(part, data, f)
			if state.broken == "Paint" then error("Paint broke") end
			state.painted, state.paintFoot = data.text, f
			state.partUp, state.footUp = part:IsVisible(), f and f:IsVisible()
			if state.paint then state.paint(part, f) end
		end,
		Foot = foot and function(parent)
			state.footPart = frame(parent)
			return state.footPart
		end or nil,
	}
end

local function reported(c, text)
	local e = tostring(c.W.lastError)
	c.W.lastError = nil
	ok(e:find(text, 1, true), "the error is seen: " .. e)
end

test("v3 kit block: drawn in the page's order, whoever came first; built when first shown and once; nil data hides it", function()
	local w, c, UI, frame, body = page()
	local a, b = { text = "one" }, { text = "two", on = false }
	ok(UI.Block("testpage", "second", block(b, frame)))
	ok(UI.Block("testpage", "first", block(a, frame)))
	local parts = UI.BlockParts("testpage", { "first", "second" }, body)
	eq(#parts, 1, "one has something to show") eq(parts[1], a.part, "it")
	ok(a.part:IsShown(), "shown") eq(a.painted, "one", "painted")
	eq(b.built, nil, "the other was never built")
	b.on = true
	parts = UI.BlockParts("testpage", { "second", "first" }, body)
	eq(parts[1], b.part, "the page's order") eq(parts[2], a.part, "decides")
	eq(a.built, 1, "built once")
	a.on = false
	parts = UI.BlockParts("testpage", { "second", "first" }, body)
	eq(#parts, 1, "nil data") ok(not a.part:IsShown(), "hides it")
	T.clean(w)
end)

test("v3 kit block: a block the page no longer names is hidden and comes back as it was", function()
	local w, c, UI, frame, body = page()
	local a, b = { text = "one" }, { text = "two" }
	UI.Block("testpage", "a", block(a, frame)) UI.Block("testpage", "b", block(b, frame, true))
	local foot = frame()
	UI.BlockParts("testpage", { "a", "b" }, body, foot)
	ok(b.part:IsShown() and b.footPart:IsShown(), "control: both parts of it show")
	UI.BlockParts("testpage", { "a" }, body, foot)
	ok(not b.part:IsShown(), "gone from the list, gone from the page") ok(not b.footPart:IsShown(), "its foot too")
	local parts = UI.BlockParts("testpage", { "b", "a", "b" }, body, foot)
	eq(#parts, 2, "named twice, drawn once") ok(b.part:IsShown(), "back") eq(b.built, 1, "the same part")
	T.clean(w)
end)

test("v3 kit block: Data gets what the page shows and its own table back; pages do not mix", function()
	local w, c, UI, frame, body = page()
	local a, other = { text = "one" }, { text = "elsewhere" }
	UI.Block("testpage", "a", block(a, frame)) UI.Block("otherpage", "a", block(other, frame))
	local arg = { place = "Ratchet" }
	UI.BlockArg("testpage", arg)
	UI.BlockParts("testpage", { "a" }, body)
	eq(a.arg, arg, "the page's argument") eq(a.out, nil, "the first time there is no table yet")
	eq(other.arg, nil, "the other page's block was not asked") eq(other.built, nil, "nor built")
	UI.BlockParts("testpage", { "a" }, body)
	local first = a.out
	eq(type(first), "table", "then its own comes back")
	a.on = false UI.BlockParts("testpage", { "a" }, body)
	a.on = nil UI.BlockParts("testpage", { "a" }, body)
	eq(a.out, first, "after being hidden too")
	T.clean(w)
end)

test("v3 kit block: one foot at a time, the first in the order that shows; only its block is given it to paint", function()
	local w, c, UI, frame, body, footParent = page()
	local a, b, plain = { text = "one" }, { text = "two" }, { text = "no foot" }
	UI.Block("testpage", "a", block(a, frame, true)) UI.Block("testpage", "b", block(b, frame, true)) UI.Block("testpage", "p", block(plain, frame))
	local ids = { "p", "a", "b" }
	local parts, foot = UI.BlockParts("testpage", ids, body, footParent)
	eq(#parts, 3, "all three blocks") eq(foot, a.footPart, "the first foot") ok(a.footPart:IsShown(), "shows")
	eq(a.footPart:GetParent(), footParent, "in the page's foot") eq(a.paintFoot, foot, "painted with it")
	eq(b.footPart, nil, "the second is not even built") eq(b.paintFoot, nil, "and not given to paint")
	a.on = false
	_, foot = UI.BlockParts("testpage", ids, body, footParent)
	eq(foot, b.footPart, "the next one takes over") ok(not a.footPart:IsShown(), "the first went with its block")
	a.on = nil
	_, foot = UI.BlockParts("testpage", ids, body, footParent)
	eq(foot, a.footPart, "and back") ok(not b.footPart:IsShown() and b.part:IsShown(), "the second keeps its block, not its foot")
	_, foot = UI.BlockParts("testpage", { "p" }, body, footParent)
	eq(foot, nil, "no foot at all")
	T.clean(w)
end)

test("v3 kit block: an error in one block hides that block alone, is seen, and heals", function()
	local w, c, UI, frame, body, footParent = page()
	local good, bad = { text = "good" }, { text = "bad" }
	UI.Block("testpage", "bad", block(bad, frame, true)) UI.Block("testpage", "good", block(good, frame, true))
	local ids = { "bad", "good" }
	UI.BlockParts("testpage", ids, body, footParent)
	for _, where in ipairs({ "Data", "Paint" }) do
		bad.broken = where
		local parts, foot = UI.BlockParts("testpage", ids, body, footParent)
		eq(#parts, 1, where .. ": only the good one") eq(parts[1], good.part, where .. ": it shows") eq(foot, good.footPart, where .. ": with its foot")
		ok(not bad.part:IsShown() and not bad.footPart:IsShown(), where .. ": the bad one is hidden")
		reported(c, where .. " broke")
		bad.broken = nil
		parts, foot = UI.BlockParts("testpage", ids, body, footParent)
		eq(#parts, 2, where .. ": back when it works again") eq(foot, bad.footPart, where .. ": its foot too")
	end
	T.clean(w)
end)

test("v3 kit block: a block that can't be built is tried once, not at every redraw", function()
	local w, c, UI, frame, body = page()
	for i, how in ipairs({ "Build", "nothing" }) do
		local bad, id = { text = "bad", broken = how }, "bad" .. i
		UI.Block("testpage", id, block(bad, frame))
		eq(#UI.BlockParts("testpage", { id }, body), 0, how .. ": takes no room")
		reported(c, id)
		eq(#UI.BlockParts("testpage", { id }, body), 0, how .. ": still none")
		eq(bad.built, 1, how .. ": built once")
	end
	T.clean(w)
end)

test("v3 kit block: an id nobody made takes no room and is seen; so is a wrong or a second declaration", function()
	local w, c, UI, frame, body = page()
	local a, late = { text = "one" }, { text = "late" }
	UI.Block("testpage", "a", block(a, frame))
	eq(#UI.BlockParts("testpage", { "ghost", "a" }, body), 1, "only the one that is there")
	reported(c, "testpage/ghost")
	eq(UI.Block("testpage", "a", block(late, frame)), false, "a second one with the same name") reported(c, "testpage/a")
	eq(UI.Block("testpage", "half", { Data = function() end }), false, "half a block") reported(c, "testpage/half")
	UI.BlockParts("testpage", { "a" }, body)
	eq(late.built, nil, "the first stays")
	T.clean(w)
end)

test("v3 kit block: a part that stands beside something is asked for by itself, and may stand in two places", function()
	local w, c, UI, frame, body, pane = page()
	local a = { text = "chip" }
	UI.Block("testpage", "chip", block(a, frame, true))
	local one = UI.BlockPart("testpage", "chip", body)
	ok(one and one:IsShown(), "shown") eq(one:GetParent(), body, "in its parent") eq(a.footPart, nil, "without a foot")
	local two = UI.BlockPart("testpage", "chip", pane)
	ok(two ~= one, "a part of its own in another place") eq(two:GetParent(), pane, "there")
	a.on = false
	eq(UI.BlockPart("testpage", "chip", body), nil, "nothing to show") ok(not one:IsShown(), "hidden")
	T.clean(w)
end)

test("v3 kit block: part and foot are on screen while they are painted, and what Paint hides stays hidden", function()
	local w, c, UI, frame, body, footParent = page()
	local a, b = { text = "one" }, { text = "two" }
	UI.Block("testpage", "a", block(a, frame, true)) UI.Block("testpage", "b", block(b, frame, true))
	local ids = { "a", "b" }
	local _, foot = UI.BlockParts("testpage", ids, body, footParent)
	ok(a.partUp and a.footUp, "the very first time too: a slot takes only a button that is drawn")
	eq(foot, a.footPart, "control: its foot is the page's")
	-- no offer: the button hides itself
	a.paint = function(_, f) if f then f:Hide() end end
	for i = 1, 2 do
		_, foot = UI.BlockParts("testpage", ids, body, footParent)
		ok(a.footUp, i .. ": on screen when Paint got it") ok(not a.footPart:IsShown(), i .. ": and hidden as Paint left it")
		eq(foot, b.footPart, i .. ": the next block's foot is the page's") ok(b.footPart:IsShown(), i .. ": and shows")
	end
	a.paint = nil
	_, foot = UI.BlockParts("testpage", ids, body, footParent)
	eq(foot, a.footPart, "an offer again: its foot is back") ok(a.footPart:IsShown() and not b.footPart:IsShown(), "alone")
	-- the part itself: a chip that is one button
	a.paint = function(part) part:Hide() end
	UI.BlockParts("testpage", ids, body, footParent)
	ok(not a.part:IsShown(), "a part its Paint hid stays hidden")
	a.paint = nil
	UI.BlockParts("testpage", ids, body, footParent)
	ok(a.part:IsShown(), "and comes back")
	T.clean(w)
end)

test("v3 kit block: a part the page placed itself is not hidden by the list of blocks beside it", function()
	local w, c, UI, frame, body = page()
	local chip, one, two = { text = "chip" }, { text = "one" }, { text = "two" }
	UI.Block("testpage", "chip", block(chip, frame)) UI.Block("testpage", "one", block(one, frame)) UI.Block("testpage", "two", block(two, frame))
	for i = 1, 2 do
		UI.BlockPart("testpage", "chip", body)
		UI.BlockParts("testpage", { "one", "two" }, body)
		ok(chip.part:IsShown(), i .. ": the chip first, then the list")
	end
	UI.BlockParts("testpage", { "one" }, body)
	UI.BlockPart("testpage", "chip", body)
	ok(chip.part:IsShown() and one.part:IsShown(), "the list first, then the chip") ok(not two.part:IsShown(), "what left the list is hidden")
	-- one block that changes its place: from the list to beside the title and back
	UI.BlockParts("testpage", { "chip", "one" }, body)
	UI.BlockPart("testpage", "chip", body)
	UI.BlockParts("testpage", { "one" }, body)
	ok(chip.part:IsShown(), "out of the list, but asked for by itself")
	UI.BlockParts("testpage", { "chip", "one" }, body)
	UI.BlockParts("testpage", { "one" }, body)
	ok(not chip.part:IsShown(), "back in the list and out of it: hidden")
	T.clean(w)
end)
