-- Module: UI.WhatsNew
-- Purpose: a "What's new" card after an update (2.8.0: first the small update card: the time Wuber has saved this player,
--   one news line and [Read more]): one card per version, once per account, a couple of seconds
--   after login; never on a fresh install, in combat, on a ride, on a flight, while summoning or over another card
--   that opened by itself. The words are one table keyed by version (Mod.NOTES).
-- API: Mod.NOTES, Mod.Version, Mod.Pending, Mod.Card, Mod.Show, Mod.Expand, Mod.Hide, Mod.Block, Mod.Why, Mod.Longest, Mod.Layout, Mod.PlaceBeside,
--   Mod.SavedLine, Mod.NoRoom
--   Show(v[, expanded]): (2.8.0) the small update card (the title, the time saved, one news line, [Read more], the x); Expand():
--   [Read more] opens the same card with the lines and one button, [Got it]. [Got it] and the cross count as seen.
--   (2.9.1) HourCard, HourShow, HourHide, HourShown, HourWanted, HourBlock, HourTick, HourJoin, HourSkip, HourEveryDay: the
--   WUBER HOUR pop-up at 4:15pm realm time (its own section at the end of this file).
--   SavedLine([sec]): the small card's first line ("Wuber has saved you about 3 hours of travel": minutes, hours up to two
--   days, then days), nil under a minute (the card then says "Your rides will count the time you save.").
--   A NOTES entry may carry short = W.L[...]: the small card's news line (else its first line).
--   Version(): this copy's version as "major.minor.patch" ("2.4.3-dev" counts as "2.4.3"), or nil.
--   Pending(): the version whose card is due this session, or nil. Block(): the first rule that holds it back, or nil.
--   Why(): nil, or the line /wuber why prints while the card is held back ("What's new card: ..."); read-only.
-- Internals: decide, blocked, buildCard, setMode, layout, frameRect, placeBeside, place, watch, try, schedule, close
-- Uses: UI.Kit
-- Later: Drive (Busy); UI.MayOpen (UI.Kit) answers for the other self-opening things
-- Events: listens On PLAYER_REGEN_DISABLED, Listen RIDE, login; fires NEWS_MOVED (the card stands somewhere new)
-- Standalone: no
-- Test: tests/v24/f3_j_whatsnew_test.lua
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
-- the mid-flight offer and the milestone card. (Design 2) The card is a T.SheetCard (the one sheet look: flat, corner 14,
-- no outline, a title, an x, the words with line spacing and the one main button "Got it") inside a plain frame that
-- carries the name WuberNewsCard and the place. It rises and fades; nothing holding text is Scale-animated.

local _, W = ...
local Mod = W.Module("UI.WhatsNew", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local call = KitMod.call
local rideActive = KitMod.rideActive
local safeScript = KitMod.safeScript
local T = W.Theme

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
end)

local K = { MAXSAVED = 10 * 365 * 86400, W = 300, PAD = 16, TOP = 56, FOOT = 70, LINK = 30, TOP_Y = -120, GAP = 32, WATCH = 0.25, FIRST = 3, RETRY = 10, TRIES = 60, SLOW = 30, MINH = 120 }

local st = { pending = nil, tries = 0, waiting = false, shown = false }
local card
local schedule, watch -- (set under "When"; Mod.Expand schedules a retry too)

local function db() return W.db end

-- this copy's version as "a.b.c" ("2.4.2-dev" is 2.4.2: a dev build of a version shows that version's card)
function Mod.Version()
	local v = W.Str(W.VERSION)
	if type(v) ~= "string" then return nil end
	v = v:match("^(%d+%.%d+%.%d+)")
	if not v then return nil end
	return (W.ParseVersion(v))
end

local function entry(v) return v and Mod.NOTES[v] or nil end

-- (2.8.0) the small card's first line, the time Wuber has saved this player in a friendly unit ("Wuber has saved you about
-- 3 hours of travel"): minutes up to an hour, hours up to two days, then days; nil under a minute (none yet). sec: seconds,
-- else W.Stats().saved (Core.Stats: travel time saved, every paid ride). Each unit stands in its sentence on one line: a
-- language puts its own "about" there (ruRU's units are written for the word before them).
function Mod.SavedLine(sec)
	if sec == nil then
		local s = type(W.Stats) == "function" and call(W.Stats) or nil
		sec = type(s) == "table" and s.saved or 0
	end
	sec = tonumber(sec) or 0
	-- (break test) not a real number (NaN, inf) or more than ten years: a broken save, read as none (never "inf days")
	if sec ~= sec or sec < 60 or sec > K.MAXSAVED then return nil end
	local m = math.floor(sec / 60 + 0.5)
	if m < 60 then return W.Lf("Wuber has saved you about %s of travel", W.Plural(m, "%s minute", "%s minutes")) end
	local h = math.floor(sec / 3600 + 0.5)
	if h < 48 then return W.Lf("Wuber has saved you about %s of travel", W.Plural(h, "%s hour", "%s hours")) end
	return W.Lf("Wuber has saved you about %s of travel", W.Plural(math.floor(sec / 86400 + 0.5), "%s day", "%s days"))
end

-- the small card's news line: the entry's short line, else its first line
local function newsLine(e) return e and (e.short or e[1]) or nil end

-- the version whose card is due, or nil (also records a fresh install / a version with no entry as seen)
local function decide()
	local d = db()
	local v = Mod.Version()
	if type(d) ~= "table" or not v then return nil end
	if d.newsCard == false then -- (2.8.0) Settings, Riding, "Update card" off: no card, the version counts as seen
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
	local UI = W.UI
	local _, gate = UI.MayOpen("news")
	if gate == "combat" or gate == "cinematic" then return gate end
	if rideActive() then return "ride" end
	if type(W.OnTaxi) == "function" and W.OnTaxi() == true then return "flight" end
	if type(UI) == "table" and type(UI.ToastShowing) == "function" and UI.ToastShowing() == true then return "toast" end
	local DR = W.Drive
	if type(DR) == "table" and type(DR.Busy) == "function" and DR.Busy() == true then return "summoning" end
	if type(W.incoming) == "table" and #W.incoming > 0 then return "summoning" end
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
	if card and card:IsShown() then return nil end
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
-- The card (the login tip card's look: same colours, rim and buttons)
---------------------------------------------------------------------------

-- sizes the card from its text: the sheet's title block (56), the words (their lines and the line spacing), the foot
-- (the main button, 46 high, 12 clear of the bottom and the words); never cut, never shrunk
local function layout(c)
	c = c or card
	if not c then return nil end
	local texth
	if c.expanded then
		texth = (tonumber(c.text.paraH) or c.text:GetHeight() or 0) + 8
	else -- (2.8.0) the small card: the time saved, 8 apart, the news line, 12 above the button
		texth = (tonumber(c.saved.paraH) or c.saved:GetHeight() or 0) + 8 + (tonumber(c.news.paraH) or c.news:GetHeight() or 0) + 12
	end
	-- (break test) a title too long for one line (French, Spanish, Portuguese, Korean) wraps: the card grows by its extra lines
	local top = K.TOP
	local n = tonumber((call(c.title.GetNumLines, c.title))) or 1	if n > 1 then top = top + (tonumber((call(c.title.GetStringHeight, c.title))) or 0) * (n - 1) / n end
	c.sheet.card.topPad = top
	if c.sheet.card.layFoot then c.sheet.card.layFoot() end
	local h = math.max(K.MINH, top + texth + K.FOOT)
	c:SetSize(K.W, h)
	c.sheet:SetSize(K.W, h)
	c.sheet:ClearAllPoints()
	c.sheet:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
	c.text:ClearAllPoints()
	c.text:SetPoint("TOPLEFT", c.sheet.body, "TOPLEFT", K.PAD, 0)
	c.saved:ClearAllPoints()
	c.saved:SetPoint("TOPLEFT", c.sheet.body, "TOPLEFT", K.PAD, 0)
	c.news:ClearAllPoints()
	c.news:SetPoint("TOPLEFT", c.saved, "BOTTOMLEFT", 0, -8)
	return K.W, h
end
Mod.Layout = layout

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
local WINDOWS = { "WuberFrame", "WuberDriveButton", "WuberDriveMini", "WuberInFlight", "WuberWeeklyCard", -- (2.6.0) and the weekly recap card (UI.Weekly)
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

-- the card is placed, and tells the flight map's price tags when it ended up somewhere new, so they step aside from where it
-- stands now (not from where it was)
local function place(c)
	local w, h = layout(c)
	local l0, _, t0 = frameRect(c)
	local ok = placeBeside(c, w, h)
	local l1, _, t1 = frameRect(c)
	if ok and l1 and (not l0 or math.abs(l1 - l0) > 0.5 or math.abs(t1 - t0) > 0.5) then W.Fire("NEWS_MOVED") end
	return ok
end

-- gone at once (the game hid it, or Hide): the sheet inside is closed without its drop
local function hideNow()
	if not card then return end
	card.sheet:Close(true)
	card:Hide()
end

-- the window's drag handles (the header, the phone, its status bar and its pill): when one is let go the shown card follows
-- at once, not at the next second of its watch
local followHooked = {}
local function hookFollow()
	local ui = KitMod.ui
	if type(ui) ~= "table" then return end
	local ph = type(ui.phone) == "table" and ui.phone or {}
	local list = { ui.top, ui.phone, ph.status, ph.island }
	for i = 1, 4 do -- fixed count: a missing frame must not skip the later ones
		local f = list[i]
		if type(f) == "table" and not followHooked[f] and type(f.HookScript) == "function" then
			followHooked[f] = true
			call(f.HookScript, f, "OnDragStop", function()
				if card and card:IsShown() then W.Safe("whatsnew", place, card) end
			end)
		end
	end
	-- (gauntlet #42) the window opening wide, folding or showing moves its box: the card steps aside at once, not at the next second
	local win = ui.win
	if type(win) == "table" and not followHooked[win] and type(win.HookScript) == "function" then
		followHooked[win] = true
		local function again() if card and card:IsShown() then W.Safe("whatsnew", place, card) end end
		call(win.HookScript, win, "OnSizeChanged", again)
		call(win.HookScript, win, "OnShow", function()
			hookFollow()
			again()
		end)
	end
end

local function close()
	local d = db()
	if type(d) == "table" and st.pending then d.newsSeen = st.pending end
	st.pending = nil
	if card then
		if card:IsShown() then card.sheet:Close() else hideNow() end
	end
end

local function buildCard()
	if card then return card end
	local c = CreateFrame("Frame", "WuberNewsCard", UIParent)
	c:SetFrameStrata("FULLSCREEN_DIALOG")
	c:SetSize(K.W, K.MINH)
	c:SetClampedToScreen(true)
	local sc = T.SheetCard(c, K.W, K.MINH, "")
	sc:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
	c.sheet = sc
	c.title, c.close = sc.title, sc.close
	c.title:SetWordWrap(true) -- (break test) a long title wraps (never "..."); layout grows the card to hold it
	c.text = T.Para(sc.body, "sub", "white", K.W - 2 * K.PAD)
	-- (2.8.0) the small card: the time saved (big, gold) and one news line
	c.saved = T.Para(sc.body, "heading", "gold", K.W - 2 * K.PAD, "bold")
	c.news = T.Para(sc.body, "sub", "white", K.W - 2 * K.PAD)
	-- (the 20 rewrites, W-20) the pop-up is a title and two buttons: [See what's new] opens the list of lines, [Not now] closes it
	-- as seen; in the list the one button is [Got it]. c.got is the main button in both.
	c.got = sc:MainButton(W.L["See what's new"], function() Mod.Expand() end, W.L["Show what changed in this version."])
	c.notNow = sc:Link(W.L["Not now"], close, W.L["Hide this card. You won't see it again."])
	c.linkSlot = sc.card.linkBtn
	T.Press(c.close)
	safeScript(c.close, "OnClick", close)
	T.Tip(c.close, W.L["Close"], W.L["Hide this card. You won't see it again."])
	-- the sheet's own fade-out ends hidden: the frame that carries the name goes with it
	sc:HookScript("OnHide", function() c:Hide() end)
	c:Hide()
	card = c
	return c
end
function Mod.Card() return card or buildCard() end

-- the card as a pop-up (title, [See what's new], [Not now]) or as the list (the lines, [Got it])
local function setMode(c, expanded, e)
	c.expanded = expanded and true or false
	if c.expanded then
		c.text:SetPara(table.concat(e, "\n\n"))
		c.text:Show()
		c.saved:Hide()
		c.news:Hide()
		c.got:SetLabel(W.L["Got it"])
		safeScript(c.got, "OnClick", close)
		T.Tip(c.got, W.L["Got it"], W.L["Hide this card. You won't see it again."])
		if c.linkSlot then c.linkSlot:Hide() end
		c.sheet.card.linkBtn = nil
	else
		c.text:SetPara("")
		c.text:Hide()
		-- (2.8.0) the small card: the time saved, one news line, [Read more] (the whole list) and the x; no "Not now"
		c.saved:SetPara(Mod.SavedLine() or W.L["Your rides will count the time you save."])
		c.saved:Show()
		c.news:SetPara(newsLine(e) or "")
		c.news:Show()
		c.got:SetLabel(W.L["Read more"])
		safeScript(c.got, "OnClick", function() Mod.Expand() end)
		T.Tip(c.got, W.L["Read more"], W.L["Show what changed in this version."])
		if c.linkSlot then c.linkSlot:Hide() end
		c.sheet.card.linkBtn = nil
	end
	if c.sheet.card.layFoot then c.sheet.card.layFoot() end
end

-- [See what's new]: the same card, now with the lines and one button, [Got it]
function Mod.Expand()
	if not (card and card:IsShown() and st.pending) then return false end
	local e = entry(st.pending)
	if not e then return false end
	setMode(card, true, e)
	-- (break test) the longer card no longer fits clear of Wuber's windows: hidden (not seen) until there is room, as the watch does
	if not place(card) then
		hideNow()
		st.noRoom, st.tries = true, 0
		schedule(K.RETRY)
		return false
	end
	return true
end

function Mod.Hide()
	hideNow()
end

-- shows the card for this version (no rules checked: the sweep and tests use it); true when it shows
function Mod.Show(v, expanded)
	v = v or st.pending
	local e = entry(v)
	if not e then return false end
	st.pending = v
	local c = buildCard()
	c.sheet:SetTitle(e.title or W.L["What's new"])
	setMode(c, expanded == true, e)
	if not place(c) then
		hideNow()
		st.noRoom = true
		return false
	end
	st.noRoom = false
	hookFollow()
	if not c:IsShown() then
		c.sheet:Open() -- (first: an Open ends a drop still running, which hides the frame that carries the name)
		c:Show()
	end
	-- (break test) a wrapped title is measured once it is drawn at its width: laid out again a moment later (the watch does
	-- it every K.WATCH s too), so the words always start below its last line
	W.After(0, function() if card and card:IsShown() then W.Safe("whatsnew", place, card) end end)
	return true
end

---------------------------------------------------------------------------
-- When
---------------------------------------------------------------------------

-- while it shows (looks every K.WATCH s, so a moved window and the flight map's price tags are not kept waiting): the phone opened or moved under it: beside the phone again, or hidden (not seen) until there is room
watch = function(token)
	if token ~= st.watch or not (card and card:IsShown()) then return end
	-- (break test) the player boarded a flight while it showed: hidden, not seen; it comes back after landing
	if type(W.OnTaxi) == "function" and W.OnTaxi() == true then
		hideNow()
		st.tries = 0
		if st.pending then schedule(K.RETRY) end
		return
	end
	if not place(card) then
		hideNow()
		st.noRoom, st.tries = true, 0
		if st.pending then schedule(K.RETRY) end
		return
	end
	W.After(K.WATCH, function() watch(token) end)
end

local function try()
	st.waiting = false
	if not st.pending then return end
	if card and card:IsShown() then return end
	if blocked() then
		-- held back (a long ride or crew job): keep looking, more slowly after K.TRIES, so the card still shows when the hold ends
		st.tries = st.tries + 1
		schedule(st.tries < K.TRIES and K.RETRY or K.SLOW)
		return
	end
	st.shown = Mod.Show(st.pending)
	if st.shown then
		st.watch = (st.watch or 0) + 1
		local token = st.watch
		W.After(K.WATCH, function() watch(token) end)
	elseif st.noRoom then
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

-- the game closes it (combat, a ride): hidden, not seen; it comes back when the rules allow
local function gameHid()
	if card and card:IsShown() then
		hideNow()
		st.tries = 0
		if st.pending then schedule(K.RETRY) end
	end
end
W.On("PLAYER_REGEN_DISABLED", gameHid)
-- a cinematic closes it too (UI.GameClosed): not seen, and it comes back when the rules allow
W.Listen("MAYOPEN_CLOSED", function(reason) if reason == "cinematic" then gameHid() end end)
W.On("PLAYER_CONTROL_LOST", function() if type(W.OnTaxi) == "function" and W.OnTaxi() == true then gameHid() end end)
W.Listen("RIDE", function() if card and card:IsShown() and rideActive() then gameHid() end end)

---------------------------------------------------------------------------
-- (2.9.1) The WUBER HOUR card: a pop-up for a player who can drive, at 4:15pm realm time
---------------------------------------------------------------------------
-- The same pop-up as the update card (a T.SheetCard on UIParent, placed by placeBeside, waiting by UI.MayOpen), so it
-- shows with the Wuber window closed. Title "WUBER HOUR at 4:20", one line, [Join today] (DR.WuberHourJoinToday),
-- [Not today] (DR.WuberHourSkipToday) and the small link [Every day] (DR.WuberHourSetAuto(true)); the x counts as
-- Not today. Who: a Warlock (W.IsWarlock: never a Mage), not a helper, not in raid mode, "every day" off, not answered
-- today (Char wuberHourJoinDay / wuberHourSkipDay = W.RealmDay()). When: W.WuberHourWindow() "pre" (16:15) or, first seen
-- late, "active" (up to 17:19). It waits for combat, a cinematic, a loading screen, an instance or battleground, the map,
-- a ride, a flight, summoning, another Wuber card and the Drive console's own WUBER HOUR card (never both at once: while
-- this one shows, D.ShowWuberHourCard says no). Shown once a realm day (Char wuberHourPopDay); a card the game hid
-- (combat, a ride, a flight) comes back. Joining never opens the window or goes Open: at 4:20 the nudge does the rest.
-- Reduce motion: T.SheetCard opens it still (a fade, no rise).
local HK = { W = 300, PAD = 16, MINH = 150, POLL = 5, LINK_H = 24 }
local hst = { live = false, ticker = nil }
local hcard

local function hourChar()
	local ch = type(W.Char) == "function" and call(W.Char) or nil
	return type(ch) == "table" and ch or nil
end

local function hourDay()
	return type(W.RealmDay) == "function" and call(W.RealmDay) or nil
end

-- HourShown(): the WUBER HOUR pop-up is on screen
function Mod.HourShown()
	return hcard ~= nil and hcard:IsShown() == true
end

-- HourWanted() -> true, or false and why: "time", "class", "helper", "raid", "auto", "answered", "shown"
function Mod.HourWanted()
	local win = type(W.WuberHourWindow) == "function" and call(W.WuberHourWindow) or nil
	if win ~= "pre" and win ~= "active" then return false, "time" end
	if not (type(W.IsWarlock) == "function" and call(W.IsWarlock) == true) then return false, "class" end
	local DR = W.Drive
	if type(DR) == "table" then
		if type(DR.Role) == "function" and call(DR.Role) == "helper" then return false, "helper" end
		if type(DR.Mode) == "function" and call(DR.Mode) == "raid" then return false, "raid" end
	end
	local ch = hourChar()
	if not ch then return false, "char" end
	if ch.wuberHourAuto == true then return false, "auto" end
	local day = hourDay()
	if day ~= nil and (ch.wuberHourJoinDay == day or ch.wuberHourSkipDay == day) then return false, "answered" end
	if day ~= nil and ch.wuberHourPopDay == day and not hst.live then return false, "shown" end
	return true
end

-- the Drive console is on screen (it draws its own WUBER HOUR card: the player already sees the question there)
local function visibleFrame(f)
	return type(f) == "table" and type(f.IsVisible) == "function" and call(f.IsVisible, f) == true
end
local function consoleCardUp()
	local D = W.Driver
	if type(D) ~= "table" then return false end
	if visibleFrame(D.wuberHourCardFrame) then return true end
	local v = type(D.ui) == "table" and D.ui.console or nil
	return type(v) == "table" and visibleFrame(v.scroll) or false
end

-- the first rule that holds the WUBER HOUR card back, or nil
local function hourBlocked()
	local UI = W.UI
	if type(UI) == "table" and type(UI.MayOpen) == "function" then
		local _, gate = UI.MayOpen("wuberHour")
		if gate then return gate end
	end
	if type(W.InInstance) == "function" and W.InInstance() == true then return "instance" end
	if rideActive() then return "ride" end
	if type(W.OnTaxi) == "function" and W.OnTaxi() == true then return "flight" end
	local DR = W.Drive
	if type(DR) == "table" and type(DR.Busy) == "function" and DR.Busy() == true then return "summoning" end
	if type(W.incoming) == "table" and #W.incoming > 0 then return "summoning" end
	if consoleCardUp() then return "console" end
	return nil
end
function Mod.HourBlock() return hourBlocked() end

-- sizes the card: the title (wraps in a long language), the line, the Every day link, the foot (Join today, Not today)
local function hourLayout(c)
	local top = K.TOP
	local n = tonumber((call(c.title.GetNumLines, c.title))) or 1
	if n > 1 then top = top + (tonumber((call(c.title.GetStringHeight, c.title))) or 0) * (n - 1) / n end
	c.sheet.card.topPad = top
	if c.sheet.card.layFoot then c.sheet.card.layFoot() end
	local lineH = tonumber(c.line.paraH) or c.line:GetHeight() or 0
	local h = math.max(HK.MINH, top + lineH + 8 + HK.LINK_H + 12 + K.FOOT + K.LINK)
	c:SetSize(HK.W, h)
	c.sheet:SetSize(HK.W, h)
	c.sheet:ClearAllPoints()
	c.sheet:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
	c.line:ClearAllPoints()
	c.line:SetPoint("TOPLEFT", c.sheet.body, "TOPLEFT", HK.PAD, 0)
	c.every:ClearAllPoints()
	c.every:SetPoint("TOPLEFT", c.line, "BOTTOMLEFT", -4, -8)
	return HK.W, h
end

local function hourHideNow()
	if not hcard then return end
	hcard.sheet:Close(true)
	hcard:Hide()
end

-- the Drive console shows (or drops) its own card at once
local function consoleRefresh()
	local D = W.Driver
	if type(D) == "table" and type(D.Refresh) == "function" then W.Safe("wuberHour", D.Refresh, true) end
end

-- the player answered (Join today, Not today, Every day, the x): the card goes and never comes back today
local function hourAnswer(fnName, arg)
	local DR = W.Drive
	if type(DR) == "table" and type(DR[fnName]) == "function" then W.Safe("wuberHour", DR[fnName], arg) end
	hst.live = false
	if hcard and hcard:IsShown() then hcard.sheet:Close() end
	consoleRefresh()
end
function Mod.HourJoin() hourAnswer("WuberHourJoinToday") end
function Mod.HourSkip() hourAnswer("WuberHourSkipToday") end
function Mod.HourEveryDay() hourAnswer("WuberHourSetAuto", true) end

local function buildHour()
	if hcard then return hcard end
	local c = CreateFrame("Frame", "WuberHourCard", UIParent)
	c:SetFrameStrata("FULLSCREEN_DIALOG")
	c:SetSize(HK.W, HK.MINH)
	c:SetClampedToScreen(true)
	local sc = T.SheetCard(c, HK.W, HK.MINH, "")
	sc:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
	c.sheet = sc
	c.title, c.close = sc.title, sc.close
	c.title:SetWordWrap(true)
	c.line = T.Para(sc.body, "sub", "white", HK.W - 2 * HK.PAD)
	c.join = sc:MainButton(W.L["Join today"], function() Mod.HourJoin() end)
	c.skip = sc:Link(W.L["Not today"], function() Mod.HourSkip() end)
	c.every = T.Pill(sc.body, W.L["Every day"], "ghost", 110, HK.LINK_H)
	safeScript(c.every, "OnClick", function() Mod.HourEveryDay() end)
	T.Tip(c.every, W.L["Every day"], W.L["Every day"])
	T.Press(c.close)
	safeScript(c.close, "OnClick", function() Mod.HourSkip() end)
	T.Tip(c.close, W.L["Close"], W.L["Not today"])
	sc:HookScript("OnHide", function() c:Hide() end)
	c:Hide()
	hcard = c
	return c
end
function Mod.HourCard() return hcard or buildHour() end

-- shows the WUBER HOUR card (no rules checked: the layout scene and tests use it); true when it shows
function Mod.HourShow()
	local c = buildHour()
	c.sheet:SetTitle(W.L["WUBER HOUR at 4:20"])
	-- (the blank-label lesson) every word is set again on each showing, so a label is never left empty
	c.title:SetTextColor(T.RGB("gold"))
	c.line:SetPara(W.L["67s summons for an hour, and riders see you first."])
	c.join:SetLabel(W.L["Join today"])
	c.skip:SetLabel(W.L["Not today"])
	c.every:SetLabel(W.L["Every day"])
	local w, h = hourLayout(c)
	if not placeBeside(c, w, h) then
		hourHideNow()
		return false
	end
	if not c:IsShown() then
		c.sheet:Open()
		c:SetShown(true)
	end
	W.After(0, function() if hcard and hcard:IsShown() then W.Safe("wuberHour", function() placeBeside(hcard, hourLayout(hcard)) end) end end)
	return true
end

function Mod.HourHide() hourHideNow() end

-- every HK.POLL s: show it when it is wanted and nothing holds it back; while it shows, drop it when it is no longer wanted
local function hourTick()
	local want = Mod.HourWanted()
	if hcard and hcard:IsShown() then
		if not want then
			hst.live = false
			hourHideNow()
			consoleRefresh()
			return
		end
		local w, h = hourLayout(hcard)
		if not placeBeside(hcard, w, h) then hourHideNow() end -- no room now: still live, back when there is
		return
	end
	if not want then
		hst.live = false
		return
	end
	if hourBlocked() then return end
	if Mod.HourShow() then
		hst.live = true
		local ch, day = hourChar(), hourDay()
		if ch and day ~= nil then ch.wuberHourPopDay = day end
		consoleRefresh()
	end
end
Mod.HourTick = hourTick
-- (2.9.1) the realm clock crossed 16:15, 16:20 or 17:20 (W.CheckWuberHour): looked at at once, not at the next poll
W.Listen("WUBER_HOUR_CHANGED", function() W.Safe("wuberHour", hourTick) end)

W.OnLogin(function()
	if hst.ticker then return end
	hst.ticker = W.Every(HK.POLL, hourTick)
end)

-- the game hides it (combat, a cinematic, a flight, a ride): not answered, it comes back when the rules allow
local function hourGameHid()
	if hcard and hcard:IsShown() then hourHideNow() end
end
W.On("PLAYER_REGEN_DISABLED", hourGameHid)
W.On("PLAYER_REGEN_ENABLED", function() if hst.live then W.After(1, hourTick) end end)
W.Listen("MAYOPEN_CLOSED", function(reason) if reason == "cinematic" then hourGameHid() end end)
W.On("PLAYER_CONTROL_LOST", function() if type(W.OnTaxi) == "function" and W.OnTaxi() == true then hourGameHid() end end)
W.Listen("RIDE", function() if hcard and hcard:IsShown() and rideActive() then hourGameHid() end end)
