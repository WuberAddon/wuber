-- Pinned assumption tests for the 10 most-used fake client/widget APIs called by Wuber/ that are not
-- already pinned in tests/fakegame/google_b2_assumptions_test.lua or tests/rec/real_*_test.lua.
-- Cross-checked against FAKE-GAPS.md, tests/harness.lua, and Blizzard UI 1.60.1.71037 source.
local T = ...
local H = T.H
local SRC = dofile(T.dir .. "/lib/srctext.lua") -- (anchors) citations by statement text
local rawTest, eq, ok = T.test, T.eq, T.ok

local registered = {}
local function test(name, fn)
	registered[name] = true
	return rawTest(name, fn)
end

local function bare(opts)
	opts = opts or {}
	local w = T.newWorld(opts.world)
	local c = w:addClient(opts.name or T.ANITA, {
		spot = opts.spot or "Orgrimmar",
		class = opts.class or "MAGE",
		addons = opts.addons or {},
		allowMissing = true,
	})
	return w, c, c.env
end

local PINS = {
	{
		rank = 1,
		api = ":SetPoint",
		ledgerCalls = 1347,
		wuberFirst = "Wuber/Theme/Tokens.lua", wuberText = "p.TL:SetPoint(\"TOPLEFT\", to, \"TOPLEFT\", -out, out)",
		harness = "tests/harness.lua",
		harnessToken = "function Region:SetPoint(",
		blizzDoc = "Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:135",
		blizzUI = "Blizzard_SharedXMLBase/AnchorUtil.lua:47",
		fakeGap = "FAKE-GAPS job 102 ('A size of 0 before the first layout'): fake computes anchored rect immediately instead of waiting for a layout pass; protected frame in combat fires ADDON_ACTION_BLOCKED",
		test = "fakepins2 b20 :SetPoint [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:135]: overloads, same-point overwrite, immediate two-anchor span, cycle rejection, and combat lockdown",
	},
	{
		rank = 2,
		api = ":Hide",
		ledgerCalls = 743,
		wuberFirst = "Wuber/Theme/Tokens.lua", wuberText = "f:Hide()", wuberAfter = "local function probeWidth(weight)",
		harness = "tests/harness.lua",
		harnessToken = "function Region:Hide()",
		blizzDoc = "Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:687",
		blizzUI = "Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:357",
		fakeGap = "FAKE-GAPS job 102 ('Animations on hidden frames') & D4-G01: hiding stops OnUpdate and fires OnHide once on newly hidden subtree frames while keeping playing AnimationGroups running; hiding mirrored GameTooltip hides WuberTip; protected frame in combat is blocked",
		test = "fakepins2 b20 :Hide [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:687]: void return, OnHide transition idempotence, child visibility propagation, WuberTip mirror, and combat lockdown",
	},
	{
		rank = 3,
		api = ":SetSize",
		ledgerCalls = 611,
		wuberFirst = "Wuber/Theme/Tokens.lua", wuberText = "t:SetSize(size or 16, size or 16)", wuberAfter = "-- A white glyph from Media (summon, ride, check, star, close, back, search, ...), tinted.",
		harness = "tests/harness.lua",
		harnessToken = "function Region:SetSize(",
		blizzDoc = "Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:163",
		blizzUI = "Blizzard_SharedXML/PixelUtil.lua:49",
		fakeGap = "FAKE-GAPS job 102: SetSize updates GetWidth/GetHeight immediately, coalesces OnSizeChanged into one call only when dimensions change, yields to two-point opposite anchors until cleared, and blocks protected frames in combat",
		test = "fakepins2 b20 :SetSize [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:163]: single OnSizeChanged dispatch, idempotence, two-anchor span override, strict numeric args, and combat lockdown",
	},
	{
		rank = 4,
		api = ":SetText",
		ledgerCalls = 530,
		wuberFirst = "Wuber/Theme/Widgets.lua", wuberText = "b.label:SetText(text or \"\")",
		harness = "tests/harness.lua",
		harnessToken = "function FontString:SetText(",
		blizzDoc = "Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua:664",
		blizzUI = "Blizzard_SharedXML/Shared/InputBox/InputBoxTemplates.lua:110",
		fakeGap = "FAKE-GAPS C60r-3 & 2.4.8.1 hunt sweep: FontString:SetText('') leaves GetText() as '' (not nil) and requires SetFont first; EditBox:SetText clears HighlightText, fires OnTextChanged(self, false), and does not truncate to SetMaxLetters",
		test = "fakepins2 b20 :SetText [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua:664]: FontString font requirement and empty-string return, Button lazy FontString, and EditBox OnTextChanged and SetMaxLetters gap",
	},
	{
		rank = 5,
		api = ":SetShown",
		ledgerCalls = 450,
		wuberFirst = "Wuber/Theme/Tokens.lua", wuberText = "function Slice:SetShown(shown)",
		harness = "tests/harness.lua",
		harnessToken = "function Region:SetShown(v)",
		blizzDoc = "Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:725",
		blizzUI = "Blizzard_SharedXML/BindingUtil.lua:195",
		fakeGap = "FAKE-GAPS frames :SetShown (same): nil is false (the doc's default); OnShow and OnHide run once for a real change of what is seen, also on the children; protected frame in combat is blocked",
		test = "fakepins2 b20 :SetShown [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:725]: zero returns, nil hides, OnShow and OnHide once a change, own flag under a hidden parent, a texture, and combat lockdown",
	},
	{
		rank = 6,
		api = ":IsShown",
		ledgerCalls = 365,
		wuberFirst = "Wuber/Core/Flights.lua", wuberText = "if type(f.IsShown) == \"function\" and W.Plain(call(f.IsShown, f)) == true then W.Safe(\"flight map shown\", mapShown) end",
		harness = "tests/harness.lua",
		harnessToken = "function Region:IsShown()",
		blizzDoc = "Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:915",
		blizzUI = "Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:568",
		fakeGap = "FAKE-GAPS #233 (SecretReturnsForAspect Shown): IsShown returns strict boolean for own flag even when parent is hidden, works on protected frames in combat, and returns secret value on client:secretFrame (filtered to nil by W.Plain)",
		test = "fakepins2 b20 :IsShown [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:915]: strict boolean return, own flag vs hidden parent, combat read safety, and SecretAspect.Shown secret return",
	},
	{
		rank = 7,
		api = ":Show",
		ledgerCalls = 311,
		wuberFirst = "Wuber/Theme/Tokens.lua", wuberText = "if shown then t:Show() else t:Hide() end",
		harness = "tests/harness.lua",
		harnessToken = "function Region:Show()",
		blizzDoc = "Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1539",
		blizzUI = "Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:751",
		fakeGap = "FAKE-GAPS #234 & D4-G01: frames start shown so Show() is a no-op until hidden; showing under a hidden parent defers OnShow until ancestor shows; SetToplevel raises above visible peers in strata; protected frame in combat is blocked",
		test = "fakepins2 b20 :Show [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1539]: default shown state, hidden-parent OnShow deferral, SetToplevel strata raise, tooltip-hook guard, and combat lockdown",
	},
	{
		rank = 8,
		api = ":ClearAllPoints",
		ledgerCalls = 274,
		wuberFirst = "Wuber/Theme/Anim.lua", wuberText = "frame:ClearAllPoints()",
		harness = "tests/harness.lua",
		harnessToken = "function Region:ClearAllPoints()",
		blizzDoc = "Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:22",
		blizzUI = "Blizzard_SharedXML/RegionUtil.lua:101",
		fakeGap = "FAKE-GAPS ING-01 / A1: ClearAllPoints immediately invalidates the rect so GetLeft/GetCenter/GetRect/GetPoint return zero values (MayReturnNothing) while explicit SetSize width/height stay stored; protected frame in combat is blocked",
		test = "fakepins2 b20 :ClearAllPoints [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:22]: immediate rect invalidation, zero-return edge getters, dependency release, and combat lockdown",
	},
	{
		rank = 9,
		api = ":SetWidth",
		ledgerCalls = 238,
		wuberFirst = "Wuber/Theme/Tokens.lua", wuberText = "self.parts[1]:SetWidth(h / 2)",
		harness = "tests/harness.lua",
		harnessToken = "function Region:SetWidth(",
		blizzDoc = "Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:175",
		blizzUI = "Blizzard_SharedXML/PixelUtil.lua:39",
		fakeGap = "FAKE-GAPS Round 29 & Round 31: FontString:SetWidth sets H.textRoom so narrow single-line text flips IsTruncated() true (driving Wuber T.Fit shrink) while SetWidth(0) leaves room unbounded; Frame:SetWidth fires OnSizeChanged(w, h or 0)",
		test = "fakepins2 b20 :SetWidth [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:175]: OnSizeChanged default height, FontString truncation room and T.Fit shrink, and combat lockdown",
	},
	{
		rank = 10,
		api = ":SetAlpha",
		ledgerCalls = 237,
		wuberFirst = "Wuber/Theme/Tokens.lua", wuberText = "for _, t in pairs(self.parts) do t:SetAlpha(a) end",
		harness = "tests/harness.lua",
		harnessToken = "function Region:SetAlpha(a)",
		blizzDoc = "Blizzard_APIDocumentationGenerated/SimpleRegionAPIDocumentation.lua:123",
		blizzUI = "Blizzard_SharedXML/BindingUtil.lua:226",
		fakeGap = "FAKE-GAPS alpha hold (lab probe): a texture's SetAlpha under a playing Alpha animation on it or a frame above it keeps the alpha it had (the asked one is kept for H.alphaAsked); a frame's or a font string's SetAlpha is always taken; the value is clamped to 0..1 and a non-number is an error",
		test = "fakepins2 b20 :SetAlpha [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleRegionAPIDocumentation.lua:123]: zero returns, 0..1 clamp, number-only argument, frame alpha always taken, texture alpha held under a playing Alpha animation",
	},
}
-- the name of a call's test, by the call: the ranks change
local function pin(api)
	for _, row in ipairs(PINS) do if row.api == api then return row.test end end
end

-- :SetPoint (tests/harness.lua; Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:135;
--    Blizzard_SharedXMLBase/AnchorUtil.lua:47; Wuber/Theme/Tokens.lua)
test(pin(":SetPoint"), function()
	local w, c, env = bare()
	local parent = env.CreateFrame("Frame", "WuberPin2Parent", env.UIParent)
	parent:SetSize(300, 200)
	eq(select("#", parent:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 40, 50)), 0, "SetPoint returns zero values")

	local child = env.CreateFrame("Frame", nil, parent)
	child:SetSize(80, 30)

	-- 1-arg overload: relativeTo defaults to parent, relativePoint to point, offsets to 0, 0
	child:SetPoint("CENTER")
	local p1, rel1, rp1, x1, y1 = child:GetPoint(1)
	eq(p1, "CENTER", "1-arg point")
	eq(rel1, parent, "1-arg relativeTo defaults to parent")
	eq(rp1, "CENTER", "1-arg relativePoint defaults to point")
	eq(x1 .. "," .. y1, "0,0", "1-arg offsets default to 0,0")

	-- 3-arg numeric offset overload & case normalization
	child:ClearAllPoints()
	child:SetPoint("topleft", 12, -8)
	local p2, rel2, rp2, x2, y2 = child:GetPoint(1)
	eq(p2 .. ":" .. rp2, "TOPLEFT:TOPLEFT", "lowercase point normalizes to uppercase")
	eq(rel2, parent, "3-arg offset overload anchors to parent")
	eq(x2 .. "," .. y2, "12,-8", "3-arg numeric offsets")

	-- 4-arg (point, relativeTo, x, y) & $parent string resolution; same-point replacement in-place
	local sib = env.CreateFrame("Frame", "WuberPin2ParentSub", parent)
	sib:SetSize(50, 20)
	sib:SetPoint("TOPLEFT", "$parent", "TOPLEFT", 10, -10)
	local _, srel = sib:GetPoint(1)
	eq(srel, parent, "$parent string resolves to parent frame")

	child:SetPoint("TOPLEFT", sib, 6, -4)
	eq(child:GetNumPoints(), 1, "re-setting same point overwrites instead of appending")
	local p3, rel3, rp3, x3, y3 = child:GetPoint(1)
	eq(p3 .. ":" .. rp3, "TOPLEFT:TOPLEFT", "4-arg overload defaults relativePoint to point")
	eq(rel3, sib, "4-arg overload relativeTo")
	eq(x3 .. "," .. y3, "6,-4", "4-arg overload offsets")

	-- Two-point stretch immediately updates rect width/height without waiting for a layout pass (FAKE-GAPS job 102)
	child:ClearAllPoints()
	child:SetPoint("TOPLEFT", parent, "TOPLEFT", 20, -15)
	child:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -30, 25)
	eq(child:GetNumPoints(), 2, "distinct points accumulate")
	eq(child:GetWidth(), 250, "two-point horizontal span (300 - 20 - 30)")
	eq(child:GetHeight(), 160, "two-point vertical span (200 - 15 - 25)")

	-- Self-anchor and dependency cycle raise errors
	local okSelf = pcall(function() child:SetPoint("CENTER", child, "CENTER", 0, 0) end)
	eq(okSelf, false, "self-anchor raises error")
	sib:ClearAllPoints()
	sib:SetPoint("LEFT", child, "RIGHT", 0, 0)
	local okCycle2, cycleErr = pcall(function() child:SetPoint("TOPLEFT", sib, "BOTTOMLEFT", 0, 0) end)
	eq(okCycle2, false, "mutual anchor cycle raises error")
	ok(tostring(cycleErr):find("Cannot anchor to a region dependent on it", 1, true) ~= nil, "cycle error wording")
	sib:ClearAllPoints()
	sib:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -10)

	-- Combat lockdown blocks protected frame SetPoint while allowing unprotected frame SetPoint
	local sec = env.CreateFrame("Button", "WuberPin2SecPoint", env.UIParent, "SecureActionButtonTemplate")
	sec:SetSize(40, 20)
	sec:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 10, -10)
	local blockedEv = 0
	local watch = env.CreateFrame("Frame", nil, env.UIParent)
	watch:RegisterEvent("ADDON_ACTION_BLOCKED")
	watch:SetScript("OnEvent", function(_, _, _, fn)
		if fn == "Button:SetPoint()" then blockedEv = blockedEv + 1 end
	end)
	w:enterCombat(c)
	child:SetPoint("TOPLEFT", parent, "TOPLEFT", 5, -5)
	eq(#w.violations, 0, "unprotected frame SetPoint in combat is allowed")
	sec:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 99, -99)
	eq(blockedEv, 1, "protected frame SetPoint in combat fires ADDON_ACTION_BLOCKED")
	ok(#w.violations == 1, "protected frame SetPoint records one combat violation")
	local _, _, _, sx, sy = sec:GetPoint(1)
	eq(sx .. "," .. sy, "10,-10", "blocked SetPoint leaves existing anchor untouched")
	w.violations = {}
	T.clean(w)
end)

-- :Hide (tests/harness.lua; Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:687;
--    Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:357; Wuber/Theme/Tokens.lua)
test(pin(":Hide"), function()
	local w, c, env = bare()
	local parent = env.CreateFrame("Frame", nil, env.UIParent)
	local child = env.CreateFrame("Frame", nil, parent)
	local tex = child:CreateTexture(nil, "ARTWORK")

	local pHide, cHide, ticks = 0, 0, 0
	parent:SetScript("OnHide", function() pHide = pHide + 1 end)
	child:SetScript("OnHide", function() cHide = cHide + 1 end)
	child:SetScript("OnUpdate", function() ticks = ticks + 1 end)

	local ag = child:CreateAnimationGroup()
	local alpha = ag:CreateAnimation("Alpha")
	alpha:SetFromAlpha(0.5)
	alpha:SetToAlpha(1)
	alpha:SetDuration(2)
	ag:Play()

	w:advance(0.1)
	ok(ticks >= 1, "OnUpdate ticks while shown")
	local ticksBefore = ticks

	eq(select("#", parent:Hide()), 0, "Hide returns zero values")
	eq(parent:IsShown(), false, "parent own shown flag is false")
	eq(parent:IsVisible(), false, "parent is not visible")
	eq(child:IsShown(), true, "child keeps own shown flag true when parent hides")
	eq(child:IsVisible(), false, "child becomes not visible when parent hides")
	eq(tex:IsShown(), true, "region keeps own shown flag when ancestor hides")
	eq(tex:IsVisible(), false, "region becomes not visible when ancestor hides")
	eq(pHide, 1, "parent OnHide fires once")
	eq(cHide, 1, "visible child OnHide fires once when parent hides")

	-- Idempotence & FAKE-GAPS job 102: second Hide fires no OnHide; OnUpdate stops; AnimationGroup keeps playing
	parent:Hide()
	eq(pHide, 1, "second Hide on hidden frame fires no extra OnHide")
	eq(cHide, 1, "second Hide on hidden parent fires no extra child OnHide")
	w:advance(0.2)
	eq(ticks, ticksBefore, "OnUpdate stops ticking while hidden")
	eq(ag:IsPlaying(), true, "FAKE-GAPS job 102: playing AnimationGroup stays active on hidden subtree")

	-- Region:Hide on Texture updates region state directly
	eq(select("#", tex:Hide()), 0, "Texture:Hide returns zero values")
	eq(tex:IsShown(), false, "Texture:Hide sets own shown flag false")

	-- FAKE-GAPS D4-G01: hiding GameTooltip while mirroring WuberTip also hides WuberTip
	local tip = env.CreateFrame("Frame", "WuberTip", env.UIParent)
	tip.title = tip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	tip.title:SetText("Summon tip")
	tip:Hide()
	tip:Show()
	eq(env.GameTooltip:IsShown(), true, "showing WuberTip mirrors shown state onto GameTooltip")
	env.GameTooltip:Hide()
	eq(tip:IsShown(), false, "hiding mirrored GameTooltip hides WuberTip too")

	-- Combat lockdown blocks hiding a plain holder that contains a secure child (combat.protected-propagation)
	local holder = env.CreateFrame("Frame", "WuberPin2Holder", env.UIParent)
	env.CreateFrame("Button", "WuberPin2HolderSec", holder, "SecureActionButtonTemplate")
	w:enterCombat(c)
	holder:Hide()
	eq(holder:IsShown(), true, "protected holder stays shown when Hide is blocked in combat")
	eq(#w.violations, 1, "blocked Hide records combat violation")
	w.violations = {}
	T.clean(w)
end)

-- :SetText (tests/harness.lua; Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua:664;
--    Blizzard_SharedXML/Shared/InputBox/InputBoxTemplates.lua:110; Wuber/Theme/Widgets.lua)
test(pin(":SetText"), function()
	local w, _, env = bare()
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	local fs = f:CreateFontString(nil, "OVERLAY")

	-- FontString requires font before SetText (why Wuber T.Text calls T.SetFont before SetText)
	local okNoFont, errNoFont = pcall(function() fs:SetText("Ratchet") end)
	eq(okNoFont, false, "FontString:SetText before SetFont raises error")
	ok(tostring(errNoFont):find("Font not set", 1, true) ~= nil, "Font not set error message")

	fs:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
	eq(select("#", fs:SetText("Ratchet")), 0, "FontString:SetText returns zero values")
	eq(fs:GetText(), "Ratchet", "string stored")
	fs:SetText(50)
	eq(fs:GetText(), "50", "number coerced to string")
	fs:SetText("")
	eq(fs:GetText(), "", "FAKE-GAPS C60r-3: SetText('') leaves GetText() as empty string, not nil")
	fs:SetText(nil)
	eq(fs:GetText(), nil, "SetText(nil) clears FontString GetText() to nil")
	local okBadType = pcall(function() fs:SetText({}) end)
	eq(okBadType, false, "SetText rejects table argument")

	-- Button:SetText requires normalFont for non-empty text, lazily creates centered FontString once set
	local btn = env.CreateFrame("Button", nil, f)
	btn:SetSize(80, 24)
	btn:SetText("")
	eq(btn:GetFontString(), nil, "empty SetText on bare Button creates no FontString")
	local okBtnNoFont = pcall(function() btn:SetText("Request") end)
	eq(okBtnNoFont, false, "non-empty SetText on bare Button without normalFont raises error")
	btn:SetNormalFontObject("GameFontNormal")
	eq(select("#", btn:SetText("Request")), 0, "Button:SetText returns zero values")
	eq(btn:GetText(), "Request", "Button:GetText reads lazy FontString")
	ok(btn:GetFontString() ~= nil, "Button:SetText created GetFontString()")

	-- EditBox:SetText clears HighlightText, fires OnTextChanged(self, false), and pins SetMaxLetters gap (FAKE-GAPS 2.4.8.1)
	local eb = env.CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	eb:SetMaxLetters(5)
	eb:HighlightText(0, -1)
	ok(H.state[eb].highlight ~= nil, "HighlightText recorded before SetText")
	local changedCount, lastUserInput = 0, nil
	eb:SetScript("OnTextChanged", function(_, userInput)
		changedCount = changedCount + 1
		lastUserInput = userInput
	end)
	eq(select("#", eb:SetText("123456789")), 0, "EditBox:SetText returns zero values")
	eq(H.state[eb].highlight, nil, "EditBox:SetText drops selection highlight")
	eq(changedCount, 1, "EditBox:SetText fires OnTextChanged once")
	eq(lastUserInput, false, "programmatic SetText passes userInput = false")
	eq(eb:GetMaxLetters(), 5, "GetMaxLetters keeps cap 5")
	eq(eb:GetText(), "123456789", "FAKE-GAPS 2.4.8.1: EditBox:SetText does not truncate to SetMaxLetters")
	eb:SetText(nil)
	eq(eb:GetText(), "", "EditBox:SetText(nil) normalizes to empty string")
	T.clean(w)
end)

-- :ClearAllPoints (tests/harness.lua; Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:22;
--    Blizzard_SharedXML/RegionUtil.lua:101; Wuber/Theme/Anim.lua)
test(pin(":ClearAllPoints"), function()
	local w, c, env = bare()
	local a = env.CreateFrame("Frame", nil, env.UIParent)
	a:SetSize(120, 60)
	a:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 30, -40)
	a:SetPoint("BOTTOMRIGHT", env.UIParent, "TOPLEFT", 170, -110)

	local b = env.CreateFrame("Frame", nil, env.UIParent)
	b:SetSize(40, 20)
	b:SetPoint("LEFT", a, "RIGHT", 8, 0)

	eq(a:IsRectValid(), true, "placed frame has valid rect")
	eq(a:GetNumPoints(), 2, "two points before ClearAllPoints")
	ok(type(a:GetLeft()) == "number", "placed frame GetLeft is numeric")

	-- ClearAllPoints immediately invalidates rect; edge/point getters return 0 values (ING-01 / MayReturnNothing)
	eq(select("#", a:ClearAllPoints()), 0, "ClearAllPoints returns zero values")
	eq(a:GetNumPoints(), 0, "zero anchor points after ClearAllPoints")
	eq(a:IsRectValid(), false, "rect invalidated immediately")
	eq(select("#", a:GetPoint(1)), 0, "GetPoint(1) returns zero values when unplaced")
	eq(select("#", a:GetLeft()), 0, "GetLeft returns zero values when unplaced")
	eq(select("#", a:GetRight()), 0, "GetRight returns zero values when unplaced")
	eq(select("#", a:GetTop()), 0, "GetTop returns zero values when unplaced")
	eq(select("#", a:GetBottom()), 0, "GetBottom returns zero values when unplaced")
	eq(select("#", a:GetCenter()), 0, "GetCenter returns zero values when unplaced")
	eq(select("#", a:GetRect()), 0, "GetRect returns zero values when unplaced")
	eq(a:GetWidth(), 120, "explicit SetSize width survives ClearAllPoints")
	eq(a:GetHeight(), 60, "explicit SetSize height survives ClearAllPoints")
	eq(b:IsRectValid(), false, "dependent frame rect also invalidates when anchor target is unplaced")

	-- Clearing b's anchor breaks dependency chain so a can now anchor to b
	b:ClearAllPoints()
	b:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	a:SetPoint("LEFT", b, "RIGHT", 4, 0)
	eq(a:IsRectValid(), true, "re-anchoring after ClearAllPoints restores valid rect without cycle")

	-- Combat lockdown blocks ClearAllPoints on protected frames
	local sec = env.CreateFrame("Button", "WuberPin2SecClear", env.UIParent, "SecureActionButtonTemplate")
	sec:SetSize(32, 32)
	sec:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	w:enterCombat(c)
	sec:ClearAllPoints()
	eq(sec:GetNumPoints(), 1, "blocked ClearAllPoints in combat preserves protected anchor")
	eq(#w.violations, 1, "blocked ClearAllPoints records combat violation")
	w.violations = {}
	T.clean(w)
end)

-- :SetSize (tests/harness.lua; Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:163;
--    Blizzard_SharedXML/PixelUtil.lua:49; Wuber/Theme/Tokens.lua)
test(pin(":SetSize"), function()
	local w, c, env = bare()
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	f:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 10, -10)

	local changes = {}
	f:SetScript("OnSizeChanged", function(_, nw, nh)
		changes[#changes + 1] = nw .. "x" .. nh
	end)

	eq(select("#", f:SetSize(140, 52)), 0, "SetSize returns zero values")
	eq(f:GetWidth(), 140, "GetWidth matches SetSize")
	eq(f:GetHeight(), 52, "GetHeight matches SetSize")
	local sw, sh = f:GetSize()
	eq(sw .. "x" .. sh, "140x52", "GetSize returns both dimensions")
	eq(#changes, 1, "SetSize coalesces width+height into a single OnSizeChanged call")
	eq(changes[1], "140x52", "OnSizeChanged receives (w, h)")

	-- Same size is idempotent; changing one dimension fires OnSizeChanged once
	f:SetSize(140, 52)
	eq(#changes, 1, "repeating identical SetSize fires no OnSizeChanged")
	f:SetSize(140, 60)
	eq(#changes, 2, "changing height via SetSize fires OnSizeChanged")
	eq(changes[2], "140x60", "updated size argument")

	-- Region (Texture) SetSize stores dimensions without frame script dispatch
	local tex = f:CreateTexture(nil, "ARTWORK")
	tex:SetSize(24, 18)
	local tw, th = tex:GetSize()
	eq(tw .. "x" .. th, "24x18", "Texture:SetSize updates GetSize")

	-- Two opposite anchors override SetSize until cleared back to a single anchor
	f:SetPoint("BOTTOMRIGHT", env.UIParent, "TOPLEFT", 310, -210)
	eq(f:GetWidth() .. "x" .. f:GetHeight(), "300x200", "two-point stretch overrides SetSize")
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 10, -10)
	eq(f:GetWidth() .. "x" .. f:GetHeight(), "140x60", "stored SetSize resumes with single anchor")

	-- Strict non-nil numeric validation
	local okMissing = pcall(function() f:SetSize(100) end)
	local okString = pcall(function() f:SetSize("100", 50) end)
	eq(okMissing, false, "SetSize rejects missing height")
	eq(okString, false, "SetSize rejects string width")

	-- Combat lockdown on protected frame
	local sec = env.CreateFrame("Button", "WuberPin2SecSize", env.UIParent, "SecureActionButtonTemplate")
	sec:SetSize(48, 24)
	w:enterCombat(c)
	sec:SetSize(96, 48)
	eq(sec:GetWidth() .. "x" .. sec:GetHeight(), "48x24", "blocked SetSize in combat preserves old size")
	eq(#w.violations, 1, "blocked SetSize records combat violation")
	w.violations = {}
	T.clean(w)
end)

-- :SetWidth (tests/harness.lua; Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:175;
--    Blizzard_SharedXML/PixelUtil.lua:39; Wuber/Theme/Tokens.lua)
test(pin(":SetWidth"), function()
	local w = T.newWorld()
	local r = T.rider(w, T.ANITA)
	local env = r.env
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	local seen = {}
	f:SetScript("OnSizeChanged", function(_, nw, nh) seen[#seen + 1] = nw .. "x" .. nh end)

	eq(select("#", f:SetWidth(180)), 0, "SetWidth returns zero values")
	eq(f:GetWidth(), 180, "GetWidth updated")
	eq(#seen, 1, "SetWidth fires OnSizeChanged once")
	eq(seen[1], "180x0", "unset height is reported as 0 in OnSizeChanged")
	f:SetWidth(180)
	eq(#seen, 1, "same SetWidth is idempotent")

	-- Plain FontString truncation room: narrow SetWidth flips IsTruncated() true; SetWidth(0) means unbounded
	local fs = f:CreateFontString(nil, "OVERLAY")
	fs:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
	fs:SetWordWrap(false)
	fs:SetText("Thunder Bluff Flight Master")
	fs:SetWidth(30)
	eq(fs:IsTruncated(), true, "narrow single-line FontString reports IsTruncated() true")
	fs:SetWidth(400)
	eq(fs:IsTruncated(), false, "wide single-line FontString reports IsTruncated() false")
	fs:SetWidth(0)
	eq(fs:IsTruncated(), false, "SetWidth(0) leaves H.textRoom unbounded (not truncated)")

	-- Wuber T.Text hook on SetWidth triggers T.Fit font step-down when room is tight (Wuber/Theme/Tokens.lua:630-634)
	local lbl = r.W.Theme.Text(f, 14, "white", "LEFT", "medium")
	lbl:SetText("Summon to Feathermoon Stronghold")
	lbl:SetWidth(400)
	local widePx = lbl.wuberPx
	lbl:SetWidth(90)
	ok(lbl.wuberPx < widePx, "T.Text SetWidth wrapper shrinks wuberPx when narrow (" .. tostring(widePx) .. " -> " .. tostring(lbl.wuberPx) .. ")")

	local okBad = pcall(function() f:SetWidth(nil) end)
	eq(okBad, false, "SetWidth rejects nil")

	local sec = env.CreateFrame("Button", "WuberPin2SecWidth", env.UIParent, "SecureActionButtonTemplate")
	sec:SetWidth(60)
	w:enterCombat(r)
	sec:SetWidth(120)
	eq(sec:GetWidth(), 60, "blocked SetWidth in combat keeps previous width")
	w.violations = {}
	T.clean(w)
end)

-- :Show (tests/harness.lua; Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1539;
--    Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:751; Wuber/Theme/Tokens.lua)
test(pin(":Show"), function()
	local w, c, env = bare()
	local parent = env.CreateFrame("Frame", nil, env.UIParent)
	local child = env.CreateFrame("Frame", nil, parent)

	-- Fresh frames start shown, so Show() is a no-op and fires no OnShow
	local order = {}
	parent:SetScript("OnShow", function() order[#order + 1] = "parent" end)
	child:SetScript("OnShow", function() order[#order + 1] = "child" end)
	eq(parent:IsShown(), true, "new Frame starts shown")
	eq(select("#", parent:Show()), 0, "Show returns zero values")
	eq(#order, 0, "Show on already-shown frame fires no OnShow")

	-- Hidden parent gates child visibility and defers child OnShow until parent shows
	parent:Hide()
	child:Hide()
	child:Show()
	eq(child:IsShown(), true, "child:Show() sets own shown flag under hidden parent")
	eq(child:IsVisible(), false, "child stays invisible while parent is hidden")
	eq(#order, 0, "child OnShow does not fire while parent is hidden")

	parent:Show()
	eq(child:IsVisible(), true, "child becomes visible when parent shows")
	eq(table.concat(order, ","), "parent,child", "parent and child OnShow fire in subtree order once visible")

	-- SetToplevel(true) frame raises above visible peers in its strata on Show() (Wuber/UI/Window.lua:795)
	local peer = env.CreateFrame("Frame", nil, env.UIParent)
	peer:SetFrameStrata("MEDIUM")
	peer:SetFrameLevel(35)
	local topWin = env.CreateFrame("Frame", nil, env.UIParent)
	topWin:SetFrameStrata("MEDIUM")
	topWin:SetFrameLevel(5)
	topWin:SetToplevel(true)
	topWin:Hide()
	topWin:Show()
	ok(topWin:GetFrameLevel() > peer:GetFrameLevel(), "SetToplevel frame raises above strata peer on Show (" .. topWin:GetFrameLevel() .. " > " .. peer:GetFrameLevel() .. ")")

	-- GameTooltip:Show() from addon code inside a tooltip hook is flagged; protected Show() in combat is blocked
	local addonShow = assert(loadstring("GameTooltip:Show()", "@" .. H.ADDONS.Wuber .. "/Probe.lua"))
	setfenv(addonShow, env)
	c.inTipHook = true
	addonShow()
	c.inTipHook = false
	eq(#w.violations, 1, "addon GameTooltip:Show() inside tooltip hook records violation")
	w.violations = {}

	local sec = env.CreateFrame("Button", "WuberPin2SecShow", env.UIParent, "SecureActionButtonTemplate")
	sec:Hide()
	w:enterCombat(c)
	sec:Show()
	eq(sec:IsShown(), false, "blocked Show in combat leaves protected button hidden")
	eq(#w.violations, 1, "blocked Show records combat violation")
	w.violations = {}
	T.clean(w)
end)

-- :IsShown (tests/harness.lua; Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:915;
--    Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:568; Wuber/Core/Flights.lua)
test(pin(":IsShown"), function()
	local w = T.newWorld()
	local r = T.rider(w, T.ANITA)
	local env = r.env

	local parent = env.CreateFrame("Frame", nil, env.UIParent)
	local child = env.CreateFrame("Button", nil, parent)
	local tex = child:CreateTexture(nil, "ARTWORK")
	local ms = env.CreateFrame("ModelScene", nil, parent)
	local actor = ms:CreateActor()

	eq(select("#", child:IsShown()), 1, "IsShown returns exactly one value")
	eq(type(child:IsShown()), "boolean", "IsShown returns strict boolean")
	eq(child:IsShown(), true, "new Button starts shown")
	eq(tex:IsShown(), true, "new Texture starts shown")
	eq(actor:IsShown(), true, "new ModelSceneActor starts shown")
	eq(env.TaxiFrame:IsShown(), false, "TaxiFrame is there from login, hidden (Blizzard_UIPanels_Game TaxiFrame.xml)")
	eq(env.FlightMapFrame, nil, "load-on-demand FlightMapFrame is absent before the first flight map")
	eq(env.TradeFrame:IsShown(), false, "TradeFrame starts hidden")
	eq(env.WorldMapFrame:IsShown(), false, "WorldMapFrame starts hidden")
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Orgrimmar"))
	eq(env.TaxiFrame:IsShown(), true, "TaxiFrame:IsShown() is true while flight map is open")
	w:closeTaxiMap(r)
	eq(env.TaxiFrame:IsShown(), false, "TaxiFrame:IsShown() is false after closing flight map")

	-- Own flag stays true when parent hides (unlike IsVisible)
	parent:Hide()
	eq(parent:IsShown(), false, "hidden parent IsShown is false")
	eq(child:IsShown(), true, "child IsShown remains true under hidden parent")
	eq(child:IsVisible(), false, "child IsVisible is false under hidden parent")

	-- Reading IsShown on a protected frame during combat is allowed (not a protected mutator)
	local sec = env.CreateFrame("Button", "WuberPin2SecIsShown", env.UIParent, "SecureActionButtonTemplate")
	w:enterCombat(r)
	eq(sec:IsShown(), true, "IsShown on protected frame in combat succeeds")
	eq(#w.violations, 0, "IsShown in combat causes zero violations")
	w:leaveCombat(r)

	-- FAKE-GAPS #233 / SimpleFrameAPIDocumentation.lua:917 (SecretReturnsForAspect = Shown):
	-- foreign frame with secret aspect returns SECRET, which W.Plain rejects to nil (Wuber/Core/Flights.lua:646)
	local foreign = env.CreateFrame("Frame", nil, env.UIParent)
	r:secretFrame(foreign, true)
	local sv = foreign:IsShown()
	eq(env.issecretvalue(sv), true, "secretFrame IsShown returns secret value")
	eq(env.canaccessvalue(sv), false, "secret IsShown return is not accessible")
	eq(r.W.Plain(sv), nil, "W.Plain filters secret IsShown return to nil")
	r:secretFrame(foreign, false)
	eq(foreign:IsShown(), true, "clearing secretFrame restores boolean IsShown")
	T.clean(w)
end)

-- :SetScript (tests/harness.lua; Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1278; Wuber/Core/Runtime.lua)
test("fakepins2 b20 :SetScript [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:1278]: store/clear, nilable clearing, arg validation, OnKeyDown keyboard auto-enable, and OnUpdate tracking", function()
	local w, _, env = bare()
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	local called = 0
	local fn = function() called = called + 1 end
	eq(select("#", f:SetScript("OnShow", fn)), 0, "SetScript returns zero values")
	eq(f:GetScript("OnShow"), fn, "GetScript returns stored handler")
	f:SetScript("OnShow", nil)
	eq(f:GetScript("OnShow"), nil, "SetScript(name, nil) clears handler")

	local okBad = pcall(function() f:SetScript("OnShow", "not-a-fn") end)
	eq(okBad, false, "SetScript rejects non-function non-nil handler")

	eq(f:IsKeyboardEnabled(), false, "plain Frame starts with keyboard disabled")
	f:SetScript("OnKeyDown", function() end)
	eq(f:IsKeyboardEnabled(), true, "setting OnKeyDown enables keyboard on non-EditBox Frame")

	f:SetScript("OnUpdate", fn)
	eq(f:GetScript("OnUpdate"), fn, "OnUpdate handler stored")
	f:SetScript("OnUpdate", nil)
	eq(f:GetScript("OnUpdate"), nil, "OnUpdate handler cleared")
	T.clean(w)
end)

-- (3.0.0) one of the ten since the new screens show and hide their parts by one call: :SetShown (tests/harness.lua;
--    Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:725; Blizzard_SharedXML/BindingUtil.lua:195;
--    Wuber/Theme/Tokens.lua). :SetAlpha, one of the ten before, has its test below.
test(pin(":SetShown"), function()
	local w, c, env = bare()
	local parent = env.CreateFrame("Frame", nil, env.UIParent)
	local child = env.CreateFrame("Frame", nil, parent)
	local tex = child:CreateTexture(nil, "ARTWORK")
	local seen = {}
	for name, f in pairs({ parent = parent, child = child }) do
		f:SetScript("OnShow", function() seen[#seen + 1] = name .. " shown" end)
		f:SetScript("OnHide", function() seen[#seen + 1] = name .. " hidden" end)
	end
	local function said()
		table.sort(seen)
		local s = table.concat(seen, ", ")
		seen = {}
		return s
	end

	eq(select("#", parent:SetShown(false)), 0, "SetShown returns zero values")
	eq(parent:IsShown(), false, "false hides")
	eq(said(), "child hidden, parent hidden", "one OnHide each, the child's too")
	parent:SetShown(false)
	eq(said(), "", "hidden already: no script runs")
	parent:SetShown(true)
	eq(said(), "child shown, parent shown", "one OnShow each")
	parent:SetShown(true)
	eq(said(), "", "shown already: no script runs")
	parent:SetShown(nil)
	eq(parent:IsShown(), false, "nil hides (the doc's default is false)")
	eq(said(), "child hidden, parent hidden")

	-- under a hidden parent only the own flag changes; the script runs when it is really seen
	child:SetShown(false)
	child:SetShown(true)
	eq(child:IsShown(), true, "the own flag")
	eq(child:IsVisible(), false, "and not seen")
	eq(said(), "", "nothing seen changed")
	parent:SetShown(true)
	eq(said(), "child shown, parent shown")

	tex:SetShown(false)
	eq(tex:IsShown(), false, "a texture too")
	tex:SetShown(true)
	eq(tex:IsVisible(), true)

	local holder = env.CreateFrame("Frame", "WuberPin10Holder", env.UIParent)
	env.CreateFrame("Button", "WuberPin10HolderSec", holder, "SecureActionButtonTemplate")
	w:enterCombat(c)
	holder:SetShown(false)
	eq(holder:IsShown(), true, "a holder of a secure button stays shown in a fight")
	eq(#w.violations, 1, "and the game says the call was blocked")
	w.violations = {}
	T.clean(w)
end)

-- (3.0.0) one of the ten until its own proof came (tests/fakegame/google_b2_assumptions_test.lua): GetTime (tests/harness.lua;
--    Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua:57; Blizzard_FrameXMLUtil/Cooldown.lua:18; Wuber/Core/Runtime.lua).
test("fakepins2 b20 GetTime [tests/harness.lua | Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua:57]: one number with fractions, still inside one moment, on by what a timer waited, shared by two games, never the real clock", function()
	local w, _, env = bare()
	local other = w:addClient("Mia Runner", { spot = "Orgrimmar", class = "MAGE", addons = {}, allowMissing = true }).env
	eq(select("#", env.GetTime()), 1, "GetTime returns one value")
	local t0 = env.GetTime()
	eq(type(t0), "number", "a number")
	eq(env.GetTime(), t0, "asked again in the same moment it says the same")
	eq(other.GetTime(), t0, "two games on one PC have one clock (field notes 8.7)")

	-- on by exactly the time that went by, with its fractions
	w:advance(2.25)
	ok(math.abs(env.GetTime() - t0 - 2.25) < 1e-6, "2.25 s later, got " .. env.GetTime() - t0)
	local at
	env.C_Timer.After(1.5, function() at = env.GetTime() end)
	w:advance(3)
	ok(at and at - t0 >= 3.75 - 1e-6 and at - t0 < 3.75 + 0.2, "a timer of 1.5 s sees the clock 1.5 s on, or the frame after it, got " .. tostring(at and at - t0))

	-- seconds since the start, not the real clock: time() is whole seconds since 1970 and may jump by itself
	ok(env.time() > 1e9 and env.GetTime() < 1e6, "GetTime is no date")
	eq(env.time(), math.floor(env.time()), "time() has whole seconds")
	local real, now = env.time(), env.GetTime()
	w:skipRealClock(86400)
	eq(env.GetTime(), now, "a day of real time without a frame does not move it")
	ok(env.time() >= real + 86400, "and moves time()")
	T.clean(w)
end)

-- (3.0.0) right behind rank #10, since the shared parts ask how tall their hosts are: :GetHeight (tests/harness.lua;
--    Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:161; Blizzard_SharedXMLBase/AnchorUtil.lua:128;
--    Wuber/Theme/Tokens.lua). :SetAlpha has its test below.
test("fakepins2 b20 :GetHeight [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua:161]: one number, the set height, the anchors' height over it, own units under a scale, a font string as tall as its text, 0 without a size", function()
	local w, _, env = bare()
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	eq(host:GetHeight(), 0, "a frame without a size or a place has the height 0")
	host:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 10, -10)
	host:SetSize(200, 120)
	eq(select("#", host:GetHeight()), 1, "GetHeight returns one value")
	eq(host:GetHeight(), 120, "the set height")

	-- a top and a bottom anchor say how tall it is, whatever was set
	local child = env.CreateFrame("Frame", nil, host)
	child:SetHeight(33)
	child:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -10)
	child:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, 30)
	eq(child:GetHeight(), 80, "the anchors' height, not the set one")
	host:SetHeight(140)
	eq(child:GetHeight(), 100, "it follows the frame it hangs on")
	host:Hide()
	eq(child:GetHeight(), 100, "hidden or not")
	host:Show()

	-- in its own units: twice the scale is half the height for the same place on the screen
	child:SetScale(2)
	child:ClearAllPoints()
	child:SetAllPoints(host)
	eq(child:GetHeight(), 70, "own units under a scale")

	local fs = host:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	fs:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
	fs:SetText("Orgrimmar")
	eq(fs:GetHeight(), fs:GetStringHeight(), "a font string without a height is as tall as its text")
	ok(fs:GetHeight() > 0, "and that is something")
	fs:SetHeight(50)
	eq(fs:GetHeight(), 50, "with one it has that")
	T.clean(w)
end)

-- (2.9.0) rank #10 when Living Themes and GLOW UP met on main: :SetAlpha (tests/harness.lua;
--    Blizzard_APIDocumentationGenerated/SimpleRegionAPIDocumentation.lua:123; Blizzard_SharedXML/BindingUtil.lua:226;
--    Wuber/Theme/Widgets.lua). :SetScript, rank #10 before that, keeps its test above.
test(pin(":SetAlpha"), function()
	local w, _, env = bare()
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	eq(f:GetAlpha(), 1, "a new frame's alpha is 1")
	eq(select("#", f:SetAlpha(0.5)), 0, "SetAlpha returns zero values")
	eq(f:GetAlpha(), 0.5, "a frame's alpha is taken")
	f:SetAlpha(2)
	eq(f:GetAlpha(), 1, "above 1 is clamped to 1")
	f:SetAlpha(-1)
	eq(f:GetAlpha(), 0, "below 0 is clamped to 0")
	eq(pcall(function() f:SetAlpha("1") end), false, "SetAlpha rejects a string")
	eq(pcall(function() f:SetAlpha() end), false, "SetAlpha rejects a missing alpha")
	f:SetAlpha(1)

	local tex = f:CreateTexture(nil, "ARTWORK")
	local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	tex:SetAlpha(0.4)
	fs:SetAlpha(0.4)
	-- under a playing Alpha animation on the frame above it, a texture keeps the alpha it had; a font string takes it
	local ag = f:CreateAnimationGroup()
	local anim = ag:CreateAnimation("Alpha")
	anim:SetFromAlpha(0.2)
	anim:SetToAlpha(1)
	anim:SetDuration(1)
	ag:Play()
	tex:SetAlpha(0.9)
	fs:SetAlpha(0.9)
	eq(tex:GetAlpha(), 0.4, "a texture's drawn alpha is held while the frame's Alpha animation plays")
	eq(H.alphaAsked(tex), 0.9, "H.alphaAsked records the asked 0.9")
	eq(fs:GetAlpha(), 0.9, "a font string's alpha is taken under the animation")
	ag:Stop()
	tex:SetAlpha(0.9)
	eq(tex:GetAlpha(), 0.9, "the texture's alpha applies once the animation stops")
	w.alphaKept = nil
	T.clean(w)
end)

-- Kept from previous rank #10: :SetVertexColor (tests/harness.lua; Blizzard_APIDocumentationGenerated/SimpleRegionAPIDocumentation.lua:191;
--    Blizzard_SharedXML/NineSlice.lua:323; Wuber/Theme/Tokens.lua)
test("fakepins2 b20 :SetVertexColor [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleRegionAPIDocumentation.lua:191]: LayeredRegion inheritance, default alpha 1, held vertex alpha under playing Alpha animation, and arg validation", function()
	local w, _, env = bare()
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	eq(f.SetVertexColor, nil, "plain Frame has no SetVertexColor (LayeredRegion only)")

	local tex = f:CreateTexture(nil, "ARTWORK")
	local line = f:CreateLine(nil, "ARTWORK")
	local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	ok(type(tex.SetVertexColor) == "function" and type(line.SetVertexColor) == "function" and type(fs.SetVertexColor) == "function",
		"Texture, Line, and FontString inherit Layered:SetVertexColor")

	-- Default vertex color is (1, 1, 1, 1); 3-arg call defaults nilable alpha to 1
	local r0, g0, b0, a0 = tex:GetVertexColor()
	eq(r0 .. "," .. g0 .. "," .. b0 .. "," .. a0, "1,1,1,1", "initial GetVertexColor is 1,1,1,1")
	eq(select("#", tex:SetVertexColor(0.25, 0.5, 0.75)), 0, "SetVertexColor returns zero values")
	local r1, g1, b1, a1 = tex:GetVertexColor()
	eq(r1 .. "," .. g1 .. "," .. b1 .. "," .. a1, "0.25,0.5,0.75,1", "omitted alpha defaults to 1")

	tex:SetVertexColor(0.25, 0.5, 0.75, 0.4)
	local _, _, _, a2 = tex:GetVertexColor()
	eq(a2, 0.4, "explicit 4th alpha argument stored")

	-- Under a playing Alpha animation on an ancestor frame, RGB updates immediately while vertex alpha is held
	local ag = f:CreateAnimationGroup()
	local anim = ag:CreateAnimation("Alpha")
	anim:SetFromAlpha(0.2)
	anim:SetToAlpha(1)
	anim:SetDuration(1)
	ag:Play()
	tex:SetVertexColor(0.8, 0.2, 0.1, 0.9)
	local rh, gh, bh, ah = tex:GetVertexColor()
	local _, _, _, askedA = H.vertexAsked(tex)
	eq(rh .. "," .. gh .. "," .. bh, "0.8,0.2,0.1", "RGB updates under playing Alpha animation")
	eq(ah, 0.4, "drawn vertex alpha is held while ancestor Alpha animation plays")
	eq(askedA, 0.9, "H.vertexAsked records requested alpha 0.9")

	ag:Stop()
	tex:SetVertexColor(0.8, 0.2, 0.1, 0.9)
	local _, _, _, afterStop = tex:GetVertexColor()
	eq(afterStop, 0.9, "vertex alpha applies once Alpha animation stops")

	local okBadRgb = pcall(function() tex:SetVertexColor(0.5, 0.5) end)
	local okBadAlpha = pcall(function() tex:SetVertexColor(0.5, 0.5, 0.5, "1") end)
	eq(okBadRgb, false, "SetVertexColor rejects missing B component")
	eq(okBadAlpha, false, "SetVertexColor rejects string alpha")
	w.alphaKept = nil
	T.clean(w)
end)

-- :SetHeight (tests/harness.lua; Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:124;
--     Blizzard_SharedXML/PixelUtil.lua:44; Wuber/Theme/Tokens.lua)
-- (out of the first ten since 3.0.0: its test stays)
test("fakepins2 b20 :SetHeight [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua:124]: OnSizeChanged default width, wrapped FontString height-cap truncation, vertical anchor span override, and combat lockdown", function()
	local w, c, env = bare()
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	f:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 20, -20)
	local seen = {}
	f:SetScript("OnSizeChanged", function(_, nw, nh) seen[#seen + 1] = nw .. "x" .. nh end)

	eq(select("#", f:SetHeight(64)), 0, "SetHeight returns zero values")
	eq(f:GetHeight(), 64, "GetHeight updated")
	eq(#seen, 1, "SetHeight fires OnSizeChanged once")
	eq(seen[1], "0x64", "unset width is reported as 0 in OnSizeChanged")
	f:SetHeight(64)
	eq(#seen, 1, "repeating identical SetHeight fires no OnSizeChanged")

	-- Wrapped FontString fixed height acts as a line cap via H.textTall (tests/harness.lua, 1652-1658)
	local fs = f:CreateFontString(nil, "OVERLAY")
	fs:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
	fs:SetWordWrap(true)
	fs:SetWidth(60)
	fs:SetText("Summon ready in Orgrimmar Valley of Strength right now")
	fs:SetHeight(12)
	eq(fs:IsTruncated(), true, "1-line SetHeight cap truncates multi-line wrapped FontString")
	fs:SetHeight(80)
	eq(fs:IsTruncated(), false, "taller SetHeight removes vertical line-cap truncation")

	-- Vertical two-anchor span overrides SetHeight until cleared
	f:SetPoint("BOTTOMLEFT", env.UIParent, "TOPLEFT", 20, -170)
	eq(f:GetHeight(), 150, "TOPLEFT+BOTTOMLEFT vertical span overrides SetHeight")
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 20, -20)
	eq(f:GetHeight(), 64, "stored SetHeight resumes when vertical span is cleared")

	local okBad = pcall(function() f:SetHeight("64") end)
	eq(okBad, false, "SetHeight rejects string height")

	local sec = env.CreateFrame("Button", "WuberPin2SecHeight", env.UIParent, "SecureActionButtonTemplate")
	sec:SetHeight(28)
	w:enterCombat(c)
	sec:SetHeight(56)
	eq(sec:GetHeight(), 28, "blocked SetHeight in combat preserves old height")
	eq(#w.violations, 1, "blocked SetHeight records combat violation")
	w.violations = {}
	T.clean(w)
end)

-- Gate / index test: programmatically ranks all Wuber client/widget APIs (from both tests/fixtures/client/api/*.lua
-- and a live token scan of Wuber/Wuber.toc), filters out APIs already pinned in tests/fakegame/google_b2_assumptions_test.lua
-- or tests/rec/real_*_test.lua, and verifies all 10 PINS entries, test names, and source citations.
test("fakepins2 b20 gate [tests/harness.lua | Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:4]: programmatic top-10 unpinned API ranking and citation index", function()
	local root = T.dir .. "/.."
	local S = assert(dofile(T.dir .. "/surface/apisurface.lua"))

	local KW, STDLIB = {}, {}
	for w in ("and break do else elseif end false for function if in local nil not or repeat return then true until while"):gmatch("%a+") do
		KW[w] = true
	end
	for w in ([[strsplit strjoin strtrim strlen strsub strupper strlower strfind strmatch strrep strbyte strchar strrev strconcat strlenutf8
		strcmputf8i format gsub gmatch tinsert tremove wipe tContains tIndexOf foreach foreachi getn sort max min floor ceil abs sqrt random
		mod fmod difftime loadstring loadfile dofile setfenv getfenv xpcall pcall tostringall tonumber tostring ipairs pairs next unpack
		select type rawget rawset rawequal assert error print setmetatable getmetatable collectgarbage gcinfo require module newproxy
		load string table math os io coroutine bit byte find match sub lower upper len rep reverse]]):gmatch("%S+") do
		STDLIB[w] = true
	end
	local WUBER_NS = { W = true, UI = true, DR = true, D = true, T = true, FX = true, A = true, Mod = true }

	local function readAll(path)
		local fh = assert(io.open(path, "rb"), "missing file: " .. path)
		local s = fh:read("*a")
		fh:close()
		return s
	end

	local function lex(src)
		local ty, va, n = {}, {}, 0
		local pos, len = 1, #src
		local find, sub, byte = string.find, string.sub, string.byte
		if sub(src, 1, 2) == "#!" then pos = find(src, "\n", 1, true) or len end
		while pos <= len do
			local s, e = find(src, "^[ \t\r\n]+", pos)
			if s then pos = e + 1 end
			if pos > len then break end
			local ch = sub(src, pos, pos)
			if ch == "-" and sub(src, pos + 1, pos + 1) == "-" then
				local eqs = src:match("^%[(=*)%[", pos + 2)
				if eqs then
					local _, ce = find(src, "]" .. eqs .. "]", pos + 4 + #eqs, true)
					pos = (ce or len) + 1
				else
					pos = find(src, "\n", pos, true) or (len + 1)
				end
			else
				local b = byte(ch)
				n = n + 1
				if (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b == 95 then
					local _, ne = find(src, "^[%w_]*", pos + 1)
					local w = sub(src, pos, ne)
					ty[n] = KW[w] and "k" or "n"
					va[n] = w
					pos = ne + 1
				elseif (b >= 48 and b <= 57) or (ch == "." and find(src, "^%d", pos + 1)) then
					local _, ne = find(src, "^0[xX]%x*", pos)
					if not ne then
						_, ne = find(src, "^%d*%.?%d*", pos)
						local _, ee = find(src, "^[eE][+-]?%d+", ne + 1)
						if ee then ne = ee end
					end
					ty[n], va[n], pos = "d", sub(src, pos, ne), ne + 1
				elseif ch == '"' or ch == "'" then
					local p = pos + 1
					while true do
						local q = find(src, "[\\\n" .. ch .. "]", p)
						if not q then p = len + 1 break end
						if sub(src, q, q) == "\\" then p = q + 2 else p = q break end
					end
					ty[n], va[n], pos = "s", sub(src, pos + 1, p - 1), p + 1
				elseif ch == "[" and find(src, "^%[=*%[", pos) then
					local eqs = src:match("^%[(=*)%[", pos)
					local close = "]" .. eqs .. "]"
					local _, ce = find(src, close, pos + 2 + #eqs, true)
					ce = ce or len
					ty[n], va[n], pos = "s", sub(src, pos + 2 + #eqs, ce - #close), ce + 1
				else
					local op = sub(src, pos, pos + 2)
					if op == "..." then pos = pos + 3
					else
						op = sub(src, pos, pos + 1)
						if op == ".." or op == "==" or op == "~=" or op == "<=" or op == ">=" then pos = pos + 2
						else op = ch pos = pos + 1 end
					end
					ty[n], va[n] = "o", op
				end
			end
		end
		return ty, va, n
	end

	-- 1. Load all client API ledger rows
	local ledgerRows, byName = {}, {}
	for _, fam in ipairs({ "chat", "frames", "units", "world" }) do
		local list = assert(loadfile(T.dir .. "/fixtures/client/api/" .. fam .. ".lua"))()
		for _, r in ipairs(list) do
			ledgerRows[#ledgerRows + 1] = r
			byName[r.name] = r
		end
	end
	ok(#ledgerRows >= 250, "loaded client API ledgers: " .. #ledgerRows)

	-- 2. Scan Wuber/Wuber.toc live for call counts
	local tocList, parsed, wuberMethodDefs, wuberGlobalDefs = {}, {}, {}, {}
	for l in readAll(root .. "/Wuber/Wuber.toc"):gmatch("[^\r\n]+") do
		l = l:gsub("^%s+", ""):gsub("%s+$", "")
		if l ~= "" and l:sub(1, 1) ~= "#" and l:lower():find("%.lua$") then
			tocList[#tocList + 1] = "Wuber/" .. l:gsub("\\", "/")
		end
	end
	for _, rel in ipairs(tocList) do
		local ty, va, n = lex(readAll(root .. "/" .. rel))
		parsed[#parsed + 1] = { rel = rel, ty = ty, va = va, n = n }
		for i = 1, n do
			if ty[i] == "k" and va[i] == "function" and ty[i + 1] == "n" then
				local q, last, chain = i + 1, va[i + 1], 1
				while (va[q + 1] == "." or va[q + 1] == ":") and ty[q + 2] == "n" do
					q = q + 2
					last = va[q]
					chain = chain + 1
				end
				if chain > 1 then wuberMethodDefs[last] = true
				elseif va[i - 1] ~= "local" then wuberGlobalDefs[last] = true end
			end
		end
	end
	local function isClientMethod(v)
		if STDLIB[v] or v:find("^On[A-Z]") then return false end
		if S.methods[v] then
			if wuberMethodDefs[v] and (v == "IsPaused" or v == "GetView" or v == "RegisterCallback") then return false end
			return true
		end
		return S.called.m[v] and not wuberMethodDefs[v]
	end
	local function isClientNs(ns, fn)
		local full = ns .. "." .. fn
		return (S.ns[ns] and S.ns[ns][fn]) or S.called.n[full] or S.curated[full]
	end
	local function isClientGlobal(v)
		if STDLIB[v] or wuberGlobalDefs[v] then return false end
		return S.globals[v] or S.curated[v] or S.blizz[v] or S.called.g[v]
	end
	local liveCalls = {}
	local function bump(k) liveCalls[k] = (liveCalls[k] or 0) + 1 end
	for _, F in ipairs(parsed) do
		local ty, va, n = F.ty, F.va, F.n
		local locals, nsInFile, nsAlias = {}, {}, {}
		for i = 1, n do
			local t, v = ty[i], va[i]
			if t == "k" and v == "local" then
				if ty[i + 1] == "k" and va[i + 1] == "function" and ty[i + 2] == "n" then locals[va[i + 2]] = true
				elseif ty[i + 1] == "n" then
					local j = i + 1
					while ty[j] == "n" do
						locals[va[j]] = true
						if va[j + 1] == "," then j = j + 2 else break end
					end
				end
			elseif t == "k" and v == "function" then
				local j = i + 1
				while ty[j] == "n" or va[j] == "." or va[j] == ":" do j = j + 1 end
				if va[j] == "(" then
					j = j + 1
					while j <= n and va[j] ~= ")" do
						if ty[j] == "n" then locals[va[j]] = true end
						j = j + 1
					end
				end
			elseif t == "k" and v == "for" then
				local j = i + 1
				while j <= n and va[j] ~= "=" and va[j] ~= "in" do
					if ty[j] == "n" then locals[va[j]] = true end
					j = j + 1
				end
			elseif t == "n" and v:find("^C_") then
				nsInFile[v] = true
				if va[i - 1] == "=" and ty[i - 2] == "n" and not (va[i + 1] == "." or va[i + 1] == ":") then nsAlias[va[i - 2]] = v end
			elseif t == "s" and v:find("^C_[A-Za-z0-9_]+$") and S.ns[v] then
				nsInFile[v] = true
			end
		end
		if F.rel == "Wuber/Net/Community.lua" then nsAlias["CX"] = "C_Club" end
		for i = 1, n do
			local t, v = ty[i], va[i]
			if t == "n" then
				local pv, nx, nt = va[i - 1], va[i + 1], ty[i + 1]
				local isCallOpen = (nx == "(" and nt == "o") or nt == "s" or (nx == "{" and nt == "o")
				if pv == "function" then
				elseif pv == ":" and ty[i - 1] == "o" then
					if isCallOpen and isClientMethod(v) then bump(":" .. v) end
				elseif pv == "." and ty[i - 1] == "o" then
					local owner = ty[i - 2] == "n" and va[i - 2] or nil
					if owner and owner:find("^C_") then
						if isClientNs(owner, v) then bump(owner .. "." .. v) end
					elseif owner and nsAlias[owner] then
						if isClientNs(nsAlias[owner], v) then bump(nsAlias[owner] .. "." .. v) end
					elseif not (owner and (WUBER_NS[owner] or owner:find("Mod$"))) then
						for ns in pairs(nsInFile) do if isClientNs(ns, v) then bump(ns .. "." .. v) end end
						local j = i - 1
						while j > 2 and va[j] == "." and ty[j - 1] == "n" do j = j - 2 end
						if va[j] == "(" and va[j - 1] == "pcall" and owner ~= "api" and isClientMethod(v) then bump(":" .. v)
						elseif v == "AddMessage" then bump("AddMessage") end
					end
				elseif not (pv == "." or pv == ":") then
					if not locals[v] and isClientGlobal(v) and not (nx == "=" and nt == "o") then bump(v) end
				end
			elseif t == "s" then
				if va[i - 1] == "," and ty[i - 2] == "n" and va[i - 2] == "_G" and va[i - 3] == "(" and va[i - 4] == "rawget" then
					if isClientGlobal(v) then bump(v) end
				elseif va[i - 1] == "(" and ty[i - 2] == "n" and (va[i - 2] == "call" or va[i - 2] == "api") and va[i - 3] == "." and va[i - 4] == "CX" then
					if isClientNs("C_Club", v) then bump("C_Club." .. v) end
				elseif va[i - 1] == "," and (va[i + 1] == "," or va[i + 1] == ")") then
					local j = i - 2
					while j > 1 and j > i - 10 do
						if va[j] == "(" and ty[j - 1] == "n" and (va[j - 1] == "call" or va[j - 1] == "ask" or va[j - 1] == "Try" or va[j - 1] == "callm" or va[j - 1] == "askm") then
							if isClientMethod(v) then bump(":" .. v) end
							break
						end
						j = j - 1
					end
				end
			end
		end
	end

	-- 3. Filter out APIs already pinned in google_b2_assumptions_test.lua or tests/rec/real_*_test.lua
	local priorSources = { T.dir .. "/fakegame/google_b2_assumptions_test.lua" }
	for _, p in ipairs(H.listFiles(T.dir .. "/rec", "lua")) do
		if p:match("/real_[%w_]+_test%.lua$") or p:match("\\real_[%w_]+_test%.lua$") then
			priorSources[#priorSources + 1] = p
		end
	end
	ok(#priorSources >= 13, "found google_b2_assumptions_test.lua and real_*_test.lua files: " .. #priorSources)

	local priorTitles = {}
	for _, p in ipairs(priorSources) do
		for title in readAll(p):gmatch('test%(%s*"([^"]+)"') do
			priorTitles[#priorTitles + 1] = title
		end
	end
	local function isAlreadyPinned(apiName)
		local leaf = apiName:gsub("^:", ""):match("([^.]+)$")
		for _, title in ipairs(priorTitles) do
			if title:find("%f[%w_]" .. leaf .. "%f[^%w_]") then return true end
		end
		return false
	end
	eq(isAlreadyPinned("CreateFrame"), true, "CreateFrame is filtered out as already pinned in google_b2_assumptions_test.lua")

	local unpinnedByLedger, unpinnedByLive = {}, {}
	for _, r in ipairs(ledgerRows) do
		if not isAlreadyPinned(r.name) then
			unpinnedByLedger[#unpinnedByLedger + 1] = r
			unpinnedByLive[#unpinnedByLive + 1] = r
		end
	end
	table.sort(unpinnedByLedger, function(a, b)
		if a.calls ~= b.calls then return a.calls > b.calls end
		local la, lb = liveCalls[a.name] or 0, liveCalls[b.name] or 0
		if la ~= lb then return la > lb end
		return a.name < b.name
	end)
	table.sort(unpinnedByLive, function(a, b)
		local la, lb = liveCalls[a.name] or 0, liveCalls[b.name] or 0
		if la ~= lb then return la > lb end
		if a.calls ~= b.calls then return a.calls > b.calls end
		return a.name < b.name
	end)

	-- 4. Verify PINS matches exact top-10 unpinned APIs by both ledger and live scan, with valid citations
	eq(#PINS, 10, "PINS index has exactly 10 entries")
	local seenApi, seenTest = {}, {}
	for i, row in ipairs(PINS) do
		eq(row.rank, i, "rank index " .. i)
		eq(row.api, unpinnedByLedger[i].name, "top-10 ledger rank #" .. i)
		eq(row.api, unpinnedByLive[i].name, "top-10 live Wuber scan rank #" .. i)
		eq(row.ledgerCalls, byName[row.api].calls, row.api .. " ledger call count")
		ok((liveCalls[row.api] or 0) >= 150, row.api .. " live Wuber calls >= 150, got " .. tostring(liveCalls[row.api]))
		ok(not seenApi[row.api], "unique API " .. row.api)
		seenApi[row.api] = true

		ok(type(row.test) == "string" and row.test:find("^fakepins2 b20 ") ~= nil, row.api .. " test prefix")
		ok(not seenTest[row.test], "unique test name " .. row.test)
		seenTest[row.test] = true
		ok(registered[row.test] == true, row.api .. " test registered: " .. row.test)
		ok(row.test:find(row.harness, 1, true) ~= nil, row.api .. " test name cites " .. row.harness)
		ok(row.test:find(row.blizzDoc, 1, true) ~= nil, row.api .. " test name cites " .. row.blizzDoc)

		-- (anchors) a citation names its line by the statement text, never a line number (tests/lib/srctext.lua)
		local hLn, hErr = SRC.find(row.harness, row.harnessToken)
		ok(hLn ~= nil, row.api .. " harness citation valid: " .. tostring(hErr))

		local wLn, wLine = SRC.find(row.wuberFirst, row.wuberText, row.wuberAfter)
		local bareMethod = row.api:gsub("^:", "")
		ok(wLn ~= nil, row.api .. " Wuber first-call citation valid: " .. tostring(wLine))
		ok(wLn and wLine:find(bareMethod, 1, true) ~= nil,
			row.api .. " Wuber line mismatch at " .. row.wuberFirst .. ": " .. tostring(wLine))

		for _, bspec in ipairs({ row.blizzDoc, row.blizzUI }) do
			local blizzLn = bspec:match("^Blizzard_[%w_]+/[%w_./%-]+%.lua:(%d+)$")
			ok(blizzLn ~= nil and tonumber(blizzLn) >= 1, row.api .. " valid Blizzard UI 1.60.1.71037 citation: " .. tostring(bspec))
		end
		ok(type(row.fakeGap) == "string" and row.fakeGap:find("^FAKE%-GAPS") ~= nil, row.api .. " FAKE-GAPS cross-check note")
	end

	-- 5. Verify every test file in tests/fakepins2/ uses "fakepins2 b20 ", cites harness + Blizzard source, and has no drive paths
	local ownFiles = H.listFiles(T.dir .. "/fakepins2", "lua")
	ok(#ownFiles >= 1, "tests/fakepins2/ contains test file(s)")
	for _, fpath in ipairs(ownFiles) do
		local fname = fpath:match("([^/\\]+)$")
		ok(fname:match("_test%.lua$") ~= nil, "only *_test.lua files in tests/fakepins2/: " .. fname)
		local raw = readAll(fpath)
		ok(not raw:find("(%a):[/\\]"), "no drive path in " .. fname)
		ok(not raw:find("Player%-%d+%-%x%x%x%x%x%x"), "no real Player GUID in " .. fname)
		for tname in raw:gmatch('\ntest%(%s*"([^"]+)"') do
			ok(tname:find("^fakepins2 b20 ") ~= nil, "test prefix in " .. fname .. ": " .. tname)
			local hspec = tname:match("(tests/harness%.lua)")
			local bspec = tname:match("(Blizzard_[%w_]+/[%w_./%-]+%.lua:%d+)")
			ok(hspec ~= nil and SRC.lines(hspec) ~= nil, "the test name cites tests/harness.lua: " .. tname)
			ok(bspec ~= nil, "valid Blizzard_.../....lua:<line> in test name: " .. tname)
		end
	end
end)
