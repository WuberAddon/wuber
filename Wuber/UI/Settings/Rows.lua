-- Module: UI.Settings.Rows
-- Purpose: Settings building blocks and option logic: rows, toggles, buttons, "Check my game"; and the
--   pages made of them: Riding, Map, Sound and effects, the check and the footer of This window. (design 2) A page is groups of rows (T.RowGroup): row() adds a row to the group of the row before it,
--   section() starts a new group under a quiet heading that does not say the page's name again.
-- API: UI.settings, Mod.Page (3.0.0: a page of settings drawn from its file's Mod.Data; its chapter below), Mod.SyncPages, Mod.FitPages
-- Internals: Page (Sync, Fit, Place, RowTop, Do), PARTS, PAGE, heading, makeRow, paintRow, fitParts, LISTWORDS, buildOverHead, buildNotesSwitch, INNER, KEYWORDS, N, PAD, S, TOP_H, WIN_W, index, tipsOn, setTips, buildRiding8, buildRidingAdv,
--   fieldRow, sliderRow, segHeight, attachSwitchButton, ridersWaitingRow and bgAlertsRow (the two alert rows Driving shows too),
--   buildRidingPage, buildMapPage, buildSoundPage, buildCheckPage, buildAboutPage (UI.Settings.Panel calls them), timeFormat, featureRows (every page calls it),
--   eatsRow, stowRows, syncRiding, buttonRow, call, db, hiddenCount, inCombat, isWarlock, row, runCheck,
--   safeScript, section, headingText, groupAt, grow, set, st, toggleRow, friendlyPlatesOn, turnOnPlates, newerVersion, aboutText,
--   syncUpdates (round 11); (decisions N) resetDone ("3 settings reset." with Undo for 10 s), SENDING and sendingRow (the
--   one quiet row that states what Wuber sends, and how much; its numbers are the code's: see SENDING);
--   (quick wins) NOTES (the two lines' words), noteUnder (a quiet line of what Wuber won't do under
--   a switch, inside the switch's own row; st.notes.autoInvite / st.notes.autoReply);
--   set from outside: markYouDecide (UI.Settings.Pages; noteUnder calls it), syncStarterNote and sync8 (UI.Settings.Panel), and the old
--   names of what moved to UI.Settings.Pages (Driving) and UI.Settings.ThemePicker (This window)
-- Uses: UI.Kit
-- Later: UI.Tips (IsOn, SetOn: the Tips switch), UI.Settings.Panel (linesFor), FX.Emblem (W.Emblem: the Pioneer emblem rows)
-- Events: listens Listen NEWER_VERSION, FONT_READY, TEXT_SCALE; fires SETTINGS
-- Standalone: no
-- Test: tests/ui/settings/rows_test.lua
-- Also tested in: tests/v3_setrows/toolkit_test.lua (Mod.Page)
-- From: UI_Settings.lua 1-582 (Wuber 2.2.1)
--
-- Wuber: Settings (the cog in the top bar). Every option is a toggle, slider or choice with
-- a one-line label and a tooltip saying exactly what it does: Riding, Driving (Warlocks
-- only), Map, Effects, Sound, and a footer with the window, "Check my game" and the
-- version. Writes W.db / W.Char() and fires "SETTINGS" with the key it changed.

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

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------

-- (quick wins) what Wuber won't do, one quiet line under each of two switches in Driving (the author's picks of 22 Nov;
-- the words live in this one table)
local NOTES = W.LWords(function() return {
	inviteNote = W.L["Wuber won't invite on an unclear whisper or for a place you don't summon to: those wait in your list. It never invites a blocked player."],
	replyNote = W.L["Wuber won't whisper the same person twice in an hour, and never in combat, in a raid, in an instance or during a ride."],
} end)

-- Search (round 9, G1): every row is listed in st.index as it is made (UI.Settings.Find matches
-- its label, description and tooltip); KEYWORDS[label] adds hidden words a player might type.
-- A row added later (another agent's setting) is searchable with no more work; its words go here.
local KEYWORDS = W.LWords(function() return {
	[W.L["My time is worth"]] = W.L["value gold hour price fare cost money worth"],
	[W.L["Auto-accept my driver's invite"]] = W.L["invite group party join accept"],
	[W.L["Leave the driver's group after I pay"]] = W.L["group party leave quit"],
	[W.L["Show sellers heard in chat"]] = W.L["heard chat sellers selling summon trade public warlock list whisper"],
	[W.L["Share drivers with my guild and group"]] = W.L["share guild group party raid drivers hidden messages ask friends"], -- (a Row's search words: never drawn)
	[W.L["Flight offers"]] = W.L["flight master tip flying flight path bird skip gryphon wyvern taxi"],
	[W.L["Suggestions"]] = W.L["suggestions for you hearthstone quests next stop home"], -- (a Row's search words: never drawn)
	[W.L["Only when I open it"]] = W.L["quiet silent popups pop-ups spam ads nagging annoying mute turn off"], -- (a Row's search words: never drawn)
	[W.L["Next stop rides"]] = W.L["next stop quest guide arrow waypoint map pin card offer"], -- (a Row's search words: never drawn)
	[W.L["Favourite drivers online"]] = W.L["favourite favorite favourites heart online driving starts note toast alert notify ride"], -- 2.6.0
	[W.L["Weekly recap"]] = W.L["week weekly recap summary monday card stats rides summons medals title"], -- 2.6.0
	[W.L["Update card"]] = W.L["update new version whats new news card time saved read more"], -- 2.8.0 (a Row's search words: never drawn)
	[W.L["Hidden drivers"]] = W.L["hide hidden block ignore unhide show"],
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
	[W.L["Group size"]] = W.L["largest group one rider at a time raid group size party"],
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
	[W.L["Mark the player being summoned"]] = W.L["mark marker raid target icon star circle diamond triangle moon square cross skull summon"], -- row keywords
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
	[W.L["Effects"]] = W.L["animations portals sparkles motion calm graphics fx"],
	[W.L["Reduce motion"]] = W.L["animations slide sliding still calm fade accessibility"], -- design 2
	[W.L["Sounds"]] = W.L["sound volume audio noise chime ping alert mute quiet"],
	[W.L["Advanced mode"]] = W.L["simple advanced extra tools all settings"],
	[W.L["Realm type"]] = W.L["realm server region eu us pve pvp rp rppvp hardcore"], -- (a Row's search words: never drawn)
	[W.L["Theme"]] = W.L["theme colour color dark light daylight night classic fel ember warm contrast parchment paper ocean teal blue rose pink plum look appearance skin"],
	[W.L["Size"]] = W.L["scale size bigger smaller zoom small medium large fit screen ui scale"], -- (2.9.0; a Row's search words: never drawn)
	[W.L["Window size"]] = W.L["scale size bigger smaller zoom position move reset middle centre center"],
	[W.L["Driving window size"]] = W.L["driving window console mini size scale bigger smaller small medium large"], -- (2.9.0; a Row's search words: never drawn)
	[W.L["Wide pages"]] = W.L["fold unfold wide narrow two pane reset per page"],
	[W.L["What Wuber sends"]] = W.L["privacy limits limit hidden messages message whispers sending sent spam rate how many often chat addon thank thanks"], -- decisions N
	[W.L["Whisper my driver a thank-you after I pay"]] = W.L["thank you thanks whisper goodbye driver paid free"],
	[W.L["Thank-you message"]] = W.L["thank you thanks whisper message text reset goodbye"],
	[W.L["Login tips"]] = W.L["login tips hints help tip advice learn how tutorial coach replay"],
	[W.L["Check my game"]] = W.L["test diagnose problems broken"],
	[W.L["Streaming: hide names"]] = W.L["stream streaming streamer twitch youtube obs broadcast privacy private hide names rider driver anonymous"], -- 2.7.1 (a Settings row's search words)
	[W.L["Streaming: login cover marker"]] = W.L["stream streaming streamer obs login cover marker account name hide privacy kit"], -- 2.7.2 (a Settings row's search words)
	[W.L["Show Wuber in English"]] = W.L["language english translation translate locale german french spanish portuguese russian korean chinese"],
	[W.L["Reset my earnings"]] = W.L["reset earnings gold money copper tips zero clear stats log"], -- (2.9.2) the search words of a settings row
} end)

-- lists something in the search (rows do it themselves)
local function index(frame, label, desc, tip)
	st.index[#st.index + 1] = { frame = frame, label = label, desc = desc, tip = type(tip) == "string" and tip or nil }
end

-- (design 2) Settings pages are groups of rows (T.RowGroup): one card per group, a divider between its rows, the
-- control at the right. section() ends the group; the next row starts a new one. Rows that follow each other
-- (the next one's y is where the last one ended) share a card.
-- (the page names are compared as the page shows them: translated, with the English key as the text)
local function isPageName(title) return title == W.L["Riding"] or title == W.L["Map"] or title == W.L["This window"] end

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

local function section(parent, y, title)
	parent.wuberRows = nil
	if y > 10 then y = y + 12 end
	local words = headingText(title)
	if not words then return y end
	local h = T.RowHeading(parent, words)
	h:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD + 16, -y)
	h.topY = y
	st.headings = st.headings or {}
	st.headings[#st.headings + 1] = h
	return y + 15 + h.gap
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
-- height: "slider" (desc is the grey caption at the right, r.below the room for the slider) or a number over 50
-- (room under the words for the caller's own control, which it anchors to r.below or r's bottom left, 16 and 12 in).
-- more: further T.RowGroup row options (right, value, on, onChange, onClick, buttonW).
-- Returns the row (r.label = its title, r.desc = its second line or caption; setting their text lays the row
-- out again) and the y under it. The whole row shows the tooltip.
local function row(parent, y, label, desc, tip, height, textW, more)
	local g = groupAt(parent, y)
	local o = { title = label, sub = desc, tip = { title = label, body = tip } }
	if type(more) == "table" then for k, v in pairs(more) do o[k] = v end end
	local room
	local slider = height == "slider"
	if slider then
		-- (design 3) a caption too long to stand beside its name (it left "Group / size" two words on two lines) goes under the
		-- name as the row's second line instead, whole; a short one stays at the right
		local need = math.ceil((N(T.MeasureText(label, "body", "bold")) or 0) * 1.04) + math.ceil(N(T.MeasureText(desc or "", "body", "medium")) or 0) + 2
		local fits = (T.poppins ~= false) and (need + T.ROW.gap + T.ROW.pad * 2 + 4 <= INNER)
		if fits then
			o.sub, o.right, o.value = nil, "value", desc or ""
		else
			o.sub = desc or ""
		end
		room = 24
	elseif tonumber(height) and height > 50 then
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
		if r and r.switch then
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
	return math.max(w, math.ceil((N(T.MeasureText(text, px, weight)) or 0) * 1.07) + h)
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

-- (decisions N) What Wuber sends, in one place a player can read. Every number is the code's:
--   12 at once, 2 a second: the two hidden outboxes together. Net (Net.Base: NETK.BURST = 4 at once, NETK.RATE = 1 a
--     second; Net.Transport sends to the hidden channels and by hidden whisper to a driver or rider) and the crew's
--     (Drive.Team: 8 at once, 1 a second; to the party or raid, and by hidden whisper to the crew and, through
--     Drive.Bell, the alert character).
--   once an hour for each person; never in combat, a raid, an instance or during a ride: Drive.AutoReply
--     (DR.REPLY_EVERY = 3600, DR.CanReply), the only chat line sent without a click until the Messages switches.
-- (the 20 rewrites, W-13) the row shows the short line; the whole of what is sent is its tooltip
local SENDING = W.LWords(function() return { title = W.L["What Wuber sends"],
	text = W.L["Hidden messages: at most 12 at once, then 2 a second. One whisper back to a public request (once an hour for each person, never in combat), and one thank-you whisper to your driver after you pay (change or switch off in Settings). Every other line waits for your click, unless you switched it on in Messages."],
	tip = W.L["Hidden messages go only to Wuber's own hidden channels, to your group and to your driver, your riders, your crew and your alert character, and to other Wuber players Wuber knows of or who write \"wuber\" in public chat (a hidden question whether they are driving, from login and before you use any feature, which shows them that you run Wuber and are online), and while you drive other Wuber players see your name, that you are online and driving, your price, place and map position, whether you are open, paused or busy, your faction and your Wuber version: at most 12 at once, then at most 2 a second. The only chat lines Wuber sends by itself are one whisper back to a public request (at most once an hour for each person; never in combat, in a raid, in an instance or during a ride), one thank-you whisper to your driver after a paid or free ride (which you can change or switch off in Settings; never in combat, in a raid or in an instance), and the lines you switch on in Messages; every other line waits for your own click or key press."] } end)
local function sendingRow(parent, y)
	local r
	r, y = row(parent, y, SENDING.title, SENDING.text, SENDING.tip)
	st.sendingRow = r
	return y
end

---------------------------------------------------------------------------
-- What each option does
---------------------------------------------------------------------------

local function isWarlock()
	if type(W.IsWarlock) == "function" then return call(W.IsWarlock) == true end
	return false
end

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

-- (prep-242 r3 G) a Check my game line is shown whole: it wraps, and its row grows to the lines it takes
local function fitLine(l)
	local h = N(l.text:GetStringHeight())
	if not h or h <= 0 then
		-- (prep-242 r3 G2) a font not loaded yet reports 0: that is unknown, so count the lines the words need (at most 3)
		local fs = l.text
		local room = N(fs.wuberRoom) or (INNER - 52)
		local wide = T.MeasureText(tostring(fs.wuberText or ""), fs.wuberBase or "caption", fs.wuberWeight)
		local n = math.max(1, math.min(3, math.ceil((N(wide) or 0) / math.max(1, room))))
		h = n * T.DrawnSize("caption") + (n - 1) * T.Spacing("caption")
	end
	local rowH = math.max(20, math.ceil(h) + 6)
	l:SetHeight(rowH)
	return rowH + 2
end

-- "Check my game": retries refused actions, then W.SelfTest() -> { { name, ok, detail } }
local function runCheck()
	if type(W.RetryBlocked) == "function" then call(W.RetryBlocked) end
	local res = st.results
	local list = type(W.SelfTest) == "function" and call(W.SelfTest) or nil
	res.lines = res.lines or {}
	for _, l in ipairs(res.lines) do l:Hide() end
	local y = 44
	local pass, fail = 0, 0
	if type(list) ~= "table" then
		res.head:SetText(W.L["The check isn't available in this version"])
		res.head:SetTextColor(T.RGB("red"))
		res:SetHeight(60)
	else
		for i, item in ipairs(list) do
			if type(item) == "table" then
				local ok = item.ok == true
				if ok then pass = pass + 1 else fail = fail + 1 end
				local l = res.lines[i]
				if not l then
					l = CreateFrame("Frame", nil, res)
					l:SetSize(INNER - 28, 20)
					l.icon = T.Icon(l, "check", 14, "glow", "ARTWORK")
					l.icon:SetPoint("LEFT", l, "LEFT", 0, 0)
					l.text = T.Text(l, "caption", "white", "LEFT", "medium")
					T.Lines(l.text, 3) -- (prep-242 r3 G) a long line wraps, never cut
					l.text:SetPoint("LEFT", l, "LEFT", 22, 0)
					l.text:SetWidth(INNER - 52)
					l:EnableMouse(true)
					T.Tip(l, function(self) return self.name end, function(self)
						if self.extra then return self.ok and W.L["Fine."] or W.L["Needs a look: see your Drive tab."] end
						if self.ok then return W.L["Works in your game."] end
						return W.Lf("Not working: %s. Wuber carries on without it.", self.detail or W.L["unknown"])
					end)
					res.lines[i] = l
				end
				l.name, l.ok, l.detail, l.extra = S(item.name) or "?", ok, S(item.detail), false
				l:ClearAllPoints()
				l:SetPoint("TOPLEFT", res, "TOPLEFT", 14, -y)
				l.wuberY = y
				T.SetIcon(l.icon, ok and "check" or "close")
				l.icon:SetVertexColor(T.RGB(ok and "glow" or "red"))
				l.text:SetText(l.name .. ((not ok and l.detail) and ("  ·  " .. l.detail) or ""))
				l.text:SetTextColor(T.RGB(ok and "white" or "red"))
				l:Show()
				y = y + fitLine(l)
			end
		end
		-- the driver's readiness (Warlocks and crew members) and the crew's message counters
		local DRm = W.Drive
		local extra = {}
		local role = type(DRm) == "table" and call(DRm.Role) or nil
		if type(DRm) == "table" and (isWarlock() or role == "helper" or role == "driver") then
			local rl = call(DRm.Readiness)
			if type(rl) == "table" then
				for _, l in ipairs(rl) do
					if type(l) == "table" and S(l.text) then extra[#extra + 1] = { name = l.text, ok = l.ok ~= false, driver = true } end
				end
			end
			local cm = type(DRm.comm) == "table" and DRm.comm or nil
			if cm then
				extra[#extra + 1] = { name = W.Lf("Crew messages: %d sent, %d refused, %d heard", N(cm.sent) or 0, N(cm.failed) or 0, N(cm.heard) or 0),
					ok = (N(cm.failed) or 0) == 0 }
			end
		end
		for _, item in ipairs(extra) do
			local i = #res.lines + 1
			for k, l in ipairs(res.lines) do if not l:IsShown() then i = k break end end
			local l = res.lines[i]
			if not l then
				l = CreateFrame("Frame", nil, res)
				l:SetSize(INNER - 28, 20)
				l.icon = T.Icon(l, "check", 14, "glow", "ARTWORK")
				l.icon:SetPoint("LEFT", l, "LEFT", 0, 0)
				l.text = T.Text(l, "caption", "white", "LEFT", "medium")
				T.Lines(l.text, 3) -- (prep-242 r3 G) a long line wraps, never cut
				l.text:SetPoint("LEFT", l, "LEFT", 22, 0)
				l.text:SetWidth(INNER - 52)
				l:EnableMouse(true)
				T.Tip(l, function(self) return self.name end, function(self)
					if self.extra then return self.ok and W.L["Fine."] or W.L["Needs a look: see your Drive tab."] end
					if self.ok then return W.L["Works in your game."] end
					return W.Lf("Not working: %s. Wuber carries on without it.", self.detail or W.L["unknown"])
				end)
				res.lines[i] = l
			end
			l.name, l.ok, l.detail, l.extra = item.name, item.ok, nil, true
			l:ClearAllPoints()
			l:SetPoint("TOPLEFT", res, "TOPLEFT", 14, -y)
			l.wuberY = y
			T.SetIcon(l.icon, item.ok and "check" or "close")
			l.icon:SetVertexColor(T.RGB(item.ok and "glow" or "red"))
			l.text:SetText(item.name)
			l.text:SetTextColor(T.RGB(item.ok and "white" or "red"))
			l:Show()
			y = y + fitLine(l)
		end
		-- (HUNT-108) the crossed lines under the game checks: driver lines and the crew messages line
		local badDrv, badOther = 0, 0
		for _, item in ipairs(extra) do
			if not item.ok then if item.driver then badDrv = badDrv + 1 else badOther = badOther + 1 end end
		end
		if fail == 0 and badDrv + badOther > 0 then
			local n = badDrv + badOther
			if badOther == 0 then
				res.head:SetText(W.Plural(n, "All %2$d game checks passed. %1$d driver line needs a look: see your Drive tab.", "All %2$d game checks passed. %1$d driver lines need a look: see your Drive tab.", pass))
			else
				res.head:SetText(W.Plural(n, "All %2$d game checks passed. %1$d line below needs a look.", "All %2$d game checks passed. %1$d lines below need a look.", pass))
			end
			res.head:SetTextColor(T.RGB("red"))
		elseif fail == 0 then
			res.head:SetText(W.Lf("All %d checks passed. Your game runs Wuber fully.", pass))
			res.head:SetTextColor(T.RGB("glow"))
		else
			res.head:SetText(W.Lf("%d passed, %d not working (Wuber works around them)", pass, fail))
			res.head:SetTextColor(T.RGB("red"))
		end
		-- (language rounds) the lines start under the head's real lines: a head of three lines ("... voir l'onglet
		-- Conduire.") ran into the first line at 44. A head of two lines at most keeps 44.
		do
			local n = N(T.ParaLines(tostring(res.head.wuberText or res.head:GetText() or ""), "caption", "bold", INNER - 28)) or 1
			local shift = math.max(0, 14 + n * T.DrawnSize("caption") + (n - 1) * T.Spacing("caption") + 5 - 44)
			if shift > 0 then
				for _, l in ipairs(res.lines) do
					if l:IsShown() and l.wuberY then
						l:ClearAllPoints()
						l:SetPoint("TOPLEFT", res, "TOPLEFT", 14, -(l.wuberY + shift))
					end
				end
				y = y + shift
			end
		end
		res:SetHeight(y + 12)
	end
	res:Show()
	A.FadeIn(res, 0.25)
	UI.LayoutSettings()
	-- the results come into view whole: scrolled down just far enough that the card's
	-- bottom clears the scroll area (folded it is only a phone's height), never past its own top
	if st.clip and st.clip.GetHeight and st.scrollMax then
		local base = st.restTop or 0
		local rowTop = base + (st.checkRowY or st.checkY or 0) -- the Check row's top: the view starts there when it all fits
		-- (design 1, M) the row's real place: wrapped text above it grew the page, so what the build counted can be short
		local shift = 0
		local crow = st.controls.check and st.controls.check.GetParent and st.controls.check:GetParent()
		local okt, ct = pcall(st.content.GetTop, st.content)
		local okr, rt = pcall(crow and crow.GetTop or function() end, crow)
		ct, rt = okt and N(ct), okr and N(rt)
		if ct and rt then shift = (ct - rt) - rowTop end
		rowTop = rowTop + shift
		-- (REV-r27-1) the footer line under the card (8 + 8 below it) comes into view whole too
		-- (the Settings diet) in Advanced, the Wide pages frame sits between the card and the footer: its place is the frame's own
		local footTop = st.frameTop and st.winFoot and st.frameTop[st.winFoot]
		local bottom
		if footTop then
			bottom = shift + footTop + 8 + (st.about and N(st.about:GetStringHeight()) or 13) + 4
		else
			bottom = shift + base + (st.checkY or 0) + (N(res:GetHeight()) or 60) + 16 + (st.about and N(st.about:GetStringHeight()) or 13) + 4
		end
		local room = N(st.clip:GetHeight()) or 0
		-- all of it fits: start at the Check row; else the card's bottom is what shows. The 4 after the footer line is only
		-- margin: it is not asked of the view, so a page that is 4 short of fitting still shows the Check row whole
		local want = (bottom - rowTop <= room) and (rowTop - 4) or (bottom - 4 - room)
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax, want))
		if st.scrollTarget ~= st.scroll then
			st.scroll = st.scrollTarget
			st.content:ClearAllPoints()
			st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
		end
	end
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

local function thankRows(parent, y)
	y = toggleRow(parent, y, "thankWhisper", W.L["Whisper my driver a thank-you after I pay"], W.L["In your own words (empty: sends nothing)."],
		W.L["Whispers your driver once after a paid or free ride, before Wuber leaves the group (never in combat, a raid or an instance)."],
		function() return db().thankWhisper ~= false end, function(on) set("thankWhisper", on) end)
	local thankField, thankRow
	local thankResetW = Mod.pillW(W.L["Reset"], 64, 30)
	y, thankField, thankRow = fieldRow(parent, y, "thankText", W.L["Thank-you message"], W.L["{driver} becomes your driver's name."],
		W.L["Sent once by whisper after a paid or free ride. {driver} becomes your driver's name. Leave empty to send nothing."],
		function() local v = db().thankText; return type(v) == "string" and v or W.L["Thank you, {driver}! o/"] end,
		function(t)
			local okText, cleanedOrWhy = W.ValidateThankText(t)
			if not okText then
				if thankRow and thankRow.desc then thankRow.desc:SetText(cleanedOrWhy) end
				UI.Toast(cleanedOrWhy, "warn")
				UI.UpdateSettings()
				return
			end
			if thankRow and thankRow.desc then thankRow.desc:SetText(W.L["{driver} becomes your driver's name."]) end
			set("thankText", cleanedOrWhy)
			UI.UpdateSettings()
		end, { max = 255, placeholder = W.L["Thank you, {driver}! o/"] })
	thankField:SetWidth(INNER - 16 - thankResetW - 8)
	local thankReset = T.Pill(thankRow, W.L["Reset"], "dark", thankResetW, 30)
	thankReset:SetPoint("LEFT", thankField, "RIGHT", 8, 0)
	thankReset.fill:SetColor("raised")
	thankReset:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
	safeScript(thankReset, "OnClick", function()
		if thankRow and thankRow.desc then thankRow.desc:SetText(W.L["{driver} becomes your driver's name."]) end
		set("thankText", W.L["Thank you, {driver}! o/"])
		UI.UpdateSettings()
	end)
	T.Tip(thankReset, W.L["Reset"], W.L["Puts the default thank-you message back."])
	st.controls.thankReset = thankReset
	return y
end

local function sliderRow(parent, y, key, label, desc, tip, sopts, action)
	local r
	r, y = row(parent, y, label, desc, tip, "slider")
	local bw = action and (action.width or 60) or 0
	local slW = action and (INNER - 28 - bw - 10) or (INNER - 28)
	if action then y = y + grow(r, 4) end
	-- (2.8.2 review) the value at the right is as wide as the widest value it can show ("3 Seelensplitter"), at least 60
	if type(sopts.format) == "function" and not sopts.labelW then
		local lw, lo, hi = 60, N(sopts.min) or 0, N(sopts.max) or 1
		for _, v in ipairs({ lo, lo + (N(sopts.step) or 1), hi }) do
			local okF, s = pcall(sopts.format, math.min(v, hi))
			lw = math.max(lw, math.ceil((N(T.MeasureText(tostring(okF and s or ""), "sub", "bold")) or 0) * 1.1) + 4)
		end
		sopts.labelW = math.min(lw, math.floor(slW / 2))
	end
	local sl = T.Slider(r, slW, sopts)
	sl.holder:SetPoint("LEFT", r.below, "LEFT", 0, 0)
	T.Tip(sl, label, tip)
	sl.get = sopts.get
	sl.onChange = sl.onChange or sopts.onChange
	st.controls[key] = sl
	st.sliders[#st.sliders + 1] = sl
	if action then
		local b = T.Pill(r, action.label, "dark", bw, 26)
		b:SetPoint("RIGHT", r.below, "RIGHT", 0, 0)
		b.fill:SetColor("raised")
		b:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
		safeScript(b, "OnClick", function() action.onClick(b) end)
		T.Tip(b, action.label, action.tip)
		if action.key then st.controls[action.key] = b end
		r.actionBtn = b
	end
	return y, sl, r
end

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
	seenText = W.L["While you are open as a driver, every Wuber user on your realm and faction can see: your character's name and service name, that you are online, the place you stand in and where on its map, your price, whether you are free, busy or paused, how many are waiting and whether your group is full, who summons for you when that is another character, your PvP danger warning while there is one, your badge, your average summon time and summon count, your note, which Wuber version you use, and, with List me on, your name in the next release's starter list. While you are closed, your Wuber sends nothing about you. Riders who heard you in the last 14 days remember your name and the place you were at, so they can ask you again. Their Wuber also passes your name to other Wuber users so those can ask whether you are open (they see you only if you answer): for 30 minutes after it last heard you and, unless you turn off \"List me in Wuber's starter list\", for 24 hours (a Wuber founder's for 30 days). That switch also keeps the place (never your name) out of \"Seen in the last 48 hours\" on their screen."]
		-- (2.8.2) the beacon's guild flag (D field 31): its own line, so the long text above keeps its translations
		.. " " .. W.L["While you are open with \"Guild rides on the house\" on, every Wuber user on your realm and faction can also see that rides with you are on the house for your guild."],
	showName = W.L["Show drivers' notes"],
	showDesc = W.L["The short line a driver adds under their place."],
	showTip = W.L["On: a driver's note shows on their row, in its tooltip and on the Confirm card. Off: no notes are shown. Hiding a driver hides their note too. Drivers set their own notes; Wuber can't check them."],
} end)

local function buildNotesSwitch(c, y)
	local LW = LISTWORDS
	return toggleRow(c, y, "showDriverNotes", LW.showName, LW.showDesc, LW.showTip,
		function() return db().showDriverNotes ~= false end,
		function(on)
			if on then set("showDriverNotes", nil) else set("showDriverNotes", false) end
			if type(UI.Refresh) == "function" then UI.Refresh(true) end
		end)
end

local function ridersWaitingRow(parent, y)
	return toggleRow(parent, y, "ridersWaiting", W.L["Tell me when riders are waiting"], "",
		W.L["When you are not driving and two or more riders are waiting where no driver is open, shows a gold dot on the minimap button and the Drive tab, and at most one note every 2 hours (twice a day), never in combat or in an instance. Off: no dot or note."], -- Tip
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

---------------------------------------------------------------------------
-- Round 8: the new rows. Riding: the flight master tip (5.11). This window: wide pages
-- and their reset (the Fold, section 2; UI.WindowWide / UI.Fold.Reset are UI.Fold's). Driving:
-- the fair split (5.5) and what riders want (5.3).
---------------------------------------------------------------------------

-- Round 25 (T2): "Login tips". UI.Tips (later module) owns the switch; without it the saved flag is set directly.
local function tipsOn()
	local m = W.Mod("UI.Tips")
	if type(m) == "table" and type(m.IsOn) == "function" then return m.IsOn() and true or false end
	return db().tipsOn ~= false
end

local function setTips(on)
	local m = W.Mod("UI.Tips")
	if type(m) == "table" and type(m.SetOn) == "function" then
		call(m.SetOn, on and true or false)
	else
		db().tipsOn = on and true or false
	end
end

-- (2.8.2, 2.9.0) Riding's over-head rows, under the rows of buildRiding8: BALLER MODE's Gold Aviator Shades (yours, and whether
-- others hear of them; other players') and GLOW UP (yours: off = tier 0 everywhere, field 30 says "0", the count keeps
-- running; other drivers')
local function buildOverHead(c, y)
	-- (2.8.2) BALLER MODE's Gold Aviator Shades: yours (and whether others hear of them), and other players'
	y = toggleRow(c, y, "ballerShades", W.L["Show my BALLER shades"], W.L["Over your head, for you and others."],
		W.L["On: Gold Aviator Shades over your head for 3 days after a paid BALLER MODE ride. Off: no shades over your head, and nothing is sent about them."], -- the row's tip
		function() return db().ballerShades ~= false end,
		function(on) set("ballerShades", on and true or false) end)
	y = toggleRow(c, y, "ballerOthers", W.L["Show shades on other players"], W.L["Gold Aviator Shades over other players' heads."],
		W.L["Shows the Gold Aviator Shades over other players who went BALLER MODE. Needs friendly nameplates on. Hidden in combat and inside instances."], -- the row's tip
		function() return db().ballerOthers ~= false end,
		function(on) set("ballerOthers", on and true or false) end)
	-- (2.9.0) GLOW UP: your own (off: tier 0 everywhere, field 30 says "0"; the count keeps running), and other drivers'
	y = toggleRow(c, y, "glowMine", W.L["Show my GLOW UP"], W.L["Over your head and on your row, while open as a driver."],
		W.L["On: while you're open as a driver, riders' tips light a GLOW UP over your head and a small badge on your row. Off: no glow on you, for anyone."], -- the row's tip
		function() return db().glowMine ~= false end,
		function(on) set("glowMine", on and true or false) end)
	y = toggleRow(c, y, "glowOthers", W.L["Show GLOW UP on other players"], W.L["The lights over other drivers' heads."],
		W.L["Shows other drivers' GLOW UP over their heads while they're open as drivers. Needs friendly nameplates on. Hidden in combat and inside instances."], -- the row's tip
		function() return db().glowOthers ~= false end,
		function(on) set("glowOthers", on and true or false) end)
	return y
end

local function buildRiding8(c, y)
	local tipsRow
	y, tipsRow = toggleRow(c, y, "tips", W.L["Login tips"], W.L["A short tip inside Wuber the next time you open it."],
		W.L["On: a small tip card shows when you open Wuber after login, each tip once. Off: none. Type /wuber tips for one now."],
		tipsOn, setTips)
	local _, grew = attachSwitchButton(tipsRow, "coach", W.L["Replay"], 64, W.L["Replay"],
		W.L["Shows the first-open tips again, from the first: how to find a driver, how paying works and where to sell summons."],
		function() if UI.ReplayCoach then UI.ReplayCoach() end end)
	y = y + grew -- (k4) as above
	-- (2.9.5) one switch over every offer, tip and news card that comes up by itself (UI.MayOpen, UI.Toast); off by default
	y = toggleRow(c, y, "onlyWhenOpened", W.L["Only when I open it"], W.L["Wuber stays quiet until you open it."],
		W.L["On: no offers, news cards or notes come up by themselves. Your rides, places you asked to be told about, your open driver shift and new versions still show."], -- the row's tip
		function() return db().onlyWhenOpened == true end, function(on) set("onlyWhenOpened", on and true or false) end)
	y = toggleRow(c, y, "flightOffers", W.L["Flight offers"], W.L["A summon that beats flying: beside the flight map, on it, and while you fly."],
		W.L["Shows a faster summon at a flight master's map, and once mid-flight. Never in combat or during a ride. Off: no cards."],
		function()
			local d = db()
			return d.birdTip ~= false and d.flightOffers ~= false
		end, function(on)
			on = on and true or false
			if on then db().midFlight = nil end
			set("birdTip", on)
			set("flightOffers", on)
		end)
	-- (2.6.0) a favourite starts driving: one quiet toast with a Ride button (Net.Favourites, on by default)
	y = toggleRow(c, y, "favOnline", W.L["Favourite drivers online"], W.L["A note with a Ride button when a favourite starts driving."],
		W.L["Shows a small note with a Ride button when a driver you gave a heart starts driving. At most once per driver every 2 hours, never in combat or in an instance. Off: no note."],
		function() return db().favOnline ~= false end, function(on) set("favOnline", on and true or false) end)
	-- (2.6.0) the weekly recap card on the first login of each week (UI.Weekly, on by default)
	y = toggleRow(c, y, "weeklyRecap", W.L["Weekly recap"], W.L["A card with your last week, on your first login each Monday."],
		W.L["On your first login after Monday 00:00, shows a card with your last week: rides, time saved, top driver and medals, and for drivers summons, riders served and title progress. Never in combat or in an instance. Nothing is sent. Off: no card; Show my week on the Trips tab still works."],
		function() return db().weeklyRecap ~= false end, function(on) set("weeklyRecap", on and true or false) end)
	-- (2.8.0) the small card after an update: time saved, one news line, Read more (UI.WhatsNew, on by default)
	y = toggleRow(c, y, "newsCard", W.L["Update card"], W.L["A small card after Wuber updates: your time saved and what's new."],
		W.L["Once after each Wuber update, shows a small card: the travel time Wuber has saved you and one line of news. Read more opens the whole list. Never in combat, on a ride or over another card. Nothing is sent. Off: no card."], -- (the row's tooltip)
		function() return db().newsCard ~= false end, function(on) set("newsCard", on and true or false) end)
	y = toggleRow(c, y, "flightMapCard", W.L["Flight map card"], "", "", function() return db().flightMapCard ~= false end, function(on) set("flightMapCard", on and true or false) end)
	-- (2.6.3 05a) "For you" suggestions on Ride home (on by default; stays in Simple)
	y = toggleRow(c, y, "suggestions", W.L["Suggestions"], W.L["Suggest places you might want to go on Ride home."],
		W.L["Shows suggestions on Ride home: your Hearthstone city while on cooldown, zones with your quests, and where your guide or arrow is sending you. Nothing is sent. Off: no suggestions."],
		function() return db().suggestions ~= false end, function(on) set("suggestions", on and true or false) end)
	-- the "Next stop" card that comes up by itself (UI.Bird), its own switch (on by default)
	y = toggleRow(c, y, "nextStop", W.L["Next stop rides"], W.L["Offer a ride when your next quest step is near an open driver."],
		W.L["Follows your quest arrow (Polestar, Shortest Path Forever, RestedXP, TomTom). It only shows when a summon saves you travel time."],
		function() return db().nextStop ~= false end, function(on) set("nextStop", on and true or false) end)
	y = buildNotesSwitch(c, y)
	-- (2.8.1) the Sort and Open now chips over Ride home's driver list: OFF by default for everyone (UI.Rider.ListBar.BarOn)
	y = toggleRow(c, y, "listButtons", W.L["Sort and Open now buttons"], W.L["Show them above the drivers on Ride home."], W.L["On: Sort and Open now show above the drivers on Ride home. Off: the list keeps its usual order and shows every driver."],
		function() return db().listButtons == true end, function(on)
			set("listButtons", on and true or nil)
			local lb = W.Mod and W.Mod("UI.Rider.ListBar")
			if not on and type(lb) == "table" and type(lb.SetFreeOnly) == "function" then lb.SetFreeOnly(false) end
			if type(UI.Refresh) == "function" then UI.Refresh(true) end
		end)
	-- (Heard in chat, on by default when no Wuber driver is open) sellers heard in public chat, listed for a few minutes: never drivers
	y = toggleRow(c, y, "heardSellers", W.L["Show sellers heard in chat"], W.L["List players who offer a summon in public chat. They are not Wuber drivers."],
		W.L["Lists players who offer a summon in public chat you can already see, even if they don't use Wuber. They are not Wuber drivers and Wuber can't check them. Nothing about them is sent. On this PC Wuber only remembers who you already thanked. A row lasts 5 minutes. Off: nothing is listed."],
		function() return db().heardSellers == true end, function(on) set("heardSellers", on and true or false) end)
	-- (say thanks, on by default) the card after a summon from one of them: the player sends the words, never Wuber
	local thanksTip = W.L["After the summon the Ride tab offers to put a thank you in your chat box. You press Enter; Wuber never sends it. Wuber remembers on this PC who you thanked or pressed Done on, so it asks once per player. Off: no card."]
	y = toggleRow(c, y, "thankSellers", W.L["Say thanks to drivers without Wuber"], W.L["A card after a summon from a seller you found in \"Heard in chat\"."],
		thanksTip,
		function() return db().thankSellers ~= false end, function(on) set("thankSellers", on and true or false) end)
	-- (off by default) the whispered seller's group invite is accepted: a stranger Wuber can't check, so the player's own choice
	local inviteTip = W.L["After you whisper a seller from \"Heard in chat\", Wuber accepts the group invite if it comes from that player. Wuber can't check sellers: they are not Wuber drivers. Off: you answer the invite yourself."]
	y = toggleRow(c, y, "acceptSeller", W.L["Accept the invite of a seller I whispered"], W.L["Only the player you just whispered from \"Heard in chat\", once, for 5 minutes."],
		inviteTip,
		function() return db().acceptSeller == true end, function(on) set("acceptSeller", on and true or false) end)
	y = Mod.eatsRow(c, y)
	y = Mod.stowRows(c, y)
	-- (2.6.3, 263-D3) rider price limit for one-tap place booking: 1g..20g, default 10g
	local limitRow
	limitRow, y = row(c, y, W.L["Most I'll pay for a one-tap ride"], W.L["per summon"], W.L["Wuber only asks open drivers at or under this amount when you book a place. Drag to set from 1g to 20g."], "slider")
	local bookMax = T.Slider(limitRow, INNER - 28, {
		min = 1, max = 20, step = 1,
		value = math.max(1, math.min(20, math.floor((N(db().bookMaxGold) or 10) + 0.5))),
		format = function(v) return W.Money(math.floor((tonumber(v) or 10) + 0.5) * 10000) end,
		labelW = 100,
		onChange = function(v) set("bookMaxGold", math.max(1, math.min(20, math.floor((tonumber(v) or 10) + 0.5)))) end,
	})
	bookMax.holder:SetPoint("TOPLEFT", limitRow.below, "TOPLEFT", 0, 0)
	T.Tip(bookMax, W.L["Most I'll pay for a one-tap ride"], W.L["Drag to set the most you'll pay for a one-tap ride, from 1g to 20g."])
	st.controls.bookMaxGold = bookMax
	return y
end

-- (2.6.3 11c) Riding rows shown only in Advanced mode: "Share drivers with my guild and group" and "Show the Clickers board"
local function buildRidingAdv(c, y)
	-- (2.6.0, Net.GroupRoute, on by default) the hidden question to the guild and group
	y = toggleRow(c, y, "groupShare", W.L["Share drivers with my guild and group"], W.L["Hidden messages ask your guild and group which Wuber drivers they know. Nothing shows in chat."],
		W.L["Wuber sends your guild, and your group when strangers are in it, one small hidden message about every 10 minutes: a question about which Wuber drivers they know, or the names of drivers you heard yourself. Drivers who hear the question answer you by whisper. Names you hear this way show only once each driver answers. Nothing shows in chat, and nothing is sent in combat or in an instance. Off: nothing is sent or answered this way."], -- (the Row's Tip: the tooltip sizes itself)
		function() return db().groupShare ~= false end, function(on) set("groupShare", on and true or false) end)
	-- (2.5.0) the Clickers board (Net.Clickers, on by default): only when the feature is built
	if not (type(W.Clickers) == "table" and W.Clickers.Built()) then return y end
	return toggleRow(c, y, "clickersBoard", W.L["Show the Clickers board"], W.L["A tab of Warlocks who need people to click their portal."],
		W.L["Shows the Clickers tab: Warlocks who can't summon yet because they need people to click their portal. You can offer to click for one. They are not drivers you can book. Off: no tab, nothing is kept."],
		function() return db().clickersBoard ~= false end, function(on) set("clickersBoard", on and true or false) end)
end

-- (2.6.0) "Wuber Eats: on/off": Wuber Eats' saved switch (WuberDB.eatsOff, at once, no reload), only when Eats is built
-- (its code switch on: W.Eats is there). The switch goes through W.Eats.SetOn, which tells the Eats modules (EATS).
function Mod.eatsRow(parent, y)
	local Eats = W.Eats
	if not (type(Eats) == "table" and type(Eats.SetOn) == "function") then return y end
	st.eatsY = y
	y = toggleRow(parent, y, "eatsOff", W.L["Wuber Eats: on/off"], W.L["Mages deliver conjured water and food to you."], "",
		function() return db().eatsOff ~= true end, function(on) call(Eats.SetOn, on and true or false) end)
	-- (2.7.7) the offer cards and the minimap mark (UI.Eats.Offer), both on by default; not for a Mage (they deliver)
	if not (type(Eats.IsMage) == "function" and Eats.IsMage()) then
		y = toggleRow(parent, y, "eatsOffers", W.L["Food and water offers"], "", "",
			function() return db().eatsOffers ~= false end, function(on) set("eatsOffers", on and true or false) end)
		y = toggleRow(parent, y, "eatsMark", W.L["Show when Mages are delivering"], "", "",
			function() return db().eatsMark ~= false end, function(on) set("eatsMark", on and true or false) end)
	end
	if type(Eats.IsMage) == "function" and Eats.IsMage() then
		y = buttonRow(parent, y, "eatsMage", W.L["Deliver as a Mage"], nil, "", W.L["Show"], function()
			if not (type(Eats.IsOn) == "function" and Eats.IsOn()) then
				if type(UI.Toast) == "function" then UI.Toast(W.L["Wuber Eats is off (Settings)"], "info") end
				return
			end
			if type(Eats.OpenMage) == "function" then call(Eats.OpenMage) end
		end)
		-- (2.7.7) "Mage tip": the card that tells a Mage they can deliver with Wuber Eats (UI.Bird); on by default
		y = toggleRow(parent, y, "mageTip", W.L["Mage tip"], "", "",
			function() return db().mageTip ~= false end, function(on) set("mageTip", on and true or false) end)
	end
	return y
end

-- (2.7.0) "Stowaways" (on by default, with "Open" for its page) and "Easy pickups" (off), only when Stowaways is built
function Mod.stowRows(parent, y)
	local Stow = W.Stow
	if not (type(Stow) == "table" and type(Stow.SetOn) == "function") then return y end
	local r
	y, r = toggleRow(parent, y, "stowOff", W.L["Stowaways"], "", W.L["Daily creatures to pick up at places around the world. Nothing is sent to anyone."],
		function() return db().stowOff ~= true end, function(on) call(Stow.SetOn, on and true or false) end)
	if type(Stow.SettingsOpen) == "function" then
		local extra, open = Stow.SettingsOpen(r)
		st.controls.stowOpen, y = open, y + (extra or 0)
	end
	return toggleRow(parent, y, "stowEasy", W.L["Easy pickups"], "", W.L["Easier games, always. You can still earn every creature."],
		function() return db().stowEasy == true end, function(on) call(Stow.SetEasy, on and true or false) end)
end

-- The rows features declare for a page (docs/FEATURES.md): the feature's own switch, then its settings, in load order at the end
-- of the page. Each is an ordinary switch row, so the search finds it; `find` adds words a player might type.
function Mod.featureRows(parent, y, page)
	local function add(control, r, get, put)
		if r.page ~= page then return end
		y = toggleRow(parent, y, control, W.L[r.label], r.sub and W.L[r.sub] or "", W.L[r.tip], get, put)
		st.index[#st.index].find = r.find and W.L[r.find] or nil
	end
	for _, f in ipairs(W.features or {}) do
		local id, spec = f.id, f.spec
		if W.FeatureShown(id) then
			if spec.switch then
				add("feature." .. id, spec.switch, function() return W.FeatureOn(id) end, function(on) W.SetFeature(id, on) end)
			end
			for _, r in ipairs(spec.settings or {}) do
				add(r.key, r, function() return W.FeatureSetting(r.key) == true end, function(on) set(r.key, on and true or false) end)
			end
		end
	end
	return y
end

local function newerVersion()
	return type(W.NewerVersion) == "function" and S(call(W.NewerVersion)) or nil
end

-- the footer under the window's section (UI.Settings.Panel's st.about)
local function aboutText()
	local v = newerVersion()
	if v then return W.Lf("Wuber %s · Wuber %s is out: see above.\n/wuber opens this app.", tostring(W.VERSION or ""), v) end
	return W.Lf("Wuber %s · summons on demand · no website, no server.\n/wuber opens this app.", tostring(W.VERSION or ""))
end

local function syncUpdates()
	if st.about then st.about:SetText(aboutText()) end
end

-- Riding's rows (and the two alert rows) show their saved values; the footer has syncUpdates, the other sections their own files' syncs
local function syncRiding()
	local c = st.controls or {}
	for _, key in ipairs({ "flightOffers", "tips", "ridersWaiting" }) do
		local t = c[key]
		if t and t.get then
			local on = t.get() and true or false
			if t.on ~= on then t:SetOn(on) end
		end
	end
	if c.bookMaxGold and not c.bookMaxGold.pending then
		local v = math.max(1, math.min(20, math.floor((N(db().bookMaxGold) or 10) + 0.5)))
		if c.bookMaxGold.value ~= v then c.bookMaxGold:Set(v) end
	end
end

-- (round 11) a newer version trusted while Settings is open: its lines say so at once
W.Listen("NEWER_VERSION", function() syncUpdates() end)
-- internals other modules use (bound at load by later modules, or called late)
Mod.INNER = INNER
Mod.aboutText = aboutText
Mod.NOTES = NOTES
Mod.noteUnder = noteUnder
Mod.fitNoteUnderPara = fitNoteUnderPara
Mod.KEYWORDS = KEYWORDS
Mod.index = index
Mod.N = N
Mod.PAD = PAD
Mod.S = S
Mod.TOP_H = TOP_H
Mod.WIN_W = WIN_W
Mod.buildRiding8 = buildRiding8
Mod.buildOverHead = buildOverHead
Mod.buildRidingAdv = buildRidingAdv
Mod.syncRiding, Mod.syncUpdates = syncRiding, syncUpdates
Mod.buttonRow = buttonRow
Mod.call = call
Mod.db = db
Mod.hiddenCount = hiddenCount
Mod.inCombat = inCombat
Mod.isWarlock = isWarlock
Mod.row = row
Mod.grow = grow
Mod.headingText = headingText
Mod.runCheck = runCheck
Mod.resetDone, Mod.SENDING, Mod.sendingRow, Mod.thankRows = resetDone, SENDING, sendingRow, thankRows
Mod.safeScript = safeScript
Mod.section = section
Mod.set = set
Mod.st = st
Mod.tipsOn = tipsOn
Mod.toggleRow = toggleRow
Mod.fieldRow = fieldRow
Mod.sliderRow, Mod.segHeight, Mod.attachSwitchButton = sliderRow, segHeight, attachSwitchButton
Mod.ridersWaitingRow, Mod.bgAlertsRow = ridersWaitingRow, bgAlertsRow

Mod.LISTWORDS = LISTWORDS -- (driver list C) the draft words, for tests
Mod.friendlyPlatesOn = friendlyPlatesOn
Mod.turnOnPlates = turnOnPlates

---------------------------------------------------------------------------
-- (3.0.0) A page of settings from its data
---------------------------------------------------------------------------
-- p = Mod.Page(frame, mod, arg[, makers]): draws what mod.Data(arg) says on frame (a page Panel made) and keeps it so. mod is the
-- file that owns the page: mod.Data(arg) -> { groups = { group ... } }, mod.Acts (each click is a UI.Act), and mod.Value(id) -> how a
-- setting stands now (the search and the home's switches ask it).
--   group: { id, title (a heading, or nil), rows = { row ... } }
--   row:   { id, kind, title, sub (the line under it), tip, find (more words for the search), icon, hidden (made, but not shown),
--            off (why it can't be changed now), note (a quiet line under everything), mark (a gold line over the title),
--            act (its name in mod.Acts; "set" by itself), arg (more fields for the act),
--            extra = { id, label, tip, tipTitle, act, sure, off, hidden } a small button of the same row }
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
--   p:Fit(width)  the page in another width. Mod.FitPages(width) for all: a wide pane is filled with it.
--   p:RowTop(id)  how far down the page a row begins; p.rows[id] (a T.RowGroup row); p.onPlace(p), after each layout
-- st.controls[id] is the control itself (.get, .put, .row), as for the older rows.
local PAGE = { top = 8, tail = 12, between = 24, under = 10, part = 6, partGap = 10, field = 32, pill = 30 }
local Page = {}
Page.__index = Page

local function pages()
	if st.madeWith ~= st.controls then st.madeWith, st.made = st.controls, {} end -- (Settings made anew: the old pages are gone)
	return st.made
end

-- a heading of a page: big, calm words over their card
local function heading(parent, words)
	local h = T.Text(parent, "heading", "white", "LEFT", "bold")
	h.gap = PAGE.under
	h:SetText(words)
	st.headings = st.headings or {}
	st.headings[#st.headings + 1] = h
	return h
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
	local b = f.beside
	local bw = b and b.stands and N(b:GetWidth()) or nil
	f:SetWidth(bw and w - bw - 8 or w)
	if b then
		T.PlaceOnce(b, "LEFT", f, "RIGHT", 8, 0)
	end
	return PAGE.field
end

-- the part under a row's words, by the row's kind
local PARTS = {}
function PARTS.choice(r, item, page)
	local s = T.Segmented(r, item.choices, item.value, function(v) page:Do(item.id, "value", v) end, page:Room(r), 30)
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
		format = function(v)
			if not big then return words(v) end
			big:SetText(words(v))
			return ""
		end,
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
local function makeRow(page, box, item)
	local id, r = item.id, nil
	r = box:Row({ title = item.title, sub = item.sub, icon = item.icon, tip = { title = item.title, body = item.tip },
		right = RIGHT[item.kind], value = item.label, on = item.on,
		onChange = function(on) return page:Do(id, "on", on) end })
	r.label, r.desc, r.id, r.parts = r.title, r.sub, id, {}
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
	if item.note then
		local note = T.Para(r, "caption", "muted", page:Room(r), "regular")
		function note.Fit(self, w)
			self:SetWidth(w)
			return self:SetPara(self.words or "")
		end
		function note.Sync(self, it) self.words = it.note end
		r.note, r.parts[#r.parts + 1] = note, note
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
	if item.extra then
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
end

local function paintRow(page, r, item)
	r:SetTitle(item.title)
	r:SetSub(r.said or item.sub)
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
		r.extra.stands, r.extraFound.frame = stands, stands and r or nil
		if stands then
			r.extraFound.label, r.extraFound.tip = x.label, x.tip
			r.extra:Sync(x)
		else r.extra:Offer(nil) end
	end
	if r.part and r.part.Sync then r.part:Sync(item) end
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

-- the groups one under the other: a heading over its card, the same air between all of them
function Page:Place()
	if self.busy then return end
	local y, first = PAGE.top, true
	for _, box in ipairs(self.order) do
		local any = false
		for _, r in ipairs(box.rows) do if not r.off then any = true break end end
		box:SetShown(any)
		if box.head then box.head:SetShown(any) end
		if any then
			if not first then y = y + PAGE.between end
			first = false
			if box.head then
				box.head.topY = y
				T.PlaceOnce(box.head, "TOPLEFT", self.frame, "TOPLEFT", PAD + 4, -y)
				y = y + T.DrawnSize("heading") + PAGE.under
			end
			box.topY = y
			T.PlaceOnce(box, "TOPLEFT", self.frame, "TOPLEFT", PAD, -y)
			y = y + (N(box:GetHeight()) or 0)
		end
	end
	y = y + PAGE.tail
	local grew = self.frame.baseH ~= y
	self.height, self.frame.baseH = y, y
	if self.onPlace then self.onPlace(self) end
	if grew and st.panel and not self.syncing and not self.asked then
		self.asked = true
		W.After(0, function()
			self.asked = nil
			UI.LayoutSettings()
		end)
	end
end

function Page:Layout()
	self.busy = true
	for _, box in ipairs(self.order) do
		for _, r in ipairs(box.rows) do if not r.off then fitParts(self, r) end end
		box:LayoutNow()
	end
	self.busy = nil
	self:Place()
end

local function sync(self)
	local data = self.mod.Data(self.arg)
	self.order = {}
	for _, r in pairs(self.rows) do r.off = true end
	for _, box in pairs(self.boxes) do box:Hide() end
	for _, g in ipairs(data.groups) do
		local box = self.boxes[g.id] or makeGroup(self, g.id)
		self.order[#self.order + 1] = box
		if g.title then
			box.head = box.head or heading(self.frame, g.title)
			box.head:SetText(g.title)
		end
		local list = {}
		for _, item in ipairs(g.rows) do
			self.items[item.id] = item
			local r = self.rows[item.id]
			if not r then
				r = makeRow(self, box, item)
				self.rows[item.id] = r
			end
			r.off = item.hidden and true or false
			r:SetShown(not r.off)
			paintRow(self, r, item)
			list[#list + 1], list[r] = r, true
		end
		for _, r in ipairs(box.rows) do -- (rows the data has no more stay behind the others, hidden)
			if not list[r] then
				r:Hide()
				list[#list + 1] = r
			end
		end
		for i, r in ipairs(list) do box.rows[i] = r end
	end
	self:Layout()
end
function Page:Sync()
	if self.syncing then return end
	self.syncing, self.busy = true, true
	W.Safe("settings page", sync, self)
	self.syncing, self.busy = nil, nil
end

function Page:Fit(width)
	if self.width ~= width then
		self.width = width
		self.frame:SetWidth(width)
		self.busy = true
		for _, box in pairs(self.boxes) do box:Fit(width - PAD * 2) end
		self.busy = nil
	end
	self:Layout()
	return self.height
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
	local arg = { id = id }
	for k, x in pairs(item and item.arg or {}) do arg[k] = x end
	if field then arg[field] = v end
	local ok, _, words = UI.Act(self.mod, item and item.act or "set", arg)
	return self:Said(id, ok, words)
end
function Page:Said(id, ok, words)
	local r = self.rows[id]
	if ok ~= false then words = nil end
	if r then r.said = words end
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
	return p
end
function Mod.SyncPages() for _, p in ipairs(pages()) do p:Sync() end end
function Mod.FitPages(width) for _, p in ipairs(pages()) do p:Fit(width) end end
local function refit() if st.panel then for _, p in ipairs(pages()) do p:Fit(p.width) end end end
W.Listen("FONT_READY", refit)
W.Listen("TEXT_SCALE", refit)

---------------------------------------------------------------------------
-- The pages of Settings made here: Riding, Map, Sound and effects, the check and the footer of This window. UI.Settings.Panel
-- calls each with its makePage(page, advanced), in the order the pages stand.
---------------------------------------------------------------------------

-- (My time is worth) gold an hour, from copper
function Mod.timeFormat(copper)
	return W.Lf("%dg / hour", math.floor(copper / 10000 + 0.5))
end
local timeFormat = Mod.timeFormat

function Mod.buildRidingPage(makePage)
	-- Riding: always shown
	local riding = makePage("riding", false)
	st.riding = riding
	st.secY = { riding = { riding, 0 } }
	local y = section(riding, 6, W.L["Riding"])
	y = buildRiding8(riding, y)
	y = Mod.buildOverHead(riding, y) -- (2.8.2) BALLER shades, (2.9.0) GLOW UP: the over-head rows (UI.Settings.Rows)
	y = Mod.featureRows(riding, y, "riding")
	local hiddenBtn, hiddenRowFrame
	y, hiddenBtn, hiddenRowFrame = buttonRow(riding, y, "hidden", W.L["Hidden drivers"], W.L["Drivers you chose to hide."],
		W.L["In Advanced mode, right-click a driver's card to hide them. This shows every hidden driver again."], W.L["Show all"], function()
			local n = 0
			if type(W.ShowAllDrivers) == "function" then
				n = N(call(W.ShowAllDrivers)) or 0
			else
				n = hiddenCount()
				set("hidden", {})
			end
			UI.Toast(n > 0 and W.Plural(n, "%d driver is back", "%d drivers are back") or W.L["No hidden drivers"], "info")
			UI.UpdateSettings()
		end)
	st.hiddenRow = hiddenBtn
	st.hiddenRowFrame = hiddenRowFrame
	st.ridingGroup = hiddenRowFrame and hiddenRowFrame.group
	riding.baseH = y + 6

	-- Riding: Advanced (no heading)
	local ridingAdv = makePage("riding", true) st.ridingAdv = ridingAdv
	y = Mod.buildRidingAdv(ridingAdv, 6)
	y = toggleRow(ridingAdv, y, "autoAccept", W.L["Auto-accept my driver's invite"], W.L["Only the driver you booked, or the Mage bringing your Wuber Eats order; nobody else."],
		W.L["When the driver you booked, or the Mage bringing your Wuber Eats order, invites you, Wuber joins their group for you. Invites from anyone else are left alone."],
		function() return db().autoAccept ~= false end, function(on) set("autoAccept", on) end)
	y = toggleRow(ridingAdv, y, "autoLeave", W.L["Leave the driver's group after I pay"], W.L["A few seconds after your payment has gone through."],
		W.L["Leaves the driver's group by itself a few seconds after you've paid (never in combat)."],
		function() return db().autoLeave ~= false end, function(on) set("autoLeave", on) end)
	local r st.worthY = Mod.thankRows(ridingAdv, y) -- (OpenSettings("worth"): the "worth it" line's link)
	r, y = row(ridingAdv, st.worthY, W.L["My time is worth"], W.L["for time saved"], W.TIMEGOLD_ON and W.L["What an hour of your time is worth, in gold. Wuber uses it to tell you if a fare is worth it, before you book. It's your number: set it how you like."]
		or W.L["Wuber shows how much flying each summon saves. This turns that time into gold, so you can see if a fare is worth it."], "slider") st.worthRow = r
	local worth = T.Slider(r, INNER - 28, {
		min = 10000, max = 1000000, step = 10000, value = N(db().timeValue) or 100000, format = timeFormat, labelW = 100,  onChange = function(v) set("timeValueSet", true) set("timeValue", v) end,
	})
	worth.holder:SetPoint("TOPLEFT", r.below, "TOPLEFT", 0, 0)
	T.Tip(worth, W.L["My time is worth"], W.L["Drag to set how much an hour of your time is worth, from 1g to 100g."])
	st.controls.timeValue = worth
	y = Mod.sendingRow(ridingAdv, y) -- (decisions N) what Wuber sends, and how much
	ridingAdv.baseH = y + 6
end

function Mod.buildMapPage(makePage)
	-- Map: always shown
	local map = makePage("map", false)
	st.secY.map = { map, 0 }
	local y = section(map, 6, W.L["Map"])
	y = toggleRow(map, y, "mapPins", W.L["Drivers on the world map"],
		UI.HasOpenMap() and W.L["Best with OpenMap: installed"] or W.L["Best with OpenMap: not installed"],
		W.L["Pins show drivers, prices and your route on the world map; click one to book. Best with OpenMap; works without it."],
		function() return db().mapPins ~= false end, function(on) set("mapPins", on) end)
	st.mapRow = st.rows[#st.rows]
	y = toggleRow(map, y, "minimap", W.L["Minimap button"], W.L["The Wuber button by the minimap."],
		W.L["Shows the Wuber button by the minimap. /wuber always opens the window too."],
		function() return not db().minimapHidden end, function(on) set("minimapHidden", not on) end)
	y = Mod.featureRows(map, y, "map")
	map.baseH = y + 6

	-- Map: Advanced (Pioneer only)
	local emblem = W.Emblem
	local emblemActive = type(emblem) == "table" and emblem.Active()
	if emblemActive and emblem.Mine() then
		local mapAdv = makePage("map", true)
		y = 6
		y = toggleRow(mapAdv, y, "myEmblem", W.L["Show my Pioneer emblem"], W.L["Over your head, for you and others."],
			W.L["You are one of Wuber's Pioneers, so others with Wuber see a spinning emblem over your head. Turn this off to hide it, for you and for them."],
			function() return db().myEmblem ~= false end, function(on) set("myEmblem", on) W.Safe("emblem", emblem.Sweep) end)
		mapAdv.baseH = y + 6
	end
end

function Mod.buildSoundPage(makePage)
	-- Sound and effects (no Advanced rows)
	local sound = makePage("sound", false)
	st.secY.sound = { sound, 0 }
	local y = section(sound, 6, W.L["Sound"])
	y = toggleRow(sound, y, "sound", W.L["Sounds"], W.L["Pings, chimes and the summon alert."], W.L["Plays a sound when a driver accepts, when the summon is up, and on milestones."], function() return db().sound ~= false end, function(on) set("sound", on) end)
	local masterTip = W.L["Wuber's sounds then follow the game's Master volume."]
	y = toggleRow(sound, y, "soundMaster", W.L["Play Wuber sounds on the Master channel"], W.L["Heard with the game's Sound Effects off."], masterTip, function() return db().soundMaster == true end, function(on) set("soundMaster", on) end)
	local dsTip = W.L["All: fare chimes, rising run notes and request alerts. Fares only: coin chime and rising notes on fares. Off: silent."]
	local dsr; dsr, y = row(sound, y, W.L["Driver sounds"], W.L["Coin chime and rising notes on every fare."], dsTip, 84)
	local dsTip1, dsTip2, dsTip3 = W.L["Fare chimes, rising notes and request alerts."], W.L["Coin chime and rising notes on fares only."], W.L["No driver sounds or flashes. Toasts still show."]
	local ds = Mod.segmented(dsr, { { value = "all", label = W.L["All"], tip = dsTip1 }, { value = "fares", label = W.L["Fares only"], tip = dsTip2 }, { value = "off", label = W.L["Off"], tip = dsTip3 } }, (db().driverSounds == "fares" or db().driverSounds == "off") and db().driverSounds or "all", function(v) set("driverSounds", v) end, INNER - 28, 30)
	ds:SetPoint("BOTTOMLEFT", dsr, "BOTTOMLEFT", 16, 12); st.controls.driverSounds = ds
	local leadTip = W.L["Plays again when that player asks again. Needs Driver sounds on All."]
	y = toggleRow(sound, y, "leadSound", W.L["Zensunim ping"], W.L["A sound when a new chat request arrives."], leadTip, function() return db().leadSound ~= false end, function(on) set("leadSound", on) end)
	y = section(sound, y + 4, W.L["Effects"])
	local er; er, y = row(sound, y, W.L["Effects"], W.L["Portals, sparkles and celebrations."], W.L["Full: every effect. Light: no full-screen effects, still badges. Off: no effects at all. Only the minimap button still pulses, while your summon is up or the big button has a click for you."], 84)
	local fxTip1, fxTip2, fxTip3 = W.L["Every effect, full screen portals included."], W.L["Effects in the window only, still badges."], W.L["No effects. Calm and quick."]
	local fx = Mod.segmented(er, { { value = "full", label = W.L["Full"], tip = fxTip1 }, { value = "light", label = W.L["Light"], tip = fxTip2 }, { value = "off", label = W.L["Off"], tip = fxTip3 } }, T.FxLevel(), function(v) set("fx", v) end, INNER - 28, 30)
	fx:SetPoint("BOTTOMLEFT", er, "BOTTOMLEFT", 16, 12); st.controls.fx = fx
	-- (design 2) pages and sheets fade in place instead of sliding (Theme.Anim's T.ReduceMotion reads it)
	y = toggleRow(sound, y, "reduceMotion", W.L["Reduce motion"], "", W.L["Nothing slides, grows, pulses or turns. Pages and sheets fade in place instead."], function() return db().reduceMotion == true end, function(on) set("reduceMotion", on and true or false) end)
	local emblemsOn = type(W.Emblem) == "table" and type(W.Emblem.Active) == "function" and W.Emblem.Active() == true
	y = toggleRow(sound, y, "plates", W.L["Badges over heads"],
		emblemsOn and W.L["Crowns, badges and Pioneer emblems over nameplates."] or W.L["Crowns and badges over nameplates."],
		emblemsOn and W.L["Shows badges, crowns and Pioneer emblems (violet riders, teal drivers) over heads. Needs friendly nameplates on. Not in dungeons or raids."]
		or W.L["Shows driver badges (and the founders' crown) above players' heads. Needs friendly nameplates on."],
		function() return db().plates ~= false and db().emblems ~= false end,
		function(on) on = on and true or false; set("plates", on); set("emblems", on); if type(W.Emblem) == "table" and type(W.Emblem.Sweep) == "function" then W.Safe("emblem", W.Emblem.Sweep) end end)
	-- (2.9.0) Christmas hat: Santa hat over Wuber players' heads on 24 & 25 Dec (on by default)
	y = toggleRow(sound, y, "xmasHat", W.L["Christmas hat"], W.L["On 24 and 25 Dec."],
		W.L["On: a Santa hat appears over every Wuber player's head on Christmas Eve and Christmas Day. Off: your usual badges and emblems show instead."],
		function() return db().xmasHat ~= false end,
		function(on) set("xmasHat", on and true or false) end)
	y = Mod.featureRows(sound, y, "sound")
	st.sound = sound
	st.soundBaseY = y
	-- a full-width button: the game's friendly nameplates (needed for the badges over heads)
	local plates = T.Pill(sound, W.L["Turn on friendly nameplates"], "dark", INNER, 38)
	plates:SetPoint("TOPLEFT", sound, "TOPLEFT", PAD, -(y + 8))
	plates.fill:SetColor("raised")
	plates:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
	safeScript(plates, "OnClick", turnOnPlates)
	T.Tip(plates, W.L["Turn on friendly nameplates"], W.L["Turns on the game's nameplates for friendly players, so badges and crowns can show over their heads. Out of combat only."])
	Mod.index(plates, W.L["Turn on friendly nameplates"], "", W.L["Turns on the game's nameplates for friendly players, so badges and crowns can show over their heads."])
	st.controls.nameplates = plates
	st.platesBtn = plates
	local showPlatesBtn = not Mod.friendlyPlatesOn()
	plates:SetShown(showPlatesBtn)
	sound.baseH = y + (showPlatesBtn and (8 + 38 + 8) or 0) + 6
end

-- Check my game and its results card in a frame of their own, so the check is the last row of the page in both modes, directly
-- above the footer
function Mod.buildCheckPage(makePage)
	local winChk = makePage("window", false)
	st.winChk = winChk
	local y = 6
	st.checkRowY = y
	y = buttonRow(winChk, y, "check", W.L["Check my game"], W.L["See what your game supports."],
		W.L["Tests the game features Wuber uses (drawing, the map, the network, summons) and lists the results."], W.L["Check"], runCheck)
	y = y + 6 -- the results card sits clear of the last group
	st.checkY = y
	local res = T.Card(winChk, INNER, 60, { colour = "panel", radius = 12, shadow = false, border = "line" })
	res:SetPoint("TOPLEFT", winChk, "TOPLEFT", PAD, -y)
	res.head = T.Text(res, "caption", "white", "LEFT", "bold")
	res.head:SetPoint("TOPLEFT", res, "TOPLEFT", 14, -14)
	res.head:SetWidth(INNER - 28)
	Try(res.head, "SetWordWrap", true)
	res:Hide()
	st.results = res
	st.winBase = y
	winChk.baseH = y + 6
end

function Mod.buildAboutPage(makePage)
	-- This window: footer (About + Pioneers credits)
	local winFoot = makePage("window", false)
	st.winFoot = winFoot
	st.about = T.Text(winFoot, "caption", "muted", "CENTER", "regular")
	st.about:SetWidth(INNER)
	Try(st.about, "SetWordWrap", true)
	st.about:SetText(Mod.aboutText())
	winFoot.baseH = 60
end
