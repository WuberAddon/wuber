For: drivers
Changelog: Wuber shows a claim card at your 420th confirmed summon, for the first 100 drivers to get there.
Player text: Wuber shows a claim card at your 420th confirmed summon, for the first 100 drivers to get there (when this version came out).
# Proved in Wuber/UI/Moments.lua (CLAIM_AT = 420, UI.PioneerClaimCard checks W.PIONEER_LEFT > 0, shows once per character via ch.pioneerClaimSeen) and Wuber/Core/Base.lua:402-403 (W.PIONEER_PLACES = 100, W.PIONEER_LEFT = 100).
Restart: no
