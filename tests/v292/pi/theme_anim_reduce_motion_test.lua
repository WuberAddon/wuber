local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v292 pi Theme.Anim: Push passes leaving page to onDone when Reduce motion is on", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local A = c.W.Theme.Animate
	c.W.db = c.W.db or {}
	local prev = c.W.db.reduceMotion
	c.W.db.reduceMotion = true

	local clip = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	local pageA = c.env.CreateFrame("Frame", nil, clip)
	local pageB = c.env.CreateFrame("Frame", nil, clip)
	pageA:Show()
	pageB:Hide()

	local gotStays, gotLeaves
	local moved = A.Push(pageB, pageA, {
		clip = clip,
		onDone = function(stays, leaves)
			gotStays, gotLeaves = stays, leaves
		end,
	})
	ok(moved == true, "Push returned true under Reduce motion")
	A.StopPage(clip)

	eq(gotStays, pageB, "onDone received the staying page")
	eq(gotLeaves, pageA, "onDone received the leaving page")

	c.W.db.reduceMotion = prev
	T.clean(w)
end)
