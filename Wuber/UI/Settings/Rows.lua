-- Module: UI.Settings.Rows
-- Purpose: what the pages of Settings are made of, and the pages Riding, Map, Sound and effects, the check and the footer of This
--   window. (3.0.0) A page is drawn from its data: Mod.Page(frame, mod, arg) asks mod.Data(arg) for groups of rows, every click is an act
--   of mod.Acts, and the page follows what is saved (Sync), rows that come and go, and another width (Fit). Its chapter below says how
--   a row is written. The older way (row, toggleRow, section ... each at a y) stands beside it for the pages still made that way.
-- API: UI.settings, Mod.Page, Mod.Shown, Mod.SyncPages, Mod.Refit, Mod.AskLayout, Mod.Data, Mod.Value, Mod.FeatureItems, Mod.HasEmblem, Mod.CheckData, Mod.Acts
-- Internals: PAGES, ON, OFF, VALUE, SAVE (how each setting of the pages here is read and saved); Page (Sync, Fit, FitStep, Place, RowTop, Do), PARTS,
--   PAGE, heading, makeRow, paintRow, fitParts; NOTES, KEYWORDS (the search's hidden words), LISTWORDS, SENDING (what Wuber sends, and how
--   much: its numbers are the code's), index, headingText; section, groupAt, row, grow, segHeight, fitNoteUnderPara, noteUnder,
--   toggleRow, buttonRow, fieldRow, attachSwitchButton, ridersWaitingRow and bgAlertsRow (the two alert rows Driving
--   shows), featureRows (Driving and This window call it), sendingRow, resetDone ("3 settings reset." with Undo for 10 s);
--   buildRidingPage, buildMapPage, buildSoundPage, buildCheckPage, buildAboutPage (UI.Settings.Panel calls them), showCheck, layCheck,
--   viewCheck, syncRiding, syncUpdates, friendlyPlatesOn, turnOnPlates, hiddenCount, aboutText;
--   set from outside: markYouDecide (UI.Settings.Pages; noteUnder calls it), syncStarterNote and sync8 (UI.Settings.Panel), and the old
--   names of what moved to UI.Settings.Pages (Driving) and UI.Settings.ThemePicker (This window)
-- Uses: UI.Kit
-- Later: UI.Tips (IsOn, SetOn: the Tips switch), UI.Settings.Panel (linesFor), FX.Emblem (W.Emblem: the Pioneer emblem rows),
--   UI.Rider.ListBar (SetFreeOnly)
-- Events: listens Listen NEWER_VERSION, FONT_READY, TEXT_SCALE; fires SETTINGS
-- Standalone: no
-- Test: tests/ui/settings/rows_test.lua
-- Also tested in: tests/v3_setrows/toolkit_test.lua (Mod.Page), tests/v3_setrows/data_test.lua (Data, Value, Acts), tests/v3_setrows/screen_test.lua
-- From: UI_Settings.lua 1-582 (Wuber 2.2.1); the pages drawn anew in 3.0.0
--
-- Wuber: Settings (the cog in the top bar). Every option is a toggle, slider or choice with
-- a one-line label and a tooltip saying exactly what it does. Writes W.db / W.Char() and fires "SETTINGS" with the key it changed.

local _, W = ...
local Mod = W.Module("UI.Settings.Rows", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

local WIN_W, TOP_H, PAD = KitMod.WIN_W, KitMod.TOP_H, 16 -- (design 2) the screen's side margin is 16
local INNER = WIN_W - PAD * 2

local function S(v) return W.Str(v) end
local function N(v) return W.Num(v) end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if not ok then
		W.Error("settings", a)
		return nil
	end
	return a, b, c
end

local function safeScript(frame, script, fn)
	frame:SetScript(script, function(...)
		local ok, err = pcall(fn, ...)
		if not ok then W.Error(script, err) end
	end)
end

local function inCombat() return type(W.InCombat) == "function" and call(W.InCombat) == true end

local function db() return W.db or (W.InitDB and W.InitDB()) or {} end

local function set(key, value)
	db()[key] = value
	W.Fire("SETTINGS", key)
end

local st = { rows = {}, scroll = 0, scrollTarget = 0, index = {}, query = "", view = "home" }
UI.settings = st -- the controls, for tests: st.controls[key]

-- (quick wins) what Wuber won't do, one quiet line under each of two switches in Driving (the author's picks of 22 Nov;
-- the words live in this one table)
local NOTES = W.LWords(function() return {
	inviteNote = W.L["Wuber won't invite on an unclear whisper or for a place you don't summon to: those wait in your list. It never invites a blocked player."],
	replyNote = W.L["Wuber won't whisper the same person twice in an hour, and never in combat, in an instance or during a ride."],
} end)

-- Search (round 9, G1): every row is listed in st.index as it is made (UI.Settings.Find matches
-- its label, description and tooltip); KEYWORDS[label] adds hidden words a player might type.
-- A row added later (another agent's setting) is searchable with no more work; its words go here.
local KEYWORDS = W.LWords(function() return {
	[W.L["Auto-accept my driver's invite"]] = W.L["invite group party join accept"],
	[W.L["Leave the driver's group after I pay"]] = W.L["group party leave quit"],
	[W.L["Show sellers heard in chat"]] = W.L["heard chat sellers selling summon trade public warlock list whisper"],
	[W.L["Share drivers with my guild and group"]] = W.L["share guild group party raid drivers hidden messages ask friends"], -- (a Row's search words: never drawn)
	[W.L["Flight offers"]] = W.L["flight master tip flying flight path bird skip gryphon wyvern taxi"],
	[W.L["Suggestions"]] = W.L["suggestions for you hearthstone quests next stop home"] .. " " .. W.L["next stop quest guide arrow waypoint map pin card offer"], -- (a Row's search words: never drawn)
	[W.L["No pop-ups"]] = W.L["quiet silent popups pop-ups spam ads nagging annoying mute turn off"] .. " " .. W.L["notification notifications"], -- (a Row's search words: never drawn)
	[W.L["Favourite drivers online"]] = W.L["favourite favorite favourites heart online driving starts note toast alert notify ride"], -- 2.6.0
	[W.L["Blocked drivers"]] = W.L["hide hidden block blocked ignore unhide unblock show"],
	[W.L["Your badge"]] = W.L["icon crown emblem badge look"],
	[W.L["Post an advert when I go online"]] = W.L["advert advertise chat trade services online"],
	[W.L["List me in Wuber's starter list"]] = W.L["new riders starter list find"],
	[W.L["Note for riders"]] = W.L["note message line text say public riders list row"],
	[W.L["What riders see about you"]] = W.L["privacy private public see visible shown reveals who sees data information"],
	[W.L["Show drivers' notes"]] = W.L["note notes privacy hide drivers list rider"],
	[W.L["WUBER HOUR"]] = W.L["wuber hour 4:20 16:20 happy hour 67s baller discount"], -- (a Row's search words: never drawn)
	[W.L["Invite riders who whisper me"]] = W.L["auto invite group party whisper app requests"],
	[W.L["Invite public chat riders"]] = W.L["auto invite trade lfg lookingforgroup public chat riders buyers"],
	[W.L["Also answer portal requests"]] = W.L["portal port teleport mage whisper public"],
	[W.L["Group size"]] = W.L["largest group raid group size party"],
	[W.L["Chat channels"]] = W.L["channels to watch advert channels advertise chat channels trade lfg lookingforgroup services general"],
	[W.L["Request words"]] = W.L["keywords whisper words"],
	[W.L["How whispers leave"]] = W.L["whisper send button chat"],
	[W.L["Riders who leave without paying"]] = W.L["block blocked tell why unpaid leavers leave paying"],
	[W.L["Whisper to riders already in a group"]] = W.L["busy group leave whisper again wuber users only nobody everyone"], -- (2.8.2)
	[W.L["Whisper about paying by mail"]] = W.L["mail pay owe whisper wuber users only nobody everyone"], -- (2.8.2)
	[W.L["Key for the big button"]] = W.L["keybind hotkey binding key"],
	[W.L["Big button size"]] = W.L["scale size bigger smaller fit window"],
	[W.L["Lock the big button"]] = W.L["lock big button position move reset middle centre center place"],
	[W.L["Big button on screen"]] = W.L["show big button keep closed always waiting only in wuber"],
	[W.L["Alerts in battlegrounds"]] = W.L["battleground bg pvp warsong arathi alterac alerts sounds pop-ups news instance"], -- (2.8.2)
	[W.L["Alert character"]] = W.L["bell alert alt multibox account test forget crew"],
	[W.L["This is my alert window"]] = W.L["bell alert alt multibox account window crew own driver"],
	[W.L["Take turns"]] = W.L["take turns soul shards summoner crew rotate most"], -- (2.9.1)
	[W.L["Call out summons in group chat"]] = W.L["callout call out announce summon portal party raid group chat click"], -- row keywords
	[W.L["Show ride passphrase"]] = W.L["password code word secret phrase"], -- round 9 (D)
	[W.L["Drivers on the world map"]] = W.L["pins map world openmap addon"],
	[W.L["Badges over heads"]] = W.L["crowns badges pioneer emblems nameplates plates crown badge heads names"],
	[W.L["Show my BALLER shades"]] = W.L["baller mode shades sunglasses aviator gold head overhead plates"], -- (2.8.2)
	[W.L["Show shades on other players"]] = W.L["baller mode shades sunglasses aviator gold head overhead plates"],
	[W.L["Show my GLOW UP"]] = W.L["glow up tip light stars beam aura supernova head overhead plates"], -- (2.9.0) -- the search words of a settings row
	[W.L["Show GLOW UP on other players"]] = W.L["glow up tip light stars beam aura supernova head overhead plates"], -- the search words of a settings row
	[W.L["Christmas hat"]] = W.L["christmas xmas santa hat holiday festive head overhead plates"], -- (2.9.0) the search words of a settings row
	[W.L["Turn on friendly nameplates"]] = W.L["nameplates plates names"],
	[W.L["Minimap button"]] = W.L["minimap icon button"],
	[W.L["Danger warnings"]] = W.L["Danger at the landing spot"], -- (3.0.2)
	[W.L["Effects"]] = W.L["animations portals sparkles motion calm graphics fx"],
	[W.L["Reduce motion"]] = W.L["animations slide sliding still calm fade accessibility"], -- design 2
	[W.L["Sounds"]] = W.L["sound volume audio noise chime ping alert mute quiet"] .. " " .. W.L["notification notifications"],
	[W.L["Button sounds"]] = W.L["sound volume audio noise chime ping alert mute quiet"], -- (3.0.1)
	[W.L["Advanced mode"]] = W.L["simple advanced extra tools all settings"],
	[W.L["Server type"]] = W.L["realm server region eu us pve pvp rp rppvp hardcore"], -- (a Row's search words: never drawn)
	[W.L["Theme"]] = W.L["theme colour color dark light daylight night classic fel ember warm contrast parchment paper ocean teal blue rose pink plum look appearance skin"],
	[W.L["Size"]] = W.L["scale size bigger smaller zoom small medium large fit screen ui scale"] .. " " .. W.L["scale size bigger smaller zoom position move reset middle centre center"]
		.. " " .. W.L["text font letters"], -- (a Row's search words: never drawn)
	[W.L["Driving window size"]] = W.L["driving window console mini size scale bigger smaller small medium large"], -- (2.9.0; a Row's search words: never drawn)
	[W.L["Wide pages"]] = W.L["fold unfold wide narrow two pane reset per page"],
	[W.L["What Wuber sends"]] = W.L["privacy limits limit hidden messages message whispers sending sent spam rate how many often chat addon thank thanks"], -- decisions N
	[W.L["Whisper my driver a thank-you after I pay"]] = W.L["thank you thanks whisper goodbye driver paid free"] .. " " .. W.L["thank you thanks whisper message text reset goodbye"],
	[W.L["Check my game"]] = W.L["test diagnose problems broken"],
	[W.L["Streaming: hide names"]] = W.L["stream streaming streamer twitch youtube obs broadcast privacy private hide names rider driver anonymous"], -- 2.7.1 (a Settings row's search words)
	[W.L["Streaming: login cover marker"]] = W.L["stream streaming streamer obs login cover marker account name hide privacy kit"], -- 2.7.2 (a Settings row's search words)
	[W.L["Show Wuber in English"]] = W.L["language english translation translate locale german french spanish portuguese russian korean chinese"],
	[W.L["Pay when you land"]] = W.L["pay paying payment price cost fare gold"], -- (these three are answers, not settings: Find.searchable lists them)
	[W.L["Your price"]] = W.L["price fare cheaper dearer lowest lower raise"],
	[W.L["Bug report"]] = W.L["bug report problem error broken crash fault"],
	[W.L["Help: how Wuber finds drivers"]] = W.L["login tips hints help tip advice learn how tutorial coach replay"] .. " " .. W.L["update updates version newer download helper"], -- (the home's row that opens Help: the guide's Replay is there)
	[W.L["Reset my earnings"]] = W.L["reset earnings gold money copper tips zero clear stats log"], -- (2.9.2) the search words of a settings row
} end)

-- lists something in the search (rows do it themselves)
local function index(frame, label, desc, tip)
	st.index[#st.index + 1] = { frame = frame, label = label, desc = desc, tip = type(tip) == "string" and tip or nil }
end

-- (the page names are compared as the page shows them: translated, with the English key as the text)
local function isPageName(title) return title == W.L["Riding"] or title == W.L["Map"] or title == W.L["Look and size"] end

-- the heading's words: the page's name is not said again ("Driving: most used" -> "Most used"); a heading
-- that is only the page's name is not drawn
local function headingText(title)
	title = tostring(title or "")
	local rest = title:match("^Driving: (.+)$")
	-- (a translated heading keeps its "Driving: " shape: its first words and ": " are the page's name)
	if not rest and W.Locale.Active() then rest = title:match("^[^:]+: (.+)$") end
	-- (only an ASCII first letter is upper-cased: a byte of a UTF-8 letter on its own is drawn as a box, and
	-- "приглашения" stays as its translation wrote it)
	if rest then return (rest:gsub("^[a-z]", string.upper)) end
	if isPageName(title) then return nil end
	return title
end

-- (decisions N) What Wuber sends, in one place a player can read. Every number is the code's:
--   12 at once, 2 a second: the two hidden outboxes together. Net (Net.Base: NETK.BURST = 4 at once, NETK.RATE = 1 a
--     second; Net.Transport sends to the hidden channels and by hidden whisper to a driver or rider) and the crew's
--     (Drive.Team: 8 at once, 1 a second; to the party or raid, and by hidden whisper to the crew and, through
--     Drive.Bell, the alert character).
--   once an hour for each person; never in combat, an instance or during a ride: Drive.AutoReply
--     (DR.REPLY_EVERY = 3600, DR.CanReply), the only chat line sent without a click until the Messages switches.
-- (the 20 rewrites, W-13) the row shows the short line; the whole of what is sent is its tooltip
local SENDING = W.LWords(function() return { title = W.L["What Wuber sends"],
	text = W.L["Hidden messages: at most 12 at once, then 2 a second. One whisper back to a public request (once an hour for each person, never in combat), and one thank-you whisper to your driver after you pay (change or switch off in Settings). Every other line waits for your click, unless you switched it on in Messages."],
	tip = W.L["Hidden messages go only to Wuber's own hidden channels, to your group and to your driver, your riders, your crew and your alert character, and to other Wuber players Wuber knows of or who write \"wuber\" in public chat (a hidden question whether they are driving, from login and before you use any feature, which shows them that you run Wuber and are online), and while you drive other Wuber players see your name, that you are online and driving, your price, place and map position, whether you are open, paused or busy, your faction and your Wuber version: at most 12 at once, then at most 2 a second. The only chat lines Wuber sends by itself are one whisper back to a public request (at most once an hour for each person; never in combat, in an instance or during a ride), one thank-you whisper to your driver after a paid or free ride (which you can change or switch off in Settings; never in combat, in a raid or in an instance), and the lines you switch on in Messages; every other line waits for your own click or key press."] } end)
-- (driver list, build C) the driver's note, what riders see about a driver, and the rider's switch for notes.
-- Every word here is a DRAFT for the maintainer (listed in the pull request); none is shortened to fit.
local LISTWORDS = W.LWords(function() return {
	noteName = W.L["Note for riders"],
	noteDesc = W.L["A short line riders read on your row. Empty: none."],
	noteTip = W.L["A short line (32 letters at most) that rides on your regular beacon, so riders read it on your row and on the Confirm card before they ask you. Empty: nothing is added. Letters, digits and simple punctuation only; no links, no gold selling. Changing it sends no extra message: the next regular beacon carries it."],
	notePlaceholder = W.L["No note"],
	noteSeen = W.L["Every Wuber user on your realm and faction sees this while you are open."],
	noteFull = W.L["Not sent right now: your beacon is full"],
	noteWhy = {
		word = W.L["it has a word Wuber doesn't allow (gold selling, links)"],
		digits = W.L["it has a long number in it"],
		link = W.L["it has a web address in it"],
		codes = W.L["it has a colour code or a picture code in it"],
		none = W.L["it has nothing Wuber can send (letters, digits and . , ! ? : ( ) ' - only)"],
		other = W.L["the spam filter refused it"],
	},
	seenName = W.L["What riders see about you"],
	seenShort = W.L["While open: your name, place, price and how busy you are. Closed: Wuber sends nothing about you."],
	seenText = W.L["While you are open as a driver, every Wuber user on your realm and faction can see: your character's name and service name, that you are online, the place you stand in and where on its map, your price, whether you are free, busy or paused, how many are waiting and whether your group is full, who summons for you when that is another character, your PvP danger warning while there is one, your badge, your average summon time and summon count, your note, which Wuber version you use, and, with List me on, your name in the next release's starter list. While you are closed, your Wuber sends nothing about you. Riders who heard you in the last 14 days remember your name and the place you were at, so they can ask you again. Their Wuber also passes your name to other Wuber users so those can ask whether you are open (they see you only if you answer): for 30 minutes after it last heard you and, unless you turn off \"List me in Wuber's starter list\", for 24 hours (a Wuber founder's for 30 days). That switch also keeps the place (never your name) out of \"Seen in the last 48 hours\" on their screen."]
		-- (2.8.2) the beacon's guild flag (D field 31): its own line, so the long text above keeps its translations
		.. " " .. W.L["While you are open with \"Guild rides on the house\" on, every Wuber user on your realm and faction can also see that guildies who book you with Wuber ride free."],
	showName = W.L["Show drivers' notes"],
	showDesc = W.L["The short line a driver adds under their place."],
	showTip = W.L["On: a driver's note shows on their row, in its tooltip and on the Confirm card. Off: no notes are shown. Hiding a driver hides their note too. Drivers set their own notes."],
} end)

local function isWarlock()
	if type(W.IsWarlock) == "function" then return call(W.IsWarlock) == true end
	return false
end
function Mod.fxLevel() return T.FxLevel() end -- (Reduce motion counts too)

-- [data]
local function hiddenCount()
	local n = 0
	local h = db().hidden
	if type(h) == "table" then for _ in pairs(h) do n = n + 1 end end
	return n
end

local function friendlyPlatesOn()
	local cc = rawget(_G, "C_CVar")
	local g1 = type(cc) == "table" and type(cc.GetCVar) == "function" and cc.GetCVar or nil
	local g2 = rawget(_G, "GetCVar")
	local raw
	if g1 then
		local ok, r = pcall(g1, "nameplateShowFriends")
		if ok and r ~= nil then raw = r end
	end
	if raw == nil and type(g2) == "function" then
		local ok, r = pcall(g2, "nameplateShowFriends")
		if ok and r ~= nil then raw = r end
	end
	if raw ~= nil then
		local s = S(raw)
		if s == "1" then return true end
		if s == "0" then return false end
		local n = N(raw)
		if n ~= nil then return n == 1 end
		local p = type(W.Plain) == "function" and W.Plain(raw) or raw
		return p == true
	end
	local gb = (type(cc) == "table" and type(cc.GetCVarBool) == "function" and cc.GetCVarBool)
		or rawget(_G, "GetCVarBool")
	if type(gb) == "function" then
		local ok, r = pcall(gb, "nameplateShowFriends")
		if ok then
			local p = type(W.Plain) == "function" and W.Plain(r) or r
			return p == true
		end
	end
	return false
end

-- Mod.Value(id) -> how a setting stands now. On until the player turns it off:
local ON = {}
for id in ("favOnline flightMapCard suggestions showDriverNotes thankSellers eatsMark ballerShades "
	.. "ballerOthers glowMine glowOthers groupShare autoAccept autoLeave mapPins myEmblem sound clickSound leadSound xmasHat"):gmatch("%S+") do ON[id] = true end
-- off until the player turns it on:
local OFF = { onlyWhenOpened = true, listButtons = true, heardSellers = true, acceptSeller = true, stowEasy = true, soundMaster = true, reduceMotion = true, dangerMarks = true }
local VALUE = {
	flightOffers = function() return db().birdTip ~= false and db().flightOffers ~= false end,
	eatsOff = function() return db().eatsOff ~= true end, -- (these three are saved the other way round: the switch says On)
	stowOff = function() return db().stowOff ~= true end,
	minimap = function() return not db().minimapHidden end,
	-- (3.0.0) an empty box is "off": it had a switch of its own until 2.9, and an off from then is an empty box
	thankText = function()
		if db().thankWhisper == false then return "" end
		local v = db().thankText
		return type(v) == "string" and v or W.L["Thank you, {driver}! o/"]
	end,
	driverSounds = function() local v = db().driverSounds return (v == "fares" or v == "off") and v or "all" end,
	fx = function() return Mod.fxLevel() end,
	plates = function() return db().plates ~= false and db().emblems ~= false end,
}
function Mod.Value(id)
	if VALUE[id] then return VALUE[id]() end
	if ON[id] then return db()[id] ~= false end
	if OFF[id] then return db()[id] == true end
	local feature = id:match("^feature%.(.+)$")
	if feature then return W.FeatureOn(feature) end
	return W.FeatureSetting(id) == true
end

-- (3.0.0) A row with one sensible answer stands only while it is changed from what Wuber does by itself: whoever changed it in an older
-- version finds it and can put it back, nobody else has to read it. Once it stood it stays until Settings closes, so that a click on it
-- never takes it away from under the mouse. Mod.OnlyChanged(id, changed) -> whether it stands
local stood = {}
function Mod.OnlyChanged(id, changed)
	if changed and st.open then stood[id] = true end
	return changed or stood[id] or false
end
function Mod.ForgetChanged() stood = {} end

-- one switch of a page
local function switch(id, title, sub, tip, more)
	local r = more or {}
	r.id, r.kind, r.title, r.sub, r.tip, r.on = id, "switch", title, sub, tip, Mod.Value(id)
	return r
end

-- The rows features declare for a page (docs/FEATURES.md): the feature's own switch, then its settings, in load order at the end
-- of the page. Each is an ordinary switch, so the search finds it; `find` adds words a player might type.
function Mod.FeatureItems(page)
	local out = {}
	local function add(id, r)
		if r.page ~= page then return end
		out[#out + 1] = switch(id, W.L[r.label], r.sub and W.L[r.sub] or "", W.L[r.tip], { find = r.find and W.L[r.find] or nil })
	end
	for _, f in ipairs(W.features or {}) do
		if W.FeatureShown(f.id) then
			if f.spec.switch then add("feature." .. f.id, f.spec.switch) end
			for _, r in ipairs(f.spec.settings or {}) do add(r.key, r) end
		end
	end
	return out
end

-- (3.0.0) Rows of a page everybody has that only Advanced mode shows, in their place there: what was chosen goes on working, and the
-- search finds them in Simple too and says where they are. Pages.lua marks Driving's. more[id]: true, or a function(row) that says whether it
-- is changed: then it stands in Simple too (Mod.OnlyChanged), for what it does goes on there.
local MORE = {}
for id in ("flightMapCard suggestions showDriverNotes listButtons heardSellers thankSellers acceptSeller stowEasy ballerShades ballerOthers "
	.. "glowMine glowOthers"):gmatch("%S+") do
	MORE[id] = true
end
function Mod.ForAdvanced(groups, more)
	local simple = type(W.Advanced) == "function" and W.Advanced() ~= true
	for _, g in ipairs(groups) do
		for _, r in ipairs(g.rows) do
			local how = more[r.id]
			r.adv = how and true or nil
			r.waits = simple and how and not (type(how) == "function" and Mod.OnlyChanged(r.id, how(r))) or nil
		end
	end
	return groups
end

local PAGES = {}
function PAGES.riding()
	local Eats, Stow, hidden = W.Eats, W.Stow, hiddenCount()
	local groups = {
		-- (2.9.5) one switch over what still comes up by itself (UI.MayOpen, UI.Toast): the card beside the open flight map, a favourite
		-- online, a group that needs a clicker. Off by default
		{ id = "quiet", rows = {
			switch("onlyWhenOpened", W.L["No pop-ups"], W.L["Only your rides, payments, invites, watched places and warnings still come up."],
				W.L["On: no card beside the flight map, and no note when a favourite comes online or a group needs a clicker. What still shows: your rides and paying, a crew invite, places you asked to be told about, your open driver shift and warnings."]), -- the row's tip
		} },
		{ id = "suggestions", title = W.LC("heading", "Suggestions"), rows = {
			switch("flightOffers", W.L["Flight offers"], W.L["A summon that beats flying: beside the flight map and on it."],
				W.L["Shows a faster summon at a flight master's map. Never in combat or during a ride. Off: none."]),
			switch("favOnline", W.L["Favourite drivers online"], W.L["A note with a Ride button when a favourite starts driving."],
				W.L["Shows a small note with a Ride button when a driver you gave a heart starts driving. At most once per driver every 2 hours, never in combat or in an instance. Off: no note."]),
			switch("flightMapCard", W.L["Explore"], W.L["Stowaways, and flight paths you still need."], ""),
			-- (3.0.0) the one switch over them (until 2.9 "Next stop rides" had its own; W.InitDB keeps an off)
			switch("suggestions", W.L["Suggestions"], W.L["Offer a ride when your next quest step is near an open driver."],
				W.L["Follows your quest arrow (Polestar, Shortest Path Forever, RestedXP, TomTom). It only shows when a summon saves you travel time."]),
		} },
		{ id = "drivers", title = W.L["Drivers"], rows = {
			switch("showDriverNotes", LISTWORDS.showName, LISTWORDS.showDesc, LISTWORDS.showTip),
			-- (2.8.1) the Sort and Open now chips over Ride home's driver list (UI.Rider.ListBar.BarOn)
			switch("listButtons", W.L["Sort and Open now buttons"], W.L["Show them above the drivers on Ride home."],
				W.L["On: Sort and Open now show above the drivers on Ride home. Off: the list keeps its usual order and shows every driver."]), -- the row's tip
			switch("dangerMarks", W.L["Danger warnings"], W.L["A warning when enemy players were seen near the summon spot."],
				W.L["Off: no danger mark on drivers and none on your own Drive page. Wuber never stops a booking for it."]), -- the row's tip
			{ id = "hidden", kind = "button", title = W.L["Blocked drivers"], label = W.L["Unblock all"], act = "showHidden", hidden = hidden == 0,
				sub = hidden > 0 and W.Plural(hidden, "%d driver is blocked.", "%d drivers are blocked.") or W.L["Right-click a driver in the list to block them."],
				tip = W.L["\"Block driver\" is on a driver's page and on the page after a ride, or right-click a driver in the list. This shows every blocked driver again."] },
		} },
		-- sellers heard in public chat, listed for a few minutes: never drivers. Saying thanks: the player sends the words, never Wuber.
		-- The whispered seller's invite: a stranger Wuber can't check, so off until the player wants it
		{ id = "heard", title = W.L["Heard in chat"], rows = {
			switch("heardSellers", W.L["Show sellers heard in chat"], W.L["List players who offer a summon in public chat. They are not Wuber drivers."],
				W.L["Lists players who offer a summon in public chat you can already see, even if they don't use Wuber. They are not Wuber drivers and Wuber can't check them. Nothing about them is sent. On this PC Wuber only remembers who you already thanked. A row lasts 5 minutes. Off: nothing is listed."]),
			switch("thankSellers", W.L["Say thanks to drivers without Wuber"], W.L["A card after a summon from a seller you found in \"Heard in chat\"."],
				W.L["After the summon the Ride tab offers to put a thank you in your chat box. You press Enter; Wuber never sends it. Wuber remembers on this PC who you thanked or pressed Done on, so it asks once per player. Off: no card."]), -- the row's tip
			switch("acceptSeller", W.L["Accept the invite of a seller I whispered"], W.L["Only the player you just whispered from \"Heard in chat\", once, for 5 minutes."],
				W.L["After you whisper a seller from \"Heard in chat\", Wuber accepts the group invite if it comes from that player. Wuber can't check sellers: they are not Wuber drivers. Off: you answer the invite yourself."]), -- the row's tip
		} },
	}
	-- (2.6.0) Wuber Eats, only when it is built: its switch, then the mark at the minimap (a buyer) or the deliveries (a Mage)
	if type(Eats) == "table" and type(Eats.SetOn) == "function" then
		local rows = { switch("eatsOff", W.L["Wuber Eats: on/off"], W.L["Mages deliver conjured water and food to you."], "") }
		if type(Eats.IsMage) == "function" and Eats.IsMage() then
			rows[2] = { id = "eatsMage", kind = "button", title = W.L["Deliver as a Mage"], label = W.L["Show"], act = "eatsMage", tip = "" }
		else
			rows[2] = switch("eatsMark", W.L["Show when Mages are delivering"], "", "", { hidden = not Mod.OnlyChanged("eatsMark", db().eatsMark == false) })
		end
		groups[#groups + 1] = { id = "eats", title = "Wuber Eats", rows = rows } -- (its name, never translated)
	end
	local extras = {}
	-- (2.7.0) Stowaways, only when it is built
	if type(Stow) == "table" and type(Stow.SetOn) == "function" then
		extras[1] = switch("stowOff", W.L["Stowaways"], "",
			W.L["Daily creatures to pick up at places around the world. Nothing is sent to anyone."], -- the row's tip
			{ extra = { id = "stowOpen", label = W.L["Show"], tipTitle = W.L["Stowaways"], act = "openStow" } })
		extras[2] = switch("stowEasy", W.L["Easy pickups"], "",
			W.L["Easier games, always. You can still earn every creature."]) -- the row's tip
	end
	-- (2.8.2) BALLER MODE's Gold Aviator Shades: yours (and whether others hear of them), and other players'
	extras[#extras + 1] = switch("ballerShades", W.L["Show my BALLER shades"], W.L["Over your head, for you and others."],
		W.L["On: Gold Aviator Shades over your head for 3 days after a paid BALLER MODE ride. Off: no shades over your head, and nothing is sent about them."]) -- the row's tip
	extras[#extras + 1] = switch("ballerOthers", W.L["Show shades on other players"], W.L["Gold Aviator Shades over other players' heads."],
		W.L["Shows the Gold Aviator Shades over other players who went BALLER MODE. Needs friendly nameplates on. Hidden in combat and inside instances."], -- the row's tip
		{ hidden = not Mod.OnlyChanged("ballerOthers", db().ballerOthers == false) }) -- ("Badges over heads" rules them all)
	-- (2.9.0) GLOW UP: your own (off: tier 0 everywhere, field 30 says "0"; the count keeps running), and other drivers'
	extras[#extras + 1] = switch("glowMine", W.L["Show my GLOW UP"], W.L["Over your head and on your row, while open as a driver."],
		W.L["On: while you're open as a driver, riders' tips light a GLOW UP over your head and a small badge on your row. Off: no glow on you, for anyone."]) -- the row's tip
	extras[#extras + 1] = switch("glowOthers", W.L["Show GLOW UP on other players"], W.L["The lights over other drivers' heads."],
		W.L["Shows other drivers' GLOW UP over their heads while they're open as drivers. Needs friendly nameplates on. Hidden in combat and inside instances."], -- the row's tip
		{ hidden = not Mod.OnlyChanged("glowOthers", db().glowOthers == false) })
	for _, group in ipairs(W.FeatureSettingsGroups("riding")) do groups[#groups + 1] = group end
	for _, r in ipairs(Mod.FeatureItems("riding")) do extras[#extras + 1] = r end
	groups[#groups + 1] = { id = "extras", title = W.L["Extras"], rows = extras }
	return Mod.ForAdvanced(groups, MORE)
end

-- Riding's rows of Advanced mode
function PAGES.ridingAdv()
	-- (Net.GroupRoute) the hidden question to the guild and group
	local network = { switch("groupShare", W.L["Share drivers with my guild and group"], W.L["Hidden messages ask your guild and group which Wuber drivers they know. Nothing shows in chat."],
		W.L["Wuber sends your guild, and your group when strangers are in it, one small hidden message about every 10 minutes: a question about which Wuber drivers they know, or the names of drivers you heard yourself. Drivers who hear the question answer you by whisper. Names you hear this way show only once each driver answers. Nothing shows in chat, and nothing is sent in combat or in an instance. Off: nothing is sent or answered this way."]) } -- (the Row's Tip: the tooltip sizes itself)
	return {
		{ id = "network", rows = network },
		{ id = "driver", title = W.L["Your driver"], rows = {
			switch("autoAccept", W.L["Auto-accept my driver's invite"], W.L["Only the driver you booked, or the Mage bringing your Wuber Eats order; nobody else."],
				W.L["When the driver you booked, or the Mage bringing your Wuber Eats order, invites you, Wuber joins their group for you. Invites from anyone else are left alone."]),
			switch("autoLeave", W.L["Leave the driver's group after I pay"], W.L["A few seconds after your payment has gone through."],
				W.L["Leaves the driver's group by itself a few seconds after you've paid (never in combat)."]),
			{ id = "thankText", kind = "field", title = W.L["Whisper my driver a thank-you after I pay"], sub = W.L["In your own words (empty: sends nothing)."], value = Mod.Value("thankText"),
				tip = W.L["Sent once by whisper after a paid or free ride. {driver} becomes your driver's name. Leave empty to send nothing."],
				max = 255, hint = W.L["Off"],
				extra = { id = "thankReset", label = W.L["Reset"],
					tip = W.L["Puts the default thank-you message back."], act = "thankReset" } }, -- the row's tip
		} },
		{ id = "sending", rows = { { id = "sending", kind = "text", title = SENDING.title, sub = SENDING.text, tip = SENDING.tip } } }, -- (decisions N) what Wuber sends, and how much
	}
end

function PAGES.map()
	local rows = {
		switch("mapPins", W.L["Drivers on the world map"], "",
			W.L["Pins show drivers, prices and your route on the world map; click one to book. Best with OpenMap; works without it."]
				.. "\n\n" .. (UI.HasOpenMap() and W.L["Best with OpenMap: installed"] or W.L["Best with OpenMap: not installed"]), { icon = "pin" }),
		switch("minimap", W.L["Minimap button"], W.L["The Wuber button by the minimap."],
			W.L["Shows the Wuber button by the minimap. /wuber always opens the window too."], { icon = "ride" }),
	}
	for _, r in ipairs(Mod.FeatureItems("map")) do rows[#rows + 1] = r end
	return { { id = "map", rows = rows } }
end

local function emblemsOn() return type(W.Emblem) == "table" and type(W.Emblem.Active) == "function" and W.Emblem.Active() == true end
-- a Pioneer's own emblem (Advanced); nobody else has this page
function Mod.HasEmblem() return emblemsOn() and W.Emblem.Mine() and true or false end
function PAGES.mapAdv()
	return { { id = "emblem", rows = { switch("myEmblem", W.L["Show my Pioneer emblem"], W.L["Over your head, for you and others."],
		W.L["You are one of Wuber's Pioneers, so others with Wuber see a spinning emblem over your head. Turn this off to hide it, for you and for them."]) } } }
end

-- (the hat's row: there is nothing to switch for the rest of the year)
local function december()
	return W.XmasPreview() or type(date) == "function" and date("%m") == "12"
end
function PAGES.sound()
	local emblems = emblemsOn()
	local effects = {
		{ id = "fx", kind = "choice", title = W.L["Effects"], sub = W.L["Portals, sparkles and celebrations."], value = Mod.Value("fx"),
			tip = W.L["Full: every effect. Calm: no full-screen effects, still badges. Off: no effects at all. Only the minimap button still pulses, while your summon is up or the big button has a click for you."], -- the row's tip
			choices = {
				{ value = "full", label = W.L["Full"],
					tip = W.L["Every effect, full screen portals included."] }, -- the row's tip
				{ value = "light", label = W.L["Calm"], -- (the saved word is "light", as it always was)
					tip = W.L["Effects in the window only, still badges."] }, -- the row's tip
				{ value = "off", label = W.L["Off"],
					tip = W.L["No effects. Calm and quick."] }, -- the row's tip
			} },
		-- (design 2) pages and sheets fade in place instead of sliding (Theme.Anim's T.ReduceMotion reads it)
		switch("reduceMotion", W.L["Reduce motion"], "", W.L["Nothing slides, grows, pulses or turns. Pages and sheets fade in place instead."]),
		-- the badges need the game's friendly nameplates: while they are off, the button for them stands in this row
		switch("plates", W.L["Badges over heads"], emblems and W.L["Crowns, badges and Pioneer emblems over nameplates."] or W.L["Crowns and badges over nameplates."],
			emblems and W.L["Shows badges, crowns and Pioneer emblems (violet riders, teal drivers) over heads. Needs friendly nameplates on. Not in dungeons or raids."]
				or W.L["Shows driver badges above players' heads. Needs friendly nameplates on."],
			{ extra = { id = "nameplates", found = true, label = W.L["Turn on friendly nameplates"], act = "nameplates", hidden = friendlyPlatesOn(),
				tip = W.L["Turns on the game's nameplates for friendly players, so badges and crowns can show over their heads. Out of combat only."] } }),
		switch("xmasHat", W.L["Christmas hat"], W.L["On 24 and 25 Dec."],
			W.L["On: a Santa hat appears over every Wuber player's head on Christmas Eve and Christmas Day. Off: your usual badges and emblems show instead."],
			{ hidden = not december() }),
	}
	for _, r in ipairs(Mod.FeatureItems("sound")) do effects[#effects + 1] = r end
	return {
		{ id = "sounds", rows = {
			switch("sound", W.L["Sounds"], W.L["Pings, chimes and the summon alert."],
				W.L["Plays a sound when a driver accepts, when the summon is up, and on milestones."]), -- the row's tip
			switch("clickSound", W.L["Button sounds"], W.L["The pop when you click something in Wuber."], W.L["Off: buttons are silent. Every other sound still plays."]), -- the row's tip
			switch("soundMaster", W.L["Play Wuber sounds on the Master channel"], W.L["Heard with the game's Sound Effects off."], W.L["Wuber's sounds then follow the game's Master volume."]), -- the row's tip
			{ id = "driverSounds", kind = "choice", title = W.L["Driver sounds"], sub = W.L["Coin chime and rising notes on every fare."], value = Mod.Value("driverSounds"),
				tip = W.L["All: fare chimes, rising run notes and request alerts. Fares only: coin chime and rising notes on fares. Off: silent."], -- the row's tip
				choices = {
					{ value = "all", label = W.L["All"],
						tip = W.L["Fare chimes, rising notes and request alerts."] }, -- the row's tip
					{ value = "fares", label = W.L["Fares only"],
						tip = W.L["Coin chime and rising notes on fares only."] }, -- the row's tip
					{ value = "off", label = W.L["Off"], tip = W.L["No driver sounds or flashes. Toasts still show."] },
				} },
			switch("leadSound", W.L["Zensunim ping"], W.L["A sound for each new chat request."], W.L["Plays again when that player asks again. Needs Driver sounds on All."]), -- the row's tip
		} },
		{ id = "effects", rows = effects },
	}
end

function PAGES.check()
	return { { id = "check", rows = { { id = "check", kind = "button", title = W.L["Check my game"], sub = W.L["See what your game supports."], label = W.L["Check"], act = "check",
		tip = W.L["Tests the game features Wuber uses (drawing, the map, the network, summons) and lists the results."] } } } }
end

-- Mod.Data(page) -> what one page made here shows: "riding", "ridingAdv", "map", "mapAdv", "sound" or "check" (see Mod.Page)
function Mod.Data(page) return { groups = PAGES[page]() } end

-- Mod.CheckData(list) -> what "Check my game" found: { head, good, lines = { { name, ok, detail, extra } ... } }. list: the answers of
-- W.SelfTest, or nil. Under the game's lines: a driver's or a helper's readiness, and how the crew's messages went
function Mod.CheckData(list)
	if type(list) ~= "table" then return { head = W.L["The check isn't available in this version"], good = false, lines = {} } end
	local out = { lines = {}, good = false }
	local lines, pass, fail, badDriver, badOther = out.lines, 0, 0, 0, 0
	for _, item in ipairs(list) do
		if type(item) == "table" then
			local ok = item.ok == true
			if ok then pass = pass + 1 else fail = fail + 1 end
			lines[#lines + 1] = { name = S(item.name) or "?", ok = ok, detail = S(item.detail) }
		end
	end
	local DR = W.Drive
	local role = type(DR) == "table" and call(DR.Role) or nil
	if type(DR) == "table" and (isWarlock() or role == "helper" or role == "driver") then
		local ready = call(DR.Readiness)
		for _, l in ipairs(type(ready) == "table" and ready or {}) do
			if type(l) == "table" and S(l.text) then
				lines[#lines + 1] = { name = S(l.text), ok = l.ok ~= false, extra = true }
				if l.ok == false then badDriver = badDriver + 1 end
			end
		end
		local comm = type(DR.comm) == "table" and DR.comm or nil
		if comm then
			local refused = N(comm.failed) or 0
			lines[#lines + 1] = { name = W.Lf("Crew messages: %d sent, %d refused, %d heard", N(comm.sent) or 0, refused, N(comm.heard) or 0), ok = refused == 0, extra = true }
			if refused > 0 then badOther = badOther + 1 end
		end
	end
	local bad = badDriver + badOther
	if fail > 0 then out.head = W.Lf("%d passed, %d not working (Wuber works around them)", pass, fail)
	elseif bad == 0 then
		out.head, out.good = W.Lf("All %d checks passed. Your game runs Wuber fully.", pass), true
	elseif badOther == 0 then
		out.head = W.Plural(bad, "All %2$d game checks passed. %1$d driver line needs a look: see your Drive tab.", "All %2$d game checks passed. %1$d driver lines need a look: see your Drive tab.", pass)
	else
		out.head = W.Plural(bad, "All %2$d game checks passed. %1$d line below needs a look.", "All %2$d game checks passed. %1$d lines below need a look.", pass)
	end
	return out
end

-- the footer under the window's section (UI.Settings.Panel's st.about)
local function aboutText()
	local v = type(W.NewerVersion) == "function" and S(call(W.NewerVersion)) or nil
	if v then return W.Lf("Wuber %s · Wuber %s is out. Get it on CurseForge.\n/wuber opens this app.", tostring(W.VERSION or ""), v) end
	return W.Lf("Wuber %s · summons on demand · wuber.io\n/wuber opens this app.", tostring(W.VERSION or ""))
end

-- [acts]
local function turnOnPlates()
	if inCombat() then
		UI.Toast(W.L["Leave combat first"], "warn")
		return
	end
	local plates = W.Plates
	if type(plates) == "table" and type(plates.TurnOnFriendlyPlates) == "function" then
		local ok, res, why = pcall(plates.TurnOnFriendlyPlates)
		if ok and res == true then
			-- W.Plates already toasted the longer line with the Shift+V hint; a second toast would replace it
		elseif ok and res ~= false then
			UI.Toast(W.L["Friendly nameplates are on"], "found")
		elseif S(why) or not ok then
			UI.Toast(S(why) or W.L["Couldn't turn them on. Try the game's Interface options."], "warn")
		end
		-- else: W.Plates already toasted its own failure line, which carries the Shift+V hint
	else
		UI.Toast(W.L["Turn on friendly nameplates in the game's Interface options"], "info")
	end
	if type(UI.UpdateSettings) == "function" then UI.UpdateSettings() end
end

-- how a setting is saved when it is not simply its own key
local SAVE = {
	flightOffers = function(on)
		set("birdTip", on)
		set("flightOffers", on)
	end,
	showDriverNotes = function(on)
		if on then set("showDriverNotes", nil) else set("showDriverNotes", false) end
		UI.Refresh(true)
	end,
	listButtons = function(on)
		set("listButtons", on or nil)
		local bar = W.Mod("UI.Rider.ListBar")
		if not on and type(bar) == "table" and type(bar.SetFreeOnly) == "function" then bar.SetFreeOnly(false) end
		UI.Refresh(true)
	end,
	eatsOff = function(on) call(W.Eats.SetOn, on) end,
	stowOff = function(on) call(W.Stow.SetOn, on) end,
	stowEasy = function(on) call(W.Stow.SetEasy, on) end,
	thankText = function(text)
		local fine, words = W.ValidateThankText(text)
		if not fine then return false, "refused", words end
		if words ~= "" and db().thankWhisper == false then set("thankWhisper", true) end
		set("thankText", words)
	end,
	minimap = function(on) set("minimapHidden", not on) end,
	myEmblem = function(on)
		set("myEmblem", on)
		W.Safe("emblem", W.Emblem.Sweep)
	end,
	plates = function(on)
		set("plates", on)
		set("emblems", on)
		if type(W.Emblem) == "table" and type(W.Emblem.Sweep) == "function" then W.Safe("emblem", W.Emblem.Sweep) end
	end,
}
Mod.Acts = {
	-- { id =, on = } or { id =, value = }: one setting, saved at once
	set = function(a)
		local v = a.value
		if v == nil then v = a.on and true or false end
		if SAVE[a.id] then return SAVE[a.id](v) end
		local feature = a.id:match("^feature%.(.+)$")
		if feature then return W.SetFeature(feature, v) end
		set(a.id, v)
	end,
	showHidden = function()
		local keys = {}
		for key in pairs(type(db().hidden) == "table" and db().hidden or {}) do keys[#keys + 1] = key end
		local n = N(call(W.ShowAllDrivers)) or 0
		if n > 0 then
			UI.UndoToast(W.Plural(n, "%d driver is back", "%d drivers are back"), function()
				local with = KitMod.rideActive() and W.ride and W.ride.driverKey -- (whom the player rides with now is not blocked)
				for _, key in ipairs(keys) do if key ~= with then call(W.HideDriver, key, true) end end
				UI.Refresh(true)
				UI.UpdateSettings()
			end)
		else
			UI.Toast(W.L["No blocked drivers"], "info")
		end
		UI.UpdateSettings()
	end,
	eatsMage = function()
		local Eats = W.Eats
		if not Eats.IsOn() then return UI.Toast(W.L["Wuber Eats is off (Settings)"], "info") end
		if type(Eats.OpenMage) == "function" then call(Eats.OpenMage) end
	end,
	openStow = function() W.Stow.Safe("open", W.Stow.OpenShelf) end,
	thankReset = function()
		if db().thankWhisper == false then set("thankWhisper", true) end
		set("thankText", W.L["Thank you, {driver}! o/"])
	end,
	nameplates = turnOnPlates,
	-- tries refused actions again, then every check of W.SelfTest: the card under the row shows them
	check = function()
		if type(W.RetryBlocked) == "function" then call(W.RetryBlocked) end
		Mod.showCheck(Mod.CheckData(type(W.SelfTest) == "function" and call(W.SelfTest) or nil))
	end,
}
-- [draw]
---------------------------------------------------------------------------
-- Rows one by one, each at its y: Driving and This window are made of these. What stands under them is the page from its data (3.0.0)
---------------------------------------------------------------------------
-- (design 2) Rows that follow each other (the next one's y is where the last one ended) share a card; section() ends it.
local PAGE = { top = 8, tail = 16, between = 24, under = 10, part = 6, partGap = 10, field = 32, pill = 30 } -- (tail + top = between: the next page's first card stands as far off)

-- a heading of a page: big, calm words over their card
local function heading(parent, words)
	local h = T.Text(parent, "heading", "white", "LEFT", "bold")
	h.gap = PAGE.under
	h:SetText(words)
	st.headings = st.headings or {}
	st.headings[#st.headings + 1] = h
	return h
end

local function section(parent, y, title)
	parent.wuberRows = nil
	if y > 10 then y = y + 12 end
	local words = headingText(title)
	if not words then return y end
	local h = heading(parent, words)
	h:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD + 4, -y)
	h.topY = y
	return y + T.DrawnSize("heading") + PAGE.under
end

-- the card a row at y joins: the one the last row of this parent ended at y, else a new one
local function groupAt(parent, y)
	local g = parent.wuberRows
	if not g or g.nextY ~= y then
		g = T.RowGroup(parent, INNER)
		g:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, -y)
		g.topY, g.nextY = y, y
		parent.wuberRows = g
		st.groups = st.groups or {}
		st.groups[#st.groups + 1] = g
	end
	return g
end

-- A row: its name and a line under it on the left (both wrap: never cut, never "..."), the control on the right.
-- height: a number over 50 (room under the words for the caller's own control, which it anchors to r.below or r's bottom left, 16 and 12 in).
-- more: further T.RowGroup row options (right, value, on, onChange, onClick, buttonW).
-- Returns the row (r.label = its title, r.desc = its second line or caption; setting their text lays the row
-- out again) and the y under it. The whole row shows the tooltip.
local function row(parent, y, label, desc, tip, height, textW, more)
	local g = groupAt(parent, y)
	local o = { title = label, sub = desc, tip = { title = label, body = tip } }
	if type(more) == "table" then for k, v in pairs(more) do o[k] = v end end
	local room
	if tonumber(height) and height > 50 then
		room = height - 54
	end
	-- (2.8.2 review) a switch row whose name has a word wider than the room beside the switch (a long German compound:
	-- the game breaks Latin words only at spaces) gets its switch under the words instead, so the name has the whole width
	-- and is never cut. English and every row whose words fit are laid out as before.
	local under
	if o.right == "switch" and not room then
		local roomW = INNER - (T.ROW.pad + 4) - (44 + T.ROW.gap) - T.ROW.pad
		for word in tostring(label or ""):gmatch("%S+") do
			if (N(T.MeasureText(word, T.ROW.title, "bold")) or 0) * 1.08 > roomW then
				under = { on = o.on, onChange = o.onChange }
				o.right, o.on, o.onChange, room = nil, nil, nil, 26
				break
			end
		end
	end
	if room then
		o.below = CreateFrame("Frame", nil, parent)
		o.below:SetSize(INNER - 28, room)
	end
	local r = g:Row(o)
	r.label, r.desc = r.title, r.value or r.sub
	if under then
		-- the switch under the words, at their left (the row's tooltip on it too)
		r.switch = T.Toggle(o.below, under.on, function(on, t) if under.onChange then under.onChange(on, t) end end)
		r.switch:SetPoint("LEFT", o.below, "LEFT", 0, 0)
		r.switch.row = r
		T.Tip(r.switch, label, tip)
	end
	-- (speed) the new row is the card's last: it alone is laid out (Group:LayoutAppended; the whole card when it is not)
	if type(g.LayoutAppended) == "function" then g:LayoutAppended(r) else g:Layout() end
	local h = N(r:GetHeight()) or 44
	g.nextY = y + h
	st.rows[#st.rows + 1] = r
	index(r, label, desc, tip)
	return r, y + h
end

-- more room under a row's words (the badge picker's second line of badges): returns what was added
local function grow(r, extra)
	if not (r and r.below and r.group) then return 0 end
	r.below:SetHeight((N(r.below:GetHeight()) or 0) + extra)
	r.group:Layout()
	r.group.nextY = r.group.nextY + extra
	return extra
end

-- the height of a segmented control (30 unless its pills stacked)
local function segHeight(seg) return N(seg:GetHeight()) or 30 end

-- (quick wins) a quiet line of plain text under a switch's own words, inside the switch's row (the same card, no divider
-- between, no control). It wraps and the row grows; ctl is the switch (st.controls[...]), y the y under its row.
-- Returns the new y and the text. The row's label, sub line and tooltip are not touched.
local function fitNoteUnderPara(f, text)
	local ph = f.text:SetPara(text)
	local Panel = W.Mod("UI.Settings.Panel")
	for word in tostring(text):gmatch("%S+") do
		if (N(T.MeasureText(word, "caption", "regular")) or 0) * 1.07 > INNER - 28 then
			local lines = Panel and Panel.linesFor and Panel.linesFor(f.text, text, "caption", INNER - 28) or 1
			local had = f.text.paraLines or 1
			if lines > had then
				ph = ph + (lines - had) * (T.DrawnSize("caption") + T.Spacing("caption"))
				f.text:SetHeight(ph)
				Try(f.text, "SetMaxLines", lines + 1)
				f.text.paraLines = lines
			end
			break
		end
	end
	f:SetHeight(ph)
end

-- (2.8.0) mark: the row also gets the "You Drive, You Decide" mark (Mod.markYouDecide), after the note
local function noteUnder(ctl, y, text, mark)
	if mark then
		local ny, f = noteUnder(ctl, y, text)
		return Mod.markYouDecide(ctl, ny), f
	end
	local r = ctl and ctl.row
	if not (r and r.group and not r.below) then return y end
	local f = CreateFrame("Frame", nil, r)
	f:SetSize(INNER - 28, 14)
	f.text = T.Para(f, "caption", "muted", INNER - 28, "regular")
	f.text:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	fitNoteUnderPara(f, text)
	local before = N(r:GetHeight()) or 0
	r.below = f
	r.group:Layout()
	local extra = (N(r:GetHeight()) or before) - before
	r.group.nextY = r.group.nextY + extra
	return y + extra, f
end

local function toggleRow(parent, y, key, label, desc, tip, get, put)
	local r
	r, y = row(parent, y, label, desc, tip, nil, nil, { right = "switch", on = get(), onChange = function(on, self) put(on, self) end })
	local t = r.switch
	t.get, t.put, t.row = get, put, r
	st.controls[key] = t
	return y, r
end

local function fitExtraRows(g)
	for _, e in ipairs(g.wuberExtraRows or {}) do
		local r = e.r
		if r and r.switch and not r.under then -- (under: the switch and the pill stand under the words)
			local sw = N(r.switch:GetWidth()) or 44
			local room = math.max(100, INNER - 16 - sw - 8 - e.w - 20)
			if r.title then r.title:SetWidth(room) end
			if r.sub then r.sub:SetWidth(room) end
		end
	end
end

-- (k4) a pill's width: as it was unless its words, as the game draws them (about 7% over the font table) and the pill's
-- own padding (half its height each side) need more, so longer words are not cut; never under w.
function Mod.pillW(text, w, h)
	if type(T.MeasureText) ~= "function" then return w end
	local px, weight = "sub", "medium"
	if h >= 48 then px, weight = "heading", "bold" elseif h >= 36 then px, weight = "body", "medium" end
	local need = (N(T.MeasureText(text, px, weight)) or 0) * 1.07
	if T.poppins == false then need = math.max(need, N(T.FitWidth(nil, text, px, weight)) or 0) end -- (the game's own font: as wide as it says)
	return math.max(w, math.ceil(need) + h)
end

-- (k4) T.Segmented options: the opts as given while every label fits; else the segments are sized
-- by their words, with the padding at each side eased until the words fit the width
function Mod.segOpts(choices, width, height, opts)
	if type(T.MeasureText) ~= "function" then return opts end
	local ph = height - 4
	local px, weight = "sub", "medium"
	if ph >= 48 then px, weight = "heading", "bold" elseif ph >= 36 then px, weight = "body", "medium" end
	local pad = (type(opts) == "table" and tonumber(opts.pad)) or (ph / 2)
	local byLabel = type(opts) == "table" and opts.byLabel
	local n, texts, over = #choices, 0, false
	for _, ch in ipairs(choices) do
		local tw = (N(T.MeasureText(ch.label, px, weight)) or 0) * 1.05
		texts = texts + tw
		if not byLabel and tw + pad * 2 + 2 > (width - 4) / n then over = true end
	end
	-- sized by words, the segments shrink to the width in proportion: a little (2.5%) the labels take; much more than
	-- that cuts them
	if byLabel and (width - 4) / (texts + (pad * 2 + 2) * n) < 0.93 then over = true end
	if not over then return opts end
	local room = (width - 4 - texts) / n - 2
	return { byLabel = true, pad = math.max(2, math.min(pad, math.floor(room / 2))),
		stackIfTight = type(opts) == "table" and opts.stackIfTight or nil }
end

function Mod.segmented(parent, choices, value, onChange, width, height, opts)
	return T.Segmented(parent, choices, value, onChange, width, height, Mod.segOpts(choices, width, height, opts))
end

-- (k4) the row's words need more lines beside the pill than they did beside the switch alone (longer words): the
-- row gives the pill's width out of its own room, so the words wrap and the row grows. Returns how much it grew
-- (0 where the words fit as they are).
function Mod.widenRow(g, r, w)
	if not (r.switch and r.textX and g.width and T.ParaLines) then return 0 end
	local sw = N(r.switch:GetWidth()) or 44
	local room = math.max(100, INNER - 16 - sw - 8 - w - 20)
	local was = math.max(40, g.width - r.textX - (r.rightW + T.ROW.gap) - T.ROW.pad)
	if room >= was then return 0 end
	local more = T.ParaLines(r.titleText, T.ROW.title, "bold", room) > T.ParaLines(r.titleText, T.ROW.title, "bold", was)
	if not more and (r.subText or "") ~= "" then
		more = T.ParaLines(r.subText, T.ROW.sub, "regular", room) > T.ParaLines(r.subText, T.ROW.sub, "regular", was)
	end
	if not more then return 0 end
	local before = N(r:GetHeight()) or 0
	r.rightW = g.width - r.textX - T.ROW.pad - T.ROW.gap - room
	g:Layout()
	local grew = (N(r:GetHeight()) or before) - before
	g.nextY = g.nextY + grew
	return grew
end

local function attachSwitchButton(r, key, text, width, tipTitle, tipBody, onClick)
	-- (#261) the pill is as wide as it was unless its words, as the game draws them (about 7% over the font table), need more: its label
	-- stands 8 in from each end (a capsule's curve is under the words only past that), not 13, so the row beside it keeps its room
	local PAD = 8
	width = math.max(width, math.ceil(T.MeasureText(text, "sub", "medium") * 1.07) + PAD * 2 + 2)
	local b = T.Pill(r, text, "dark", width, 26)
	b.label:ClearAllPoints()
	b.label:SetPoint("LEFT", b, "LEFT", PAD, 0)
	b.label:SetPoint("RIGHT", b, "RIGHT", -PAD, 0)
	b.label.wuberRoom = width - PAD * 2
	b.label:SetText(text or "")
	b:SetPoint("RIGHT", r.switch, "LEFT", -8, 0)
	b.fill:SetColor("raised")
	b:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
	safeScript(b, "OnClick", function() onClick(b) end)
	T.Tip(b, tipTitle, tipBody)
	if key then st.controls[key] = b end
	local g = r.group
	local extra = 0
	if g then
		if not g.wuberExtraRows then
			g.wuberExtraRows = {}
			local orig = g.Layout
			g.Layout = function(self, ...)
				local h = orig(self, ...)
				fitExtraRows(self)
				return h
			end
		end
		g.wuberExtraRows[#g.wuberExtraRows + 1] = { r = r, w = width }
		fitExtraRows(g)
		extra = Mod.widenRow(g, r, width)
	end
	return b, extra
end

-- one small button at the row's right (fitted to its words unless a width is given)
local function buttonRow(parent, y, key, label, desc, tip, text, onClick, width)
	local r
	r, y = row(parent, y, label, desc, tip, nil, nil, { right = "button", value = text, buttonW = width, onClick = function(_, b) onClick(b) end })
	local b = r.button
	b.row = r
	st.controls[key] = b
	return y, b, r
end

-- (decisions N) After a reset: "3 settings reset." with an Undo button for 10 s (UI.UndoToast). n: how many saved
-- values the reset changed; undo puts exactly those back. Nothing changed: the reset's old line (same), unless an
-- Undo is still up (a second click on Reset must not take it away).
local function resetDone(n, undo, same)
	if n > 0 and type(UI.UndoToast) == "function" then
		return UI.UndoToast(W.Plural(n, "%d setting reset.", "%d settings reset."), undo)
	end
	if not (type(UI.UndoPending) == "function" and UI.UndoPending()) then UI.Toast(same, "info") end
end

local function sendingRow(parent, y)
	local r
	r, y = row(parent, y, SENDING.title, SENDING.text, SENDING.tip)
	st.sendingRow = r
	return y
end

-- a label with a text field under it (commit on Enter / focus lost)
local function fieldRow(parent, y, key, label, desc, tip, get, put, opts2)
	local r
	r, y = row(parent, y, label, desc, tip, 88)
	-- round 9: the box is 12 wider and its text 5 nearer each end, so a default list ("summon summons summ
	-- sum inv invite ride taxi") shows whole, never cut short (the pill's round ends still clear it)
	local f = T.Field(r, INNER - 16, 30, {
		max = opts2 and opts2.max or 120, placeholder = opts2 and opts2.placeholder or "", size = "caption",
		get = get, onCommit = function(text) put(text) end,
	})
	f:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 8, 12)
	f.edit:ClearAllPoints()
	f.edit:SetPoint("TOPLEFT", f, "TOPLEFT", 10, 0)
	f.edit:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 0)
	T.Tip(f.edit, label, tip)
	f.get = get
	st.controls[key] = f
	st.fields[#st.fields + 1] = f
	return y, f, r
end

local function ridersWaitingRow(parent, y)
	return toggleRow(parent, y, "ridersWaiting", W.L["Tell me when riders are waiting"], "",
		W.L["When you are not driving and two or more riders are waiting where no driver is open, shows a gold dot on the minimap button and the Drive tab, never in combat or in an instance. Off: no dot."], -- Tip
		function() return db().ridersWaiting ~= false end,
		function(on) set("ridersWaiting", on and true or false) end)
end

-- (2.8.2) news inside a battleground (W.NewsHeldInside); off by default
local function bgAlertsRow(parent, y)
	return toggleRow(parent, y, "bgAlerts", W.L["Alerts in battlegrounds"], "",
		W.L["Off: Wuber keeps its news quiet inside every dungeon, raid, battleground and arena. On: inside a battleground only, news that still reaches you there rings and shows as in the open world, such as a favourite driver coming online. Trade chat isn't there, and while a match runs the game keeps most chat from addons, so possible buyers and riders' requests usually reach you only after you leave. Pop-ups wait until your fight ends. Arenas, dungeons and raids stay quiet, and Wuber never invites or whispers anyone for you in a battleground."], -- Tip
		function() return db().bgAlerts == true end,
		function(on) set("bgAlerts", on and true or nil) end)
end

-- the rows features declare for a page (Mod.FeatureItems), at y, for a page of the older kind
function Mod.featureRows(parent, y, page)
	for _, it in ipairs(Mod.FeatureItems(page)) do
		local id = it.id
		y = toggleRow(parent, y, id, it.title, it.sub, it.tip, function() return Mod.Value(id) end, function(on) UI.Act(Mod, "set", { id = id, on = on }) end)
		st.index[#st.index].find = it.find
	end
	return y
end

---------------------------------------------------------------------------
-- (3.0.0) A page of settings from its data
---------------------------------------------------------------------------
-- p = Mod.Page(frame, mod, arg[, makers]): draws what mod.Data(arg) says on frame (a page Panel made) and keeps it so. mod is the
-- file that owns the page: mod.Data(arg) -> { groups = { group ... } }, mod.Acts (each click is a UI.Act), and mod.Value(id) -> how a
-- setting stands now (the search and the home's switches ask it).
--   group: { id, title (a heading, or nil), rows = { row ... } }
--   row:   { id, kind, title, sub (the line under it), tip, find (more words for the search), icon, hidden (not shown; made when it first shows),
--            off (why it can't be changed now), note (a quiet line under everything), mark (a gold line over the title),
--            act (its name in mod.Acts; "set" by itself), arg (more fields for the act),
--            extra = { id, label, tip, tipTitle, act, sure, off, hidden, found } a small button of the same row (found: search knows it by its own name) }
--   kinds: "switch"  on
--          "choice"  value, choices = { { value, label, tip } ... }
--          "slider"  value, min, max, step, format(v), widest (the room for the value's words); big = true: the value as a big gold number
--                    over it, with unit (a quiet word) beside it
--          "field"   value (the text saved), hint, max; its extra stands beside the box
--          "button"  label, sure (the question before it does it), style
--          "text"    words only
--          a name in makers: makers[name](row, item, page) -> a frame made on row; part:Fit(width) -> height, part:Sync(item)
-- The act gets { id =, on = } (a switch), { id =, value = } (the others), { id = } (a button; an extra's own id), and arg's fields.
-- It may answer false, a reason, and words: they stand in place of the row's line until it goes well, and are said in a toast.
--   p:Sync()      reads the data again: words, values and which rows stand. After an act it does so by itself; Mod.SyncPages() for all.
--   p:Fit(width)  the page in another width; p:FitStep(width) one card of it a call. (UI.Settings.Panel fitPages: a wide pane is filled with it)
--   p:RowTop(id)  how far down the page a row begins; p.rows[id] (a T.RowGroup row); p.onPlace(p), after each layout
-- st.controls[id] is the control itself (.get, .put, .row), as for the older rows.
local Page = {}
Page.__index = Page

local function pages()
	if st.madeWith ~= st.controls then st.madeWith, st.made = st.controls, {} end -- (Settings made anew: the old pages are gone)
	return st.made
end

local function pillOf(r, item, page)
	local b = T.Pill(r, item.label, item.style or "dark", Mod.pillW(item.label, 72, PAGE.pill), PAGE.pill)
	b.row, st.controls[item.id] = r, b
	function b.Sync(self, it)
		self:Offer({ label = it.label, tip = it.tip, tipTitle = it.tipTitle or it.label, act = "press", arg = { id = it.id }, sure = it.sure, off = it.off }, page)
	end
	return b
end
local function besideFit(f, w) -- a box with its button beside it, both on one line
	local b, bw = f.beside, nil
	if b and b.stands then -- (as wide as the game draws its words: it stands at the row's edge, where a pill can't grow by itself)
		local need = math.max(N(T.FitWidth(b.label, b.label.wuberText or "")) or 0, N(Try(b.label, "GetUnboundedStringWidth")) or 0)
		bw = math.min(math.max(N(b:GetWidth()) or 0, math.ceil(need) + PAGE.pill + 2), math.floor(w / 2))
		b:SetWidth(bw)
	end
	f:SetWidth(bw and w - bw - 8 or w)
	if b then
		T.PlaceOnce(b, "LEFT", f, "RIGHT", 8, 0)
	end
	return PAGE.field
end

-- the part under a row's words, by the row's kind
local PARTS = {}
function PARTS.choice(r, item, page)
	-- (a little less air at the sides of the words where that keeps all of them on one line in the narrow window too)
	local room, need, n = page:Room(r), 0, #item.choices
	for _, ch in ipairs(item.choices) do need = need + math.ceil(N(T.FitWidth(nil, ch.label, "sub", "medium")) or 0) + 2 end
	local pad = math.floor((room - math.max(0, page.width - WIN_W) - 4 - need) / n / 2)
	local s = T.Segmented(r, item.choices, item.value, function(v) page:Do(item.id, "value", v) end, room, 30, pad >= 7 and pad < 13 and { pad = pad } or nil)
	for i, choice in ipairs(item.choices) do
		if choice.texture then
			local segment = s.buttons[i]
			local icon = segment:CreateTexture(nil, "ARTWORK")
			icon:SetSize(22, 22)
			icon:SetPoint("CENTER", segment)
			icon:SetTexture(choice.texture)
		end
	end
	st.controls[item.id] = s
	function s.Sync(self, it) if self.value ~= it.value then self:SetValue(it.value) end end
	return s
end
function PARTS.slider(r, item, page)
	local part, big = CreateFrame("Frame", nil, r), nil
	local function words(v) return item.format and item.format(v) or tostring(v) end
	if item.big then
		big = T.Text(part, "display", "fare", "LEFT", "bold")
		big:SetPoint("TOPLEFT", part, "TOPLEFT", 0, 0)
		part.unit = T.Text(part, "sub", "quiet", "LEFT", "regular")
		part.unit:SetPoint("BOTTOMLEFT", big, "BOTTOMRIGHT", 8, 4)
		part.unit:SetText(item.unit or "")
	end
	local s = T.Slider(part, page:Room(r), {
		min = item.min, max = item.max, step = item.step, value = item.value, labelW = item.big and 0 or item.widest,
		format = function(v) return big and "" or words(v) end,
		show = big and function(v) big:SetText(words(v)) end or nil,
		onChange = function(v) page:Do(item.id, "value", v) end,
	})
	s.row, s.big = r, big
	part.slider = s
	st.controls[item.id] = s
	T.Tip(s, item.title, item.tip)
	function part.Fit(self, w)
		local y = big and T.DrawnSize("display") + 10 or 0
		self:SetSize(w, y + 24)
		T.PlaceOnce(s.holder, "TOPLEFT", self, "TOPLEFT", 0, -y)
		s:Fit(w)
		return y + 24
	end
	function part.Sync(_, it)
		if not s.pending and s.value ~= it.value then s:Set(it.value) end
	end
	return part
end
function PARTS.field(r, item, page)
	local f = T.Field(r, page:Room(r), PAGE.field, { max = item.max or 120, placeholder = item.hint or "", size = "sub",
		get = function() return page.items[item.id].value or "" end,
		onCommit = function(text) page:Do(item.id, "value", text) end })
	T.Tip(f.edit, item.title, item.tip)
	st.controls[item.id] = f
	f.Fit = besideFit
	local sync = f.Sync
	function f.Sync(self) sync(self) end
	return f
end

local RIGHT = { switch = "switch", button = "button" }
-- the quiet line under everything, made when the row first has one
local function noteOf(r, page)
	local note = T.Para(r, "caption", "muted", page:Room(r), "regular")
	note.paraSlack, note.paraTight = 1, true
	function note.Fit(self, w)
		self.paraW = w -- (its lines are counted in this width, not in the one it was made with)
		self:SetWidth(w)
		return self:SetPara(self.words or "")
	end
	function note.Sync(self, it) self.words = it.note end
	r.note, r.parts[#r.parts + 1] = note, note
	r.hold = r.hold or CreateFrame("Frame", nil, r)
end

local function makeRow(page, box, item)
	local id, r = item.id, nil
	r = box:Row({ title = item.title, sub = item.sub, icon = item.icon, tip = { title = item.title, body = item.tip },
		right = RIGHT[item.kind], value = item.label, on = item.on, subSlack = 1,
		onChange = function(on) return page:Do(id, "on", on) end })
	r.label, r.desc, r.id, r.parts, r.was = r.title, r.sub, id, {}, {}
	r.title.paraSlack = 1 -- (even gaps: the words count as wide as they are, and a line the game cuts still gets its room, T.ParaFit)
	local maker = PARTS[item.kind] or page.makers and page.makers[item.kind]
	if maker then
		local part = maker(r, item, page)
		r.part, r.parts[1] = part, part
	end
	if item.extra then
		local b = pillOf(r, item.extra, page)
		r.extra = b
		if item.kind == "field" then r.part.beside = b else r.parts[#r.parts + 1] = b end
	end
	if #r.parts > 0 then r.hold = CreateFrame("Frame", nil, r) end
	local c = r.switch or r.button or st.controls[id]
	if c then
		st.controls[id], c.row = c, r
		c.get = function()
			if page.mod.Value then return page.mod.Value(id) end
			local it = page.items[id]
			if item.kind == "switch" then return it.on end
			return it.value
		end
		c.put = function(v) return page:Do(id, item.kind == "switch" and "on" or "value", v) end
	end
	local rec = { frame = r, label = item.title }
	r.found, st.index[#st.index + 1] = rec, rec
	if item.extra and item.extra.found then
		r.extraFound = { label = item.extra.label }
		st.index[#st.index + 1] = r.extraFound
	end
	st.rows[#st.rows + 1] = r
	return r
end

-- the parts under the words, one under the other: the row gets their height
local function fitParts(page, r)
	if not r.hold then return end
	local w, y = page:Room(r), PAGE.part
	for _, part in ipairs(r.parts) do
		if part.stands ~= false then
			T.PlaceOnce(part, "TOPLEFT", r.hold, "TOPLEFT", 0, -y)
			y = y + (part == r.extra and PAGE.pill or part:Fit(w)) + PAGE.partGap
		end
	end
	r.below = y > PAGE.part and r.hold or nil
	r.hold:SetSize(w, math.max(1, y - PAGE.partGap))
	if r.was.tall ~= y then r.was.tall, r.group.dirty = y, true end
end

-- what a refusal's words stand for: with another line under the row, or another reason why it can't be used, they are over
local function saidOver(item) return (item.sub or "") .. "\n" .. tostring(item.off or "") end
local function paintRow(page, r, item)
	if r.said and r.saidOver ~= saidOver(item) then r.said = nil end
	local was, sub = r.was, r.said or item.sub or ""
	-- (every redraw comes by here: a row with other words, or that comes or goes, has its card laid out again, see Page:Layout)
	if was.title ~= item.title or was.sub ~= sub or was.mark ~= item.mark or was.label ~= item.label or was.off ~= r.off then
		was.title, was.sub, was.mark, was.label, was.off = item.title, sub, item.mark, item.label, r.off
		r.group.dirty = true
	end
	r:SetTitle(item.title)
	r:SetSub(sub)
	r:SetMark(item.mark)
	local rec, x = r.found, item.extra
	rec.label, rec.desc, rec.tip, rec.find = item.title, item.sub, item.tip, item.find
	if r.tipWas ~= item.tip then
		r.tipWas = item.tip
		T.Tip(r, item.title, item.tip)
		if r.switch then T.Tip(r.switch, item.title, item.tip) end
	end
	if r.switch then
		local on = item.on and true or false
		if r.switch.on ~= on then r.switch:SetOn(on) end
		if r.offWas ~= item.off then
			r.offWas = item.off
			r.switch:SetOff(item.off)
		end
	elseif r.button then
		r:SetValue(item.label)
		r.button:Offer({ label = item.label, tip = item.tip, tipTitle = item.title, act = "press", arg = { id = item.id }, sure = item.sure, off = item.off, style = item.style }, page)
	end
	if r.extra then
		local stands = x ~= nil and not x.hidden
		r.extra.stands = stands
		if r.extraFound then r.extraFound.frame = stands and r or nil end
		if stands then
			if r.extraFound then r.extraFound.label, r.extraFound.tip = x.label, x.tip end
			r.extra:Sync(x)
		else r.extra:Offer(nil) end
	end
	if r.part and r.part.Sync then r.part:Sync(item) end
	if item.note and not r.note then noteOf(r, page) end
	if r.note then
		r.note.stands = item.note ~= nil
		r.note:SetShown(r.note.stands)
		r.note:Sync(item)
	end
end

function Page:Room(r) return r.group.width - r.textX - T.ROW.pad end

local function makeGroup(page, id)
	local box = T.RowGroup(page.frame, page.width - PAD * 2)
	box.id, box.topY, box.nextY = id, 0, 0
	box.onLayout = function() page:Place() end
	st.groups = st.groups or {}
	st.groups[#st.groups + 1] = box
	page.boxes[id] = box
	return box
end

-- A page has another height now: Settings is laid out in the next frame, once for all the pages that grew meanwhile (st.layDue, taken back by
-- UI.LayoutSettings itself). While nobody sees Settings it waits until it is seen (UI.Settings.Panel makeHead).
function Mod.AskLayout()
	if st.layDue then return end
	st.layDue = true
	W.After(0, function() if st.layDue and st.panel and st.panel:IsVisible() then UI.LayoutSettings() end end)
end

-- the groups one under the other: a heading over its card, the same air between all of them. quiet: who calls asks for the layout itself
function Page:Place(quiet)
	if self.busy then return end
	local y, first = PAGE.top, true
	for _, box in ipairs(self.order) do
		local any = false
		for _, r in ipairs(box.rows) do if not r.off then any = true break end end
		if box:IsShown() ~= any then box:SetShown(any) end
		if box.head and box.head:IsShown() ~= any then box.head:SetShown(any) end
		if any then
			if not first then y = y + PAGE.between end
			first = false
			-- (nobody else places a card or its heading: one that stands there already is let be, at every redraw of all the pages)
			if box.head then
				if box.head.topY ~= y then T.PlaceOnce(box.head, "TOPLEFT", self.frame, "TOPLEFT", PAD + 4, -y) end
				box.head.topY = y
				y = y + T.DrawnSize("heading") + PAGE.under
			end
			if box.stands ~= y then T.PlaceOnce(box, "TOPLEFT", self.frame, "TOPLEFT", PAD, -y) end
			box.topY, box.stands = y, y
			y = y + (N(box:GetHeight()) or 0)
		end
	end
	y = y + PAGE.tail
	local grew = self.frame.baseH ~= y
	self.height, self.frame.baseH = y, y
	if self.onPlace then self.onPlace(self) end
	if grew and st.panel and not quiet then Mod.AskLayout() end
end

local function layBox(self, box, all)
	for _, r in ipairs(box.rows) do if not r.off then fitParts(self, r) end end
	if all or box.dirty then
		box.dirty = nil
		box:LayoutNow()
	end
end
-- same: only a redraw at the same width. A card nobody sees (hidden, or of another section than the one on show), with nothing new in it,
-- then stays as it is (the pages are redrawn each time Settings opens, all of them in one go). A page that waits for its new width
-- (UI.Settings.Panel fitPages) is laid out then.
function Page:Layout(same)
	if same and self.waits then return end
	local all = not same or self.frame:IsVisible() and (st.sec == nil or self.frame.page == nil or self.frame.page == st.sec)
	self.busy = true
	for _, box in ipairs(self.order) do layBox(self, box, all) end
	self.busy = nil
	self:Place()
end

local function sync(self)
	local data = self.mod.Data(self.arg)
	self.order = {}
	for _, r in pairs(self.rows) do r.off = true end
	local here = {}
	for _, g in ipairs(data.groups) do
		local box = self.boxes[g.id] or makeGroup(self, g.id)
		self.order[#self.order + 1], here[box] = box, true
		if g.title then
			box.head = box.head or heading(self.frame, g.title)
			box.head:SetText(g.title)
		end
		local list = {}
		for _, item in ipairs(g.rows) do
			self.items[item.id] = item
			local r = self.rows[item.id]
			if not r and not item.hidden then
				r = makeRow(self, box, item)
				self.rows[item.id] = r
			end
			if r then
				r.waits = item.waits and not item.hidden or nil -- (for Advanced mode: UI.Settings.Find says so)
				r.off = item.hidden and true or r.waits or false
				r:SetShown(not r.off)
				paintRow(self, r, item)
				list[#list + 1], list[r] = r, true
			end
		end
		for _, r in ipairs(box.rows) do -- (rows the data has no more stay behind the others, hidden)
			if not list[r] then
				if not r.was.off then r.was.off, box.dirty = true, true end
				r:Hide()
				list[#list + 1] = r
			end
		end
		for i, r in ipairs(list) do box.rows[i] = r end
	end
	for _, box in pairs(self.boxes) do if not here[box] then box:Hide() end end -- (the others are shown or hidden by Page:Place)
	self:Layout(true)
end
function Page:Sync()
	if self.syncing then return end
	self.syncing, self.busy, self.stale = true, true, nil
	W.Safe("settings page", sync, self)
	self.syncing, self.busy = nil, nil
end

-- (3.0.0) after a change from somewhere else: a page nobody sees is drawn again when it is shown
function Page:SyncSeen()
	if self.frame:IsVisible() then self:Sync() else self.stale = true end
end

-- the width alone, as T.RowGroup's Fit has it: Layout, or FitStep card by card, lays each card out once, its parts fitted first
local function setWidth(self, width)
	if self.width == width then return end
	self.width = width
	self.frame:SetWidth(width)
	for _, box in pairs(self.boxes) do
		box.width, box.dirty = width - PAD * 2, true
		box:SetWidth(box.width)
		for _, row in ipairs(box.rows) do row:SetWidth(box.width) end
	end
end
function Page:Fit(width)
	self.waits = nil
	setWidth(self, width)
	if self.onWidth then self:onWidth(width) end -- (what the page's own file fits by hand)
	self:Layout()
	return self.height
end
-- one card of it, for a page nobody sees (UI.Settings.Panel fitPages); true once all of them stand in that width
function Page:FitStep(width)
	if self.width ~= width then
		setWidth(self, width)
		if self.onWidth then self:onWidth(width) end
	end
	local done
	self.busy = true
	for _, box in ipairs(self.order) do
		if box.dirty then
			if done then
				self.busy = nil
				return false
			end
			layBox(self, box)
			done = true
		end
	end
	self.busy, self.waits = nil, nil
	self:Place(true)
	return true
end

function Page:RowTop(id)
	local r = self.rows[id]
	if not r then return nil end
	local y = r.group.topY
	for _, o in ipairs(r.group.rows) do
		if o == r then return y end
		if not o.off then y = y + (N(o:GetHeight()) or 0) end
	end
end

-- a click or a new value: the act, what it says, and the page as it stands after it
function Page:Do(id, field, v)
	local item = self.items[id]
	if item and item.commit and field then
		local ok, accepted, words = W.Safe("feature setting", item.commit, v)
		return self:Said(id, ok and accepted ~= false, words)
	end
	local arg = { id = id }
	for k, x in pairs(item and item.arg or {}) do arg[k] = x end
	if field then arg[field] = v end
	local ok, _, words = UI.Act(self.mod, item and item.act or "set", arg)
	return self:Said(id, ok, words)
end
function Page:Said(id, ok, words)
	local r = self.rows[id]
	if ok ~= false then words = nil end
	if r then r.said, r.saidOver = words, words and saidOver(self.items[id]) end
	self:Sync()
	if words then UI.Toast(words, "warn") end
	return ok
end

function Mod.Page(frame, mod, arg, makers)
	local p = setmetatable({ frame = frame, mod = mod, arg = arg, makers = makers, width = N(frame:GetWidth()) or WIN_W, rows = {}, items = {}, boxes = {}, order = {} }, Page)
	-- a button's offer is asked of the page, which asks the file and draws itself again
	p.Acts = { press = function(a)
		for id, item in pairs(p.items) do
			if id == a.id then return p:Do(id) end
			local x = item.extra
			if x and x.id == a.id then
				local ok, _, words = UI.Act(mod, x.act, { id = x.id })
				return p:Said(id, ok, words)
			end
		end
	end }
	local all = pages()
	all[#all + 1] = p
	p:Sync()
	-- (a refusal's words go with the page: they are not there when the player comes back)
	frame:HookScript("OnShow", function()
		local had = false
		for _, r in pairs(p.rows) do if r.said then r.said, had = nil, true end end
		if had or p.stale then p:Sync() end
	end)
	return p
end
function Mod.SyncPages() for _, p in ipairs(pages()) do p:Sync() end end
-- the page mod made for this arg (this file's own: "riding", "ridingAdv", "map", "mapAdv", "sound", "check"), or nil
function Mod.Shown(arg, mod)
	for _, p in ipairs(pages()) do if p.arg == arg and p.mod == (mod or Mod) then return p end end
end
function Mod.Refit() if st.panel then for _, p in ipairs(pages()) do p:Fit(p.width) end end end

---------------------------------------------------------------------------
-- The pages of Settings made here: Riding, Map, Sound and effects, the check and the footer of This window. UI.Settings.Panel
-- calls each with its makePage(page, advanced), in the order the pages stand.
---------------------------------------------------------------------------
function Mod.buildRidingPage(makePage)
	-- Riding: always shown
	st.riding = makePage("riding", false)
	st.secY = { riding = { st.riding, 0 } }
	local p = Mod.Page(st.riding, Mod, "riding")
	function p:onPlace()
		st.eatsY = self:RowTop("eatsOff") -- (OpenSettings("eats"))
		st.hiddenRow, st.hiddenRowFrame = st.controls.hidden, self.rows.hidden
	end
	p:onPlace()
	-- Riding: Advanced
	st.ridingAdv = makePage("riding", true)
	local a = Mod.Page(st.ridingAdv, Mod, "ridingAdv")
	st.sendingRow = a.rows.sending
end

function Mod.buildMapPage(makePage)
	local map = makePage("map", false)
	st.secY.map = { map, 0 }
	st.mapRow = Mod.Page(map, Mod, "map").rows.mapPins
	if Mod.HasEmblem() then Mod.Page(makePage("map", true), Mod, "mapAdv") end
end

function Mod.buildSoundPage(makePage)
	st.sound = makePage("sound", false)
	st.secY.sound = { st.sound, 0 }
	Mod.Page(st.sound, Mod, "sound")
end

-- Check my game and its results card in a frame of their own, so the check is the last row of the page in both modes, directly
-- above the footer. Panel makes the frame as tall as the card (st.winBase: where the card begins).
function Mod.buildCheckPage(makePage)
	st.winChk = makePage("window", false)
	local res = T.Card(st.winChk, INNER, 60, { kind = "plain" })
	res.head = T.Para(res, "body", "white", INNER - 32, "bold")
	res.head:SetPoint("TOPLEFT", res, "TOPLEFT", 16, -14)
	res.lines = {}
	res:Hide()
	st.results = res
	local p = Mod.Page(st.winChk, Mod, "check")
	function p:onPlace()
		st.checkRowY = self:RowTop("check")
		st.checkY = st.checkRowY + self.rows.check:GetHeight() + 10
		st.winBase = st.checkY
		T.PlaceOnce(res, "TOPLEFT", st.winChk, "TOPLEFT", PAD, -st.checkY)
		if res:IsShown() then Mod.layCheck() end
	end
	p:onPlace()
	st.checkPage = p
end

local function checkLine(res, i)
	local l = res.lines[i]
	if l then return l end
	l = CreateFrame("Frame", nil, res)
	l.icon = T.Icon(l, "check", 14, "glow", "ARTWORK")
	l.icon:SetPoint("TOPLEFT", l, "TOPLEFT", 0, -3)
	l.text = T.Para(l, "caption", "white", 100, "medium")
	l.text:SetPoint("TOPLEFT", l, "TOPLEFT", 24, -3)
	l.text.paraSlack, l.text.paraTight = 1, true
	l:EnableMouse(true)
	T.Tip(l, function(self) return self.name end, function(self)
		if self.extra then return self.ok and W.L["Fine."] or W.L["Needs a look: see your Drive tab."] end
		if self.ok then return W.L["Works in your game."] end
		return W.Lf("Not working: %s. Wuber carries on without it.", self.detail or W.L["unknown"])
	end)
	res.lines[i] = l
	return l
end

-- the card in the page's width: every line whole, under the head's own lines
function Mod.layCheck()
	local res = st.results
	local room = st.checkPage.width - PAD * 2 - 32
	res:SetWidth(room + 32)
	res.head.paraW = room
	res.head:SetWidth(room)
	local y = 14 + math.ceil(res.head:SetPara(res.words)) + 8
	for _, l in ipairs(res.lines) do
		if l:IsShown() then
			l.text.paraW = room - 24
			l.text:SetWidth(room - 24)
			local h = math.max(20, math.ceil(l.text:SetPara(l.words)) + 6)
			l:SetSize(room, h)
			T.PlaceOnce(l, "TOPLEFT", res, "TOPLEFT", 16, -y)
			y = y + h + 2
		end
	end
	res:SetHeight(y + 12)
end

-- what the check found (Mod.CheckData), in the card under its row
function Mod.showCheck(found)
	local res = st.results
	res.words = found.head
	res.head:SetTextColor(T.RGB(found.good and "glow" or "red"))
	for i, item in ipairs(found.lines) do
		local l = checkLine(res, i)
		l.name, l.ok, l.detail, l.extra = item.name, item.ok, item.detail, item.extra or false
		l.words = item.name .. (not item.ok and item.detail and "  ·  " .. item.detail or "")
		T.SetIcon(l.icon, item.ok and "check" or "close")
		l.icon:SetVertexColor(T.RGB(item.ok and "glow" or "red"))
		l.text:SetTextColor(T.RGB(item.ok and "white" or "red"))
		l:Show()
	end
	for i = #found.lines + 1, #res.lines do res.lines[i]:Hide() end
	res:Show()
	Mod.layCheck()
	A.FadeIn(res, 0.25)
	UI.LayoutSettings()
	Mod.viewCheck()
end

-- the results come into view whole: from the Check row on when all of it fits, else the card's foot with the footer's line under it
function Mod.viewCheck()
	if not (st.clip and st.scrollMax) then return end
	local rowTop = (st.restTop or 0) + st.checkRowY
	local foot = st.frameTop[st.winFoot] or 0
	local bottom = foot + 8 + (N(st.about:GetStringHeight()) or 13) + 4
	local room = N(st.clip:GetHeight()) or 0
	-- (the 4 after the footer line are only margin: a page that is 4 short of fitting still shows the Check row whole)
	local want = bottom - rowTop <= room and rowTop - 4 or bottom - 4 - room
	st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax, want))
	if st.scrollTarget == st.scroll then return end
	st.scroll = st.scrollTarget
	st.content:ClearAllPoints()
	st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
end

function Mod.buildAboutPage(makePage)
	-- This window: footer (About + Pioneers credits)
	local winFoot = makePage("window", false)
	st.winFoot = winFoot
	st.about = T.Text(winFoot, "caption", "quiet", "CENTER", "regular")
	st.about:SetWidth(INNER)
	Try(st.about, "SetWordWrap", true)
	st.about:SetText(aboutText())
	winFoot.baseH = 60
end

local function syncUpdates()
	if st.about then st.about:SetText(aboutText()) end
end
-- the pages made here (and the alert row Driving shows too) show their saved values
local function syncRiding()
	Mod.SyncPages()
	local t = st.controls.ridersWaiting
	if t then
		local on = t.get() and true or false
		if t.on ~= on then t:SetOn(on) end
	end
end
-- [end]
-- (round 11) a newer version trusted while Settings is open: its lines say so at once
W.Listen("NEWER_VERSION", function() syncUpdates() end)
W.Listen("FONT_READY", function() Mod.Refit() end)
W.Listen("TEXT_SCALE", function() Mod.Refit() end)

-- internals other modules use (bound at load by later modules, or called late)
Mod.INNER, Mod.PAD, Mod.TOP_H, Mod.WIN_W = INNER, PAD, TOP_H, WIN_W
Mod.S, Mod.N, Mod.call, Mod.db, Mod.set, Mod.st, Mod.safeScript, Mod.inCombat, Mod.isWarlock = S, N, call, db, set, st, safeScript, inCombat, isWarlock
Mod.NOTES, Mod.KEYWORDS, Mod.LISTWORDS, Mod.SENDING, Mod.index, Mod.headingText = NOTES, KEYWORDS, LISTWORDS, SENDING, index, headingText
Mod.aboutText, Mod.hiddenCount, Mod.friendlyPlatesOn, Mod.turnOnPlates = aboutText, hiddenCount, friendlyPlatesOn, turnOnPlates
Mod.section, Mod.row, Mod.grow, Mod.segHeight, Mod.toggleRow, Mod.buttonRow, Mod.fieldRow = section, row, grow, segHeight, toggleRow, buttonRow, fieldRow
Mod.noteUnder, Mod.fitNoteUnderPara, Mod.attachSwitchButton, Mod.resetDone, Mod.sendingRow = noteUnder, fitNoteUnderPara, attachSwitchButton, resetDone, sendingRow
Mod.ridersWaitingRow, Mod.bgAlertsRow = ridersWaitingRow, bgAlertsRow
Mod.syncRiding, Mod.syncUpdates = syncRiding, syncUpdates
function Mod.runCheck() Mod.Acts.check() end
