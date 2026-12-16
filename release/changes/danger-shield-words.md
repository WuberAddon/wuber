For: riders, drivers
Changelog: The shield on a driver's card now says what it means: the word Danger beside it, amber when enemy players were seen near the landing spot and red after a fight there. The warning is headed "Danger at the landing spot" on the card, the booking sheet and the ride screen, and the driver's own note reads "Danger nearby".
# Wuber/UI/Rider/Cards.lua (shieldChip, UI.DangerLine)
# Wuber/UI/Rider/Confirm.lua (amber or red danger card)
# Wuber/UI/Driver/Draw.lua (drawDanger)
# tests/drive/danger_words_test.lua
Player text: The danger shield is easier to read: it now says Danger beside it, amber when enemy players were seen near where you will land, red when there was a fight.
Restart: no
