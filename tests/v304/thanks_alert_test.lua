-- 3.0.4: "Thank-you alerts" (Settings, Driving, Alerts; on by default). Off: a rider who only says thank you, and a big button that has only a
-- thank-you left to send, ring nobody. Whatever asks for a ride, a price, help or gold rings as before, and the button and its whisper stay.
-- lua5.1 tests/run.lua --files=v304/thanks_alert_test
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local DAN, LOCK = G.DAN, G.LOCK
local BELL = "Wuber Rocks" -- the alert character

local function scene(off, o)
	local s = G.scene({ guild = false, set = false, locale = o and o.locale })
	if off then s.DR.SetOpt("thanksAlerts", false) end
	s.w:addClient(BELL, { spot = "Orgrimmar", class = "MAGE" })
	s.w:advance(3)
	s.DR.BellSet(BELL)
	s.w:advance(3)
	return s
end
-- what the alert character was sent since the last look
local function mark(s) s.from = #s.w.addonLog end
local function rung(s)
	local out = {}
	for i = s.from + 1, #s.w.addonLog do
		local e = s.w.addonLog[i]
		if e.prefix == "WUBERT" and e.from == LOCK and e.text:sub(1, 3) == "BE~" then out[#out + 1] = e.text:match("^BE~1~[^~]*~(.*)$") end
	end
	return table.concat(out, " | ")
end
local function says(s, text, wait)
	s.w:botWhisper(DAN, s.d, text)
	s.w:advance(wait or 12)
end
local function pay(s)
	local c = G.row(s)
	s.DR.Do("PAID", DAN, G.FARE, "m") -- (by hand)
	s.w:advance(3)
	return c
end
local function gold(s) return s.d.W.Mod("UI.Minimap").Data().pulse == "gold" end

test("v304 thanks alert: on by default, and then a thank-you rings as before (the control of what follows)", function()
	local s = scene()
	eq(s.DR.Opt("thanksAlerts"), true, "on for everybody")
	G.ride(s)
	mark(s)
	says(s, "ty!")
	ok(rung(s):find("whisper from Dan Moss: ty!", 1, true), "the rider's thanks: " .. rung(s))
	mark(s)
	pay(s)
	local plan = s.d.env.WuberDriveButton.plan
	ok(plan.title:find("Thank Dan", 1, true), "the button has a thank-you: " .. plan.title)
	ok(rung(s):find("Thank Dan", 1, true), "and rings for it: " .. rung(s))
	ok(gold(s), "the minimap button glows")
	T.clean(s.w)
end)

test("v304 thanks alert: off, a rider's thanks and the button's thank-you ring nobody; the button and its whisper stay", function()
	local s = scene(true)
	G.ride(s)
	mark(s)
	says(s, "ty!")
	says(s, "Thank you, Ana! o/")
	ok(not rung(s):find("whisper from", 1, true), "thanks alone: " .. rung(s))
	pay(s)
	local plan = s.d.env.WuberDriveButton.plan
	ok(plan.title:find("Thank Dan", 1, true) and plan.type == "macro", "the button still has it: " .. plan.title)
	ok(not rung(s):find("Thank", 1, true), "no ring for it: " .. rung(s))
	eq(gold(s), false, "nor does the minimap button glow")
	local before = #s.w:whispersTo(DAN)
	s.d:clickOn(s.d.env.WuberDriveButton)
	s.w:advance(1)
	eq(#s.w:whispersTo(DAN), before + 1, "the click sends the thank-you")
	T.clean(s.w)
end)

test("v304 thanks alert: off, everything that is more than thanks still rings, also right after a thank-you", function()
	for _, text in ipairs({ "ty, summon pls", "thanks but i got no summon", "ty how do i pay?", "thanks, where are you", "ty 1g ok?", "inv ty", "summon ty", "port thx",
		"ty another one please", "thanks can you port my friend", "thx wrong place", "ty wait", "no thanks", "ty but no", "thanks for nothing, i am in the wrong city", "invite thanks",
		"thanks for the summon, again to org pls", "danke aber kein portal", "gracias pero no llega", "спасибо, но где портал", "谢谢，拉我", "감사합니다 소환", "need help ty" }) do
		local s = scene(true)
		G.ride(s)
		says(s, "ty", 1)
		mark(s)
		says(s, text, 3)
		ok(rung(s):find("whisper from Dan Moss", 1, true), text .. ": " .. rung(s))
		T.clean(s.w)
	end
end)

test("v304 thanks alert: off, the next summon on the button rings as before, though it stood there before the thank-you too", function()
	local s = scene(true)
	G.ride(s)
	local DR = s.DR
	local summon = { type = "macro", title = "Summon Eve", macrotext = "/say a", marks = { { kind = "thanks", c = { key = "x", name = "X" } }, { kind = "cast", c = { key = "e", name = "Eve" } } } }
	local thank = { type = "macro", title = "Thank Dan", macrotext = "/say b", marks = { { kind = "thanks", c = G.row(s) }, { kind = "kick", c = G.row(s) } } }
	eq(DR.ThanksOnly(summon), false, "a summon with a thank-you beside it is a summon")
	eq(DR.ThanksOnly(thank), true, "a thank-you that also takes the rider out")
	eq(DR.ThanksOnly({ type = "macro", title = "Remove Dan", marks = { { kind = "kick", c = G.row(s) } } }), false, "a removal alone")
	eq(DR.ThanksOnly({ type = "macro", title = "Remind Dan", marks = { { kind = "pay", c = G.row(s) } } }), false, "gold")
	eq(DR.ThanksOnly({ type = "macro", title = "x", marks = { { kind = "thanks", c = G.row(s) }, { kind = "pay", c = G.row(s) } } }), false, "thanks and gold")
	eq(DR.ThanksOnly({ type = "click", title = "Click the portal" }), false, "the portal")
	eq(DR.ThanksOnly({ type = "macro", title = "x", acceptTrade = true, marks = { { kind = "thanks", c = G.row(s) } } }), false, "a trade")
	eq(DR.ThanksOnly({ title = "Thank Dan (chat box)", type = "click", box = { kind = "thanks", c = G.row(s) } }), true, "by the chat box")
	eq(DR.ThanksOnly({ title = "Tell Dan (chat box)", type = "click", box = { kind = "pay", c = G.row(s) } }), false, "gold by the chat box")
	-- what the button shows, one after the other: only the thank-you between the two summons is quiet
	mark(s)
	local plan = DR.Plan
	for _, p in ipairs({ summon, thank, summon }) do
		DR.Plan = function() return p end
		DR.Changed()
		s.w:advance(7) -- (the same words again within five seconds go once)
	end
	DR.Plan = plan
	eq(select(2, rung(s):gsub("Summon Eve", "")), 2, "both summons: " .. rung(s))
	ok(not rung(s):find("Thank Dan", 1, true), "not the thank-you: " .. rung(s))
	T.clean(s.w)
end)

test("v304 thanks alert: what is a thank-you and nothing else, in the nine languages", function()
	local s = scene(true)
	local DR = s.DR
	for _, text in ipairs({ "ty", "Ty!", "thx", "thx man", "tysm", "thank you", "Thank you so much!", "thanks a lot", "ty :)", "thanks <3", "ty o/", "ty for the summon", "thanks for the ride!", "tyvm mate",
		"cheers", "Thank you, Ana! o/", "Thank you, Ana Smith! o/", "ty ty ty", "great service, thanks!", "thanks, have a nice day", "ty gl", "thank you kindly",
		"Danke, Ana! o/", "Danke schön", "vielen dank", "dankeschön!", "danke dir", "¡Gracias, Ana! o/", "muchas gracias", "Merci, Ana ! o/", "merci beaucoup", "Valeu, Ana! o/",
		"obrigado", "muito obrigada!", "Спасибо, Ana! o/", "спасибо большое", "спс", "Спс!", "감사합니다, Ana님! o/", "감사합니다", "고맙습니다", "ㄱㅅ", "谢谢，Ana！o/", "谢谢", "多谢老板", "謝謝，Ana！o/", "謝謝你" }) do
		eq(DR.OnlyThanks(text), true, text)
	end
	for _, text in ipairs({ "", "hi", "o/", "Ana", "ok", "great", "for the summon", "thanks for the summon pls", "ty?", "ty 2g", "ty summon", "ty inv", "ty for", "ty port", "thanks for port please",
		"no ty", "not thanks", "nah ty", "danke nein", "nein danke", "no gracias", "non merci", "нет спасибо", "不谢谢", "拉我谢谢", "소환 감사합니다", "ty wuber", "thanks |Hitem:1|h[x]|h",
		"спасибо за что", "ty stockades", "thanks org", "thanks more", "thanks again?" }) do
		eq(DR.OnlyThanks(text), false, text)
	end
	T.clean(s.w)
end)

test("v304 thanks alert: the switch stands in Settings, Driving beside the other alerts, saves itself, and the search finds it by thank and by alert", function()
	local w = H.NewWorld({})
	local d = w:addClient(LOCK, { spot = G.HOME, class = "WARLOCK", shards = 10 })
	T.settle(w)
	local UI, DR = d.W.UI, d.W.Drive
	UI.OpenSettings("driving")
	w:advance(1)
	local ctl = UI.settings.controls["drive.thanksAlerts"]
	ok(ctl and H.visible(ctl), "in Simple mode too")
	eq(ctl.on, true, "on")
	ok(d:scrollIntoView(ctl), "scrolled to")
	d:clickOn(ctl)
	w:advance(1)
	eq(DR.Opt("thanksAlerts"), false, "a click turns it off")
	d = w:reload(d)
	w:advance(3)
	eq(d.W.Drive.Opt("thanksAlerts"), false, "and it stays off after a /reload")
	eq(d.W.Drive.CleanOpt("thanksAlerts", "x"), true, "nonsense in the saved file is the default")
	d.W.UI.OpenSettings()
	w:advance(1)
	for _, q in ipairs({ "thank", "alert", "thanks" }) do
		local hit = false
		for _, m in ipairs(d.W.Mod("UI.Settings.Find").match(q)) do hit = hit or m.label == "Thank-you alerts" end
		ok(hit, "found by " .. q)
	end
	T.clean(w)
end)
