-- Allowed layout problems of the languages pass of the layout check (tools/layout-check.lua --locales, a full run's "languages" pass,
-- --languages-only). Merged into tests/layout/allow.lua; locale = the client language the entry is for. Only INTENDED overlaps go here
-- (reason = ...), and the few known problems that show only when the tour is cut short by --screen (it then starts at another screen
-- and reaches another state), which the known list cannot hold because the full pass never sees them (known = ...).
-- The full pass has no known problems: its known list (4 Dec 2026, the entries the first sweep wrote here) was emptied by fixing the
-- layout and deleted in 2.6.0 (text fit group 6), so every problem of the full pass fails the gate.
return {
	{ locale = "zhCN", kind = "under", what = "^Home%.lua:%d+%(Tokens%.lua%) label \".*\"$", detail = "^partly under Home%.lua:%d+%(Forms%.lua%) tag \".*\"",
		known = "zhCN, only in a tour started at home (--screen home): a usual-route label runs under its tag; the full languages pass does not reach that state" },
	{ locale = "zhCN,zhTW", kind = "spill", what = "^FlightPins%.lua:%d+%(Tokens%.lua%) FontString \".*\"$", detail = "^runs out of FlightPins%.lua:%d+%(Tokens%.lua%) bg",
		known = "zhCN, zhTW: the flight price runs out of its pin on home in a tour started at home (--screen home); the full pass has it on other shots" },
	{ locale = "ruRU", kind = "clipped", screen = "^console_left_early/folded", what = "^Draw%.lua:%d+%(Tokens%.lua%) label ", detail = "^cut by its view Build%.lua:%d+%(Forms%.lua%) scroll %(bottom",
		reason = "ruRU folded: the Drive console's page scrolls; with the Left before the summon card (two riders, tests/layout/left_early_screens.lua) above the empty card the view's bottom edge crosses the second row's Block and Dismiss pills; whole once scrolled" },
}
