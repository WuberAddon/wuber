For: everyone
Changelog: Four fixes. A Warlock in your crew who was online before you now gets your crew's settings when you log in, come back after a disconnect or join the group, so their button no longer says "Closed" while you are open. The "Next stop" card no longer comes while you are dead or a ghost, and it goes away when you open the Wuber window. Clicking the minimap button or typing /wuber while the window is closing opens it again.
# Wuber/Drive/Team.lua (settingsFor, noteTold, SETTINGS_WAIT: CFG and SVC once for each meeting, 5 s after the hello), Wuber/Drive/Queue.lua (DR.SyncRoster forgets who left)
# Wuber/UI/Bird.lua (Next stop part only: dead(), the window's OnShow, PLAYER_DEAD, PLAYER_ALIVE, PLAYER_UNGHOST)
# Wuber/UI/Window.lua (UI.Toggle: a closing window counts as closed)
# tests/drive270/crew_settings_once_test.lua, tests/ui/next_stop_card_test.lua, tests/ui/window_test.lua
Player text: none
Restart: no
