For: drivers
Changelog: Remove riders after the thanks now has three choices in Settings, Driving: At once (your thank-you click also removes the rider, as before 2.6.2), When full (as in 2.6.2, still the default) or Off. Every Wuber window of your crew needs this update for At once.
Player text: Remove riders after the thanks now has three choices in Settings, Driving: At once (your thank-you click also removes the rider, as before 2.6.2), When full (as in 2.6.2, still the default) or Off. Every Wuber window of your crew needs this update for At once.
Restart: no
# Proof: Wuber/Drive/Core.lua:80 (kickNow default false beside kickAfter default true), Wuber/Drive/Plan.lua:648-675 (At once 2.6.1 loop vs When full block), Wuber/Drive/Team.lua:309,577,601 & Wuber/Drive/Queue.lua:1351 (CFG field 4 encodes 2/1/0; crew keeps/restores kickNow), Wuber/UI/Settings/Rows.lua:1300-1324,1786-1799 (3-way segmented control in Settings, Driving).
