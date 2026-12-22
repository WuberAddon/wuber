-- English words of version 3 that no language file has yet. Read by tests/locale/locale_test.lua.
-- The rule of the version 3 plan: on claude/300-base a missing translation is a listed warning, not a failure; on main and on a
-- release branch nothing changes. Players read the English of a listed word until its translation is there.
-- So: the listed words are printed at each run. A listed word that every language has, or that the code no longer uses, is red
-- until its line is taken out. A pull request to main or to a release branch, and every version from 3.0.0 on, needs this list
-- EMPTY. A word that is not listed fails as before.
return {
	"Type something first.",
	"Your own price today. Wuber asks again tomorrow.",
	"They have just moved to another place.",
	"That has just changed. Look again.",
	"Something lies over this button. Close it, then click again.",
	"One moment - click again",
	"Request sent. Click again to cancel.",
}
