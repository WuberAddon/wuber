For: riders, drivers
Changelog: Settings > Window now has a Window height option (Normal / Tall) so lists show more rows on taller screens, saved with your window size and never changed in combat.
Player text: **Tall window:** pick Normal or Tall in Settings > Window to make lists (drivers, customers, blocked, trips, messages, earnings, and settings) show more rows while still fitting your screen.
# Proof: UI.WantedHeight / UI.ApplyHeight compute Tall up to 820px capped by screen height / scale with fallback to 600px Normal and combat deferral until PLAYER_REGEN_ENABLED (Wuber/UI/Window.lua:110-160, 1342-1367, 1431-1434); PagesMod.winHeightRow adds the Window height (Normal / Tall) segmented control in Settings > Window saving W.db.winHeight beside W.db.scale (Wuber/UI/Settings/Pages.lua:136-159, Wuber/UI/Settings/Panel.lua:492, 632).
Restart: no
