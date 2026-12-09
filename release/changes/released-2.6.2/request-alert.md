For: drivers
Changelog: Drivers hear a sound and see a note when a rider asks for a summon, and the taskbar flashes if the game is in the background.
Player text: When a rider asks while no one else is waiting, you hear a sound, see a note with their name, place, and price, and the taskbar flashes if the game is in the background.
# Wuber/Drive/Queue.lua:517 (fires DRIVE_REQUEST when a non-manual rider row is queued)
# Wuber/UI/Driver/Mini.lua:684-720 (60s cooldown, empty queue and no summon in progress check, driverSounds guard, sound, FlashClientIcon, toast)
# Wuber/UI/Toasts.lua:224,470 (ask toast kind queued in BACKGROUND so it waits out combat)
Restart: no
