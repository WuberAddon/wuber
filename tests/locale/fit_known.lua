-- The text fit gate's known list: layout problems in the nine languages that are real and not fixed yet.
-- sweep[locale]["<shot> | <the label's source line> | <kind>"] = why: a problem of the layout check's languages pass
--   (tools/layout-check.lua, a full run or --languages-only: each language with its margin, 8% Latin, 15% the stand-in fonts).
--   The source line is the problem's frame name without its words, a row's number as # ("Confirm.lua:247(Tokens.lua) headline").
-- slots[locale]["<file under Wuber/> | <key>"] = why: a kit call whose translation does not fit its typed box
--   (tests/locale/fit_slots_test.lua).
-- A listed line is reported and does not fail while it still fails. The moment it passes it FAILS the gate:
-- "now fits: take it off the list". So the list only shrinks: delete the line in the pull request that makes it fit.
-- A new problem is never added here to make a gate green: fix the layout (the maintainer's rule: never shorten the words).
return {
	sweep = {
	},
	slots = {
	},
}
