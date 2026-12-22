-- Allowed layout problems of the languages pass of the layout check (tools/layout-check.lua --locales, a full run's "languages" pass,
-- --languages-only). Merged into tests/layout/allow.lua; locale = the client language the entry is for. Only INTENDED overlaps go here
-- (reason = ...), and the few known problems that show only when the tour is cut short by --screen (it then starts at another screen
-- and reaches another state), which the known list cannot hold because the full pass never sees them (known = ...).
-- The known problems of the full pass (real, not fixed yet) are on the text fit gate's known list, tests/locale/fit_known.lua: keyed by
-- language, shot and the label's source line, and a listed line that passes fails the run, so that list only shrinks (tests/look260/f6_english_fit_test.lua holds the most it may ever
-- hold). A line is never added there to turn a gate green. The entries the
-- first sweep of the language simulation wrote here (4 Dec 2026) moved there, measured with the languages pass's margin.
return {
	{ locale = "zhCN", kind = "under", what = "^ListBar%.lua:%d+%(Tokens%.lua%) label \".*\"$", detail = "^partly under ListBar%.lua:%d+%(Forms%.lua%) tag \".*\"",
		known = "zhCN, only in a tour started at home (--screen home): a usual-route label runs under its tag; the full languages pass does not reach that state" },
	{ locale = "zhCN,zhTW", kind = "spill", what = "^FlightPins%.lua:%d+%(Tokens%.lua%) FontString \".*\"$", detail = "^runs out of FlightPins%.lua:%d+%(Tokens%.lua%) bg",
		known = "zhCN, zhTW: the flight price runs out of its pin on home in a tour started at home (--screen home); the full pass has it on other shots (tests/locale/fit_known.lua)" },
	{ locale = "ruRU", kind = "clipped", screen = "^console_left_early/folded", what = "^Draw%.lua:%d+%(Tokens%.lua%) label ", detail = "^cut by its view Build%.lua:%d+%(Forms%.lua%) scroll %(bottom",
		reason = "ruRU folded: the Drive console's page scrolls; with the Left before the summon card (two riders, tests/layout/left_early_screens.lua) above the empty card the view's bottom edge crosses the second row's Block and Dismiss pills; whole once scrolled" },
	-- (2.7.0, job 5357) Earnings names the days beside each per-hour figure and adds the week's best hour: a few words over
	{ locale = "ruRU,frFR,esES,esMX,ptBR", kind = "words", screen = "^earnings_thanks/folded", reason = "Earnings' best-hour line and the span words (the maintainer's ask of 14 Dec): 71 to 73 words against 70; waits for the Earnings rewrite (the word rule, plan 3)" },
	{ locale = "ptBR", kind = "words", screen = "^earnings_tips/unfolded", reason = "the same new lines: 123 words against 120; waits for the Earnings rewrite (the word rule, plan 3)" },
	{ locale = "koKR", kind = "clipped", screen = "^earnings[%a_]*/unfolded", what = "^Earnings%.lua:%d+%(Tokens%.lua%) ", detail = "%(bottom", reason = "koKR unfolded: the right pane scrolls; the box now shows the best square's two lines before a tap, so Tonight's goal under the grid crosses the view's bottom edge; whole once scrolled" },
	{ locale = "frFR", kind = "clipped", screen = "^simple_settings_driving/folded", what = "^Panel%.lua:%d+%(Tokens%.lua%) FontString ", detail = "view Panel%.lua:%d+", reason = "frFR folded: the same Settings scrolled list in Simple view (as allow.lua ^settings and ^simple_settings_driving/); longer French labels above push the badge name across the scroll view's bottom edge by 6 px, whole once scrolled" },
}
