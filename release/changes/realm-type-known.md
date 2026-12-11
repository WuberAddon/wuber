For: everyone
Changelog: If the game does not name your realm, Wuber now remembers your realm type per server, and you can choose it in Settings.
Player text: **If the game does not name your realm**, Wuber now remembers your realm type per server, and you can choose it in **Settings** (`This window` → `Realm type`).
# Wuber/Core/Base.lua:191-262 (W.Ruleset remembers W.db.serverRuleset[id] and falls back to it before W.FOUNDER_SERVERS; W.SetRuleset saves for character and server id)
# Wuber/UI/Settings/Panel.lua:93-194 (Realm type row in Settings > This window, shown in both Simple and Advanced mode, with Choose/Change picker)
Restart: no
