-- The fake game keeps some answers instead of working them out each time (tests/harness.lua, "(speed)"): places and scales, which class
-- has a method, the API's names, which frames hear an event, the text of the addon's files, and frames in which nothing runs are only
-- counted. A kept answer that has gone old would let a real fault through every other test, so each test here asks first, changes what
-- the answer rests on, and asks again. The numbers are worked out by hand; nothing here reads how the answers are kept.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state

local function bare(name, opts)
	local w = T.newWorld()
	opts = opts or {}
	opts.spot, opts.class, opts.addons, opts.allowMissing = "Orgrimmar", "MAGE", {}, true
	local c = w:addClient(name or "Anita Lift", opts)
	return w, c, c.env
end
local function near(got, want, what) ok(type(got) == "number" and math.abs(got - want) < 1e-6, what .. ": expected " .. want .. ", got " .. tostring(got)) end
local function box(env, parent, l, b, wd, ht)
	local f = env.CreateFrame("Frame", nil, parent or env.UIParent)
	f:SetSize(wd, ht)
	f:SetPoint("BOTTOMLEFT", parent or env.UIParent, "BOTTOMLEFT", l, b)
	return f
end
local function at(f, l, b, wd, ht, what)
	local gl, gb, gw, gh = f:GetRect()
	near(gl, l, what .. ": left") near(gb, b, what .. ": bottom") near(gw, wd, what .. ": width") near(gh, ht, what .. ": height")
end

test("kept answers: a frame's place follows its parent, its anchors and theirs, however often it was asked before", function()
	local w, _, env = bare()
	local top = box(env, nil, 100, 100, 400, 300)
	local mid = box(env, top, 10, 20, 200, 100)
	local leaf = box(env, mid, 5, 5, 50, 20)
	local far = env.CreateFrame("Frame", nil, env.UIParent) -- hangs on leaf, not under it
	far:SetSize(10, 10)
	far:SetPoint("LEFT", leaf, "RIGHT", 7, 0)
	at(leaf, 115, 125, 50, 20, "at first") at(far, 172, 130, 10, 10, "the frame that hangs on it")
	top:ClearAllPoints()
	eq(leaf:GetLeft(), nil, "the parent has no place: neither has the leaf")
	eq(far:IsRectValid(), false, "nor what hangs on the leaf")
	top:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 300, 200)
	at(leaf, 315, 225, 50, 20, "the grandparent moved") at(far, 372, 230, 10, 10, "and what hangs on the leaf")
	top:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 301, 200) -- the same point again, one pixel on
	at(far, 373, 230, 10, 10, "one pixel on")
	leaf:SetWidth(60) at(far, 383, 230, 10, 10, "the leaf is wider")
	leaf:SetHeight(40) at(far, 383, 240, 10, 10, "and taller")
	leaf:SetPoint("TOPRIGHT", mid, "TOPRIGHT", -5, -5) -- now stretched between two corners
	at(leaf, 316, 225, 190, 90, "stretched") near(leaf:GetWidth(), 190, "its width") at(far, 513, 265, 10, 10, "what hangs on it")
	mid:SetSize(100, 60)
	at(leaf, 316, 225, 90, 50, "the middle frame is smaller") at(far, 413, 245, 10, 10, "what hangs on it")
	leaf:SetAllPoints(top)
	at(leaf, 301, 200, 400, 300, "on the grandparent") at(far, 708, 345, 10, 10, "what hangs on it")
	T.clean(w)
end)

test("kept answers: scale, a new parent and hiding change what a frame says at once", function()
	local w, _, env = bare()
	local a, b = box(env, nil, 0, 0, 400, 400), box(env, nil, 500, 100, 400, 400)
	local mid = box(env, a, 100, 100, 100, 100)
	local leaf = box(env, mid, 10, 10, 20, 20)
	local base = env.UIParent:GetEffectiveScale()
	at(leaf, 110, 110, 20, 20, "at first") near(leaf:GetEffectiveScale(), base, "its scale")
	a:SetScale(2) -- the leaf's own units are now twice as big
	near(leaf:GetEffectiveScale(), 2 * base, "the grandparent twice as big")
	at(leaf, 110, 110, 20, 20, "in its own units nothing moved") near(select(1, leaf:GetScaledRect()), 220 * base, "on the screen it did")
	mid:SetScale(0.5)
	near(leaf:GetEffectiveScale(), base, "half of twice") near(select(3, leaf:GetScaledRect()), 20 * base, "its width on the screen")
	eq(leaf:IsVisible(), true, "seen")
	a:Hide() eq(leaf:IsVisible(), false, "the grandparent is hidden") at(leaf, leaf:GetLeft(), leaf:GetBottom(), 20, 20, "a hidden frame still has a place")
	mid:SetParent(b) -- its point still names a
	eq(leaf:IsVisible(), true, "a new parent that is shown") near(leaf:GetEffectiveScale(), 0.5 * base, "without the old one's scale")
	mid:ClearAllPoints() mid:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
	near(select(1, leaf:GetScaledRect()), 505 * base, "and at the new parent's place")
	b:SetAlpha(0.5) near(leaf:GetEffectiveAlpha(), 0.5, "the new parent's alpha")
	T.clean(w)
end)

test("kept answers: UIParent moved, resized or scaled moves everything on it", function()
	local w, c, env = bare()
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	f:SetSize(100, 100) f:SetPoint("TOPRIGHT")
	local u = S[env.UIParent]
	local ow, oh = u.w, u.h
	at(f, ow - 100, oh - 100, 100, 100, "at first")
	u.w, u.h = ow + 50, oh + 30 -- (as the tests set it: the state itself)
	at(f, ow - 50, oh - 70, 100, 100, "a bigger screen")
	u.ox, u.oy = 40, 0
	near(select(1, f:GetScaledRect()), 40 + (ow - 50) * env.UIParent:GetEffectiveScale(), "UIParent moved off the corner")
	local was = f:GetEffectiveScale()
	u.scale = (u.scale or 1) * 2
	near(f:GetEffectiveScale(), was * 2, "UIParent's scale")
	u.scale, u.w, u.h, u.ox, u.oy = u.scale / 2, ow, oh, nil, nil
	at(f, ow - 100, oh - 100, 100, 100, "back")
	eq(#w.errors, 0, "no error") T.clean(w)
end)

test("kept answers: a text's size follows its words, its font and its wrap, and so does what hangs on it", function()
	local w, _, env = bare()
	local f = box(env, nil, 100, 100, 400, 100)
	local fs = f:CreateFontString(nil, "OVERLAY")
	fs:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
	fs:SetPoint("LEFT", f, "LEFT", 0, 0)
	local mark = f:CreateTexture(nil, "ARTWORK")
	mark:SetSize(4, 4) mark:SetPoint("LEFT", fs, "RIGHT", 0, 0)
	fs:SetText("abcd")
	local one = mark:GetLeft() - 100
	ok(one > 0, "the mark stands after the words (" .. one .. ")")
	fs:SetText("abcdabcd") near(mark:GetLeft() - 100, one * 2, "twice the words")
	fs:SetFont("Fonts\\FRIZQT__.TTF", 20, "") near(mark:GetLeft() - 100, one * 4, "a font twice as big")
	fs:SetTextHeight(10) near(mark:GetLeft() - 100, one * 2, "and back")
	fs:SetFormattedText("%s", "ab") near(mark:GetLeft() - 100, one / 2, "formatted words")
	fs:SetText(nil) near(mark:GetLeft() - 100, 0, "no words")
	fs:SetText("abcd") fs:SetWidth(200) near(mark:GetLeft() - 100, 200, "a set width")
	fs:SetWidth(30) near(mark:GetLeft() - 100, 30, "and another")
	-- a button's own text
	local b = env.CreateFrame("Button", nil, f)
	local small = env.CreateFont("KeptAnswersSmall")
	small:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
	b:SetSize(80, 20) b:SetPoint("CENTER") b:SetNormalFontObject(small) b:SetText("abcd")
	local t = b:GetFontString()
	t:ClearAllPoints() t:SetPoint("LEFT", f, "LEFT", 0, 0)
	local after = f:CreateTexture() after:SetSize(4, 4) after:SetPoint("LEFT", t, "RIGHT", 0, 0)
	local font = env.CreateFont("KeptAnswersFont")
	font:SetFont("Fonts\\FRIZQT__.TTF", 40, "")
	near(after:GetLeft() - 100, one, "the mark after a button's text")
	b:SetNormalFontObject(font)
	near(after:GetLeft() - 100, one * 4, "after SetNormalFontObject") near(after:GetLeft(), t:GetRight(), "and it still touches the text")
	T.clean(w)
end)

test("kept answers: a tooltip's lines and a scrolled list", function()
	local w, _, env = bare()
	local tip = env.GameTooltip
	tip:SetOwner(env.UIParent, "ANCHOR_NONE")
	tip:SetText("abcd") tip:Show()
	local line = env.GameTooltipTextLeft1
	if line then
		local mark = env.UIParent:CreateTexture() mark:SetSize(4, 4)
		line:ClearAllPoints() line:SetPoint("LEFT", env.UIParent, "LEFT", 0, 0) mark:SetPoint("LEFT", line, "RIGHT", 0, 0)
		local one = mark:GetLeft()
		tip:SetText("abcdabcd") near(mark:GetLeft(), one * 2, "twice the words in the first line")
	end
	local view = env.CreateFrame("ScrollFrame", nil, env.UIParent)
	view:SetSize(200, 100) view:SetPoint("BOTTOMLEFT", 300, 300)
	local child = env.CreateFrame("Frame") child:SetSize(200, 500) view:SetScrollChild(child)
	local row = env.CreateFrame("Button", nil, child) row:SetSize(200, 50) row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -100)
	near(row:GetTop(), 300, "the third row")
	view:SetVerticalScroll(60) near(row:GetTop(), 360, "scrolled") view:SetVerticalScroll(100) near(row:GetTop(), 400, "scrolled on")
	view:SetHorizontalScroll(30) near(row:GetLeft(), 270, "sideways")
	view:SetVerticalScroll(0) view:SetHorizontalScroll(0) near(row:GetTop(), 300, "back") near(row:GetLeft(), 300, "back")
	local other = env.CreateFrame("Frame") other:SetSize(200, 200) view:SetScrollChild(other)
	other:SetPoint("BOTTOMLEFT", 0, 0) near(other:GetTop(), 400, "another child takes the place")
	T.clean(w)
end)

test("kept answers: a chain deeper than the game follows has no place, also when its middle was asked first", function()
	local w, _, env = bare()
	local chain = { box(env, nil, 0, 0, 10, 10) }
	for i = 2, 70 do
		chain[i] = env.CreateFrame("Frame", nil, env.UIParent)
		chain[i]:SetSize(10, 10) chain[i]:SetPoint("LEFT", chain[i - 1], "RIGHT", 0, 0)
	end
	near(chain[40]:GetLeft(), 390, "the 40th") near(chain[59]:GetLeft(), 580, "the 59th")
	eq(chain[60]:GetLeft(), nil, "the 60th") eq(chain[70]:GetLeft(), nil, "the last")
	near(chain[59]:GetLeft(), 580, "the 59th again")
	T.clean(w)
end)

test("kept answers: a fade under way is seen frame by frame, on the frame and on what is in it", function()
	local w, _, env = bare()
	local f = box(env, nil, 0, 0, 100, 100)
	local leaf = box(env, f, 0, 0, 10, 10)
	near(leaf:GetEffectiveAlpha(), 1, "before")
	local g = f:CreateAnimationGroup()
	local a = g:CreateAnimation("Alpha") a:SetFromAlpha(0) a:SetToAlpha(1) a:SetDuration(1)
	if g.SetToFinalAlpha then g:SetToFinalAlpha(true) end
	local done = 0
	g:SetScript("OnFinished", function() done = done + 1 f:SetAlpha(0.25) end)
	w:advance(3) -- (idle)
	g:Play()
	eq(g:IsPlaying(), true, "it plays") w:advance(0.5) eq(done, 0, "half way")
	w:advance(0.6) eq(done, 1, "it ended in time") eq(g:IsPlaying(), false, "and stands still")
	near(leaf:GetEffectiveAlpha(), 0.25, "what its end set")
	w:advance(100) eq(done, 1, "once")
	g:Play() w:advance(1.1) eq(done, 2, "and it plays again after a long wait")
	T.clean(w)
end)

test("kept answers: a global replaced, hooked or broken after its first use is the new one at once", function()
	local w, c, env = bare()
	local level = env.UnitLevel("player")
	eq(env.UnitLevel("player"), level, "asked twice")
	local calls = 0
	env.hooksecurefunc("UnitLevel", function() calls = calls + 1 end)
	eq(env.UnitLevel("player"), level, "the hooked one answers the same") eq(calls, 1, "and the hook ran")
	env.hooksecurefunc("UnitLevel", function() calls = calls + 10 end)
	env.UnitLevel("player") eq(calls, 12, "a second hook runs too")
	local was = c.api.UnitLevel
	c.api.UnitLevel = function() return 7 end
	eq(env.UnitLevel("player"), 7, "replaced in the API")
	c.api.UnitLevel = was
	eq(env.UnitLevel("player"), level, "put back")
	c:probeFail("UnitLevel", "nil") eq(env.UnitLevel("player"), nil, "broken: nil")
	c:probeFail("UnitLevel", "missing") eq(env.UnitLevel, nil, "missing")
	c:probeFail("UnitLevel") eq(env.UnitLevel("player"), level, "whole again")
	env.UnitLevel = function() return 9 end
	eq(env.UnitLevel("player"), 9, "an addon's own global of that name")
	env.UnitLevel = nil
	eq(env.UnitLevel("player"), level, "and the game's again when it is gone")
	eq(env.KeptAnswersNew, nil, "a name nobody has") c.api.KeptAnswersNew = 5 eq(env.KeptAnswersNew, 5, "then the API has it")
	c.api.KeptAnswersNew = nil eq(env.KeptAnswersNew, nil, "and then not")
	-- a function in a namespace
	local map = env.C_Map.GetBestMapForUnit
	env.C_Map.GetBestMapForUnit("player")
	local n = 0
	env.hooksecurefunc(env.C_Map, "GetBestMapForUnit", function() n = n + 1 end)
	env.C_Map.GetBestMapForUnit("player") eq(n, 1, "a hooked C_ function")
	env.C_Map.GetBestMapForUnit = map env.C_Map.GetBestMapForUnit("player") eq(n, 1, "put back")
	w.missing = nil T.clean(w)
end)

test("kept answers: a name a test asked for first is still noted when the addon asks (the lists of the API Wuber uses rest on it)", function()
	local w, _, env = bare()
	local used = H.used.api
	local was = used.UnitLevel
	used.UnitLevel = nil
	env.UnitLevel("player") env.UnitLevel("player")
	eq(used.UnitLevel, nil, "a test's own question is not the addon's")
	local chunk = assert(loadstring("return UnitLevel('player')", "@" .. H.ADDONS.Wuber .. "/KeptAnswers.lua"))
	setfenv(chunk, env) chunk()
	local noted = used.UnitLevel
	used.UnitLevel = was or used.UnitLevel
	if was == nil then used.UnitLevel = nil end
	ok(noted ~= nil, "the addon's question is noted")
	T.clean(w)
end)

test("kept answers: two windows in one world each get their own", function()
	local w, a = bare("Anita Lift", { screenW = 1000, screenH = 700 })
	local b = w:addClient("Bob Stone", { spot = "Ratchet", class = "WARLOCK", addons = {}, allowMissing = true, screenW = 1600, screenH = 900, money = 5 })
	for _ = 1, 2 do
		eq(a.env.UnitName("player") ~= b.env.UnitName("player"), true, "two names")
		eq(select(2, a.env.UnitClass("player")), "MAGE", "her class") eq(select(2, b.env.UnitClass("player")), "WARLOCK", "his class")
		eq(b.env.GetMoney(), 5, "his money")
	end
	local fa, fb = a.env.CreateFrame("Frame"), b.env.CreateFrame("Frame")
	fa:SetPoint("BOTTOMLEFT", a.env.UIParent, "TOPRIGHT") fa:SetSize(1, 1) fb:SetPoint("BOTTOMLEFT", b.env.UIParent, "TOPRIGHT") fb:SetSize(1, 1)
	near(fa:GetLeft(), 1000, "her screen") near(fb:GetLeft(), 1600, "his screen")
	a.env.UIParent:SetSize(1200, 700)
	near(fa:GetLeft(), 1200, "hers is wider") near(fb:GetLeft(), 1600, "his is not")
	a.api.GetMoney = function() return 77 end
	eq(a.env.GetMoney(), 77, "hers replaced") eq(b.env.GetMoney(), 5, "his is not")
	local heard = {}
	for name, c in pairs({ a = a, b = b }) do
		local f = c.env.CreateFrame("Frame") f:RegisterEvent("PLAYER_MONEY") f:SetScript("OnEvent", function() heard[#heard + 1] = name end)
	end
	b:fire("PLAYER_MONEY") eq(table.concat(heard, " "), "b", "his event is his") a:fire("PLAYER_MONEY") eq(table.concat(heard, " "), "b a", "hers is hers")
	T.clean(w)
end)

test("kept answers: a method given to a class or a widget later is found at once, in the classes under it too", function()
	local w, _, env = bare()
	local f = box(env, nil, 0, 0, 10, 10)
	local t, b = f:CreateTexture(), env.CreateFrame("Button", nil, f)
	eq(t:GetObjectType(), "Texture", "asked") t:SetWidth(5) b:SetWidth(5) t:GetWidth() b:GetWidth()
	local C = H.classes
	local rwas = rawget(C.Region, "GetWidth")
	C.Region.GetWidth = function() return 11 end
	local r1, r2 = t:GetWidth(), b:GetWidth()
	C.Texture.GetWidth = function() return 22 end -- (stands before Region's, which was found a moment ago)
	local r3, r4 = t:GetWidth(), b:GetWidth()
	C.Texture.KeptAnswersNew = function() return 33 end
	local r5, r6 = t.KeptAnswersNew and t:KeptAnswersNew(), b.KeptAnswersNew
	C.Texture.GetWidth, C.Texture.KeptAnswersNew, C.Region.GetWidth = nil, nil, rwas
	eq(r1, 11, "the texture has the region's new one") eq(r2, 11, "the button too")
	eq(r3, 22, "the texture has its own now") eq(r4, 11, "the button does not")
	eq(r5, 33, "a method nobody had") eq(r6, nil, "and the button has not")
	eq(t:GetWidth(), 5, "put back: the texture") eq(b:GetWidth(), 5, "put back: the button")
	b.GetWidth = function() return 44 end eq(b:GetWidth(), 44, "the widget's own") b.GetWidth = nil eq(b:GetWidth(), 5, "and gone")
	H.unknown["Texture:KeptAnswersNew"], H.unknown["Button:KeptAnswersNew"] = nil, nil
	T.clean(w)
end)

test("kept answers: events reach the frames that ask for them now, in the order they were made", function()
	local w, c, env = bare()
	local log, f = {}, {}
	for i = 1, 5 do
		f[i] = env.CreateFrame("Frame")
		f[i]:SetScript("OnEvent", function() log[#log + 1] = i end)
	end
	local function heard() log = {} c:fire("PLAYER_MONEY") return table.concat(log, "") end
	eq(heard(), "", "nobody")
	f[4]:RegisterEvent("PLAYER_MONEY") eq(heard(), "4", "one")
	f[2]:RegisterEvent("PLAYER_MONEY") eq(heard(), "24", "an older frame that asked later comes first")
	f[5]:RegisterEvent("PLAYER_MONEY") f[1]:RegisterEvent("PLAYER_MONEY") f[1]:RegisterEvent("PLAYER_MONEY") eq(heard(), "1245", "each once")
	f[2]:UnregisterEvent("PLAYER_MONEY") eq(heard(), "145", "one left")
	f[4]:UnregisterAllEvents() eq(heard(), "15", "another left")
	f[1]:SetScript("OnEvent", function() log[#log + 1] = 1 f[5]:UnregisterEvent("PLAYER_MONEY") f[3]:RegisterEvent("PLAYER_MONEY") end)
	eq(heard(), "15", "a change during an event counts from the next one") eq(heard(), "13", "the next one")
	f[1]:SetScript("OnEvent", nil) eq(heard(), "3", "a frame without a script")
	T.clean(w)
end)

test("kept answers: after a long wait timers, OnUpdate and shown frames start on their moment", function()
	local w, _, env = bare()
	local step = w.frameStep
	local start, drawn, frame = env.GetTime(), w.drawn or 0, w.lastFrame
	local fired = {}
	env.C_Timer.After(1000.05, function() fired[#fired + 1] = env.GetTime() - start end)
	w:advance(2000)
	eq(#fired, 1, "the timer in the middle of the wait fired") near(fired[1], 1000.05, "at its time")
	near(env.GetTime() - start, 2000, "the clock is at the end") near(w.drawn - drawn, math.floor((w.time - frame) / step + 0.5), "every frame on the way was drawn")
	-- a frame that gets an OnUpdate from a timer, in the middle of a wait
	local f = env.CreateFrame("Frame")
	local n, sum = 0, 0
	local t0 = env.GetTime()
	env.C_Timer.After(50, function() f:SetScript("OnUpdate", function(_, dt) n, sum = n + 1, sum + dt end) end)
	env.C_Timer.After(60, function() f:Hide() end)
	env.C_Timer.After(70, function() f:Show() end)
	env.C_Timer.After(75, function() f:SetScript("OnUpdate", nil) end)
	w:advance(100)
	ok(math.abs(n - 15 / step) <= 2, "it ran in each frame it was shown, 15 s of them: " .. n) ok(math.abs(sum - 15) < 0.3, "and was told the time: " .. sum)
	near(env.GetTime() - t0, 100, "the clock")
	-- shown by a timer, inside a hidden parent that is shown later still
	local parent = env.CreateFrame("Frame") parent:Hide()
	local kid = env.CreateFrame("Frame", nil, parent)
	local first
	kid:SetScript("OnUpdate", function() first = first or env.GetTime() end)
	local t1 = env.GetTime()
	env.C_Timer.After(33.33, function() parent:Show() end)
	w:advance(50)
	ok(first and first - t1 >= 33.33 - 1e-6 and first - t1 <= 33.33 + 2 * step, "the first frame after it was shown: " .. tostring(first and first - t1))
	-- a ticker keeps its beat, and a timer set by a timer
	kid:SetScript("OnUpdate", nil)
	local beats, last = 0, nil
	local tick tick = env.C_Timer.NewTicker(7, function() beats = beats + 1 if beats == 3 then tick:Cancel() env.C_Timer.After(0.5, function() last = env.GetTime() end) end end)
	local t2 = env.GetTime()
	w:advance(500)
	eq(beats, 3, "three beats and no more") near(last - t2, 21.5, "the timer the last beat set")
	T.clean(w)
end)

test("kept answers: a test's own frame function sees every frame, and a changed step counts at once", function()
	local w, _, env = bare()
	w:advance(1)
	local n, real = 0, w.frame
	w.frame = function(self, dt) n = n + 1 real(self, dt) end -- (gives nothing back, as a test would write it)
	local step = w.frameStep
	w:advance(20)
	ok(math.abs(n - 20 / step) <= 1, "every frame of 20 s: " .. n)
	w.frame, n = nil, 0
	local f = env.CreateFrame("Frame") f:SetScript("OnUpdate", function() n = n + 1 end)
	env.C_Timer.After(10, function() w.frameStep = 1 end)
	w:advance(30)
	ok(math.abs(n - (10 / step + 20)) <= 2, "10 s of the old step and 20 s of the new one: " .. n)
	w.frameStep = step
	T.clean(w)
end)

test("kept answers: a window closed or opened in the middle of a frame", function()
	local w, a = bare()
	local b = w:addClient("Bob Stone", { spot = "Ratchet", class = "WARLOCK", addons = {}, allowMissing = true })
	local ran = { a = 0, b = 0, c = 0 }
	local c
	b.env.CreateFrame("Frame"):SetScript("OnUpdate", function() ran.b = ran.b + 1 end)
	a.env.CreateFrame("Frame"):SetScript("OnUpdate", function()
		ran.a = ran.a + 1
		if ran.a == 3 then w:logout(b) end
		if ran.a == 5 then
			c = w:addClient("Cal Stone", { spot = "Ratchet", class = "MAGE", addons = {}, allowMissing = true })
			c.env.CreateFrame("Frame"):SetScript("OnUpdate", function() ran.c = ran.c + 1 end)
		end
	end)
	for _ = 1, 10 do w:advance(w.frameStep) end
	ok(ran.a >= 9, "hers ran on (" .. ran.a .. ")") eq(ran.b, 2, "his stopped with him") ok(ran.c >= 4, "the new window's runs (" .. ran.c .. ")")
	eq(#w.errors, 0, "no error: " .. tostring(w.errors[1]))
	T.clean(w)
end)

test("kept answers: nothing is kept from before a /reload", function()
	local w, a, env = bare()
	local f = box(env, nil, 100, 100, 50, 50)
	near(f:GetLeft(), 100, "before") env.UnitLevel("player")
	env.hooksecurefunc("UnitLevel", function() error("the old window's hook") end)
	local n = w:reload(a)
	n = n or w.clients[#w.clients]
	ok(n ~= a and n.alive, "a new window")
	ok(n.env.UnitLevel("player") ~= nil, "the API is whole again")
	local g = box(n.env, nil, 7, 8, 50, 50) at(g, 7, 8, 50, 50, "in the new window")
	local heard = 0
	local e = n.env.CreateFrame("Frame") e:RegisterEvent("PLAYER_MONEY") e:SetScript("OnEvent", function() heard = heard + 1 end)
	n:fire("PLAYER_MONEY") eq(heard, 1, "its events")
	T.clean(w)
end)

test("kept answers: textures and texts share nothing a test can see", function()
	local w, _, env = bare()
	local f = box(env, nil, 0, 0, 10, 10)
	local t1, t2, s1 = f:CreateTexture(), f:CreateTexture(), f:CreateFontString()
	-- whoever writes into one's lists is stopped, or writes into that one's alone
	pcall(function() S[t1].children[1] = f end) pcall(function() S[t1].scripts.OnShow = print end) pcall(function() S[s1].scripts.OnHide = print end)
	eq(S[t2].children[1], nil, "no child") eq(S[t2].scripts.OnShow, nil, "no script") eq(S[t2].scripts.OnHide, nil, "no script")
	local t3 = env.UIParent:CreateTexture() eq(next(S[t3].children), nil, "a new one is empty") eq(next(S[t3].scripts), nil, "a new one is empty")
	T.clean(w)
end)

test("kept answers: an addon file is the file on the disk, a changed copy is the copy", function()
	-- the checkout's own files are kept by their text: each is still the text on the disk after everything that ran before this test
	local n = 0
	for path, hit in pairs(H.chunks) do
		if hit.src and H.memFiles[path] == nil then
			local h = io.open(path, "r")
			if h then
				local now = h:read("*a") h:close()
				n = n + 1
				ok(now == hit.src or path:find("/out/", 1, true) ~= nil, path .. " changed while the tests ran")
			end
		end
	end
	ok(n > 0 or next(H.chunks) == nil, "files looked at: " .. n)
	-- a copy in another folder is read each time, also when its length stays
	local dir = T.dir .. "/out"
	local path = dir .. "/kept_answers_" .. tostring(os.time()) .. tostring(math.random(1e6)) .. ".lua"
	local function write(text) local h = io.open(path, "wb") if not h then return false end h:write(text) h:close() return true end
	if write("return 1\n") then
		eq(H.compiled(path)(), 1, "as written") write("return 2\n") eq(H.compiled(path)(), 2, "as written again, the same length")
		os.remove(path)
	end
	H.chunks[path] = nil
end)
