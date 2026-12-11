For: drivers
Changelog: New drivers see their first shift as five steps.
Player text: **Your first shift:** a driver who has not been paid yet sees five steps on the Drive tab — Crew, Price and place, Open, First rider, First fare — until the first fare is paid.
# Wuber/Drive/Ready.lua:364 (DR.FirstShiftTicks returns the five ticks when lifetime paid rides are 0)
# Wuber/UI/Driver/Draw.lua:418 (drawReady shows the ticks on the Ready card and console)
# Wuber/UI/Driver/Build.lua:1349 (drawFirstShift renders the five tick rows)
Restart: no
