-- (3.0.0) Where a frame stands is worked out once per question (tests/harness.lua rect4), also while texts are measured. These
-- tests compare each answer with one worked out with nothing remembered (H.rectAnew), after every kind of change.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state
local root = T.root or H.root
local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)

local WORDS = { "Undercity", "Summon to Undercity costs 1g and takes about half a minute", "Go", "", "Your trips this week and the week before it",
	"Mia", "Trade 1g after you arrive", "A driver with a very long name for his ride service" }
local POINT = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }

-- the shipped fonts' widths while fn runs, as in a layout check
local function measured(fn)
	local was, own = H.textMetrics, H.measuredWidths
	H.textMetrics = dofile(root .. "/tools/preview/textlayout.lua")
	local good, err = pcall(fn)
	H.textMetrics, H.measuredWidths = was, own
	if not good then error(err, 0) end
end

-- numbers of its own, the same on every machine
local function dice(seed)
	return function(n)
		seed = (seed * 16807) % 2147483647
		return seed % n + 1
	end
end

local function say(r) return r and ("%.6f %.6f %.6f %.6f"):format(r.l, r.b, r.w, r.h) or "nowhere" end

local function client()
	local w = T.newWorld()
	return w, w:addClient("Lay Out", { spot = "Orgrimmar", class = "MAGE", addons = {}, allowMissing = true, screenW = 1000, screenH = 800 })
end

-- a made-up window: frames that hang on up to two others, and texts, some of whose edges hang on other texts
local function scene(c, roll)
	local env, all, frames, texts = c.env, {}, {}, {}
	local win = env.CreateFrame("Frame", nil, env.UIParent)
	win:SetPoint("CENTER")
	win:SetSize(400, 600)
	all[1], frames[1] = win, win
	for i = 2, 16 do
		local obj
		local parent = frames[roll(#frames)]
		if i % 3 == 0 then
			obj = parent:CreateFontString(nil, "OVERLAY")
			obj:SetFont("Fonts\\FRIZQT__.TTF", 10 + roll(8))
			obj:SetText(WORDS[roll(#WORDS)])
			if roll(2) == 1 then obj:SetWidth(40 + roll(120)) end
			texts[#texts + 1] = obj
		else
			obj = env.CreateFrame("Frame", nil, parent)
			obj:SetSize(20 + roll(200), 10 + roll(80))
			frames[#frames + 1] = obj
		end
		-- (only on those made before it: no ring; the last few, so that long rows of them come about, and no more frames than the slow way can do)
		local function near() return all[math.max(1, #all - roll(4) + 1)] end
		local two = roll(3)
		if two == 1 then
			obj:SetPoint("TOPLEFT", near(), POINT[roll(9)], roll(20), -roll(20))
			obj:SetPoint("BOTTOMRIGHT", near(), POINT[roll(9)], roll(60), -roll(60))
		elseif two == 2 then
			obj:SetPoint("LEFT", near(), "LEFT", roll(9), 0)
			obj:SetPoint("RIGHT", near(), "RIGHT", -roll(9), 0)
		else
			obj:SetPoint(POINT[roll(9)], near(), POINT[roll(9)], roll(40) - 20, roll(40) - 20)
		end
		all[#all + 1] = obj
	end
	return all, frames, texts
end

local function compare(all, when)
	for i, obj in ipairs(all) do
		local kept, anew = say(H.rect(obj)), say(H.rectAnew(obj))
		if kept ~= anew then error(("%s: number %d (%s) stands at %s, worked out anew at %s"):format(when, i, S[obj].otype, kept, anew), 0) end
	end
	return #all
end

test("places: moved, resized, scaled, given to another parent, hidden or with new words, each frame stands where it does when worked out anew", function()
	measured(function()
		local seen, kinds, moved = 0, {}, 0
		for seed = 1, 6 do
			local roll = dice(seed * 7919)
			local w, c = client()
			local all, frames, texts = scene(c, roll)
			seen = seen + compare(all, "seed " .. seed .. " at the start")
			local acts = {
				move = function() all[1 + roll(#all - 1)]:AdjustPointsOffset(roll(30) - 15, roll(30) - 15) end,
				anchor = function()
					local i = 1 + roll(#all - 1)
					all[i]:ClearAllPoints()
					all[i]:SetPoint(POINT[roll(9)], all[roll(i - 1)], POINT[roll(9)], roll(30), -roll(30))
				end,
				loose = function() all[1 + roll(#all - 1)]:ClearAllPoints() end,
				size = function() frames[roll(#frames)]:SetSize(10 + roll(300), 10 + roll(200)) end,
				scale = function() frames[roll(#frames)]:SetScale(0.5 + roll(10) / 10) end,
				parent = function() texts[roll(#texts)]:SetParent(frames[roll(#frames)]) end,
				hide = function() local f = all[roll(#all)] f:SetShown(not f:IsShown()) end,
				words = function() texts[roll(#texts)]:SetText(WORDS[roll(#WORDS)]) end,
				font = function() texts[roll(#texts)]:SetFont("Fonts\\FRIZQT__.TTF", 8 + roll(20)) end,
				wrap = function() local t = texts[roll(#texts)] t:SetWordWrap(roll(2) == 1) t:SetMaxLines(roll(3)) end,
				uiscale = function() c.env.UIParent:SetScale(0.6 + roll(5) / 10) end,
			}
			local names = {}
			for name in pairs(acts) do names[#names + 1] = name end
			table.sort(names)
			for step = 1, 66 do
				local name = names[(step - 1) % #names + 1]
				local before = {}
				for i, obj in ipairs(all) do before[i] = say(H.rect(obj)) end
				acts[name]()
				seen = seen + compare(all, ("seed %d, step %d (%s)"):format(seed, step, name))
				for i, obj in ipairs(all) do
					if before[i] ~= say(H.rect(obj)) then moved = moved + 1 kinds[name] = true end
				end
			end
			T.clean(w)
		end
		ok(seen > 6000, "places compared: " .. seen)
		ok(moved > 600, "places that a change moved: " .. moved)
		for _, name in ipairs({ "move", "anchor", "loose", "size", "scale", "words", "font", "uiscale" }) do ok(kinds[name], "control: " .. name .. " moved something") end
	end)
end)

test("places: asked in the middle of a change (a frame's own OnSizeChanged moves, resizes and rewords others), the answer is the new one", function()
	measured(function()
		local w, c = client()
		local all, frames, texts = scene(c, dice(4242))
		local asked, busy = 0, false
		for i, f in ipairs(frames) do
			f:SetScript("OnSizeChanged", function()
				if busy then return end
				busy = true
				asked = asked + compare(all, "in the script of " .. i)
				texts[i % #texts + 1]:SetText(WORDS[i % #WORDS + 1])
				asked = asked + compare(all, "after new words in the script of " .. i)
				frames[i % #frames + 1]:SetWidth(30 + i * 7)
				asked = asked + compare(all, "after a new width in the script of " .. i)
				all[#all]:AdjustPointsOffset(3, -2)
				asked = asked + compare(all, "after a move in the script of " .. i)
				busy = false
			end)
		end
		for i, f in ipairs(frames) do f:SetSize(50 + i * 5, 20 + i * 3) end
		eq(asked, #frames * 4 * #all, "each script asked four times for each place")
		T.clean(w)
	end)
end)

test("places: a text that grows with no word to the layout (its measured width changes) moves all that hangs on it at the next question", function()
	measured(function()
		local w, c = client()
		local env, wide = c.env, 50
		H.measuredWidths = function(_, _, text) return text == "Undercity" and wide or nil end
		local fs = env.UIParent:CreateFontString(nil, "OVERLAY")
		fs:SetFont("Fonts\\FRIZQT__.TTF", 12)
		fs:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
		fs:SetText("Undercity")
		local last = fs
		for _ = 1, 5 do
			local f = env.CreateFrame("Frame", nil, env.UIParent)
			f:SetSize(10, 10)
			f:SetPoint("TOPLEFT", last, "TOPRIGHT")
			f:SetPoint("BOTTOMLEFT", last, "BOTTOMRIGHT")
			last = f
		end
		local first = H.rect(last)
		wide = 90
		local next = H.rect(last)
		ok(math.abs(next.l - first.l - 40 * H.effScale(fs)) < 1e-6, ("the last frame moved by 40 (from %s to %s)"):format(say(first), say(next)))
		eq(say(next), say(H.rectAnew(last)), "and stands where it does when worked out anew")
		T.clean(w)
	end)
end)

test("places: frames that hang on each other by two edges are each worked out once, however long the row", function()
	measured(function()
		local w, c = client()
		local env = c.env
		local asks = 0
		H.measuredWidths = function() asks = asks + 1 return 60 end
		local last = env.UIParent:CreateFontString(nil, "OVERLAY")
		last:SetFont("Fonts\\FRIZQT__.TTF", 12)
		last:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
		last:SetText("Undercity")
		for _ = 1, 10 do
			local f = env.CreateFrame("Frame", nil, env.UIParent)
			f:SetSize(10, 10)
			f:SetPoint("TOPLEFT", last, "TOPLEFT")
			f:SetPoint("BOTTOMRIGHT", last, "BOTTOMRIGHT")
			last = f
		end
		asks = 0
		local kept = say(H.rect(last))
		local once = asks
		asks = 0
		eq(kept, say(H.rectAnew(last)), "the same place")
		ok(once <= 4, "the text at the end of the row is measured a few times for one question: " .. once)
		ok(asks >= 1024, "control: with nothing remembered it is measured once for each way to it: " .. asks)
		T.clean(w)
	end)
end)

-- the checker's own findings on a screen with two faults, its places kept and worked out anew
test("places: two texts on each other and a text cut short are found, the same with every place worked out anew", function()
	measured(function()
		local w, c = client()
		local env = c.env
		local win = env.CreateFrame("Frame", nil, env.UIParent)
		win:SetPoint("CENTER")
		win:SetSize(300, 400)
		S[win].lcTag = "Wuber"
		local function text(y, words, width)
			local fs = win:CreateFontString(nil, "OVERLAY")
			fs:SetFont("Fonts\\FRIZQT__.TTF", 12)
			fs:SetPoint("TOPLEFT", win, "TOPLEFT", 20, y)
			if width then fs:SetWidth(width) fs:SetWordWrap(false) end
			fs:SetText(words)
			return fs
		end
		text(-20, "Your trips")
		text(-24, "Undercity")
		text(-100, "Summon to Undercity costs 1g", 60)
		local function found()
			local out = {}
			for _, h in ipairs(E.check(c)) do out[#out + 1] = h.kind .. " " .. h.what .. " " .. h.detail end
			table.sort(out)
			return table.concat(out, "\n")
		end
		local kept = found()
		local rect = H.rect
		H.rect = H.rectAnew
		local good, anew = pcall(found)
		H.rect = rect
		ok(good, tostring(anew))
		eq(kept, anew, "the same findings")
		ok(kept:find("overlap", 1, true), "two texts on each other are found:\n" .. kept)
		ok(kept:find("truncated", 1, true) or kept:find("cut", 1, true), "the text cut short is found:\n" .. kept)
		T.clean(w)
	end)
end)
