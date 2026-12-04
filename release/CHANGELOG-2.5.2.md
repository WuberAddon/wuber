# Wuber 2.5.2

This is everything since Wuber 2.5.1 (the v2.5.1 tag), newest first. Nothing here is in 2.5.1. These changes have passed the automatic tests in the test game; they have not all been tried in the real game yet.

**Upgrading from 2.5.1: a `/reload` is enough.** This update adds no new addon files; it only changes files that 2.5.1 already has. (A full game restart is only needed when an update adds files.)

## What changes, and what is on by default
- **No new settings.** Nothing new switches itself on, and no setting changes its default.

## For drivers
- **Clickers see their own share without Advanced mode.** A crew member who clicks the portal now sees their own share of this shift's gold on Earnings in Simple mode, so clickers no longer have to ask the Warlock what they earned. Advanced still shows everyone's share. The Warlock who runs the crew sees no change. (#174)

## For everyone
- **A public "tp" ask now counts like "summon".** "wtb tp to uc" is a buyer, and "wts tp uc" is a seller. Before, a public ask that said "tp" instead of "summon" was not counted at all. (#337)
- **Whole words on a few buttons in other languages.** In German, French, Spanish, Portuguese, Russian, Korean and Chinese, the crew offer's "Hide them", the Drive tab's Open, Pause and Advertise row and the Whisper button under "Heard in chat" now show their whole words and can be clicked. In some languages the Drive tab's Open, Pause and Advertise row now takes two lines. English is unchanged.
- **What's new card:** a short card after the update lists the first two changes, in all nine languages.

## Translations
- The two new card lines are machine translated in all nine languages; corrections are welcome (see "Translations" in CONTRIBUTING.md).

## Known limits
- The button changes for other languages were measured with the test game's font sizes; they have not been seen on a real client in every language.
- In the offline layout check, the first line of the 2.5.2 What's new card is reported cut in Simplified Chinese, because the test game wraps text only at spaces (the 2.5.1 card's line is reported the same way). How it wraps on a real Chinese client has not been seen.

## Maintainer notes (not for players; not copied to CurseForge)
- Words that need the maintainer's yes: the What's new card for 2.5.2 (two new lines, machine translated into the nine languages).
