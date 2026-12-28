For: everyone
Changelog: Settings, Sound: a new choice, Sound pack. Game (the default) keeps the game's own sounds; Calm, Varied and Fantasy play Wuber's own short sounds for rides, payments and alerts. New sound files: exit the game completely and start it again.
Player text: **Sound pack** (Settings, Sound): choose what rides, payments and alerts sound like. Game keeps the sounds you know, Calm plays short, soft notes, Varied has a different sound for each moment, and Fantasy brings lutes, horns and magic.
Restart: yes
# Proof: Wuber/Core/Runtime.lua:553 (W.SOUND_PACKS), :556 (playPack, falls back to the game's sound), :597 (W.Sound); Wuber/Core/Base.lua:807 (soundPack = "game")
# Proof: Wuber/UI/Settings/Pages.lua:206 (the row in Settings); Wuber/UI/Driver/Mini.lua:1184 (which alert is which moment); tests/fare_sounds/sound_pack_test.lua
