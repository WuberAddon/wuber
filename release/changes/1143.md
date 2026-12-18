For: drivers
Changelog: New setting, Settings, Driving, "Alerts in battlegrounds" (off by default). With it on, inside a battleground (never an arena, dungeon or raid) Wuber's news comes through as in the open world: the sound for a possible buyer in public chat (kept on your list as a lead), favourite drivers online, watched places and the riders-waiting note. Pop-ups still wait until a fight ends. Wuber still invites and whispers nobody by itself inside any instance.
# Wuber/Core/Runtime.lua W.InBattleground, W.NewsHeldInside (W.db.bgAlerts); W.QuietWhy asks it
# Wuber/Drive/Queue.lua publicLine: auto-paused in a battleground with the setting on, a buyer is kept as a lead only (no invite, whisper or forward)
# Wuber/Net/Favourites.lua, Wuber/UI/Driver/Demand.lua: ask W.NewsHeldInside instead of W.InInstance
# Wuber/UI/Settings/Rows.lua bgAlertsRow (Simple Driving, after "Tell me when riders are waiting"), Panel.lua TOGGLE_KEYS; Wuber/Locales/*.lua three new lines
# tests/quiet/bg_alerts_test.lua; tests/probes2/b20_settings_probes_test.lua, b20_probe_gate_test.lua, tests/buttons/google_b2_settings_probe_test.lua
Player text: Drivers asked for alerts in battlegrounds: turn on Settings, Driving, "Alerts in battlegrounds" and you hear and see possible buyers and riders there just as in the open world (pop-ups wait until your fight ends). Arenas, dungeons and raids stay quiet, and Wuber never invites or whispers anyone for you in a battleground.
Restart: no
