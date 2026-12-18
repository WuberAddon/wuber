local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- Pi's review (Drive.Bell planRing): a button action seen while the bell could not ring yet (no alert character
-- set) was remembered as rung, so it never rang once the bell was set.
test("pi282 Drive.Bell: an action seen before the bell can ring still rings once it can", function()
	local w = T.newWorld()
	local anita = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local bell = w:addClient("Testchar", { spot = "Orgrimmar", class = "MAGE" })
	w:advance(5)

	local DR = anita.W.Drive
	-- the big button's plan comes from DR.Plan on every DRIVE refresh: one click action, unchanged throughout
	local realPlan = DR.Plan
	DR.Plan = function() return { type = "click", title = "Summon Dan", marks = {} } end
	local heard0 = bell.W.Drive.bell and bell.W.Drive.bell.heard or 0

	ok(not DR.BellCanSend(), "control: the bell cannot ring before an alert character is set")
	anita.W.Fire("DRIVE")
	w:advance(2)
	ok(DR.button and DR.button.plan and DR.button.plan.title == "Summon Dan", "control: the button shows the action")

	ok(DR.BellSet("Testchar"), "control: alert character set")
	DR.customers = DR.customers or {}
	DR.customers["dan"] = { name = "Dan" }
	ok(DR.BellCanSend() and DR.BellActive(), "control: the bell can ring now")
	anita.W.Fire("DRIVE")
	w:advance(3)
	local heard1 = bell.W.Drive.bell and bell.W.Drive.bell.heard or 0
	eq(heard1, heard0 + 1, "the alert character hears the action once the bell is ready")

	DR.Plan = realPlan
	T.clean(w)
end)
