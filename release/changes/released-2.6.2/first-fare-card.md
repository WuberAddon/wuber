For: drivers
Changelog: Your first paid ride as a driver gets its own card.
Player text: The first paid ride on a driver character shows a "First fare!" card once with the fare, your progress toward Cabbie, and an optional Tell the guild button.
# Wuber/UI/Moments.lua:744-793 (UI.FirstFareCard shows "First fare!" once per character, never when already titled)
# Wuber/UI/Moments.lua:809-823 (DRIVE_PAID checks lifetime paid rides == 0 and rank < 2, saves per character)
# Wuber/UI/Moments.lua:575-582,621-624 (Tell the guild posts one guild/party line only on click)
Restart: no
