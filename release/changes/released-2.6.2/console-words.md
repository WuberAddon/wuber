For: drivers
Changelog: The driver console reads more clearly: one separator, the daily count kept whole, and the Clickers and crew pages say what they mean.
Player text: **A clearer driver console:** one separator on the big button, your daily ride count stays whole, the Clickers and crew pages read cleanly, Note is translated, and ending a ride after paying no longer shows a red block warning.
# Wuber/Drive/Plan.lua:73,108,109,438,452,516,561-564; Wuber/UI/Driver/Draw.lua:256 (dot separator and click)
# Wuber/UI/Driver/Build.lua:269-275 (today count kept whole, price chip narrows first)
# Wuber/UI/Clickers.lua:44-45,62,205 (quoted button names, press I need clickers only when button drawn)
# Wuber/UI/Driver/Crew.lua:185,275,303,325-332 (dropped first Your crew sentence, my window caption)
# Wuber/UI/Driver/Demand.lua:309-310 (looking count only when driver list empty)
# Wuber/UI/Driver/Customers.lua:154,234 (Note... via W.L)
# Wuber/UI/Rider/Done.lua:373-377 (no block warning after End ride, quiet colour for other unpaid paths)
Restart: no
