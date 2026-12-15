For: drivers
Changelog: When a rider paid less than your price, switching on "Count a smaller payment as paid" (Settings, Advanced mode) now settles that ride at once, and Wuber stops asking you to tell them. With pay reminders off (/wuber drive remind off), Wuber no longer asks you to tell a rider they paid short.
Player text: Paid less than your price? Switch on "Count a smaller payment as paid" (Advanced mode) and that ride is settled: no more asking you to tell them.
# Wuber/Drive/Trade.lua (DR.SettleShort), Wuber/Drive/Chat.lua (DR.Pending)
Restart: no
# Setting is Advanced: Wuber/UI/Settings/Rows.lua:1306, Wuber/UI/Settings/Panel.lua:343
