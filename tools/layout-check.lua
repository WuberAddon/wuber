-- tools/layout-check.lua: the layout checker. Deterministic, no AI, no pictures.
-- Runs Wuber Lab's photo tour in the fake game (the same screens and demo data as the in-game tour, through
-- tools/preview's real font metrics) at several game windows and Wuber sizes, and at every shot walks the
-- drawn Wuber regions (shown, alpha > 0, on its window) and fails on:
--   cut       a FontString cut short ("..." / IsTruncated), or laid out before its font loaded (drawn cut)
--   overlap   two texts on top of each other
--   under     a text partly under an opaque pill, cue, bar or card drawn above it (a row half under the tab bar)
--   boxes     a pill, card or bar half over another (neither inside the other)
--   clipped   a text partly cut by its scroll view
--   outside   a control or box past the card, pill or window that holds it, a text past its window, and in a declared screen anything past
--             the screen's own frame, a button cut off at the side of its scroll view or with no size (tests/layout/inside.lua);  parent,
--             missing, reach: a declared screen that is not where players see it, does not show the words it must, or has a button that
--             no scrolling reaches (tests/gallery/stage.lua)
--   spill: a text running out of the card or pill it sits in
--   offscreen a text, control or box off the screen;  tooltip: Wuber's tooltip off the screen
--   type      a text drawn at a size that is not one of T.SCALE's seven, or in a font file that is not one of T.FONTS
--             (tests/layout/type.lua; design round 3)
--   emptycue  a "Scroll for ..." / "more below" cue under an empty view (the rows it points at never drew)
--   words     the word rule (tests/layout/words.lua): a picture showing more words than its kind's budget (Card 12,
--             Action 40, Working 70 folded / 120 unfolded, Reading 150, floating big button 40); one hit a shot
--   chrome    (design 2) page content in the place of the header's buttons (the fold button, the cog, the x) or of
--             the tab bar, whatever is drawn on top (a box that holds a whole button is what it lies on: fine)
-- Intended overlaps are allowed in tests/layout/allow.lua, each with a reason.
--
--   lua tools/layout-check.lua                    every shot, 3 windows x 3 sizes (9 runs, 4 at a time)
--   lua tools/layout-check.lua --quick            2 runs: 2662x2089 at 1 and 1920x1080 at 2.2
--   lua tools/layout-check.lua --screen trips     only shots whose id starts with "trips" (an id, a prefix,
--                                                 or several: --screen trips,earnings; side:driver = a side)
--   lua tools/layout-check.lua --files Wuber/UI/Rider/Trips.lua ...   the shots those files draw (all if unsure)
--   lua tools/layout-check.lua --stretch 15       the same sweep with every text 15% wider (30: German runs about 30% longer):
--                                                 the problems listed by screen, a count per screen, a total (tools only; the
--                                                 normal run is unchanged without the flag)
--   lua tools/layout-check.lua --locale deDE       (localisation) the same sweep on a client in that language (its Wuber/Locales file)
--   lua tools/layout-check.lua --locales all|ruRU,deDE   (language simulation) one run per language (1920x1080@1, every shot, folded and unfolded),
--                                                 the fake game's font model of that language (tests/lib/locale_fonts.lua); with --screen only those shots
--   lua tools/layout-check.lua --no-languages     a full run without its "languages" pass (see below)
--   lua tools/layout-check.lua --languages-only   (text fit gate) only the "languages" pass of a full run: no English runs, no Daylight, no routes;
--                                                 with --locales <list>, runs only those languages with the same screen scope (FULL_LOCALES vs LANG_SCREENS)
--                                                 (tools/pr-checks.sh runs it when Wuber/Theme, Wuber/UI or Wuber/Locales changed)
--   --no-margin                                   the languages pass without its margin (below); --fit-known <file>|none another known list, or none
--   lua tools/layout-check.lua --text-rule flat   the first draft's flat "+6% at 12 px and under" instead of the measured ratios (a proof only: it over-flags)
--   lua tools/layout-check.lua --probe tests/fixtures/probe/<fixture>.lua   strings the probe measured in their box are cut or not as the game answered
--                                                 (tests/lib/probe_learn.lua); the others stay on the metric and the run says "N of M current strings unmeasured"
--   lua tools/layout-check.lua --comfort          the small and large end of the window size slider: 0.65, 0.8 and 1.15 on two game windows (6 runs)
--   lua tools/layout-check.lua --sizes            (2.9.0, any size) the size sweep: every size a player can pick. Every shot at the seven window sizes
--                                                 0.6 0.75 0.85 1 1.15 1.3 1.6 on 1920x1080 at the game's UI scale 0.71 (1082 units high: every size fits
--                                                 there, and a screen pixel is a unit, so the smallest sizes draw the smallest letters), "named": the size
--                                                 card's Small (0.8) on 1366x768 and Large (1.25) on 2560x1440 at UI scale 0.53 (or one of them:
--                                                 "named-small", "named-large"), and "drive": the driving
--                                                 window's Small (0.8) and Large (1.25) on the shots that show it (11 runs; no Daylight, routes or languages)
--   lua tools/layout-check.lua --sizes 0.6,named,drive   only those parts of it (the hosted checks split it across their layout jobs)
--   lua tools/layout-check.lua --config 1920x1080@1.5 --sizes 0.85   that part next to the runs named with --config (one hosted job runs both at once)
--   lua tools/layout-check.lua --sizes [list] --languages-only [--locales ...]   the languages pass at those window sizes instead of 1920x1080@1: each
--                                                 language's usual screens (every shot on ruRU, deDE and zhCN) at each size, WITHOUT the margin (the
--                                                 words as wide as that size draws them) and judged by the same known list; "now fits" is not judged,
--                                                 nor which row lies across the top or bottom edge of a list that scrolls (run.lua, allowed()).
--                                                 With --few-screens every language walks only the usual screens (ruRU, deDE and zhCN too)
--   --themes all|fel,frost  --looks all|<ids>     (the gallery) the same shots once in every theme and look named (tests/gallery/wear.lua)
--   --pictures <folder>                           (the gallery) also write a drawing list of every shot there, and pictures.tsv, the list of
--                                                 them with their problems; tools/gallery.py makes the pictures and the page. --report <folder>: only that list. --axes: the themes, looks,
--                                                 languages and sizes there are, one a line
--   Declared screens (tests/gallery/README.md): tests/gallery/screens/<id>.lua, one file a screen, are shots "<id>.<state>" of every run above;
--                                                 --files knows them by the files they name; --screen trips. = the declared screen trips only
--   lua tools/layout-check.lua --selftest         the checker's own rules on small made-up screens (seconds)
--   lua tools/layout-check.lua --regress          the regression cases (tests/layout/regress.lua): old code from
--                                                 git must fail with its known problem, today's must pass.
--                                                 The old trees stay cached in %TEMP%/wuber-layout-old (one per
--                                                 commit); --regress --clean deletes that folder (and runs nothing)
--   Group C (job 211): two more checks, ON by default in the full run:
--   covered   (tests/layout/topmost.lua) a drawn, mouse-enabled Wuber button with, at its centre or near an edge, another mouse-taking visible frame drawn
--             above it (higher strata or level; any addon or the game): a click would go there. Reuses tests/lib/topmost.lua.
--   daylight  (tests/layout/daylight.lua) one extra run, 1920x1080 at 1, with the fake Daylight UI pack (tests/lib/fakes_daylight.lua)
--             over the flight map and the in-flight card; its shots are "daylight/..." and its problems are counted as daylight=
--   --no-topmost, --no-daylight, --daylight-only (just that run)
--   The Daylight sweep (opt-in, for a human or a job looking for what Daylight UI does to every screen): set WUBER_LAYOUT_DAYLIGHT=1 and every run
--   (any --config, --locale, --screen) has the fake pack on: its flight-map skin, its party frames and its flight bar; =banners also shows its four
--   text banners at the top centre (error line, zone title, reputation line, level-up line: tests/lib/fakes_daylight.lua M.banners, worst case
--   all at once). Any top-level Wuber frame drawn over a shown Daylight frame is a "daylight" problem (tests/layout/daylight.lua D.overlapTop).
--   Not part of the gate: a Wuber card over the game's own error and zone-title spots is the same with or without Daylight.
--   languages (language simulation): a full run also runs the nine languages (deDE frFR esES esMX ptBR ruRU koKR zhCN zhTW) at 1920x1080@1: every
--             shot on ruRU, deDE and zhCN, and the screens the Lab's language round covers (home_search, console_open, crew, wizard_notlock,
--             messages, messages_edit) on the other six, each with the language's own font model, glyph coverage and strings. Their problems print as
--             "<locale>:<shot>" and are counted as languages= (a failing kind like the others, tofu included); allow.lua entries for them
--             carry locale = "xxYY". Off with --no-languages; --locales all runs every shot on every language.
--             (text fit gate) Each language runs with a margin: every text 8% wider on deDE frFR esES esMX ptBR (Inter, the real font) and 15%
--             wider on ruRU koKR zhCN zhTW (stand-in fonts): FitKnown.STRETCH above. Its problems are judged by the known list
--             tests/locale/fit_known.lua (keyed by language, shot, the label's source line and kind): a listed problem is reported as known
--             and does not fail; a listed line that no longer fails FAILS the run ("now fits: take it off the list"), so the list only shrinks.
--             A listed line whose source line number moved still counts and prints "fit_known: line moved" with the key to write instead.
--             "Now fits" is judged only on an unfiltered pass (not with --screen or --files: such a tour starts elsewhere and reaches other states).
-- The last line of a full run: "GAUNTLET layout result=<pass|fail|error> shots= problems= known= covered= daylight= routes="
-- --words prints a line for EVERY shot, over or not: "WORDS shot N budget M kind" (N = the most words at any size)
-- --routes-only / --no-routes: only the route walks (tests/layout/routes.lua: real moves between pages, one page shown, head visible,
-- back chevron uncovered, the normal kinds after every step; problems "route |"), or none; on in a full run (not with --screen/--files)
-- --deal N: each run is cut into N shares that run side by side as processes of their own (--jobs of them at once), so that one run uses
-- more than one core: the Lab's tour is never cut (share 1 has all of it), the declared screens are dealt (tests/layout/run.lua Run.deal).
-- The answers are joined before anything is judged, and the run is only "could not run" unless every share came back, all dealt the same
-- list, and together they took every declared shot once ("layout-check: dealt: ..." says how many). Not with --themes.
-- --shares A-B (with --deal N): only those shares, the rest is another runner's; --deal-record <file> writes what they took, and
-- tools/ci-layout-join.py proves that the runners together had the whole walk. For English walks only: the known lines of a language are
-- judged over a whole walk.
-- --shots <file>: also write every shot that was judged there, one a line ("<run> <shot>", sorted): two ways to run it can be compared.
-- More: --config 1920x1080@1.5 (one run, repeatable; 1920x1080@1.15,ui0.71 = Wuber size 1.15 at the game's UI scale 0.71), --jobs N (default 4 at once), --wuber <dir> (another copy of the addon),
-- --lab <dir>, --list (the shot ids), --known (also print the known problems), --all (also the allowed ones), --verbose.
-- Known problems (tests/layout/allow.lua, known = ...) are real but reported and not fixed yet: they never fail.
-- Exit: 0 clean, 1 layout failures (one line each: screen | scale | window | frame | problem), 2 could not run:
-- a Lua error in the fake game, the checker threw, the tour did not finish or skipped a wanted screen (other than
-- "doesn't unfold here"), no shot at all. Those are always printed (stderr); the last line is "result <exit>".
-- (text fit gate) the languages pass judged against its known list, tests/locale/fit_known.lua. loadfile(this file)("--fit-lib")
-- returns only this table (tests/locale/fit_gate_test.lua tests it). A key is "<shot> | <the label's source line> | <kind>", the source
-- line being the problem's frame name without its words and with a row's number as # ("Confirm.lua:247(Tokens.lua) headline"); a
-- problem named only by its words (kinds tofu and type) keeps them.
local FitKnown = {}
-- the margin of the languages pass: every text measured this many percent wider (the Latin languages draw in the real Inter, the others
-- in stand-in fonts: tests/lib/locale_fonts.lua)
FitKnown.STRETCH = { deDE = 8, frFR = 8, esES = 8, esMX = 8, ptBR = 8, ruRU = 15, koKR = 15, zhCN = 15, zhTW = 15 }
FitKnown.NOW_FITS = "now fits: take it off the list"
function FitKnown.where(what)
	local w = tostring(what or ""):gsub('%s*".*$', ""):gsub("%.%d+", ".#")
	-- (a problem named only by its words, as "tofu" and "type" are, keeps its words: it has no source line)
	if w == "" then return tostring(what or "") end
	return w
end
function FitKnown.key(shot, what, kind) return tostring(shot) .. " | " .. FitKnown.where(what) .. " | " .. tostring(kind) end
local function looseKey(k) return (k:gsub(":%d+", ":#")) end
-- J = FitKnown.judge(list), list = { [locale] = { [key] = why } } (fit_known.lua's sweep table):
--   J.match(locale, shot, what, kind) -> why (the problem is known; marks its line seen) or nil; a second result is the key it has now
--                                        when only the source line's number moved (the line still counts; its key should be updated)
--   J.stale(ran, wanted)              -> { { locale, key, why } }: lines of a language that ran (ran[locale] true) never seen: they now pass.
--                                        wanted(shot) (optional) limits it to the shots that ran (--screen)
function FitKnown.judge(list)
	local J, seen, loose = {}, {}, {}
	for loc, keys in pairs(list or {}) do
		loose[loc] = {}
		for k in pairs(keys) do loose[loc][looseKey(k)] = k end
	end
	function J.match(loc, shot, what, kind)
		local keys = list and list[loc]
		if type(keys) ~= "table" then return nil end
		local k = FitKnown.key(shot, what, kind)
		if keys[k] then seen[loc .. "\1" .. k] = true return keys[k] end
		local lk = loose[loc][looseKey(k)]
		if lk then seen[loc .. "\1" .. lk] = true return keys[lk], k end
		return nil
	end
	function J.stale(ran, wanted)
		local out = {}
		for loc, keys in pairs(list or {}) do
			if ran[loc] then
				for k, why in pairs(keys) do
					if not seen[loc .. "\1" .. k] and (not wanted or wanted(k:match("^(.-) |") or k)) then out[#out + 1] = { locale = loc, key = k, why = why } end
				end
			end
		end
		table.sort(out, function(a, b) return a.locale .. a.key < b.locale .. b.key end)
		return out
	end
	return J
end
if (...) == "--fit-lib" then return FitKnown end

local SCRIPT = (arg and arg[0] or "tools/layout-check.lua"):gsub("\\", "/")
-- the checkout: the folder above tools/ (run from the root, from tools/ itself, or by a full path)
local root
do
	local dir = SCRIPT:match("^(.*)/[^/]*$") or "."
	if dir == "tools" then root = "."
	elseif dir:match("/tools$") then root = dir:sub(1, -7)
	else root = dir .. "/.." end
end
local LUA = arg and arg[-1] or "lua5.1"
local NOW_FITS_WARN = os.getenv("WUBER_NOW_FITS_WARN") == "1"
local args = {}
for i = 1, #arg do args[i] = arg[i] end
package.path = root .. "/tests/?.lua;" .. package.path

local function die(msg)
	io.stderr:write("layout-check: " .. tostring(msg) .. "\n")
	io.stderr:write("layout-check: result 2 (could not run)\n")
	os.exit(2)
end

-- the whole script runs under xpcall: any Lua error of the checker's own is exit 2 (could not run)
local function main()

---------------------------------------------------------------------------
-- What to run
---------------------------------------------------------------------------

-- game windows (pixels) and the game's own UI scale there (UIParent's effective scale: the author's game drew
-- 2.0 pixels per unit at 2662x2089 on 19 Nov; 1.0 = the plain case); Wuber's own sizes: the phone's window
-- size (W.db.scale, Wuber caps it at 2 and at what fits) and the big button's (DR.SetScale, up to 2.2)
-- (language simulation) the languages pass of a full run
local ALL_LOCALES = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
local FULL_LOCALES = { ruRU = true, deDE = true, zhCN = true } -- every shot; the others only the screens of the Lab's language round
local LANG_SCREENS = "home_search,console_open,crew,wizard_notlock,welcome_notlock,messages,messages_edit"
local LANG_CFG = "1920x1080@1"
local WINDOWS = { { 2662, 2089, 0.7353 }, { 1920, 1080, 1.0 }, { 3840, 2160, 1.0 } }
local SCALES = { 1, 1.5, 2.2 }
-- (2.9.0, any size) the size sweep (--sizes): the Window size slider goes from 0.6 to 1.6 and the size card picks 0.8, 1 or 1.25; the
-- driving window has its own Small 0.8 and Large 1.25 (UI.DRIVE_SIZES) on top of the big button's size
local SIZE_STEPS = { "0.6", "0.75", "0.85", "1", "1.15", "1.3", "1.6" }
local SIZE_WINDOW = "1920x1080@%s,ui0.71"
local SIZE_NAMED = { "1366x768@0.8", "2560x1440@1.25,ui0.53" }
local SIZE_DRIVE = { "1920x1080@1,ui0.71,drive0.8", "1920x1080@1,ui0.71,drive1.25" }
local DRIVE_SCREENS = "float_,chat_float,login_,mini_sg_,button_,console_,settings_drive_size"
local QUICK = { "2662x2089@1", "1920x1080@2.2" }

-- which shots a Wuber file draws (a Lua pattern on the path -> shot id prefixes; side:<x> = the lab's side).
-- Unknown files (Core, Theme, Kit, Window, Fold...) map to every shot.
local FILE_SCREENS = {
	{ "UI/Rider/Home", { "home", "chat_home" } }, { "UI/Rider/HomeMap", { "home", "worldmap" } },
	{ "UI/Rider/Cards", { "home", "confirm" } }, { "UI/Rider/Booking", { "confirm", "finding" } }, { "UI/Rider/Confirm", { "confirm", "home", "where" } },
	{ "UI/Rider/Ride", { "portal", "tracker", "pay", "stranger", "finding" } },
	{ "UI/Rider/Pay", { "pay", "stranger" } }, { "UI/Rider/Done", { "done_" } },
	{ "UI/Rider/Trips", { "trips" } }, { "UI/Rider/Wrapped", { "wrapped" } }, { "UI/Rider/WorldMap", { "worldmap" } }, { "UI/Rider/SeaRoute", { "worldmap" } }, { "UI/Tips", { "tipcard" } },
	{ "UI/Minimap", { "minimap_hover" } },
	{ "UI/Map/", { "worldmap", "home" } },
	{ "UI/Driver/Earnings", { "earnings", "shift" } }, { "UI/Driver/Customers", { "customers", "note" } },
	{ "UI/Driver/Crew", { "crew" } }, { "UI/Driver/Demand", { "demand", "pvp" } },
	{ "UI/Driver/Raid", { "raid", "float_raid" } }, { "UI/Driver/Messages", { "messages" } },
	{ "UI/Driver/Mini", { "float_", "chat_float", "login_", "mini_sg_" } },
	{ "Drive/Button", { "float_", "button_", "console_", "chat_float", "login_" } },
	{ "Drive/Cast", { "float_", "button_", "chat_float" } }, { "Drive/Plan", { "float_", "button_", "console_" } },
	{ "UI/Driver/", { "side:driver", "login_" } }, { "Drive/", { "side:driver" } },
	{ "UI/Settings/", { "side:settings" } }, { "UI/Bug", { "bug_window", "settings_bug", "help_bug" } },
	{ "UI/Bird", { "bird" } }, { "UI/Coach", { "side:rider", "side:driver" } },
}

local function idList(v, flag)
	local out = {}
	for x in (v or ""):gmatch("[^,%s]+") do
		if not x:find("^[%w_]+$") then die(flag .. " all|<id>,<id>") end
		out[#out + 1] = x
	end
	if #out == 0 then die(flag .. " all|<id>,<id>") end
	return out
end
local opt = { configs = {}, files = nil, screens = nil }
do
	local i = 1
	while args[i] do
		local a = args[i]
		if a == "--quick" then opt.quick = true
		elseif a == "--screen" then opt.screens = opt.screens or {} for s in (args[i + 1] or ""):gmatch("[^,%s]+") do opt.screens[#opt.screens + 1] = s end i = i + 1
		elseif a == "--files" then
			opt.files = opt.files or {}
			while args[i + 1] and not args[i + 1]:match("^%-%-") do opt.files[#opt.files + 1] = args[i + 1] i = i + 1 end
		elseif a == "--config" then opt.configs[#opt.configs + 1] = args[i + 1] i = i + 1
		elseif a == "--comfort" then -- (#306) the small and large end of the window size slider (60% to 160%)
			for _, win in ipairs({ "1920x1080", "2662x2089" }) do
				for _, sc in ipairs({ "0.65", "0.8", "1.15" }) do opt.configs[#opt.configs + 1] = win .. "@" .. sc end
			end
		elseif a == "--sizes" then -- (2.9.0, any size) the size sweep, or the parts of it named (0.6,1.3,named,drive)
			opt.sizes = { steps = {}, named = {}, drive = false }
			local v = args[i + 1]
			if v and not v:match("^%-%-") then
				i = i + 1
				for part in v:gmatch("[^,%s]+") do
					if part == "named" then opt.sizes.named = { true, true }
					elseif part == "named-small" then opt.sizes.named[1] = true
					elseif part == "named-large" then opt.sizes.named[2] = true
					elseif part == "drive" then opt.sizes.drive = true
					else
						local known = false
						for _, s in ipairs(SIZE_STEPS) do if tonumber(s) == tonumber(part) then opt.sizes.steps[#opt.sizes.steps + 1] = s known = true end end
						if not known then die("--sizes [" .. table.concat(SIZE_STEPS, ",") .. ",named,named-small,named-large,drive] (" .. part .. ")") end
					end
				end
			else
				for _, s in ipairs(SIZE_STEPS) do opt.sizes.steps[#opt.sizes.steps + 1] = s end
				opt.sizes.named, opt.sizes.drive = { true, true }, true
			end
		elseif a == "--few-screens" then opt.fewScreens = true -- (2.9.0, any size) the languages pass: the usual screens for every language
		elseif a == "--size-lang" then opt.sizeLangChild = true -- (a child of --sizes --languages-only: tests/layout/run.lua Run.sizeLang)
		elseif a == "--stretch" then opt.stretch = tonumber(args[i + 1]) i = i + 1
			if not opt.stretch or opt.stretch <= 0 then die("--stretch N (percent wider, e.g. 15 or 30)") end
		elseif a == "--locale" then opt.locale = args[i + 1] i = i + 1 -- (localisation) the client's language, e.g. deDE
			if not (opt.locale or ""):match("^%a%a%u%u$") then die("--locale xxYY (deDE, ruRU, zhCN ...)") end
		elseif a == "--locales" then -- (language simulation) --locales all | deDE,ruRU
			opt.locales = {}
			local v = args[i + 1] or ""
			i = i + 1
			if v == "all" then for _, l in ipairs(ALL_LOCALES) do opt.locales[#opt.locales + 1] = l end
			else
				for l in v:gmatch("[^,%s]+") do
					if not l:match("^%a%a%u%u$") then die("--locales all|xxYY,xxYY (deDE, ruRU, zhCN ...)") end
					opt.locales[#opt.locales + 1] = l
				end
			end
			if #opt.locales == 0 then die("--locales all|xxYY,xxYY") end
		elseif a == "--no-languages" then opt.noLanguages = true
		elseif a == "--languages-only" then opt.languagesOnly = true -- (text fit gate) only the languages pass
		elseif a == "--no-margin" then opt.noMargin = true -- (text fit gate) the languages pass at the measured widths
		elseif a == "--fit-known" then opt.fitKnown = args[i + 1] i = i + 1 -- (text fit gate) another known list, or "none"
			if not opt.fitKnown then die("--fit-known <file>|none") end
		elseif a == "--text-rule" then opt.textRule = args[i + 1] i = i + 1
			if opt.textRule ~= "flat" and opt.textRule ~= "measured" then die("--text-rule flat|measured") end
			if opt.textRule == "measured" then opt.textRule = nil end
		elseif a == "--themes" then opt.themes = idList(args[i + 1], a) i = i + 1
		elseif a == "--looks" then opt.looks = idList(args[i + 1], a) i = i + 1
		elseif a == "--pictures" then opt.pictures = (args[i + 1] or ""):gsub("\\", "/") i = i + 1
			if opt.pictures == "" then die("--pictures <folder>") end
		elseif a == "--report" then opt.report = (args[i + 1] or ""):gsub("\\", "/") i = i + 1
			if opt.report == "" then die("--report <folder>") end
		elseif a == "--picture-tag" then opt.pictureTag = args[i + 1] i = i + 1 -- (a child's: its own file names in the shared folder)
		elseif a == "--axes" then opt.axes = true
		elseif a == "--declared" then opt.declared = (args[i + 1] or ""):gsub("\\", "/") i = i + 1 -- another folder of declared screens (its own tests)
			if opt.declared == "" then die("--declared <folder>") end
		elseif a == "--collect-labels" then opt.labelsOut = args[i + 1] i = i + 1
		elseif a == "--probe" then opt.probe = (args[i + 1] or ""):gsub("\\", "/") i = i + 1
		elseif a == "--win-h" then opt.winH = tonumber(args[i + 1]) i = i + 1
			if not opt.winH or opt.winH < 600 then die("--win-h <N> (>= 600)") end
		elseif a == "--child" then opt.child = args[i + 1] i = i + 1
		elseif a == "--jobs" then opt.jobs = tonumber(args[i + 1]) i = i + 1
		elseif a == "--deal" then opt.deal = tonumber(args[i + 1]) i = i + 1
			if not opt.deal or opt.deal < 1 or opt.deal % 1 ~= 0 then die("--deal N (1 or more shares)") end
		elseif a == "--shares" then
			local from, to = tostring(args[i + 1]):match("^(%d+)%-(%d+)$")
			if not from then die("--shares A-B (with --deal N)") end
			opt.shares = { tonumber(from), tonumber(to) }
			i = i + 1
		elseif a == "--deal-record" then opt.dealRecord = args[i + 1] i = i + 1
		elseif a == "--share" then -- (a child's: its share of the run)
			local k, n = tostring(args[i + 1]):match("^(%d+)/(%d+)$")
			k, n = tonumber(k), tonumber(n)
			if not k or k < 1 or k > n then die("--share K/N, K from 1 to N") end
			opt.share = { k = k, n = n }
			i = i + 1
		elseif a == "--shots" then opt.shotsOut = args[i + 1] i = i + 1
			if not opt.shotsOut then die("--shots <file>") end
		elseif a == "--wuber" then opt.wuber = args[i + 1] i = i + 1
		elseif a == "--lab" then opt.lab = args[i + 1] i = i + 1
		elseif a == "--regress" then opt.regress = true
		elseif a == "--selftest" then opt.selftest = true
		elseif a == "--list" then opt.list = true
		elseif a == "--all" then opt.all = true
		elseif a == "--known" then opt.known = true
		elseif a == "--words" then opt.words = true
		elseif a == "--verbose" then opt.verbose = true
		elseif a == "--no-scenes" then opt.noScenes = true
		elseif a == "--no-topmost" then opt.noTopmost = true
		elseif a == "--no-daylight" then opt.noDaylight = true
		elseif a == "--daylight-only" then opt.daylightOnly = true
		elseif a == "--daylight-child" then opt.daylightChild = true
		elseif a == "--routes-only" then opt.routesOnly = true
		elseif a == "--no-routes" then opt.noRoutes = true
		elseif a == "--routes-child" then opt.routesChild = true
		elseif a == "--clean" then opt.clean = true
		elseif a == "--help" or a == "-h" then
			for line in io.lines(SCRIPT) do
				if not line:match("^%-%-") then break end
				print((line:gsub("^%-%- ?", "")))
			end
			os.exit(0)
		else die("unknown argument " .. a .. " (--help)") end
		i = i + 1
	end
end
opt.lab = (opt.lab or os.getenv("WUBER_LAB_DIR") or (root .. "/lab/WuberLab")):gsub("\\", "/")
if not io.open(root .. "/tests/harness.lua", "r") then die("can't find the checkout (no " .. root .. "/tests/harness.lua)") end
-- the hosted checks lean on this check never reading a test file or a text of docs/ (tools/ci-reuse.py)
dofile(root .. "/tests/layout/closed.lua").lock(root)

local function parseConfig(s)
	-- (2.9.0, any size) ",driveN" after the rest: the driving window's own size (W.db.miniScale: 0.8 Small, 1.25 Large)
	local head, drive = tostring(s):match("^(.-),drive([%d.]+)$")
	local w, h, sc, uis = (head or tostring(s)):match("^(%d+)x(%d+)@([%d.]+),?u?i?([%d.]*)$")
	if not w or (head and not tonumber(drive)) then die("--config WxH@scale[,uiN][,driveN], e.g. 1920x1080@1.5, 1920x1080@1.15,ui0.71 or 1920x1080@1,ui0.71,drive0.8 (" .. tostring(s) .. ")") end
	w, h, sc = tonumber(w), tonumber(h), tonumber(sc)
	local ui = 1.0
	for _, win in ipairs(WINDOWS) do if win[1] == w and win[2] == h then ui = win[3] end end
	if tonumber(uis) then ui = tonumber(uis) end -- (job 2885) the game's UI scale given on the command line (1920x1080@1.15,ui0.71)
	return { w = w, h = h, ui = ui, scale = sc, drive = tonumber(drive), id = s }
end

-- the declared screens (tests/gallery/screens), for the two questions asked before any run: which file draws what, and what there is
local declared
local function declaredScreens()
	if not declared then
		local was = arg
		arg = { [0] = root .. "/tests/run.lua" }
		local H = require("harness")
		arg = was
		if opt.wuber then H.ADDONS.Wuber = opt.wuber:gsub("\\", "/") end
		declared = assert(loadfile(root .. "/tests/gallery/declared.lua"))(H, root)
		if opt.declared then declared.use(opt.declared) end
		if #declared.list() == 0 and #declared.problems > 0 then die("declared screen " .. table.concat(declared.problems, "; ")) end
	end
	return declared
end

-- the screens a list of changed files draws: a list of selectors, or nil = every shot
local function screensForFiles(files)
	local sel, any, all = {}, false, false
	for _, f in ipairs(files) do
		local p = f:gsub("\\", "/")
		local rel = p:match("Wuber/(.*)$")
		if rel and p:match("%.lua$") or (rel and (p:match("%.toc$") or p:match("%.xml$"))) then
			any = true
			local hit = false
			-- (a declaration adds its screen; it narrows the rest only for a file that is that screen's alone)
			local ids, own = declaredScreens().forFile(rel)
			for _, id in ipairs(ids) do sel[#sel + 1] = id end
			hit = own
			for _, m in ipairs(FILE_SCREENS) do
				if rel:find(m[1], 1, true) == 1 then
					for _, s in ipairs(m[2]) do sel[#sel + 1] = s end
					hit = true
					break
				end
			end
			if not hit then all = true end
		elseif rel then
			any = true -- a Media file: what draws it is not known
			all = true
		elseif p:match("tests/gallery/screens/[%w_]+%.lua$") then -- a declaration: its own screen
			any = true
			sel[#sel + 1] = p:match("([%w_]+)%.lua$") .. "."
		end
	end
	if not any then return false end
	if all then return nil end
	return sel
end

---------------------------------------------------------------------------
-- One run (a window and a size): the tour, then the late-font scenes
---------------------------------------------------------------------------

local function runChild(cfgText)
	local cfg = parseConfig(cfgText)
	if opt.winH then cfg.winH = opt.winH end
	arg = { [0] = root .. "/tests/run.lua" }
	local H = require("harness")
	if opt.wuber then H.ADDONS.Wuber = opt.wuber:gsub("\\", "/") end
	H.lowFares = true -- (3.0.1: the tour's made-up drivers ask less than 1g, as in tests/lib/low_fares.lua: their pages are what is looked at)
	if not H.exists(opt.lab .. "/Photo.lua") then die("Wuber Lab's Photo.lua not found at " .. opt.lab .. " (WUBER_LAB_DIR)") end
	H.ADDONS.WuberLab = opt.lab
	local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
	-- (group C) the covered kind: E.check also lists the buttons covered at their centre
	if not opt.noTopmost then dofile(root .. "/tests/layout/topmost.lua").wrap(H, E) end
	if opt.daylightChild then return assert(loadfile(root .. "/tests/layout/daylight.lua"))(H, E, root).config(cfg, {}) end
	local Run = assert(loadfile(root .. "/tests/layout/run.lua"))(H, E, root)
	if opt.declared then Run.Declared.use(opt.declared) end
	local res = Run.config(cfg, { screens = opt.screens, scenes = not opt.noScenes, verbose = opt.verbose, stretch = opt.stretch, locale = opt.locale, textRule = opt.textRule, probe = opt.probe, labels = opt.labelsOut ~= nil, sizeLang = opt.sizeLangChild,
		release = true, share = opt.share, themes = opt.themes, looks = opt.looks, pictures = opt.pictures, pictureTag = opt.pictureTag,
		judgeUnused = cfgText == LANG_CFG and not opt.sizeLangChild and not opt.themes and not opt.looks and opt.stretch == FitKnown.STRETCH[opt.locale or ""] })
	if res.probeNote then res.notes[#res.notes + 1] = res.probeNote end
	return res
end

-- the lines a child prints for its parent (tab-separated; a child's whole output at its end)
local function emit(res)
	local out = {}
	for _, h in ipairs(res.hits) do
		out[#out + 1] = table.concat({ "HIT", h.shot, h.kind, h.key, h.what, h.detail, h.allowed or "", h.known and "known" or "", h.theme or "", h.look or "" }, "\t")
	end
	for _, p in ipairs(res.pictures or {}) do out[#out + 1] = table.concat({ "PICTURE", p.shot, p.file, p.theme or "", p.look or "" }, "\t") end
	local function lit(v)
		if type(v) == "table" then
			local parts = {}
			for k, x in pairs(v) do parts[#parts + 1] = "[" .. lit(k) .. "]=" .. lit(x) end
			return "{" .. table.concat(parts, ",") .. "}"
		elseif type(v) == "string" then return (("%q"):format(v):gsub("\\\n", "\\n"):gsub("\t", "\\t"):gsub("\r", "\\r"))
		else return tostring(v) end
	end
	for _, row in pairs(res.labels or {}) do out[#out + 1] = "LABEL\t" .. lit(row) end
	for _, s in ipairs(res.took or {}) do out[#out + 1] = "SHOT\t" .. s end
	if res.deal then
		local d = res.deal
		out[#out + 1] = ("DEAL\t%d\t%d\t%d\t%d\t%s"):format(d.k, d.n, d.all, d.mine, d.tour)
		for _, s in ipairs(d.tried) do out[#out + 1] = "TRIED\t" .. s end
	end
	for _, x in ipairs(res.words or {}) do out[#out + 1] = table.concat({ "WORDS", x.shot, x.n, x.budget, x.kind }, "\t") end
	for _, e in ipairs(res.errors) do out[#out + 1] = "ERR\t" .. tostring(e):gsub("[\r\n]+", " / ") end
	for _, b in ipairs(res.broken) do out[#out + 1] = "BROKEN\t" .. tostring(b):gsub("[\r\n]+", " / ") end
	for _, n in ipairs(res.notes) do out[#out + 1] = "NOTE\t" .. tostring(n):gsub("[\r\n]+", " / ") end
	for _, n in ipairs(res.unused or {}) do out[#out + 1] = "UNUSED\t" .. n end
	out[#out + 1] = ("DONE\t%d\t%.1f"):format(res.shots, res.secs)
	io.write(table.concat(out, "\n") .. "\n")
end

if opt.routesChild then -- (job 211, D: tests/layout/routes.lua) the route walks, in this process
	local ok, res = pcall(function() return dofile(root .. "/tests/layout/routes.lua").child({ root = root, wuber = opt.wuber }) end)
	io.write((ok and res or ("RERR\t-\t" .. tostring(res):gsub("[\r\n]+", " / "))) .. "\n")
	os.exit(ok and 0 or 2)
end

if opt.child then
	local ok, res = pcall(runChild, opt.child)
	if not ok then io.write("FAIL\t" .. tostring(res):gsub("[\r\n]+", " / ") .. "\n") os.exit(2) end
	emit(res)
	os.exit(0)
end

if opt.list or opt.axes then
	arg = { [0] = root .. "/tests/run.lua" }
	local H = require("harness")
	H.ADDONS.WuberLab = opt.lab
	local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
	local Run = assert(loadfile(root .. "/tests/layout/run.lua"))(H, E, root)
	if opt.declared then Run.Declared.use(opt.declared) end
	local shotList, axes = Run.shotList()
	if opt.axes then
		for _, id in ipairs(axes.themes) do print("THEME\t" .. id) end
		for _, id in ipairs(axes.looks) do print("LOOK\t" .. id) end
		for _, id in ipairs(ALL_LOCALES) do print("LOCALE\t" .. id) end
		for _, s in ipairs(SIZE_STEPS) do print("SIZE\t" .. s) end
		os.exit(0)
	end
	for _, s in ipairs(Run.declaredList()) do shotList[#shotList + 1] = s end
	for _, p in ipairs(Run.Declared.problems) do io.stderr:write("declared screen " .. p .. "\n") end
	for _, s in ipairs(shotList) do print(s.id .. "\t" .. s.side .. "\t" .. s.views .. "\t" .. s.title) end
	os.exit(0)
end

-- the engine's own tests (tests/layout/engine_test.lua), without the suite's runner
if opt.selftest then
	arg = { [0] = root .. "/tests/run.lua" }
	local H = require("harness")
	local n, failed = 0, 0
	local T = { H = H, root = root, newWorld = function(o) return H.NewWorld(o) end }
	local cur
	function T.ok(v, msg) if not v then error("not ok: " .. tostring(msg), 2) end end
	function T.eq(a, b, msg) if a ~= b then error(("%s: got %s, want %s"):format(tostring(msg), tostring(a), tostring(b)), 2) end end
	function T.test(name, fn)
		n = n + 1
		local okRun, err = pcall(fn)
		if okRun then print("ok   " .. name) else failed = failed + 1 print("FAIL " .. name .. "\n     " .. tostring(err)) end
	end
	assert(loadfile(root .. "/tests/layout/engine_test.lua"))(T)
	assert(loadfile(root .. "/tests/layout/topmost_test.lua"))(T)
	print(("%d tests, %d failed"):format(n, failed))
	os.exit(failed > 0 and 1 or 0)
end

if opt.regress then
	local R = dofile(root .. "/tests/layout/regress.lua")
	os.exit(R.main({ root = root, lua = LUA, script = SCRIPT, lab = opt.lab, verbose = opt.verbose, only = opt.screens,
		jobs = opt.jobs, clean = opt.clean }))
end

---------------------------------------------------------------------------
-- The parent: a child per run, all at once; the lines merged
---------------------------------------------------------------------------

if opt.files then
	local sel = screensForFiles(opt.files)
	if sel == false then
		print("layout-check: no Wuber files among those given: nothing to check")
		os.exit(0)
	end
	if sel then opt.screens = opt.screens or {} for _, s in ipairs(sel) do opt.screens[#opt.screens + 1] = s end end
end

local configs = {}
local sizeLang -- (2.9.0, any size) --sizes with --languages-only or --locales: the window sizes the languages pass runs at
if opt.sizes then
	for _, s in ipairs(opt.sizes.steps) do configs[#configs + 1] = SIZE_WINDOW:format(s) end
	if opt.languagesOnly or opt.locales then
		if #configs == 0 then die("--sizes with --languages-only needs a window size (" .. table.concat(SIZE_STEPS, ",") .. ")") end
		sizeLang = configs
	else
		for i, c in ipairs(SIZE_NAMED) do if opt.sizes.named[i] then configs[#configs + 1] = c end end
		if opt.sizes.drive then for _, c in ipairs(SIZE_DRIVE) do configs[#configs + 1] = c end end
		for i, c in ipairs(opt.configs) do table.insert(configs, i, c) end -- the runs named with --config, first
		opt.noDaylight, opt.noRoutes, opt.noLanguages = true, true, true
	end
elseif #opt.configs > 0 then configs = opt.configs
elseif opt.quick then configs = QUICK
else
	for _, win in ipairs(WINDOWS) do
		for _, sc in ipairs(SCALES) do configs[#configs + 1] = ("%dx%d@%s"):format(win[1], win[2], tostring(sc)) end
	end
end
for _, c in ipairs(configs) do parseConfig(c) end
-- (group C) the Daylight pass: one more run, unless a filter narrows the sweep (--screen, --files, --stretch) or it is off
local DAYLIGHT_CFG = "1920x1080@1"
if opt.daylightOnly or opt.languagesOnly then configs = {} end
local runDaylight = opt.daylightOnly or (not opt.noDaylight and not opt.languagesOnly and not opt.screens and not opt.stretch and not opt.locale and not opt.locales)
-- (language simulation) the languages pass: explicit (--locales) or part of a full run (no filter, not --quick);
-- --languages-only --locales <list> filters the languages pass while keeping FULL_LOCALES vs LANG_SCREENS scope
local langRuns, langFull = {}, opt.locales ~= nil and not opt.languagesOnly
if opt.locales then
	for _, l in ipairs(opt.locales) do langRuns[#langRuns + 1] = l end
	configs = {}
elseif opt.languagesOnly or not (opt.noLanguages or opt.daylightOnly or opt.routesOnly or opt.screens or opt.files or opt.stretch or opt.locale or opt.quick or #opt.configs > 0) then
	for _, l in ipairs(ALL_LOCALES) do langRuns[#langRuns + 1] = l end
end

local t0 = os.time()
local clock0 = os.clock()
local function q(s) s = tostring(s):gsub("\\", "/") if s:find("[%s\"]") then return '"' .. s .. '"' end return s end
-- (the gallery) "all" is every look or theme Wuber has now: asked of Wuber itself (--axes)
do
	local function has(t) for _, x in ipairs(t or {}) do if x == "all" then return true end end return false end
	if has(opt.themes) or has(opt.looks) then
		local cmd = table.concat({ q(LUA), q(SCRIPT), "--axes", "--lab", q(opt.lab) }, " ") .. (opt.wuber and " --wuber " .. q(opt.wuber) or "")
		if package.config:sub(1, 1) == "\\" and cmd:find('"', 1, true) then cmd = '"' .. cmd .. '"' end
		local p = io.popen(cmd, "r")
		local text = p and p:read("*a") or ""
		if p then p:close() end
		local themes, looks = {}, {}
		for kind, id in text:gmatch("(%u+)\t([%w_]+)") do
			if kind == "THEME" then themes[#themes + 1] = id elseif kind == "LOOK" then looks[#looks + 1] = id end
		end
		if has(opt.themes) then
			if #themes == 0 then die("--themes all: Wuber named no theme: " .. text:sub(-300)) end
			opt.themes = themes
		end
		if has(opt.looks) then opt.looks = #looks > 0 and looks or nil end -- (no look table yet: the one look Wuber has)
	end
end
local childN = 0
local function childCmd(cfg)
	-- "<run>|themes=a,b": this child's share of the themes
	local themes = cfg:match("|themes=(.*)$")
	cfg = cfg:gsub("|themes=.*$", "")
	-- "<run>|share=k/n": one share of the run (--deal)
	local share = cfg:match("|share=(.*)$")
	cfg = cfg:gsub("|share=.*$", "")
	local isDay = cfg:sub(1, 9) == "daylight:"
	if isDay then cfg = cfg:sub(10) end
	local langLoc = cfg:match("^lang:(%a%a%u%u):")
	if langLoc then cfg = cfg:gsub("^lang:%a%a%u%u:", "") end
	local parts = { q(LUA), q(SCRIPT), "--child", cfg }
	if isDay then parts[#parts + 1] = "--daylight-child" end
	if share then parts[#parts + 1] = "--share" parts[#parts + 1] = share end
	if opt.screens then parts[#parts + 1] = "--screen" parts[#parts + 1] = q(table.concat(opt.screens, ","))
	elseif langLoc and not langFull and (opt.fewScreens or not FULL_LOCALES[langLoc]) then parts[#parts + 1] = "--screen" parts[#parts + 1] = q(LANG_SCREENS)
	elseif cfg:find(",drive", 1, true) then parts[#parts + 1] = "--screen" parts[#parts + 1] = q(DRIVE_SCREENS) end -- (2.9.0) the shots that show the driving window
	if opt.wuber then parts[#parts + 1] = "--wuber" parts[#parts + 1] = q(opt.wuber) end
	parts[#parts + 1] = "--lab" parts[#parts + 1] = q(opt.lab)
	if themes then parts[#parts + 1] = "--themes" parts[#parts + 1] = themes end
	if opt.declared then parts[#parts + 1] = "--declared" parts[#parts + 1] = q(opt.declared) end
	if opt.looks then parts[#parts + 1] = "--looks" parts[#parts + 1] = table.concat(opt.looks, ",") end
	if opt.pictures then
		childN = childN + 1
		for _, x in ipairs({ "--pictures", q(opt.pictures), "--picture-tag", ("%s%03d"):format(opt.pictureTag or "p", childN) }) do parts[#parts + 1] = x end
	end
	if opt.noScenes then parts[#parts + 1] = "--no-scenes" end
	if opt.noTopmost then parts[#parts + 1] = "--no-topmost" end
	if opt.stretch then parts[#parts + 1] = "--stretch" parts[#parts + 1] = tostring(opt.stretch)
	-- (2.9.0, any size) a language at another window size runs without the margin: its words as wide as that size draws them
	elseif langLoc and not opt.noMargin and not sizeLang and FitKnown.STRETCH[langLoc] then parts[#parts + 1] = "--stretch" parts[#parts + 1] = tostring(FitKnown.STRETCH[langLoc]) end
	if opt.locale or langLoc then parts[#parts + 1] = "--locale" parts[#parts + 1] = langLoc or opt.locale end
	if langLoc and sizeLang then parts[#parts + 1] = "--size-lang" end
	if opt.labelsOut then parts[#parts + 1] = "--collect-labels" parts[#parts + 1] = "1" end
	if opt.textRule then parts[#parts + 1] = "--text-rule" parts[#parts + 1] = opt.textRule end
	if opt.probe then parts[#parts + 1] = "--probe" parts[#parts + 1] = q(opt.probe) end
	if opt.winH then parts[#parts + 1] = "--win-h" parts[#parts + 1] = tostring(opt.winH) end
	return table.concat(parts, " ") .. " 2>&1"
end

-- (job 211, D) the route walks (tests/layout/routes.lua): on in a full run; --routes-only / --no-routes. routeBad = their problems.
local routeBad, routeCouldNot = 0, false
if not opt.noRoutes and not opt.daylightOnly and not opt.languagesOnly and not opt.screens and not opt.files and not opt.locales then
	local Routes = dofile(root .. "/tests/layout/routes.lua")
	local rc = Routes.main({ root = root, lua = LUA, script = SCRIPT, wuber = opt.wuber, lab = opt.lab })
	routeBad = Routes.bad
	if opt.routesOnly then
		io.stderr:write(("layout-check: result %d (%s)\n"):format(rc, rc == 0 and "clean" or rc == 1 and "layout failures" or "could not run"))
		os.exit(rc)
	end
	routeCouldNot = rc == 2
end

-- (text fit gate) the known list of the languages pass (tests/locale/fit_known.lua, or --fit-known <file>|none)
local fitJ
if #langRuns > 0 and opt.fitKnown ~= "none" then
	local path = opt.fitKnown or (root .. "/tests/locale/fit_known.lua")
	local okK, list = pcall(dofile, path)
	if not okK or type(list) ~= "table" then die("the known list " .. path .. " did not load: " .. tostring(list)) end
	fitJ = FitKnown.judge(list.sweep or {})
end

local results = {}
-- (the PC is shared: 4 runs at once unless --jobs says more)
local pending = {}
for i, c in ipairs(configs) do pending[i] = c end
if runDaylight then pending[#pending + 1] = "daylight:" .. DAYLIGHT_CFG end
for _, l in ipairs(langRuns) do
	for _, c in ipairs(sizeLang or { LANG_CFG }) do pending[#pending + 1] = "lang:" .. l .. ":" .. c end
end
-- many themes: each run's list is shared out, so --jobs runs work on it side by side
if opt.themes then
	local shares, all = math.min(opt.jobs or 4, #opt.themes), {}
	for _, c in ipairs(pending) do
		for k = 1, shares do
			local mine = {}
			for i = k, #opt.themes, shares do mine[#mine + 1] = opt.themes[i] end
			all[#all + 1] = c .. "|themes=" .. table.concat(mine, ",")
		end
	end
	pending = all
end
-- --deal: every run that walks all its screens is cut into shares; one that takes a few screens only (the usual screens of a language, the
-- driving window's) is short and stays whole
if (opt.shares or opt.dealRecord) and (opt.deal or 1) < 2 then die("--shares and --deal-record go with --deal N") end
if (opt.deal or 1) > 1 then
	if opt.themes then die("--deal is not for --themes: many themes are shared out already") end
	local from, to = 1, opt.deal
	if opt.shares then
		from, to = opt.shares[1], opt.shares[2]
		if from < 1 or to < from or to > opt.deal then die("--shares: 1 to " .. opt.deal) end
		if #langRuns > 0 then die("--shares is for English walks: the known lines of a language are judged over a whole one") end
	end
	local all = {}
	for _, c in ipairs(pending) do
		local lang = c:match("^lang:(%a%a%u%u):")
		if c:find("^daylight:") or c:find(",drive", 1, true) or (lang and not langFull and (opt.fewScreens or not FULL_LOCALES[lang])) then all[#all + 1] = c
		else for k = from, to do all[#all + 1] = ("%s|share=%d/%d"):format(c, k, opt.deal) end end
	end
	pending = all
end
local langRunCount = #langRuns * #(sizeLang or { LANG_CFG })
local jobs = opt.jobs or math.min(#pending, 4)
local running = {}
local function startNext()
	local c = table.remove(pending, 1)
	if not c then return false end
	local cmd = childCmd(c)
	-- cmd.exe drops the first and last quote of a command line that starts with one: wrap it once more
	if package.config:sub(1, 1) == "\\" and cmd:find('"', 1, true) then cmd = '"' .. cmd .. '"' end
	local p = io.popen(cmd, "r")
	if not p then die("could not start a run for " .. c) end
	running[#running + 1] = { cfg = (c:gsub("|themes=.*$", ""):gsub("|share=.*$", "")), share = c:match("|share=(.*)$"), p = p }
	return true
end
for _ = 1, jobs do if not startNext() then break end end
while #running > 0 do
	local r = table.remove(running, 1)
	local text = r.p:read("*a") or ""
	r.p:close()
	results[#results + 1] = { cfg = r.cfg, share = r.share, text = text }
	startNext()
end

-- merge: one line per screen, frame and problem; its sizes and windows listed
local merged, order = {}, {}
local labelRows = {} -- (job 2893) --collect-labels: every string a run drew with a box
local errors, broken, notes, failed, shots = {}, {}, {}, {}, 0
local unused = {} -- (the gallery) exceptions of declared screens that match nothing any more
local allowedN, knownN, knownSeen = 0, 0, {}
local wordsOf, wordsOrder = {}, {}
local pictureRows = {} -- (--pictures) pictures.tsv: a line per picture and per problem
local shotLines, dealt = {}, dofile(root .. "/tests/layout/deal.lua")(opt.deal or 1, unpack(opt.shares or {})) -- (--shots) every shot judged; (--deal) what the shares said
local shareSecs = {} -- (--deal) what each share took
local ranLoc, fitMoved = {}, {} -- (text fit gate) the languages whose run finished; known lines whose source line number moved
for _, r in ipairs(results) do
	local langOf = r.cfg:match("^lang:(%a%a%u%u):")
	local cfg = parseConfig((r.cfg:gsub("^daylight:", ""):gsub("^lang:%a%a%u%u:", "")))
	local done, gone = false, false
	for line in r.text:gmatch("[^\r\n]+") do
		local f = {}
		for x in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = x end
		if f[1] == "HIT" then
			local shot, kind, key, what, detail, allowed, known = f[2], f[3], f[4], f[5], f[6], f[7], f[8] == "known"
			local theme, look = f[9] or "", f[10] or ""
			if langOf then shot = langOf .. ":" .. shot end -- (language simulation) the language is part of the shot's name
			-- (text fit gate) a problem on the known list is known: reported (--known), not failing
			if langOf and fitJ and allowed == "" then
				local why, now = fitJ.match(langOf, f[2], what, kind)
				if why then
					allowed, known = "fit_known: " .. why, true
					if now then fitMoved[langOf .. " | " .. now] = true end
				end
			end
			pictureRows[#pictureRows + 1] = table.concat({ "PROBLEM", cfg.id, langOf or "", f[2], theme, look, "", known and "known" or allowed ~= "" and "allowed" or "fails", kind, what, detail }, "\t")
			-- (a row or cell of a list is one problem: rows.3 and rows.4 merge)
			local kk = key:gsub("%.%d+", ".#")
			if known then
				if not knownSeen[kk] then knownSeen[kk] = true knownN = knownN + 1 end
			elseif allowed ~= "" then
				allowedN = allowedN + 1
			end
			if allowed == "" or opt.all or (known and opt.known) then
				local k = shot .. "|" .. kk .. "|" .. kind .. "|" .. (known and "known" or allowed)
				local m = merged[k]
				if not m then
					m = { shot = shot, kind = kind, what = what, detail = detail, scales = {}, wins = {}, worn = {}, allowed = allowed, known = known, n = 0 }
					merged[k] = m
					order[#order + 1] = k
				end
				m.n = m.n + 1
				m.scales[tostring(cfg.scale) .. (cfg.drive and ("/drive" .. cfg.drive) or "")] = true
				m.wins[cfg.w .. "x" .. cfg.h] = true
				if theme ~= "" or look ~= "" then m.worn[look .. (theme ~= "" and look ~= "" and "/" or "") .. theme] = true end
			end
		elseif f[1] == "PICTURE" then
			pictureRows[#pictureRows + 1] = table.concat({ "PICTURE", cfg.id, langOf or opt.locale or "", f[2], f[4] or "", f[5] or "", f[3] }, "\t")
		elseif f[1] == "WORDS" then
			local m = wordsOf[f[2]]
			if not m then m = { shot = f[2], n = 0, budget = tonumber(f[4]) or 0, kind = f[5] } wordsOf[f[2]] = m wordsOrder[#wordsOrder + 1] = f[2] end
			m.n = math.max(m.n, tonumber(f[3]) or 0)
		elseif f[1] == "LABEL" then
			local chunk = (loadstring or load)("return " .. tostring(f[2]))
			local row = chunk and chunk()
			if type(row) == "table" then labelRows[#labelRows + 1] = row end
		elseif f[1] == "SHOT" then shotLines[#shotLines + 1] = r.cfg .. " " .. f[2]
		elseif f[1] == "DEAL" then
			dealt.says(r.cfg, r.share, tonumber(f[2]), tonumber(f[3]), tonumber(f[4]), tonumber(f[5]), f[6])
		elseif f[1] == "TRIED" then dealt.took(r.cfg, f[2])
		elseif f[1] == "ERR" then errors[#errors + 1] = r.cfg .. ": " .. tostring(f[2])
		elseif f[1] == "BROKEN" then broken[#broken + 1] = r.cfg .. ": " .. tostring(f[2])
		elseif f[1] == "NOTE" then notes[f[2]] = true
		elseif f[1] == "UNUSED" then unused[#unused + 1] = f[2]
		elseif f[1] == "DONE" then done = true shots = shots + (tonumber(f[2]) or 0) if r.share then shareSecs[#shareSecs + 1] = tonumber(f[3]) or 0 end
		elseif f[1] == "FAIL" then failed[#failed + 1] = r.cfg .. ": " .. tostring(f[2]) gone = true
		end
	end
	if not done and not gone then failed[#failed + 1] = r.cfg .. ": the run ended early: " .. r.text:sub(-600) end
	if langOf and done then ranLoc[langOf] = true end
end
-- (--deal) all the shares of every run that was cut are here, and together they are the whole run: else it is no answer at all
do
	for _, r in ipairs(results) do if r.share then dealt.expect(r.cfg) end end
	local bads, runsN, sharesN, tookN = dealt.problems()
	for _, why in ipairs(bads) do failed[#failed + 1] = "--deal " .. opt.deal .. ": " .. why end
	if runsN > 0 then
		io.stderr:write(("layout-check: dealt: %d runs onto %d shares, %d declared shots taken, each once (a share took %d to %d s)%s\n"):format(runsN, sharesN, tookN,
			math.min(9e9, unpack(shareSecs)), math.max(0, unpack(shareSecs)),
			#bads > 0 and " EXCEPT: " .. table.concat(bads, "; ") or ""))
	end
end
if opt.dealRecord then
	local fh = io.open(opt.dealRecord, "wb")
	if not fh then die("can't write " .. opt.dealRecord) end
	fh:write(table.concat(dealt.record(), "\n"), "\n")
	fh:close()
end
if opt.shotsOut then
	table.sort(shotLines)
	local fh = io.open(opt.shotsOut, "wb")
	if not fh then die("can't write " .. opt.shotsOut) end
	fh:write(table.concat(shotLines, "\n"), "\n")
	fh:close()
end
-- (text fit gate) the known lines of a language that ran and were not seen: they pass now, and fail the run until taken off the list
-- (only on an unfiltered pass: a --screen or --files tour starts at another screen and can reach other states, so a line not seen there
-- proves nothing)
local fitStale = {}
-- (2.9.0, any size) nor at another window size: a line known at the gate's own size and margin may well fit elsewhere
if fitJ and not opt.screens and not opt.files and not sizeLang and not opt.fewScreens then fitStale = fitJ.stale(ranLoc) end

local function keys(t)
	local out = {}
	for k in pairs(t) do out[#out + 1] = k end
	table.sort(out, function(a, b) return (tonumber(a) or 0) < (tonumber(b) or 0) or (tonumber(a) == tonumber(b) and a < b) end)
	return table.concat(out, ",")
end
-- (job 2893) --collect-labels <file>: the distinct strings (text, font, size, box, maxLines, wrap) with the effective scales they were drawn at;
-- tools/rec/probe-labels.lua turns the file into the probe's label list
if opt.labelsOut then
	local PL = dofile(root .. "/tests/lib/probe_learn.lua")
	local byKey, keyList = {}, {}
	for _, row in ipairs(labelRows) do
		local k = PL.labelKey(row.font, row.size, row.text, row.box, row.maxLines, row.wrap)
		local m = byKey[k]
		if not m then m = { text = row.text, font = row.font, size = row.size, box = row.box, maxLines = row.maxLines, wrap = row.wrap, effs = {} } byKey[k] = m keyList[#keyList + 1] = k end
		for e in pairs(row.effs or {}) do m.effs[e] = true end
	end
	table.sort(keyList)
	local fh = assert(io.open(opt.labelsOut, "wb"))
	fh:write("-- layout-check --collect-labels: strings drawn with a box (generated)\nreturn {\n")
	for _, k in ipairs(keyList) do
		local m = byKey[k]
		local effs = {}
		for e in pairs(m.effs) do effs[#effs + 1] = e end
		table.sort(effs)
		fh:write(("\t{ text = %q, font = %q, size = %s, box = %s, maxLines = %s, wrap = %s, effs = { %s } },\n"):format(m.text, m.font, tostring(m.size), tostring(m.box),
			tostring(m.maxLines or 0), tostring(m.wrap ~= false), table.concat(effs, ", ")))
	end
	fh:write("}\n")
	fh:close()
	print(("collected %d strings into %s"):format(#keyList, opt.labelsOut))
end
if opt.pictures or opt.report then
	local fh = io.open((opt.report or opt.pictures) .. "/pictures.tsv", "wb")
	if not fh then die("can't write into " .. (opt.report or opt.pictures)) end
	fh:write(table.concat(pictureRows, "\n"), "\n")
	fh:close()
end
local bad = routeBad
local printed = {}
if opt.stretch then
	-- --stretch: the problems grouped by screen (shot id), a count each, a total
	local byShot, shotOrder = {}, {}
	for _, k in ipairs(order) do
		local m = merged[k]
		if m.allowed == "" then
			if not byShot[m.shot] then byShot[m.shot] = {} shotOrder[#shotOrder + 1] = m.shot end
			local g = byShot[m.shot]
			g[#g + 1] = ("  %s | %s: %s"):format(m.what, m.kind, m.detail)
		end
	end
	table.sort(shotOrder)
	print(("stretch %s%%: every text measured %s%% wider"):format(tostring(opt.stretch), tostring(opt.stretch)))
	local total = 0
	for _, shot in ipairs(shotOrder) do
		local g = byShot[shot]
		table.sort(g)
		print(("== %s: %d"):format(shot, #g))
		for _, l in ipairs(g) do print(l) end
		total = total + #g
	end
	print(("total: %d problems on %d screens"):format(total, #shotOrder))
	bad = total
	order = {} -- (the normal lines are not printed again)
end
for _, k in ipairs(order) do
	local m = merged[k]
	if m.allowed == "" then bad = bad + 1 end
	local worn = keys(m.worn) -- (the looks and themes it shows in, when several were asked for)
	local line = (("%s | x%s | %s | %s | %s: %s%s"):format(m.shot, keys(m.scales), keys(m.wins), m.what, m.kind, m.detail,
		m.allowed ~= "" and ("   [" .. (m.known and "known: " or "allowed: ") .. m.allowed .. "]") or "") .. (worn ~= "" and "   (in " .. worn .. ")" or ""))
	if not printed[line] then printed[line] = true print(line) end
end
for _, s in ipairs(fitStale) do
	local line = ("%s:fit_known | %s | %s (tests/locale/fit_known.lua; it was: %s)"):format(s.locale, s.key, FitKnown.NOW_FITS, tostring(s.why))
	if NOW_FITS_WARN then
		print("note: " .. line)
	else
		bad = bad + 1
		print(line)
	end
end
do
	local moved = {}
	for k in pairs(fitMoved) do moved[#moved + 1] = k end
	table.sort(moved)
	for _, k in ipairs(moved) do print("note: fit_known: line moved, the key is now: " .. k) end
end
if opt.words then
	table.sort(wordsOrder)
	for _, s in ipairs(wordsOrder) do
		local m = wordsOf[s]
		print(("WORDS %s %d budget %d %s"):format(m.shot, m.n, m.budget, m.kind))
	end
end
for _, n in ipairs(unused) do print("note: declared screen " .. n) end
for n in pairs(notes) do if opt.verbose or n:find("^probe labels:") then print("note: " .. n) end end -- (job 2893) the learner's unmeasured count always shows
-- (a run that went wrong is never a verdict: always shown, exit 2)
for _, e in ipairs(errors) do io.stderr:write("layout-check: Lua error in the fake game: " .. e .. "\n") end
for _, b in ipairs(broken) do io.stderr:write("layout-check: broken run: " .. b .. "\n") end
local secs = os.time() - t0
-- (group C) the problems per kind (the ones that fail, not the allowed or known): covered, and daylight = the Daylight run's
local kindCount, coveredN, daylightN, languagesN = {}, 0, 0, 0
for _, k in ipairs(order) do
	local m = merged[k]
	if m.allowed == "" then
		kindCount[m.kind] = (kindCount[m.kind] or 0) + 1
		if m.kind == "covered" then coveredN = coveredN + 1 end
		if m.shot:find("^daylight/") then daylightN = daylightN + 1 end
		if m.shot:find("^%a%a%u%u:") then languagesN = languagesN + 1 end
	end
end
if not NOW_FITS_WARN then
	languagesN = languagesN + #fitStale
	if #fitStale > 0 then kindCount["now-fits"] = #fitStale end
end
do
	local kinds = {}
	for kd, n in pairs(kindCount) do kinds[#kinds + 1] = kd .. "=" .. n end
	table.sort(kinds)
	io.stderr:write("layout-check: problems per kind: " .. (#kinds > 0 and table.concat(kinds, " ") or "none") .. "\n")
end
io.stderr:write(("layout-check: %d runs (%s), %d shots, %d problems, %d known (reported, not failing: --known), %d allowed, %d Lua errors in the fake game, %d broken, %d s%s\n")
	:format(#configs + langRunCount, table.concat(configs, " ") .. (#langRuns > 0 and ((#configs > 0 and " " or "") .. "languages: " .. table.concat(langRuns, ",")) or ""), shots, bad, knownN, allowedN, #errors, #broken, secs, opt.screens and (", screens " .. table.concat(opt.screens, ",")) or ""))
for _, f in ipairs(failed) do io.stderr:write("layout-check: could not run " .. f .. "\n") end
if shots == 0 and #failed == 0 then
	io.stderr:write("layout-check: no shot was taken (--screen " .. table.concat(opt.screens or {}, ",") .. " matches none? --list shows the ids)\n")
end
-- the last line, always (--regress reads it): result 0 clean, 1 layout failures, 2 could not run
local code = (routeCouldNot or #failed > 0 or #errors > 0 or #broken > 0 or shots == 0) and 2 or (bad > 0 and 1 or 0)
io.stderr:write(("layout-check: result %d (%s)\n"):format(code, code == 0 and "clean" or code == 1 and "layout failures" or "could not run"))
-- the gauntlet line, last (stdout and stderr both, so either capture ends on it)
do
	local line = ("GAUNTLET layout result=%s shots=%d problems=%d known=%d covered=%d daylight=%d routes=%d languages=%d"):format(
		code == 0 and "pass" or code == 1 and "fail" or "error", shots, bad, knownN, coveredN, daylightN, routeBad, languagesN)
	io.stdout:write(line .. "\n") io.stdout:flush()
	io.stderr:write(line .. "\n")
end
os.exit(code)
end

local okMain, errMain = xpcall(main, debug.traceback)
if not okMain then die("the checker itself failed: " .. tostring(errMain)) end
os.exit(0)
