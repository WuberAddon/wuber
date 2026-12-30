-- tests/v3_slots/share_test.lua: the Share buttons (UI/Share.lua, and WuberShareButton in UI/Secure.lua): a click posts the line that was
-- drawn, from the button under the mouse, or nothing. Run through tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots/setup.lua")(T)

-- a rider in a party; S.share(x, y, line) a registered Share button
local function scene()
	local S = X.scene()
	S.w:addBot("Sly Fox", { spot = "Orgrimmar" })
	S.w:group({ T.TESTCHAR, "Sly Fox" })
	S.w:advance(1)
	S.over = S.env.WuberShareButton
	function S.share(x, y, line)
		local p = X.button(S, x, y)
		ok(S.UI.Share.Register(p, line, { label = "Share" }), "control: registered")
		return p
	end
	function S.ready()
		S.w:advance(0.5)
		S.UI.SyncSecure()
		ok(H.visible(S.over), "control: the invisible button is up")
	end
	function S.posts() return #(S.w.groupPosts or {}) end
	return S
end
-- the mouse goes to the button and clicks it
local function click(S, p)
	local r = H.rect(p)
	S.r:moveMouse(r.l + r.w / 2, r.b + r.h / 2)
	S.r:clickAt(r.l + r.w / 2, r.b + r.h / 2)
	S.w:advance(0.05)
end

test("share: only the line that was drawn is posted; drawn again, the next click posts the new one", function()
	local S = scene()
	local line = "My ride took 2 min"
	local p = S.share(300, 300, function() return line end)
	S.ready()
	line = "My ride took 9 min"
	S.r:clickOn(p)
	S.w:advance(0.05)
	eq(S.posts(), 0, "a line nobody saw")
	eq(S.toasts[#S.toasts], "That has just changed. Look again.", "the player is told")
	S.w:advance(0.5)
	S.r:clickOn(p)
	S.w:advance(0.05)
	eq(S.posts(), 1, "the next click")
	ok(S.w.groupPosts[1].text:find("9 min", 1, true), "the line drawn now")
	T.clean(S.w)
end)

test("share: a line that changed and was drawn again goes out with the first click", function()
	local S = scene()
	local line = "My ride took 2 min"
	local p = S.share(300, 300, function() return line end)
	S.ready()
	line = "My ride took 9 min"
	S.UI.Share.Sync()
	S.w:advance(0.3)
	S.r:clickOn(p)
	S.w:advance(0.05)
	eq(S.posts(), 1, "posts (told: " .. tostring(S.toasts[#S.toasts]) .. ")")
	T.clean(S.w)
end)

test("share: a click where the button was before it moved posts nothing", function()
	local S = scene()
	local p = S.share(300, 300, function() return "My ride took 2 min" end)
	S.ready()
	S.w:advance(1)
	S.r:moveMouse(400, 320)
	p:ClearAllPoints()
	p:SetPoint("BOTTOMLEFT", S.env.UIParent, "BOTTOMLEFT", 300, 600)
	S.r:clickAt(400, 320)
	S.w:advance(0.05)
	eq(S.posts(), 0, "its old place")
	eq(S.toasts[#S.toasts], "One moment - click again", "the player is told")
	S.w:advance(0.5)
	click(S, p)
	eq(S.posts(), 1, "its new one")
	T.clean(S.w)
end)

test("share: with two on the screen each posts its own line with the first click, and the next click of a mouse that never moved works", function()
	local S = scene()
	local a = S.share(300, 300, function() return "The first line" end)
	local b = S.share(700, 500, function() return "The second line" end)
	S.ready()
	click(S, b)
	eq(S.posts(), 1, "the second one")
	ok(S.w.groupPosts[1].text:find("The second line", 1, true), "its own line")
	S.w:advance(1)
	click(S, a)
	eq(S.posts(), 2, "then the first one")
	ok(S.w.groupPosts[2].text:find("The first line", 1, true), "its own line")
	-- (no OnEnter came: the invisible button lies on the other one, and says that the next click works)
	S.r:moveMouse(10, 10)
	S.w:advance(1)
	S.UI.SyncSecure()
	local over = S.over.pill
	local other = over == a and b or a
	S.r:clickOn(other)
	S.w:advance(0.05)
	eq(S.posts(), 2, "nothing yet")
	eq(S.toasts[#S.toasts], "One moment - click again", "the player is told to click again")
	S.w:advance(0.3)
	-- (where the mouse stands: on the button, not on the message that has just gone from the top of the screen)
	local at, sc = H.rect(other), H.effScale(S.env.UIParent)
	S.r.cursorX, S.r.cursorY = (at.l + at.w / 2) * sc, (at.b + at.h / 2) * sc
	S.r:clickOn(other)
	S.w:advance(0.05)
	eq(S.posts(), 3, "and that click posts")
	ok(S.w.groupPosts[3].text:find(other == a and "The first line" or "The second line", 1, true), "its own line")
	T.clean(S.w)
end)

test("share: of two at one place the upper one posts", function()
	local S = scene()
	local a = S.share(300, 300, function() return "The page's line" end)
	local b = S.share(300, 300, function() return "The card's line" end)
	a:SetFrameLevel(5)
	b:SetFrameLevel(50)
	S.r:moveMouse(400, 320)
	S.ready()
	S.r:clickAt(400, 320)
	S.w:advance(0.05)
	eq(S.posts(), 1, "one post")
	ok(S.w.groupPosts[1].text:find("The card's line", 1, true), "the upper one's")
	T.clean(S.w)
end)
