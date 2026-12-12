For: drivers
Changelog: Drivers can set a gold goal for tonight on Earnings, track it on a thin console bar, and see progress on the Shift complete card.
Player text:
Set a gold goal for tonight on your Earnings page. A thin bar on your Drive console fills with your shift's fares, and the Shift complete card marks when you reach it. Nobody else sees your goal, and nothing is lost if you miss it.
# Wuber/UI/Driver/Build.lua:1585-1662 (D.GoalCopper, D.SetGoalCopper, D.CycleGoalCopper, D.ShiftGoalState: saved per character on DR.char().goal, sums DR.ShiftSummary() copper + crewCopper, local only, nothing sent, no streak or loss)
# Wuber/UI/Driver/Earnings.lua:920-959 (s.goalRow on Earnings page: "Tonight's goal", "Tonight: %s" / "Tonight: off", "Set goal")
# Wuber/UI/Driver/Build.lua:1671-1774, Wuber/UI/Driver/Draw.lua:1857, Wuber/UI/Driver/Mini.lua:606-619 (thin bar on Drive console beside streak line, and on floating mini console when it fits)
# Wuber/UI/Driver/Sheets.lua:1045-1135, 1244 (Shift complete card line: "Goal reached" or "%s of %s")
Restart: no
