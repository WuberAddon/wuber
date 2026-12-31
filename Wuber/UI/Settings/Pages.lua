-- Module: UI.Settings.Pages
-- Purpose: Settings > Driving: a page from its data (UI.Settings.Rows, Mod.Page) for everybody who drives, and one for Advanced mode: public
--   chat, the price, invites, what riders see, whispers and trades, summoning, the crew, a player's other accounts, the big button.
-- API: (none)
-- Internals: Mod.Data ("driving", "drivingAdv"), Mod.Value, Mod.Acts, MAKERS (the badges, the key, the reset question, the note for riders,
--   the chat channels, the line tester, a slider that counts when it is let go), Mod.buildDrivingPage and Mod.buildDrivingAdv (UI.Settings.Panel
--   calls them), Mod.badgeMotion, Mod.KeyButton (the button that waits for a key; UI.Driver.Sheets has one too);
--   sets UI.Settings.Rows.markYouDecide (the mark noteUnder puts on a row);
--   the old names of what stood here: Mod.syncRealmType, Mod.SetRealmTypePickerOpen, Mod.syncSizes (UI.Settings.ThemePicker's),
--   UI.Settings.Panel puts the old names of its page movement, options page, credits and sections here
-- Uses: UI.Settings.Rows
-- Later: UI.Settings.Panel (UI.LayoutSettings is called through UI at run time), Drive.* (W.Drive), UI.Driver.Decide (W.Driver.ShowSetup),
--   UI.Driver.Console (W.Driver.ShowScreen), UI.Settings.ThemePicker (its old names here; loads before, named here because a file list from
--   before 2.9.0 has no such file until the game restarts)
-- Events: listens Listen SETTINGS (what these pages show), DRIVE_CREW, On PLAYER_REGEN_DISABLED (a key capture ends); fires SETTINGS
-- Standalone: no
-- Test: tests/ui/settings/pages_test.lua
-- Also tested in: tests/v3_setdriving/data_test.lua (every row and saved key), tests/v3_setdriving/screen_test.lua
-- From: UI.Settings.Panel (Wuber 2.4.2); the Driving rows from UI.Settings.Rows
--
local _, W = ...
local Mod = W.Module("UI.Settings.Pages", { "UI.Settings.Rows" })
local RowsMod = W.Mod("UI.Settings.Rows")
local LookMod = W.modules["UI.Settings.ThemePicker"] and W.Mod("UI.Settings.ThemePicker") or {} -- (none after a /reload with a file list from before 2.9.0)
local PAD = RowsMod.PAD
local S, N, call, db, set, st = RowsMod.S, RowsMod.N, RowsMod.call, RowsMod.db, RowsMod.set, RowsMod.st
local inCombat, safeScript, resetDone = RowsMod.inCombat, RowsMod.safeScript, RowsMod.resetDone
local NOTES, LISTWORDS = RowsMod.NOTES, RowsMod.LISTWORDS
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

---------------------------------------------------------------------------
-- What the engine has (W.Drive loads after this file, so it is looked up at run time)
---------------------------------------------------------------------------

local function DR() return W.Drive or {} end
local function dopts()
	local o = call(DR().opts)
	return type(o) == "table" and o or {}
end
-- a driver's option that is on only when it says so
local function opt(key)
	local d = DR()
	if type(d.Opt) == "function" then return call(d.Opt, key) == true end
	return dopts()[key] == true
end
local function char()
	local c = type(W.Char) == "function" and call(W.Char)
	return type(c) == "table" and c or {}
end
local function btn()
	local d = W.db and W.db.drive
	local b = type(d) == "table" and d.button
	return type(b) == "table" and b or {}
end
-- (round 9) this window is a crew member: its passphrase and when riders are removed follow the captain's
local function regular(which)
	local r = char().regulars
	local v = type(r) == "table" and tonumber(r[which]) or nil
	return v and tostring(v) or ""
end
local function crewWindow()
	local d = W.Drive
	return type(d) == "table" and type(d.IsCaptain) == "function" and call(d.IsCaptain) == false
end
-- the driving window's size as the size card asks it (the data half may not ask the screens itself)
local function driveSize() return UI.DriveSizeChoice and UI.DriveSizeChoice() or "medium" end

local open = { reset = nil } -- the question of "Reset my earnings" is open
st.lineTest = st.lineTest or { text = "", source = "public" } -- (the line tester: kept while the game runs, never saved)

-- [data]
-- the passphrase as it is in force here (the captain's on a crew window)
local function passOn()
	if type(W.PassphraseOn) == "function" then return call(W.PassphraseOn) == true end
	return dopts().showPass == true
end

-- true only when the game's Sound in Background setting is known to be off ("0"); read each time, never cached
local function soundInBgOff()
	local cc = rawget(_G, "C_CVar")
	local raw
	for _, g in ipairs({ type(cc) == "table" and cc.GetCVar or false, rawget(_G, "GetCVar") or false }) do
		if raw == nil and type(g) == "function" then
			local ok, r = pcall(g, "Sound_EnableSoundWhenGameIsInBG")
			if ok and r ~= nil then raw = r end
		end
	end
	return raw ~= nil and S(raw) == "0"
end

local function listText(v)
	if type(v) == "table" then return table.concat(v, " ") end
	return S(v) or ""
end

-- "Open with my crew on call" needs two saved crew members
local function hasTwoSavedCrew()
	local d = DR()
	if type(d.Crew) ~= "function" then return false end
	local n = 0
	for _, m in ipairs(call(d.Crew) or {}) do if not m.me then n = n + 1 end end
	return n >= ((d.CREW_NEED or 3) - 1)
end

local function founder()
	local mine = W.myKey or (W.UnitName and W.Key and W.Key(W.UnitName("player")))
	return type(W.IsCreator) == "function" and mine ~= nil and W.IsCreator(mine) == true
end

-- Mod.Value(id) -> how a setting stands now. A driver's options ("drive." and their name) that are on only when they say so:
local OPT = {}
for id in ("autoInvite guildHouse autoPublic autoReply writeEnglish takeTurns chooseCaster awayGuard clickersOffline crewOnCall autoAccept shareNotes "
	.. "watchPublic watchBounty acceptUnder autoTrade remindPay allowScrollHop needShards raidsum raidclick summonCallout"):gmatch("%S+") do
	OPT["drive." .. id] = id
end
-- and those that are on until they are switched off:
local OPT_ON = { ["drive.answerPortals"] = "answerPortals", ["drive.skipLowOffers"] = "skipLowOffers", ["drive.autoPause"] = "autoPause", ["drive.scrollProtection"] = "scrollProtection",
	["drive.thanksAlerts"] = "thanksAlerts" }
local VALUE = {
	advertOnline = function() return db().advertOnline ~= false end,
	ridersWaiting = function() return db().ridersWaiting ~= false end,
	bgAlerts = function() return db().bgAlerts == true end,
	groupFinder = function() return db().groupFinder == true end,
	badge = function()
		local b = S(char().badge) or ""
		return b == "" and founder() and "\0founder" or b
	end,
	starter = function() return char().starter ~= false end,
	driverNote = function() return S(char().driverNote) or "" end,
	["drive.key"] = function() return S(btn().key) end,
	-- 2: auto, else that many people
	["drive.maxGroup"] = function()
		local v = N(dopts().maxGroup) or 0
		return v < 3 and 2 or math.min(40, math.floor(v))
	end,
	-- (2.9.4) on while in today's hour too (joined from the pop-up), so switching it off leaves the hour
	["drive.wuberHourAuto"] = function()
		if char().wuberHourAuto == true then return true end
		local d = DR()
		return type(d.WuberHourOptedIn) == "function" and call(d.WuberHourOptedIn) == true
	end,
	["drive.regularsAfter"] = function() return regular("after") end,
	["drive.regularsOff"] = function() return regular("off") end,
	["drive.lowestPrice"] = function()
		if dopts().skipLowOffers ~= false then return "" end -- (one typed long ago does nothing while lower offers are skipped)
		local v = tonumber(char().lowestPrice)
		return v and v > 0 and W.Money(math.max(W.MIN_PRICE, v)) or "" -- (3.0.0: one saved under today's lowest fare counts as that)
	end,
	["drive.watchChannels"] = function() return listText(dopts().watchChannels) end,
	["drive.adChannels"] = function() return listText(dopts().adChannels) end,
	["drive.keywords"] = function() return listText(dopts().keywords) end,
	["drive.whisperMode"] = function()
		local m = S(dopts().whisperMode) or "auto"
		return m == "macro" and "auto" or m
	end,
	["drive.kickAfter"] = function()
		local o = dopts()
		return o.kickAfter == false and "off" or (o.kickNow == true and "now" or "full")
	end,
	["drive.leavers"] = function()
		local o = dopts()
		return o.autoBlock ~= true and "off" or (o.tellBlocked == true and "tell" or "quiet")
	end,
	["drive.busyWhisper"] = function() return DR().WhisperChoice and DR().WhisperChoice("busyWhisper") or "all" end,
	["drive.mailWhisper"] = function() return DR().WhisperChoice and DR().WhisperChoice("mailWhisper") or "all" end,
	["drive.scrollHopFee"] = function()
		local d = DR()
		return W.Money((type(d.Opt) == "function" and tonumber(d.Opt("scrollHopFee"))) or tonumber(dopts().scrollHopFee) or 5000)
	end,
	["drive.lowShards"] = function() return N(dopts().lowShards) or 3 end,
	["drive.ritual"] = function() return S(dopts().ritual) or "" end,
	["drive.adEvery"] = function() return N(dopts().adEvery) or 15 end,
	["drive.lineTest"] = function() return st.lineTest.text end,
	["drive.lineTestSource"] = function() return st.lineTest.source end,
	["drive.scale"] = function() return N(call(DR().Scale)) or 1 end,
	["drive.miniSize"] = driveSize,
	["drive.locked"] = function() return btn().locked == true end,
	["drive.onScreen"] = function()
		local b = btn()
		return b.shown == false and "wuber" or (b.keepClosed == true and "always" or "waiting")
	end,
	["drive.bell"] = function()
		local d = W.db and W.db.drive
		return type(d) == "table" and type(d.bell) == "table" and S(d.bell.name) or ""
	end,
	["drive.alertWindow"] = function()
		local d = DR()
		if type(d.AlertWindow) == "function" then return call(d.AlertWindow) == true end
		return char().alertWindow == true
	end,
	["drive.showPass"] = passOn,
	["drive.chooseCaster"] = function() return call(DR().ChoosesCaster) == true end, -- (in someone's crew: the captain's)
}
function Mod.Value(id)
	if VALUE[id] then return VALUE[id]() end
	if OPT[id] then return opt(OPT[id]) end
	if OPT_ON[id] then return dopts()[OPT_ON[id]] ~= false end
	return RowsMod.Value(id) -- (a feature's own rows)
end

-- one switch, one row of choices, one box to type in
local function item(kind, id, title, sub, tip, more)
	local r = more or {}
	r.id, r.kind, r.title, r.sub, r.tip = id, kind, title, sub, tip
	if kind == "switch" then r.on = Mod.Value(id) else r.value = Mod.Value(id) end
	return r
end
local function switch(...) return item("switch", ...) end
local function choice(...) return item("choices", ...) end
local function field(...) return item("field", ...) end
-- (2.8.0) a row the setup asks about too
local function asked() return W.L["You Drive, You Decide"] end

-- the badges' names as the player reads them (only the id goes over the channel: W.BADGES)
local BADGE_WORDS = W.LWords(function() return { bolt = W.L["Bolt"], star = W.L["Star"], flame = W.L["Flame"], moon = W.L["Moon"],
	crystal = W.L["Crystal"], skull = W.L["Skull"] } end)
local function badges()
	local list, isFounder = {}, founder()
	-- (r54 B) a founder's crown is the automatic choice: it stands in place of None (it shows unless a badge is picked, so None would be a
	-- lie). It comes from W.IsCreator on the player's own character; nobody else gets the tile.
	list[1] = isFounder and { id = "\0founder", founder = true, name = W.L["Founder (automatic)"],
			tip = W.L["Your founder's crown. It always shows on your pin and over your head. Pick it to show it on your card too, in place of another badge. It can't be given to anyone else."] }
		or { id = "", name = W.L["None"], tip = W.L["No badge."] }
	for _, b in ipairs(type(W.BADGES) == "table" and W.BADGES or {}) do
		if type(b) == "table" and S(b.id) then
			local name = BADGE_WORDS[b.id] or S(b.name) or b.id
			list[#list + 1] = { id = b.id, name = name, tip = W.Lf("Show the %s badge to riders.", name) }
		end
	end
	local r = item("badges", "badge", W.L["Your badge"], W.L["On your card, pin and over your head."],
		W.L["A badge riders see next to your name. Pick one, or none."],
		{ choices = list })
	if isFounder then
		r.sub = r.value == "\0founder" and W.L["Founder (automatic): the crown shows on your card."] or W.L["Your badge shows on your card. Pick the crown to show it again."]
	end
	return r
end

local PAGES = {}
-- (3.0.0) only Advanced mode shows them (RowsMod.ForAdvanced); the free guild rides also while they are on: they cost the driver gold
local MORE = { ["drive.guildHouse"] = function(r) return r.on end, bgAlerts = true, badge = true }
function PAGES.driving()
	local setupTip = W.L["What Wuber does for you while you drive, all on one page. A click sets it at once. They are the same settings as here."]
	local key = Mod.Value("drive.key")
	local more = {
		badges(),
		-- (2.9.2) zeroes only the money totals; the settings, badges, titles and trip count stay, and nothing is sent. The question stands under it
		{ id = "drive.resetEarnings", kind = "button", title = W.L["Reset my earnings"], sub = "", label = W.L["Reset"], act = "askReset", asking = open.reset,
			tip = W.L["Sets your Wuber earnings totals back to 0. Your settings, badges, titles and trip count stay."],
			question = W.L["Set your Wuber earnings back to 0? Your settings, badges, titles and trip count stay."] },
	}
	for _, r in ipairs(RowsMod.FeatureItems("driving")) do more[#more + 1] = r end
	return RowsMod.ForAdvanced({
		{ id = "drive", rows = {
			-- (3.0.0) first of all: the one setting here that every driver wants
			{ id = "drive.key", kind = "key", act = "setKey", value = key, title = W.L["Key for the big button"], sub = key and W.Format(W.LC("key", "On %s"), key) or W.L["None set"],
				tip = W.L["Press this key to click the big button, also with Wuber closed. Click Set, then press the key. Clear removes it."] },
			-- (2.8.0) the setup's questions again (UI.Driver.Decide); the rows it asks about carry its mark
			{ id = "setup", kind = "text", title = W.L["You Drive, You Decide"], sub = W.L["Five quick choices for how you drive."], tip = setupTip,
				extra = { id = "drive.youDecide", label = W.L["Run the setup again"], act = "setup", tip = setupTip } },
			switch("drive.autoInvite", W.L["Invite riders who whisper me"], W.L["Whispers and Wuber app requests."],
				W.L["Invites whisperers and app requests, 1.5 s apart. A place you don't summon to waits in your list. Off: click a name to invite."],
				{ note = NOTES.inviteNote, mark = asked() }),
			-- (2.8.2) off by default; Drive.Net checks the guild roster as each ride is taken
			switch("drive.guildHouse", W.L["Guild rides on the house"], W.L["Guildies who book you with Wuber ride free. Everyone else pays your normal price."]),
			switch("advertOnline", W.L["Post an advert when I go online"], W.L["One line in public chat, by the same click."],
				W.L["Opening also posts one advert line in public chat. At most once every 15 minutes. Never in combat, never without your click. Change the words in Messages."]),
		} },
		{ id = "alerts", title = W.L["Alerts"], rows = {
			switch("ridersWaiting", W.L["Tell me when riders are waiting"], "",
				W.L["When you are not driving and two or more riders are waiting where no driver is open, shows a gold dot on the minimap button and the Drive tab, never in combat or in an instance. Off: no dot."]), -- Tip
			switch("drive.thanksAlerts", W.L["Thank-you alerts"], W.L["When a rider only says thank you."],
				W.L["Off: no sound, banner or glow when a rider only says thank you, or when the big button only has a thank-you left to send. Requests, payments, summons and problems still alert you. Set it in the window you drive with."]), -- the row's tip
			switch("bgAlerts", W.L["Alerts in battlegrounds"], "",
				W.L["Off: Wuber keeps its news quiet inside every dungeon, raid, battleground and arena. On: inside a battleground only, news that still reaches you there rings and shows as in the open world, such as a favourite driver coming online. Trade chat isn't there, and while a match runs the game keeps most chat from addons, so possible buyers and riders' requests usually reach you only after you leave. Pop-ups wait until your fight ends. Arenas, dungeons and raids stay quiet, and Wuber never invites or whispers anyone for you in a battleground."]), -- Tip
		} },
		{ id = "you", rows = more },
	}, MORE)
end

-- everything Wuber does with public chat: whom it invites and answers, what it reads and posts, and a line to try it on
local LT_ACTION = W.LWords(function() return { invite = W.L["Would invite"], lead = W.L["Would hold as a lead"], skip = W.L["Would skip"], ignore = W.L["Would ignore"] } end)
local function wouldDo()
	local d, line = DR(), S(st.lineTest.text) or ""
	local r = line:gsub("%s", "") ~= "" and type(d.WouldDo) == "function" and call(d.WouldDo, line, st.lineTest.source) or nil
	if type(r) ~= "table" then return "" end
	local what = LT_ACTION[r.action] or LT_ACTION.ignore
	if r.note then return W.Lf("%s: %s (%s).", what, tostring(r.reason or ""), tostring(r.note)) end
	return W.Lf("%s: %s.", what, tostring(r.reason or ""))
end
local function publicChat()
	local watchTip = W.L["The public channels Wuber reads for riders. Usually: services, trade, lookingforgroup, world, general."]
	local adTip = W.L["Where your adverts go, in turn: the one posted to longest ago first. Usually services, trade, lookingforgroup."]
	local replies, listTitle = dopts().autoReply ~= false, W.L["Listing people who ask for a summon in public chat"]
	local listOff = not Mod.Value("drive.watchPublic") and W.Lf("%s: off.", listTitle) or nil -- (nobody is listed, so nobody is answered)
	return { id = "public", title = W.L["Public chat"], rows = {
		-- (2.3.2) off by default; turning it on asks first (DR.SetAutoPublic's warning), so the switch stays off until Yes
		switch("drive.autoPublic", W.L["Invite public chat riders"], W.L["Public chat channels you read, not whispers."],
			W.L["On: invites riders in the public chat channels you read (see Chat channels) who name your place. Wuber can misread chat, so it asks you once when you switch this on. Off: click a name to invite."]),
		switch("drive.autoReply", W.L["Whisper back to public requests"], listOff or W.L["Advanced: one whisper, then they whisper you."],
			W.L["Whispers once to a clear public request for your place. Once an hour per person; never in combat, an instance or a ride."],
			{ note = NOTES.replyNote, mark = asked(), off = listOff }),
		switch("drive.answerPortals", W.L["Also answer portal requests"], not replies and W.L["Whisper back: off"] or "",
			W.L["Treats someone asking a mage for a portal to your place like any summon request: the same whisper and the same invite. Needs Whisper back to public requests."],
			{ off = not replies and W.L["Whisper back: off"] or nil }),
		{ id = "drive.channels", kind = "channels", title = W.L["Chat channels"], sub = "", tip = watchTip .. " " .. adTip, boxes = {
			{ id = "drive.watchChannels", label = W.L["Read these"], tip = watchTip, value = Mod.Value("drive.watchChannels") },
			{ id = "drive.adChannels", label = W.L["Advertise in these"], tip = adTip, value = Mod.Value("drive.adChannels") },
		} },
		{ id = "drive.adEvery", kind = "slider", title = W.L["Advert reminder"], sub = W.L["0: never"], value = Mod.Value("drive.adEvery"),
			tip = W.L["The Advertise button turns violet and rings after this many minutes (15 at least). It never posts by itself."],
			min = 0, max = 60, step = 5, widest = 100,
			format = function(v) return v == 0 and W.L["never"] or W.Lf("every %d min", math.floor(math.max(15, v))) end },
		item("words", "drive.keywords", W.L["Request words"], W.L["A whisper with one of these is a request."],
			W.L["Words that make a whisper a request, separated by spaces: summon summons summ sum inv invite ride taxi."]),
		switch("drive.watchPublic", listTitle, "", ""),
		switch("drive.watchBounty", W.L["Showing what riders want"], "", ""),
		-- a dry run: DR.WouldDo only reads, nothing is saved or sent
		{ id = "drive.tester", kind = "tester", title = W.L["What would this line do?"], sub = W.L["Nothing is sent or saved."], result = wouldDo(),
			tip = W.L["Type or paste a chat line and choose where it came from. Wuber says what Auto mode would do with it, and why: invite, hold as a lead, skip or ignore. It follows your own settings, your price, Lowest price I accept and the pause. Nothing is sent, nobody is invited and nothing is saved."],
			source = st.lineTest.source, text = st.lineTest.text, hint = W.L["Paste a chat line"], choices = {
				{ value = "public", label = W.L["Public chat"], tip = W.L["The line was said in a public channel you read."] },
				{ value = "whisper", label = W.L["Whisper"], tip = W.L["The line was whispered to you."] },
			} },
	} }
end

-- (3.0.0) One box: empty, and offers under the driver's price are skipped; a price, and they are taken down to that. What the setup can also
-- choose, to tell them the driver's price, has no box: while it is so its switch stands over the box
local function price()
	local tells = not Mod.Value("drive.skipLowOffers") and (tonumber(char().lowestPrice) or 0) <= 0
	local regularsTip = W.L["Give a lower price to a rider who has already had enough rides from you. Set both numbers: how many rides they need (1 to 99) and how much off your price, in percent (1 to 50). Wuber counts the rides in your own earnings log and never goes under 1g. Empty: off."]
		.. "\n\n" .. W.L["Your own windows share this rule: switch on My own window for each other on the Crew page."]
	-- the rule that counts is the one of the window that takes the riders: a friend's crew follows its captain's
	local d = DR()
	local friends = crewWindow() and not (W.InGroup() and call(d.IsLeader) == true) and call(d.BookOwn, W.Key(S(char().captain))) ~= true
	local regularsSub = friends and W.L["Follows your driver's setting."] or W.L["Empty: off."]
	return { id = "price", title = W.L["Price"], rows = {
		switch("drive.skipLowOffers", W.L["Skip requests that offer less than my price"], "",
			W.L["Wuber does not invite or whisper someone in public chat or in a whisper who offers less than your price, like 70s when you ask 1g. A request with no price still counts."],
			{ hidden = not RowsMod.OnlyChanged("drive.skipLowOffers", tells) }),
		-- (no example stands in this box: a grey "10" in an empty one reads as if it were set)
		item("short", "drive.lowestPrice", W.L["Lowest price I accept"], tells and W.L["Empty: off."] or W.L["Empty: lower offers are skipped."],
			W.L["Someone in public chat or in a whisper who offers less than your price, but at least this, gets the ride for what they offered, and the whisper back names their price. Less than this is skipped. Empty: every offer below your price is skipped."],
			{ room = 96, max = 16, mark = asked(), note = W.Lf("Wuber's lowest fare is %s, except during WUBER HOUR.", W.Money(W.MIN_PRICE)) }),
		-- (3.0.2: back) a lower price for a rider who has had enough rides from this driver; off until both numbers are set
		item("short", "drive.regularsAfter", W.L["Regulars: rides needed"], regularsSub, regularsTip, { room = 56, max = 2 }),
		item("short", "drive.regularsOff", W.L["Regulars: percent off"], regularsSub, regularsTip, { room = 56, max = 2 }),
		-- (2.9.1) WUBER HOUR: auto-join every day 16:20-17:19 realm time (off by default)
		switch("drive.wuberHourAuto", W.L["WUBER HOUR"], W.L["Join WUBER HOUR automatically (16:20-17:19 realm time, 67s cap)."], -- the row's subtitle
			W.L["On: join WUBER HOUR every day from 16:20 to 17:19 realm time. Your fare caps at 67s during the hour and returns to your normal price at 17:20. Off: stay at your normal price unless you join for today."]), -- the row's tip
	} }
end

-- A card's heading without the page's name in front ("Driving: summoning" -> "Summoning"), with a capital first letter. Rows' own
-- headingText does that for a plain a-z only: here also for the letters of two bytes that our languages begin a heading with
-- (Cyrillic, and the accented Latin ones). Any other first letter stays as it is.
local function heading(title)
	local words = RowsMod.headingText(title)
	local a, b = (words or ""):byte(1, 2)
	if not b then return words end
	local up
	if a == 0xD0 and b >= 0xB0 and b <= 0xBF then up = string.char(0xD0, b - 0x20)
	elseif a == 0xD1 and b >= 0x80 and b <= 0x8F then up = string.char(0xD0, b + 0x20)
	elseif a == 0xD1 and b == 0x91 then up = string.char(0xD0, 0x81)
	elseif a == 0xC3 and b >= 0xA0 and b <= 0xBE and b ~= 0xB7 then up = string.char(0xC3, b - 0x20) end
	return up and up .. words:sub(3) or words
end

local function inviting()
	return { id = "inviting", title = heading(W.L["Driving: inviting"]), rows = {
		{ id = "drive.maxGroup", kind = "letGo", title = W.L["Group size"], sub = W.L["Auto: 5, or 10 with a crew of 3+"], value = Mod.Value("drive.maxGroup"),
			tip = W.L["Size includes your crew. Over 5, the game asks once for a raid."],
			min = 2, max = 40, step = 1, widest = 90,
			format = function(v)
				v = math.floor((N(v) or 2) + 0.5)
				if v <= 2 then return W.L["Auto"] end
				return W.Lf("%d people", v)
			end },
		switch("drive.autoPause", W.L["Pause driving when I am away, in an instance or on a flight"], "",
			W.L["While you are away (AFK), inside a dungeon, raid, battleground or arena, or on a flight path, Wuber does not invite or whisper riders for you. It carries on by itself when you are back. Whether you are online as a driver is not changed."]),
		switch("drive.awayGuard", W.L["Pause me when a rider has waited 4 minutes"], W.L["Pauses you when a rider has waited 4 minutes and you have done nothing."], ""),
	} }
end

local function ridersAndNotes()
	local LW, DL = LISTWORDS, W.DriverList
	local rows = {}
	if type(DL) == "table" and type(DL.CleanNote) == "function" then
		-- under the box: what everyone sees (always), and why a note was not saved or not sent (when so)
		local warn = st.noteWhy and W.Lf("Not saved: %s", st.noteWhy) or DL.Full() and LW.noteFull or ""
		rows[1] = item("riderNote", "driverNote", LW.noteName, LW.noteDesc, LW.noteTip, { max = DL.NOTE_MAX or 32, hint = LW.notePlaceholder, seen = LW.noteSeen, warn = warn })
		rows[2] = { id = "seen", kind = "text", title = LW.seenName, sub = LW.seenShort, tip = LW.seenText }
	end
	rows[#rows + 1] = switch("starter", W.L["List me in Wuber's starter list"], W.L["Your name ships in the next Wuber release so new riders can find you."],
		W.L["On: your character's name may be written into the next Wuber release, as a driver new riders can ask. Off: it is left out of the next release; a release already out keeps it until the one after. New Wuber users start with a short list of drivers to ask. On: you can be on it (only your name; riders still see you only when you answer them yourself). Off: you are never put on it. Off also keeps you out of riders' \"Seen in the last 48 hours\" counts."])
	-- (Group Finder, B1) no row while W.GroupFinder.ENABLED is off; its words are drafts kept in W.GroupFinder.DRAFT_WORDS
	local gw = type(W.GroupFinder) == "table" and W.GroupFinder.ENABLED == true and W.GroupFinder.DRAFT_WORDS
	if type(gw) == "table" then rows[#rows + 1] = switch("groupFinder", gw.settingName, gw.settingHint, gw.settingHint) end
	-- round 9: the ride passphrase is off unless the driver turns it on; a crew window shows (and follows) its captain's
	local follows = crewWindow() and W.L["Follows your driver's setting."] or nil
	rows[#rows + 1] = switch("drive.showPass", W.L["Show ride passphrase"], follows or W.L["Two words you and the rider both see."],
		W.L["On: you and a Wuber rider see the same two words, so you know it's the right person. Your crew follows you."], { off = follows })
	return { id = "riders", title = heading(W.L["Driving: riders and notes"]), rows = rows }
end

local function whispersAndTrades()
	local rows = {
		choice("drive.whisperMode", W.L["How whispers leave"], W.L["Button: your click sends them."],
			W.L["Button: each whisper goes out when you click the big button (the safe way). Chat box: Wuber types it, you press Enter. Off: riders are told nothing."], { choices = {
				{ value = "auto", label = W.L["Button"], tip = W.L["Your big-button click sends each whisper (falls back to the chat box if your whispers do not go through)."] },
				{ value = "box", label = W.L["Chat box"], tip = W.L["Wuber puts each whisper in the chat box; Enter sends it."] },
				{ value = "off", label = W.L["Off"], tip = W.L["No whispers at all."] },
			} }),
	}
	local function add(r) rows[#rows + 1] = r end
	-- (localisation) only on a translated client: an English client writes English anyway and has no such row
	if W.Locale.Active() then
		add(switch("drive.writeEnglish", W.L["Write to other players in English"], W.L["Whispers and group lines Wuber writes for you go out in English, for realms with players of many languages."], ""))
	end
	-- (2.8.2) who gets these two whispers. Only the whisper changes, never the ride or the payment.
	for _, w in ipairs({
		{ "drive.busyWhisper", W.L["Whisper to riders already in a group"], W.L["Who is told to leave their group and whisper you again."],
			W.L["Everyone: any rider who asks while you cannot invite them. Wuber users only: only riders Wuber knows run Wuber. Nobody: that whisper is never offered."] },
		{ "drive.mailWhisper", W.L["Whisper about paying by mail"], W.L["Who is told they can still pay by mail. What riders owe and the mail list stay as they are."],
			W.L["Everyone: any rider who left owing. Wuber users only: only riders Wuber knows run Wuber. Nobody: that whisper is never offered."] },
	}) do
		add(choice(w[1], w[2], w[3], w[4], { choices = { { value = "all", label = W.L["Everyone"], tip = w[4] },
			{ value = "wuber", label = W.L["Wuber users only"], tip = w[4] }, { value = "none", label = W.L["Nobody"], tip = w[4] } } }))
	end
	add(switch("drive.autoTrade", W.L["Opening the trade for a rider who landed"], "", ""))
	add(switch("drive.remindPay", W.L["Reminding riders who haven't paid"], "", "", { hidden = not RowsMod.OnlyChanged("drive.remindPay", not Mod.Value("drive.remindPay")) }))
	add(switch("drive.acceptUnder", W.L["Count a smaller payment as paid"], W.L["Off: they're asked for the rest."],
		W.L["Off: the big button never accepts less than your price; the rider is asked for the rest. On: any payment counts."]))
	local member, full = crewWindow(), W.L["Only when the group is full and another rider is waiting."]
	add(choice("drive.kickAfter", W.L["Remove riders after the thanks"], member and W.L["Follows your driver's setting."] or W.L["Shared with your crew."],
		full .. " " .. W.L["Shared with your crew."], { locked = member, choices = {
			{ value = "now", label = W.L["At once"], tip = W.L["Your thank-you click also removes the rider."] },
			{ value = "full", label = W.L["When full"], tip = full },
			{ value = "off", label = W.L["Off"], tip = W.L["Riders stay until they leave."] },
		} }))
	local blkTip = W.L["A rider who was summoned, landed and left the group owing gold is blocked by themselves (Undo for 10 seconds)."]
	local tellTip = blkTip .. " " .. W.L["A blocked player who asks again gets one whisper saying why (at most once every ten minutes)."]
	add(choice("drive.leavers", W.L["Riders who leave without paying"], W.L["You get a toast with Undo."], tellTip, { mark = asked(), choices = {
		{ value = "tell", label = W.L["Block and tell them"], tip = tellTip },
		{ value = "quiet", label = W.L["Block quietly"], tip = blkTip },
		{ value = "off", label = W.L["Do nothing"], tip = W.L["Nothing happens: the rider stays unblocked and you only get a toast."] },
	} }))
	return { id = "trades", title = heading(W.L["Driving: whispers and trades"]), rows = rows }
end

local function summoning()
	local rows = {
		{ id = "drive.lowShards", kind = "slider", title = W.L["Warn me at this many shards"], sub = W.L["0: never"], value = Mod.Value("drive.lowShards"),
			tip = W.L["A warning when your Soul Shards drop to this many, and each one lower."], min = 0, max = 10, step = 1,
			format = function(v) return v == 0 and W.L["never"] or W.Plural(math.floor(v), "%d shard", "%d shards") end },
		switch("drive.needShards", W.L["Only casting with a Soul Shard"], "", "", { hidden = not RowsMod.OnlyChanged("drive.needShards", not Mod.Value("drive.needShards")) }),
		switch("drive.summonCallout", W.L["Call out summons in group chat"], -- row
			W.L["Posts a short line in party or raid chat when you start a summon."], -- row desc (T.Para)
			W.L["On: when you click the big button to start a summon, posts one line in raid chat (if in a raid) or party chat (if in a party) asking everyone to click the portal. At most once every 20 seconds per rider; never in dungeons, raids, battlegrounds, arenas or instance groups. Off: no group chat callout."]), -- row tip
		switch("drive.raidsum", W.L["Whispering raiders when their summon starts"], "", ""),
		switch("drive.raidclick", W.L["Asking the raid to click the portal"], "", ""),
	}
	if W.SCROLL_HOP_ON == true then
		local hop, fee = W.L["Let Mages with Wuber book a resting scroll hop to you."], W.L["Gold asked by trade for a Scroll Hop or scroll arrival."] -- (row descs and tips, T.Para)
		rows[#rows + 1] = switch("drive.allowScrollHop", W.L["Allow Scroll of Liminal Passage hops"], hop, hop)
		rows[#rows + 1] = item("short", "drive.scrollHopFee", W.L["Hop fee"], fee, fee, { room = 96, max = 16, hint = "50s" })
	end
	local seen = W.L["Only when a scroll cast is seen during a summon."] -- (row desc and tip, T.Para)
	rows[#rows + 1] = switch("drive.scrollProtection", W.L["Auto-block summon scroll abusers"], seen, seen)
	rows[#rows + 1] = field("drive.ritual", W.L["Summoning spell name"], W.L["Advanced: only if the button won't cast."],
		W.L["The summoning spell's name as your game shows it, if the button can't find it (another language). Empty: found by itself."], { hint = W.L["Found by itself"] })
	return { id = "summoning", title = heading(W.L["Driving: summoning"]), rows = rows }
end

local function crew()
	local needs = not hasTwoSavedCrew() and W.L["Save two crew members in Crew first."] or nil
	local onCallTip = W.L["For when your clickers are friends nearby. Riders see you as busy until two clickers are in your group."]
	-- (3.0.0) every Warlock of the crew summons. Whoever wants to choose does it here and nowhere else (Drive.Service's
	-- DR.ChoosesCaster); in someone's crew the captain does, and this window says so.
	local d = DR()
	local chooses, follows = call(d.ChoosesCaster) == true, crewWindow()
	local whose = follows and (chooses and W.Lf("%s chooses who summons", call(d.WhoShown, call(d.CaptainKey)) or "?")
		or W.L["Follows your driver's setting."]) or nil
	local rows = { switch("drive.chooseCaster", W.L["Choose who summons"], whose or "",
		W.L["Off: every Warlock in your crew can summon. On: you pick who summons, and in what order."], { off = whose }) }
	if chooses and not follows then
		rows[2] = { id = "whoSummons", kind = "button", title = W.L["Who summons?"], sub = "", label = W.L["Choose"], act = "whoSummons",
			tip = W.L["Pick the Warlock who summons."] }
		-- (2.9.1) the crew's Warlocks summon by Soul Shards (Drive.Service's DR.TakesTurns; shared with the crew)
		rows[3] = switch("drive.takeTurns", W.L["Take turns"], W.L["Off: the main Warlock summons until out of Soul Shards. On: the Warlock with the most Soul Shards summons next."], "")
	end
	rows[#rows + 1] = switch("drive.autoAccept", W.L["Accepting your crew's invites"], "", "")
	-- (2.6.2) off by default, needs at least 2 saved crew members
	rows[#rows + 1] = switch("drive.crewOnCall", W.L["Open with my crew on call"], needs or "", needs or onCallTip, { off = needs, find = onCallTip }) -- (the search knows it by these words also while it is off)
	-- (2.5.1) power users with several Warlocks: off by default (Drive.Service's DR.CrewParked). (3.0.0) The switch over it does this and more,
	-- so this one stands only for who has it on (from the setup too)
	rows[#rows + 1] = switch("drive.clickersOffline", W.L["Keep driving with clickers offline"], "",
			W.L["For power users: stay open and take riders while your clickers are logged out. Log them in when a rider is waiting; nothing is summoned until enough of them can click."],
			{ mark = asked(), hidden = not RowsMod.OnlyChanged("drive.clickersOffline", Mod.Value("drive.clickersOffline")) })
	return { id = "crew", title = W.L["Crew"], rows = rows }
end

-- the alert character's tip, read when it is shown: the game's own sound setting may have changed meanwhile
local function bellTip()
	local tip = W.L["A character you have logged in on another account: it flashes, beeps and shows a banner when one of your windows needs a click. Empty: off."]
	if not soundInBgOff() then return tip end
	return tip .. "\n" .. W.L["Sound in Background is off in the game's sound settings, so the bell is silent while another window is in front"]
end

-- a player with more than one account: which of the crew's windows are theirs (a switch on the Crew page), and the character that rings
local function accounts()
	local share, shareTitle = Mod.Value("drive.shareNotes"), W.L["Sharing notes with your own accounts"]
	return { id = "accounts", title = W.L["My other account"], rows = {
		{ id = "ownWindow", kind = "button", title = W.L["My own window"], sub = W.L["Share customer notes with this window and see the chat requests it hears. Only mark your own characters."],
			label = W.L["Crew"], act = "ownWindow", tip = W.L["Who summons and clicks with you. Add friends or your own other characters."],
			find = W.L["bell alert alt multibox account test forget crew"], off = not share and W.Lf("%s: off.", shareTitle) or nil },
		switch("drive.shareNotes", shareTitle, "", ""),
		field("drive.bell", W.L["Alert character"], W.L["A character on another account."], bellTip(), { max = 40, hint = W.L["Name-Realm (empty: off)"],
			extra = { id = "drive.bellTest", label = W.L["Test"], act = "bellTest", tip = W.L["Sends one test alert to your alert character: it should flash, beep and show a banner."] } }),
		switch("drive.alertWindow", W.L["This is my alert window"], "",
			W.L["On: this window takes the first crew hello only from your own driver, so nobody else can make your alert ring. Turn it on in the window you keep for alerts."],
			{ extra = { id = "drive.bellForget", label = W.L["Forget"], act = "bellForget",
				tip = W.L["On your alert character: forget which drivers it listens to (it learns again from the next hello)."] } }),
	} }
end

local function bigButton()
	local msTip = W.L["Makes the driving window (the console under the big button) smaller or bigger. Medium is the big button's own size."]
	local showTip = W.L["Shows the floating big button (with the mini list under it) while the Wuber window is closed."]
	local allTip = showTip .. " " .. W.L["Keeps the big button on screen while you're closed and whether or not anyone is in your list."]
	return { id = "button", title = heading(W.L["Driving: the big button"]), rows = {
		choice("drive.onScreen", W.L["Big button on screen"], "", allTip, { choices = {
			{ value = "always", label = W.L["Always"], tip = allTip },
			{ value = "waiting", label = W.L["When riders wait"], tip = showTip },
			{ value = "wuber", label = W.L["Only in Wuber"], tip = W.L["Hidden when Wuber is closed."] },
		} }),
		{ id = "drive.scale", kind = "letGo", title = W.L["Big button size"], sub = W.L["Fit: sized for your window"], value = Mod.Value("drive.scale"),
			tip = W.L["Makes the floating big button bigger or smaller. Fit window sizes it for small screens."], min = 0.5, max = 3, step = 0.1, widest = 60,
			format = function(v) return math.floor(v * 100 + 0.5) .. "%" end,
			extra = { id = "drive.fit", label = W.L["Fit"], act = "fitButton", tip = W.L["Sizes the big button for your game window by itself (good for small screens)."] } },
		-- (2.9.0) the console under the floating button has its own size on top of the button's: Medium is the button's own
		choice("drive.miniSize", W.L["Driving window size"], W.L["The console under the big button."], msTip, { choices = {
			{ value = "small", label = W.L["Small"], tip = msTip },
			{ value = "medium", label = W.L["Medium"], tip = W.L["The big button's own size."] },
			{ value = "large", label = W.L["Large"], tip = msTip },
		}, extra = { id = "drive.miniSizeReset", label = W.L["Reset"], act = "resetDriveSize", tip = W.L["Puts the driving window back to Medium: the big button's own size."] } }),
		switch("drive.locked", W.L["Lock the big button"], W.L["No moving it by accident."], W.L["Locked: shift-drag doesn't move the floating big button."], {
			extra = { id = "drive.resetPos", label = W.L["Reset place"], act = "resetPlace", tip = W.L["Puts the floating big button back where it starts."] } }),
		{ id = "commands", kind = "text", title = W.L["Driving"], sub = W.L["Typed commands: /wuber drive help"] },
	} }
end
function PAGES.drivingAdv()
	return { publicChat(), price(), inviting(), whispersAndTrades(), summoning(), crew(), accounts(), ridersAndNotes(), bigButton() }
end

-- Mod.Data("driving" | "drivingAdv") -> what a page shows (see RowsMod.Page)
function Mod.Data(page) return { groups = PAGES[page]() } end

-- [acts]
local function setOpt(key, v)
	local d = DR()
	if type(d.SetOpt) == "function" then call(d.SetOpt, key, v) else dopts()[key] = v end
	W.Fire("SETTINGS", "drive." .. key)
end
local function setChar(key, v, fires)
	local c = char()
	c[key] = v
	W.Fire("SETTINGS", fires or key)
end
local function btnChanged()
	local B = DR().Button
	if type(B) == "table" and type(B.Refresh) == "function" then call(B.Refresh) end
	W.Fire("SETTINGS", "drive.button")
end
local function beacon() if type(W.SendBeacon) == "function" then call(W.SendBeacon) end end
local function empty(text) return not text:find("%S") end
-- a price as it was typed: put gets the copper (nil: the box was emptied); something that is no price changes nothing
local function typedPrice(text, put)
	text = S(text) or ""
	local copper = not empty(text) and W.ParseMoney(text) or nil
	if not copper and not empty(text) then return false, "price", W.Lf("That isn't a price. Try %s or %s.", W.Money(W.MIN_PRICE), W.Money(15000)) end
	put(copper)
end

-- how a setting is saved when it is not simply its own key
local SAVE = {
	advertOnline = function(on) set("advertOnline", on) end,
	ridersWaiting = function(on) set("ridersWaiting", on) end,
	bgAlerts = function(on) set("bgAlerts", on or nil) end,
	groupFinder = function(on) set("groupFinder", on) end,
	badge = function(id)
		setChar("badge", id == "\0founder" and "" or id) -- (the crown: no pick, it shows by itself)
		beacon()
	end,
	starter = function(on)
		setChar("starter", on)
		beacon()
	end,
	driverNote = function(text)
		if empty(S(W.Plain(text)) or "") then
			st.noteWhy = nil
			return setChar("driverNote", nil) -- emptied: no note, nothing new is sent
		end
		local clean, why = W.DriverList.CleanNote(text)
		st.noteWhy = not clean and (LISTWORDS.noteWhy[why or "none"] or LISTWORDS.noteWhy.other) or nil
		if not clean then return false, "refused" end -- (the saved note stays; why stands under the box)
		setChar("driverNote", clean) -- the next regular beacon carries it (no send now)
	end,
	["drive.autoPublic"] = function(on)
		local d = DR()
		if not on or type(d.SetAutoPublic) ~= "function" then return setOpt("autoPublic", on) end
		local res = call(d.SetAutoPublic, true, function() UI.UpdateSettings() end)
		if res == "asked" then return false, "asked" end -- (the switch stands at off until the answer is Yes)
		-- (review #6) no popup to ask with: say so, as /wuber drive market does
		if res == nil then return false, "noask", W.L["Invite public chat riders: off (the warning can't be shown right now)."] end
	end,
	["drive.autoReply"] = function(on)
		if not Mod.Value("drive.watchPublic") then return false, "off" end
		setOpt("autoReply", on)
	end,
	["drive.answerPortals"] = function(on)
		if dopts().autoReply == false then return false, "off" end
		setOpt("answerPortals", on)
	end,
	["drive.crewOnCall"] = function(on)
		if not hasTwoSavedCrew() then return false, "off" end
		setOpt("crewOnCall", on)
	end,
	["drive.maxGroup"] = function(v)
		v = math.floor((N(v) or 2) + 0.5)
		setOpt("maxGroup", v > 2 and v or 0)
	end,
	["drive.wuberHourAuto"] = function(on)
		local d = DR()
		if type(d.WuberHourSetAuto) == "function" then call(d.WuberHourSetAuto, on) else setChar("wuberHourAuto", on) end
	end,
	["drive.skipLowOffers"] = function(on)
		local f = st.controls and st.controls["drive.lowestPrice"]
		if on and f and f.focused then Try(f.edit, "ClearFocus") end -- (a price still being typed is saved first: saved later it would switch this off again)
		setOpt("skipLowOffers", on)
	end,
	["drive.lowestPrice"] = function(text)
		return typedPrice(text, function(copper)
			if copper == 0 then copper = nil end -- (SetLowestPrice: 0 is an empty box)
			if not copper and Mod.Value("drive.lowestPrice") == "" then return end -- (left as empty as it was)
			call(DR().SetLowestPrice, copper)
			setOpt("skipLowOffers", copper == nil)
			W.Fire("SETTINGS", "drive.lowestPrice")
		end)
	end,
	["drive.scrollHopFee"] = function(text)
		return typedPrice(text, function(copper) setOpt("scrollHopFee", copper or 5000) end)
	end,
	["drive.chooseCaster"] = function(on)
		if crewWindow() then return false, "captain" end
		setOpt("chooseCaster", on)
	end,
	["drive.kickAfter"] = function(v)
		if crewWindow() then
			UI.Toast(W.L["Follows your driver's setting."], "warn")
			return false, "captain"
		end
		dopts().kickNow = (v == "now")
		setOpt("kickAfter", v ~= "off")
	end,
	["drive.leavers"] = function(v)
		setOpt("autoBlock", v ~= "off")
		if v ~= "off" then setOpt("tellBlocked", v == "tell") end
	end,
	["drive.adEvery"] = function(v) setOpt("adEvery", v > 0 and v < 15 and 15 or v) end,
	["drive.lineTest"] = function(text) st.lineTest.text = S(text) or "" end,
	["drive.lineTestSource"] = function(v) st.lineTest.source = v == "whisper" and "whisper" or "public" end,
	["drive.scale"] = function(v)
		local d = DR()
		if type(d.SetScale) == "function" then call(d.SetScale, v) else btn().scale, btn().sizeSet = v, true end
		btnChanged()
	end,
	["drive.miniSize"] = function(v) if UI.SetDriveSize then UI.SetDriveSize(v) end end,
	["drive.locked"] = function(on)
		btn().locked = on
		btnChanged()
	end,
	["drive.onScreen"] = function(v)
		local b = btn()
		b.shown = v ~= "wuber"
		if v ~= "wuber" then b.keepClosed = v == "always" end
		btnChanged()
	end,
	["drive.bell"] = function(name)
		local d = DR()
		if type(d.BellSet) ~= "function" then return end
		local ok, why = call(d.BellSet, name)
		if ok == false and why then return false, "bell", tostring(why) end
	end,
	["drive.alertWindow"] = function(on)
		local d = DR()
		if type(d.SetAlertWindow) == "function" then call(d.SetAlertWindow, on) else setChar("alertWindow", on) end
	end,
	["drive.showPass"] = function(on)
		if crewWindow() then return false, "captain" end
		setOpt("showPass", on)
	end,
}
for _, which in ipairs({ "after", "off" }) do
	SAVE[which == "after" and "drive.regularsAfter" or "drive.regularsOff"] = function(text)
		call(DR().SetRegularsPart, which, tonumber(((S(text) or ""):gsub("%s", ""))))
		W.Fire("SETTINGS", "drive.regulars")
	end
end

local function afterFight()
	if not inCombat() then return false end
	UI.Toast(W.L["After the fight"], "warn")
	return true
end
Mod.Acts = {
	-- { id =, on = } or { id =, value = }: one setting, saved at once
	set = function(a)
		local v, key = a.value, a.id:match("^drive%.(.+)$")
		if v == nil then v = a.on and true or false end
		if SAVE[a.id] then return SAVE[a.id](v) end
		if not key then return RowsMod.Acts.set(a) end -- (a feature's own rows)
		setOpt(key, v)
	end,
	setup = function()
		local d = W.Driver
		if type(d) == "table" and type(d.ShowSetup) == "function" then call(d.ShowSetup, "again") end
	end,
	-- the Drive tab's Crew page: each member with Wuber has the switch "This is my own character" there
	whoSummons = function()
		if call(DR().ChoosesCaster) ~= true or crewWindow() then return false, "changed" end -- (switched off meanwhile)
		if type(W.Driver) ~= "table" or UI.Show("Drive") == false then return false, "hidden" end
		return W.Driver.ShowScreen("wizard", 3)
	end,
	ownWindow = function()
		if type(W.Driver) ~= "table" or UI.Show("Drive") == false then return false, "hidden" end
		return W.Driver.ShowScreen("crew")
	end,
	-- { key = "SHIFT-F5" }, or false: none
	setKey = function(a)
		local d, key = DR(), a.key or nil
		if type(d.SetKey) == "function" then call(d.SetKey, key) else btn().key = key end
		if key then UI.Toast(W.Lf("The big button is on %s", key), "info") end
	end,
	keyInFight = function() return afterFight() end,
	askReset = function() open.reset = true end,
	keepEarnings = function() open.reset = nil end,
	resetEarnings = function()
		open.reset = nil
		local d = DR()
		if type(d.ResetEarnings) == "function" then call(d.ResetEarnings) end
		UI.Toast(W.L["Earnings reset to 0."], "info")
		UI.UpdateSettings()
	end,
	fitButton = function()
		local d = DR()
		if type(d.SetScale) == "function" then call(d.SetScale, nil) else btn().sizeSet = false end
		btnChanged()
	end,
	resetDriveSize = function()
		local saved = db().miniScale
		if UI.SetDriveSize then UI.SetDriveSize("medium") end
		resetDone(saved ~= nil and 1 or 0, function() set("miniScale", saved) end, W.L["The driving window is back to Medium"]) -- (the Undo toast's line)
	end,
	resetPlace = function()
		if afterFight() then return false, "fight" end
		local d = DR() -- (decisions N) the place is kept only in the Undo (this character's: Drive.Button)
		local was = type(d.PlacedPosition) == "function" and d.PlacedPosition() or nil
		call(d.ResetPosition)
		resetDone(was ~= nil and 1 or 0, function()
			if type(d.SetPlacedPosition) == "function" then call(d.SetPlacedPosition, was) end
			btnChanged()
		end, W.L["The big button is back in place"])
	end,
	bellTest = function()
		local ok, why = call(DR().BellTest)
		if ok and why == "here" then return end -- this is the alert character: the banner is the answer
		UI.Toast(ok and W.L["Test sent"] or (S(why) or W.L["No alert character set"]), ok and "info" or "warn")
	end,
	bellForget = function()
		call(DR().BellForget)
		UI.Toast(W.L["Forgotten"], "info")
	end,
}

-- may Wuber keep a key press from the game now (not in a battleground or arena match)
local function mayHoldKeys() return not W.Restricted() end

-- [draw]
local LINE, GAP, BADGE = 32, 10, 36
local MAKERS = {}

-- words wrapped in this width -> their height
local function wrapped(p, w, words)
	p.paraW, p.paraSlack, p.paraTight = w, 1, true
	p:SetWidth(w)
	return p:SetPara(words)
end
-- a frame for more than one control under a row's words; rows = { { control, height or nil: its own Fit } ... } from the top
local function stack(r, rows)
	local part = CreateFrame("Frame", nil, r)
	function part.Fit(self, w)
		local y, gap = 0, 0
		for _, one in ipairs(rows) do
			local f, h = one[1], one[2]
			if f.SetPara then -- (words: none, no line)
				h = wrapped(f, w, f.words or "")
				f:SetShown((f.words or "") ~= "")
			else h = f:Fit(w) or h end
			if f:IsShown() then
				T.PlaceOnce(f, "TOPLEFT", self, "TOPLEFT", 0, -(y + gap))
				y, gap = y + gap + h, one.gap or GAP
			end
		end
		self:SetSize(w, math.max(1, y))
		return math.max(1, y)
	end
	return part
end
local function line(r, words, colour)
	local p = T.Para(r, "caption", colour or "muted", 100, "regular")
	p.words = words
	return p
end
-- a box whose words are the setting id (page:Do saves them)
local function box(r, page, o)
	local f = T.Field(r, page:Room(r), LINE, { max = o.max, placeholder = o.hint or "", size = o.size or "sub",
		get = function() return Mod.Value(o.id) end, onCommit = function(text) page:Do(o.id, "value", text) end })
	T.Tip(f.edit, o.title, o.tip)
	if o.size == "caption" then -- (a long list shows whole: smaller words, nearer the ends)
		f.edit:ClearAllPoints()
		f.edit:SetPoint("TOPLEFT", f, "TOPLEFT", 10, 0)
		f.edit:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 0)
	end
	f.get, f.row = function() return Mod.Value(o.id) end, r
	st.controls[o.id] = f
	return f
end

-- a short box at the right of the row's words, where the switches stand
function MAKERS.short(r, it, page)
	local f = box(r, page, { id = it.id, max = it.max, hint = it.hint, title = it.title, tip = it.tip })
	f:SetWidth(it.room)
	f.stands = false -- (nothing under the words)
	r.rightFrame, r.rightW = f, it.room
	return f
end
-- the row's small button on the same line as part -> the room left for it
local function beside(r, part, w)
	local b = r.extra
	b.stands = false
	T.PlaceOnce(b, "LEFT", part, "RIGHT", 8, 0)
	return w - 8 - b:GetWidth()
end

-- a slider that counts when it is let go
function MAKERS.letGo(r, it, page)
	local part = CreateFrame("Frame", nil, r)
	local s = T.Slider(part, page:Room(r), { min = it.min, max = it.max, step = it.step, value = it.value, labelW = it.widest, live = false,
		format = it.format, onChange = function(v) page:Do(it.id, "value", v) end })
	s.holder:SetPoint("TOPLEFT", part, "TOPLEFT", 0, 0)
	T.Tip(s, it.title, it.tip)
	st.controls[it.id] = s
	function part.Fit(self, w)
		if r.extra then w = beside(r, self, w) end
		self:SetSize(w, 24)
		return math.max(s:Fit(w), r.extra and r.extra:GetHeight() or 0)
	end
	function part.Sync(_, now) if not s.pending and math.abs((s.value or 0) - now.value) > 0.001 then s:Set(now.value) end end
	return part
end

-- a choice whose words stand closer to their edges, so three longer ones still fit side by side
function MAKERS.choices(r, it, page)
	local s = T.Segmented(r, it.choices, it.value, function(v) page:Do(it.id, "value", v) end, page:Room(r), 30, { pad = 7 })
	st.controls[it.id] = s
	local fit = s.Fit
	function s.Fit(self, w)
		local h = r.extra and fit(self, beside(r, self, w)) or nil
		if h and h <= 30 then return h end
		if h then r.extra.stands = true end -- (no room beside the choices: under them)
		return fit(self, w)
	end
	function s.Sync(self, now) if self.value ~= now.value then self:SetValue(now.value) end end
	return s
end

-- (round 13, I2) a badge in the picker turns only when chosen or under the mouse; else face-on, still
function Mod.badgeMotion(b)
	local p = b and b.preview
	if p and type(p.SetStill) == "function" then pcall(p.SetStill, p, not (b.chosen or b.hover)) end
end
local function badgeTile(part, c, page)
	local b = CreateFrame("Button", nil, part)
	b:SetSize(BADGE, BADGE)
	b.bg = T.Circle(b, BADGE, "panel", "BACKGROUND")
	b.bg:SetPoint("CENTER", b, "CENTER")
	-- the ring of the chosen one, and of the others: a texture each, shown or hidden
	b.ring, b.ringOff = T.Tex(b, "ring", "BORDER"), T.Tex(b, "ring", "BORDER")
	for _, ring in ipairs({ b.ring, b.ringOff }) do
		ring:SetSize(BADGE + 4, BADGE + 4)
		ring:SetPoint("CENTER", b, "CENTER")
	end
	b.ring:Hide()
	b.id, b.badgeName, b.founder = c.id, c.name, c.founder
	if c.founder then b.preview = T.Crown(b, BADGE - 6, "settings")
	elseif c.id == "" then
		b.icon = T.Icon(b, "close", 16, "muted", "ARTWORK")
		b.icon:SetPoint("CENTER", b, "CENTER")
	else b.preview = T.DriverBadge(b, c.id, BADGE - 6) end
	if b.preview then b.preview:SetPoint("CENTER", b, "CENTER") end
	Mod.badgeMotion(b)
	b:RegisterForClicks("LeftButtonUp")
	safeScript(b, "OnEnter", function(self) self.hover = true Mod.badgeMotion(self) end)
	safeScript(b, "OnLeave", function(self) self.hover = nil Mod.badgeMotion(self) end)
	T.Press(b)
	safeScript(b, "OnClick", function(self)
		page:Do("badge", "value", self.id)
		A.Pop(self, 0.3)
	end)
	T.Tip(b, c.name, c.tip)
	-- one colour call: the game drops a second change of a texture's alpha made while the window's opening fade plays
	function b.Paint(self)
		self.ring:SetVertexColor(T.RGB("glow"))
		self.ringOff:SetVertexColor(T.RGB(self.founder and "gold" or "line", self.founder and 0.35 or 0.6))
		self.bg:SetVertexColor(T.RGB(self.chosen and "raised" or "panel"))
	end
	return b
end
-- every badge whole, in as many lines as they need, and the chosen one's name under them (decisions H)
function MAKERS.badges(r, it, page)
	local part = CreateFrame("Frame", nil, r)
	local tiles = {}
	for i, c in ipairs(it.choices) do tiles[i] = badgeTile(part, c, page) end
	local name = T.Text(part, "caption", "muted", "LEFT", "regular")
	st.badges, st.badgeName, st.badgeRow = tiles, name, r
	function part.Fit(self, w)
		local n, room = #tiles, w - 4 -- (the ring is 4 wider than the badge)
		local per = math.max(1, math.min(n, math.floor((room - BADGE) / (BADGE + 6)) + 1))
		local gap = per > 1 and math.min(44, (room - BADGE) / (per - 1)) or 0
		for i, b in ipairs(tiles) do
			T.PlaceOnce(b, "TOPLEFT", self, "TOPLEFT", 2 + (i - 1) % per * gap, -2 - math.floor((i - 1) / per) * (BADGE + 8))
		end
		local y = math.ceil(n / per) * (BADGE + 8) + 2
		T.PlaceOnce(name, "TOPLEFT", self, "TOPLEFT", 0, -y)
		name:SetWidth(w)
		self:SetSize(w, y + 16)
		return y + 16
	end
	function part.Sync(_, now)
		for _, b in ipairs(tiles) do
			b.chosen = b.id == now.value
			b.ring:SetShown(b.chosen)
			b.ringOff:SetShown(not b.chosen)
			b:Paint()
			if b.chosen then name:SetText(b.badgeName) end
			Mod.badgeMotion(b)
		end
	end
	T.OnTheme(part, function() for _, b in ipairs(tiles) do b:Paint() end end)
	return part
end

-- "press a key" for the big button: Set waits for one key, Clear takes it away
-- Mod.KeyButton(r, take, st) -> the button "Set", and what ends its capture: the next key pressed goes to take("SHIFT-F5"), Esc is none.
-- r: the part whose hiding ends it. st: where it says that it is capturing. Used by the row here and by the driver's price sheet.
local captures = {} -- (what ends each of them: a fight does)
function Mod.KeyButton(r, take, st)
	st = st or {}
	local setB = T.Pill(r, W.L["Set"], "dark", math.max(RowsMod.pillW(W.L["Set"], 84, 30), RowsMod.pillW(W.L["Press..."], 84, 30)), 30)
	local cap = CreateFrame("Frame", nil, r)
	cap:SetAllPoints(r)
	cap:EnableKeyboard(false)
	-- Clear, hiding Settings and the start of a fight all end a capture the player walked away from
	local function cancelCapture()
		if not st.capturing then return end
		st.capturing = nil
		Try(cap, "EnableKeyboard", false)
		setB:SetLabel(W.L["Set"])
	end
	captures[#captures + 1] = cancelCapture
	-- (#203) a press anywhere but on Set ends a capture the player walked away from: the keyboard goes back to the game
	pcall(cap.RegisterEvent, cap, "GLOBAL_MOUSE_DOWN")
	safeScript(cap, "OnEvent", function()
		if not st.capturing then return end
		local foci
		if type(GetMouseFoci) == "function" then
			local okf, list = pcall(GetMouseFoci)
			if okf and type(list) == "table" then foci = list end
		elseif type(GetMouseFocus) == "function" then
			local okf, one = pcall(GetMouseFocus)
			if okf and one then foci = { one } end
		end
		for _, fr in ipairs(foci or {}) do if fr == setB then return end end
		cancelCapture()
	end)
	safeScript(cap, "OnHide", cancelCapture)
	safeScript(setB, "OnClick", function()
		if UI.Act(Mod, "keyInFight") then return end
		st.capturing = true
		setB:SetLabel(W.L["Press..."])
		Try(cap, "EnableKeyboard", true)
		-- off is a new frame's own value, so nothing is lost where the game does not allow it
		if mayHoldKeys() then Try(cap, "SetPropagateKeyboardInput", false) end
	end)
	safeScript(cap, "OnKeyDown", function(_, key)
		key = S(key)
		if not st.capturing or not key then return end
		if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then return end
		cancelCapture()
		if key == "ESCAPE" then return end
		local mods = ""
		if call(IsAltKeyDown) == true then mods = mods .. "ALT-" end
		if call(IsControlKeyDown) == true then mods = mods .. "CTRL-" end
		if call(IsShiftKeyDown) == true then mods = mods .. "SHIFT-" end
		take(mods .. key)
	end)
	-- the client turns keyboard input ON for a frame once OnKeyDown is set (and propagate is off), so the cover would eat every
	-- key: switch it off AFTER the script is set, and again whenever the row shows (only a capture takes keys)
	Try(cap, "EnableKeyboard", false)
	safeScript(cap, "OnShow", function() if not st.capturing then Try(cap, "EnableKeyboard", false) end end)
	T.Tip(setB, W.L["Set a key"], W.L["Click, then press the key you want (Shift, Ctrl or Alt with it is fine). Esc cancels."])
	return setB, cancelCapture
end
function MAKERS.key(r, it, page)
	local part = CreateFrame("Frame", nil, r)
	local setB, cancelCapture = Mod.KeyButton(r, function(key) page:Do(it.id, "key", key) end, st)
	local clear = T.Pill(r, W.L["Clear"], "dark", RowsMod.pillW(W.L["Clear"], 72, 30), 30)
	st.keyRow = r
	safeScript(clear, "OnClick", function()
		cancelCapture()
		page:Do(it.id, "key", false)
	end)
	T.Tip(clear, W.L["Clear"], W.L["No key for the big button."])
	st.controls[it.id] = setB
	function part.Fit(self, w)
		self:SetSize(w, 30)
		T.PlaceOnce(setB, "LEFT", self, "LEFT", 0, 0)
		T.PlaceOnce(clear, "LEFT", setB, "RIGHT", 8, 0)
		return 30
	end
	return part
end

-- the open question comes whole into the view
local function reveal(r)
	if not (st.clip and st.scrollMax) then return end
	local ct, rb, room = N(call(st.content.GetTop, st.content)), N(call(r.GetBottom, r)), N(st.clip:GetHeight()) or 0
	if not (ct and rb and room > 0) then return end
	local bottom = ct - rb + 8
	if bottom > (st.scroll or 0) + room then
		local to = bottom - room
		-- (and no other row is cut in two at the top edge: its button there would lie half under the head)
		for _, card in ipairs(r.group and { r.group } or {}) do
			for _, o in ipairs(card.rows) do
				local up, down = N(call(o.GetTop, o)), N(call(o.GetBottom, o))
				if o ~= r and o:IsVisible() and up and down and ct - up < to and ct - down > to then to = ct - down break end
			end
		end
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax, to))
		st.scroll = st.scrollTarget
		T.PlaceOnce(st.content, "TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
	end
end
-- the question under "Reset my earnings": the row's own button goes while it is open
function MAKERS.button(r, it, page)
	if it.id ~= "drive.resetEarnings" then return nil end
	local part = CreateFrame("Frame", nil, r)
	part.stands = false
	part.text = T.Para(part, "sub", "white", 100, "regular")
	part.text:SetPoint("TOPLEFT", part, "TOPLEFT", 0, 0)
	part.yes = T.Pill(part, W.L["Reset"], "danger", RowsMod.pillW(W.L["Reset"], 76, 30), 30)
	part.cancel = T.Pill(part, W.L["Cancel"], "dark", RowsMod.pillW(W.L["Cancel"], 76, 30), 30)
	T.Tip(part.yes, W.L["Reset"], it.tip)
	T.Tip(part.cancel, W.L["Cancel"], W.L["Closes without changing anything."])
	local function act(name)
		UI.Act(Mod, name)
		page:Sync()
	end
	safeScript(part.yes, "OnClick", function() act("resetEarnings") end)
	safeScript(part.cancel, "OnClick", function() act("keepEarnings") end)
	function part.Fit(self, w)
		local y = wrapped(self.text, w, page.items[it.id].question) + GAP
		T.PlaceOnce(self.yes, "TOPLEFT", self, "TOPLEFT", 0, -y)
		if self.yes:GetWidth() + 8 + self.cancel:GetWidth() <= w then T.PlaceOnce(self.cancel, "LEFT", self.yes, "RIGHT", 8, 0)
		else
			T.PlaceOnce(self.cancel, "TOPLEFT", self.yes, "BOTTOMLEFT", 0, -6)
			y = y + 36
		end
		self:SetSize(w, y + 30)
		return y + 30
	end
	function part.Sync(self, now)
		self.stands = now.asking == true
		self:SetShown(self.stands)
		r.button:SetShown(not self.stands)
	end
	page.frame:HookScript("OnHide", function() if part.stands then act("keepEarnings") end end)
	st.resetEarningsRow, st.resetEarningsConfirm, st.resetEarningsText = r, part, part.text
	st.resetEarningsYes, st.resetEarningsCancel = part.yes, part.cancel
	st.resetEarningsOpen = function()
		act("askReset")
		UI.LayoutSettings()
		reveal(r)
	end
	st.resetEarningsClose = function() act("keepEarnings") end
	return part
end

-- a box for a long list of words
function MAKERS.words(r, it, page)
	local f = box(r, page, { id = it.id, max = 120, title = it.title, tip = it.tip, size = "caption" })
	function f.Fit(self, w)
		self:SetWidth(w)
		return LINE
	end
	return f
end

function MAKERS.riderNote(r, it, page)
	local f = box(r, page, it)
	f.pub, f.stat = line(r, it.seen), line(r, "", "red")
	local part = stack(r, { { f, LINE, gap = 6 }, { f.pub, gap = 4 }, { f.stat } })
	function part.Sync(_, now)
		f:Sync()
		f.pub.words, f.stat.words = now.seen, now.warn
		f.stat:SetText(now.warn)
	end
	-- (why a note was refused goes with the page: the saved one stands there again when the player comes back)
	page.frame:HookScript("OnHide", function() if st.noteWhy then st.noteWhy, page.stale = nil, true end end)
	return part
end

function MAKERS.channels(r, it, page)
	local rows, boxes = {}, {}
	for i, o in ipairs(it.boxes) do
		boxes[i] = box(r, page, { id = o.id, max = 120, title = o.label, tip = o.tip, size = "caption" })
		rows[#rows + 1], rows[#rows + 2] = { line(r, o.label), gap = 4 }, { boxes[i], LINE }
	end
	local part = stack(r, rows)
	function part.Sync() for _, f in ipairs(boxes) do f:Sync() end end
	return part
end

function MAKERS.tester(r, it, page)
	local seg = T.Segmented(r, it.choices, it.source, function(v) page:Do("drive.lineTestSource", "value", v) end, page:Room(r), 30)
	st.controls["drive.lineTestSource"] = seg
	local f = box(r, page, { id = "drive.lineTest", max = 200, hint = it.hint, title = it.title, tip = it.tip })
	local result = line(r, "")
	local part = stack(r, { { seg, 30 }, { f, LINE, gap = 6 }, { result } })
	function part.Sync(_, now)
		if seg.value ~= now.source then seg:SetValue(now.source) end
		f:Sync()
		result.words, st.lineTestShown = now.result, now.result
		result:SetText(now.result)
	end
	return part
end

-- a control that can't be used now looks so; its row's line says why
local function lock(id, on)
	local c = st.controls[id]
	c.disabled = on or false
	c:SetAlpha(on and 0.4 or 1)
	if c.edit then
		Try(c.edit, "EnableMouse", not on)
		if on then Try(c.edit, "ClearFocus") end
	end
end

Mod.lock = lock

local function marks(page) -- the rows the setup asks about too
	for _, card in ipairs(page.order) do
		for _, r in ipairs(card.rows) do if (r.markLineText or "") ~= "" then st.youDecideRows[#st.youDecideRows + 1] = r end end
	end
end
-- The two pages of Driving (UI.Settings.Panel calls each with its makePage(page, advanced)), each made when this player first has it: the
-- one for everybody who drives, and Advanced mode's, by far the bigger one
function Mod.buildDrivingPage(makePage)
	open.reset = nil
	st.notes = st.notes or {}
	st.drive = makePage("driving", false)
	st.secY.driving = { st.drive, 0 }
	local p = RowsMod.Page(st.drive, Mod, "driving", MAKERS)
	st.resetEarningsRow.button:HookScript("OnClick", function() -- (after the button's own click: the question is open)
		if not st.resetEarningsConfirm.stands then return end
		UI.LayoutSettings()
		reveal(st.resetEarningsRow)
	end)
	st.notes.autoInvite = { text = p.rows["drive.autoInvite"].note }
	st.youDecideRows = {}
	marks(p)
end
function Mod.buildDrivingAdv(makePage)
	st.driveAdv = makePage("driving", true)
	local a = RowsMod.Page(st.driveAdv, Mod, "drivingAdv", MAKERS)
	-- the notes and marks by the names the rest of Settings knows them by
	st.notes.autoReply, st.driveCmd = { text = a.rows["drive.autoReply"].note }, a.rows.commands.sub
	marks(a)
	st.controls["drive.kickAfter"].get = nil -- (UI.UpdateSettings sets every control with a get in its list as a switch)
	T.Tip(st.controls["drive.bell"].edit, W.L["Alert character"], bellTip)
	local starter = a.rows.starter
	function a:onPlace()
		st.bellY = self:RowTop("drive.bell") -- (OpenSettings("bell"))
		lock("drive.kickAfter", self.items["drive.kickAfter"].locked)
	end
	-- the Wuber Helper's note under the starter list's row is UI.Settings.Panel's (syncStarterNote): it follows the page's width here
	function a:onWidth(width)
		local f = starter.below
		if f and f.text then
			local room = width - PAD * 2 - starter.textX - T.ROW.pad
			f:SetWidth(room)
			f:SetHeight(wrapped(f.text, room, st.starterNoteText or ""))
		end
	end
	if type(RowsMod.syncStarterNote) == "function" then RowsMod.syncStarterNote() end
	a:Sync()
end

local function syncPages()
	if not st.panel then return end
	for _, arg in ipairs({ "driving", "drivingAdv" }) do
		local p = RowsMod.Shown(arg, Mod)
		if p then p:SyncSeen() end
	end
end
-- [end]

-- a setting of these pages was changed somewhere else, or by a click here; the crew too decides what can be switched
local HERE = { advertOnline = true, ridersWaiting = true, bgAlerts = true, groupFinder = true, badge = true, starter = true, driverNote = true,
	wuberHourAuto = true, alertWindow = true, miniScale = true }
W.Listen("SETTINGS", function(key)
	if type(key) == "string" and (HERE[key] or key:sub(1, 6) == "drive.") then syncPages() end
end)
W.Listen("DRIVE_CREW", syncPages)
-- a fight starting ends a key capture (the keyboard is not ours to hold in combat)
W.On("PLAYER_REGEN_DISABLED", function() for _, cancel in ipairs(captures) do cancel() end end)

-- (2.8.0) the gold mark over a row of the older kind (RowsMod.noteUnder calls it): returns the y under it, grown by the mark
function Mod.markYouDecide(ctl, y)
	local r = ctl and (ctl.row or ctl)
	if not (r and r.group and type(r.SetMark) == "function") then return y end
	local before = N(r.layH) or 0
	r:SetMark(W.L["You Drive, You Decide"])
	r.group:Layout()
	local extra = (N(r.layH) or before) - before
	r.group.nextY = r.group.nextY + extra
	return y + extra
end
RowsMod.markYouDecide = Mod.markYouDecide

-- the old names (these stood here; UI.Settings.Rows and UI.Settings.ThemePicker load before this file)
RowsMod.dopts, RowsMod.btn = dopts, btn
Mod.syncRealmType, Mod.syncSizes = LookMod.syncRealmType, LookMod.syncSizes
function Mod.SetRealmTypePickerOpen(want) if LookMod.SetRealmTypePickerOpen then return LookMod.SetRealmTypePickerOpen(want) end end
