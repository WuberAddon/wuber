# Wuber 2.5.3

This is everything since Wuber 2.5.2 (the v2.5.2 tag), newest first. These changes have passed the automatic tests in the test game; they have not all been tried in the real game yet.

**Upgrading from 2.5.2: exit the game completely and start it again once.** This update adds two new addon files (`Wuber/Net/GroupRoute.lua` and the Clickers tab icon `Wuber/Media/click.tga`), and `/reload` does not load new files.

**Mixed versions:** "I need clickers" on the Clickers tab, "I can click" and sharing drivers with your guild and group need 2.5.3 on both sides. Wuber 2.5.0 to 2.5.2 ignores the new messages quietly. A second account on another layer lists your Warlock once the Warlock's side runs 2.5.3.

## What changes, and what is on by default
- **One new setting, on by default:** Settings, Riding, "Share drivers with my guild and group". With it on, Wuber sends a small hidden message to your guild, and to a group with strangers in it, about every 10 minutes. Turn it off and nothing is sent or answered on that route.
- Nothing else switches itself on, and no setting changes its default.

## For drivers
- **A rider who leaves before the summon can still be blocked.** Before, a rider who joined your group (or was invited) and then left or declined before the summon vanished from the Drive page at once, so there was no row to block them from. Now they stay on a "Left before the summon" card for 30 minutes, with Block and Dismiss. Wuber sends nothing to that rider; the row goes after 30 minutes, on Block or Dismiss, or when they ask again. (#487)

## For everyone
- **The Clickers tab works both ways.** A Warlock who needs clickers presses "I need clickers": one click opens driving in sell mode (paused until 2 clickers are in your group, as before) and lists you on other players' Clickers tab, with the same switch and offers as the Crew page. Any player can press "I can click": Warlocks whose crew is short see you with your zone (same zone first) and can send the usual crew offer with "Add to crew". "I can click" lasts 30 minutes and ends on its switch, when you join a crew or a group with a Warlock, or on /reload. Nothing is sent without your click, and it keeps to the same polite sending limits as the ask. (#485)
- **Drivers shared quietly with your guild, party and raid.** Wuber now asks your guild and your group, in hidden messages, which Wuber drivers they know, so riders and drivers who never share a channel find each other more easily. Drivers answer by whisper, and a name heard this way only shows once that driver answers. Nothing shows in chat, and nothing is sent in combat, in an instance, or to a group of only your crew or your own characters. (#480)
- **A second account grouped with its own Warlock sees it again.** If you keep two accounts grouped and the second one is on another layer, it now lists your open Warlock. Before, the Warlock treated everyone in its group as a rider who had already booked and never answered the second account's ask. (#491)
- **A plain Clickers tab icon.** The Clickers tab now has a white pointer with click lines, matching the car, clock and steering wheel of Ride, Trips and Drive, instead of the coloured portal picture. (#489)
- **What's new card:** a short card after the update lists the Clickers tab, sharing drivers with your guild and group, and the one game restart, in all nine languages.

## Translations
- The new lines (the Clickers tab's cards and buttons, "Left before the summon", the new setting and its line, and the What's new card) are machine translated in all nine languages; corrections are welcome (see "Translations" in CONTRIBUTING.md).

## Behind the scenes (no change in the game)
- The project now has a website, a scripted release workflow and a release feed for the Wuber Discord.

## Known limits
- None of these changes has been tried in the real game yet. The new Clickers tab icon was only seen in the test game's preview.
- The new Clickers tab cards were measured with the test game's font sizes; they have not been seen on a real client in every language.

## Maintainer notes (not for players; not copied to CurseForge)
- Words that need the maintainer's yes: the What's new card for 2.5.3 (two new lines plus the existing restart line, machine translated into the nine languages).
