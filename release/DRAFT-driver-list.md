# Driver list for riders (DRAFT: the wording is for the maintainer to approve)

A release line file for the next version (the draft is its own file so it cannot clash with the other drafts; fold it into that version's changelog and player text when the version is chosen). Not yet tried in the real game. **Full game restart needed:** this adds new addon files, and a /reload does not load new files.

## File page changelog line

* **Driver list for riders (everyone):** A "Sort: Price" / "Sort: Ready now" chip and a "Free only" chip sit above the driver rows on the Ride screen. A driver can add a short note that riders read on their row and on the Confirm card. Under the list, "Seen in the last 48 hours:" names places where two or more drivers were open (never a driver). Drivers set their own price and note, and Wuber can't check them. (full restart)
* **Note for riders (drivers, empty until you type one):** Settings, Driving, "Note for riders". Every Wuber user on your realm and faction sees it while you are open. A new note sends no message of its own; the next regular beacon carries it.
* **What riders see about you (drivers):** Settings, Driving, says in full what other players can see while you are open.
* **Show drivers' notes (riders, on by default):** Settings, Riding. Off hides every note.

## Player text

Settings, Driving has a new "Note for riders" box (empty, so nothing is added, until you type a note of 32 letters at most) and a block "What riders see about you" above "List me in Wuber's starter list". Settings, Riding has "Show drivers' notes" (on by default). "List me in Wuber's starter list" off also keeps your place out of riders' "Seen in the last 48 hours" counts. Which parts need a full restart: all of the driver list (new files), so exit the game completely and start it again; the Settings rows load with them.

## What is on by default
- Nothing new is sent unless a driver types a note. Notes are shown to riders by default; "Show drivers' notes" turns them off.
- Nothing about the network changes for riders: no new message, no new channel.

## Strings that are drafts for the maintainer
See the pull request: every new player-visible string is listed there.
