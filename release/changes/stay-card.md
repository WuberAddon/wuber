For: drivers
Changelog: Drivers see a true reason to stay a little longer when it is quiet, and a busy-hour note on Close.
Player text:
When you have been open 10 quiet minutes, Wuber shows one true line from what riders asked or your own past hours, and Close notes when your busy hour is coming with a Just 10 more minutes option.
# Wuber/Drive/Log.lua:DR.BusySoon (reads W.db.drive.log only; >=3 days in last 28, >=30 min watched, >=2 asks/hr, >=1.5x current hour rate)
# Wuber/UI/Driver/State.lua:D.StayLine, D.TenMoreInfo, D.StartTenMore
# Wuber/UI/Driver/Build.lua:drawStayCard, drawTenMore
# Wuber/UI/Driver/Draw.lua:drawControls (Busy hour in %d min), drawQueue, drawConsole
Restart: no
