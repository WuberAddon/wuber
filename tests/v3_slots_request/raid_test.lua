-- tests/v3_slots_request/raid_test.lua: "Get summoned" in a raid whose leader runs summons. One press asks the raid's runner once, a
-- press of Cancel takes it back, a double-click does not do both, and a leader who stopped is asked nothing. Mod.Acts.raidAsk answers
-- whether it asked. Run through tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local P = X.P

local DRU, LEA, CAL, RAY, SPOT = "Dru Oak", "Lea Dorn", T.CAL, "Ray Ash", "Blackrock Mountain"

-- a raid at Blackrock: Dru runs raid summons with the Warlock Cal; Ray waits in Orgrimmar with Wuber (tests/drive/raid_test.lua)
local function raid()
	local w = H.NewWorld({})
	w:addBot(LEA, { spot = SPOT, class = "WARRIOR" })
	local dru = w:addClient(DRU, { spot = SPOT, class = "DRUID" })
	local cal = w:addClient(CAL, { spot = SPOT, class = "WARLOCK" })
	local names = { LEA, DRU, CAL, RAY }
	for i = 1, 4 do
		local n = "Raider R" .. string.char(96 + i)
		w:addBot(n, { spot = "Orgrimmar", class = "WARRIOR" })
		names[#names + 1] = n
	end
	local r = T.rider(w, RAY, { spot = "Orgrimmar" })
	w:group(names)
	w:setAssist(DRU, true)
	T.settle(w)
	ok(dru.W.Drive.SetMode("raid"), "control: raid mode")
	ok(dru.W.Drive.RaidPick(CAL, true), "control: the Warlock is picked")
	w:advance(1)
	cal.W.Drive.AnswerOffer(DRU, true)
	w:advance(3)
	ok(dru.W.Drive.SetOpen(true), "control: started")
	w:advance(20)
	ok(r.W.Drive.RaidHere(), "control: Ray's window sees raid summons")
	local S = { w = w, r = r, W = r.W, UI = r.W.UI, env = r.env, dru = dru, toasts = {}, sent = {} }
	S.W.db.coach, S.W.db.sizeAsked = true, true
	local real = S.UI.Toast
	S.UI.Toast = function(text, ...) S.toasts[#S.toasts + 1] = tostring(text) return real(text, ...) end
	local send = S.W.Drive.Send
	S.W.Drive.Send = function(kind, ...) S.sent[#S.sent + 1] = kind return send(kind, ...) end
	S.UI.Toggle(true)
	S.UI.Show("home")
	w:advance(3)
	return S
end
local function count(S, kind) local n = 0 for _, k in ipairs(S.sent) do if k == kind then n = n + 1 end end return n end
local function queued(S) return S.dru.W.Drive.raidRows[S.W.Key(RAY)] ~= nil end
-- the button that asks, by its words: on the page's foot today
local function askButton(S)
	for _, words in ipairs({ "^Summon me", "^Ask for a summon", "^Join the summon" }) do -- ("Get summoned to ..." is the row that says so)
		local _, all = S.r:button(words, { pattern = true })
		for _, b in ipairs(all) do if X.inside(b, P.page(S.r)) then return b end end
	end
	error("control: no button asks the raid's runner: " .. P.words(S.r, P.page(S.r)), 2)
end
local function cancelButton(S) return P.button(S.r, "Cancel request") end

test("slots-request raid: one press asks once and the runner's list has the player; Cancel takes it back, once", function()
	local S = raid()
	S.r:clickOn(askButton(S))
	S.w:advance(2)
	eq(count(S, "RQ"), 1, "asks") eq(count(S, "RN"), 0, "and no cancel")
	ok(queued(S), "the player is on the runner's list")
	S.UI.RefreshNow()
	S.w:advance(0.5)
	ok(P.sees(S.r, "on the summon list") or P.sees(S.r, "summon is coming"), "the page says so: " .. P.words(S.r, P.page(S.r)))
	S.r:clickOn(cancelButton(S))
	S.w:advance(2)
	eq(count(S, "RN"), 1, "one cancel") ok(not queued(S), "off the list")
	T.clean(S.w)
end)

-- (found on 22 December: the runner's answer does not draw the page again, so for up to half a minute it offers what was asked already,
-- and a second press of "Summon me" takes the player off the list)
test("slots-request raid: two seconds after the press the page says that the player is on the list", function()
	local S = raid()
	S.r:clickOn(askButton(S))
	S.w:advance(2)
	ok(queued(S), "control: the runner has them on the list")
	ok(cancelButton(S), "the page still offers to ask: " .. P.words(S.r, P.page(S.r)))
	T.clean(S.w)
end)

test("slots-request raid: a second press on a button that says Request never takes the player off the list", function()
	local S = raid()
	S.r:clickOn(askButton(S))
	S.w:advance(3)
	local good, b = pcall(askButton, S) -- (the new page offers it no more, and there is nothing to press)
	if good then S.r:clickOn(b) end
	S.w:advance(2)
	eq(count(S, "RN"), 0, "a press on a button that says Request: cancels")
	ok(queued(S), "they are on the list")
	T.clean(S.w)
end)

for _, gap in ipairs({ 0.1, 0.25, 0.4 }) do
	test(("slots-request raid: a double-click (%.2f s) on the button that asks asks once and does not cancel"):format(gap), function()
		local S = raid()
		local x, y = X.middle(askButton(S))
		S.r:moveMouse(x, y)
		S.r:clickAt(x, y)
		S.w:advance(gap)
		S.r:clickAt(x, y)
		S.w:advance(2)
		eq(("RQ "):rep(count(S, "RQ")) .. ("RN "):rep(count(S, "RN")), "RQ ", "a double-click sends")
		ok(queued(S), "the player is on the list")
		T.clean(S.w)
	end)
end

test("slots-request raid: in a fight it asks too, and nothing protected is tried", function()
	local S = raid()
	S.w:enterCombat(S.r)
	S.w:advance(0.5)
	S.r:clickOn(askButton(S))
	S.w:advance(2)
	eq(count(S, "RQ"), 1, "asks") ok(queued(S), "on the list")
	eq(#S.w.violations, 0, "nothing protected")
	T.clean(S.w)
end)

test("slots-request raid: the leader stops as the player presses: nobody is asked", function()
	local S = raid()
	local b = askButton(S)
	-- (the page draws itself again as soon as it hears of it: held here for the blink between the two)
	local refresh, draw = S.UI.Refresh, S.UI.RefreshNow
	S.UI.Refresh, S.UI.RefreshNow = function() end, function() end
	S.dru.W.Drive.SetOpen(false)
	for _ = 1, 100 do
		S.w:advance(0.1)
		if not S.W.Drive.RaidHere() then break end
	end
	eq(S.W.Drive.RaidHere(), nil, "control: Ray's window knows")
	ok(H.visible(b), "control: the button is still there as it is pressed")
	local asks = count(S, "RQ")
	S.r:clickOn(b)
	S.UI.Refresh, S.UI.RefreshNow = refresh, draw
	S.UI.Refresh(true)
	S.w:advance(1)
	eq(count(S, "RQ"), asks, "no ask went out")
	T.clean(S.w)
end)

test("slots-request raid: Acts.raidAsk answers: true when it asked, false and why when there is nobody to ask", function()
	local S = raid()
	local yes = S.W.Mod("UI.Rider.Confirm").Acts.raidAsk()
	eq(yes, true, "the act answers true when it asked")
	S.w:advance(1)
	S.dru.W.Drive.SetOpen(false)
	S.w:advance(20)
	local no, why = S.W.Mod("UI.Rider.Confirm").Acts.raidAsk()
	eq(no, false, "the act answers false with nobody to ask")
	eq(type(why), "string", "the act answers why")
	T.clean(S.w)
end)
