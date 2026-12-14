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

	Th.Fit(fs)
	eq(measureCalls, 0, "direct T.Fit with unchanged width, text, and font skips refit")

	-- Changing text, width, or font still runs T.Fit
	fs:SetText("Different long enough string to fit")
	ok(rawTextCalls == 1 and measureCalls > 0, "SetText with new text updates and refits")

	measureCalls = 0
	fs:SetWidth(60)
	ok(rawWidthCalls == 1 and measureCalls > 0, "SetWidth with new width updates and refits")

	measureCalls = 0
	Th.SetFont(fs, "heading", "bold")
	Th.Fit(fs)
	ok(measureCalls > 0, "T.Fit runs after SetFont changes font")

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
