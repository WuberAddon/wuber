# Release notes 2.4.9 (CurseForge changelog box)

Paste everything below the line into the CurseForge changelog box for version 2.4.9. Keep it in step with `release/CHANGELOG-2.4.9.md` in the release.

---

# Wuber 2.4.9

This update fixes things that went wrong in Wuber 2.4.8. Nothing new is added.

### Important

* **Upgrading from 2.4.8:** just replace the folder. This update adds no new addon files, so a `/reload` is enough. Coming from 2.4.7 or older, exit the game completely and start it again once.

### Fixed

* **Crew screens (drivers):** a disconnected crew member shows as "offline" on the Crew page, and the Ready checklist no longer counts them. (#365)
* **Disconnected crew (drivers):** a crew member who disconnects no longer counts as one of your 2 helpers. While one is offline the Drive screen says "Paused: crew not complete", and you open again by yourself when they are back. (#363)
* **Drive welcome page (drivers):** it no longer promises driving alone; it says Open needs two others in your group. (#361)
* **Trade line (drivers):** a trade with someone who owes nothing no longer says "waiting for free" or "free is due". (#360)
* **Small console (drivers):** its Open is greyed out while the crew is not in the group, with the same tip as the Drive screen. (#359)
* **Soul-shard crystal (drivers):** it stops turning while you are paused automatically (crew not complete, away, in an instance, on a flight). (#355)
* **Crew page (drivers):** the "not heard lately · not in your group" and "Just you" lines wrap instead of being cut short. (#358)
* **Reduce motion:** switching it on or off now stops or starts the arcane effects at once, without closing the page. (#357)

### Good to know

* The update notice learns about a new version from other Wuber users you meet, and shows once.

### Behind the scenes

* More automatic tests for the upgrade to 2.4.9 and the Driver rank card, and a long soak test of a driver's day. Nothing about how the addon works changes.
