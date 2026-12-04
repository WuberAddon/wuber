# Wuber 2.5.2

This is everything since Wuber 2.5.1 (the v2.5.1 tag), newest first. These changes have passed the automatic tests in the test game; they have not all been tried in the real game yet.

**Upgrading from 2.5.1: a `/reload` is enough.** This update adds no new addon files; it only changes files that 2.5.1 already has. (A full game restart is only needed when an update adds files.)

**Mixed versions:** the rider's new "relogging a clicker" line needs 2.5.2 on both sides (the driver's window sends it, the rider's shows it). A rider on 2.5.1 or earlier sees the ride screen as before.

## What changes, and what is on by default
- **No new settings.** Nothing new switches itself on, and no setting changes its default.
- **The big button's automatic size changes on small game windows** (1280 px wide or less): it stays at 1.0. A size you chose in Settings is kept.

## For drivers
- **Clickers see their own share without Advanced mode.** A crew member who clicks the portal now sees their own share of this shift's gold on Earnings in Simple mode, so clickers no longer have to ask the Warlock what they earned. Advanced still shows everyone's share. The Warlock who runs the crew sees no change. (#174)
- **A smaller big button on small game windows.** Until you choose a size, the big button grew with a small game window, up to 2.2 on a 1280x720 or 960x540 window, so with several game windows on one screen the button and its mini console covered much of each window. On game windows 1280 px wide or less its automatic size now stays 1.0. A size you chose is kept, and wider windows fit as before. This also applies to a single game window that small.

## For riders
- **You are told when the driver is relogging a clicker.** When a driver uses "Keep driving with clickers offline" and your summon waits because one of their clickers is logged out (still in their group), the ride screen now says "<name> is relogging a clicker, so there is a short wait. Your summon starts when they're ready." No time is promised: while the line shows, the place-in-line card drops its countdown. The line goes away when the clicker is back, when the clicker leaves the group, or when the ride ends.
- **The Azeroth Wrapped story closes from its x in the narrow window.** In the folded (narrow) Trips view, a click on the story's own x now closes it. Before, the click went to the window's drag strip: the window moved and the story stayed open. (#288)

## For everyone
- **The minimap icon closes the Wuber window again when the window lies over it.** The icon now sits above the Wuber window, so a window dragged to the top right (likely on a small game window) no longer takes the icon's click. The icon also moves out of the big button's way as soon as the button is placed, so it never lies on the button's face.
- **A public "tp" ask now counts like "summon".** "wtb tp to uc" is a buyer, and "wts tp uc" is a seller. Before, a public ask that said "tp" instead of "summon" was not counted at all. (#337)
- **Whole words on a few buttons in other languages.** In German, French, Spanish, Portuguese, Russian, Korean and Chinese, the crew offer's "Hide them", the Drive tab's Open, Pause and Advertise row and the Whisper button under "Heard in chat" now show their whole words and can be clicked. In some languages the Drive tab's Open, Pause and Advertise row now takes two lines. English is unchanged.
- **What's new card:** a short card after the update lists two of these changes (clickers' own share and "tp" in public chat), in all nine languages.

## Already in 2.5.1, missing from its notes
- **A crew window keeps holding across a /reload.** With "Keep driving with clickers offline" on, a crew Warlock's window now remembers the runner's setting across a /reload or a login, so it holds from its first moment instead of arming a summon for about a second until the runner's settings arrive. With the setting off nothing new is saved and nothing changes. This shipped in the 2.5.1 download, but the 2.5.1 notes did not list it.

## Translations
- The rider's new "relogging a clicker" line and the two new card lines are machine translated in all nine languages; corrections are welcome (see "Translations" in CONTRIBUTING.md).

## Known limits
- The button changes for other languages and the rider's new line were measured with the test game's font sizes; they have not been seen on a real client in every language. The rider's line wraps to two lines in English and three in some languages.
- In the offline layout check, the first line of the 2.5.2 What's new card and parts of the rider's new line are reported cut in Simplified Chinese, because the test game wraps text only at spaces (the 2.5.1 card's line is reported the same way). How they wrap on a real Chinese client has not been seen.
- None of these changes has been tried in the real game yet.

## Maintainer notes (not for players; not copied to CurseForge)
- Words that need the maintainer's yes: the What's new card for 2.5.2 (two lines, machine translated into the nine languages; unchanged since it was first drafted) and the rider's "relogging a clicker" line.
