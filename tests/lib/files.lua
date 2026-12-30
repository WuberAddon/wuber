-- tests/lib/files.lua: where the code of an OLD (Wuber 2.2.1) file lives now.
--
-- The restructure (REFACTOR.md, REFACTOR-MAP.md section 1.1) cuts the 25 old top-level files
-- into modules in folders. Tests that read addon source by file name use this instead of a
-- hard-coded "Net.lua", so they keep testing the same code before, during and after the move:
--   F.sources("Net")  -> { "Net.lua" } today; { "Net/Base.lua", ..., "Net/Provider.lua" } after
--   F.read("Net")     -> the texts of those files, joined with "\n" (nil if none)
--   F.has("Net")      -> the TOC lists that code and every one of its files exists
--   F.expected("UI")  -> the TOC lists at least one file holding that code (present or not)
-- Paths are relative to the Wuber folder, with "/" separators, in TOC order. Only files the
-- TOC lists count: a stray old file left on disk is not "the code".

local F = {}

-- old file (without .lua) -> the module files that hold its code after the move (map 1.1)
F.NEW = {
	Core = { "Core/Base.lua", "Core/Stats.lua", "Core/Runtime.lua", "Core/Perf.lua" },
	Places = { "Core/Words.lua", "Core/Places.lua", "Core/Flights.lua" },
	Net = { "Net/Base.lua", "Net/Channels.lua", "Net/FindLog.lua", "Net/Update.lua", "Net/Community.lua", "Net/Transport.lua", "Net/Beacons.lua", "Net/DriverList.lua", "Net/Requests.lua",
		"Net/Rides.lua", "Net/Favourites.lua", "Net/Discovery.lua", "Net/Outreach.lua", "Net/Heard.lua", "Net/Flights.lua",
		"Net/Inbox.lua", "Net/Provider.lua" },
	Theme = { "Theme/Tokens.lua", "Theme/Anim.lua", "Theme/Widgets.lua", "Theme/Forms.lua", "Theme/Flow.lua" },
	FX = { "FX/Effects.lua", "FX/Moments.lua" },
	UI = { "UI/Kit.lua", "UI/Toasts.lua", "UI/Secure.lua", "UI/Window.lua", "UI/Rider/HomeMap.lua",
		"UI/Rider/Cards.lua", "UI/Rider/ListBar.lua", "UI/Rider/HeardRows.lua", "UI/Rider/ScrollHop.lua", "UI/Rider/Home.lua", "UI/Rider/Confirm.lua", "UI/Rider/Pay.lua", "UI/Rider/Ride.lua",
		"UI/Rider/Done.lua", "UI/Moments.lua", "UI/Coach.lua", "UI/Phone.lua", "UI/Minimap.lua" },
	UI_Trips = { "UI/Rider/Trips.lua" },
	UI_Settings = { "UI/Settings/Rows.lua", "UI/Settings/ThemePicker.lua", "UI/Settings/Find.lua", "UI/Settings/Pages.lua", "UI/Settings/Panel.lua" }, -- (ThemePicker: the page of This window)
	Map = { "UI/Map/Base.lua", "UI/Map/Pins.lua", "UI/Map/Route.lua", "UI/Map/Map.lua" },
	Drive_Core = { "Drive/Core.lua" },
	Drive_Places = { "Drive/Places.lua" },
	Drive_Team = { "Drive/Team.lua" },
	Drive_Queue = { "Drive/Queue.lua" },
	Drive_Chat = { "Drive/Chat.lua" },
	Drive_Trade = { "Drive/Trade.lua" },
	Drive_Service = { "Drive/Service.lua", "Drive/LineTest.lua", "Drive/Ready.lua", "Drive/Raid.lua" },
	Drive_Log = { "Drive/Log.lua" },
	Drive_Button = { "Drive/Cast.lua", "Drive/Plan.lua", "Drive/Button.lua" },
	Drive_Net = { "Drive/Net.lua" },
	Drive_Bell = { "Drive/Bell.lua" },
	Drive_Commands = { "Drive/Commands.lua" },	Driver = { "UI/Driver/State.lua", "UI/Driver/Rows.lua", "UI/Driver/Build.lua", "UI/Driver/Draw.lua",
		"UI/Driver/Raid.lua", "UI/Driver/Console.lua" },
	UI_Drive = { "UI/Driver/Screens.lua", "UI/Driver/Wizard.lua", "UI/Driver/Crew.lua", "UI/Driver/Messages.lua",
		"UI/Driver/Earnings.lua", "UI/Driver/Sheets.lua", "UI/Driver/Mini.lua", "UI/Driver/Decide.lua" },
	Nameplates = { "FX/Nameplates.lua" },
	Commands = { "UI/Commands.lua" },
}

-- files the restructure (and later rounds) add that hold no old file's code
F.ADDED = { "Core/Registry.lua",
	-- 2.6.0: Wuber Eats (loads last; most files are empty until later changes fill them)
	"Eats/Core.lua", "Eats/Switch.lua", "Eats/Probe.lua", "Eats/Items.lua", "Eats/Net.lua", "Eats/Mage.lua", "Eats/Order.lua", "Eats/Handover.lua", "Eats/Track.lua", "Eats/Titles.lua", "Eats/Advert.lua", "UI/Eats/Card.lua", "UI/Eats/Console.lua", "UI/Eats/Shop.lua", "UI/Eats/Handover.lua", "UI/Eats/Tracker.lua", "UI/Eats/Offer.lua",
	-- 2.7.0: Stowaways (loads after Eats)
	"Stow/Core.lua", "Stow/Data.lua", "Stow/Timetable.lua", "Stow/Here.lua", "Stow/List.lua", "Stow/Games.lua", "UI/Stow/Card.lua", "UI/Stow/Stage.lua", "UI/Stow/List.lua",
	-- 2.5.0: localisation (Polestar's approach): the language files and the lookup
	"Locales/deDE.lua", "Locales/esES.lua", "Locales/esMX.lua", "Locales/frFR.lua", "Locales/koKR.lua", "Locales/ptBR.lua", "Locales/ruRU.lua", "Locales/zhCN.lua", "Locales/zhTW.lua",
	"Core/Locale.lua",
	-- 2.7.2: the Streamer Kit's login cover marker
	"UI/StreamMark.lua",
	-- "Can riders see you?": the row under the Drive slot and its check sheet
	"UI/Driver/Reach.lua",
	-- round 8 (Wuber 2.3.0): new modules, no old file's code
	"Core/FlightPaths.lua", "Core/FlightTimes.lua", "Core/Wrapped.lua", "Net/Portal.lua",
	"Net/Bounty.lua", "Net/GroupRoute.lua", "Drive/Danger.lua", "Drive/Kitchen.lua", "Drive/Cut.lua", "UI/Fold.lua",
	"UI/Share.lua", "UI/Rider/WorldMap.lua", "UI/Rider/Booking.lua", "UI/Rider/Wrapped.lua", "UI/Bird.lua",
	-- 2.6.0: the Trophy shelf
	"UI/Rider/Shelf.lua",
	-- 3.0.0: the rider's surprise when the driver gives them the ride
	"UI/Gift.lua",
	"UI/Driver/Demand.lua",
	-- round 9 (fix round, agent D): the customer book
	"Drive/Book.lua", "UI/Driver/Customers.lua",
	-- 2.3.2 (BRIEF15, agent B): the Pioneers' emblem
	"FX/Emblem.lua",
	-- 2.3.2: the bug report
	"UI/Bug.lua",
	-- 3.0.0: the one log, and the text of the bug report made from it
	"Core/Log.lua", "UI/BugText.lua",
	-- 2.3.3: login tips, the sea route arrow
	"UI/TipTexts.lua", "UI/Rider/SeaRoute.lua", "UI/Tips.lua",
	-- 2.4 (part 4): flight map summon price tags
	"UI/FlightPins.lua",
	-- 2.4 (part 6): mid-flight summon offer
	"UI/InFlight.lua",
	-- 2.4 (p2): careful auto-invite gate
	"Drive/Careful.lua",
	-- 2.4 (p7): auto-reply whisper
	"Drive/AutoReply.lua",
	-- 2.4 (decisions round, group Q): payment by mail
	"Drive/Mail.lua",
	-- 2.4 (the decisions round, group R): the greeting and the pay reminder sent by themselves
	"Drive/AutoLines.lua",
	-- 2.4 (p4): driver ranks
	"Drive/Rank.lua",
	-- 2.9.0: GLOW UP, the count and the clocks
	"Drive/Glow.lua",
	-- 2.5: the Group Finder listing (decision draft)
	"Net/GroupFinder.lua",
	-- a crew member's share under a trade, the count of clicks
	"UI/Clickers.lua",
	-- 3.0.0: Find clickers
	"Net/Clickers.lua", "UI/Driver/FindClickers.lua", "UI/Driver/ICanClick.lua",
	-- 3.0.0: far too much gold in a trade
	"UI/Overpay.lua",
	-- local trust notes (step 1): the store, and two files that later steps fill
	"Net/Notes.lua", "Drive/Trust.lua", "UI/Notes.lua",
	-- 2.6.0: the text fit kit's stacks (T.Stack: a title's real height moves what is under it)
	"Theme/Stack.lua",
	-- 2.6.0: the weekly recap card
	"UI/Weekly.lua",
	-- 2.6.0: the busy-zone hint for drivers (riders heard asking, per zone)
	"Net/BusyZones.lua",
	-- 2.6.3: local-only "For you" suggestions (Hearthstone cooldown and quest-zone counts)
	"Net/ForYou.lua",
	-- 2.6.3: local-only "Next stop" heading layer
	"Net/Heading.lua",
	-- 2.6.5: the channel slot plan and the LIVE channel's scale guard
	"Net/ChannelSlots.lua", "Net/ChannelScale.lua",
	-- 2.9.9: the stops, a second way to meet beside the first channel names
	"Net/ChannelSpread.lua",
	-- 2.6.5: the Helper file's channel news for this world
	"Net/HelperChannels.lua",
	-- 2.6.5: free chat channel slots and the one-time tip
	"Net/Slots.lua",
	-- 2.7.0: flight map filler (which flight paths a character has; the page follows)
	"Core/FlightKnown.lua", "Net/Explore.lua", "UI/Rider/FlightMap.lua",
	-- 2.6.1: Scroll of Liminal Passage anti-abuse protection
	"Drive/ScrollHop.lua",
	-- 2.6.3: Lead whisper-back notes and relayed public-request reply
	"Drive/Leads.lua",
	-- 2.6.4: the rings build (all behind W.RINGS_ON, off)
	"Net/Rings.lua", "Net/RingBudget.lua", "Net/RingGuard.lua", "Net/RingRider.lua", "Net/RingTurn.lua", "Net/RingList.lua", "Net/RingTrust.lua",
	-- 3.0.0: the mark that the new pictures came with this start of the game
	"Theme/Pictures.lua",	-- 2.9.6: how much of another player's count is shown
	"Net/Counts.lua",
	-- 3.0.0: the driver's half of the call
	"Net/Call.lua",
	-- 2.9.6: the VIG mark's proof, and what a rider makes of other players' marks
	"Core/Proof.lua", "Net/Vig.lua",
	-- 3.0.0: the Pioneer Drivers with their numbers
	"Core/PioneerList.lua",
	-- living themes
	"Theme/Skins/Registry.lua", "Theme/Skins/ArcanePlasma.lua", "Theme/Skins/FelFire.lua",
	"Theme/Skins/LiquidGold.lua", "Theme/Skins/Molten.lua", "Theme/Skins/Frost.lua",
	"Theme/Skins/Shadow.lua", "Theme/Skins/DaylightDeluxe.lua", "Theme/Skins/MidnightNeon.lua",
	"Theme/Skins/ColorblindSafe.lua", "FX/Living/Motion.lua", "FX/Living/Particles.lua",
	"UI/QuickSetup.lua", "UI/Settings/ThemePicker.lua" }

local H -- set by F.init (the harness: H.tocFiles, H.ADDONS, H.exists)

function F.init(harness)
	H = harness
	return F
end

local function norm(old) return (tostring(old):gsub("%.lua$", "")) end

function F.dir() return H.ADDONS.Wuber end

-- old -> the TOC files holding its code, in TOC order (relative, "/" paths)
function F.sources(old)
	old = norm(old)
	local want = { [old .. ".lua"] = true }
	for _, p in ipairs(F.NEW[old] or {}) do want[p] = true end
	local out = {}
	for _, file in ipairs(H.tocFiles("Wuber") or {}) do
		if want[file] then out[#out + 1] = file end
	end
	return out
end

-- full paths of F.sources(old)
function F.paths(old)
	local out = {}
	for i, file in ipairs(F.sources(old)) do out[i] = F.dir() .. "/" .. file end
	return out
end

function F.expected(old) return #F.sources(old) > 0 end

function F.has(old)
	local src = F.sources(old)
	if #src == 0 then return false end
	for _, file in ipairs(src) do
		if not H.exists(F.dir() .. "/" .. file) then return false end
	end
	return true
end

function F.read(old)
	local parts = {}
	for _, path in ipairs(F.paths(old)) do
		local f = io.open(path, "rb")
		if not f then return nil end
		parts[#parts + 1] = f:read("*a")
		f:close()
	end
	if #parts == 0 then return nil end
	return table.concat(parts, "\n")
end

return F
