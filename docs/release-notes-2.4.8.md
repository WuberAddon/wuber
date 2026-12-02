# Release notes 2.4.8 (CurseForge changelog box)

Paste everything below the line into the CurseForge changelog box for version 2.4.8. Keep it in step with `release/CHANGELOG-2.4.8.md` in the release.

---

# Wuber 2.4.8

This update covers everything since Wuber 2.4.7.

### Important

* **Full game restart needed:** this update adds new addon files (`Wuber/Media/fx/arcane_tether.tga`, `Wuber/Media/fx/constellation.tga`, `Wuber/Media/fx/dimensional_rift.tga`, `Wuber/Media/fx/hourglass.tga`, `Wuber/Media/fx/portal_key.tga`, `Wuber/Media/fx/soulshard.tga`, `Wuber/Media/fx/summon.tga`, `Wuber/Media/fx/title_emblems.tga` and `Wuber/Media/fx/wisp_swarm.tga`), so exit the game completely and start it again. A `/reload` is not enough.
* **Drivers need 2 helpers to open (selling only):** a summon needs two more players to click the portal, so a driver now needs 2 helpers in their own group (riders do not count) before they can open. Until then "Open" is greyed out and says "Open needs 2 others in your group to click the portal: invite them from Crew." If the crew drops while open, the Drive screen says "Paused: crew not complete" and you leave the list; a ride already going on finishes. You open again by yourself when the crew is back. Raid summons is unchanged.

### New

* **Arcane effects on the rider screens:** wisps while you wait for a driver, an hourglass of stars while your driver is on the way, a summoning circle behind the portal picture, a rift when the portal opens, a portal key when it is ready to take, a tether along the step bar, and a soul-shard crystal on the driver card of the Confirm screen.
* **Arcane effects on the driver screens:** the summoning circle on the row of the rider you are summoning, a rift and a portal key when that rider lands, wisps around the status dot while you are open, an hourglass beside the riders count, and your driver title as an emblem on the rank card, Earnings, and (once you have a confirmed summon) Trips and Azeroth Wrapped.
* **Turn them down or off:** Settings, Sound, "Effects": Full (every effect, moving), Light (they hold still; wisps and the ring of stars are hidden) or Off. "Reduce motion" holds them still too.

### Changed

* **Soul-shard crystal beside the shard count (drivers):** it now sits right beside "N shards" in the Drive screen's status strip and in the small floating console, follows the number when the window is resized, and no longer hangs over a card's edge. The small console and its pills keep their size.

### Fixed

* **Row menu on the Drive tab (drivers):** a long menu no longer grows over the "Sell summons" / "Raid summons" switch; it scrolls inside its sheet instead. (#343)

### Behind the scenes

* More automatic tests and better bug hunt tooling. Nothing about how the addon works changes.
