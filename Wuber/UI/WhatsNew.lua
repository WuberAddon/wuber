-- Module: UI.WhatsNew
-- Purpose: a "What's new" card after an update (2.8.0: first the small update card: the time Wuber has saved this player,
--   one news line and [Read more]): one card per version, once per account, a couple of seconds
--   after login; never on a fresh install, in combat, on a ride, on a flight, while summoning or over another card
--   that opened by itself. The words are one table keyed by version (Mod.NOTES).
-- API: Mod.NOTES, Mod.Version, Mod.Pending, Mod.Card, Mod.Show, Mod.Expand, Mod.Hide, Mod.Block, Mod.Why, Mod.Longest, Mod.Layout, Mod.PlaceBeside,
--   Mod.SavedLine, Mod.NoRoom, Mod.Seen, Mod.Tallest, Mod.Data, Mod.Acts, Mod.Kept (version 3: what the card shows, what its buttons do)
--   Show(v[, expanded]): (2.8.0) the small update card (the title, the time saved, one news line, [Read more], the x); Expand():
--   [Read more] opens the same card with the lines and one button, [Got it]. [Got it] and the cross count as seen.
--   SavedLine([sec]): the small card's first line ("Wuber has saved you about 3 hours of travel": minutes, hours up to two
--   days, then days), nil under a minute (the card then says "Your rides will count the time you save.").
--   A NOTES entry may carry short = W.L[...]: the small card's news line (else its first line).
--   Version(): this copy's version as "major.minor.patch" ("2.4.3-dev" counts as "2.4.3"), or nil.
--   Pending(): the version whose card is due this session, or nil. Block(): the first rule that holds it back, or nil.
--   Why(): nil, or the line /wuber why prints while the card is held back ("What's new card: ..."); read-only.
-- Internals: decide, blocked, paint, frameRect, placeBeside, moved, try, schedule, gameHid
-- Uses: UI.Kit, UI.Coach (the face of the card, when it may come and where it may stand)
-- Later: Drive (Busy); UI.MayOpen (UI.Kit) answers for the other self-opening things
-- Events: listens On PLAYER_REGEN_DISABLED, On PLAYER_CONTROL_LOST, RIDE, MAYOPEN_CLOSED, WINDOW_DRAG, PAGE, login; fires NEWS_MOVED (the card stands somewhere new)
-- Standalone: no
-- Test: tests/v24/f3_j_whatsnew_test.lua, tests/v3_cards/draw_test.lua
-- From: new in Wuber 2.4 (round FIX3, group J)
--
-- Saved per account: W.db.newsCard (2.8.0; Settings, Riding, "Update card"; false: no card, the version counts as seen).
-- W.db.newsSeen, the newest version whose card the player closed (or that had nothing to show:
-- a fresh install, or a version with no entry). Fresh install: no earlier version saved and nothing used yet
-- (the first-open guide not done, no trips, no driving log): the current version is saved silently and no card shows.
-- A player from before this field existed (guide done, or trips, or a driving log) counts as updated. Only the player's own close (the
-- Close or Got it control) counts as seen: a card the game hid (combat, a ride, a cinematic) comes back later.
-- The waiting rules are the ones the other self-opening cards use: combat and ride (UI.Tips), a toast up and
-- summoning (Net.Update), the login tip card and the first-open guide (UI.Coach), the splash, the Skip the bird card,
-- the mid-flight offer and the milestone card. The card is a UI.Float card: at the top middle of the screen, or beside the window
-- while that is open, never over it and never over a button that asks, pays or summons.

local _, W = ...
local Mod = W.Module("UI.WhatsNew", { "UI.Kit", "UI.Coach" })
local CoachMod = W.Mod("UI.Coach")
local KitMod = W.Mod("UI.Kit")
local call = KitMod.call
local rideActive = KitMod.rideActive
local T = W.Theme
local UI = W.UI

-- one to three short lines per version; a version with no entry shows no card. The title is the card's heading.
Mod.NOTES = W.LWords(function(notes)
notes["2.4.4"] = {
	title = W.L["What's new in Wuber 2.4"],
	W.L["Settings has a new Theme row: Classic, Daylight, Night or Fel. The window changes colour at once."],
	W.L["If a driver removes you from the group at the summon box, the ride now ends with \"Removed from the group\". Map pulses are calmer."],
	W.L["Drivers: Customers shows the last ride's tip, and you can type \"WTS\" in your own advert line."],
}
notes["2.4.7"] = {
	title = W.L["What's new in Wuber 2.4"],
	W.L["Drivers: Settings, Driving has \"Skip requests that offer less than my price\" and \"Lowest price I accept\". Wuber pauses driving when you are away, in an instance or on a flight. New: Regulars (a lower price for returning riders, off by default) and a Main window button on the small console."],
	W.L["Riders: the driver list has a \"Sort: Price\" / \"Sort: Ready now\" chip, an \"Open now\" chip and drivers' notes."],
	W.L["Exit the game completely and start it again once: this update adds new files."],
}
notes["2.4.8"] = {
	title = W.L["What's new in Wuber 2.4"],
	W.L["New arcane effects on the rider and driver screens. Settings, Sound, \"Effects\" turns them down (Light) or off."],
	W.L["Drivers: you need 2 helpers in your group before you can open. Until then Open is greyed out and says what is missing."],
	W.L["Exit the game completely and start it again once: this update adds new files."],
}
notes["2.4.9"] = {
	title = W.L["What's new in Wuber 2.4"],
	W.L["Drivers: a crew member who disconnects no longer counts as one of your 2 helpers, and the small console's Open is greyed out until your crew is in the group."],
	W.L["Reduce motion now stops the arcane effects at once."],
}
notes["2.5.0"] = {
	title = W.L["What's new in Wuber 2.5"],
	W.L["Wuber now speaks your game's language: German, French, Spanish, Portuguese, Russian, Korean or Chinese. Prefer English? Settings has \"Show Wuber in English\"."],
	W.L["New Clickers tab: a Warlock whose crew is short can ask for clickers, and you can offer to click."],
	W.L["Exit the game completely and start it again once: this update adds new files."],
}
notes["2.5.3"] = {
	title = W.L["What's new in Wuber 2.5"],
	W.L["Clickers tab: Warlocks can press \"I need clickers\", and anyone can press \"I can click\" so Warlocks who need clickers see them."],
	W.L["Wuber now asks your guild and group, in hidden messages, which drivers they know. Settings, Riding, \"Share drivers with my guild and group\" turns it off."],
	W.L["Exit the game completely and start it again once: this update adds new files."],
}
notes["2.6.0"] = {
	title = W.L["What's new in Wuber 2.6"],
	W.L["A new flat look for every badge, title and medal, and a Trophy shelf on Trips that shows how to earn the ones you don't have yet."],
	W.L["Wuber Eats: Mages can deliver conjured water and food to other Wuber players for a small fee."],
	W.L["Exit the game completely and start it again once: this update adds new files."],
}
notes["2.6.1"] = notes["2.6.0"] -- same card for 2.6.1 (no new player strings; 2.6.1 adds Eats rank picking, scroll protection and fixes)
notes["2.6.2"] = {
	title = W.L["What's new in Wuber 2.6"],
	W.L["Wuber now whispers your driver a short thank-you after you pay. Change the words or switch it off in Settings."],
	W.L["Drivers keep paid riders until their seat is needed, can finish with Last ride, hear every fare, and get ratings. With Wuber Helper, listed drivers join the asking pool."],
	W.L["Exit the game completely and start it again once: this update adds new files."],
}
notes["2.6.3"] = {
	title = W.L["What's new in Wuber 2.6"],
	W.L["Pick a place and press Summon me, click [Book] on [Wuber] chat adverts, and see For you suggestions (works if you use Polestar, a guide or route addon, a waypoint arrow, or your own map pin)."],
	W.L["Drivers can open for 15, 30 or 60 minutes, see streaks and all-time earnings, and reply to chat requests with one click."],
	W.L["Exit the game completely and start it again once: this update adds new files."],
}
notes["2.6.4"] = {
	title = W.L["What's new in Wuber 2.6"],
	W.L["New drivers see their first shift in five steps, plus ten driving medals, riders helped, Pioneer Driver progress, and remembered realm type in Settings."],
	W.L["Portal clickers get their click count, end-of-shift summary card, clicker request toasts, and a Stay option between portals, while riders see open drivers sooner."],
	W.L["Exit the game completely and start it again once: this update adds new files."],
}
notes["2.6.5"] = {
	title = W.L["What's new in Wuber 2.6"],
	W.L["New effects for every ride: a new portal opening, riders beamed up, a Thanks for riding moment, and gold effects for Founders."],
	W.L["Riders find drivers faster and more reliably: Wuber uses your own faction's channel first and keeps going by whisper when channels fail."],
	W.L["Exit the game completely and start it again once: this update adds new files."],
}
notes["2.7.0"] = {
	title = W.L["What's new in Wuber 2.7"],
	W.L["Explore: see the flight paths you're missing, who can summon you there, and whether the fare is worth your time."],
	W.L["Stowaways: little portal creatures turn up around the world each day. Find one, win its game, add it to your Passenger list."],
	W.L["Exit the game completely and start it again once: this update adds new files."],
}
notes["2.7.1"] = notes["2.7.0"] -- same card for 2.7.1 (no new WhatsNew strings; 2.7.1 adds Streaming: hide names, clearer declines, /wuber fx and polish)
notes["2.7.2"] = notes["2.7.0"] -- same card for 2.7.2 (no new WhatsNew strings; 2.7.2 is fixes: realm type, danger shield, unreachable drivers)
notes["2.7.3"] = notes["2.7.0"] -- same card for 2.7.3 (a fix release: Group full)
notes["2.7.4"] = notes["2.7.0"] -- same card for 2.7.4 (a fix release: chat channels, unknown seats and crew, long driver shifts)
notes["2.7.5"] = {
	title = W.L["What's new in Wuber 2.7"],
	W.L["Two Warlocks in one crew: with \"Take the next rider while one is on the way\" on, the free Warlock's button offers the next rider."],
	W.L["The same setting brings up your next rider sooner."],
	W.L["Chat requests are read better, and status texts now say only what Wuber knows."],
}
notes["2.7.6"] = {
	title = W.L["What's new in Wuber 2.7"],
	W.L["While you quest, Wuber offers a ride when a driver is open near your next step."],
	W.L["A Warlock who joins your crew later now summons too, and the button says why it wants you to click."],
	W.L["A rider brought a friend? One click on Add rider puts them in your queue."],
}
-- (2.8.0) three word sets for the maintainer's pick: A plain, B fun, C short. The card shows ONE: change the letter on the
-- PICK280 line ("A", "B" or "C"); every set is translated and drawn in the layout sweep (tests/layout/f3_j_screens.lua).
local PICK280 = "C"
Mod.SETS280 = {
	A = {
		title = W.L["What's new in Wuber 2.8"],
		W.L["Wuber Eats has a gnome courier: press Order water or Order food, and a Mage brings it to you."],
		W.L["New to driving? You Drive, You Decide asks a few short questions and sets Wuber up your way."],
		W.L["Your driver window now stays where you put it, even when the main window opens."],
	},
	B = {
		title = W.L["What's new in Wuber 2.8"],
		W.L["Hungry? Thirsty? Our gnome courier is on it: press Order food or Order water, and a Mage delivers."],
		W.L["You Drive, You Decide: short stories from a driver's day, and you pick what Wuber does."],
		W.L["Park your driver window anywhere. It stays put."],
	},
	C = {
		title = W.L["What's new in Wuber 2.8"],
		W.L["Wuber Eats and its gnome courier: Order water or Order food from a Mage."],
		W.L["You Drive, You Decide: set up driving your way."],
		W.L["Your driver window stays where you put it."],
	},
}
notes["2.8.0"] = Mod.SETS280[PICK280]
notes["2.8.1"] = {
	title = W.L["What's new in Wuber 2.8.1"],
	W.L["Ride home gives the drivers' list more room with a smaller map you can hide or show."],
	W.L["BALLER MODE adds a flat +5g tip on a ride and unlocks the Silver Badge and Gold Aviator Shades."],
	W.L["Smoother refreshes, lower memory use, and /wuber mem to check Wuber's memory."],
}
notes["2.8.2"] = {
	title = W.L["What's new in Wuber 2.8.2"],
	W.L["Wuber Eats now works in Simple mode too, and Mages who are Away are paused."],
	W.L["BALLER shades last 3 days, show over your own head, and every Wuber player near you sees them."],
	W.L["Drivers get alerts in battlegrounds, guild rides on the house, whisper choices and a way to dismiss false leads."],
}
notes["2.9.0"] = {
	title = W.L["What's new in Wuber 2.9.0"],
	W.L["GLOW UP: when riders tip, their driver lights up with gold stars over their head."],
	W.L["Pick your window size, request a summon on the first click, and enjoy Wuber Eats upgrades. Wuber learns your realm type."],
	W.L["Exit the game completely and start it again once: this update adds new files."],
}
notes["2.9.1"] = {
	title = W.L["What's new in Wuber 2.9.1"],
	W.L["WUBER HOUR (4:20pm-5:20pm realm time): 67s fare cap, half-price 2g 50s BALLER tip, top-of-list placement, and new badges."],
	W.L["Smoother Living Themes with Glass transparency, Take turns for multi-Warlock crews, first-click Request polish, and faster login."],
	W.L["Exit the game completely and start it again once: this update adds new files."],
}
notes["2.9.2"] = {
	title = W.L["What's new in Wuber 2.9.2"],
	W.L["Wuber Eats invites your buyer on Accept, and 11 new top driver ranks climb from 2,000 to 99,999 summons."],
	W.L["GLOW UP now shows only while open as a driver, with a crisp star crown on other players, plus cleaner battleground alerts."],
	W.L["Drivers get Places right now, accurate one-place listings, Skip and Gift bar icons, and Reset my earnings."],
}
notes["2.9.3"] = {
	title = W.L["What's new in Wuber 2.9.3"],
	W.L["A behind-the-scenes update so new versions of Wuber can reach you faster."],
	W.L["Nothing changes in how you ride or drive, and the next update is already on its way."],
}
notes["2.9.4"] = {
	title = W.L["What's new in Wuber 2.9.4"],
	W.L["A quick fix: turning WUBER HOUR off in Settings now also ends today's hour, so your adverts go straight back to your own price."],
	W.L["Everything else works just as before."],
}
notes["2.9.5"] = {
	title = W.L["What's new in Wuber 2.9.5"],
	W.L["The big button in the Drive tab is smaller, so your riders get more room."],
	W.L["You can now summon the next rider before you trade with the one who just landed."],
}
end)

local K = { TOP_Y = -120, GAP = 32, FIRST = 3, RETRY = 10, TRIES = 60, SLOW = 30 }

local st = { pending = nil, tries = 0, waiting = false }
local schedule -- (set under "When"; Mod.Expand schedules a retry too)

-- What the card shows by (Mod.Data): version (whose words), expanded (true once Read more was clicked)
Mod.Kept = { version = nil, expanded = false }

local function entry(v) return v and Mod.NOTES[v] or nil end

-- [data]

-- this copy's version as "a.b.c" ("2.4.2-dev" is 2.4.2: a dev build of a version shows that version's card)
function Mod.Version()
	local v = W.Str(W.VERSION)
	if type(v) ~= "string" then return nil end
	v = v:match("^(%d+%.%d+%.%d+)")
	if not v then return nil end
	return (W.ParseVersion(v))
end

-- (2.8.0) the small card's first line, the time Wuber has saved this player in a friendly unit ("Wuber has saved you about
-- 3 hours of travel"): minutes up to an hour, hours up to two days, then days; nil under a minute (none yet). sec: seconds,
-- else W.Stats().saved (Core.Stats: travel time saved, every paid ride). Each unit stands in its sentence on one line: a
-- language puts its own "about" there (ruRU's units are written for the word before them).
local MOST = 10 * 365 * 86400
function Mod.SavedLine(sec)
	if sec == nil then
		local s = type(W.Stats) == "function" and call(W.Stats) or nil
		sec = type(s) == "table" and s.saved or 0
	end
	sec = tonumber(sec) or 0
	-- (break test) not a real number (NaN, inf) or more than ten years: a broken save, read as none (never "inf days")
	if sec ~= sec or sec < 60 or sec > MOST then return nil end
	local m = math.floor(sec / 60 + 0.5)
	if m < 60 then return W.Lf("Wuber has saved you about %s of travel", W.Plural(m, "%s minute", "%s minutes")) end
	local h = math.floor(sec / 3600 + 0.5)
	if h < 48 then return W.Lf("Wuber has saved you about %s of travel", W.Plural(h, "%s hour", "%s hours")) end
	return W.Lf("Wuber has saved you about %s of travel", W.Plural(math.floor(sec / 86400 + 0.5), "%s day", "%s days"))
end

-- Mod.Data(kept, out) -> out. Small: step (whose news), title (the time saved), line (one line of news) and main, Read more. The whole
-- list: title (whose news), lines (one to three) and main, Got it.
local FIELDS = { "step", "title", "line", "lines", "main" }
function Mod.Data(kept, out)
	out = out or {}
	for _, name in ipairs(FIELDS) do out[name] = nil end
	local e = entry(kept.version)
	if not e then return out end
	local head = e.title or W.L["What's new"]
	out.expanded = kept.expanded == true
	if out.expanded then
		local gotTip = W.L["Hide this card. You won't see it again."]
		out.title, out.lines = head, {}
		for i, line in ipairs(e) do out.lines[i] = line end
		out.main = { label = W.L["Got it"], act = "got", arg = kept.version, style = "primary", tip = gotTip }
	else
		local moreTip = W.L["Show what changed in this version."]
		out.step, out.title = head, Mod.SavedLine() or W.L["Your rides will count the time you save."]
		out.line = e.short or e[1] or ""
		out.main = { label = W.L["Read more"], act = "more", arg = kept.version, style = "primary", tip = moreTip }
	end
	return out
end

-- [acts]

Mod.Acts = {}

function Mod.Acts.more()
	Mod.Kept.opened = GetTime()
	Mod.Expand()
	return true
end

-- Got it counts as seen, as the x does. The second half of a double click on Read more does not close the list that has just come.
function Mod.Acts.got()
	if Mod.Kept.opened and GetTime() - Mod.Kept.opened < CoachMod.TWICE then return true end
	Mod.Seen()
	return true
end

-- [draw]

-- The face of these cards is UI.Coach's (Mod.Face), with a portal for a picture. Small: whose news it is, the time saved in gold, one
-- line of news, and Read more. The whole list: the title large, and its lines under it, a star before each.
local MARK, CARD_W = 14, 340 -- (wide enough for its title on one line in most languages)
local TAIL = 4 -- (under a line of the list: the column cuts at its edge, and the tail of a p or a comma hangs below the line's height)
local card, out

local function row(c, i)
	local r = CreateFrame("Frame", nil, c.column.body)
	r.mark = T.Icon(r, "star", MARK, "fare", "ARTWORK")
	r.text = T.Text(r, "body", "white", "LEFT", "medium")
	r.text:SetPoint("TOPLEFT", r, "TOPLEFT", MARK + 10, 0)
	function r.Fit(_, width)
		local tall = math.max(MARK, T.FitPart(r.text, width - MARK - 10)) + TAIL
		T.PlaceOnce(r.mark, "TOPLEFT", r, "TOPLEFT", 0, -math.max(0, math.floor((T.DrawnSize("body") - MARK) / 2 + 0.5)))
		r:SetSize(width, tall)
		return tall
	end
	c.column:Add(r, { gap = i == 1 and "gap.big" or "gap.usual" })
	return r
end

local function make()
	local c = UI.Float("WuberNewsCard", { what = "news", near = "window", width = CARD_W, room = Mod.Tallest,
		closeTip = W.L["Hide this card. You won't see it again."],
		onClose = function(byPlayer) if byPlayer then Mod.Seen() end end })
	CoachMod.Face(c, { step = true, portal = true, colour = "fare" })
	c.head = c.words:Add(T.Text(c.words.body, "heading", "white", "LEFT", "bold"))
	CoachMod.Buttons(c)
	c.saved, c.news, c.got, c.close, c.rows = c.text, c.line, c.main, c.x, {}
	return c
end

-- draws the card as it is to be now (made at its first time) -> the card
local LIST = { "expanded", "title" }
local function paint()
	card = card or make()
	out = Mod.Data(Mod.Kept, out)
	if not card.open then card.wide = CoachMod.Width(CARD_W) end
	CoachMod.PaintFace(card, out, Mod)
	card.expanded = out.expanded == true
	card.saved:SetText(card.expanded and "" or out.title or "")
	card.head:SetText(card.expanded and out.title or "")
	for i = 1, math.max(#card.rows, out.lines and #out.lines or 0) do
		card.rows[i] = card.rows[i] or row(card, i)
		local line = out.lines and out.lines[i]
		card.rows[i]:SetShown(line ~= nil)
		card.rows[i].text:SetText(line or "")
	end
	card.column:Layout()
	return card
end

-- how tall the whole list is, so the card stands where Read more has room (UI.Float's room)
function Mod.Tallest(c)
	local d = Mod.Data({ version = Mod.Kept.version, expanded = true })
	local wide = c.wide - 2 * T.Look("pad.card") - MARK - 10
	local tall = 2 * T.Look("pad.card") + 58 + T.Look("pill.h") + 3 * T.Look("gap.big")
	for _, line in ipairs(d.lines or {}) do
		local n = T.ParaLines(line, "body", "medium", wide)
		tall = tall + n * T.DrawnSize("body") + (n - 1) * T.Spacing("body") + TAIL + T.Look("gap.usual")
	end
	return tall
end

-- [end]

local function db() return W.db end

-- the version whose card is due, or nil (also records a fresh install / a version with no entry as seen)
local function decide()
	local d = db()
	local v = Mod.Version()
	if type(d) ~= "table" or not v then return nil end
	if d.newsCard == false or d.onlyWhenOpened == true then -- (2.8.0) Settings, Riding, "Update card" off (or, 2.9.5, "Only when I open it" on): no card, the version counts as seen
		d.newsSeen = v
		return nil
	end
	local last = W.Str(d.newsSeen)
	if last and W.CompareVersions(v, last) ~= 1 then return nil end -- seen (or an older copy)
	if not last then
		local used = (not W.freshInstall and d.coach == true) or (type(d.rides) == "table" and #d.rides > 0)
			or (type(d.drive) == "table" and type(d.drive.log) == "table" and type(d.drive.log.rides) == "table" and #d.drive.log.rides > 0) -- a driver who never rode
		if not used then
			d.newsSeen = v -- a fresh install has no "what's new"
			return nil
		end
	end
	if not entry(v) then
		d.newsSeen = v
		return nil
	end
	return v
end

function Mod.Pending() return st.pending end
-- NoRoom(): true while the card waits because there is no place clear of Wuber's windows (and Daylight UI's party frames)
function Mod.NoRoom() return st.noRoom == true end

-- the first rule that holds the card back, or nil: the common rules (UI.MayOpen: combat, a cinematic, the first
-- seconds after login, another self-opening thing up) and this card's own (a ride, a flight, a toast, summoning)
local function blocked()
	local _, gate = UI.MayOpen("news")
	if gate == "combat" or gate == "cinematic" then return gate end
	if rideActive() then return "ride" end
	if type(W.OnTaxi) == "function" and W.OnTaxi() == true then return "flight" end
	if type(UI) == "table" and type(UI.ToastShowing) == "function" and UI.ToastShowing() == true then return "toast" end
	local DR = W.Drive
	if type(DR) == "table" and type(DR.Busy) == "function" and DR.Busy() == true then return "summoning" end
	if type(W.incoming) == "table" and #W.incoming > 0 then return "summoning" end
	if CoachMod.Busy() then return "summoning" end -- (the game's own question, or a raid's summons)
	return gate -- "other" (the tip card, the guide, the splash, Skip the bird, the mid-flight offer, the milestone card), "login" or nil
end
function Mod.Block() return blocked() end

local WHY = W.LWords(function() return {
	combat = W.L["What's new card: not in combat."],
	cinematic = W.L["What's new card: not during a cinematic."],
	login = W.L["What's new card: shows a few seconds after login."],
	ride = W.L["What's new card: not during a ride."],
	flight = W.L["What's new card: not during a flight."],
	toast = W.L["What's new card: waits for another message to close."],
	summoning = W.L["What's new card: not while you are summoning."],
	other = W.L["What's new card: waits for the card or guide on screen to close."],
} end)

function Mod.Why()
	if card and card.open then return nil end
	if not st.pending then return nil end
	local why = blocked()
	if why then return WHY[why] end
	if st.noRoom then return W.L["What's new card: no room beside the Wuber window."] end
	if st.waiting then return W.L["What's new card: shows a few seconds after login."] end
	return nil
end

-- the entry with the most text (the layout sweep shows it): version, entry
function Mod.Longest()
	local best, bestV, n = nil, nil, -1
	for v, e in pairs(Mod.NOTES) do
		local len = 0
		for _, line in ipairs(e) do len = len + #line end
		if len > n then best, bestV, n = e, v, len end
	end
	return bestV, best
end

---------------------------------------------------------------------------
-- Where it stands
---------------------------------------------------------------------------

-- a frame's box in UIParent units: left, right, top, bottom (or nil)
local function frameRect(f)
	if type(f) ~= "table" then return nil end
	local u = tonumber(call(UIParent.GetEffectiveScale, UIParent)) or 1
	local s = tonumber(call(f.GetEffectiveScale, f)) or u
	if u <= 0 then u = 1 end
	if s <= 0 then s = u end
	local l, r = tonumber((call(f.GetLeft, f))), tonumber((call(f.GetRight, f)))
	local t, b = tonumber((call(f.GetTop, f))), tonumber((call(f.GetBottom, f)))
	if not (l and r and t and b) then return nil end
	local k = s / u
	return l * k, r * k, t * k, b * k
end

-- Wuber's own top-level windows that can be up with the card; it keeps K.GAP clear of every one that shows
local WINDOWS = { "WuberFrame", "WuberDriveButton", "WuberDriveMini", "WuberInFlight", "WuberWeeklyCard", "WuberHourCard", -- (2.6.0) weekly recap; (2.9.1) WUBER HOUR pop-up
	"DaylightUIPartyHeader" } -- (break test) and Daylight UI's party frames (the maintainer always plays with Daylight UI)

local function shownRects(skip)
	local rects = {}
	for _, name in ipairs(WINDOWS) do
		local f = rawget(_G, name)
		-- (2.6.0) never the card being placed: the weekly card, placed again while up (See my week), would else dodge itself
		if f ~= skip and type(f) == "table" and type(f.IsShown) == "function" and f:IsShown() then
			local l, r, t, b = frameRect(f)
			if l then rects[#rects + 1] = { l, r, t, b } end
		end
	end
	return rects
end

-- top centre of the screen; else beside a window of Wuber's, left then right; never over one (parts of their art stick out
-- past their frames, so K.GAP stays clear). false when there is no such place (the card waits).
-- (the shared one: the New title card of UI.Moments asks for it through Mod.PlaceBeside)
local function placeBeside(c, w, h, topY)
	topY = topY or K.TOP_Y
	local sw, sh = tonumber((call(UIParent.GetWidth, UIParent))) or 0, tonumber((call(UIParent.GetHeight, UIParent))) or 0
	if sw <= 0 or sh <= 0 or not w then
		c:ClearAllPoints()
		c:SetPoint("TOP", UIParent, "TOP", 0, topY)
		return true
	end
	local rects = shownRects(c)
	local top = sh + topY
	local tries = { { (sw - w) / 2, top } }
	for _, r in ipairs(rects) do
		tries[#tries + 1] = { r[1] - K.GAP - w, math.min(r[3], sh - 20) }
		tries[#tries + 1] = { r[2] + K.GAP, math.min(r[3], sh - 20) }
	end
	for _, t in ipairs(tries) do
		local l, tp = t[1], t[2]
		local inside = l >= 0 and l + w <= sw and tp - h >= 0 and tp <= sh
		local clear = true
		for _, r in ipairs(rects) do
			if not (l >= r[2] + K.GAP or l + w <= r[1] - K.GAP or tp - h >= r[3] + K.GAP or tp <= r[4] - K.GAP) then clear = false break end
		end
		if inside and clear then
			c:ClearAllPoints()
			c:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, tp)
			return true
		end
	end
	return false
end
-- PlaceBeside(card, w, h, topY): the card (w x h) at the top centre, else beside one of Wuber's windows, clear of all
-- that show; true when it stands, false when there is no such place (the card is left where it was)
Mod.PlaceBeside = placeBeside

-- the card is drawn and laid out; returns its width and height
function Mod.Layout()
	local c = paint()
	return c.wide, c.tall
end

local stood -- where the card was when the flight map's price tags were last told

-- the flight map's price tags step aside from the card: told when it stands somewhere new
local function moved()
	local l, r, t, b
	if card and card.open then l, r, t, b = frameRect(card) end
	local now = l and ("%d %d %d %d"):format(l, r, t, b) or nil
	if now ~= stood then
		stood = now
		if now then W.Fire("NEWS_MOVED") end
	end
end

local function hideNow()
	stood = nil
	if card then card:Hide() end
end

-- Seen(): the player closed it (Got it, the x): not again for this version
function Mod.Seen()
	local d = db()
	if type(d) == "table" and st.pending then d.newsSeen = st.pending end
	st.pending, stood = nil, nil
	if card then card:Close() end
end

function Mod.Card() return card or paint() end

local RULES = {
	why = function() return type(W.OnTaxi) == "function" and W.OnTaxi() == true and "flight" or nil end,
	-- the game needs the place, or there is none left beside the window: hidden, not seen; it comes back when the rules allow
	aside = function(why)
		hideNow()
		st.noRoom, st.tries = why == "window" or why == "button", 0
		if st.pending then schedule(K.RETRY) end
	end,
	look = moved,
}

-- [Read more]: the same card, now with the lines and one button, [Got it]
function Mod.Expand()
	if not (card and card.open and st.pending) then return false end
	if not entry(st.pending) then return false end
	Mod.Kept.version, Mod.Kept.expanded = st.pending, true
	paint()
	-- (break test) the longer card no longer fits clear of Wuber's windows: hidden (not seen) until there is room, as at each look
	local on = CoachMod.StandsOn(card)
	if on then
		CoachMod.Moved(card)
		on = CoachMod.StandsOn(card)
	end
	if on then
		RULES.aside(on)
		return false
	end
	moved()
	return true
end

function Mod.Hide() hideNow() end

-- shows the card for this version (no rules checked: the sweep and tests use it); true when it shows
function Mod.Show(v, expanded)
	v = v or st.pending
	if not entry(v) then return false end
	st.pending = v
	Mod.Kept.version, Mod.Kept.expanded = v, expanded == true
	local c = paint()
	local new = not c.open
	if new then c.pic:Set({ open = 0 }) end
	RULES.knew = CoachMod.Busy()
	st.noRoom = not CoachMod.Bring(c, RULES)
	if st.noRoom then return false end
	if new then c.pic:Set({ open = 1 }) end
	moved()
	return true
end

---------------------------------------------------------------------------
-- When
---------------------------------------------------------------------------

local function try()
	st.waiting = false
	if not st.pending then return end
	local d = db()
	if type(d) == "table" and (d.newsCard == false or d.onlyWhenOpened == true) then
		d.newsSeen, st.pending = st.pending, nil
		return
	end
	if card and card.open then return end
	if blocked() then
		-- held back (a long ride or crew job): keep looking, more slowly after K.TRIES, so the card still shows when the hold ends
		st.tries = st.tries + 1
		schedule(st.tries < K.TRIES and K.RETRY or K.SLOW)
		return
	end
	if not Mod.Show(st.pending) then
		st.tries = st.tries + 1
		if st.tries < K.TRIES then schedule(K.RETRY) end
	end
end

schedule = function(secs)
	if st.waiting then return end
	st.waiting = true
	W.After(secs, try)
end

W.OnLogin(function()
	st.pending = decide()
	st.tries = 0
	if st.pending then schedule(K.FIRST) end
end)

-- the game closes it (a fight, a cinematic, a ride, a flight): hidden, not seen; it comes back when the rules allow
local function gameHid(why) if card and card.open then RULES.aside(why) end end
W.On("PLAYER_REGEN_DISABLED", function() gameHid("combat") end)
W.Listen("MAYOPEN_CLOSED", function(reason) if reason == "cinematic" then gameHid(reason) end end)
W.On("PLAYER_CONTROL_LOST", function() if type(W.OnTaxi) == "function" and W.OnTaxi() == true then gameHid("flight") end end)
W.Listen("RIDE", function() if rideActive() then gameHid("ride") end end)
-- the window was let go after a drag, or another page came: UI.Float has moved the card by now
W.Listen("WINDOW_DRAG", function(on) if not on then moved() end end)
W.Listen("PAGE", moved)
