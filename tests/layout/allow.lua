-- The layout checker's allow-list (tools/layout-check.lua).
-- Each entry matches a problem by its kind (cut, overlap, under, boxes, windows, clipped, spill, offscreen, tooltip,
-- emptycue, words, tofu, pill) and Lua patterns on the shot ("trips/unfolded"), the problem's key (the frames' names: the Wuber file
-- and line that made them, e.g. "Earnings.lua:883(Tokens.lua) hours.1 clipped"), and its detail.
--   reason = "...": meant to be so (an intended overlap). Shown only with --all.
--   known = "...":  a real problem, reported to the lead and not fixed yet: printed as "known", but it does not fail the
--                   check, so the gate stays usable. Delete the entry when the fix lands (the check then guards it).
-- A string Wuber cuts on purpose says so itself (fs.wuberEllipsis) and needs no entry here.
local LIST = {
	-------------------------------------------------------------------------
	-- intended
	-------------------------------------------------------------------------
	-- (crew names in full, by request: crew characters have two-word names and alts often share the first one)
	{ kind = "words", screen = "^pioneer_claim_card/folded", detail = "^7[34] words", reason = "the crew strip names each crew member in full (first and second name) plus the 2.9.2 folded Places pill" },
	{ kind = "words", screen = "^wishes_closed_toast/unfolded", detail = "^1[23]%d words", reason = "the same crew strip, full names, plus the 2.9.1 shorter status card and 2.9.2 Places right now side card (the count of a whole sweep)" },
	{ kind = "words", screen = "^gf_console_none/unfolded", detail = "^12%d words", reason = "the unfolded Drive console with Group Finder card, 2.9.1 shorter status card, and 2.9.2 Places right now side card" },
	{ kind = "words", screen = "^gf_console_still/unfolded", detail = "^12%d words", reason = "the unfolded Drive console with Group Finder card, 2.9.1 shorter status card, and 2.9.2 Places right now side card" },
	{ kind = "words", screen = "^console_guild/", reason = "console_open with the landed rider's row reading \"Guildie: on the house\" in place of its fare line (2.8.2): 73 and 128 words against 70 and 120, the same console" },
	{ kind = "words", screen = "^console_left_early/unfolded", detail = "^1[23]%d words", reason = "the same crew strip, full names, plus the 2.9.1 shorter status card and 2.9.2 Places right now side card" },
	{ kind = "words", screen = "^places_unfolded_side/unfolded", detail = "^1[56]%d words", reason = "(2.9.2) unfolded Drive console with Places right now side card and 2.9.1 shorter status card" },
	{ kind = "words", screen = "^places_folded_open_busy/folded", detail = "^7[1-5] words", reason = "(2.9.2) folded Drive console with 2 active riders and the 1-line Places summary pill in Portuguese" },
	{ kind = "words", screen = "^console_reply_off/folded", detail = "^71 words", reason = "(2.9.2) folded console with the 1-line Places summary pill below active riders" },
	{ kind = "words", screen = "^console_reply_on/folded", detail = "^71 words", reason = "(2.9.2) folded console with the 1-line Places summary pill below active riders" },
	{ kind = "words", screen = "^worldmap_sea/unfolded$", detail = "^12[1-3] words", reason = "(3.0.0) in a whole sweep the small console of an earlier picture stands beside the window and is counted with it (24 words)" },
	{ kind = "words", screen = "^d4c_home_ride/folded$", detail = "^7[1-2] words", reason = "(3.0.0) Ride home's list of drivers (65 words, inside the budget) with the line of the ride that is on, whose seven words are the point of this picture" },
	{ kind = "words", screen = "^clicker_toast/folded$", detail = "^7[1-2] words", reason = "(3.0.0) Ride home's list of drivers (65 words, inside the budget) under a notice of seven words, the point of this picture" },
	{ kind = "words", screen = "^whatsnew_list/folded$", detail = "^15[1-6] words", reason = "(3.0.0) as whatsnew_list/unfolded: Ride home's own 65 words stand behind the list card and are counted with its 91" },
	{ kind = "words", screen = "^settings_sound/folded$", detail = "^7[1-3] words", reason = "(3.0.0) a page of Settings: six rows, each with a line that says what it does, a page you chose to open" },
	{ kind = "words", screen = "^home_channel_full/folded$", detail = "^7[1-3] words", reason = "(3.0.0) Ride home's list of drivers under the line that says why Wuber is not on its own channel: 72 words (de 73, ru 71) with that line's own, and the list without it (home) is inside the budget" },
	{ kind = "words", screen = "^wishes_closed_toast/folded", detail = "^73 words", reason = "the same crew strip, full names" },
	-- (2.9.1, the compact Drive card) the Drive row now sits in the card under the big button, so a folded window shows it with
	-- the screen's own card (no word added): these screens were already near the Working budget and stay under 90
	{ kind = "words", screen = "^pioneer_claim_card/folded", detail = "^[78]%d words", reason = "the compact Drive card shows its row in the folded window: the crew strip's full names (above) and the row's three words" },
	{ kind = "words", screen = "^wishes_closed_toast/folded", detail = "^[78]%d words", reason = "the compact Drive card shows its row in the folded window, with the crew strip's full names (above)" },
	{ kind = "words", screen = "^first_fare_card/folded", detail = "^[78]%d words", reason = "the compact Drive card shows its row in the folded window beside the first fare card: no word added" },
	{ kind = "words", screen = "^coupon_console/folded", detail = "^[78]%d words", reason = "the compact Drive card shows its row in the folded window beside the coupon: no word added" },
	{ kind = "words", screen = "^gf_console_none/folded", detail = "^[78]%d words", reason = "the compact Drive card shows its row in the folded window above the Group Finder card: no word added" },
	-- (2.8.0) the small update card (UI.WhatsNew) still up from login stands beside the phone in these scenes and its words (the time
	-- saved and one news line) are counted with the screen's; the old pop-up had a title and two buttons. Test configuration, not the screen's text
	{ kind = "words", screen = "^toast_long/folded", reason = "the small update card from login is counted with the toast scene (2.8.0)" },
	{ kind = "words", screen = "^toast_longword/folded", reason = "the small update card from login is counted with the toast scene (2.8.0)" },
	{ kind = "words", screen = "^toast_long_stack/folded", reason = "the small update card from login is counted with the toast scene (2.8.0)" },
	{ kind = "words", screen = "^toast_stay_prompt/folded", reason = "the small update card from login is counted with the toast scene (2.8.0)" },
	{ kind = "covered", screen = "^living_quick_setup/", reason = "the Quick Setup card is a modal card over the home screen, it covers what is behind it" },
	{ kind = "windows", screen = "^living_quick_setup/", reason = "the Quick Setup card is a modal card over the home screen" },
	{ kind = "covered", screen = "^living_showcase/", reason = "the effects showcase card is a modal card over the home screen, it covers what is behind it" },
	{ kind = "windows", screen = "^living_showcase/", reason = "the effects showcase card is a modal card over the home screen" },
	{ kind = "words", screen = "^feedback_sheet/folded", reason = "the small update card from login is counted with the feedback sheet scene (2.8.0)" },
	{ kind = "words", screen = "^home_busy_long/folded", reason = "(2.8.1) Ride home's roomier list shows one more driver row (the job's point: more drivers in view): 71-77 words in de, fr, es-MX, pt, ru, every word a driver's own line" },
	{ kind = "words", screen = "^home_map_hidden/folded", reason = "(2.8.1) the map hidden gives the drivers' list the whole page: French shows 71 words, every extra one a driver row's" },
	{ kind = "words", screen = "^home_map_small/folded", reason = "(2.8.1) Ride home's roomier list shows more drivers in view: 80-90 words against 70, every extra one a driver row's" },
	{ kind = "words", screen = "^home_gf/folded", reason = "(2.8.1) Ride home's roomier list shows one more driver row: 72 words against 70, every extra one a driver row's" },
	{ kind = "words", screen = "^home_gf_busy/folded", reason = "(2.8.1) Ride home's roomier list shows one more driver row: 72 words against 70, every extra one a driver row's" },
	{ kind = "words", screen = "^whatsnew_list_280a/unfolded", reason = "(2.8.1) as whatsnew_list/unfolded: in a whole sweep the unfolded phone's own words stand behind the list card (enUS/deDE 152 against 150). Test configuration, not the card's text" },
	{ kind = "words", screen = "^console_[%w_]*/folded", detail = "^[78]%d words", reason = "(2.9.1) the status card holds the Drive row and has no top band (the maintainer: the big button area and the buttons under it took far too much height): 76 units more of the page show under it (fixed top 254 -> 178), so a folded console shows 71-82 words against 70, every extra word the page's own (Ready to drive?, Your first shift, the goal and streak cards); up to 89 allowed for the other languages" },
	{ kind = "words", screen = "^simple_console_open/folded", detail = "^[78]%d words", reason = "(2.9.1) same compact Drive card as console_open/folded: 76 units more of the page show in the folded window (71-75 words against 70)" },
	{ kind = "words", screen = "^console_[%w_]*/unfolded", detail = "^12%d words", reason = "(2.9.1) the same shorter status card: more of the unfolded console's page shows (console_left_early 126 against 120, its crew strip's full names too)" },
	{ locale = "deDE", kind = "words", screen = "^where_channel_kept/folded", reason = "(2.8.1) Simple Home Where to? with drivers open and kept off Wuber's channel: deDE 72 words against 70" },
	{ kind = "overlap", screen = "^raincheck/folded", key = "^FlightMap%.lua:%d+%(Tokens%.lua%) line", detail = "Moments%.lua:%d+%(Tokens%.lua%) label", reason = "(3.0.0) the same opaque sheet over the same list: with higher rows the Stowaways row is what lies behind the Accept button" },
	{ kind = "overlap", screen = "^raincheck/folded", key = "^Cards%.lua:%d+%(Tokens%.lua%) title", detail = "Moments%.lua:%d+%(Tokens%.lua%) label", reason = "(2.8.1) the raincheck offer is a modal sheet above Ride home's driver list: the row title lies under the opaque sheet card behind the Accept button" },
	{ kind = "boxes", detail = "half over HomeMap%.lua:%d+", reason = "rider home and Confirm: the sheet, the filter tags and the cards sit on the map strip on purpose" },
	{ kind = "boxes", screen = "^tipcard", key = "^Tips%.lua:%d+%(Forms%.lua%) fill", detail = "half over Home%.lua:%d+", reason = "the login tip is a sheet over Home's page (design round 2): the page behind it is dimmed and covered on purpose" },
	{ kind = "boxes", key = " over WorldMap%.lua:%d+", reason = "World view: price tags sit beside the pins and the OpenMap hint lies on the map strip on purpose" },
	{ kind = "clipped", key = "^WorldMap%.lua", detail = "view WorldMap%.lua", reason = "World view: a pin's count at the map's edge is cut by the map, as on the game's own map" },
	{ kind = "boxes", key = "^Earnings%.lua:%d+ empty over Earnings%.lua:%d+ cells", reason = "empty Earnings: the 'Open for a few hours' note is drawn on the empty heatmap on purpose" },
	{ kind = "straddle", key = "^Earnings%.lua:%d+.- straddles Earnings%.lua:%d+.-cells", reason = "empty Earnings: the 'Open for a few hours' note is drawn on the empty heatmap on purpose" },
	{ kind = "boxes", screen = "^bug_window", key = "^Bug%.lua:%d+", detail = "half over Home%.lua:%d+", reason = "Report a bug is a full-height sheet over the phone (design round 2): the Home card under it is hidden whole by the sheet's solid fill, which the box check does not know" },
	-- (2.8.0 fix) "You Drive, You Decide" over the open Drive tab (console_yd_first): where the card fits over the phone's screen it is
	-- placed there whole, above the window and its docked big button (else beside the handset); the console under it is covered
	-- on purpose (the card takes the clicks and nothing is sent while it shows), and the shot counts the console's words with the card's
	{ kind = "covered", screen = "^console_yd_first/", detail = "WuberYouDecide", reason = "the setup card lies whole over the phone's screen when it fits there: the Drive console under it is covered on purpose (2.8.0)" },
	{ kind = "covered", screen = "^console_yd_first/", detail = "Decide%.lua:%d+", reason = "the setup card's own buttons over the Drive console under it (the card lies over the phone's screen on purpose, 2.8.0)" },
	{ kind = "windows", screen = "^console_yd_first/", key = "^WuberYouDecide", reason = "the setup card lies whole over the phone's screen when it fits there (above the window, opaque), never across its edge (2.8.0)" },
	{ kind = "words", screen = "^console_yd_first/", reason = "the Drive console behind the setup card is counted with the card's words (a scene with the window behind it, 2.8.0)" },
	-- (job 211, the covered kind: a button covered at its centre by another frame that takes the mouse)
	{ kind = "covered", key = "^WuberMinimapButton covered by", reason = "the phone window lies over the minimap button at a big window size (ordinary window layering, as the windows entry below: the button stays on the minimap's rim)" },
	{ kind = "covered", screen = "^tipcard", reason = "the login tip is a sheet over Home's page (design round 2): the Home buttons under it are covered on purpose, the sheet takes the clicks" },
	{ kind = "covered", key = "^WorldMap%.lua:717 Button covered by WorldMap%.lua:1140 Button", reason = "World view: a pin's price tag lies on the pin's own button and takes its click (same target)" },
	{ kind = "boxes", key = "^Minimap%.lua:%d+ signs", detail = "half over Minimap%.lua:%d+%(Effects%.lua%) portal", reason = "(3.0.0) the number on the minimap button is a badge at its lower right corner, on a dark rim of its own; the small portal under it is the button's picture, no words and nothing to press" },
	{ kind = "windows", key = " over Minimap$", reason = "a Wuber window over the minimap button is ordinary window layering (the button stays on the minimap's rim)" },
	{ kind = "windows", key = "^Minimap over WuberFrame$", reason = "the minimap button sits above the Wuber window on purpose, so a window dragged over the minimap never takes the left-click that closes it (small game windows)" },
	{ kind = "boxes", screen = "^finding_grouped", key = "^Booking%.lua:%d+ Frame", detail = "half over Ride%.lua:%d+ Frame", reason = "Waiting for the driver: the route header sits at the radar's top left corner on purpose" },
	{ kind = "boxes", screen = "^finding", key = "^Booking%.lua:%d+%(Widgets%.lua%) Frame", detail = "half over Ride%.lua:%d+ Frame", reason = "Waiting for the driver: the rider level chip sits at the top right corner of the radar's square holder on purpose (the rings are round and do not reach it); seen by the checker since design round 1 gave chips a solid fill" },
	{ kind = "clipped", screen = "^help", detail = "view Panel%.lua:%d+", reason = "Help is one long scrolled page, like Settings: a paragraph at its bottom edge is cut as in any scrolled list (design round 1 moved the text to the card margin, so a paragraph now crosses the edge at the page's top)" },
	{ kind = "clipped", screen = "/folded$", key = "^Build%.lua:%d+%(Tokens%.lua%) ", detail = "view Build%.lua:%d+%(Forms%.lua%) scroll %(bottom", reason = "the Drive console's page scrolls (riders, crew, the community card, Your business): the view's bottom edge cuts what comes next, by design; the soft bottom edge and the thin scroll bar say there is more" },
	{ kind = "clipped", screen = "^places_screen_daylight/folded", key = "^Demand%.lua:%d+%(Tokens%.lua%) ", detail = "view Window%.lua:%d+%(Forms%.lua%) scroll %(bottom", reason = "the page Places right now scrolls and says so: the row at its lower edge is cut as in any scrolled list" },
	{ kind = "clipped", screen = "^raid/unfolded", key = "^Build%.lua:%d+%(Tokens%.lua%) title", detail = "view Build%.lua:%d+%(Forms%.lua%) scroll %(bottom", reason = "the Drive console's page scrolls in the wide view too: since design round 3 (text a size larger) the raid page is a little longer than its view, and the view's bottom edge crosses the next heading (Customers) as on the folded console; whole once scrolled" },
	{ kind = "clipped", screen = "^console_join", key = "^Build%.lua:%d+%(Tokens%.lua%) ", detail = "view Build%.lua:%d+%(Forms%.lua%) scroll %(top", reason = "the Drive console's page scrolls: this scene scrolls it to the join card, so the heading above crosses the view's top edge, as in any scrolled list" },
	{ kind = "clipped", screen = "^wuber_test", detail = "view Panel%.lua:%d+", reason = "Settings is one long scrolled list: the tour scrolls it to the Check my game row, and the row label above crosses the view's top edge, as on every ^settings screen" },
	{ kind = "clipped", screen = "^settings", detail = "view Panel%.lua:%d+", reason = "Settings is one long scrolled list (no cue): rows at its top and bottom edge are cut as in any scrolled list, and the tour scrolls it to a row" },
	{ kind = "clipped", screen = "^simple_settings_driving/", key = "^Pages%.lua:%d+", detail = "view Panel%.lua:%d+", reason = "the same Settings scrolled list in the Simple view: with the You Drive, You Decide row at the top of Driving (2.8.0) the key row's Set and Clear pills lie across the view's bottom edge, whole once scrolled (as on every ^settings screen)" },
	{ kind = "clipped", key = "^Cards%.lua:%d+", detail = "view Home%.lua:%d+ Frame", reason = "rider's list (design 2): the drivers are rows of one scrolled card; a row at the list's top or bottom edge is cut there as in any scrolled list (the edge fades) and is whole once scrolled into view" },
	{ kind = "clipped", screen = "^home_foryou", key = "^FlightMap%.lua:%d+", detail = "view Home%.lua:%d+ Frame %(bottom", reason = "(2.8.1) the Stowaways row is the last row of the same scrolled list on Ride home: with the roomier page it reaches the list's bottom edge under three For you cards; the edge fades and the row is whole once scrolled into view" },
	{ kind = "clipped", screen = "/folded$", key = "^FlightMap%.lua:%d+", detail = "view Home%.lua:%d+ Frame %(bottom", reason = "(3.0.0) the Stowaways row, the last of the same scrolled list, on every picture with Ride home's drivers in it: each driver's row says more and is higher, so with three of them the row lies across the list's bottom edge (as the drivers' own rows do, above); the edge fades and the row is whole once scrolled into view" },
	{ kind = "clipped", screen = "^home_top_ranks[a-z_]*/folded$", key = "^Home%.lua:%d+%(Tokens%.lua%) title", detail = "view Home%.lua:%d+ Frame %(bottom", reason = "(3.0.0) the Group Finder row under the drivers in the same scrolled list, on by an earlier picture of the sweep: with higher rows above it, it lies across the list's bottom edge; the edge fades and the row is whole once scrolled into view" },
	{ kind = "clipped", screen = "^shell%.usual/folded$", key = "^FlightMap%.lua:%d+", detail = "view Home%.lua:%d+ Frame %(bottom", reason = "(3.0.0) the gallery's own shot of the window at its usual height: Ride home's scrolled list with the Stowaways row last, as home_foryou; at window sizes 0.8, 1.3 and 1.6 the row reaches the list's bottom edge; the edge fades and the row is whole once scrolled into view" },
	{ locale = "zhCN", kind = "clipped", screen = "^drivers_online_real/folded$", key = "^FlightMap%.lua:%d+", detail = "view Home%.lua:%d+ Frame %(bottom", reason = "(2.8.1) zhCN: the Stowaways row sits at the bottom of Ride home's scrolled list (with the taller Chinese font); the edge fades and the row is whole once scrolled into view, as home_foryou" },
	{ kind = "clipped", screen = "^home_empty_more/folded$", key = "^Home%.lua:469%(Tokens%.lua%) ", detail = "view Home%.lua:%d+ Frame %(bottom", reason = "(2.8.1) empty Ride home with More menu open at 2662x2089 scale x2.2: the wanted block below the open menu reaches the scrolled clip's bottom edge; whole once scrolled into view" },
	{ kind = "clipped", screen = "^simple_home_empty_more/folded$", key = "^Home%.lua:469%(Tokens%.lua%) ", detail = "view Home%.lua:%d+ Frame %(bottom", reason = "(2.8.1) Simple empty Ride home with More menu open at 2662x2089 scale x2.2: the wanted block below the open menu reaches the scrolled clip's bottom edge; whole once scrolled into view" },
	{ kind = "clipped", screen = "^home_foryou_3/folded$", key = "^Home%.lua:%d+%(Tokens%.lua%) title", detail = "view Home%.lua:%d+ Frame %(bottom", reason = "(2.8.1) zhCN, zhTW: the OpenMap hint row is the last row of the same scrolled list on Ride home and its two-line Chinese title reaches the list's bottom edge; the edge fades and it is whole once scrolled into view" },
	{ kind = "clipped", screen = "^home_folded_usual_foryou/folded$", key = "^Home%.lua:%d+%(Tokens%.lua%) title", detail = "view Home%.lua:%d+ Frame %(bottom", reason = "esES, esMX: the OpenMap hint row is the last row of the scrolled list on Ride home and its two-line Spanish title reaches the list's bottom edge; the edge fades and it is whole once scrolled into view, as home_foryou_3" },

	-- (design 2, C: the header's buttons lie over the pages, the tab bar is under them)
	{ kind = "boxes", screen = "^finding", detail = "half over Ride%.lua:%d+ Frame", reason = "Waiting for the driver: the window's round buttons lie over the top right corner of the radar's square holder; the rings are round and do not reach it" },
	{ kind = "chrome", screen = "^finding", key = "^Ride%.lua:%d+ Frame", reason = "Waiting for the driver: the radar's square holder (see above)" },
	{ kind = "boxes", screen = "^confirm_dial_low", detail = "half over Confirm%.lua:%d+ Frame", reason = "Confirm, the destination far to the top right of the map strip: the destination pin is part of the map the buttons lie on" },
	{ kind = "chrome", screen = "^confirm_dial_low", key = "^Confirm%.lua:%d+ Frame", reason = "the destination pin on the map strip (see above)" },
	{ kind = "clipped", key = "^Rows%.lua:%d+", detail = "view Build%.lua:%d+%(Forms%.lua%) scroll %(bottom", reason = "the driver's queue is a scrolled list: since its page starts under the window's buttons (44 lower) the tour's last row crosses its bottom edge, as in any scrolled list" },
	{ kind = "clipped", key = "^Earnings%.lua:%d+%(Tokens%.lua%) days%.", detail = "view Draw%.lua:%d+%(Forms%.lua%) Frame %(bottom", reason = "the wide Drive page's side pane (Draw.lua sidePane: a T.Scroll) holds the title card, today's takings and the heatmap: its last day label is cut by the pane's bottom edge until scrolled; the pane's content height is the sum of every card it lays (Draw.lua: p.scroll:SetContentHeight(y + 6), y including the heatmap's height and the top-window line), so the wheel reaches the end and the label is whole once scrolled into view" },
	{ kind = "clipped", screen = "^crew", key = "^Crew%.lua:%d+", detail = "view Screens%.lua:%d+%(Forms%.lua%) Frame %(bottom", reason = "the Crew page is one long scrolled page (Screens.lua: T.Scroll): with the fair split rows (Casters' part, the rule, Run the setup again) a row at the bottom edge is cut until scrolled; Crew.lua adds every row's height to y and ends with s.scroll:SetContentHeight(y + 10), so the wheel reaches the last row whole" },
	{ kind = "clipped", screen = "^earnings", key = "^Earnings%.lua:%d+%(Tokens%.lua%) ", detail = "view Window%.lua:%d+%(Forms%.lua%) scroll %(%a+ by", reason = "(3.0.0) the Earnings page is one scrolled column (UI.Page): the word its top or bottom edge crosses fades out under the soft edge, Scroll for more stands below it, and it is whole once scrolled" },
	{ kind = "clipped", screen = "^shell%.tall/folded$", key = "^Trips%.lua:%d+", detail = "view Trips%.lua:%d+%(Forms%.lua%) scroll %(bottom", reason = "(3.0.0) the gallery's own shot of the tall window: the same scrolled Trips page as ^trips; at window size 1.3 its empty line reaches the bottom edge and is whole once scrolled into view" },
	{ kind = "clipped", screen = "^trips", key = "^Trips%.lua:%d+", detail = "view Trips%.lua:%d+%(Forms%.lua%) scroll %(bottom", reason = "Trips is a scrolled page with a Scroll for your trips cue: since it starts under the window's buttons the first trip row crosses its bottom edge" },
	{ kind = "clipped", screen = "^clickers_tab_", key = "^Clickers%.lua:%d+", detail = "view Clickers%.lua:%d+%(Forms%.lua%) scroll %(bottom", reason = "(3.0.0) the Clickers tab is one scrolled page: with the switch, the offers and the clickers available a row crosses its bottom edge; the edge fades and the row is whole once scrolled into view" },

	-------------------------------------------------------------------------
	-- known: real (or likely real) problems found by the first sweep on 20 Nov (master 68ff797), reported to the lead
	-------------------------------------------------------------------------

	-- (job 2885, #238) text the real game draws wider than the old fake game did: each one has its issue and a fix PR that removes its line.
	{ kind = "windows", screen = "^toast_longword/", known = "#271: a long-word toast lies over the window's buttons at the real game's measured text width (#238); the fix removes this entry" },
	{ kind = "covered", screen = "^toast_longword/", known = "#271: a long-word toast lies over the window's buttons at the real game's measured text width (#238); the fix removes this entry" },

	-- the word rule (tests/layout/words.lua): shots over their word budget on 22 Nov, the most words at any size.
	-- Delete an entry when its rewrite lands (the rule then guards it). Never raise a budget to hide a shot.
	{ kind = "words", screen = "^bird/", known = "17 words today, budget 12: waits for its rewrite (the word rule, plan 3)" },
	-- (2.9.0) the settings_drive_size scene is the first to scroll Driving down to these older rows in the nine languages:
	-- the Lock the big button row's name under its Reset place pill (frFR, esES) and the Test pill's word (koKR), both as on main
	{ kind = "under", screen = "^settings_drive_size/", what = "^Rows%.lua:%d+%(Tokens%.lua%) label ", detail = "Rows%.lua:%d+%(Widgets%.lua%) Button", known = "older Driving rows, untouched by the size rows: the Lock the big button name runs under Reset place in French and Spanish" },
	{ kind = "cut", screen = "^settings_drive_size/", what = "^Pages%.lua:%d+%(Tokens%.lua%) label ", known = "older Driving row, untouched by the size rows: the Test pill's Korean word is cut" },
	{ kind = "words", screen = "^button_portal/", known = "126 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^button_summoning/", known = "123 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^button_waiting/", known = "128 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^pay_trade/", known = "43 words today, budget 40: the rider's pay page with the trade open (job 2858's new tour screen); waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^chat_home/", known = "74 words today, budget 70: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^confirm/", known = "53 words today, budget 40: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^confirm_guild/", known = "63 words today, budget 40: confirm/ with a guild driver (2.8.2), the same card; waits for confirm's rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^gold_", reason = "time is gold (2.7.0): the fly-then-ride figures, the saving, its worth, the gold per minute, the verdict and the player's rate are all asked for, as in the approved wireframe" },
	{ kind = "words", screen = "^confirm_avg", known = "99 words today, budget 40: waits for its rewrite (the word rule, plan 3)" },
	-- (2.9.0) GLOW UP, the rider's scenes (tests/layout/glow_up_rider_screens.lua)
	{ kind = "words", screen = "^confirm_glow/", known = "as confirm/ (53-54 words today, budget 40): the request card waits for its rewrite (the word rule, plan 3); the GLOW UP badge itself adds no word" },
	-- (2.9.2) New top driver ranks (tests/layout/top_ranks_screens.lua)
	{ kind = "words", screen = "^confirm_top_ranks", known = "as confirm/ (53+ words today, budget 40): the request card waits for its rewrite (the word rule, plan 3)" },
	-- (2.9.0) GLOW UP, the driver's and settings scenes (tests/layout/glow_up_screens.lua)
	{ kind = "words", screen = "^settings_glow/", reason = "(2.9.0) the Settings page with the two GLOW UP rows under the two BALLER shades rows (brief section 7): the rows' words are the brief's, and Settings pages are counted whole" },
	{ kind = "words", screen = "^console_glow/", reason = "(2.9.0) the Drive console with the GLOW UP chip's tooltip open (the whole meter, brief section 7): the tooltip's lines are counted with the console's words" },
	{ kind = "words", screen = "^done_glow/", reason = "(2.9.0) the GLOW UP row under the thank-you card is the brief's (section 5): its one line (\"Your tip took Mia to GLOWING\", 6 words) takes done_paid's 39 words to 45" },
	{ kind = "words", screen = "^confirm_dial", known = "123 words today, budget 40: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^confirm_usual_", known = "140 words today, budget 40: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^console_open/", known = "125 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^console_last_ride", known = "console_open clone with Last ride status strip (82 folded / 130 unfolded): waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^console_lead_whispered", known = "console_open clone with Whispered lead status (14a): waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^console_stay_busy", known = "console_open clone with quiet stay card and Just 10 more minutes offer (86 folded / 132 unfolded): waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^console_stay_done", known = "console_open clone with quiet stay card and ten-minute end summary (82 folded / 134 unfolded): waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^console_summon", known = "135 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^crew/", known = "122 words today, budget 70: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^crew_noanswer_long/", known = "77 words today, budget 70: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^customers/", known = "157 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^customers_serve/", known = "the Customers screen's word count over its budget (as ^customers/), plus the six words of the Don't serve again until pill (design 4, H): waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^note_serve/", known = "the Note sheet's word count over its budget (as ^note/), plus the six words of the Don't serve again until pill (design 4, H): waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^settings_driving/", known = "88 words, budget 70: the two quiet lines of what Wuber won't do (quick wins; the author's own picks of 22 Nov, 25 and 22 words) stand on this page: the author's words are never shortened, so the page is over its budget until he moves them or lets them stand (FOR-TESTCHAR, Design round 4)" },
	{ kind = "words", screen = "^settings_opened/", known = "88 words, budget 70: the two quiet lines of what Wuber won't do (quick wins; the author's own picks of 22 Nov, 25 and 22 words) stand on this page: the author's words are never shortened, so the page is over its budget until he moves them or lets them stand (FOR-TESTCHAR, Design round 4)" },
	{ kind = "words", screen = "^settings_invite/", known = "82 words, budget 70: the two quiet lines of what Wuber won't do (quick wins; the author's own picks of 22 Nov, 25 and 22 words) stand on this page: the author's words are never shortened, so the page is over its budget until he moves them or lets them stand (FOR-TESTCHAR, Design round 4)" },
	{ kind = "words", screen = "^settings_invite_warning/", known = "88 words, budget 70: the two quiet lines of what Wuber won't do (quick wins; the author's own picks of 22 Nov, 25 and 22 words) stand on this page: the author's words are never shortened, so the page is over its budget until he moves them or lets them stand (FOR-TESTCHAR, Design round 4)" },
	{ kind = "words", screen = "^simple_settings_driving/", known = "76 words, budget 70: the two quiet lines of what Wuber won't do (quick wins; the author's own picks of 22 Nov, 25 and 22 words) stand on this page: the author's words are never shortened, so the page is over its budget until he moves them or lets them stand (FOR-TESTCHAR, Design round 4)" },
	{ kind = "words", screen = "^customers_mail/", known = "203 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^customers_queued/", known = "155 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^demand/", known = "145 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^earnings/", known = "71 words folded (budget 70), 138 unfolded (budget 120): version 3 keeps every number the page had, and unfolded more of them are in sight at once" },
	{ kind = "words", screen = "^earnings_heatmap/", known = "132 words unfolded, budget 120: the same page, scrolled" },
	{ kind = "words", screen = "^finding_grouped/", known = "141 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^float_", known = "59 words today, budget 40: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^home_usual/", known = "141 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^inflight/", known = "79 words today, budget 12: this shot counts all of Home beside the card; the card alone is held to 20 by its gallery scene (inflight.air, inflight.air_long)" },
	{ kind = "words", screen = "^menu_chat/", known = "116 words today, budget 70: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^messages/", known = "132 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^messages_edit/", known = "132 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^messages_line_", known = "94 words today, budget 70: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^note/", known = "86 words today, budget 70: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^pass_driver/", known = "127 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^pass_rider/", known = "42 words today, budget 40: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^rank_card/", known = "57 words today, budget 12: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^rank_own/", known = "130 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^pay/", known = "41 words today, budget 40: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^pay_part/", known = "113 words today, budget 40: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^pvp/", known = "128 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "cut", screen = "^tip_whole", key = "^Rows%.lua:%d+", reason = "design round 4: the scene gives one rider a name too long for its place on purpose, to show the hover tip carrying the name whole" },
	{ kind = "words", screen = "^tip_", reason = "design round 4: the scenes show the console (row_marks, itself over its budget until its rewrite) with a tooltip up; tip_long picks the tip with the MOST words on purpose, to see it wrap. Hover text is read on demand, one tip at a time" },
	{ kind = "words", screen = "^row_marks/", known = "125 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^settings/", known = "129 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^settings_check_long/", known = "158 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^settings_sending/", known = "133 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^settings_undo/", known = "82 words today, budget 70: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^settings_undo_news/", known = "112 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^settings_whispers/", known = "97 words today, budget 70: Settings > Driving scrolled to the two whisper choices shows five rows of words the driver chose to open; waits for the Settings rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^sheet_places/", known = "88 words today, budget 70: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^tipcard/", known = "59 words today, budget 12: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^tracker/", known = "46 words today, budget 40: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^tracker_guild/", known = "46 words today, budget 40: tracker/ on a guild ride (2.8.2), the same screen; waits for tracker's rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^whatsnew/", known = "101 words today, budget 12: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^whatsnew_list/unfolded", known = "177 words today, budget 150 (Reading): in a whole sweep the unfolded phone's own words stand behind the list card (the card itself is three lines); on its own (--screen whatsnew_list) the shot is clean. Test configuration, not the card's text" },
	{ kind = "words", screen = "^wrapped/", known = "66 words today, budget 40: waits for its rewrite (the word rule, plan 3)" },
	-- (2.5.1) tests/layout/clickers_offline_screens.lua (tests/layout/f3_j_screens.lua)
	{ kind = "words", screen = "^console_close_%a+/folded", reason = "the folded Drive console open with nobody waiting: the empty card, the close-window caption (2.5.1) and the big button's two lines, 75 to 80 words against 70; the console is a working page (console_open is over its budget too) and waits for its rewrite with it (the word rule, plan 3)" },
	{ kind = "words", screen = "^console_close_keep/unfolded", known = "124 words today, budget 120: waits for its rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^console_close_line/unfolded", reason = "the unfolded Drive console open with nobody waiting and the Whisper back chip (2.6.3 step 14d, maintainer approved): 122 words against 120; waits for the console rewrite with console_close_keep (the word rule, plan 3)" },
	{ kind = "words", screen = "^console_pause_crew", reason = "the Drive console open and paused for the crew: no words were added or changed, and like console_open and console_close_* it is over the Working word budget today (88 folded, 125 unfolded) waiting for the console rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^reach_", reason = "the check sheet of 'Can riders see you?' (a draft for the maintainer's yes on the look) drawn over the console: the words of the console under the dim (it is over the Working budget today, see console_open) plus the sheet's six rows and its fix card; the sheet itself reads like the other sheets" },
	{ kind = "cut", screen = "^reach_", what = "^Rows%.lua:%d+%(Tokens%.lua%) what ", detail = "cut short", reason = "deDE at 3840 x 2160: a rider row's status words (' · gelandet') under the check sheet's dim, cut by the existing rider row (Rows.lua), not by the check sheet; the console_open shot never reaches that state; the rider row's width is a separate fix" },
	{ kind = "words", screen = "^console_on_call/folded", reason = "the folded Drive console open with crew on call and the Whisper back chip (2.6.3 step 14d, maintainer approved): 71 words against 70; waits for the console rewrite with console_open and console_close_* (the word rule, plan 3)" },
	{ kind = "clipped", screen = "^home_channel_empty/folded$", key = "^Home%.lua:%d+%(Tokens%.lua%) ", detail = "view Home%.lua:%d+ Frame %(bottom", reason = "zhCN: the empty Ride home with the line while Wuber is off its own channel is taller than the clip and scrolls; whole once scrolled into view, as home_eats_*" },
	{ kind = "words", screen = "^console_channel_", reason = "the Drive console with the line while Wuber cannot get on its own channel (a draft for the maintainer's yes on the words): 11 to 13 words more, only while that is so; the console is at or over the Working budget without them and waits for the console rewrite with console_open and console_close_* (the word rule, plan 3)" },
	{ kind = "words", screen = "^console_choose_elsewhere/", reason = "(2.9.2 A1) the Drive console with the Choose-elsewhere notice (12 words more only when Choose differs from where the driver stands): the console is at or over the Working budget without it and waits for the console rewrite with console_open and console_close_* (the word rule, plan 3)" },
	{ kind = "words", screen = "^console_waiting_room", reason = "the folded Drive console open with the waiting-room pill on the empty card (2.6.3 step 02b, maintainer yes 11 Dec): 76 words against 70; waits for the console rewrite with console_open and console_close_* (the word rule, plan 3)" },
	{ kind = "clipped", screen = "^console_close_%a+/unfolded", key = "^Build%.lua:%d+%(Tokens%.lua%) ", detail = "view Build%.lua:%d+%(Forms%.lua%) scroll %(bottom", reason = "the Drive console's page scrolls in the wide view too: with the close-window caption (2.5.1) under the empty card the page is a little longer than its view, and the view's bottom edge crosses the next heading (Messages) as on the folded console; whole once scrolled" },
	{ kind = "words", screen = "^where_to_drive/", reason = "the closed Drive console with \"Where to drive now\" (2.8, a draft for the maintainer's yes on the look and words): 74 words against 70 folded and 123 against 120 unfolded (in the whole sweep) with the longest place name, only while two or more riders want a place nobody serves; waits for the console rewrite with console_open and console_close_* (the word rule, plan 3)" },
	-- the Drive console's "Left before the summon" card (tests/layout/left_early_screens.lua)
	{ kind = "clipped", screen = "^stow_list/", key = "^List%.lua:%d+%(Tokens%.lua%) ", detail = "view List%.lua:%d+%(Forms%.lua%) Frame %(bottom", reason = "the Passenger list scrolls: eight creatures are longer than the page, so a line can lie across the view's bottom edge; whole once scrolled" },
	{ kind = "clipped", screen = "^console_left_early/unfolded", key = "^Build%.lua:%d+%(Tokens%.lua%) ", detail = "view Build%.lua:%d+%(Forms%.lua%) scroll %(bottom", reason = "the Drive console's page scrolls in the wide view too: with the Left before the summon card (two riders) above the empty card the page is longer than its view, and the view's bottom edge crosses the Waiting for riders heading, as console_close_* do; whole once scrolled" },
	-- (2.5.3) the 2.5.3 What's new card (tests/layout/f3_j_screens.lua)
	{ kind = "words", screen = "^whatsnew_list_253/unfolded", reason = "as whatsnew_list/unfolded: in a whole sweep the unfolded phone's own words stand behind the list card (the card itself is three lines). Test configuration, not the card's text" },
	-- (2.6.0) the 2.6.0 What's new card (tests/layout/f3_j_screens.lua)
	{ kind = "words", screen = "^whatsnew_list_260/unfolded", reason = "as whatsnew_list/unfolded: in a whole sweep the unfolded phone's own words stand behind the list card (the card itself is three lines). Test configuration, not the card's text" },
	-- (2.6.4) the 2.6.4 What's new card (tests/layout/f3_j_screens.lua)
	{ kind = "words", screen = "^whatsnew_list_264/unfolded", reason = "as whatsnew_list/unfolded: in a whole sweep the unfolded phone's own words stand behind the list card (the card itself is three lines). Test configuration, not the card's text" },
	-- (2.6.5) the 2.6.5 What's new card (tests/layout/f3_j_screens.lua)
	{ kind = "words", screen = "^whatsnew_list_265/unfolded", reason = "as whatsnew_list/unfolded: in a whole sweep the unfolded phone's own words stand behind the list card (the card itself is three lines). Test configuration, not the card's text" },
	-- (2.7.0) the 2.7.0 What's new card (tests/layout/f3_j_screens.lua)
	{ kind = "words", screen = "^whatsnew_list_270/unfolded", reason = "as whatsnew_list/unfolded: in a whole sweep the unfolded phone's own words stand behind the list card (the card itself is three lines). Test configuration, not the card's text" },
	-- (2.7.5) the 2.7.5 What's new card (tests/layout/f3_j_screens.lua)
	{ kind = "words", screen = "^whatsnew_list_275/unfolded", reason = "as whatsnew_list/unfolded: in a whole sweep the unfolded phone's own words stand behind the list card (the card itself is three lines). Test configuration, not the card's text" },
	-- (2.9.2) the 2.9.2 What's new card (tests/layout/f3_j_screens.lua)
	{ kind = "words", screen = "^whatsnew_list_292/unfolded", reason = "as whatsnew_list/unfolded: in a whole sweep the unfolded phone's own words stand behind the list card (the card itself is three lines). Test configuration, not the card's text" },
	{ kind = "words", screen = "^wrapped_summary/", known = "71 words today, budget 40: waits for its rewrite (the word rule, plan 3)" },
	-- (text fit group 4) pictures as obstacles (tests/layout/engine.lua E.ART): the overlaps found when the rule came in
	{ kind = "art", key = "^Screens%.lua:%d+.- over portal", known = "note: the art rule (plan 3.1, text fit group 4) found this text over a picture on the code of 5 Dec 2026; the screen that draws it moves the words clear of the picture and removes this entry" },
	{ kind = "art", key = "^Screens%.lua:%d+.- over hourglass", known = "note: the art rule (plan 3.1, text fit group 4) found this text over a picture on the code of 5 Dec 2026; the screen that draws it moves the words clear of the picture and removes this entry" },
	{ kind = "art", key = "^Tips%.lua:%d+.- over badge_", known = "tip card: the art rule (plan 3.1, text fit group 4) found this text over a picture on the code of 5 Dec 2026; the screen that draws it moves the words clear of the picture and removes this entry" },
	{ kind = "art", key = "^Sheets%.lua:%d+.- over wisp_swarm", known = "sheet head: the art rule (plan 3.1, text fit group 4) found this text over a picture on the code of 5 Dec 2026; the screen that draws it moves the words clear of the picture and removes this entry" },
	{ kind = "art", key = "^Sheets%.lua:%d+.- over hourglass", known = "row menu: the art rule (plan 3.1, text fit group 4) found this text over a picture on the code of 5 Dec 2026; the screen that draws it moves the words clear of the picture and removes this entry" },
	{ kind = "art", key = "^Bug%.lua:%d+.- over soulshard", known = "bug report: the art rule (plan 3.1, text fit group 4) found this text over a picture on the code of 5 Dec 2026; the screen that draws it moves the words clear of the picture and removes this entry" },
	{ kind = "art", key = "^Bug%.lua:%d+.- over crest", known = "bug report done: the art rule (plan 3.1, text fit group 4) found this text over a picture on the code of 5 Dec 2026; the screen that draws it moves the words clear of the picture and removes this entry" },
	{ kind = "art", key = "^Bug%.lua:%d+.- over portal", known = "bug report: the art rule (plan 3.1, text fit group 4) found this text over a picture on the code of 5 Dec 2026; the screen that draws it moves the words clear of the picture and removes this entry" },
	-- (2.6.2 step 14) empty Ride home below the Wuber Eats card scrolls in the folded view when the stack exceeds the clip
	{ kind = "clipped", screen = "^home_eats_.*/folded$", key = "^Home%.lua:%d+%(Tokens%.lua%) ", detail = "view Home%.lua:%d+ Frame %(bottom", reason = "empty Ride home below the Wuber Eats card scrolls in the folded view when the stack is taller than the clip; whole once scrolled into view" },
	{ locale = "zhCN", kind = "clipped", screen = "^home_eats_on/unfolded$", key = "^Home%.lua:%d+%(Tokens%.lua%) ", detail = "view Home%.lua:%d+ Frame %(bottom", reason = "(3.0.0) zhCN: the same scrolling list in the wide window: the line while Wuber looks for drivers lies across its lower edge; whole once scrolled into view. The new Ride home (claude/300-home) takes this entry out" },
	-- (2.8.0 release fix) the order screen opened inside Ride home's list (tests/layout/eats_screens.lua home_eats_order): the list
	-- scrolls itself so the gold Order button stands whole and clear of the edge fades (tests/eats/order_fold_test.lua); at the
	-- normal size the screen is taller than the list, so a line of it can lie across an edge. Only the screen's text lines (Tokens),
	-- never the Order button's own label
	{ kind = "clipped", screen = "^home_eats_order/", key = "^Shop%.lua:%d+%(Tokens%.lua%) ", detail = "view Home%.lua:%d+ Frame", reason = "the Wuber Eats order screen in Ride home's scrolled list: the list brings Order into view, and a line above or under it can lie across the list's edge (the edge fades) as in any scrolled list; whole once scrolled" },
	{ kind = "words", screen = "^settings_guild_seen/", reason = "(2.8.2) Settings > Driving opened at What riders see about you with Guild rides on the house on (tests/layout/guild_house_screens.lua): the privacy block says in full what others can see, about 220 words that are never shortened, so the shot is 273 folded and 292 unfolded against 70 and 120; the same page as settings_driving, which waits for the Settings rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^settings_helper_outdated/unfolded", reason = "Settings > Driving scrolled to List me with the outdated Wuber Helper line (2.6.4 step 07h, maintainer yes 11 Dec 2026): 125 words against 120; waits for the Settings rewrite (the word rule, plan 3)" },
	{ kind = "words", screen = "^home_helper_[en]", reason = "(2.8.2; 2.9.0 home_helper_nolist) Rider home with the phone's signal tip up, the Wuber Helper's list for another realm type or side (tests/layout/helper_elsewhere_screens.lua): the folded home alone is 57 words, the tip adds about 47 (deDE 106 and 115 in all, budget 70). Hover text is read on demand, one tip at a time, as the tip_ scenes" },
	{ kind = "words", screen = "^pioneer_credits", reason = "the Settings Pioneer credits page (pioneer_credits and pioneer_credits_one, 2.6.4 step 04c, maintainer's yes of 11 Dec): waits for its rewrite (the word rule, plan 3)" },
	-------------------------------------------------------------------------
	-- (the gallery) the "outside" kind, tests/layout/inside.lua: what stands past its card or window on purpose. New screens add
	-- nothing here: a declared screen has its own allow list (tests/gallery/README.md)
	-------------------------------------------------------------------------
	{ kind = "outside", key = "^Phone%.lua:%d+.- outside WuberFrame$", detail = "^[12]%d past the [tb]", reason = "the phone's status bar and home indicator stand on the phone's body, which is drawn round the window" },
	{ kind = "outside", key = "^Phone%.lua:%d+ Frame outside Phone%.lua:%d+ Frame$", detail = "^2%d past the left", reason = "the signal bars hang left of the battery that places them, both in the status bar" },
	{ kind = "outside", key = "^Home%.lua:%d+ Button outside Home%.lua:%d+%(Tokens%.lua%) Frame$", detail = "^14 past the top", reason = "the handle that drags Home's sheet reaches over its top edge, so it is easy to take hold of" },
	{ kind = "outside", key = "^Ride%.lua:%d+%(Widgets%.lua%) Button outside Ride%.lua:%d+%(Tokens%.lua%) Frame$", detail = "past the bottom", reason = "the BALLER MODE button hangs under the pay card, on the ride screen's own ground" },
	{ kind = "outside", screen = "^pay", key = "^Pay%.lua:%d+ Frame outside Ride%.lua:%d+%(Tokens%.lua%) Frame$", detail = "past the bottom", reason = "the five-star sign on the BALLER MODE row, which hangs under the pay card (above)" },
	{ kind = "outside", key = "^Done%.lua:%d+ Frame outside Done%.lua:%d+%(Tokens%.lua%) Frame$", detail = "^34 past the top", reason = "the driver's round portrait stands half over the rating card's top edge" },
	{ kind = "outside", key = "^Ride%.lua:%d+%(Effects%.lua%) Frame outside Ride%.lua:%d+ Frame$", reason = "the portal's glow spreads past the portal, over the ride screen" },
	{ kind = "boxes", key = "^Wrapped%.lua:%d+%(Forms%.lua%) tag", detail = "half over Trips%.lua:%d+%(Effects%.lua%) Frame", reason = "(3.0) the Wrapped chip stands in the free corner beside the round portal of Trips, over the portal's square frame, not over its picture" },
	-- real, found by this kind on its first run (22 Dec 2026), in translations with the languages pass's margin only: the 3.0 screen fixes it and
	-- removes the entry
	{ kind = "outside", locale = "deDE,ruRU,koKR,zhCN", key = "^Button%.lua:%d+%(Tokens%.lua%) title outside Console%.lua:%d+ hero$", known = "the big button in the Drive tab: when the line under it wraps, its title is lifted onto the top edge of the console's card" },
	{ kind = "outside", locale = "deDE,frFR,esES,esMX,ptBR,ruRU,koKR,zhCN,zhTW", key = "^ThemePicker%.lua:%d+%(Widgets%.lua%) buttons%.%d+ cut at the side$", known = "Settings, Size: the last button of the strip Small / Medium / Large / Fit my screen is cut off at the side" },
	{ kind = "outside", locale = "deDE,frFR,esES,esMX,ptBR,ruRU,koKR,zhCN,zhTW", key = "^ThemePicker%.lua:%d+%(Widgets%.lua%) Frame outside Rows%.lua:%d+%(Forms%.lua%) wuberRows$", known = "Settings, the theme's effects (Off / Low / Medium / High) and Size (Small / Medium / Large / Fit my screen): the strip is wider than its card" },
	{ kind = "outside", locale = "deDE,frFR,esES,esMX,ptBR,ruRU,koKR,zhCN,zhTW", key = "^ThemePicker%.lua:%d+%(Widgets%.lua%) Button outside Rows%.lua:%d+%(Forms%.lua%) wuberRows$", known = "Settings, the window's width: Reset beside the strip reaches past its card" },
	{ kind = "outside", locale = "deDE,frFR,esES,esMX,ptBR,ruRU,koKR,zhCN,zhTW", key = "^Moments%.lua:%d+%(Widgets%.lua%) Button outside Moments%.lua:%d+%(Forms%.lua%) card$", known = "the Pioneer claim card's button hangs under the card when its words wrap" },
	{ kind = "outside", locale = "deDE,frFR,esES,esMX,ptBR,ruRU,koKR,zhCN,zhTW", key = "^Rows%.lua:%d+%(Widgets%.lua%) Frame outside Rows%.lua:%d+%(Forms%.lua%) Frame$", known = "Settings, How whispers leave: the strip is wider than its card" },
}
-- (language simulation) the known problems of the languages pass: tests/layout/allow_languages.lua, entries with locale = "xxYY"
do
	local here = (debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/"):match("^(.*)/[^/]*$")) or "."
	local chunk = loadfile(here .. "/allow_languages.lua")
	for _, e in ipairs(chunk and chunk() or {}) do LIST[#LIST + 1] = e end
end
return LIST
