Version: 2.8.0
For: everyone
Changelog: After an update, Wuber shows a small card once instead of the old What's new pop-up: the travel time Wuber has saved you (lifetime, from your paid rides), one line of news and Read more, which opens the whole What's new list. A player with no time saved yet sees "Your rides will count the time you save." It waits like the old card: never in combat, during a cinematic, a ride, a flight, while summoning or over another card. New setting "Update card" (Settings, Riding, on by default); off: no card.
# Wuber/UI/WhatsNew.lua (friendly, Mod.SavedLine, newsLine, decide: newsCard, setMode small card, layout)
# Wuber/UI/Settings/Rows.lua (newsCard row after Weekly recap)
# the time is W.Stats().saved (Wuber/Core/Stats.lua W.Stats, totals.saved: seconds saved on paid rides)
# tests/v24/f3_j_timecard_test.lua
Player text: After an update, a small card shows how much travel time Wuber has saved you, with one line of news. Read more opens the whole list. You can turn it off in Settings, Riding: "Update card".
Restart: no
