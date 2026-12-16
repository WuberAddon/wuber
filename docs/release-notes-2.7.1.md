Paste everything below the line into CurseForge (Markdown), or use the full HTML page when updating the description.

---

2.7.1 adds Streaming: hide names, clearer reasons when a group invite can't reach you, faster ways to turn effects down, and a batch of driver, rider and UI polish.

### Important
- **Exit the game completely and start it again once.** This update adds a new addon file, so a `/reload` is not enough.

### Streaming
- **Streaming: hide names:** Turn on **Streaming: hide names** in **Settings**, **This window**. Wuber's own windows then show other players as `Rider 1`, `Driver 2` and so on instead of their names, keeping the same number for the same player all session. It is off until you turn it on. Whispers, invites and trades still use real names.
- **Login cover marker:** Adds an optional corner marker when **Streaming: hide names** is on so streaming setups can cover the screen automatically on login.

### For riders
- **Clearer booking decline messages:** When a ride ends because a driver's group invite could not reach you, Wuber now says why — such as *"You're in a group"* or *"Their group invite wasn't accepted"* — instead of *"They're busy with another ride"*. A driver who cannot invite anyone for a moment says to try again a little later.
- **Search the Group Finder:** Pointing at the **Search the Group Finder** button now shows a one-line tooltip explaining what it does.
- **Remembered tip preset:** Wuber remembers your last tip preset on the **Pay** screen and pre-selects it on your next ride (you still confirm the amount yourself).

### Visuals & UI
- **Effects easy to turn down:** Type `/wuber fx off`, `/wuber fx light`, or `/wuber fx on`, or use the **Effects** row now in **Settings**, **This window** (sharing the same setting as **Sound and effects**).
- **Bug & Improve windows:** **Report a bug** and **Improve Wuber** now draw cleanly above the driver status strip.
- **Full names:** The Block toast and raid picker (*"heard by"*, *"You (name)"*) now show full character names instead of the first word (while still respecting **Streaming: hide names**).

### For drivers & performance
- **Public portal requests:** Sharper matching for portal requests in public chat, including shorthand arrows and two-city wording, so clear requests are recognized instead of being logged as unsure.
- **Earnings & translations:** The **Earnings** page reads its text once on first open and stops polling the cue when hidden; updated translations across all nine languages.
