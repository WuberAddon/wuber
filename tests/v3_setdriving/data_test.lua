-- Settings > Driving as data (UI.Settings.Pages: Mod.Data, Mod.Value, Mod.Acts): every row of 2.9.6 is still there, stands for a new
-- driver as it did, and is saved under the key it always had.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver(prep)
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	dofile(T.dir .. "/lib/group_finder_on.lua")(d.W) -- (its row is written down here too; what ships has none: tests/v2913/group_finder_gone_test.lua)
	if prep then prep(d.W) end
	return w, d, d.W.Mod("UI.Settings.Pages"), d.W.UI
end
-- every row and small button of both pages: id -> row, and the list in order
local function rowsOf(Pages)
	local out, list = {}, {}
	local function add(id, r)
		ok(out[id] == nil, "one control called " .. id)
		out[id], list[#list + 1] = r, id
	end
	for _, page in ipairs({ "driving", "drivingAdv" }) do
		for _, g in ipairs(Pages.Data(page).groups) do
			for _, r in ipairs(g.rows) do
				add(r.id, r)
				if r.extra then add(r.extra.id, r.extra) end
				for _, b in ipairs(r.boxes or {}) do add(b.id, b) end
			end
		end
	end
	return out, list
end
local function read(W, path)
	local at = W
	if path[1] == "opts" then at = W.Drive.opts() elseif path[1] == "char" then at = W.Char() elseif path[1] == "button" then at = W.db.drive.button else at = W.db end
	return at[path[2]]
end

-- the switches: { id, how it stands for a new driver, where it is saved, what is saved when on, when off (nil: true and false) }
local SWITCHES = {
	{ "drive.autoInvite", true, { "opts", "autoInvite" } },
	{ "drive.guildHouse", false, { "opts", "guildHouse" } },
	{ "advertOnline", true, { "db", "advertOnline" } },
	{ "ridersWaiting", true, { "db", "ridersWaiting" } },
	{ "drive.thanksAlerts", true, { "opts", "thanksAlerts" } },
	{ "bgAlerts", false, { "db", "bgAlerts" }, true, "none" },
	{ "drive.autoReply", true, { "opts", "autoReply" } },
	{ "drive.answerPortals", true, { "opts", "answerPortals" } },
	{ "drive.watchPublic", true, { "opts", "watchPublic" } },
	{ "drive.watchBounty", true, { "opts", "watchBounty" } },
	{ "drive.skipLowOffers", true, { "opts", "skipLowOffers" } },
	{ "drive.wuberHourAuto", false, { "char", "wuberHourAuto" } },
	{ "drive.autoPause", true, { "opts", "autoPause" } },
	{ "drive.awayGuard", true, { "opts", "awayGuard" } },
	{ "starter", true, { "char", "starter" } },
	{ "groupFinder", false, { "db", "groupFinder" } },
	{ "drive.showPass", false, { "opts", "showPass" } },
	{ "drive.autoTrade", true, { "opts", "autoTrade" } },
	{ "drive.remindPay", true, { "opts", "remindPay" } },
	{ "drive.acceptUnder", false, { "opts", "acceptUnder" } },
	{ "drive.needShards", true, { "opts", "needShards" } },
	{ "drive.summonCallout", false, { "opts", "summonCallout" } },
	{ "drive.raidsum", true, { "opts", "raidsum" } },
	{ "drive.raidclick", true, { "opts", "raidclick" } },
	{ "drive.scrollProtection", true, { "opts", "scrollProtection" } },
	{ "drive.chooseCaster", false, { "opts", "chooseCaster" } },
	{ "drive.autoAccept", true, { "opts", "autoAccept" } },
	{ "drive.clickersOffline", false, { "opts", "clickersOffline" } },
	{ "drive.shareNotes", true, { "opts", "shareNotes" } },
	{ "drive.alertWindow", false, { "char", "alertWindow" } },
	{ "drive.locked", false, { "button", "locked" } },
}
-- everything else, by its id: how it stands for a new driver ("-": a button)
local REST = {
	setup = "-", ["drive.youDecide"] = "-", badge = "", ["drive.key"] = "none", ["drive.resetEarnings"] = "-",
	["drive.autoPublic"] = false, ["drive.crewOnCall"] = false,
	["drive.channels"] = "-", ["drive.watchChannels"] = "text", ["drive.adChannels"] = "text", ["drive.keywords"] = "text", ["drive.adEvery"] = 15,
	["drive.tester"] = "-", ["drive.lowestPrice"] = "", ["drive.regularsAfter"] = "", ["drive.regularsOff"] = "", ["drive.maxGroup"] = 2, driverNote = "", seen = "-",
	["drive.whisperMode"] = "auto", ["drive.busyWhisper"] = "all", ["drive.mailWhisper"] = "all", ["drive.kickAfter"] = "text", ["drive.leavers"] = "text",
	["drive.lowShards"] = 3, ["drive.ritual"] = "", ownWindow = "-", ["drive.bell"] = "", ["drive.bellTest"] = "-", ["drive.bellForget"] = "-",
	["drive.onScreen"] = "text", ["drive.scale"] = 1, ["drive.fit"] = "-", ["drive.miniSize"] = "medium", ["drive.miniSizeReset"] = "-", ["drive.resetPos"] = "-", commands = "-",
}

test("setdriving data: no row of the Driving pages is lost, and each stands for a new driver as it did", function()
	local w, d, Pages = driver()
	local rows, list = rowsOf(Pages)
	local want = {}
	for _, s in ipairs(SWITCHES) do
		want[s[1]] = true
		local r = rows[s[1]]
		ok(r and r.kind == "switch", s[1] .. " is a switch of the page")
		eq(r and r.on, s[2], s[1])
		-- (3.0.0) these say only what Wuber does by itself: their rows stand for who changed them
		eq(r and r.hidden and true or false, s[5] == nil and ({ ["drive.skipLowOffers"] = true, ["drive.remindPay"] = true, ["drive.needShards"] = true, ["drive.clickersOffline"] = true })[s[1]] or false, s[1] .. ": is its row there")
		eq(Pages.Value(s[1]), s[2], s[1] .. " (Value)")
	end
	for id, stands in pairs(REST) do
		want[id] = true
		ok(rows[id], id .. " is on the page")
		if stands == "text" then ok((Pages.Value(id) or "") ~= "", id .. " says something")
		elseif stands == "none" then eq(Pages.Value(id), nil, id)
		elseif stands ~= "-" then eq(Pages.Value(id), stands, id) end
	end
	for _, id in ipairs(list) do ok(want[id] or id:find("^feature"), id .. " is new: write it down here") end
	-- (a row of a feature's own is named by the feature; this driver's game speaks English, so there is no row for that)
	ok(rows["drive.writeEnglish"] == nil, "Write to other players in English: on a translated client only")
	T.clean(w)
end)

test("setdriving data: a switch saves its own key, and the page reads it back", function()
	local w, d, Pages, UI = driver()
	for _, s in ipairs(SWITCHES) do
		local id = s[1]
		for _, on in ipairs({ false, true, false, true }) do
			ok(UI.Act(Pages, "set", { id = id, on = on }) ~= false, id)
			local want = on
			if on and s[4] ~= nil then want = s[4] elseif not on and s[5] == "none" then want = nil end
			eq(read(d.W, s[3]), want, id .. " saved in " .. s[3][1] .. "." .. s[3][2])
			eq(Pages.Value(id), on, id .. " reads back")
		end
	end
	T.clean(w)
end)

test("setdriving data: choices, numbers and typed words are saved as they were", function()
	local w, d, Pages, UI = driver()
	local W, DR = d.W, d.W.Drive
	local function put(id, v) return UI.Act(Pages, "set", { id = id, value = v }) end
	local o = DR.opts()
	put("drive.whisperMode", "box") eq(o.whisperMode, "box")
	o.whisperMode = "macro" eq(Pages.Value("drive.whisperMode"), "auto", "the old macro way is the button")
	for _, k in ipairs({ "busyWhisper", "mailWhisper" }) do
		for _, v in ipairs({ "wuber", "none", "all" }) do put("drive." .. k, v) eq(o[k], v) eq(Pages.Value("drive." .. k), v) end
	end
	put("drive.kickAfter", "now") eq(o.kickAfter, true) eq(o.kickNow, true)
	put("drive.kickAfter", "full") eq(o.kickAfter, true) eq(o.kickNow, false)
	put("drive.kickAfter", "off") eq(o.kickAfter, false)
	put("drive.leavers", "tell") eq(o.autoBlock, true) eq(o.tellBlocked, true)
	put("drive.leavers", "off") eq(o.autoBlock, false) eq(o.tellBlocked, true, "off keeps the other half")
	put("drive.leavers", "quiet") eq(o.autoBlock, true) eq(o.tellBlocked, false)
	put("drive.maxGroup", 7) eq(o.maxGroup, 7) eq(Pages.Value("drive.maxGroup"), 7)
	put("drive.maxGroup", 1) eq(o.maxGroup, 0, "one at a time is no choice any more") eq(Pages.Value("drive.maxGroup"), 2)
	put("drive.maxGroup", 7)
	put("drive.maxGroup", 2) eq(o.maxGroup, 0, "auto") eq(Pages.Value("drive.maxGroup"), 2)
	put("drive.lowShards", 5) eq(o.lowShards, 5)
	put("drive.adEvery", 5) eq(o.adEvery, 15, "15 minutes at least")
	put("drive.adEvery", 0) eq(o.adEvery, 0, "or never")
	put("drive.keywords", "summon taxi") ok(Pages.Value("drive.keywords"):find("taxi", 1, true))
	put("drive.watchChannels", "trade") ok(Pages.Value("drive.watchChannels"):find("trade", 1, true))
	put("drive.adChannels", "trade") ok(Pages.Value("drive.adChannels"):find("trade", 1, true))
	put("drive.ritual", "Ritual") eq(o.ritual, "Ritual")
	put("drive.regularsAfter", "5") put("drive.regularsOff", " 10 ") eq(W.Char().regulars.after, 5) eq(W.Char().regulars.off, 10)
	put("drive.onScreen", "wuber") eq(W.db.drive.button.shown, false)
	put("drive.onScreen", "always") eq(W.db.drive.button.shown, true) eq(W.db.drive.button.keepClosed, true)
	put("drive.onScreen", "waiting") eq(W.db.drive.button.keepClosed, false)
	put("drive.scale", 1.5) eq(DR.Scale(), 1.5)
	put("drive.miniSize", "small") eq(Pages.Value("drive.miniSize"), "small")
	put("badge", "star") eq(W.Char().badge, "star") put("badge", "") eq(W.Char().badge, "")
	put("driverNote", "Free for guildies") eq(W.Char().driverNote, "Free for guildies") put("driverNote", " ") eq(W.Char().driverNote, nil)
	put("drive.lineTest", "lf summon") put("drive.lineTestSource", "whisper")
	eq(Pages.Value("drive.lineTest"), "lf summon") eq(Pages.Value("drive.lineTestSource"), "whisper")
	UI.Act(Pages, "setKey", { key = "F8" }) eq(W.db.drive.button.key, "F8")
	UI.Act(Pages, "setKey", { key = false }) eq(W.db.drive.button.key, nil)
	T.clean(w)
end)

test("setdriving data: the lowest price is one box: empty skips lower offers, a price takes them, and what is no price is refused", function()
	local w, d, Pages, UI = driver()
	local W = d.W
	local o = W.Drive.opts()
	local function put(v) return UI.Act(Pages, "set", { id = "drive.lowestPrice", value = v }) end
	local r = rowsOf(Pages)["drive.lowestPrice"]
	ok(not r.locked, "it can be used as Wuber comes")
	eq(r.sub, "Empty: lower offers are skipped.", "and says what empty does")
	eq(r.note, "Wuber's lowest fare is " .. W.Money(W.MIN_PRICE) .. ", except during WUBER HOUR.", "the lowest fare stands under the box")
	eq(o.skipLowOffers, true)
	put("1g 50s") eq(W.Char().lowestPrice, 15000) eq(o.skipLowOffers, false, "a price is taken down to")
	eq(rowsOf(Pages)["drive.skipLowOffers"].hidden, true, "no second row for it")
	local fine, _, why = put("cheap")
	eq(fine, false) ok(tostring(why):find("isn't a price", 1, true), "it says so: " .. tostring(why)) eq(W.Char().lowestPrice, 15000, "the saved one stays")
	put("50s") eq(W.Char().lowestPrice, W.MIN_PRICE, "never under the lowest fare")
	put("") eq(W.Char().lowestPrice, nil, "emptied") eq(o.skipLowOffers, true, "lower offers are skipped again")
	-- the setup's other answer, "Tell them my price": its switch is there, and the box says what empty means then
	W.Drive.SetOpt("skipLowOffers", false)
	eq(rowsOf(Pages)["drive.skipLowOffers"].hidden, false)
	eq(rowsOf(Pages)["drive.lowestPrice"].sub, "Empty: off.")
	put("") eq(o.skipLowOffers, false, "an empty box left empty changes nothing")
	W.Drive.SetOpt("skipLowOffers", true)
	-- a price from an older version, saved while lower offers are skipped: it does nothing, so the box is empty
	W.Char().lowestPrice = 15000
	eq(Pages.Value("drive.lowestPrice"), "")
	-- (an example number in an empty box reads as a saved one)
	eq(rowsOf(Pages)["drive.lowestPrice"].hint, nil, "an empty box is empty")
	T.clean(w)
end)

-- a switch that costs the driver gold may not stay on where nobody finds it
test("setdriving data: with Advanced settings off, Guild rides on the house has its row while it is on", function()
	local w, d, Pages = driver()
	local W, o = d.W, d.W.Drive.opts()
	W.SetAdvanced(false)
	eq(rowsOf(Pages)["drive.guildHouse"].waits, true, "off: an Advanced setting")
	o.guildHouse = true
	local r = rowsOf(Pages)["drive.guildHouse"]
	ok(not r.waits and not r.hidden and r.on, "on: it is there, and can be switched off")
	W.SetAdvanced(true)
	o.guildHouse = false
	ok(not rowsOf(Pages)["drive.guildHouse"].waits, "Advanced settings show it either way")
	T.clean(w)
end)

test("setdriving data: a row that can't be used now says why, and its act does nothing", function()
	local w, d, Pages, UI = driver()
	local DR = d.W.Drive
	local o = DR.opts()
	local rows = rowsOf(Pages)
	eq(rows["drive.crewOnCall"].off, "Save two crew members in Crew first.")
	eq(UI.Act(Pages, "set", { id = "drive.crewOnCall", on = true }), false) ok(o.crewOnCall ~= true)
	o.autoReply = false
	eq(rowsOf(Pages)["drive.answerPortals"].off, "Whisper back: off")
	eq(UI.Act(Pages, "set", { id = "drive.answerPortals", on = false }), false) ok(o.answerPortals ~= false, "unchanged")
	o.autoReply = true
	eq(rowsOf(Pages)["drive.autoReply"].off, nil)
	o.watchPublic = false -- (nobody who asks in public chat is listed, so nobody is whispered)
	eq(rowsOf(Pages)["drive.autoReply"].off, "Listing people who ask for a summon in public chat: off.")
	eq(UI.Act(Pages, "set", { id = "drive.autoReply", on = false }), false) eq(o.autoReply, true, "unchanged")
	o.watchPublic = true
	DR.IsCaptain = function() return false end -- (a crew member's window)
	rows = rowsOf(Pages)
	eq(rows["drive.showPass"].off, "Follows your driver's setting.") eq(rows["drive.kickAfter"].sub, "Follows your driver's setting.")
	local kick = o.kickAfter
	eq(UI.Act(Pages, "set", { id = "drive.kickAfter", value = "off" }), false) eq(o.kickAfter, kick)
	eq(UI.Act(Pages, "set", { id = "drive.showPass", on = true }), false)
	T.clean(w)
end)

test("setdriving data: who summons is one switch, off: only while it is on are there the list and Take turns; a crew window says whose choice it is", function()
	local w, d, Pages, UI = driver()
	local DR = d.W.Drive
	local rows = rowsOf(Pages)
	eq(rows["drive.chooseCaster"].on, false, "off by default") eq(rows["drive.chooseCaster"].off, nil)
	eq(rows.whoSummons, nil, "no list") eq(rows["drive.takeTurns"], nil, "no turns")
	eq(UI.Act(Pages, "whoSummons"), false, "and its act does nothing")
	UI.Act(Pages, "set", { id = "drive.chooseCaster", on = true })
	eq(DR.ChoosesCaster(), true, "saved")
	rows = rowsOf(Pages)
	eq(rows["drive.chooseCaster"].on, true) ok(rows.whoSummons, "the list's button") eq(rows["drive.takeTurns"].on, false)
	UI.Act(Pages, "set", { id = "drive.takeTurns", on = true })
	eq(DR.TakesTurns(), true, "saved") eq(rowsOf(Pages)["drive.takeTurns"].on, true)
	UI.Act(Pages, "set", { id = "drive.chooseCaster", on = false })
	eq(DR.TakesTurns(), false, "off again: nobody takes turns") eq(rowsOf(Pages)["drive.takeTurns"], nil)
	DR.IsCaptain = function() return false end -- (a crew member's window)
	rows = rowsOf(Pages)
	eq(rows["drive.chooseCaster"].off, "Follows your driver's setting.") eq(rows.whoSummons, nil)
	eq(UI.Act(Pages, "set", { id = "drive.chooseCaster", on = true }), false) eq(DR.ChoosesCaster(), false, "unchanged")
	DR.crewChooses = true -- (the captain chooses)
	eq(rowsOf(Pages)["drive.chooseCaster"].on, true, "the switch shows the captain's choice, not this window's own")
	T.clean(w)
end)

test("setdriving data: a player with several accounts finds My own window in one group with the rest, by its words and by the search's", function()
	local w, d, Pages = driver()
	local own
	for _, g in ipairs(Pages.Data("drivingAdv").groups) do if g.rows[1].id == "ownWindow" then own = g end end
	ok(own, "the group begins with My own window") eq(own.title, "My other account") eq(own.rows[1].title, "My own window")
	for _, word in ipairs({ "account", "multibox", "alt" }) do ok(own.rows[1].find:find(word, 1, true), word) end
	d.W.Drive.SetOpt("shareNotes", false)
	eq(rowsOf(Pages).ownWindow.off, "Sharing notes with your own accounts: off.", "no such switch on the Crew page then: it says so")
	T.clean(w)
end)
