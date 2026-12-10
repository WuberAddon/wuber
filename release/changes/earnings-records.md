For: drivers
Changelog: Drivers see their all-time earnings and their best shift, and the weekly card shows the week's gold.
Player text:
Earnings now shows your all-time totals and your best shift from your own log, and the weekly recap card shows the gold you earned that week.
# Wuber/Drive/Log.lua:DR.EarningsRecords (reads W.db.drive.log only; no new saved field; nothing sent)
# Wuber/UI/Driver/Earnings.lua:dayText, s.allTime, s.bestShift (All time totals and Best shift with localized day/month)
# Wuber/Core/Wrapped.lua:Mod.Week (exposes week's gold from W.db.drive.log.rides)
# Wuber/UI/Weekly.lua:Mod.Lines (Gold earned line in As a driver section when gold > 0)
Restart: no
