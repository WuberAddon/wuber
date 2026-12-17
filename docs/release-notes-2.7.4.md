Paste everything below the line into CurseForge (Markdown), or use the full HTML page when updating the description.

---

2.7.4 is a fix release: chat channels, drivers whose seats are not known yet, smoother long shifts for drivers, and less work in the background.

### For riders
- **No more false "Group full" or "Bring 2 helpers":** When a driver's advert does not say how many seats are left, or how big their crew is, Wuber no longer guesses. Those drivers no longer show "Group full" or "Bring 2 helpers", and they appear under "Open now" again.
- **General and Trade keep /1 and /2:** Right after you log in, Wuber waits a moment for General and Trade so they keep chat channels /1 and /2, then joins its own channel after them. If you have left General or Trade, Wuber still joins its channel after about a minute.

### For drivers
- **General and Trade keep /1 and /2:** Right after you log in, Wuber waits a moment for General and Trade so they keep chat channels /1 and /2, then joins its own channel after them. After a /reload Wuber stays on its own faction channel, and it never leaves General, Trade, Services or any other channel that is not its own.
- **Invites into a full group:** If an invite fails because your group is full, the rider goes back to your queue and is told so, instead of waiting for an invite that never comes.
- **A /reload during a summon:** A rider you were summoning when you reloaded is back in your group list, ready to summon again.
- **Long shifts:** "Asked for a summon" pop-ups no longer pile up while one of your windows stays open: only the newest waits, for up to 10 minutes. Long shifts also keep less old ride data, and Wuber does less repeated work while its windows are open.
