local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- Pi's review (Drive.Bell planRing): a button action seen while the bell could not ring yet (no alert character
-- set) was remembered as rung, so it never rang once the bell was set.
test("pi282 Drive.Bell: an action seen before the bell can ring still rings once it can", function()
	local w = T.newWorld()
	local anita = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local bell = w:addClient("Testchar", { spot = "Orgrimmar", class = "MAGE" })
	w:advance(5)
	bell.W.Drive.SetAlertWindow(true)
	bell.W.Drive.SetBookOwn("anita lift", true)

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


-- Review fix (Drive.Bell planRing): while the bell cannot ring (no alert character), a DRIVE refresh builds no alert
-- line at all (no garbage per refresh): plan.title is never read by the bell and DR.Ring is never called. Once the bell
-- can ring, the same refresh reads the title and rings once.
test("pi282 Drive.Bell: no alert line is built while the bell cannot ring", function()
	local w = T.newWorld()
	local anita = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	w:addClient("Testchar", { spot = "Orgrimmar", class = "MAGE" })
	w:advance(5)

	local DR = anita.W.Drive
	-- reads of "title" made by the bell's own code (the big button reads it too, to paint itself)
	local bellReads = 0
	local plan = setmetatable({ type = "click", marks = {} }, { __index = function(_, k)
		if k ~= "title" then return nil end
		local info = debug.getinfo(2, "S")
		if info and type(info.source) == "string" and info.source:find("Bell", 1, true) then bellReads = bellReads + 1 end
		return "Summon Dan"
	end })
	local realPlan, realRing = DR.Plan, DR.Ring
	local rings = 0
	DR.Plan = function() return plan end
	DR.Ring = function(...) rings = rings + 1 return realRing(...) end

	ok(not DR.BellCanSend(), "control: the bell cannot ring before an alert character is set")
	for _ = 1, 3 do anita.W.Fire("DRIVE") end
	w:advance(2)
	ok(DR.button and DR.button.plan == plan, "control: the button holds the counted plan")
	eq(bellReads, 0, "the bell does not read the action's title while it cannot ring")
	eq(rings, 0, "the bell does not ring while it cannot ring")

	ok(DR.BellSet("Testchar"), "control: alert character set")
	DR.customers = DR.customers or {}
	DR.customers["dan"] = { name = "Dan" }
	ok(DR.BellCanSend() and DR.BellActive(), "control: the bell can ring now")
	anita.W.Fire("DRIVE")
	w:advance(3)
	ok(bellReads >= 1, "the bell reads the action's title once it can ring")
	eq(rings, 1, "the bell rings once it can ring")

	DR.Plan, DR.Ring = realPlan, realRing
	T.clean(w)
end)
