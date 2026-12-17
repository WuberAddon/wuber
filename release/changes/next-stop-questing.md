For: riders
Changelog: The "Next stop" card now waits for its moment while you quest: it comes when a driver opens at your guide's next stop, or when your fight is over or the Wuber window is closed, at most five times an hour.
Player text: The "Next stop" card now comes up while you quest: when a driver opens where your guide sends you next, or right after your fight. At most five times an hour, and "Not now" keeps that place quiet.
# Verified: Wuber/UI/Bird.lua (Mod.TryNextStop, lookSoon: DRIVERS, PLAYER_REGEN_ENABLED, CINEMATIC_STOP, PLAYER_ENTERING_WORLD, the window's OnHide, W.Heading.OnChange; NEXT_STOP_HOUR = 5, NEXT_STOP_COOLDOWN = 300, NEXT_STOP_AGAIN = 1200; the Not now click sets ns.dismissed for the session)
# Verified: Wuber/Net/Heading.lua (began, GONE_KEEP: what counts as a new step)
Restart: no
