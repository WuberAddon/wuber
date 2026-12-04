# Release notes 2.5.1 (CurseForge changelog box)

Paste everything below the line into the CurseForge changelog box for version 2.5.1. Keep it in step with `release/CHANGELOG-2.5.1.md` in the release.

---

# Wuber 2.5.1

A small update for drivers who run a crew of clickers.

### Important

* **Upgrading from 2.5.0: a `/reload` is enough.** This update adds no new addon files.

### Fixed

* **Clickers who relog (drivers):** when one of your clickers logs out to relog, Wuber still pauses you (nobody can click the portal for them while they are offline), but the Drive screen and the Ready checklist now say "Waiting for <name> to come back online: driving goes on by itself." instead of telling you to invite someone who is already in your group. Driving goes on by itself within a second of them coming back online. The crew rule does not change: Wuber still needs 2 others in your group who can click the portal.

### Changed

* **Hosting with the window closed (drivers):** under "Waiting for riders" the Drive tab now says that you can close the Wuber window while you host: the big button stays on screen and keeps hosting. If "Big button on screen" is set to "Only in Wuber", it tells you to keep the window open instead.

### Added

* **For power users, off by default: "Keep driving with clickers offline" (drivers).** Settings, Driving, shown in Advanced mode. If you keep your clickers logged out but still in your group, Wuber stays open and takes riders; riders see you as busy, and nothing is summoned until enough of your clickers can click. The Drive screen says whom to log in, and it all goes on by itself once they are online. Your crew's own Wuber windows hold the same way; a crew member still on 2.5.0 will not, so update every crew window first. With the setting off, nothing changes.

### Translations

* The new lines are machine translated in all nine languages; corrections are welcome (see CONTRIBUTING.md, "Translations").
