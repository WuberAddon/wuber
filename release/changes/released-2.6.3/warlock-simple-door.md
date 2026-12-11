For: drivers
Changelog: Warlocks in Simple mode with no crew now land on the setup card every time they open Drive or tap Open, instead of a Closed screen whose Open refuses.
Player text: **Simple mode Warlocks** without a crew now see the setup card every time they open the Drive tab or tap Open, so you can find two clickers right away.
# Wuber/UI/Driver/State.lua:305-309 (D.Mode returns "welcome" in Simple mode for a Warlock with no crew); Wuber/UI/Driver/State.lua:410-413 (D.SetOnline opens the Drive tab welcome card on "crew" refusal in Simple mode).
Restart: no
