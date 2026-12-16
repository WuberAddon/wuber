Paste everything below the line into CurseForge (Markdown), or use the full HTML page when updating the description.

---

2.7.2 fixes realm-type detection and the danger shield wording, keeps paid rides safe across `/reload` or logout, adds optional next-rider booking while one is on the way, and brings speed, streaming, and UI polish.

### For riders
- Wuber now works out your realm type correctly, so PvE players see PvE drivers.
- The shield on a driver now says Danger at the landing spot: a fight or enemy players were seen where you would land. It has nothing to do with your realm type.
- **Cross-realm filtering:** Drivers carry a compact realm-type tag so PvE riders don't see PvP drivers across the hidden channel. Whispers that bounce with *"No player named ..."* drop that driver for 30 minutes, and channel drivers without a realm-type tag get one quiet reachability check at most once every 30 minutes.
- **Book while a ride is on the way:** When a driver turns on *"Take the next rider while one is on the way"*, up to 2 more riders can book while a rider is on the way. You see *"1 ahead of you"* or *"2 ahead of you"*, and drivers with nobody ahead sort first.

### For drivers
- **Take the next rider while one is on the way:** Optional driver setting (off by default) that lets up to 2 more riders book while one is on the way.
- **Paid rides survive `/reload` or logout:** Your ride count, earnings log, and settlement are kept across a `/reload` or logout (you still confirm and pay in trade yourself).
- **Offline riders cleared sooner:** Riders who log out after requesting or joining are cleared after 60 seconds so you aren't left holding an offline seat.
- **Fewer wrong auto-invites:** Public chat lines about dungeons, layers, or players who already have a summon are skipped instead of triggering auto-invites.

### Streaming, UI & performance
- **Streaming: hide names:** Now also covers Wuber Eats status, First Fare cards, Bell notices, and Wrapped.
- **Settings & Ride Home:** All remaining driver toggles are now in Settings; Ride Home hides Wuber Eats when off or unavailable and stops suggesting your Hearthstone city when you're already there.
- **Explore, Stowaways & places:** Stowaway spots on the same continent show *"Go to \<place\>"*, and faction-restricted places are filtered cleanly.
- **Cleaner windows & saved data:** Earnings, Messages, and What's New trim repeated lines and old 2.4/2.5 cards (*"Open now"* instead of *"Free only"*), and stale per-build saved data is cleaned up.
- **Speed & network polish:** The driver list skips redrawing unchanged rows, the Demand sheet and driver console do fewer widget writes, theme text and hover updates are batched, the outbox skips sending name lists when busy, and Warlock class checks reuse the cached lookup.
