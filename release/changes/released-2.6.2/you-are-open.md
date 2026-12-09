For: drivers
Changelog: The Drive tab says clearly when riders can see you, and in red when they cannot.
Player text: **Clear open status** on the Drive tab and small console: green when riders can see you (with how many asked in the last 10 minutes), red when your crew is short, and amber when your crew is on call. While closed, the empty queue says only "You're closed".
# Wuber/UI/Driver/Draw.lua:716-757 (D.OpenHeaderState: green YOU ARE OPEN + Heard by riders count from W.BusyZones.Summary, red RIDERS CANNOT SEE YOU, amber RIDERS SEE YOU AS BUSY)
# Wuber/UI/Driver/Build.lua:709-739 (D.BuildOpenHeader)
# Wuber/UI/Driver/Mini.lua:316,451-458 (small console header)
# Wuber/UI/Driver/Draw.lua:1215-1217 (closed empty queue shows only You're closed)
Restart: no
