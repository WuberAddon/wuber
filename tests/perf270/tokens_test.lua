-- Proof tests for Wuber 2.7.0 Theme.Tokens performance fixes (hot spot 2).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("perf270 Theme.Tokens: SetText, SetWidth, and T.Fit skip redundant work when unchanged", function()
	local W, w = T.contract("Theme.Tokens", "tests/theme/tokens_test.lua", {
		["W.Theme"] = "table", ["T.Text"] = "function", ["T.Fit"] = "function", ["T.SetFont"] = "function",
	})
	local Th = W.Theme
	local env = w.clients[1].env
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	f:SetSize(200, 40)

	local rawTextCalls, rawWidthCalls = 0, 0
	local origCreateFS = f.CreateFontString
	f.CreateFontString = function(self, ...)
		local fs = origCreateFS(self, ...)
		local origSetText = fs.SetText
		local origSetWidth = fs.SetWidth
		fs.SetText = function(s, txt)
			rawTextCalls = rawTextCalls + 1
			return origSetText(s, txt)
		end
		fs.SetWidth = function(s, width)
			rawWidthCalls = rawWidthCalls + 1
			return origSetWidth(s, width)
		end
		return fs
	end

	local fs = Th.Text(f, "body", "text", "LEFT", "regular")
	fs:SetWidth(80)
	fs:SetText("A long enough string to fit")

	local measureCalls = 0
	local origMeasure = Th.MeasureText
	Th.MeasureText = function(...)
		measureCalls = measureCalls + 1
		return origMeasure(...)
	end

	rawTextCalls, rawWidthCalls, measureCalls = 0, 0, 0
	fs:SetText("A long enough string to fit")
	eq(rawTextCalls, 0, "SetText with unchanged text skips raw SetText")
	eq(measureCalls, 0, "SetText with unchanged text skips T.Fit")

	fs:SetWidth(80)
	eq(rawWidthCalls, 0, "SetWidth with unchanged width skips raw SetWidth")
	eq(measureCalls, 0, "SetWidth with unchanged width skips T.Fit")

	-- Changing text, width, or font still runs T.Fit
	fs:SetText("Different long enough string to fit")
	ok(rawTextCalls == 1 and measureCalls > 0, "SetText with new text updates and refits")

	measureCalls = 0
	fs:SetWidth(60)
	ok(rawWidthCalls == 1 and measureCalls > 0, "SetWidth with new width updates and refits")

	measureCalls = 0
	Th.SetFont(fs, "heading", "bold")
	fs:SetWidth(60)
	ok(measureCalls > 0, "SetWidth with same width still runs T.Fit after SetFont changes font")

	Th.MeasureText = origMeasure
	T.clean(w)
end)

test("perf270 Theme.Tokens: W.After(0) hover checks batch into at most one timer per frame", function()
	local W, w = T.contract("Theme.Tokens", "tests/theme/tokens_test.lua", {
		["W.Theme"] = "table", ["T.Text"] = "function", ["T.WholeOnHover"] = "function",
	})
	local Th = W.Theme
	local env = w.clients[1].env
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	f:SetSize(200, 200)
	f:EnableMouse(true)

	local afterZeroCalls = 0
	local origAfter = W.After
	W.After = function(delay, fn, ...)
		if delay == 0 then afterZeroCalls = afterZeroCalls + 1 end
		return origAfter(delay, fn, ...)
	end

	local labels = {}
	for i = 1, 20 do
		local fs = Th.Text(f, "body", "text", "LEFT", "regular")
		fs:SetWidth(30)
		fs:SetText("Very long label number " .. i .. " that is definitely cut short")
		labels[i] = fs
	end

	eq(afterZeroCalls, 1, "20 cut labels in one frame schedule at most 1 W.After(0) timer, got " .. afterZeroCalls)

	-- Advance one frame so the batched timer flushes and attaches WholeOnHover to all 20 labels
	w:advance(0.05)
	for i = 1, 20 do
		ok(labels[i].wuberWhole ~= nil, "label " .. i .. " still gets WholeOnHover after batch flush")
	end

	W.After = origAfter
	T.clean(w)
end)

-- One label on a plain frame, with the raw (unguarded) SetText kept so a test can write past the cache.
local function staleWorld()
	local W, w = T.contract("Theme.Tokens", "tests/theme/tokens_test.lua", {
		["W.Theme"] = "table", ["T.Text"] = "function", ["T.Fit"] = "function",
	})
	local Th = W.Theme
	local env = w.clients[1].env
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	f:SetSize(400, 40)
	local raw = {}
	local make = f.CreateFontString
	f.CreateFontString = function(self, ...)
		local fs = make(self, ...)
		raw.SetText = fs.SetText
		return fs
	end
	local fs = Th.Text(f, "body", "text", "LEFT", "regular")
	local fits = { n = 0 }
	local measure = Th.MeasureText
	Th.MeasureText = function(...)
		fits.n = fits.n + 1
		return measure(...)
	end
	local function done()
		Th.MeasureText = measure
		T.clean(w)
	end
	return Th, f, fs, raw, fits, done
end

local LONG = "A long enough string to fit"

test("perf270 stale: the same words are set again after something else wrote the string", function()
	local _, _, fs, raw, _, done = staleWorld()
	fs:SetText(LONG)
	raw.SetText(fs, "written past the cache")
	fs:SetText(LONG)
	eq(fs:GetText(), LONG, "SetText puts the words back")
	done()
end)

test("perf270 stale: the same words are refitted after a font change", function()
	local Th, _, fs, _, fits, done = staleWorld()
	fs:SetWidth(80)
	fs:SetText(LONG)
	Th.SetFont(fs, "heading", "bold")
	fits.n = 0
	fs:SetText(LONG)
	ok(fits.n > 0, "SetText refits after T.SetFont")
	done()
end)

test("perf270 stale: the same width is applied again after SetSize changed it", function()
	local _, _, fs, _, _, done = staleWorld()
	fs:SetWidth(80)
	fs:SetText(LONG)
	fs:SetSize(120, 14)
	fs:SetWidth(80)
	eq(fs:GetWidth(), 80, "SetWidth puts the width back")
	done()
end)

test("perf270 stale: a width is applied after a screen wrote wuberRoom itself", function()
	local _, _, fs, _, _, done = staleWorld()
	fs:SetWidth(120)
	fs:SetText(LONG)
	fs.wuberRoom = 80
	fs:SetWidth(80)
	eq(fs:GetWidth(), 80, "SetWidth is not skipped on the screen's own number")
	done()
end)

test("perf270 stale: the same width refits when the last fit used another room", function()
	local Th, _, fs, _, fits, done = staleWorld()
	fs:SetWidth(80)
	fs:SetText(LONG)
	fs.wuberRoom = 300
	Th.Fit(fs)
	fs.wuberRoom = 80
	fits.n = 0
	fs:SetWidth(80)
	ok(fits.n > 0, "SetWidth refits: the label was last fitted for 300")
	done()
end)

test("perf270 stale: the same width refits a label anchored on both sides", function()
	local _, f, fs, _, fits, done = staleWorld()
	fs:SetWidth(80)
	fs:SetText(LONG)
	fs:SetPoint("LEFT", f, "LEFT", 0, 0)
	fs:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	fits.n = 0
	fs:SetWidth(80)
	ok(fits.n > 0, "anchors set since the last fit are seen")
	done()
end)

test("perf270 stale: the same width refits a label bound to a box", function()
	local Th, f, fs, _, fits, done = staleWorld()
	fs:SetWidth(80)
	fs:SetText(LONG)
	Th.Box(fs, f, { min = 400, pad = 320, grow = false })
	fits.n = 0
	fs:SetWidth(80)
	ok(fits.n > 0, "a box can have been resized since the last fit")
	done()
end)

test("perf270 stale: the same width refits after SetMaxLines", function()
	local _, _, fs, _, fits, done = staleWorld()
	fs:SetWidth(80)
	fs:SetText(LONG)
	fs:SetMaxLines(2)
	fits.n = 0
	fs:SetWidth(80)
	ok(fits.n > 0, "two lines are now allowed, so the label is fitted again")
	done()
end)
