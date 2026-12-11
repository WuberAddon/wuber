For: drivers
Changelog: Drivers see their day streak, "New best night!" on the shift card, and rider milestones tonight.
Player text: Your Drive console shows your current day streak from your own log, celebrates your 10th, 25th, and 50th rider tonight, and marks a new best night on the Shift complete card.
# Wuber/Drive/Log.lua:DR.Streak, DR.TonightRides, DR.IsBestNight (reads W.db.drive.log only; nothing sent)
# Wuber/UI/Driver/State.lua:D.StreakLine, D.CheckPraise, D.PraiseLine, D.ConsoleHasCard (once-a-day keep-streak nudge while open; at most one praise per 10 minutes; never shown with a card)
# Wuber/UI/Driver/Draw.lua:drawConsoleNote, drawConsole (streak line above timed-shift line; praise line hidden when any card is shown)
# Wuber/UI/Driver/Sheets.lua:D.ShiftBestNight, measureBestNight, placeBestNight ("New best night!" once per server day at shift end)
Restart: no
