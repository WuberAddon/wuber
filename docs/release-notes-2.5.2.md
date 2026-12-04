# Release notes 2.5.2 (CurseForge changelog box)

Paste everything below the line into the CurseForge changelog box for version 2.5.2. Keep it in step with `release/CHANGELOG-2.5.2.md` in the release.

---

# Wuber 2.5.2

A small update: clickers see their own share, riders are told when the driver is relogging a clicker, fixes for small game windows, "tp" counts like "summon", and whole words on a few buttons in other languages.

### Important

* **Upgrading from 2.5.1: a `/reload` is enough.** This update adds no new addon files.
* **No new settings.** On game windows 1280 px wide or less the big button's automatic size now stays 1.0; a size you chose is kept.

### Fixed

* **Minimap icon (everyone):** the icon now sits above the Wuber window, so it closes the window even when the window was dragged over it, and it moves out of the big button's way as soon as the button is placed.
* **Wrapped story (riders):** in the narrow Trips view, the Azeroth Wrapped story's x closes it again instead of dragging the window.
* **"tp" in public chat (everyone):** a public ask that says "tp" now counts like "summon": "wtb tp to uc" is a buyer, "wts tp uc" is a seller.
* **Whole words in other languages:** in German, French, Spanish, Portuguese, Russian, Korean and Chinese, the crew offer's "Hide them", the Drive tab's Open, Pause and Advertise row and the Whisper button under "Heard in chat" now show their whole words and can be clicked. English is unchanged.

### Changed

* **Clickers see their own share (drivers):** a crew member who clicks the portal now sees their own share of this shift's gold on Earnings without turning on Advanced. Advanced still shows everyone's share.
* **Smaller big button on small game windows (drivers):** until you choose a size, the big button stays at 1.0 on game windows 1280 px wide or less (before: up to 2.2, covering much of a small window). Wider windows fit as before.
* **"Relogging a clicker" (riders):** when a driver uses "Keep driving with clickers offline" and your summon waits for one of their clickers to log back in, the ride screen tells you so, with no time promised. Needs 2.5.2 on both sides.

### Already in 2.5.1, missing from its notes

* **A crew window keeps holding across a /reload** when "Keep driving with clickers offline" is on, instead of arming a summon for about a second after the reload.

### Translations

* The new lines are machine translated in all nine languages; corrections are welcome (see CONTRIBUTING.md, "Translations").
