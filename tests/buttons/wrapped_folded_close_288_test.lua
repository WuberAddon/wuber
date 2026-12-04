-- Issue #288: in the folded (narrow) Trips view the Azeroth Wrapped story's own x (st.close) must take a real click
-- (the frame on top at its centre), not the window's invisible drag strip over the header zone.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function seedRides(ctx)
	local W = ctx.W
	local now = ctx.c.env.date("*t")
	local y, m = now.year, now.month - 1
	if m < 1 then m = 12; y = y - 1 end
	local base = ctx.c.env.time({ year = y, month = m, day = 15, hour = 12, min = 0, sec = 0 })
	W.db.rides = {}
	for i = 1, 3 do
		W.db.rides[i] = { dest = i == 1 and "Orgrimmar" or "Ratchet", from = "Crossroads", driver = "Mia Runner",
			price = 5000, at = base + i * 3600, saved = 180, stars = 5 }
	end
end

local function openFoldedStory(ctx)
	local W = ctx.W
	seedRides(ctx)
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Trips")
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	ctx.w:advance(0.5)
	local Wrapped = W.Mod("UI.Rider.Wrapped")
	local months = Wrapped.Months()
	ok(#months > 0, "a Wrapped month exists")
	ok(Wrapped.Open(months[1].year, months[1].month), "Wrapped story opened folded")
	ctx.w:advance(0.5)
	return Wrapped, Wrapped.Story()
end

test("wrapped 288 folded: the story's x is the frame on top at its centre", function()
	local ctx = Lib.newWorld()
	local Wrapped, st = openFoldedStory(ctx)
	ok(Wrapped.Shown(), "story shown")
	ok(st.close and st.close:IsVisible(), "story's x is visible")
	local l, r, t, b = st.close:GetLeft(), st.close:GetRight(), st.close:GetTop(), st.close:GetBottom()
	local hit = ctx.c:frameAt((l + r) / 2, (t + b) / 2)
	ok(hit == st.close, "frameAt(centre of the story's x) is the story's x, not "
		.. tostring(hit == ctx.W.UI.top and "the drag strip" or (hit and (hit.GetDebugName and hit:GetDebugName() or tostring(hit)))))
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("wrapped 288 folded: clicking the story's x closes the story", function()
	local ctx = Lib.newWorld()
	local Wrapped, st = openFoldedStory(ctx)
	ok(Wrapped.Shown(), "story shown")
	ctx.c:clickOn(st.close)
	ctx.w:advance(0.5)
	ok(not Wrapped.Shown(), "a real click on the story's x hid the story")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
