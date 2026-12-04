# Wuber 2.5.1

This is everything since Wuber 2.5.0 (the v2.5.0 tag), newest first. Nothing here is in 2.5.0. These changes have passed the automatic tests in the test game; they have not all been tried in the real game yet.

**Upgrading from 2.5.0: a `/reload` is enough.** This update adds no new addon files; it only changes files that 2.5.0 already has. (A full game restart is only needed when an update adds files.)

## What changes, and what is on by default
- **Nothing new switches itself on.** The one new setting, "Keep driving with clickers offline", is off by default. With it off, the crew rule works exactly as in 2.5.0.
- **The crew rule is the same:** in sell mode Wuber still lists you only while 2 others in your group can click the portal.

## For drivers
- **A clicker who relogs no longer looks like a hard stop.** A crew member who logs out stays in your group, offline, so Wuber pauses you until they are back (nobody can click the portal for them). Before, the Drive screen and the Ready checklist said "Open needs 2 others in your group to click the portal: invite them from Crew." during that gap, although they were still in the group. They now say "Waiting for <name> to come back online: driving goes on by itself.", and driving goes on by itself within a second of them coming back online. A ride already going on keeps its driver (the rider sees you as paused, not gone). A clicker who left the group still gets the "invite them from Crew" line, because they need an invite. Your own relog keeps Open on.
- **You can close the Wuber window while you host.** Under "Waiting for riders" the Drive tab now says "You can close this window. The big button stays on screen and keeps hosting." With Settings, Drive, "Big button on screen: Only in Wuber" the button goes with the window, so it says "Keep this window open to summon. The big button is set to show only in Wuber." instead.
- **New setting for power users, off by default: "Keep driving with clickers offline".** It is in Settings, Driving, and shows in Advanced mode (under "Pause driving when I am away, in an instance or on a flight"). With it on, while every missing clicker is a crew member who is in your group but logged out, Wuber stays open and takes riders. Riders see you as busy, never as open, so nobody is promised a summon right away, and the automatic reply to public requests is not sent. Nothing is summoned until enough of your crew can click the portal. The Drive screen and the Ready checklist say "Clickers offline: log in <names> to summon riders.", and it all goes on by itself once they are online. A clicker who left the group still pauses you, as before. With the setting off, nothing changes. Every crew window holds the same way: a crew Warlock's own Wuber follows the runner's setting, so it never starts a summon while too few of you can click. A crew member still on Wuber 2.5.0 does not know the setting and will not hold, so update every crew window to 2.5.1 before you turn it on.

## For everyone
- **What's new card:** a short card after the update lists these three changes, in all nine languages.

## Translations
- The new lines are machine translated in all nine languages; corrections are welcome (see "Translations" in CONTRIBUTING.md).

## Known limits
- In the offline layout checks, the big button's second line is still cut short for two of the new lines: in Russian the "Clickers offline: log in <names>" and "Waiting for <name> to come back online" lines, and in Simplified Chinese the "Clickers offline: log in <names>" line (that line of the big button is one line in every language, and other long lines are cut there too). The close-window caption under "Waiting for riders" now wraps in Russian, Korean and Chinese; in Simplified Chinese the offline check still reports it cut, because the test game wraps text only at spaces. How the new lines wrap on a real client has not been seen in every language.
- A crew member still on Wuber 2.5.0 does not know "Keep driving with clickers offline" and will not hold: update every crew window to 2.5.1 before you turn it on.

## Maintainer notes (not for players; not copied to CurseForge)
- Words that need the maintainer's yes: the What's new card for 2.5.1 (three new lines, machine translated into the nine languages).
